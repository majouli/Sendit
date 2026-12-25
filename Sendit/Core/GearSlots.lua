--[[
  GearSlots: the slot groups a gear boost filters by (Quests, Dungeons).
  Sendit.GearSlots.GROUPS = { { key, locs = { equipLoc, ... }, own = locale key | nil } }
  GearSlots.Group(equipLoc) -> key | nil;  GearSlots.Label(group, L) -> the slot's client name in the suite language or L[own]
  GearSlots.On(db, key) / Set(db, key, on)   db.boostSlots[key] = false: off
  GearSlots.ARMOR = { subclassID, ... } (cloth .. plate);  ArmorOn(db, sub) / SetArmor(db, sub, on)   db.boostArmor[sub] = false: off; never none (all off = all on)
  GearSlots.ArmorLabel(sub) -> the client's name;  GearSlots.Wanted(db, equipLoc, itemID) -> slot and armor type on
]]
local _, ns = ...
local GearSlots = {}
ns.GearSlots = GearSlots

GearSlots.GROUPS = {
    { key = "head", locs = { "INVTYPE_HEAD" } }, { key = "neck", locs = { "INVTYPE_NECK" } },
    { key = "shoulder", locs = { "INVTYPE_SHOULDER" } }, { key = "back", locs = { "INVTYPE_CLOAK" } },
    { key = "chest", locs = { "INVTYPE_CHEST", "INVTYPE_ROBE" } }, { key = "wrist", locs = { "INVTYPE_WRIST" } },
    { key = "hands", locs = { "INVTYPE_HAND" } }, { key = "waist", locs = { "INVTYPE_WAIST" } },
    { key = "legs", locs = { "INVTYPE_LEGS" } }, { key = "feet", locs = { "INVTYPE_FEET" } },
    { key = "finger", locs = { "INVTYPE_FINGER" } }, { key = "trinket", locs = { "INVTYPE_TRINKET" } },
    { key = "weapon", locs = { "INVTYPE_WEAPON", "INVTYPE_2HWEAPON", "INVTYPE_WEAPONMAINHAND" }, own = "slotWeapon" },
    { key = "offhand", locs = { "INVTYPE_WEAPONOFFHAND", "INVTYPE_SHIELD", "INVTYPE_HOLDABLE" }, own = "slotOffhand" },
    { key = "ranged", locs = { "INVTYPE_RANGED", "INVTYPE_RANGEDRIGHT", "INVTYPE_THROWN", "INVTYPE_RELIC" }, own = "slotRanged" },
}
local groupOf = {}
for _, g in ipairs(GearSlots.GROUPS) do for _, loc in ipairs(g.locs) do groupOf[loc] = g.key end end

function GearSlots.Group(equipLoc) return equipLoc and groupOf[equipLoc] end

function GearSlots.On(db, key)
    local slots = db and db.boostSlots
    return not (slots and slots[key] == false)
end

function GearSlots.Set(db, key, on)
    if not db then return end
    db.boostSlots = db.boostSlots or {}
    db.boostSlots[key] = on and true or false
end

GearSlots.ARMOR = { 1, 2, 3, 4 }
local ARMOR_CLASS = 4

-- none on (an old save) counts as all on
function GearSlots.ArmorOn(db, sub)
    local armor = db and db.boostArmor
    if not armor or armor[sub] ~= false then return true end
    for _, s in ipairs(GearSlots.ARMOR) do if armor[s] ~= false then return false end end
    return true
end

-- the last type on stays on: never none
function GearSlots.SetArmor(db, sub, on)
    if not db then return end
    local armor, any = {}, false
    for _, s in ipairs(GearSlots.ARMOR) do armor[s] = GearSlots.ArmorOn(db, s) end
    armor[sub] = on and true or false
    for _, s in ipairs(GearSlots.ARMOR) do any = any or armor[s] end
    if any then db.boostArmor = armor end
end

function GearSlots.ArmorLabel(sub) return ns.Locale.SubClass(ARMOR_CLASS, sub) or tostring(sub) end

-- cloaks are cloth in the client data but every wearer takes them
local function ArmorWanted(db, equipLoc, itemID)
    if not itemID or equipLoc == "INVTYPE_CLOAK" or not (C_Item and C_Item.GetItemInfoInstant) then return true end
    local _, _, _, _, _, classID, sub = C_Item.GetItemInfoInstant(itemID)
    if classID ~= ARMOR_CLASS or not sub or sub < 1 or sub > 4 then return true end
    return GearSlots.ArmorOn(db, sub)
end

-- an item in no group (a bag, a quest item) always counts
function GearSlots.Wanted(db, equipLoc, itemID)
    local key = GearSlots.Group(equipLoc)
    return (key == nil or GearSlots.On(db, key)) and ArmorWanted(db, equipLoc, itemID)
end

function GearSlots.Label(g, L)
    if g.own then return L[g.own] end
    return ns.Locale.Global(g.locs[1]) or g.key
end
