--[[
  Bis: an item's place among the best of its kind of slot, per spec, at level 60 (Data/BisRanks.lua: generated
  offline with this module's own model - a level-60 reference character, the items the server had, from
  dungeons, quests, crafting, reputation and the raids open then).
  Bis.Ranks(itemID, class) -> { { key = specKey, rank } } in the class's spec order | nil
  Bis.Text(itemID, class, ownKey) -> "#1 Fury · #3 Arms" (the rated spec first) | nil
]]
local _, ns = ...
local Bis = {}
ns.Bis = Bis

function Bis.Ranks(itemID, class)
    local byClass = ns.bisRanks and ns.bisRanks[class]
    local order = ns.Specs[class] and ns.Specs[class].order
    if not (byClass and order and type(itemID) == "number") then return nil end
    local out = {}
    for _, key in ipairs(order) do
        local rank = byClass[key] and byClass[key][itemID]
        if rank then out[#out + 1] = { key = key, rank = rank } end
    end
    return #out > 0 and out or nil
end

function Bis.Text(itemID, class, ownKey)
    local ranks = Bis.Ranks(itemID, class)
    if not ranks then return nil end
    table.sort(ranks, function(a, b)
        if (a.key == ownKey) ~= (b.key == ownKey) then return a.key == ownKey end
        return a.rank < b.rank
    end)
    local parts = {}
    for _, r in ipairs(ranks) do parts[#parts + 1] = ("#%d %s"):format(r.rank, ns.L.specs[r.key] or r.key) end
    return table.concat(parts, " · ")
end
