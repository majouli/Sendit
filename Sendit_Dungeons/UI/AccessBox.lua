--[[
  AccessBox: what it takes to get into the dungeon (the level it asks: Database.Entry; Access.Lines: its key, the
  quests that open it) as a note with a key on its overview. Nothing where nothing is asked.
  AccessBox.Create(parent) -> a;  a:Set(d, width) -> height (0: none)
]]
local _, ns = ...
local T, S = Sendit.Theme, ns.Style
local L = ns.L
local Box = {}
ns.AccessBox = Box

local KEY = "glyph:key"

local function Set(a, d, width)
    local lines = {}
    local entry = d and ns.Database.Entry(d)
    if entry and (entry.level or 0) > 0 then lines[1] = L.entryLevel:format(entry.level) end
    for _, line in ipairs(d and ns.Access.Lines(d.map) or {}) do lines[#lines + 1] = line end
    if #lines == 0 then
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
    a.caption = T.Text(a, S.font.caption, "textDim")
    a.caption:SetPoint("TOPLEFT", 12, -6)
    a.note = ns.Note.Create(a, "warning")
    a.Set = Set
    return a
end
