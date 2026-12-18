--[[
  AbilityRow: one ability on a boss's stage - the spell's round icon (the client's; none for a guide heading), its name
  (the guide's title, else the client's spell name), a line of tags (roles, hints: interruptible, dispel, fear ...)
  and the text (the guide's, else the client's own description). Nested guide parts step in by their depth.
  AbilityRow.Create(parent) -> r;  r:Set(a, width) -> height | nil (nothing to show)
    a = { spell (0: none), title, tags (text | nil), text (nil: the client's description), depth }
]]
local _, ns = ...
local T, Safe = Sendit.Theme, Sendit.Safe
local Row = {}
ns.AbilityRow = Row

local ICON, STEP = 26, 16
local MASK = "Interface\\CharacterFrame\\TempPortraitAlphaMask"

local function Spell(id)
    if not id or id == 0 then return nil end
    local api = C_Spell or {}
    local icon = Safe.Call(api.GetSpellTexture or _G["GetSpellTexture"], id)
    local name = Safe.Call(api.GetSpellName, id) or Safe.Call(_G["GetSpellInfo"], id)
    local text = Safe.Call(api.GetSpellDescription or _G["GetSpellDescription"], id)
    if (not text or text == "") and api.RequestLoadSpellData then pcall(api.RequestLoadSpellData, id) end
    return Safe.Plain(icon), Safe.Plain(name, "string"), Safe.Plain(text, "string")
end

local function Set(r, a, width)
    local icon, name, description = Spell(a.spell)
    local title = (a.title ~= nil and a.title ~= "") and a.title or name
    if not title then return nil end
    local text = a.text or description
    if text == "" then text = nil end
    local indent = (a.depth or 0) * STEP
    r:SetWidth(width)
    r.ring:ClearAllPoints()
    r.ring:SetPoint("TOPLEFT", indent, 0)
    r.ring:SetShown(icon ~= nil)
    r.icon:SetTexture(icon)
    local left = indent + (icon and ICON + 10 or 0)
    r.name:ClearAllPoints()
    r.name:SetPoint("TOPLEFT", left, -2)
    r.name:SetWidth(width - left)
    r.name:SetText(title)
    r.tags:SetText(a.tags or "")
    r.tags:SetShown(a.tags ~= nil)
    r.tags:SetWidth(width - left)
    r.text:ClearAllPoints()
    r.text:SetPoint("TOPLEFT", a.tags and r.tags or r.name, "BOTTOMLEFT", 0, -3)
    r.text:SetWidth(width - left)
    r.text:SetText(text or "")
    r.spell = a.spell
    local h = 18 + (a.tags and 14 or 0) + (text and r.text:GetStringHeight() + 3 or 0)
    h = math.max(icon and ICON + 4 or 0, h)
    r:SetHeight(h)
    r:Show()
    return h
end

function Row.Create(parent)
    local r = CreateFrame("Button", nil, parent)
    r.ring = T.Circle(r, "accent", ICON + 2, "BACKGROUND")
    r.icon = r:CreateTexture(nil, "ARTWORK")
    r.icon:SetSize(ICON, ICON)
    r.icon:SetPoint("CENTER", r.ring)
    pcall(r.icon.SetMask, r.icon, MASK)
    r.name = T.Text(r, "label", "text")
    r.name:SetJustifyH("LEFT")
    r.tags = T.Text(r, "caption", "warning")
    r.tags:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -2)
    r.tags:SetJustifyH("LEFT")
    r.text = T.Text(r, "small", "textDim")
    r.text:SetJustifyH("LEFT")
    r.text:SetWordWrap(true)
    r:SetScript("OnEnter", function(self)
        if not self.spell or self.spell == 0 then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if pcall(GameTooltip.SetSpellByID, GameTooltip, self.spell) then GameTooltip:Show() else GameTooltip:Hide() end
    end)
    r:SetScript("OnLeave", function() GameTooltip:Hide() end)
    r.Set = Set
    return r
end
