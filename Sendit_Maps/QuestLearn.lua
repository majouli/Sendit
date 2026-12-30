--[[
  QuestLearn: where a quest's objectives are done inside an instance, learned while playing - for the instances the
  classic server's data does not know (Forever's own dungeons). When an objective of a quest in the log counts up
  (a creature killed, an item looted, an object used) while the player is located in an instance, the spot is kept:
  SenditMapsLearned[map][quest].o = { { kind, slot, 0, x, y, z (world yards), count, 0, 0 }, ... } - the rows of
  Data/QuestSpots.lua's objectives (kind "monster" | "object" | "item", slot = its number among the quest's
  objectives of that kind, count = how often counted there). A spot within NEAR yards of one kept counts there; at
  most KEEP spots per objective. The data refresh takes the player's learned spots into Data/QuestSpots.lua.
  QuestLearn.Of(map) -> { [quest] = { o = rows } } | nil
]]
local _, ns = ...
local QuestLearn = {}
ns.QuestLearn = QuestLearn

local FRESH = 6         -- seconds: a located spot this old still tells where the count went up
local NEAR, KEEP = 15, 6

local last              -- { id, wx, wy, wz, at }: the player's latest located spot in an instance
local counts            -- quest -> "kind:slot" -> fulfilled (nil until the first look: a baseline, nothing learned)

local function Store()
    if type(SenditMapsLearned) ~= "table" then SenditMapsLearned = {} end
    return SenditMapsLearned
end

function QuestLearn.Of(map)
    local s = type(SenditMapsLearned) == "table" and SenditMapsLearned[map]
    return type(s) == "table" and s or nil
end

local function Keep(map, quest, kind, slot, p)
    local db = Store()
    db[map] = db[map] or {}
    db[map][quest] = db[map][quest] or { g = {}, f = {}, o = {} }
    local rows = db[map][quest].o
    local same = 0
    for _, r in ipairs(rows) do
        if r[1] == kind and r[2] == slot then
            same = same + 1
            if (r[4] - p.wx) ^ 2 + (r[5] - p.wy) ^ 2 < NEAR * NEAR then
                r[7] = r[7] + 1
                return
            end
        end
    end
    if same < KEEP then rows[#rows + 1] = { kind, slot, 0, p.wx, p.wy, p.wz or 0, 1, 0, 0 } end
    ns.InstanceQuests.Changed()
end

local function Objectives(quest)
    local ok, list = pcall(C_QuestLog.GetQuestObjectives, quest)
    return ok and type(list) == "table" and list or {}
end

local function Look()
    local api = C_QuestLog
    if not (api and api.GetNumQuestLogEntries and api.GetInfo and api.GetQuestObjectives) then return end
    local fresh = last and GetTime() - last.at <= FRESH and last or nil
    local now = {}
    for i = 1, Sendit.Safe.Plain(api.GetNumQuestLogEntries(), "number") or 0 do
        local info = api.GetInfo(i)
        local quest = info and not info.isHeader and Sendit.Safe.Plain(info.questID, "number")
        if quest then
            local seen, slots = {}, {}
            for _, o in ipairs(Objectives(quest)) do
                local kind = (o.type == "monster" or o.type == "object" or o.type == "item") and o.type or nil
                if kind then
                    slots[kind] = (slots[kind] or 0) + 1
                    local key, had = kind .. ":" .. slots[kind], Sendit.Safe.Plain(o.numFulfilled, "number") or 0
                    seen[key] = had
                    local before = counts and counts[quest] and counts[quest][key]
                    if fresh and before and had > before then Keep(fresh.id, quest, kind, slots[kind], fresh) end
                end
            end
            now[quest] = seen
        end
    end
    counts = now
end

local function Seen(s, id)
    if s and s.wx and s.wy and not s.outside then last = { id = id, wx = s.wx, wy = s.wy, wz = s.wz, at = GetTime() } end
end
QuestLearn._Seen = Seen  -- tests
ns.Tracker.On(Seen, "questLearn")

local events = CreateFrame("Frame")
events:RegisterEvent("QUEST_LOG_UPDATE")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
ns.Arrival.Also(events)
events:SetScript("OnEvent", function() pcall(Look) end)
