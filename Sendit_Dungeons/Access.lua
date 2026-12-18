--[[
  Access: what it takes to get into an instance - hand data (classic dungeon knowledge; quest and item IDs checked
  against the suite's quest data: each quest rewards that key), names from the client and the "quests" service.
  Access.Of(mapID) -> { key = itemID | nil, quests = { questID, ... } } | nil
  Access.Lines(mapID) -> { text, ... } | nil   "Key: Shadowforge Key", "Quest: Dark Iron Legacy" in the suite's language
]]
local _, ns = ...
local L = ns.L
local Access = {}
ns.Access = Access

local DATA = {
    [230] = { key = 11000, quests = { 3802 } },          -- Blackrock Depths: Shadowforge Key from Dark Iron Legacy
    [289] = { key = 13704, quests = { 5505, 5511 } },    -- Scholomance: Skeleton Key (Alliance, Horde)
    [249] = { key = 16309, quests = { 6502, 6602 } },    -- Onyxia's Lair: Drakefire Amulet (Alliance, Horde)
    [409] = { quests = { 7848 } },                       -- Molten Core: Attunement to the Core
    [469] = { quests = { 7761 } },                       -- Blackwing Lair: Blackhand's Command
    [533] = { quests = { 9121, 9122, 9123 } },           -- Naxxramas: The Dread Citadel (by Argent Dawn standing)
}

function Access.Of(mapID) return DATA[mapID] end

local function ItemName(id)
    local api = C_Item or {}
    local name = Sendit.Safe.Plain(Sendit.Safe.Call(api.GetItemNameByID, id), "string")
    if not name and api.RequestLoadItemDataByID then pcall(api.RequestLoadItemDataByID, id) end
    return name
end

local function QuestName(id)
    local svc = Sendit.Service("quests")
    local name = svc and svc.Name and svc.Name(id)
    if type(name) ~= "string" or name == "" then
        local log = C_QuestLog or {}
        name = Sendit.Safe.Plain(Sendit.Safe.Call(log.GetTitleForQuestID, id), "string")
    end
    return name ~= "" and name or nil
end

function Access.Lines(mapID)
    local a = DATA[mapID]
    if not a then return nil end
    local out = {}
    local key = a.key and ItemName(a.key)
    if key then out[#out + 1] = L.accessKey:format(key) end
    local seen = {}
    for _, id in ipairs(a.quests or {}) do
        local name = QuestName(id)
        if name and not seen[name] then
            seen[name] = true
            out[#out + 1] = L.accessQuest:format(name)
        end
    end
    return #out > 0 and out or nil
end
