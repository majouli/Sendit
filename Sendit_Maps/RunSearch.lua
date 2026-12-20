--[[
  RunSearch: what the run panel's search field matches - every word of the query (any case) somewhere in the texts
  given (Sendit.TextMatch; RunSearch.Matcher is its). An item matches by its name, type, subtype and slot in the client's language (an item the client has not
  loaded yet is asked for; RunSearch.OnItem(fn) when one arrives while a search runs).
  RunSearch.Matcher(query) -> match(...texts) -> bool | nil (an empty query: no search);  RunSearch.Item(match, itemID)
]]
local _, ns = ...
local RunSearch = {}
ns.RunSearch = RunSearch

local listeners, asked = {}, {}

RunSearch.Matcher = Sendit.TextMatch.Matcher

function RunSearch.Item(match, itemID)
    local ok, name, _, _, _, _, kind, sub, _, slot = pcall((C_Item or {}).GetItemInfo, itemID)
    if not (ok and name) then
        if not asked[itemID] and C_Item and C_Item.RequestLoadItemDataByID then
            asked[itemID] = true
            pcall(C_Item.RequestLoadItemDataByID, itemID)
        end
        return false
    end
    return match(name, kind, sub, slot and slot ~= "" and _G[slot] or nil)
end

function RunSearch.OnItem(fn) listeners[#listeners + 1] = fn end

local events = CreateFrame("Frame")
events:RegisterEvent("GET_ITEM_INFO_RECEIVED")
events:SetScript("OnEvent", function(_, _, itemID)
    if not asked[itemID] then return end
    asked[itemID] = nil
    for _, fn in ipairs(listeners) do fn(itemID) end
end)
