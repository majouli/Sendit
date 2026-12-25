--[[
  Sets: the set filter (State sets, account db.sets = nil | "all" | tier "0", "0.5", "1", "2", "3" | "other") - a set
  piece (client ItemSet, ns.setItems) of the picked kind is a hit when the boost's armour types and slots
  want it and, while the boost runs, when it is an upgrade. T0.5 drops nowhere: its quests take T0 pieces.
  Sets.CHOICES;  Sets.Choice() / Sets.On() / Sets.Pick(choice | nil);  Sets.Tier(setID) -> "0".."3" | nil
  Sets.Hit(itemID);  Sets.Count(d) -> hits of a dungeon;  Sets.Invalidate()   armour types, slots or the boost changed
]]
local _, ns = ...
local Sets = {}
ns.Sets = Sets
local hits, counts = {}, {}

Sets.CHOICES = { "all", "0", "0.5", "1", "2", "3", "other" }

-- classic tier sets by client ItemSet ID (names in the client's ItemSet table: Dungeon Set 1, Molten Core,
-- Blackwing Lair / Onyxia, Naxxramas; 2138-2146: Forever's copies of the Molten Core sets under new item IDs)
local TIERS = {}
for id = 181, 189 do TIERS[id] = "0" end
for id = 201, 209 do TIERS[id] = "1" end
for id = 2138, 2146 do TIERS[id] = "1" end
for id = 210, 218 do TIERS[id] = "2" end
for id = 521, 530 do TIERS[id] = "3" end

function Sets.Tier(setID) return TIERS[setID] end
function Sets.Choice() return ns.State.Get("sets") end
function Sets.On() return Sets.Choice() ~= nil end
function Sets.Invalidate()
    hits, counts = {}, {}
    if ns.Facts then ns.Facts.Bump() end
end

function Sets.Pick(choice)
    if not ns.module.db then return end
    ns.State.Set("sets", choice)
    Sets.Invalidate()
end

local function Wanted(setID, choice)
    if not setID then return false end
    local tier = TIERS[setID]
    if choice == "all" then return true end
    if choice == "other" then return tier == nil end
    if choice == "0.5" then return tier == "0" end
    return tier == choice
end

local function EquipLoc(itemID)
    local get = C_Item and C_Item.GetItemInfoInstant
    if not get then return nil end
    local ok, _, _, _, equipLoc = pcall(get, itemID)
    return ok and equipLoc or nil
end

function Sets.Hit(itemID)
    local hit = hits[itemID]
    if hit == nil then
        hit = Wanted(ns.Database.SetItem(itemID), Sets.Choice())
            and Sendit.GearSlots.Wanted(ns.module.db, EquipLoc(itemID), itemID)
            and (not ns.Boost.Active() or ns.Boost.Item(itemID) ~= nil)
        hits[itemID] = hit
    end
    return hit
end

function Sets.Count(d)
    local n = counts[d]
    if n == nil then
        local seen = {}
        n = 0
        local function Add(itemID)
            if not seen[itemID] and Sets.Hit(itemID) then seen[itemID], n = true, n + 1 end
        end
        for _, itemID in ipairs(d.drops or {}) do Add(itemID) end
        for _, boss in ipairs(d.bosses) do
            for i = 1, #boss.loot, 2 do Add(boss.loot[i]) end
        end
        counts[d] = n
    end
    return n
end
