--[[
  RunSearch: what the run panel's search field matches - every word of the query (any case) somewhere in the texts
  given (RunSearch.Lower: lower case for the suite's languages). An item matches by its name, type, subtype and slot in the client's language (an item the client has not
  loaded yet is asked for; RunSearch.OnItem(fn) when one arrives while a search runs).
  RunSearch.Matcher(query) -> match(...texts) -> bool | nil (an empty query: no search);  RunSearch.Item(match, itemID)
]]
local _, ns = ...
local RunSearch = {}
ns.RunSearch = RunSearch

local listeners, asked = {}, {}

-- lower case also for the capitals of the suite's languages beyond ASCII (UTF-8): Latin-1 (Ä, É, Ñ ...), Œ, Cyrillic
local UPPER = {}
for b = 0x80, 0x9E do if b ~= 0x97 then UPPER["\195" .. string.char(b)] = "\195" .. string.char(b + 0x20) end end
UPPER["\197\146"] = "\197\147"
for b = 0x90, 0x9F do UPPER["\208" .. string.char(b)] = "\208" .. string.char(b + 0x20) end
for b = 0xA0, 0xAF do UPPER["\208" .. string.char(b)] = "\209" .. string.char(b - 0x20) end
UPPER["\208\129"] = "\209\145"

local function Lower(text) return (text:lower():gsub("[\195\197\208][\128-\191]", UPPER)) end
RunSearch.Lower = Lower

function RunSearch.Matcher(query)
    local words = {}
    for w in Lower(query or ""):gmatch("%S+") do words[#words + 1] = w end
    if #words == 0 then return nil end
    return function(...)
        local text = {}
        for i = 1, select("#", ...) do
            local t = select(i, ...)
            if type(t) == "string" then text[#text + 1] = t end
        end
        local all = Lower(table.concat(text, "\n"))
        for _, w in ipairs(words) do
            if not all:find(w, 1, true) then return false end
        end
        return true
    end
end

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
