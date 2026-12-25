--[[
  ZoneLoot: quests worth having around the player, for the zone card (ZoneHints). Worth having: a reward with a
  proven use plain gear figures do not show and that this character does not own yet (bags and bank) - a mount or a
  key (the client's item class, RewardKinds) or an item of SPECIAL (its use from the item data); fixed or a choice.
  Never for its quality colour, class mask or name alone; an item count the client does not answer plainly keeps
  it quiet. Gear that makes the character stronger is ZoneGear's.
  Two cases on the map entered:
    take  - such a quest whose giver stands here and that this character can take now;
    chain - a step of a chain not started yet happens here (its objective, giver or turn-in), a step of its way
            (Plan) gives such a reward, its start can be taken now and the step here fits the level.
  Not grey: a quest more than GREY levels below the player is left out.
  ZoneLoot.Worth(id) -> itemID, why ("mount" | "key" | SPECIAL's) of the reward worth having | nil
  ZoneLoot.Find(map, level) -> list: { what = "take", id, item, why } first, then
    { what = "chain", id, at = "t" | "g" | "f", elite, start, goal, item, why }
  ZoneLoot.Here(map) -> { { id, kind = "g" | "t" | "f", elite } } the quests with a place on that map
  ZoneLoot.Takeable(id, level) -> bool (giver known or not: the quest itself can be taken now)
]]
local _, ns = ...
local ZoneLoot = {}
ns.ZoneLoot = ZoneLoot
local GREY, AHEAD = 6, 3  -- levels below the player a quest still counts; levels above for a chain's step here
local KINDS = { "mount", "key" }
-- items whose use the gear figures miss; value: the reason's text key (HintTexts)
local SPECIAL = {
    [11122] = "speed",  -- Carrot on a Stick: trinket, mount speed while equipped (classic server data: spell 13587)
}
local byMap  -- UiMapID -> { { id, kind } }

local function Index()
    if byMap then return byMap end
    byMap = {}
    for id, spots in pairs(ns.places or {}) do
        for _, kind in ipairs({ "g", "t", "f" }) do
            local spot = spots[kind]
            if spot then
                local list = byMap[spot[1]] or {}
                byMap[spot[1]] = list
                list[#list + 1] = { id = id, kind = kind, elite = kind == "t" and spot[4] == 1 }
            end
        end
    end
    return byMap
end

local function Owned(item)
    local count = ns.Read(C_Item and C_Item.GetItemCount, item, true)
    if not Sendit.Safe.IsNumber(count) then return true end  -- not answered plainly: quiet
    return count > 0
end

local function Why(item)
    if SPECIAL[item] then return SPECIAL[item] end
    for _, kind in ipairs(KINDS) do
        if ns.RewardKinds.Is(item, kind) then return kind end
    end
    return nil
end

function ZoneLoot.Worth(id)
    local r = ns.quests[id] and ns.quests[id].rewards
    if not r then return nil end
    for _, list in ipairs({ r.items or {}, r.choice or {} }) do
        for _, e in ipairs(list) do
            local why = e.itemId and Why(e.itemId)
            if why and not Owned(e.itemId) then return e.itemId, why end
        end
    end
    return nil
end

local function Taken(id)
    local s = ns.Progress.State(id)
    return s == "done" or s == "active" or ns.Eligibility.Implied(id)
end

local function NotGrey(id, level)
    local q = ns.quests[id]
    return not (q and q.questLevel and q.questLevel > 0 and q.questLevel < level - GREY)
end

function ZoneLoot.Takeable(id, level)
    local q = ns.quests[id]
    return q ~= nil and (q.requiredLevel or 1) <= level and NotGrey(id, level) and ns.Released.Quest(id)
        and ns.Eligibility.Counts(id) and ns.Style.Show(id, ns.Database.Prerequisites(id)) == "next"
end

local function Chain(entry, level)
    local q = ns.quests[entry.id]
    if not q or Taken(entry.id) or (q.questLevel or 0) > level + AHEAD then return nil end
    local goal = ns.Plan.Goal(entry.id)
    local path = ns.Plan.Path(goal)
    local onPath, item, why = false, nil, nil
    for _, row in ipairs(path) do
        if Taken(row.id) then return nil end  -- started: the guide and the chain view lead on
        onPath = onPath or row.id == entry.id
        if not item then item, why = ZoneLoot.Worth(row.id) end
    end
    local start = path[1] and path[1].id
    if not onPath or not item or not start or (start == entry.id and entry.kind == "g") then return nil end
    if not ZoneLoot.Takeable(start, level) then return nil end
    return { what = "chain", id = entry.id, at = entry.kind, elite = entry.elite, start = start, goal = goal, item = item,
        why = why }
end

function ZoneLoot.Find(map, level)
    local takes, chains, goals = {}, {}, {}
    for _, entry in ipairs(Index()[map] or {}) do
        if entry.kind == "g" and ZoneLoot.Takeable(entry.id, level) then
            local item, why = ZoneLoot.Worth(entry.id)
            if item then takes[#takes + 1] = { what = "take", id = entry.id, item = item, why = why } end
        end
    end
    local taking = {}
    for _, t in ipairs(takes) do taking[t.id] = true end
    for _, entry in ipairs(Index()[map] or {}) do
        if not taking[entry.id] then
            local hint = Chain(entry, level)
            if hint and not goals[hint.goal] and not taking[hint.start] then
                goals[hint.goal] = true
                chains[#chains + 1] = hint
            end
        end
    end
    local function Level(h) return ns.quests[h.id].questLevel or 0 end
    table.sort(takes, function(a, b) return Level(a) > Level(b) or (Level(a) == Level(b) and a.id < b.id) end)
    table.sort(chains, function(a, b)
        if a.elite ~= b.elite then return a.elite end
        return Level(a) > Level(b) or (Level(a) == Level(b) and a.id < b.id)
    end)
    for _, c in ipairs(chains) do takes[#takes + 1] = c end
    return takes
end

function ZoneLoot.Here(map) return Index()[map] or {} end

function ZoneLoot.Reset() byMap = nil end  -- tests: places swapped
