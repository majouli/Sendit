--[[
  ZoneGear: quest rewards on the map entered that make this character stronger, for the zone card (ZoneHints).
  Only the few quests with a step right here are rated (ZoneLoot.Here): one to take whose giver stands here
  (ZoneLoot.Takeable) and one in the log whose turn-in is here; never a global scan. Each reward item (fixed and
  choice) is rated by Sendit Upgrade (Service "upgrade", Sendit.ItemRatings): the whole character's gain in the
  rated spec's main metric, an item above the level or worn already gains nothing. A quest counts with its best
  item when that gain reaches MIN % or the gear boost's higher threshold. Without the service: nothing.
  Results hold for one map; another map, gear, level or spec (the service's OnChange) drop them.
  ZoneGear.Rate(map, level, done) -> true when a rating started (done() once it ends, at the latest after WAIT s;
    a later Rate replaces it, its done never runs); false: nothing to rate or already rated for this map
  ZoneGear.Find(map) -> { { what = "gear", id, kind = "g" | "f", item, pct, label, choice } } best first | {}
]]
local _, ns = ...
local ZoneGear = {}
ns.ZoneGear = ZoneGear
local MIN = 2      -- % of the whole character: a hint below it stays in the gear boost (proposed test value)
local WAIT = 10    -- s the card waits for the ratings at most
local Ratings = Sendit.ItemRatings.New("zonehints")
local ratedMap, candidates, subscribed, current = nil, {}, false, nil

local function Service() return Sendit.Service("upgrade") end

local function Threshold() return math.max(MIN, ns.Boost.Min()) end

-- quest -> { kind, items, fixed } for the quests with a step here
local function Candidates(map, level)
    local out = {}
    for _, entry in ipairs(ns.ZoneLoot.Here(map)) do
        local id, kind = entry.id, nil
        local state = ns.Progress.State(id)
        if entry.kind == "g" and state ~= "active" and state ~= "done" and ns.ZoneLoot.Takeable(id, level) then
            kind = "g"
        elseif entry.kind == "f" and state == "active" then
            kind = "f"
        end
        local r = kind and ns.quests[id].rewards
        if r and not out[id] then
            local items, fixed = {}, {}
            for _, e in ipairs(r.items or {}) do
                items[#items + 1], fixed[e.itemId] = e.itemId, true
            end
            for _, e in ipairs(r.choice or {}) do items[#items + 1] = e.itemId end
            if #items > 0 then out[id] = { kind = kind, items = items, fixed = fixed } end
        end
    end
    return out
end

local function Subscribe(svc)
    if subscribed or not svc.OnChange then return end
    subscribed = true
    svc.OnChange(function() ratedMap = nil end)
end

function ZoneGear.Rate(map, level, done)
    local svc = Service()
    if not svc or not map or not level then return false end
    if ratedMap == map then return false end
    Subscribe(svc)
    candidates = Candidates(map, level)
    local items = {}
    for _, c in pairs(candidates) do
        for _, item in ipairs(c.items) do items[#items + 1] = item end
    end
    ratedMap = map
    if #items == 0 then return false end
    local mine = {}  -- a later Rate restarts the shared Ratings: this call's timer and callback then do nothing
    current = mine
    local function Once()
        if current ~= mine then return end
        current = nil
        Ratings.Stop()
        if done then done() end
    end
    C_Timer.After(WAIT, Once)
    Ratings.Start(items, nil, Once)
    return true
end

function ZoneGear.Find(map)
    if map ~= ratedMap or not Service() then return {} end
    local min, out = Threshold(), {}
    for id, c in pairs(candidates) do
        local state, best = ns.Progress.State(id), nil
        local moved = c.kind == "g" and (state == "active" or state == "done") or c.kind == "f" and state ~= "active"
        for _, item in ipairs(moved and {} or c.items) do  -- moved: taken or turned in since it was rated
            local r = Ratings.Get(item)
            if r and r.pct >= min and (not best or r.pct > best.pct) then
                best = { what = "gear", id = id, kind = c.kind, item = item, pct = r.pct, label = r.label,
                    choice = not c.fixed[item] }
            end
        end
        out[#out + 1] = best
    end
    table.sort(out, function(a, b) return a.pct > b.pct or (a.pct == b.pct and a.id < b.id) end)
    return out
end
