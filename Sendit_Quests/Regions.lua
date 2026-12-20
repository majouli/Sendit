--[[
  Regions: the overview's places - each group of this character's possible quests (a zone, an instance,
  a category such as a class or profession) with its progress and what can be done now.
  open = can be taken now (not done, every known earlier quest done, required level reached);
  ready = in the log and complete (turn it in); level = the median quest level, low / high the 10th / 90th
  percentile (a stray low-level quest of a place must not stretch its range).
  Regions.List() -> { { key, name, kind = "zone" | "dungeon" | "raid" | "category", total, done, open, ready, active,
                        low, high, level } }  - not sorted
  Regions.Sorted(list, level) -> the list: open work near the character's level first, finished last
]]
local _, ns = ...
local Regions = {}
ns.Regions = Regions
local Read = ns.Read

local function Level()
    local level = Read(UnitLevel, "player")
    return Sendit.Safe.IsNumber(level) and level or 1
end

local function Kind(key)
    local instance = ns.groupKinds and ns.groupKinds[key]
    if instance then return instance end
    return key:match("^area:") and "zone" or "category"
end

local function Complete(id)
    local api = C_QuestLog and C_QuestLog.IsComplete
    return api and Read(api, id) == true
end

function Regions.List()
    local level, byKey = Level(), {}
    for _, id in ipairs(ns.Stats.Mine()) do
        ns.Tally.Step()
        if ns.Stats.Possible(id) then
            local key = ns.Database.GroupKey(id)
            if key ~= "ungrouped" then
                local r = byKey[key]
                if not r then
                    r = { key = key, kind = Kind(key), total = 0, done = 0, open = 0, ready = 0, active = 0, levels = {} }
                    byKey[key] = r
                end
                local q, state = ns.quests[id], ns.Progress.State(id)
                r.total = r.total + 1
                if q.questLevel and q.questLevel > 0 then r.levels[#r.levels + 1] = q.questLevel end
                if state == "done" then r.done = r.done + 1
                elseif state == "active" then
                    r.active = r.active + 1
                    if Complete(id) then r.ready = r.ready + 1 end
                elseif ns.Style.Show(id, ns.Database.Prerequisites(id)) == "next"
                    and (q.requiredLevel or 1) <= level then
                    r.open = r.open + 1
                end
            end
        end
    end
    local out = {}
    for key, r in pairs(byKey) do
        table.sort(r.levels)
        local n = #r.levels
        r.low, r.high = r.levels[math.max(1, math.ceil(n * 0.1))], r.levels[math.max(1, math.ceil(n * 0.9))]
        r.level = n > 0 and r.levels[math.ceil(n / 2)] or nil
        r.levels = nil
        r.name = ns.Database.GroupName(key)
        out[#out + 1] = r
    end
    return out
end

-- open work first (turn-ins, then takeable quests near the level), then the rest by level, finished last
function Regions.Sorted(list, level)
    level = level or Level()
    local function Rank(r)
        if r.done >= r.total then return 3 end
        if r.ready > 0 or r.open > 0 then return 1 end
        return 2
    end
    table.sort(list, function(a, b)
        local ra, rb = Rank(a), Rank(b)
        if ra ~= rb then return ra < rb end
        local da, db = math.abs((a.level or 0) - level), math.abs((b.level or 0) - level)
        if ra == 1 and da ~= db then return da < db end
        if (a.level or 0) ~= (b.level or 0) then return (a.level or 0) < (b.level or 0) end
        return a.name < b.name
    end)
    return list
end
