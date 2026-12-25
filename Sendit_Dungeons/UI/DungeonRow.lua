--[[
  DungeonRow: one dungeon in the list, two lines - a chevron (down while its bosses are open under it), loading-screen
  thumbnail, name, level in the colour of how it fits you (the tooltip says it in words), and as the second
  line either kind / size / bosses or, while the boost runs, its best upgrade in gold with a gold edge - or, without
  one once every item is rated, dimmed with "no upgrade"; the set filter adds its set pieces' count after it, the
  "For me" order what a run gives (ForMeLine; gold while a gain figure leads). Every line is one line (cut texts: the
  tooltip holds them in full); the keyboard cursor is a lit frame.
  DungeonRow.Create(parent, onPick) -> row;  DungeonRow.Paint(row, d, width, height, selected, open, cursor)
  DungeonRow.Meta(d) -> "Dungeon, 5 bosses";  DungeonRow.COMPACT (the row's height)
]]
local _, ns = ...
local T, S, DB, W = Sendit.Theme, ns.Style, ns.Database, Sendit.Widgets
local L = ns.L
local Row = {}
ns.DungeonRow = Row
Row.COMPACT = S.size.row
local LEFT, INSET = 22, 7  -- room for the chevron;  the thumbnail's inset from the row's edges

function Row.Meta(d)
    local parts = { DB.Kind(d) }
    if d.players > 0 and d.raid and d.map ~= 0 then parts[#parts + 1] = L.players:format(d.players) end
    parts[#parts + 1] = #d.bosses == 1 and L.bossesOne or L.bosses:format(#d.bosses)
    return table.concat(parts, ", ")
end

local function Tip(self)
    local d = self.d
    if not d then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(DB.Name(d), T.Color("text"))
    local fit = DB.Fit(d, DB.Level())
    local word = ({ fits = L.fitsYou, above = L.aboveYou, below = L.belowYou })[fit]
    GameTooltip:AddLine(self.level:GetText() .. (word and (", " .. word) or ""), T.Color(S.FitRole(fit)))
    GameTooltip:AddLine(Row.Meta(d), T.Color("textDim"))
    if self.boostText then GameTooltip:AddLine(self.boostText, T.Color(self.lit and "accent" or "textMuted")) end
    GameTooltip:Show()
end

function Row.Create(parent, onPick)
    local r = CreateFrame("Button", nil, parent)
    r:SetHeight(S.size.row)
    r.bg = T.Fill(r, S.surface.row, "BACKGROUND")
    r.bg:SetAllPoints()
    T.Fill(r, "hover", "HIGHLIGHT"):SetAllPoints()
    r.cursor = T.Border(r, "accent")
    r.edge = T.Fill(r, "accent", "ARTWORK")
    r.edge:SetPoint("TOPLEFT")
    r.edge:SetPoint("BOTTOMLEFT")
    r.edge:SetWidth(3)
    r.chevron = W.Chevron(r, "textMuted", "right")
    r.chevron:SetPoint("CENTER", r, "LEFT", LEFT / 2 + 1, 0)
    r.thumb = r:CreateTexture(nil, "ARTWORK")
    r.thumb:SetPoint("LEFT", LEFT, 0)
    r.name = T.Text(r, S.font.name, "text")
    r.name:SetJustifyH("LEFT")
    r.name:SetWordWrap(false)
    r.level = T.Text(r, S.font.caption, "textDim")
    r.level:SetPoint("TOPRIGHT", -12, -9)
    r.level:SetWordWrap(false)
    r.meta = T.Text(r, S.font.meta, "textMuted")
    r.meta:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -4)
    r.meta:SetJustifyH("LEFT")
    r.meta:SetWordWrap(false)
    r.boost = T.Text(r, S.font.meta, "accent")
    r.boost:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -4)
    r.boost:SetJustifyH("LEFT")
    r.boost:SetWordWrap(false)
    r:SetScript("OnClick", function(self) onPick(self.id) end)
    r:SetScript("OnEnter", Tip)
    r:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return r
end

local function Cursor(r, on)
    for _, edge in ipairs(r.cursor) do edge:SetShown(on) end
end

function Row.Paint(r, d, width, height, selected, open, cursor)
    r.id, r.d = d.id, d
    r:SetSize(width, height)
    T.Paint(r.bg, selected and S.surface.rowSelected or S.surface.row)
    Cursor(r, cursor == true)
    r.chevron:Point(open and "down" or "right")
    local face = height - 2 * INSET
    r.thumb:SetSize(face, face)
    ns.Art.Thumb(r.thumb, d)
    local x = LEFT + face + 10
    r.name:ClearAllPoints()
    r.name:SetPoint("TOPLEFT", x, -8)
    local sets = ns.Sets.On() and ns.Sets.Count(d) or 0
    local forMe = ns.ListModel.Filter() == "forme"
    local line, lineLit
    if forMe then line, lineLit = ns.ForMeLine.Text(d) end
    local b = not forMe and ns.Boost.Get(d.id) or nil
    local dim = not forMe and ns.Boost.Active() and not b and sets == 0 and not select(3, ns.Boost.Progress())  -- still rating: not yet
    r.thumb:SetDesaturated(dim)
    local fit = DB.Fit(d, DB.Level())
    r.level:SetText(d.min > 0 and L.levels:format(d.min, d.max) or L.levelUnknown)
    T.Paint(r.level, S.FitRole(fit))
    local pill = (r.level:GetStringWidth() or 60) + 20
    r.name:SetWidth(math.max(40, width - x - pill))
    r.name:SetText(DB.Name(d))
    T.Paint(r.name, selected and "text" or dim and "textDim" or "text")
    for _, line in ipairs(r.chevron.lines) do T.Paint(line, selected and "text" or "textMuted") end
    local lit = b ~= nil or lineLit == true
    r.lit = lit
    r.boostText = nil
    if forMe then
        r.boostText = line
    elseif b then
        r.boostText = S.Upgrade(b) .. (b.count > 1 and (", " .. L.upgrades:format(b.count)) or "")
    elseif dim then
        r.boostText = L.noUpgrade
    end
    if sets > 0 then  -- the set pieces join the boost's figures, never replace them
        local count = sets == 1 and L.setCountOne or L.setCount:format(sets)
        r.boostText = r.boostText and not dim and (r.boostText .. ", " .. count) or count
        lit = lit or not ns.Boost.Active()
        r.lit = lit
    end
    r.boost:SetShown(r.boostText ~= nil)
    r.meta:SetShown(r.boostText == nil)
    r.meta:SetText(Row.Meta(d))
    r.meta:SetWidth(width - x - 14)
    r.boost:SetText(r.boostText or "")
    T.Paint(r.boost, lit and "accent" or "textMuted")
    r.boost:SetWidth(width - x - 14)
    r.edge:SetShown(lit or selected)
    T.Paint(r.edge, "accent", lit and 1 or 0.45)
    r:Show()
end
