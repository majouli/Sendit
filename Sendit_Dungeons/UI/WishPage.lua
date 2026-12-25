--[[
  WishPage: the character's wishlist on one page (WishGroups) - a title with the count and how many are owned, then
  per dungeon a section head (Section: portal glyph, its name, a hairline) and per boss the drops page's group
  (DropsPage.Group: number and name, a click opens the boss's page) with its LootGrid. An owned item shows "owned"
  instead of its chance and no star; a click on an item opens its boss's page with the icon focused (Router item
  target), a right click takes it off the list. Wishes changed while it is shown repaint it; hidden, its grids give
  their icons back to the pool.
  Registered as the global view "wishlist" (Views): its strip tab shows on every dungeon while the list holds items.
  WishPage.Create(content, ctx) -> p;  p:Set(width) -> height;  p:SetShown(on)
]]
local _, ns = ...
local T, S, DB = Sendit.Theme, ns.Style, ns.Database
local L = ns.L
local WishPage = {}
ns.WishPage = WishPage
local GAP, CAPTION, HEAD = 14, 20, 34

local function Open(target) ns.Router.Open(target) end

local function Count()
    local list = ns.Wishlist
    return list and type(list.All) == "function" and #list.All() or 0
end

local function Group(p)
    local holder = {}
    local g = ns.DropsPage.Group({ content = p.content,
        onBoss = function(index) Open({ dungeon = holder.g.dungeon, boss = index }) end })
    holder.g = g
    return g
end

local function Heading(p, i)
    local h = p.headings[i]
    if not h then
        h = CreateFrame("Frame", nil, p.content)
        ns.Section.Head(h)
        p.headings[i] = h
    end
    return h
end

local function Rows(d, e)
    for _, row in ipairs(e.rows) do
        if row.owned then row.label, row.tip = L.wishOwned, L.wishOwnedTip end
        row.open = function(itemID) Open({ dungeon = d and d.id, boss = e.index, item = itemID }) end
    end
    return e.rows
end

local function Head(p, i, text, width, y)
    local h = Heading(p, i)
    h.caption:SetText(text)
    h:SetSize(width, HEAD - 6)
    h:ClearAllPoints()
    h:SetPoint("TOPLEFT", 0, -y)
    h:Show()
    return y + HEAD
end

local function Place(g, e, d, width, y, caption)
    g.dungeon, g.index = d and d.id, d and e.index or nil
    local h = g.grid:Set(e.boss or { loot = {} }, width, nil, Rows(d, e))
    g:SetSize(width, CAPTION + h)
    ns.DropsPage.Caption(g, caption, width)
    g:ClearAllPoints()
    g:SetPoint("TOPLEFT", S.space.inner, -y)
    g:Show()
    return y + CAPTION + h + GAP
end

local function Set(p, width)
    local inner = width - 2 * S.space.inner
    local groups, other, count, owned = ns.WishGroups.Of()
    p.title:SetText(L.wishTitle)
    p.summary:SetText(count > 0 and L.wishSummary:format(count, owned) or L.wishEmpty)
    p.summary:SetWidth(inner)
    local y = 34 + p.summary:GetStringHeight()
    local used, heads = 0, 0
    local function Next()
        used = used + 1
        p.groups[used] = p.groups[used] or Group(p)
        return p.groups[used]
    end
    for _, entry in ipairs(groups) do
        heads = heads + 1
        y = Head(p, heads, DB.Name(entry.d), width, y)
        for _, e in ipairs(entry.bosses) do
            local caption = e.index and (("%02d  "):format(e.index) .. DB.BossName(e.boss)) or DB.BossName(e.boss)
            y = Place(Next(), e, entry.d, inner, y, caption)
        end
    end
    if other then
        heads = heads + 1
        y = Head(p, heads, L.wishOther, width, y)
        y = Place(Next(), { rows = other }, nil, inner, y, "")
    end
    for i = used + 1, #p.groups do
        p.groups[i].grid:Release()
        p.groups[i]:Hide()
    end
    for i = heads + 1, #p.headings do p.headings[i]:Hide() end
    return y
end

function WishPage.Create(content, ctx)
    local p = { content = content, groups = {}, headings = {}, shown = false }
    p.title = T.Text(content, S.font.heading, "text")
    p.title:SetPoint("TOPLEFT", S.space.inner, 0)
    p.summary = T.Text(content, S.font.meta, "textMuted")
    p.summary:SetPoint("TOPLEFT", p.title, "BOTTOMLEFT", 0, -6)
    p.summary:SetJustifyH("LEFT")
    p.Set = Set
    function p:SetShown(on)
        self.shown = on
        self.title:SetShown(on)
        self.summary:SetShown(on)
        if on then return end
        for _, g in ipairs(self.groups) do
            g.grid:Release()
            g:Hide()
        end
        for _, h in ipairs(self.headings) do h:Hide() end
    end
    ns.Signals.On("wish", function()
        if p.shown and content:IsVisible() then ns.Signals.Schedule("wishPage", 0.1, ctx.refresh) end
    end)
    return p
end

ns.Views.Register({ key = "wishlist", order = 90, scope = "global",
    available = function() return Count() > 0 end,
    label = function() return L.wishTab:format(Count()) end,
    tip = function() return L.wishTitle end,
    create = function(parent, ctx) return WishPage.Create(parent, ctx) end,
    set = function(p, _, _, width) return p:Set(width) end })
