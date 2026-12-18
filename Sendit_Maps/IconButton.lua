--[[
  IconButton: the map window's round icon buttons - one look for all: a soft disc on hover, the pictogram dim at rest
  and gold on hover or while its menu is open, a tooltip with its name.
  IconButton.Create(parent, picture, tip) -> button;  picture: a texture path, or "map" / "book" / "trash" (drawn in lines);
  tip: text or a function giving it;  button:SetActive(on) keeps it lit (its menu open);  button.hot: a role painted
  while lit instead of the accent (a delete: "danger")
]]
local _, ns = ...
local T = Sendit.Theme
local IconButton = {}
ns.IconButton = IconButton

local SIZE, ICON = 30, 16

-- a folded map in hairlines: two zigzag edges and the folds between them (x, y in button pixels, y down)
local LINES = {
    map = { { 7, 10, 12, 8 }, { 12, 8, 18, 10 }, { 18, 10, 23, 8 }, { 7, 22, 12, 20 }, { 12, 20, 18, 22 },
        { 18, 22, 23, 20 }, { 7, 10, 7, 22 }, { 12, 8, 12, 20 }, { 18, 10, 18, 22 }, { 23, 8, 23, 20 } },
    -- an open book: two pages meeting at the spine
    book = { { 6, 9, 15, 11 }, { 15, 11, 24, 9 }, { 6, 21, 15, 23 }, { 15, 23, 24, 21 }, { 6, 9, 6, 21 },
        { 24, 9, 24, 21 }, { 15, 11, 15, 23 } },
    -- a bin: lid, handle, body narrowing to its foot
    trash = { { 8, 10, 22, 10 }, { 12, 7, 18, 7 }, { 12, 7, 12, 10 }, { 18, 7, 18, 10 }, { 10, 10, 11, 23 },
        { 20, 10, 19, 23 }, { 11, 23, 19, 23 }, { 15, 13, 15, 20 } },
}

local function Paint(b, role)
    for _, p in ipairs(b.parts) do T.Paint(p, role) end
end

local function Lit(b) return b.active or b:IsMouseOver() end

function IconButton.Create(parent, picture, tip)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(SIZE, SIZE)
    b.disc = T.Circle(b, "hover", SIZE, "BACKGROUND")
    b.disc:SetPoint("CENTER")
    b.disc:Hide()
    b.parts = {}
    if LINES[picture] then
        for i, l in ipairs(LINES[picture]) do
            local line = b:CreateLine(nil, "ARTWORK")
            line:SetTexture(T.WHITE)
            line:SetThickness(1.5)
            line:SetStartPoint("TOPLEFT", b, l[1], -l[2])
            line:SetEndPoint("TOPLEFT", b, l[3], -l[4])
            b.parts[i] = line
        end
    else
        local icon = b:CreateTexture(nil, "ARTWORK")
        icon:SetTexture(picture)
        icon:SetSize(ICON, ICON)
        icon:SetPoint("CENTER")
        b.parts[1] = icon
    end
    local function Look(self)
        local lit = Lit(self)
        self.disc:SetShown(lit)
        Paint(self, lit and (self.hot or "accent") or "textDim")
    end
    function b:SetActive(on)
        self.active = on and true or nil
        Look(self)
    end
    b:SetScript("OnEnter", function(self)
        Look(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:SetText(type(tip) == "function" and tip() or tip, T.Color("text"))
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function(self)
        Look(self)
        GameTooltip:Hide()
    end)
    Look(b)
    return b
end
