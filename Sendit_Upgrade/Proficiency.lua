--[[
  Proficiency: which armour and weapon types a class can wear - now (the skill's spell is known) or ever (the
  class trainers' list up to level 60: classic class data). Lets a scanner drop an item before the server is asked.
  Proficiency.SKILL[classID][subclassID] = the skill's spell (client SpellName: Cloth 9078, Leather 9077, Mail 8737,
    Plate Mail 750, Shield 9116, weapon skills below)
  Proficiency.Knows(spell) -> the character has it (true when the client cannot say)
  Proficiency.Wearable(itemID) -> true | false, why ("noCompare": no slot the model rates, "unusable": never for
    this class) | nil (the client does not know the item). Only "never": a type the class learns later is wearable.
]]
local _, ns = ...
local Proficiency = {}
ns.Proficiency = Proficiency

local E = Enum or {}
local CLASS = E.ItemClass or { Weapon = 2, Armor = 4 }
local ARMOR = E.ItemArmorSubclass or { Cloth = 1, Leather = 2, Mail = 3, Plate = 4, Shield = 6 }
local WEAPON = E.ItemWeaponSubclass or {
    Axe1H = 0, Axe2H = 1, Bows = 2, Guns = 3, Mace1H = 4, Mace2H = 5, Polearm = 6, Sword1H = 7,
    Sword2H = 8, Staff = 10, Unarmed = 13, Dagger = 15, Thrown = 16, Crossbow = 18, Wand = 19,
}
Proficiency.CLASS, Proficiency.ARMOR, Proficiency.WEAPON = CLASS, ARMOR, WEAPON

Proficiency.SKILL = {
    [CLASS.Armor] = {
        [ARMOR.Cloth] = 9078, [ARMOR.Leather] = 9077, [ARMOR.Mail] = 8737, [ARMOR.Plate] = 750,
        [ARMOR.Shield] = 9116,
    },
    [CLASS.Weapon] = {
        [WEAPON.Axe1H] = 196, [WEAPON.Axe2H] = 197, [WEAPON.Bows] = 264, [WEAPON.Guns] = 266,
        [WEAPON.Mace1H] = 198, [WEAPON.Mace2H] = 199, [WEAPON.Polearm] = 200, [WEAPON.Sword1H] = 201,
        [WEAPON.Sword2H] = 202, [WEAPON.Staff] = 227, [WEAPON.Unarmed] = 15590, [WEAPON.Dagger] = 1180,
        [WEAPON.Thrown] = 2567, [WEAPON.Crossbow] = 5011, [WEAPON.Wand] = 5009,
    },
}

-- what each class can learn by level 60 (classic class trainers): heaviest armour, shields, weapon types
local W = WEAPON
local CLASSES = {
    WARRIOR = { armor = 4, shield = true, weapons = { W.Axe1H, W.Axe2H, W.Bows, W.Guns, W.Mace1H, W.Mace2H, W.Polearm,
        W.Sword1H, W.Sword2H, W.Staff, W.Unarmed, W.Dagger, W.Thrown, W.Crossbow } },
    PALADIN = { armor = 4, shield = true, weapons = { W.Axe1H, W.Axe2H, W.Mace1H, W.Mace2H, W.Polearm, W.Sword1H,
        W.Sword2H } },
    HUNTER = { armor = 3, weapons = { W.Axe1H, W.Axe2H, W.Bows, W.Guns, W.Polearm, W.Sword1H, W.Sword2H, W.Staff,
        W.Unarmed, W.Dagger, W.Thrown, W.Crossbow } },
    SHAMAN = { armor = 3, shield = true, weapons = { W.Axe1H, W.Axe2H, W.Mace1H, W.Mace2H, W.Staff, W.Unarmed,
        W.Dagger } },
    ROGUE = { armor = 2, weapons = { W.Bows, W.Guns, W.Mace1H, W.Sword1H, W.Unarmed, W.Dagger, W.Thrown, W.Crossbow } },
    DRUID = { armor = 2, weapons = { W.Mace1H, W.Mace2H, W.Staff, W.Unarmed, W.Dagger } },
    PRIEST = { armor = 1, weapons = { W.Mace1H, W.Staff, W.Dagger, W.Wand } },
    MAGE = { armor = 1, weapons = { W.Sword1H, W.Staff, W.Dagger, W.Wand } },
    WARLOCK = { armor = 1, weapons = { W.Sword1H, W.Staff, W.Dagger, W.Wand } },
}
for _, c in pairs(CLASSES) do
    c.can = {}
    for _, sub in ipairs(c.weapons) do c.can[sub] = true end
end

local legacyKnown = "IsPlayerSpell"

function Proficiency.Knows(spell)
    local fn = (C_SpellBook and C_SpellBook.IsSpellKnown) or _G[legacyKnown]
    if not fn then return true end
    local ok, known = pcall(fn, spell)
    return not ok or known == true
end

local function Class()
    local ok, _, class = pcall(UnitClass, "player")
    return ok and CLASSES[Sendit.Safe.Plain(class, "string") or ""] or nil
end

-- true when the class can never learn this type (unknown classes and types: it can)
local function Never(c, classID, sub)
    if classID == CLASS.Weapon then return Proficiency.SKILL[classID][sub] ~= nil and not c.can[sub] end
    if classID ~= CLASS.Armor then return false end
    if sub == ARMOR.Shield then return not c.shield end
    return sub >= ARMOR.Cloth and sub <= ARMOR.Plate and sub > c.armor
end

function Proficiency.Wearable(itemID)
    local get = C_Item and C_Item.GetItemInfoInstant
    if not get then return nil end
    local ok, _, _, _, equipLoc, _, classID, sub = pcall(get, itemID)
    if not ok or type(equipLoc) ~= "string" then return nil end
    if not ns.Compare.SLOTS[equipLoc] then return false, "noCompare" end
    local c = Class()
    if not c or equipLoc == "INVTYPE_CLOAK" or type(sub) ~= "number" then return true end
    if Never(c, classID, sub) then
        local skills = Proficiency.SKILL[classID]
        local spell = skills and skills[sub]
        if not (spell and Proficiency.Knows(spell)) then return false, "unusable" end  -- the client's word wins
    end
    return true
end
