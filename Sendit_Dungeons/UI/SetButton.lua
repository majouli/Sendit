--[[
  SetButton: the header's set filter - an icon button; click lists all sets, the tiers and the other sets
  (ns.Sets.CHOICES), the picked entry again switches it off. Gold edge and the tier as a badge while on.
  SetButton.Create(parent, onChange) -> button;  button:Update()
]]
local _, ns = ...
local L = ns.L
local T, W = Sendit.Theme, Sendit.Widgets
local SetButton = {}
ns.SetButton = SetButton
local ICON = "Interface\\Icons\\INV_Helmet_03"

function SetButton.Label(choice)
    if choice == "all" then return L.setsAll end
    if choice == "other" then return L.setsOther end
    if choice == "0.5" then return L.setsHalf end
    return "T" .. choice
end

local function Badge(choice)
    if choice == "all" or choice == nil then return "" end
    if choice == "other" then return "+" end
    return "T" .. choice
end

local function Options()
    local out = {}
    for _, choice in ipairs(ns.Sets.CHOICES) do out[#out + 1] = { choice, SetButton.Label(choice) } end
    return out
end

function SetButton.Create(parent, onChange)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(26, 26)
    T.Fill(b, "panelAlt", "BACKGROUND"):SetAllPoints()
    b.edges = T.Border(b, "border")
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetTexture(ICON)
    b.icon:SetPoint("TOPLEFT", 3, -3)
    b.icon:SetPoint("BOTTOMRIGHT", -3, 3)
    b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    T.Fill(b, "hover", "HIGHLIGHT"):SetAllPoints()
    b.badge = T.Text(b, "caption", "accent")
    b.badge:SetPoint("BOTTOMRIGHT", 2, -3)
    function b:Update()
        local choice = ns.Sets.Choice()
        self.icon:SetDesaturated(choice == nil)
        self.badge:SetText(Badge(choice))
        for _, e in ipairs(self.edges) do T.Paint(e, choice and "accent" or "border", choice and 0.6 or nil) end
    end
    b:SetScript("OnClick", function(self)
        GameTooltip:Hide()
        W.ShowMenu(self, Options(), ns.Sets.Choice(), function(choice)
            ns.Sets.Pick(choice ~= ns.Sets.Choice() and choice or nil)
            onChange()
        end)
    end)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        local choice = ns.Sets.Choice()
        GameTooltip:SetText(L.filterSets .. (choice and (": " .. SetButton.Label(choice)) or ""), 1, 0.82, 0)
        GameTooltip:AddLine(L.setsHelp, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return b
end
