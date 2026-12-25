--[[
  DropsPage: everything a dungeon drops on one page, grouped by boss (then the instance's own drops and what its
  other creatures drop: Database.Trash), each group a caption with a hairline (number, name: a click on it opens the
  boss's page) and its LootGrid. The window's filters narrow it: with sets on
  only set pieces, else with a search that hits items only those; a line says what filters it. A hidden group gives
  its icons back to the shared pool.
  DropsPage.Create(content, onBoss) -> p   onBoss(index);  p:Set(d, width) -> height;  p:SetShown(on)
  DropsPage.Filter(d) -> keep(itemID) | nil, what (text) | nil;  DropsPage.Has(d) -> it drops anything known
  DropsPage.Group(p) -> a group (p = { content, onBoss(index) });  DropsPage.Caption(g, text, width) (g.index set:
  a link) - the wishlist page groups the same way
  Registered as the view "drops" (Views), after the boss numbers, for a dungeon that drops anything known.
]]
local _, ns = ...
local T, S, DB = Sendit.Theme, ns.Style, ns.Database
local L = ns.L
local Page = {}
ns.DropsPage = Page
local GAP = 14

local function Groups(d)
    local out = {}
    for i, boss in ipairs(d and d.bosses or {}) do
        if #boss.loot > 0 then out[#out + 1] = { boss = boss, index = i } end
    end
    local drops = d and DB.Drops(d)
    if drops then out[#out + 1] = { boss = drops, name = DB.BossName(drops) } end
    local trash = d and DB.Trash(d)
    if trash then out[#out + 1] = { boss = { loot = {}, known = true }, rows = trash, name = L.trash } end
    return out
end

function Page.Has(d)
    if d.drops or DB.Trash(d) then return true end
    for _, boss in ipairs(d.bosses) do if #boss.loot > 0 then return true end end
    return false
end

function Page.Filter(d)
    if ns.Sets.On() then return ns.Sets.Hit, L.filterSets end
    if not ns.Find.Active() then return nil end
    for _, g in ipairs(Groups(d)) do
        for _, row in ipairs(g.rows or DB.Loot(g.boss)) do
            if ns.Find.Item(row[1]) then return ns.Find.Item, "\"" .. (ns.State.Get("query") or "") .. "\"" end
        end
    end
    return nil
end

-- a group: its caption (a boss's opens its page: hover and the tooltip say so) with a hairline to the edge, its grid
local function Group(p)
    local g = CreateFrame("Frame", nil, p.content)
    g.head = CreateFrame("Button", nil, g)
    g.head:SetPoint("TOPLEFT", -4, 2)
    g.head:SetHeight(18)
    g.hover = T.Fill(g.head, "hover", "HIGHLIGHT")
    g.hover:SetAllPoints()
    g.caption = T.Text(g.head, S.font.caption, "textDim")
    g.caption:SetPoint("LEFT", 4, 0)
    g.caption:SetJustifyH("LEFT")
    g.caption:SetWordWrap(false)
    g.line = T.Fill(g, S.surface.hairline, "ARTWORK")
    g.line:SetHeight(1)
    g.line:SetPoint("RIGHT", g, "TOPRIGHT", 0, -7)
    g.grid = ns.LootGrid.Create(g)
    g.grid:SetPoint("TOPLEFT", 0, -20)
    g.head:SetScript("OnClick", function() if g.index then p.onBoss(g.index) end end)
    g.head:SetScript("OnEnter", function(self)
        if not g.index then return end
        GameTooltip:SetOwner(self, "ANCHOR_TOPLEFT")
        GameTooltip:SetText(L.openBoss, T.Color("text"))
        GameTooltip:Show()
    end)
    g.head:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return g
end

local function Caption(g, text, width)
    g.caption:SetText(text)
    local w = math.min(g.caption:GetStringWidth() or 0, width - 40)
    g.caption:SetWidth(math.max(20, w + 2))
    local link = g.index ~= nil
    g.hover:SetShown(link)
    g.head:SetWidth(w + 8)
    g.head:EnableMouse(link)
    g.line:ClearAllPoints()
    g.line:SetPoint("LEFT", g, "TOPLEFT", w + 12, -7)
    g.line:SetPoint("RIGHT", g, "TOPRIGHT", 0, -7)
end

local function Set(p, d, width)
    local inner = width - 2 * S.space.inner
    local keep, what = Page.Filter(d)
    local y = 0
    p.note:SetShown(what ~= nil)
    if what then
        p.note:SetWidth(inner)
        p.note:SetText(L.dropsFiltered:format(what))
        p.note:ClearAllPoints()
        p.note:SetPoint("TOPLEFT", S.space.inner, 0)
        y = p.note:GetStringHeight() + 10
    end
    local used = 0
    for _, e in ipairs(Groups(d)) do
        local g = p.groups[used + 1] or Group(p)
        p.groups[used + 1] = g
        local h = g.grid:Set(e.boss, inner, keep, e.rows)
        if h > 0 then
            used = used + 1
            g.index = e.index
            g:SetSize(inner, 20 + h)
            Caption(g, e.index and (("%02d  "):format(e.index) .. DB.BossName(e.boss)) or e.name, inner)
            g:ClearAllPoints()
            g:SetPoint("TOPLEFT", S.space.inner, -y)
            g:Show()
            y = y + 20 + h + GAP
        else
            g.grid:Release()
            g:Hide()
        end
    end
    for i = used + 1, #p.groups do
        p.groups[i].grid:Release()
        p.groups[i]:Hide()
    end
    p.none:SetShown(used == 0)
    if used == 0 then
        p.none:ClearAllPoints()
        p.none:SetPoint("TOPLEFT", S.space.inner, -y)
        p.none:SetText(L.dropsNone)
        y = y + 20
    end
    return y
end

function Page.Create(content, onBoss)
    local p = { content = content, onBoss = onBoss, groups = {} }
    p.note = T.Text(content, S.font.meta, "textMuted")
    p.note:SetJustifyH("LEFT")
    p.none = T.Text(content, S.font.meta, "textMuted")
    p.Set = Set
    function p:SetShown(shown)
        if shown then return end
        self.note:Hide()
        self.none:Hide()
        for _, g in ipairs(self.groups) do
            g.grid:Release()
            g:Hide()
        end
    end
    return p
end

Page.Group, Page.Caption = Group, Caption

ns.Views.Register({ key = "drops", order = 30, available = Page.Has, label = function() return L.drops end,
    tip = function() return L.allDrops end,
    create = function(parent, ctx) return Page.Create(parent, ctx.show) end,
    set = function(p, d, _, width) return p:Set(d, width) end })
