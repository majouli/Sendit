--[[
  QuestGains: the dungeon's quest rewards that make this character stronger, on its overview (Boost.QuestGains: the
  biggest gain first) - each a loot icon labelled with its gain, the tooltip naming its quest (and that it is one of
  several to choose). Nothing while nothing counts.
  QuestGains.Create(parent) -> q;  q:Set(d, width) -> height (0: none)
  QuestGains.List(d) -> { { itemID, 0, label = "+3.0 %", tip = quest line }, ... }
]]
local _, ns = ...
local T, S = Sendit.Theme, ns.Style
local L = ns.L
local Gains = {}
ns.QuestGains = Gains

function Gains.List(d)
    local out = {}
    for _, e in ipairs(d and ns.Boost.QuestGains(d.id) or {}) do
        local name = e.quest and e.quest.name or "?"
        out[#out + 1] = { e.item, 0, label = "+" .. S.Pct(e.gain) .. " %",
            tip = L.questReward:format(name) .. (e.choice and (" (" .. L.questChoice .. ")") or "") }
    end
    return out
end

local function Set(q, d, width)
    local list = Gains.List(d)
    if #list == 0 then
        q:Hide()
        return 0
    end
    q:SetWidth(width)
    q.caption:SetText(L.questGains)
    q.grid:ClearAllPoints()
    q.grid:SetPoint("TOPLEFT", 12, -32)
    local h = q.grid:Set(nil, width - 24, nil, list)
    q:SetHeight(32 + h + 10)
    q:Show()
    return 32 + h + 10
end

function Gains.Create(parent)
    local q = CreateFrame("Frame", nil, parent)
    ns.Section.Head(q)
    q.grid = ns.LootGrid.Create(q)
    q.Set = Set
    return q
end
