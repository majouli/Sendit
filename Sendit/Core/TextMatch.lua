--[[
  TextMatch: what a module's search field matches - every word of the query (any case) somewhere in the texts given.
  TextMatch.Lower(text): lower case also for the capitals of the suite's languages beyond ASCII (UTF-8: Latin-1 such
  as Ä, É, Ñ, then Œ and Cyrillic) - string.lower leaves them.
  TextMatch.Matcher(query) -> match(...texts) -> bool | nil (an empty query: no search)
]]
local _, ns = ...
local TextMatch = {}
ns.TextMatch = TextMatch

local UPPER = {}
for b = 0x80, 0x9E do if b ~= 0x97 then UPPER["\195" .. string.char(b)] = "\195" .. string.char(b + 0x20) end end
UPPER["\197\146"] = "\197\147"
for b = 0x90, 0x9F do UPPER["\208" .. string.char(b)] = "\208" .. string.char(b + 0x20) end
for b = 0xA0, 0xAF do UPPER["\208" .. string.char(b)] = "\209" .. string.char(b - 0x20) end
UPPER["\208\129"] = "\209\145"

function TextMatch.Lower(text) return (text:lower():gsub("[\195\197\208][\128-\191]", UPPER)) end

function TextMatch.Matcher(query)
    local words = {}
    for w in TextMatch.Lower(query or ""):gmatch("%S+") do words[#words + 1] = w end
    if #words == 0 then return nil end
    return function(...)
        local text = {}
        for i = 1, select("#", ...) do
            local t = select(i, ...)
            if type(t) == "string" then text[#text + 1] = t end
        end
        local all = TextMatch.Lower(table.concat(text, "\n"))
        for _, w in ipairs(words) do
            if not all:find(w, 1, true) then return false end
        end
        return true
    end
end
