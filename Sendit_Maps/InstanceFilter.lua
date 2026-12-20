--[[
  InstanceFilter: which instances the map window's list shows. The search: every word of it somewhere in the
  instance's name, else in the name of one of its bosses, one of its items (name, type, slot - RunSearch.Item) or one
  of its quests - with the instance's name (so "blackrock shoulders" finds the shoulders of both Blackrocks); items
  only from MIN_ITEM letters on. The filters each narrow it (all set: every one must hold). What it knows of an
  instance it asks the facts given (InstanceFacts in the game).
  InstanceFilter.Apply(entries, query, on, facts) -> { { raid = false, rows }, { raid = true, rows } } (dungeons first)
    entries: Catalog.List();  query: the search text;  on = { level, reals, quests } = true when set
    facts: Bosses(id), Items(id), Quests(id), Fits(entry), Reals(id) (see InstanceFacts), Item(match, itemID) -> bool
    rows = { { entry, boss = { npc, name } | nil, items = { { item, npc }, ... } | nil, quest = name | nil } }:
    what the search found when the instance's name did not hold every word - a boss, else items, else a quest
  InstanceFilter.Active(query, on) -> boolean   a search or a filter narrows the list
  InstanceFilter.FILTERS: the filters' keys in their order
]]
local _, ns = ...
local InstanceFilter = {}
ns.InstanceFilter = InstanceFilter

InstanceFilter.FILTERS = { "level", "reals", "quests" }
local MIN_ITEM = 3

local function Searching(query) return (query or ""):find("%S") ~= nil end

function InstanceFilter.Active(query, on)
    if Searching(query) then return true end
    for _, key in ipairs(InstanceFilter.FILTERS) do if on and on[key] then return true end end
    return false
end

local function InLog(quests)
    for _, q in ipairs(quests) do if q.log then return true end end
    return false
end

local function Passes(e, on, facts)
    if on.level and not facts.Fits(e) then return false end
    if on.reals and not ((facts.Reals(e.id) or 0) > 0) then return false end
    if on.quests and not InLog(facts.Quests(e.id)) then return false end
    return true
end

-- the row of an instance the search finds | nil
local function Found(e, match, items, facts)
    if not match or match(e.name) then return { entry = e } end
    for _, b in ipairs(facts.Bosses(e.id)) do
        if match(e.name, b.name) then return { entry = e, boss = b } end
    end
    if items then
        local hits = {}
        local function Within(...) return match(e.name, ...) end
        for _, it in ipairs(facts.Items(e.id)) do
            if facts.Item(Within, it.item) then hits[#hits + 1] = it end
        end
        if #hits > 0 then return { entry = e, items = hits } end
    end
    for _, q in ipairs(facts.Quests(e.id)) do
        if match(e.name, q.name) then return { entry = e, quest = q.name } end
    end
end

function InstanceFilter.Apply(entries, query, on, facts)
    on = on or {}
    local match = Searching(query) and ns.RunSearch.Matcher(query) or nil
    local items = match and #((query or ""):gsub("%s", "")) >= MIN_ITEM
    local dungeons, raids = { raid = false, rows = {} }, { raid = true, rows = {} }
    for _, e in ipairs(entries) do
        local row = Passes(e, on, facts) and Found(e, match, items, facts)
        if row then
            local rows = e.raid and raids.rows or dungeons.rows
            rows[#rows + 1] = row
        end
    end
    return { dungeons, raids }
end
