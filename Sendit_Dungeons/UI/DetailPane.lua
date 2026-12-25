--[[
  DetailPane: the browser's right pane, one page at a time under a head that never scrolls - the loading-screen
  banner (BANNER px), title (one line, a long one ends before the map button), meta line (level fit, kind or a raid its size, bosses), map
  button (when the maps service has its map) and the BossStrip (the views' tabs, boss numbers, previous / next). The
  pages are the registered Views (Overview, a boss under the fixed BossHead, Drops); a view is created on its first
  show, only the shown page is built. A newly picked dungeon opens at
  its default page (Router.Default); a newly shown page's boss becomes the list's picked boss (State boss);
  repainting the same page keeps its scroll, another page starts at the top.
  DetailPane.Create(frame) builds frame.detail / banner / detailTitle / detailMeta / mapButton / strip / bossHead /
    detailScroll / detailEmpty; frame.pages[view key] = the views built so far
  DetailPane.Paint(frame);  DetailPane.Place(frame) (geometry only: a resize);  DetailPane.Stale(frame) -> the size
    changed since the last paint;  DetailPane.ItemArrived(itemID);  DetailPane.Release() (window closed)
  DetailPane.ShowBoss(i) / ShowOverview() / ShowDrops() / Show(page);  DetailPane.Shown() -> boss index | nil
  DetailPane.Page() -> page
  DetailPane.Reset() (the picked dungeon opens at its default page again);  the page is State's page / pageFor  DetailPane.OnShown(fn(index, page))
  DetailPane.builds: how many times a page was built (tests); Paint is timed (Perf "page")
  A dungeon's spells and the displays its bosses lack (Faces) are asked for when it is picked; a boss page whose
  spells' data has not come stays hidden up to HOLD s and then shows laid out once (no icons or texts moving after it shows).
]]
local _, ns = ...
local L, DB, S, Model = ns.L, ns.Database, ns.Style, ns.ListModel
local T, W = Sendit.Theme, Sendit.Widgets
local Pane = {}
ns.DetailPane = Pane
Pane.builds = 0
local BANNER, GAP = 96, 6
local HOLD = 0.4  -- seconds a new boss page stays hidden while its spells' data comes (it then shows laid out once)
local holding = nil  -- the page held hidden: { id, page }
local pane, ctx
local built = {}  -- view key -> its built page (Views: built on its first show)
local State = ns.State
local painted = {}
local listeners = {}

function Pane.OnShown(fn) listeners[#listeners + 1] = fn end
function Pane.Page() return State.Get("page") end
function Pane.Shown()
    local page = State.Get("page")
    return State.Get("pageFor") == State.Get("dungeon") and type(page) == "number" and page or nil
end
function Pane.Reset() State.Set("pageFor", nil) end

function Pane.Show(page)
    State.Set("pageFor", State.Get("dungeon"))
    State.Set("page", page)
    if pane and pane:IsShown() then Pane.Paint(pane) end
end
function Pane.ShowBoss(i) Pane.Show(i) end
function Pane.ShowOverview() Pane.Show("overview") end
function Pane.ShowDrops() Pane.Show("drops") end

local function HasArt(d) return d ~= nil and d.art ~= nil and d.art ~= 0 end

-- where the head's parts go; the scroll area starts under the strip (a boss page: under its head)
function Pane.Place(frame)
    local d = Model.Picked()
    local m = frame.metrics
    local art = HasArt(d)
    local stripTop = art and (BANNER + 2) or S.size.detailHead
    local titleY = art and -(BANNER - 50) or -6
    frame.mapButton:ClearAllPoints()
    frame.mapButton:SetPoint("TOPRIGHT", -S.space.inner, titleY + 2)
    frame.detailTitle:ClearAllPoints()
    frame.detailTitle:SetPoint("TOPLEFT", S.space.inner, titleY)
    if frame.mapButton:IsShown() then
        frame.detailTitle:SetPoint("RIGHT", frame.mapButton, "LEFT", -8, 0)
    else
        frame.detailTitle:SetPoint("RIGHT", -S.space.inner, 0)
    end
    frame.strip:ClearAllPoints()
    frame.strip:SetPoint("TOPLEFT", S.space.inner, -stripTop)
    frame.strip:SetWidth(m.right - 2 * S.space.inner)
    local top = stripTop + ns.BossStrip.HEIGHT + GAP
    local view = d and State.Get("pageFor") == d.id and ns.Views.For(State.Get("page"))
    if view and view.head then
        frame.bossHead:ClearAllPoints()
        frame.bossHead:SetPoint("TOPLEFT", S.space.inner, -top)
        top = top + ns.BossHead.HEIGHT + GAP + 2
    end
    frame.detailScroll:ClearAllPoints()
    frame.detailScroll:SetPoint("TOPLEFT", 0, -top)
    frame.detailScroll:SetSize(m.right, math.max(1, m.height - top))
    frame.detailScroll.content:SetWidth(m.right)
end

local function Banner(frame, d)
    local art = ns.Art.Screen(frame.banner, d, frame.metrics.right, BANNER)
    frame.bannerFade:SetShown(art)
    if art then
        local r, g, b = T.Color(S.surface.window)
        pcall(frame.bannerFade.SetGradient, frame.bannerFade, "VERTICAL", CreateColor(r, g, b, 1), CreateColor(r, g, b, 0))
    end
    frame.mapButton:SetShown(ns.Facts.HasMap(d))
end

local function Meta(d)
    local fit = DB.Fit(d, DB.Level())
    local _, _, _, hex = S.Hex(S.FitRole(fit))
    local level = d.min > 0 and L.levels:format(d.min, d.max) or L.levelUnknown
    local fitWord = ({ fits = L.fitsYou, above = L.aboveYou, below = L.belowYou })[fit]
    local parts = { hex .. level .. (fitWord and (" (" .. fitWord .. ")") or "") .. "|r",
        (d.raid and d.map ~= 0 and (d.players or 0) > 0) and (L.raid .. ", " .. L.players:format(d.players)) or DB.Kind(d),
        #d.bosses == 1 and L.bossesOne or L.bosses:format(#d.bosses) }
    return table.concat(parts, ", ")
end

-- every built page but the shown one hidden (nil: all)
local function HideOthers(frame, shown)
    for key, v in pairs(built) do if key ~= shown then v:SetShown(false) end end
    local view = shown and ns.Views.Get(shown)
    frame.bossHead:SetShown(view ~= nil and view.head == true)
end

-- the shown view's page, built on its first show -> height, the view and its page
local function Body(frame, d, page)
    local view = ns.Views.For(page)
    local v = built[view.key]
    if not v then
        v = view.create(frame.detailScroll.content, ctx)
        built[view.key], frame.pages[view.key] = v, v
    end
    HideOthers(frame, view.key)
    v:SetShown(true)
    return view.set(v, d, page, frame.metrics.right, ctx), view, v
end

function Pane.Paint(frame)
    local d = Model.Picked()
    frame.detailEmpty:SetShown(d == nil)
    frame.detailEmpty:SetText(#Model.results == 0 and "" or L.pick)  -- an empty list says why itself
    frame.detailTitle:SetText(d and DB.Name(d) or "")
    frame.detailMeta:SetText(d and Meta(d) or "")
    frame.strip:SetShown(d ~= nil)
    Banner(frame, d)
    if not d then
        HideOthers(frame, nil)
        painted = {}
        return
    end
    if State.Get("pageFor") ~= d.id then State.Set({ pageFor = d.id, page = ns.Router.Default(d) }) end
    local page = ns.Router.Valid(d, State.Get("page"))
    State.Set("page", page)
    local changed = painted.id ~= d.id or painted.page ~= page
    if painted.id ~= d.id then
        ns.BossBody.Prefetch(d)
        ns.Faces.Prefetch(ns.Faces.Of(d.map), frame)  -- portraits the data lacks (Signals "faces" repaints)
    end
    Pane.Place(frame)
    frame.strip:Set(d, page, frame.metrics.right - 2 * S.space.inner)
    local y, view, v = Body(frame, d, page)
    Pane.builds = Pane.builds + 1
    local scroll = frame.detailScroll
    scroll.content:SetHeight(math.max(1, y))
    scroll:SetVerticalScroll(changed and 0 or scroll:GetVerticalScroll())
    painted = { id = d.id, page = page, w = frame:GetWidth(), h = frame:GetHeight() }
    local waits = view.waiting ~= nil and view.waiting(v) == true
    if changed then
        holding = nil
        if waits then  -- shown once its spells came (OnLoaded lays it out again) or after HOLD s
            holding = { id = d.id, page = page }
            scroll.content:SetAlpha(0)
            ns.Signals.Schedule("hold", HOLD, function() if holding then Pane.Reveal(scroll) end end, true)
        else
            T.FadeIn(scroll.content, 0.25)
        end
        State.Set("boss", Pane.Shown())  -- the page's boss is the list's picked boss
        for _, fn in ipairs(listeners) do fn(Pane.Shown(), page) end
    elseif holding and not waits then
        Pane.Reveal(scroll)
    end
end

-- a held page shows (laid out with what came)
function Pane.Reveal(scroll)
    holding = nil
    ns.Signals.Cancel("hold")
    scroll.content:SetAlpha(1)
    T.FadeIn(scroll.content, 0.2)
end

function Pane.Stale(frame)
    return painted.id ~= nil and (painted.w ~= frame:GetWidth() or painted.h ~= frame:GetHeight())
end

-- an item's data came: its icons repaint (collected for 0.3 s), nothing else
local arrived = nil
function Pane.ItemArrived(itemID)
    if arrived then arrived[itemID] = true return end
    arrived = { [itemID] = true }
    ns.Signals.Schedule("items", 0.3, function()
        local ids = arrived
        arrived = nil
        if pane and pane:IsShown() then ns.LootGrid.Repaint(ids) end
    end)
end

function Pane.Release()
    for _, v in pairs(built) do if v.Release then v:Release() end end
    painted = {}
end

ns.Perf.Wrap(Pane, "Paint", "page")

function Pane.Create(frame)
    pane = frame
    frame.detail = CreateFrame("Frame", nil, frame)
    pcall(frame.detail.SetClipsChildren, frame.detail, true)
    local i = S.space.inner
    frame.banner = frame.detail:CreateTexture(nil, "BACKGROUND", nil, 1)
    frame.banner:SetPoint("TOPLEFT")
    frame.banner:SetPoint("TOPRIGHT")
    frame.banner:SetHeight(BANNER)
    frame.bannerFade = frame.detail:CreateTexture(nil, "BACKGROUND", nil, 2)
    frame.bannerFade:SetColorTexture(1, 1, 1, 1)
    frame.bannerFade:SetPoint("BOTTOMLEFT", frame.banner, "BOTTOMLEFT")
    frame.bannerFade:SetPoint("BOTTOMRIGHT", frame.banner, "BOTTOMRIGHT")
    frame.bannerFade:SetHeight(BANNER * 0.8)
    frame.detailTitle = T.Text(frame.detail, S.font.heading, "text")
    frame.detailTitle:SetPoint("TOPLEFT", i, -6)
    frame.detailTitle:SetPoint("RIGHT", -i, 0)
    frame.detailTitle:SetJustifyH("LEFT")
    frame.detailTitle:SetWordWrap(false)
    frame.detailMeta = T.Text(frame.detail, S.font.meta, "textDim")
    frame.detailMeta:SetPoint("TOPLEFT", frame.detailTitle, "BOTTOMLEFT", 0, -6)
    frame.detailMeta:SetPoint("RIGHT", frame.detailTitle, "RIGHT")
    frame.detailMeta:SetJustifyH("LEFT")
    frame.detailMeta:SetWordWrap(false)
    -- the instance's map in Sendit Maps (when that module is on and has one)
    frame.mapButton = W.Button(frame.detail, Sendit.Locale.Text(L, "map"), function() ns.Facts.OpenMap(Model.Picked()) end)
    frame.mapButton:SetPoint("TOPRIGHT", -i, -4)
    frame.mapButton:Hide()
    frame.mapButton:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:SetText(L.mapTip, T.Color("text"))
        GameTooltip:Show()
    end)
    frame.mapButton:HookScript("OnLeave", function() GameTooltip:Hide() end)
    frame.strip = ns.BossStrip.Create(frame.detail, Pane.Show)
    frame.bossHead = ns.BossHead.Create(frame.detail)
    frame.bossHead:Hide()
    frame.detailScroll = W.ScrollArea(frame.detail)
    frame.detailScroll:SetPoint("TOPLEFT", 0, -S.size.detailHead)
    ctx = { refresh = function() if frame:IsShown() then Pane.Paint(frame) end end, show = Pane.Show,
        head = frame.bossHead }
    frame.pages = {}
    frame.detailEmpty = T.Text(frame.detail, S.font.meta, "textMuted")
    frame.detailEmpty:SetPoint("CENTER")
end
