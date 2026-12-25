--[[
  WishToast: the notice that a wished item dropped or is yours - one card at the top of the screen, a newer one
  replaces it, gone after SHOW seconds. Hover shows the item, a click opens its likeliest source in the browser (Router), the
  item's icon focused.
  WishToast.Show(itemID, link, kind)   kind: "dropped" | "looted"
]]
local _, ns = ...
local T, Safe = Sendit.Theme, Sendit.Safe
local WishToast = {}
ns.WishToast = WishToast

local SHOW, FADE = 8, 0.4
local frame, hideAt

local function Create()
    local f = CreateFrame("Button", nil, UIParent)
    f:SetSize(320, 58)
    f:SetPoint("TOP", UIParent, "TOP", 0, -150)
    f:SetFrameStrata("HIGH")
    f:Hide()
    Sendit.ownFrames[f] = true
    f.bg = T.Fill(f, "panel")
    f.bg:SetAllPoints()
    T.Border(f, "accent")
    T.Decorate(f, "panel")
    f.icon = f:CreateTexture(nil, "ARTWORK")
    f.icon:SetSize(38, 38)
    f.icon:SetPoint("LEFT", 10, 0)
    f.title = T.Text(f, "label", "accent")
    f.title:SetPoint("TOPLEFT", f.icon, "TOPRIGHT", 10, -2)
    f.title:SetPoint("RIGHT", -10, 0)
    f.item = T.Text(f, "body", "text")
    f.item:SetPoint("BOTTOMLEFT", f.icon, "BOTTOMRIGHT", 10, 2)
    f.item:SetPoint("RIGHT", -10, 0)
    local out = f:CreateAnimationGroup()
    local a = out:CreateAnimation("Alpha")
    a:SetFromAlpha(1)
    a:SetToAlpha(0)
    a:SetDuration(FADE)
    out:SetScript("OnFinished", function() f:Hide() end)
    f.out = out
    f:SetScript("OnUpdate", function(self)
        if self:IsMouseOver() or not hideAt or (Safe.Call(GetTime) or 0) < hideAt then return end
        hideAt = nil
        if T.Animated() then self.out:Play() else self:Hide() end
    end)
    f:SetScript("OnEnter", function(self)
        if not self.link then return end
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:SetHyperlink(self.link)
        GameTooltip:AddLine(ns.L.wishOpen, 0.7, 0.7, 0.7)
        GameTooltip:Show()
    end)
    f:SetScript("OnLeave", function() GameTooltip:Hide() end)
    f:SetScript("OnClick", function(self)
        self:Hide()
        ns.Router.Open({ item = self.itemID })
    end)
    return f
end

function WishToast.Show(itemID, link, kind)
    frame = frame or Create()
    frame.itemID, frame.link = itemID, link
    frame.title:SetText(kind == "looted" and ns.L.wishLooted or ns.L.wishDropped)
    local name = link and link:match("|h%[(.-)%]|h")
    local color = link and link:match("^(|c%x%x%x%x%x%x%x%x)")
    frame.item:SetText(name and ((color or "") .. name .. (color and "|r" or "")) or ("#" .. itemID))
    frame.icon:SetTexture(Safe.Plain((Safe.Call(C_Item and C_Item.GetItemIconByID, itemID))) or 134400)
    frame.out:Stop()
    frame:SetAlpha(1)
    frame:Show()
    T.FadeIn(frame, 0.25, 12)
    hideAt = (Safe.Call(GetTime) or 0) + SHOW
    return frame
end
