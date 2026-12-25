--[[
  RewardKinds: what a quest gives besides gear, by the client's item class (never by the item's name, so every
  language finds the same): bags (and quivers), mounts, pets, recipes, keys, consumables. Fixed and choice rewards
  both count. The class comes from GetItemInfoInstant (no item cache needed); an unknown answer is no kind.
  RewardKinds.KINDS = { "bag", "mount", "pet", "recipe", "key", "consumable" }
  RewardKinds.Has(id, kind) -> bool;  RewardKinds.Is(itemID, kind) -> bool
]]
local _, ns = ...
local RewardKinds = {}
ns.RewardKinds = RewardKinds
RewardKinds.KINDS = { "bag", "mount", "pet", "recipe", "key", "consumable" }

local CLASS = { [0] = "consumable", [1] = "bag", [9] = "recipe", [11] = "bag", [13] = "key" }
local MISC, MISC_CLASS = { [2] = "pet", [5] = "mount" }, 15  -- miscellaneous: companion pets, mounts
local kinds = {}  -- item ID -> kind | false

local legacyInstant = "GetItemInfoInstant"
local function Kind(item)
    if kinds[item] ~= nil then return kinds[item] end
    local get = (C_Item and C_Item.GetItemInfoInstant) or _G[legacyInstant]
    if not get then return false end
    local ok, _, _, _, _, _, class, sub = pcall(get, item)  -- seven values: more than ns.Read passes on
    local N = Sendit.Safe.IsNumber
    if not ok or not N(class) then return false end  -- not answered: asked again next time
    sub = N(sub) and sub or nil
    local kind = (class == MISC_CLASS and MISC[sub]) or CLASS[class] or false
    kinds[item] = kind
    return kind
end

function RewardKinds.Is(item, kind) return Kind(item) == kind end

function RewardKinds.Has(id, kind)
    local r = ns.quests[id] and ns.quests[id].rewards
    if not r then return false end
    for _, list in ipairs({ r.items or {}, r.choice or {} }) do
        for _, e in ipairs(list) do
            if e.itemId and RewardKinds.Is(e.itemId, kind) then return true end
        end
    end
    return false
end
