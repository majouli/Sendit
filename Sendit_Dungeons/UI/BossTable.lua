--[[
  BossTable: the dungeon's bosses as a compact table (a card) on its overview - number (gold with an upgrade), name
  (gold when the search hits it), "killed" in green (Facts.Killed), "2 wished" (Facts.Wished), the best gain in gold
  (sets on: its set pieces' count after it, gold only for a gain); the tooltip says it in words, a click opens the boss's page. No portraits: the
  one 3D model is the boss page's.
  BossTable.Create(parent, onPick) -> t   onPick(index);  t:Set(d, width) -> height (0: no bosses)
]]
local _, ns = ...
local T, S, DB = Sendit.Theme, ns.Style, ns.Database
local L = ns.L
local Table = {}
ns.BossTable = Table
local ROW = 24

local function Row(t)
    local r = CreateFrame("Button", nil, t)
    r:SetHeight(ROW)
    T.Fill(r, "hover", "HIGHLIGHT"):SetAllPoints()
    r.number = T.Text(r, S.font.caption, "textMuted")
    r.number:SetPoint("LEFT", 12, 0)
    r.name = T.Text(r, S.font.meta, "text")
    r.name:SetPoint("LEFT", 42, 0)
    r.name:SetJustifyH("LEFT")
    r.name:SetWordWrap(false)
    r.killed = T.Text(r, S.font.caption, "success")
    r.killed:SetPoint("LEFT", r.name, "RIGHT", 6, 0)
    r.gain = T.Text(r, S.font.caption, "accent")
    r.gain:SetPoint("RIGHT", -10, 0)
    r.wished = T.Text(r, S.font.caption, "textDim")
    r.wished:SetPoint("RIGHT", r.gain, "LEFT", -14, 0)
    r:SetScript("OnClick", function(self) t.onPick(self.index) end)
    r:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(self.bossName or "", T.Color("text"))
        if self.gainText then GameTooltip:AddLine(self.gainText, T.Color(self.sets and "textDim" or "accent")) end
        if self.wishedCount then GameTooltip:AddLine(L.wishCount:format(self.wishedCount), T.Color("textDim")) end
        if self.dead then GameTooltip:AddLine(L.killedRun, T.Color("success")) end
        GameTooltip:AddLine(L.openBoss, T.Color("textMuted"))
        GameTooltip:Show()
    end)
    r:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return r
end

local function Gain(boss)
    local best = ns.Facts.BossGain(boss)
    local gain = best and ("+" .. S.Pct(best.pct) .. " %") or nil
    local n = ns.Sets.On() and ns.Facts.SetHits(boss) or 0
    if n == 0 then return gain, best ~= nil end
    local count = n == 1 and L.setCountOne or L.setCount:format(n)
    return gain and (gain .. ", " .. count) or count, best ~= nil
end

local function Set(t, d, width)
    local bosses = d and d.bosses or {}
    if #bosses == 0 then
        t:Hide()
        return 0
    end
    t:SetWidth(width)
    t.caption:SetText(L.bossesHere)
    local y = 32
    for i, boss in ipairs(bosses) do
        local r = t.rows[i] or Row(t)
        t.rows[i] = r
        r.index = i
        r:SetWidth(width)
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", 0, -y)
        r.number:SetText(("%02d"):format(i))
        local dead = ns.Facts.Killed(d, boss) == true
        local wished = ns.Facts.Wished(d, boss)
        local gain, up = Gain(boss)
        r.bossName, r.gainText, r.wishedCount, r.dead, r.sets = DB.BossName(boss), gain, wished, dead, not up
        r.name:SetText(r.bossName)
        r.killed:SetText(dead and L.killed or "")
        r.gain:SetText(gain or "")
        T.Paint(r.gain, r.sets and "textDim" or "accent")
        r.wished:SetText(wished and L.wishCount:format(wished) or "")
        local right = (gain and r.gain:GetStringWidth() + 24 or 10) + (wished and r.wished:GetStringWidth() + 14 or 0)
        local mark = dead and r.killed:GetStringWidth() + 8 or 0
        r.name:SetWidth(math.max(20, math.min(r.name:GetStringWidth() + 2, width - 42 - right - mark)))
        local hit = ns.Find.Active() and ns.Find.Boss(boss)
        T.Paint(r.name, hit and "accent" or dead and "textMuted" or "text")
        T.Paint(r.number, up and "accent" or "textMuted")
        r:Show()
        y = y + ROW
    end
    for i = #bosses + 1, #t.rows do t.rows[i]:Hide() end
    t:SetHeight(y + 6)
    t:Show()
    return y + 6
end

function Table.Create(parent, onPick)
    local t = CreateFrame("Frame", nil, parent)
    t.onPick = onPick
    T.Fill(t, S.surface.card, "BACKGROUND"):SetAllPoints()
    ns.Section.Head(t)
    t.rows = {}
    t.Set = Set
    return t
end
