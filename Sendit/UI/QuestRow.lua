--[[
  QuestRow: one quest of a list - the game's quest sign (QuestSign, a check once turned in), the name, the level
  right-aligned, under it the chain's step or the level it waits for, then the log's objective lines (else what to do
  in short). The caller adds its clicks and buttons; the row shows its hover and the caller's tooltip.
  Sendit.Widgets.QuestRow(parent) -> row (row.mark, row.check, row.name, row.sub, row.level, row.lines, row.quest)
  row:SetQuest(q, right) -> height; q = an entry of the "quests" service's ForInstance; right = room kept free right
    of the name (default 30)
  row.tip = fn(GameTooltip, q): the caller's tooltip lines (owner set, Show after)
]]
local _, ns = ...
local T, W, L = ns.Theme, ns.Widgets, ns.L

local ROW, LINE, SIGN = 22, 15, 18
local CHECK = "Interface\\RaidFrame\\ReadyCheck-Ready"

local function SetQuest(r, q, right)
    r.quest = q
    local done = q.state == "done"
    ns.QuestSign.Paint(r.mark, q.state)
    r.check:SetShown(done)
    r.name:SetPoint("RIGHT", -(right or 30), 0)
    r.name:SetText(q.name)
    T.Paint(r.name, (q.state == "later" or done) and "textMuted" or "text")
    r.level:SetText(q.level)
    local parts = {}
    if q.steps then parts[#parts + 1] = L.QUEST_STEP:format(q.step, q.steps) end
    if q.why == "level" then parts[#parts + 1] = L.QUEST_FROM:format(q.minLevel) end
    r.sub:SetText(table.concat(parts, ", "))
    r.sub:SetShown(#parts > 0)
    local below = #parts > 0 and LINE or 0
    local lines = q.progress or (q.goal and { q.goal }) or {}
    for j, text in ipairs(lines) do
        local fs = r.lines[j] or T.Text(r, "small", "textDim")
        r.lines[j] = fs
        fs:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -3 - below - (j - 1) * LINE)
        fs:SetPoint("RIGHT", -4, 0)
        fs:SetText(text)
        fs:Show()
    end
    for j = #lines + 1, #r.lines do r.lines[j]:Hide() end
    local height = ROW + below + #lines * LINE
    r:SetHeight(height)
    return height
end

function W.QuestRow(parent)
    local r = CreateFrame("Button", nil, parent)
    r.hover = T.Fill(r, "hover", "BACKGROUND")
    r.hover:SetAllPoints()
    r.hover:Hide()
    r.mark = r:CreateTexture(nil, "ARTWORK")
    r.mark:SetSize(SIGN, SIGN)
    r.mark:SetPoint("TOPLEFT", 1, -1)
    r.check = r:CreateTexture(nil, "OVERLAY")
    r.check:SetSize(14, 14)
    r.check:SetPoint("CENTER", r.mark)
    r.check:SetTexture(CHECK)
    r.name = T.Text(r, "label", "text")
    r.name:SetPoint("TOPLEFT", r.mark, "TOPRIGHT", 7, 0)
    r.name:SetPoint("RIGHT", -30, 0)
    r.sub = T.Text(r, "small", "textMuted")  -- made after the name: anchored under it
    r.sub:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -2)
    r.sub:SetPoint("RIGHT", -4, 0)
    r.sub:SetJustifyH("LEFT")
    r.level = T.Text(r, "small", "textMuted")
    r.level:SetPoint("TOPRIGHT", -4, -3)
    r.lines = {}
    r:SetScript("OnEnter", function(self)
        self.hover:Show()
        if not self.tip or not self.quest then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        self.tip(GameTooltip, self.quest)
        GameTooltip:Show()
    end)
    r:SetScript("OnLeave", function(self)
        self.hover:Hide()
        GameTooltip:Hide()
    end)
    r.SetQuest = SetQuest
    return r
end
