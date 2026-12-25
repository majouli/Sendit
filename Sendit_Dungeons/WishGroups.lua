--[[
  WishGroups: a character's wishlist grouped for its page, no frames - each item once, at its likeliest source
  (Sources: biggest chance first), grouped by dungeon (level order) and boss (its number; the instance's own drops
  last); items no dungeon drops (the data changed) in one last group. Each row is the source's Database.Loot row
  (chance and what it rests on) plus owned = the character has it (Wishlist.Owned: bags, bank, worn).
  WishGroups.Of([char]) -> { { d = dungeon, bosses = { { boss = card, index = number | nil, rows = { row, ... } },
    ... } }, ... }, other (rows | nil), count, owned
]]
local _, ns = ...
local DB = ns.Database
local WishGroups = {}
ns.WishGroups = WishGroups

local function Row(boss, itemID)
    for _, row in ipairs(DB.Loot(boss)) do
        if row[1] == itemID then return { row[1], row[2], row[3], row[4] } end
    end
    return { itemID, 0, "unknown" }
end

local function Sorted(byDungeon)
    local out = {}
    for _, d in ipairs(DB.All()) do
        local bosses = byDungeon[d]
        if bosses then
            local list = {}
            for _, b in pairs(bosses) do list[#list + 1] = b end
            table.sort(list, function(a, b) return (a.index or math.huge) < (b.index or math.huge) end)
            out[#out + 1] = { d = d, bosses = list }
        end
    end
    return out
end

function WishGroups.Of(char)
    local byDungeon, other, count, owned = {}, nil, 0, 0
    for _, itemID in ipairs(ns.Wishlist.All(char)) do
        local s = (ns.Sources.Of(itemID) or {})[1]
        local row = s and Row(s.boss, itemID) or { itemID, 0, "unknown" }
        row.owned = ns.Wishlist.Owned(itemID) == true
        count = count + 1
        if row.owned then owned = owned + 1 end
        if s then
            local bosses = byDungeon[s.dungeon] or {}
            byDungeon[s.dungeon] = bosses
            local group = bosses[s.boss] or { boss = s.boss, index = s.index, rows = {} }
            bosses[s.boss] = group
            group.rows[#group.rows + 1] = row
        else
            other = other or {}
            other[#other + 1] = row
        end
    end
    return Sorted(byDungeon), other, count, owned
end
