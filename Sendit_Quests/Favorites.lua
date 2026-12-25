--[[
  Favorites: quests the player marked to keep in view (right click in the journal); per character.
  SenditQuestsFavorites (per character) = { [questID] = true }
  Favorites.Is(id) -> bool;  Favorites.Toggle(id) -> now marked;  Favorites.Count() -> number marked
  Favorites.Mark(text, id) -> text with a star first when marked;  Favorites.STAR: the star as inline texture
]]
local _, ns = ...
local Favorites = {}
ns.Favorites = Favorites
local STAR = "|TInterface\\TargetingFrame\\UI-RaidTargetingIcon_1:16:16|t "
Favorites.STAR = STAR

local function Store()
    if type(SenditQuestsFavorites) ~= "table" then SenditQuestsFavorites = {} end
    return SenditQuestsFavorites
end

function Favorites.Is(id)
    return Store()[id] == true
end

function Favorites.Toggle(id)
    local store = Store()
    store[id] = not store[id] or nil
    return store[id] == true
end

function Favorites.Count()
    local n = 0
    for _ in pairs(Store()) do n = n + 1 end
    return n
end

function Favorites.Mark(text, id)
    return Favorites.Is(id) and (STAR .. text) or text
end
