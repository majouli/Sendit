--[[
  Window: the dungeon browser - the frame, its toolbar wired to the list, the two panes (ListPane left, DetailPane
  right; what the list holds is ListModel's) and when each repaints. Picking a dungeon opens its bosses under it in the
  list, a second click folds them (the page stays); a boss click picks it and shows its page (ShowBoss), the page's
  boss strip picks it back in the list; the picked row scrolls into view. The search (Find) hits dungeons, bosses and
  items: a new search opens the first hit boss's page; items that arrive later and hit bring the list again. The
  picked dungeon, its open state, the list's scroll and the window's place last across sessions (module account
  section: picked, open, listScroll, point). Opened inside an instance with nothing asked for, it shows that dungeon at
  its next boss (Router.Here); OpenAt resolves its page through Router (an item target: its icon scrolled into view, Focus). While the boost rates, the list repaints at most every THROTTLE s and the page every
  DETAIL s; an arriving item repaints only its own icons. It listens to Signals (boost, found, wish, settings, faces,
  show, close); every wait is a Signals.Schedule. Opening builds the page once; a resize lays the list out at
  once and the page RESIZE s after the last size change. Hidden it does no work: item arrivals are heard only while
  shown, every other change is skipped (opening repaints both panes).
  Window:Open(text) / OpenAt(id, bossIndex | target) / Search(text, keep[, listOnly]) / Pick(id) / Refresh([listOnly]) /
  Resized() / RenderResults() / BoostChanged() / Hide() / IsShown();  Open and the boost repaint are timed (Perf)
]]
local _, ns = ...
local DB, S, Model = ns.Database, ns.Style, ns.ListModel
local ListPane, DetailPane = ns.ListPane, ns.DetailPane
local T, W = Sendit.Theme, Sendit.Widgets
local Signals = ns.Signals
local Schedule = Signals.Schedule
local Window = {}
ns.Window = Window
local frame
local THROTTLE = 1  -- seconds between list repaints while the boost rates items
local DETAIL = 4    -- seconds between page repaints while the boost rates items
local RESIZE = 0.2  -- seconds after the last size change before the page is built again
local opening = false

function Window:Pick(id)
    Model.Pick(id)
    self:Refresh()
    if frame then ListPane.Reveal(frame) end
end

-- a boss picked in the list (click, Enter): the page shows it
local function ShowBoss(index)
    Model.PickBoss(index)
    DetailPane.ShowBoss(index)
    ListPane.Render(frame)
end

-- a click on a dungeon row: another one is picked and opened, the picked one folds or unfolds
local function Clicked(id)
    Model.cursor = nil
    if Model.Toggle(id) then
        Window:Refresh()
    else
        Window:Refresh(true)
    end
    ListPane.Reveal(frame, true)
end

-- Enter on a row: a dungeon opens (never folds), a boss is picked
local function Opened(e)
    if e.boss then return ShowBoss(e.index) end
    if e.d.id ~= Model.picked then return Window:Pick(e.d.id) end
    if not Model.open then
        Model.SetOpen(true)
        Window:Refresh(true)
    end
    ListPane.Reveal(frame, true)
end

function Window:RenderResults() ListPane.Render(frame) end

function Window:Refresh(listOnly)
    if not frame or not frame:IsShown() then return end
    ns.Toolbar.Update(frame)
    ns.Layout.Apply(frame, ListPane.Head())  -- after the labels: chips size to their text
    ListPane.Paint(frame)
    if not listOnly then DetailPane.Paint(frame) end
end

-- while the window is dragged larger or smaller: the list and the page's frame follow, the page waits for the end
function Window:Resized()
    if not frame or not frame:IsShown() or opening then return end
    ns.Layout.Apply(frame, ListPane.Head())
    ListPane.Paint(frame)
    DetailPane.Place(frame)
    Schedule("resize", RESIZE, function()
        if frame:IsShown() and DetailPane.Stale(frame) then DetailPane.Paint(frame) end
    end, true)
end

function Window:Search(text, keep, listOnly)
    Model.Search(text, keep)
    if not keep and ns.Find.Active() then DetailPane.Reset() end  -- a new search: the page at its first boss hit
    self:Refresh(listOnly)
    ListPane.Scroll(frame, keep)
end

-- an item that arrived and hits the search: the list again (at most every FOUND s), the place kept
local FOUND = 0.5
Signals.On("found", function()
    if not frame or not frame:IsShown() then return end
    Schedule("found", FOUND, function()
        if frame:IsShown() and ns.Find.Active() then Window:Search(Model.query, true) end
    end)
end)

-- while items are rated, at most one list repaint per THROTTLE seconds and one card repaint per DETAIL
local detailAt = 0
function Window:BoostChanged()
    if not frame or not frame:IsShown() then return end
    if not select(3, ns.Boost.Progress()) then self:Search(Model.query, true) return end
    Schedule("boost", THROTTLE, function()
        if not frame:IsShown() then return end
        local cards = GetTime() - detailAt >= DETAIL
        if cards then detailAt = GetTime() end
        ns.Perf.Time("boost", Window.Search, Window, Model.query, true, not cards)
    end)
end

local function ItemArrived(_, _, itemID)
    if not frame or not frame:IsShown() or not Sendit.Safe.IsNumber(itemID) then return end
    DetailPane.ItemArrived(itemID)
end

local function Create()
    frame = CreateFrame("Frame", "SenditDungeonsWindow", UIParent)
    Sendit.ownFrames[frame] = true
    Sendit.Widgets.Stacked(frame)
    frame:Hide()
    frame:SetPoint("CENTER")
    frame:SetFrameStrata("DIALOG")
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    local background = T.Fill(frame, S.surface.window, "BACKGROUND")
    background:SetAllPoints()
    local _, _, _, alpha = T.Color(S.surface.window)
    T.Paint(background, S.surface.window, 1 / math.max(0.01, alpha))  -- opaque: the game must not show through
    local borders = T.Border(frame, "border")
    T.Decorate(frame, "window", { level = 10, onApply = function(_, on)
        for _, edge in ipairs(borders) do edge:SetShown(not on) end
    end })
    tinsert(UISpecialFrames, "SenditDungeonsWindow")
    local drag = CreateFrame("Frame", nil, frame)
    drag:SetPoint("TOPLEFT")
    drag:SetPoint("TOPRIGHT", -40, 0)
    drag:SetHeight(S.size.header)
    drag:SetFrameLevel(frame:GetFrameLevel() + 1)
    W.Movable(frame, drag, { store = ns.module.db, key = "point" })
    frame.drag = drag
    ns.Toolbar.Create(frame, {
        search = function(text) if text ~= Model.query then Window:Search(text) end end,
        refilter = function() Window:Search(Model.query) end,
        restart = function()
            frame.search:SetText("")
            Window:Search("")
        end,
        picked = function() return Model.picked end,
    })
    ListPane.Create(frame, { pick = Clicked, boss = ShowBoss, open = Opened })
    ListPane.Keys(frame)
    DetailPane.Create(frame)
    DetailPane.OnShown(function() ListPane.Render(frame) end)  -- the page's boss lit in the list
    frame:SetScript("OnShow", function(self)
        self:RegisterEvent("GET_ITEM_INFO_RECEIVED")
        if not opening then Window:Refresh() end
    end)
    frame:HookScript("OnHide", function(self)
        self:UnregisterEvent("GET_ITEM_INFO_RECEIVED")
        DetailPane.Release()  -- the page's texts and guide rows go with it
    end)
    frame:SetScript("OnEvent", ItemArrived)
    ns.Layout.Enable(frame)
end

-- the window shown, then one search builds both panes (OnShow builds nothing meanwhile); keep: the picked dungeon
-- stays even when the filter leaves it out
function Window:Open(text, keep)
    if ns.disabled then return end
    if not frame then Create() end
    local scroll = Model.query == nil and Model.Restore()  -- read before the first paint writes the place anew
    if not keep and not (text and text ~= "") and not frame:IsShown() then  -- inside an instance: there
        local here = ns.Router.Here()
        if here then
            ns.Router.Apply(here)
            keep, scroll = true, false
        end
    end
    opening = true
    frame:Front()
    opening = false
    if text and text ~= "" then
        frame.search:SetText(text)
        self:Search(text)
    elseif Model.query == nil then
        self:Search("", keep or Model.picked ~= nil)
        if scroll then frame.resultScroll:SetVerticalScroll(scroll) end
        if keep then ListPane.Reveal(frame) else ListPane.Render(frame) end
    else
        self:Search(Model.query or "", true)
        if keep then ListPane.Reveal(frame) end
    end
end

-- opens at a dungeon (any filter) on one of its bosses' pages (none or no such boss: its overview)
function Window:OpenAt(id, bossIndex)
    if ns.disabled then return end
    local t = type(id) == "table" and id or { dungeon = id, boss = bossIndex }
    if not DB.Get(t.dungeon) then return self:Open() end
    ns.Router.Apply(ns.Router.Resolve({ dungeon = t.dungeon, boss = t.boss, item = t.item,
        page = t.page or ((t.boss == nil and t.item == nil) and "overview" or nil) }))
    self:Open(nil, true)
    if frame then
        ListPane.Reveal(frame)
        ns.Focus.Reveal(frame.detailScroll)
    end
end

ns.Perf.Wrap(Window, "Open", "open")

function Window:Hide() if frame then frame:Hide() end end

function Window:IsShown() return frame ~= nil and frame:IsShown() end

Signals.On("boost", function() Window:BoostChanged() end)
Signals.On("settings", function() if frame then Window:Refresh() end end)
Signals.On("faces", function() if frame then Window:Refresh() end end)  -- learned displays: the portraits
Signals.On("wish", function()  -- the boss rows' counts, the wishlist tab
    if not Window:IsShown() then return end
    ListPane.Render(frame)
    local s = frame.strip
    if s:IsShown() and s.d then s:Set(s.d, s.page, s.width) end
end)
Signals.On("show", function(target)
    if target.dungeon then Window:OpenAt(target) else Window:Open(target.query) end
end)
Signals.On("close", function() Window:Hide() end)

Sendit:AddLauncher({
    module = ns.module,
    key = "dungeons", order = 40, icon = "Interface\\AddOns\\Sendit_Dungeons\\Media\\Icon", title = "Dungeons",
    toggle = function() if Window:IsShown() then Window:Hide() else Window:Open() end end,
    shown = function() return Window:IsShown() end,
})
