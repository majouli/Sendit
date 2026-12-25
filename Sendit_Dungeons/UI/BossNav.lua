--[[
  BossNav: one boss of the open dungeon in the list, under its dungeon - portrait (a 2D face, no 3D model), number
  (gold with an upgrade), name, its best upgrade in gold, a skull on the face once it is down this run (Facts.Killed,
  face and name dimmed) and "2 wished" for the wished items it drops (Facts.Wished); a boss the search hits (Find: its
  name or a drop) has a gold name. A click picks it (the picked one lit with an edge); the tooltip says each in words;
  the keyboard cursor is a lit frame.
  BossNav.Create(parent, onPick) -> row;  BossNav.Paint(row, e, width, current, cursor)   e = { d, boss, index }
  BossNav.Killed(d, boss) / Wished(d, boss) -> the marks (Facts);  BossNav.HEIGHT
  BossNav.Fresh() a new paint: the best gain, killed and wished marks are looked up again (else once per boss)
]]
local _, ns = ...
local T, S, DB = Sendit.Theme, ns.Style, ns.Database
local L = ns.L
local Nav = {}
ns.BossNav = Nav

Nav.HEIGHT = 30
local INDENT, FACE, SKULL = 22, 24, 12

Nav.Killed, Nav.Wished = ns.Facts.Killed, ns.Facts.Wished

local marks = {}  -- [boss card] = { best, wished, killed } for this paint
function Nav.Fresh() marks = {} end

local function Marks(d, boss)
    local m = marks[boss]
    if not m then
        m = { best = ns.Facts.BossGain(boss), wished = Nav.Wished(d, boss), killed = Nav.Killed(d, boss) }
        marks[boss] = m
    end
    return m
end

local function Tip(self)
    local m = self.marks
    if not m then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(self.bossName or "", T.Color("text"))
    if m.best then GameTooltip:AddLine(S.Upgrade(m.best), T.Color("accent")) end
    if m.wished then GameTooltip:AddLine(L.wishCount:format(m.wished), T.Color("textDim")) end
    if m.killed then GameTooltip:AddLine(L.killedRun, T.Color("success")) end
    GameTooltip:Show()
end

function Nav.Create(parent, onPick)
    local r = CreateFrame("Button", nil, parent)
    r:SetHeight(Nav.HEIGHT)
    r.bg = T.Fill(r, S.surface.list, "BACKGROUND")
    r.bg:SetAllPoints()
    T.Fill(r, "hover", "HIGHLIGHT"):SetAllPoints()
    r.edge = T.Fill(r, "accent", "ARTWORK")
    r.edge:SetPoint("TOPLEFT", INDENT - 8, 0)
    r.edge:SetPoint("BOTTOMLEFT", INDENT - 8, 0)
    r.edge:SetWidth(2)
    r.face = CreateFrame("Frame", nil, r)
    r.face:SetSize(FACE, FACE)
    r.face:SetPoint("LEFT", INDENT, 0)
    r.portrait = r.face:CreateTexture(nil, "ARTWORK")
    r.portrait:SetAllPoints()
    pcall(r.portrait.SetMask, r.portrait, ns.Art.MASK)
    r.skull = r:CreateTexture(nil, "OVERLAY")  -- on the row, so the face's dimming leaves it bright
    r.skull:SetSize(SKULL, SKULL)
    Sendit.Glyphs.Set(r.skull, "skull", "text")
    r.skull:SetPoint("BOTTOMRIGHT", r.face, "BOTTOMRIGHT", 3, -2)
    r.number = T.Text(r, S.font.caption, "textMuted")
    r.number:SetPoint("LEFT", r.face, "RIGHT", 8, 0)
    r.name = T.Text(r, S.font.meta, "text")
    r.name:SetPoint("LEFT", r.number, "RIGHT", 6, 0)
    r.name:SetJustifyH("LEFT")
    r.name:SetWordWrap(false)
    r.gain = T.Text(r, S.font.caption, "accent")
    r.gain:SetPoint("RIGHT", -10, 0)
    r.wished = T.Text(r, S.font.caption, "textDim")
    r.wished:SetPoint("RIGHT", r.gain, "LEFT", -8, 0)
    r.cursor = T.Border(r, "accent")
    r:SetScript("OnClick", function(self) onPick(self.index) end)
    r:SetScript("OnEnter", Tip)
    r:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return r
end

function Nav.Paint(r, e, width, current, cursor)
    r.index = e.index
    r:SetWidth(width)
    r.number:SetText(("%02d"):format(e.index))
    r.bossName = DB.BossName(e.boss)
    r.name:SetText(r.bossName)
    ns.Art.Portrait(r.portrait, e.boss)
    local m = Marks(e.d, e.boss)
    r.marks = m
    r.gain:SetText(m.best and ("+" .. S.Pct(m.best.pct) .. " %") or "")
    r.wished:SetText(m.wished and L.wishCount:format(m.wished) or "")
    local right = 10 + (m.best and (r.gain:GetStringWidth() or 30) + 8 or 0)
        + (m.wished and (r.wished:GetStringWidth() or 20) + 8 or 0)
    r.name:SetWidth(math.max(20, width - INDENT - FACE - 18 - (r.number:GetStringWidth() or 16) - right))
    T.Paint(r.bg, current and S.surface.rowSelected or S.surface.list)
    for _, edge in ipairs(r.cursor) do edge:SetShown(cursor == true) end
    r.skull:SetShown(m.killed == true)
    r.face:SetAlpha(m.killed and 0.5 or 1)
    local hit = ns.Find.Boss(e.boss)
    T.Paint(r.name, hit and "accent" or m.killed and not current and "textMuted" or "text")
    T.Paint(r.number, m.best and "accent" or "textMuted")
    r.edge:SetShown(current)
    r:Show()
end
