--[[
  BossNav: one boss of the picked dungeon in the list, under its dungeon - a table of contents: portrait, number,
  name, its best upgrade in gold; a click glides the page to its card; the boss being read is lit.
  BossNav.Create(parent, onJump) -> row;  BossNav.Paint(row, e, width, current)   e = { boss, index }
  BossNav.HEIGHT
]]
local _, ns = ...
local T, S, DB = Sendit.Theme, ns.Style, ns.Database
local Nav = {}
ns.BossNav = Nav

Nav.HEIGHT = 30
local INDENT, FACE = 22, 24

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
    T.Paint(r.name, current and "accent" or "text")
    T.Paint(r.number, best and "accent" or "textMuted")
    r.edge:SetShown(current)
    r:Show()
end
