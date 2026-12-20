--[[
  BossNav: one boss of the picked dungeon in the list, under its dungeon - a table of contents: portrait, number,
  name, its best upgrade in gold; a click glides the page to its card; the boss being read is lit; a boss the
  search hits (Find: its name or a drop) glows gold and breathes while the search stands.
  BossNav.Create(parent, onJump) -> row;  BossNav.Paint(row, e, width, current)   e = { boss, index }
  BossNav.HEIGHT
]]
local _, ns = ...
local T, S, DB = Sendit.Theme, ns.Style, ns.Database
local Nav = {}
ns.BossNav = Nav

Nav.HEIGHT = 30
local INDENT, FACE = 22, 24
local PULSE = 0.7  -- seconds per half breath of a search hit

local function Best(boss)
    local best
    for _, drop in ipairs(DB.Loot(boss)) do
        local r = ns.Boost.Item(drop[1])
        if r and r.pct and (not best or r.pct > best) then best = r.pct end
    end
    return best
end

function Nav.Create(parent, onJump)
    local r = CreateFrame("Button", nil, parent)
    r:SetHeight(Nav.HEIGHT)
    r.bg = T.Fill(r, S.surface.list, "BACKGROUND")
    r.bg:SetAllPoints()
    T.Fill(r, "hover", "HIGHLIGHT"):SetAllPoints()
    -- a search hit: its own frame, whose alpha breathes (a painted texture keeps its alpha)
    r.hit = CreateFrame("Frame", nil, r)
    r.hit:SetAllPoints()
    r.hit:SetFrameLevel(r:GetFrameLevel())
    T.Fill(r.hit, "accent", "BACKGROUND", nil, 0.22):SetAllPoints()
    local line = T.Fill(r.hit, "accent", "ARTWORK")
    line:SetPoint("TOPRIGHT")
    line:SetPoint("BOTTOMRIGHT")
    line:SetWidth(3)
    r.breath = r.hit:CreateAnimationGroup()
    r.breath:SetLooping("BOUNCE")
    local fade = r.breath:CreateAnimation("Alpha")
    fade:SetFromAlpha(1)
    fade:SetToAlpha(0.3)
    fade:SetDuration(PULSE)
    fade:SetSmoothing("IN_OUT")
    r.edge = T.Fill(r, "accent", "ARTWORK")
    r.edge:SetPoint("TOPLEFT", INDENT - 8, 0)
    r.edge:SetPoint("BOTTOMLEFT", INDENT - 8, 0)
    r.edge:SetWidth(2)
    r.face = CreateFrame("Frame", nil, r)
    r.face:SetSize(FACE, FACE)
    r.face:SetPoint("LEFT", INDENT, 0)
    r.portrait = r.face:CreateTexture(nil, "ARTWORK")
    r.portrait:SetAllPoints()
    r.number = T.Text(r, S.font.caption, "textMuted")
    r.number:SetPoint("LEFT", r.face, "RIGHT", 8, 0)
    r.name = T.Text(r, S.font.meta, "text")
    r.name:SetPoint("LEFT", r.number, "RIGHT", 6, 0)
    r.name:SetJustifyH("LEFT")
    r.name:SetWordWrap(false)
    r.gain = T.Text(r, S.font.caption, "accent")
    r.gain:SetPoint("RIGHT", -10, 0)
    r:SetScript("OnClick", function(self) onJump(self.index) end)
    return r
end

function Nav.Paint(r, e, width, current)
    r.index = e.index
    r:SetWidth(width)
    ns.Art.Portrait(r.portrait, e.boss, r.face)
    r.number:SetText(("%02d"):format(e.index))
    r.name:SetText(DB.BossName(e.boss))
    local best = Best(e.boss)
    r.gain:SetText(best and ("+" .. S.Pct(best) .. " %") or "")
    r.name:SetWidth(width - INDENT - FACE - 30 - (r.number:GetStringWidth() or 16) - (best and 54 or 0))
    T.Paint(r.bg, current and S.surface.rowSelected or S.surface.list)
    local hit = ns.Find.Boss(e.boss)
    r.hit:SetShown(hit)
    if hit and not r.breath:IsPlaying() then r.breath:Play() elseif not hit then r.breath:Stop() end
    T.Paint(r.name, (current or hit) and "accent" or "text")
    T.Paint(r.number, best and "accent" or "textMuted")
    r.edge:SetShown(current)
    r:Show()
end
