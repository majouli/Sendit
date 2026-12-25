--[[
  Chip: compact header button of the module windows - label and chevron, as wide as its text, gold while
  its filter is active; after Fit as wide as its widest choice (a header row that does not jump on a pick), a longer
  text cut with "..." and shown whole in the tooltip. Close: a drawn X.
  Sendit.Widgets.Chip(parent, onClick, maxWidth) -> chip;  chip:SetLabel(text, active);  chip:Fit(labels)
  chip.tip = fn(GameTooltip): the caller's own tooltip lines (owner set, Show after); a cut label's full text
    follows them. Callers never set the chip's OnEnter themselves.
  Sendit.Widgets.Close(parent, onClick) -> button
]]
local _, ns = ...
local T, W = ns.Theme, ns.Widgets
local MAX = 220

function W.Chip(parent, onClick, maxWidth)
    local b = CreateFrame("Button", nil, parent)
    b:SetHeight(26)
    T.Fill(b, "panelAlt", "BACKGROUND"):SetAllPoints()
    b.edges = T.Border(b, "border")
    T.Fill(b, "hover", "HIGHLIGHT"):SetAllPoints()
    b.text = T.Text(b, "label", "text")
    b.text:SetPoint("LEFT", 10, 0)
    b.text:SetWordWrap(false)
    b.chevron = W.Chevron(b, "textDim")
    b.chevron:SetPoint("RIGHT", -10, 0)
    function b:SetLabel(text, active)
        self.text:SetText(text)
        local width = self.fixed or math.min(maxWidth or MAX, self.text:GetStringWidth() + 36)
        self.text:SetWidth(width - 36)
        self:SetWidth(width)
        T.Paint(self.text, active and "accent" or "text")
        for _, e in ipairs(self.edges) do T.Paint(e, active and "accent" or "border", active and 0.6 or nil) end
    end
    function b:Fit(labels)
        local shown, widest = self.text:GetText(), 0
        for _, label in ipairs(labels) do
            self.text:SetText(label)
            widest = math.max(widest, self.text:GetStringWidth())
        end
        self.text:SetText(shown)
        self.fixed = math.min(maxWidth or MAX, math.ceil(widest) + 36)
    end
    b:SetScript("OnEnter", function(self)
        local cut = self.text.IsTruncated and self.text:IsTruncated()
        if not (cut or self.tip) then return end
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        if self.tip then self.tip(GameTooltip) end
        if cut and self.tip then
            GameTooltip:AddLine(self.text:GetText(), 1, 1, 1)
        elseif cut then
            GameTooltip:SetText(self.text:GetText(), 1, 1, 1)
        end
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    b:SetScript("OnClick", function(self) onClick(self) end)
    return b
end

function W.Close(parent, onClick)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(26, 26)
    T.Fill(b, "hover", "HIGHLIGHT"):SetAllPoints()
    local lines = {}
    for i, p in ipairs({ { 8, 8, 18, 18 }, { 18, 8, 8, 18 } }) do
        local line = b:CreateLine(nil, "ARTWORK")
        line:SetTexture(T.WHITE)
        line:SetThickness(1.5)
        line:SetStartPoint("TOPLEFT", b, p[1], -p[2])
        line:SetEndPoint("TOPLEFT", b, p[3], -p[4])
        T.Paint(line, "textDim")
        lines[i] = line
    end
    b:SetScript("OnEnter", function() for _, l in ipairs(lines) do T.Paint(l, "text") end end)
    b:SetScript("OnLeave", function() for _, l in ipairs(lines) do T.Paint(l, "textDim") end end)
    b:SetScript("OnClick", onClick)
    return b
end
