--[[
  AccessBox: what it takes to get into the dungeon (Access.Lines: its key, the quests that open it) as a note with a
  key at its page's end. Nothing where no key or quest is needed.
  AccessBox.Create(parent) -> a;  a:Set(d, width) -> height (0: none)
]]
local _, ns = ...
local T, S = Sendit.Theme, ns.Style
local L = ns.L
local Box = {}
ns.AccessBox = Box

local KEY = "glyph:key"

local function Set(a, d, width)
    local lines = d and ns.Access.Lines(d.map)
    if not lines then
        a:Hide()
        return 0
    end
    a:SetWidth(width)
    a.caption:SetText(L.access)
    a.note:ClearAllPoints()
    a.note:SetPoint("TOPLEFT", 0, -26)
    local h = 26 + a.note:Set(table.concat(lines, "\n"), KEY, width)
    a:SetHeight(h)
    a:Show()
    return h
end

function Box.Create(parent)
    local a = CreateFrame("Frame", nil, parent)
    a.caption = T.Text(a, S.font.caption, "accent")
    a.caption:SetPoint("TOPLEFT", 12, -6)
    a.note = ns.Note.Create(a, "warning")
    a.Set = Set
    return a
end
