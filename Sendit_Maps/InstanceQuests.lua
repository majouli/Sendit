--[[
  InstanceQuests: this character's quests inside an instance, at their places on its map (Data/QuestSpots.lua, the
  classic server's spawns; for objectives the data lacks, the spots learned while playing - QuestLearn): a quest it can take ("open") at its giver, one done ("ready") at its turn-in, one in the
  log ("active") at the places of each objective not done yet (a creature or object to kill or use, who drops an
  item) - only a quest the character follows (QuestTrack), while the profile's questGoals is on. The log's objectives match by kind and number: its n-th "monster" objective is the quest's n-th creature.
  States from the "quests" service (ForInstance). Each place on the level of the walk floor at its height (nil while
  the walk data is not there: every level).
  InstanceQuests.Of(id) -> { { quest, name, state, kind = "give" | "turn" | "goal", x, y (map pixels), z, level | nil,
    text (the log's objective line) | nil, count (spawns there), npc (the creature there); a goal also: target ("monster" |
    "object" | "item"), item | nil, chance (% its dropper gives it) | nil, colour (the quest's number among the followed) }, ... }
    (kept until the quest log changes);  InstanceQuests.Changed() drops what is kept
]]
local _, ns = ...
local InstanceQuests = {}
ns.InstanceQuests = InstanceQuests

local cache = {}

-- the log's objectives of a quest: { [kind] = { [n] = { text, finished } } }
local function Objectives(quest)
    local api = C_QuestLog and C_QuestLog.GetQuestObjectives
    local ok, list = pcall(api or error, quest)
    local out = {}
    for _, o in ipairs(ok and type(list) == "table" and list or {}) do
        local kind = o.type == "monster" and "monster" or (o.type == "object" and "object" or (o.type == "item" and "item"))
        if kind then
            out[kind] = out[kind] or {}
            out[kind][#out[kind] + 1] = { text = o.text, finished = o.finished == true }
        end
    end
    return out
end

local function Place(id, map, wx, wy, z)
    local a = map.w2p
    local x, y = a[1] * wx + a[2] * wy + a[3], a[4] * wx + a[5] * wy + a[6]
    local g = ns.Route.Ready(id)  -- never a decode while the map paints: every level until it is ready
    local n = g and ns.Route.Near(g, 0, x, y, z)
    return x, y, n and g.level[n] or nil
end

function InstanceQuests.Of(id)
    if cache[id] then return cache[id] end
    local out = {}
    local spots, learned, map = ns.questSpots and ns.questSpots[id], ns.QuestLearn and ns.QuestLearn.Of(id), ns.maps[id]
    local svc = Sendit.Service("quests")
    local list = (spots or learned) and map and map.w2p and svc and svc.ForInstance and svc.ForInstance(id)
    local goals, followed = ns.module.profile == nil or ns.module.profile.questGoals ~= false, 0
    for _, q in ipairs(list or {}) do
        local s, more = spots and spots[q.id], learned and learned[q.id]
        if more then  -- the learned spots join the data's (an objective the data has keeps its own)
            local o = {}
            for _, r in ipairs(s and s.o or {}) do o[#o + 1] = r end
            for _, r in ipairs(more.o or {}) do
                local known = false
                for _, k in ipairs(s and s.o or {}) do if k[1] == r[1] and k[2] == r[2] then known = true end end
                if not known then o[#o + 1] = r end
            end
            s = { g = s and s.g or {}, f = s and s.f or {}, o = o }
        end
        local function Add(kind, p, extra)
            local x, y, level = Place(id, map, p[1], p[2], p[3])
            local e = { quest = q.id, name = q.name, state = q.state, kind = kind, x = x, y = y, z = p[3], level = level }
            for k, v in pairs(extra or {}) do e[k] = v end
            out[#out + 1] = e
        end
        if s and q.state == "open" then for _, p in ipairs(s.g) do Add("give", p) end end
        if s and q.state == "ready" then for _, p in ipairs(s.f) do Add("turn", p) end end
        if s and q.state == "active" and goals and ns.QuestTrack.Is(q.id) then
            local log = Objectives(q.id)
            followed = followed + 1
            for _, o in ipairs(s.o) do
                local line = log[o[1]] and log[o[1]][o[2]]
                if not (line and line.finished) then
                    Add("goal", { o[4], o[5], o[6] }, { text = line and line.text, count = o[7], npc = o[8] ~= 0 and o[8] or nil,
                        item = o[1] == "item" and o[3] or nil, chance = (o[9] or 0) > 0 and o[9] or nil,
                        target = o[1], colour = followed })
                end
            end
        end
    end
    cache[id] = out
    return out
end

local events = CreateFrame("Frame")
for _, e in ipairs({ "QUEST_ACCEPTED", "QUEST_TURNED_IN", "QUEST_REMOVED", "QUEST_LOG_UPDATE", "PLAYER_LEVEL_UP" }) do
    events:RegisterEvent(e)
end
events:SetScript("OnEvent", function() cache = {} end)

function InstanceQuests.Changed() cache = {} end
