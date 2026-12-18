--[[
  Wearable: whether the character has the proficiency for an armor or weapon item - for auction
  data without the client's "usable" flag (the web data). Proficiency = the skill's spell (Proficiency.SKILL).
  Subclasses without a skill (misc armor, relics, misc weapons) count as wearable.
  Wearable.Can(itemID) -> bool
  Wearable.Types() -> { armor = { type }, weapons = { type } }: the armor and weapon types the character
    can use, type = { key = "class:subclass", name = client subclass name in the suite language }; shields sit with the weapons
  Wearable.TypeKey(itemID, equipLoc) -> "class:subclass" | nil (no type: cloaks are cloth for every class)
]]
local _, ns = ...
local Wearable = {}
ns.AuctionWearable = Wearable

local P = ns.Proficiency
local CLASS, ARMOR, WEAPON = P.CLASS, P.ARMOR, P.WEAPON
local SKILL, Knows = P.SKILL, P.Knows

function Wearable.Can(itemID)
    local _, _, _, _, _, classID, subclassID = C_Item.GetItemInfoInstant(itemID)
    local skills = classID and SKILL[classID]
    local spell = skills and subclassID and skills[subclassID]
    return spell == nil or Knows(spell)
end

local ARMOR_ORDER = { ARMOR.Cloth, ARMOR.Leather, ARMOR.Mail, ARMOR.Plate }
local WEAPON_ORDER = {
    WEAPON.Axe1H, WEAPON.Mace1H, WEAPON.Sword1H, WEAPON.Dagger, WEAPON.Unarmed, WEAPON.Axe2H, WEAPON.Mace2H,
    WEAPON.Sword2H, WEAPON.Polearm, WEAPON.Staff, WEAPON.Bows, WEAPON.Crossbow, WEAPON.Guns, WEAPON.Thrown,
    WEAPON.Wand,
}

local legacySubName = "GetItemSubClassInfo"

local function Name(classID, subclassID)
    local own = Sendit.Locale.SubClass(classID, subclassID)
    if own then return own end
    local fn = (C_Item and C_Item.GetItemSubClassInfo) or _G[legacySubName]
    local ok, name = pcall(fn, classID, subclassID)
    return ok and type(name) == "string" and name ~= "" and name or (classID .. ":" .. subclassID)
end

local function Add(list, classID, subclassID)
    if Knows(SKILL[classID][subclassID]) then
        list[#list + 1] = { key = classID .. ":" .. subclassID, name = Name(classID, subclassID) }
    end
end

function Wearable.Types()
    local armor, weapons = {}, {}
    for _, sub in ipairs(ARMOR_ORDER) do Add(armor, CLASS.Armor, sub) end
    for _, sub in ipairs(WEAPON_ORDER) do Add(weapons, CLASS.Weapon, sub) end
    Add(weapons, CLASS.Armor, ARMOR.Shield)
    return { armor = armor, weapons = weapons }
end

function Wearable.TypeKey(itemID, equipLoc)
    if equipLoc == "INVTYPE_CLOAK" then return nil end
    local _, _, _, _, _, classID, subclassID = C_Item.GetItemInfoInstant(itemID)
    local skills = classID and SKILL[classID]
    if not (skills and subclassID and skills[subclassID]) then return nil end
    return classID .. ":" .. subclassID
end
