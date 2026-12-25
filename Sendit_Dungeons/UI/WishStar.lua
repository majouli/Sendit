--[[
  WishStar: a small star in a parent's top right corner that puts its item on the wishlist or takes it off.
  Wished: bright (accent); not wished: faint, bright under the mouse. Every star follows Wishlist changes.
  WishStar.Attach(parent, itemID) -> star (reused when the parent has one);  star:SetItem(itemID | nil: hidden)
]]
local _, ns = ...
local T = Sendit.Theme
local WishStar = {}
ns.WishStar = WishStar

local SIZE = 14
local TEXTURE = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_1"
local OFF_ALPHA, HOVER_ALPHA = 0.35, 0.8
local stars = setmetatable({}, { __mode = "k" })

local function Update(star)
    local wished = star.itemID ~= nil and ns.Wishlist.Has(star.itemID)
    star.wished = wished
    star.tex:SetDesaturated(not wished)
    T.Paint(star.tex, wished and "accent" or "textMuted", wished and 1 or (star.hover and HOVER_ALPHA or OFF_ALPHA))
end

local function Tip(star)
    GameTooltip:SetOwner(star, "ANCHOR_RIGHT")
    GameTooltip:SetText(star.wished and ns.L.wishRemove or ns.L.wishAdd, 1, 1, 1)
    GameTooltip:Show()
end

local function Create(parent)
    local star = CreateFrame("Button", nil, parent)
    star:SetSize(SIZE, SIZE)
    star:SetPoint("TOPRIGHT", parent, "TOPRIGHT", 3, 3)
    star:SetFrameLevel(parent:GetFrameLevel() + 3)
    star.tex = star:CreateTexture(nil, "OVERLAY")
    star.tex:SetTexture(TEXTURE)
    star.tex:SetAllPoints()
    star:SetScript("OnClick", function(self)
        if self.itemID then ns.Wishlist.Toggle(self.itemID) end
        if self.hover then Tip(self) end
    end)
    star:SetScript("OnEnter", function(self)
        self.hover = true
        Update(self)
        Tip(self)
    end)
    star:SetScript("OnLeave", function(self)
        self.hover = false
        Update(self)
        GameTooltip:Hide()
    end)
    function star:SetItem(itemID)
        self.itemID = itemID
        self:SetShown(itemID ~= nil)
        Update(self)
    end
    stars[star] = true
    return star
end

function WishStar.Attach(parent, itemID)
    parent.wishStar = parent.wishStar or Create(parent)
    parent.wishStar:SetItem(itemID)
    return parent.wishStar
end

ns.Wishlist.OnChange(function(itemID)
    for star in pairs(stars) do
        if star.itemID == itemID then Update(star) end
    end
end)
