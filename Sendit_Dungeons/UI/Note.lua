--[[
  Note: a framed line on the dungeon page - a bar in its role's colour, an icon, a wrapped text (how a boss comes,
  what to watch out for, the way in).
  Note.Create(parent, role) -> n;  n:Set(text, icon, width) -> height   icon: a texture or "glyph:<name>" (Sendit.Glyphs,
    in the note's role colour)
]]
local _, ns = ...
local T = Sendit.Theme
local Note = {}
ns.Note = Note

local INSET = 44  -- the bar, icon and margins beside the text

local function Set(n, text, icon, width)
    local glyph = type(icon) == "string" and icon:match("^glyph:(.+)$")
    if not (glyph and Sendit.Glyphs.Set(n.icon, glyph, n.role)) then
        T.Own(n.icon)  -- a picture keeps its own colours
        n.icon:SetTexCoord(0, 1, 0, 1)
        n.icon:SetTexture(icon)
        n.icon:SetVertexColor(1, 1, 1, 1)
    end
    n:SetWidth(width)
    n.text:SetWidth(width - INSET)  -- the width first: the height is measured at it
    n.text:SetText(text)
    local h = math.max(32, n.text:GetStringHeight() + 14)
    n:SetHeight(h)
    n:Show()
    return h
end

function Note.Create(parent, role)
    local n = CreateFrame("Frame", nil, parent)
    n.role = role
    T.Fill(n, "panel", "BACKGROUND"):SetAllPoints()
    local bar = T.Fill(n, role, "ARTWORK")
    bar:SetWidth(3)
    bar:SetPoint("TOPLEFT")
    bar:SetPoint("BOTTOMLEFT")
    n.icon = n:CreateTexture(nil, "ARTWORK")
    n.icon:SetSize(18, 18)
    n.icon:SetPoint("TOPLEFT", 10, -7)
    n.text = T.Text(n, "small", "text")
    n.text:SetPoint("TOPLEFT", n.icon, "TOPRIGHT", 8, 0)
    n.text:SetJustifyH("LEFT")
    n.text:SetWordWrap(true)
    n.Set = Set
    return n
end
