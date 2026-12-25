--[[
  ForMeLine: a dungeon row's second line under the "For me" order - only the figures ForMe.Of has, in words: the gain
  per hour (else per run, else how many upgrades drop), then wished drops and quests. Nothing at all: "Nothing for
  you yet".
  ForMeLine.Text(d) -> text, lit (a gain figure leads)
]]
local _, ns = ...
local L, S = ns.L, ns.Style
local ForMeLine = {}
ns.ForMeLine = ForMeLine

local function Gain(r)
    if r.hour then return L.forMeHour:format(S.Pct(r.hour), r.label or "") end
    if r.run then return L.forMeRun:format(S.Pct(r.run), r.label or "") end
    if r.counted > 0 then return L.upgrades:format(r.counted) end
    return nil
end

function ForMeLine.Text(d)
    local r = ns.ForMe.Of(d)
    local parts, gain = {}, Gain(r)
    if gain then parts[#parts + 1] = gain end
    if r.wished > 0 then parts[#parts + 1] = L.wishCount:format(r.wished) end
    local q = r.quests or 0
    if q > 0 then parts[#parts + 1] = q == 1 and L.forMeQuestOne or L.forMeQuests:format(q) end
    if #parts == 0 then return L.forMeNothing, false end
    return table.concat(parts, ", "), r.run ~= nil
end
