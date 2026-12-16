--[[
  Missing: loot items the server says it does not have (GET_ITEM_INFO_RECEIVED success false) -
  kept in SenditDungeonsSeen.missing[itemID] = true for tools/gen_dungeons.py, cleared when the
  server answers it after all. Only items of our loot data.
  Missing.Is(itemID);  Missing.Received(itemID, success)
]]
local _, ns = ...
local Missing = {}
ns.Missing = Missing
local loot

local function Store()
    SenditDungeonsSeen = type(SenditDungeonsSeen) == "table" and SenditDungeonsSeen or {}
    SenditDungeonsSeen.missing = SenditDungeonsSeen.missing or {}
    return SenditDungeonsSeen.missing
end

local function Ours(itemID)
    if not loot then
        loot = {}
        for _, d in ipairs(ns.Database.All()) do
            for _, itemID in ipairs(d.drops or {}) do loot[itemID] = true end
            for _, b in ipairs(d.bosses) do
                for i = 1, #b.loot, 2 do loot[b.loot[i]] = true end
            end
        end
    end
    return loot[itemID] == true
end

function Missing.Is(itemID)
    return type(SenditDungeonsSeen) == "table" and type(SenditDungeonsSeen.missing) == "table"
        and SenditDungeonsSeen.missing[itemID] == true
end

function Missing.Received(itemID, success)
    if type(itemID) ~= "number" or (issecretvalue and (issecretvalue(itemID) or issecretvalue(success))) then return end
    if not Ours(itemID) then return end
    if success == false then
        Store()[itemID] = true
    elseif success and Missing.Is(itemID) then
        Store()[itemID] = nil
    end
end

local events = CreateFrame("Frame")
events:RegisterEvent("GET_ITEM_INFO_RECEIVED")
events:SetScript("OnEvent", function(_, _, itemID, success) Missing.Received(itemID, success) end)
