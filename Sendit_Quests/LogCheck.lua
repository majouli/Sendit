--[[
  LogCheck: the overview's look at the quest log and the instances of the moment -
    ready     in the log and complete: turn it in (where: the turn-in's map)
    going     in the log with real progress (an objective begun or finished), not complete: carry on (its next
              objective: the first not finished, the client's text)
    grey      in the log and trivial for the level (the client's green range): little left to gain
    hard      in the log and HARD levels or more above the character
    dungeons  instances near the level (median quest level within NEAR) with quests to take or in the log
  LogCheck.Get() -> { ready = { { id, place } }, going = { { id, level, next } }, grey = { { id, level } },
                      hard = { { id, level } }, dungeons = { region } }   (Regions.List entries)
]]
local _, ns = ...
local LogCheck = {}
ns.LogCheck = LogCheck
local Read = ns.Read
local HARD, NEAR = 4, 4

local function Level()
    local level = Read(UnitLevel, "player")
    return Sendit.Safe.IsNumber(level) and level or 1
end

-- levels below the character's that still give XP: the client's figure, else the classic rule
local function GreenRange(level)
    local range = Read(_G["GetQuestGreenRange"])
    if Sendit.Safe.IsNumber(range) then return range end
    if level <= 5 then return 5 end
    if level < 40 then return 5 + math.floor(level / 10) end
    return 1 + math.floor(level / 5)
end

local function Place(id)
    local f = ns.Track.Places(id).f
    local info = f and C_Map and C_Map.GetMapInfo and Read(C_Map.GetMapInfo, f[1])
    return type(info) == "table" and type(info.name) == "string" and info.name or nil
end

-- begun: an objective with a plain count above zero or finished; next: the first objective not finished
local function Begun(id)
    local list = C_QuestLog and ns.Read(C_QuestLog.GetQuestObjectives, id)
    local begun, nextText = false, nil
    for _, o in ipairs(type(list) == "table" and list or {}) do
        if type(o) == "table" then
            local n = o.numFulfilled
            begun = begun or o.finished == true or (Sendit.Safe.IsNumber(n) and n > 0)
            local text = o.text
            if not nextText and o.finished == false and type(text) == "string" and text ~= ""
                and not (issecretvalue and issecretvalue(text)) then
                nextText = text
            end
        end
    end
    return begun, nextText
end

function LogCheck.Get(regions)
    local level = Level()
    local green = GreenRange(level)
    local out = { ready = {}, going = {}, grey = {}, hard = {}, dungeons = {} }
    local complete = C_QuestLog and C_QuestLog.IsComplete
    for id in pairs(ns.Progress.Log()) do
        local q = ns.quests[id]
        local qLevel = q and q.questLevel
        if complete and Read(complete, id) == true then
            out.ready[#out.ready + 1] = { id = id, place = Place(id) }
        elseif qLevel and qLevel > 0 and level - qLevel > green then
            out.grey[#out.grey + 1] = { id = id, level = qLevel }
        elseif qLevel and qLevel - level >= HARD then
            out.hard[#out.hard + 1] = { id = id, level = qLevel }
        else
            local begun, nextText = Begun(id)
            if begun then out.going[#out.going + 1] = { id = id, level = qLevel or 0, next = nextText } end
        end
    end
    for _, r in ipairs(regions or {}) do
        if (r.kind == "dungeon" or r.kind == "raid") and r.level and math.abs(r.level - level) <= NEAR
            and r.open + r.active > 0 then
            out.dungeons[#out.dungeons + 1] = r
        end
    end
    table.sort(out.ready, function(a, b) return a.id < b.id end)
    table.sort(out.going, function(a, b) return a.level < b.level or (a.level == b.level and a.id < b.id) end)
    table.sort(out.grey, function(a, b) return a.level < b.level end)
    table.sort(out.hard, function(a, b) return a.level > b.level end)
    table.sort(out.dungeons, function(a, b) return a.open + a.active > b.open + b.active end)
    return out
end
