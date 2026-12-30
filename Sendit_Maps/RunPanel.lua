--[[
  RunPanel: the panel beside the map window for the instance shown - this run (time, gold, experience, bosses down;
  RunStats) and the Reals still to take today there (Reals): at the top level a tile of their own in place of the
  experience, below it a line under the bosses, a search field (RunSearch: the parts show only what matches, the ones without a hit fold, the
  map fades the bosses and quests not found; Enter: the way to the first boss found, Escape clears), below it parts that fold (account: db.runOpen) in one scrolling list: the run picked
  as boss cards (RunRoute; only where runs exist), the instance's quests from the "quests" service as rows (RunQuests) -
  under a heading the log's quests only an item from here makes part of - and its loot (RunLoot). The boss panel lies over it while a boss is shown. A tab on its outer edge folds the
  whole panel away and back (account: db.runShown).
  RunPanel.Create(window) -> panel;  panel:ShowFor(id);  panel:Place();  panel:OnlyBosses(keep(npc) | nil) the
  bosses whose loot is listed (the level shown)
]]
local _, ns = ...
local T, W = Sendit.Theme, Sendit.Widgets
local L = ns.L
local RunPanel = {}
ns.RunPanel = RunPanel

local WIDTH, PAD, HEAD, GUTTER = 290, 14, 26, 12  -- GUTTER: room for the scroll bar
local EXTRA_HEAD = 20  -- the heading over the log's other quests

local Clock, Gold, Short = ns.Fmt.Clock, ns.Fmt.Gold, ns.Fmt.Short
local Plain, Call = Sendit.Safe.Plain, Sendit.Safe.Call

local function AtTop()
    local level = Plain(Call(UnitLevel, "player"), "number")
    return level ~= nil and level >= (Plain(Call(GetMaxPlayerLevel), "number") or 60)
end

local function Tile(parent)
    local t = CreateFrame("Frame", nil, parent)
    t:SetHeight(46)
    T.Fill(t, "panelAlt", "BACKGROUND"):SetAllPoints()
    t.label = T.Text(t, "caption", "textMuted")
    t.label:SetPoint("TOPLEFT", 8, -6)
    t.value = T.Text(t, "label", "text")
    t.value:SetPoint("TOPLEFT", t.label, "BOTTOMLEFT", 0, -3)
    t.value:SetPoint("RIGHT", -6, 0)
    t.sub = T.Text(t, "caption", "textDim")
    t.sub:SetPoint("TOPLEFT", t.value, "BOTTOMLEFT", 0, -1)
    t.sub:SetPoint("RIGHT", -6, 0)
    t.sub:SetWordWrap(false)
    t:EnableMouse(true)
    t:SetScript("OnEnter", function(self)  -- t.tip: what the tile's numbers mean (nil: no tooltip)
        if not self.tip then return end
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:SetText(self.tip, 1, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    t:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return t
end

-- a part's header: chevron, title, count; a click folds the part
local function Section(panel, key)
    local h = CreateFrame("Button", nil, panel.list.content)
    h:SetHeight(HEAD)
    h.hover = T.Fill(h, "hover", "BACKGROUND")
    h.hover:SetAllPoints()
    h.hover:Hide()
    h.chevron = W.Chevron(h, "textMuted", "down")
    h.chevron:SetPoint("LEFT", 4, 0)
    h.title = T.Text(h, "heading", "text")
    h.title:SetPoint("LEFT", 18, 0)
    h.count = T.Text(h, "small", "textMuted")
    h.count:SetPoint("LEFT", h.title, "RIGHT", 8, 0)
    h.key = key
    h:SetScript("OnEnter", function(self) self.hover:Show() end)
    h:SetScript("OnLeave", function(self) self.hover:Hide() end)
    h:SetScript("OnClick", function(self)
        local open = panel:Open()
        open[self.key] = not open[self.key]
        panel:Layout()
    end)
    return h
end

local Methods = {}

-- which parts are unfolded (account wide)
function Methods:Open()
    local db = ns.module.db
    db.runOpen = db.runOpen or { quests = true, loot = true }
    if db.runOpen.route == nil then db.runOpen.route = true end
    return db.runOpen
end

-- the parts open now: while searching, the ones with hits open and the others closed (the choice kept for after)
function Methods:Unfolded()
    local open = self:Open()
    if not self.match then return open end
    return { route = open.route, quests = (self.questCount or 0) > 0, loot = self.loot:Count() > 0 }
end

function Methods:Wanted() return ns.module.db.runShown ~= false and not ns.Caves.Is(self.id) end

-- the tab: on the panel's outer edge while it shows, on the window's edge while it is folded away. Anchored to
-- the window only, by its TOP; moved by that one anchor
function Methods:PlaceTab()
    local window, tab = self.window, self.tab
    local right = window:GetRight()
    local onRight = not (right and right + WIDTH > UIParent:GetRight())
    local shown = self:IsShown()
    local out = shown and (WIDTH - 2) or -1
    local x = (window:GetWidth() or 0) / 2 + out + tab:GetWidth() / 2  -- moved, never let go (see BossPanel.Beside)
    if not onRight then x = -x end
    if tab.placedX ~= x and pcall(tab.SetPoint, tab, "TOP", window, "TOP", x, -84) then tab.placedX = x end
    tab.chevron:Point((shown == onRight) and "left" or "right")
end

function Methods:Place()
    ns.BossPanel.Beside(self, self.window, WIDTH)
    self:PlaceTab()
end

function Methods:Toggle()
    ns.module.db.runShown = not self:Wanted()
    if self:Wanted() then
        self:Show()
        T.FadeIn(self, 0.2, 0)
    else
        self:Hide()
    end
    self:PlaceTab()
end

function Methods:PaintRun()
    local stats = self.id and ns.RunStats.Get(self.id)
    self.clock:SetText(stats and Clock(stats.seconds) or "--:--")
    T.Paint(self.clock, stats and (stats.done and "success" or stats.running and "text" or "textDim") or "textMuted")
    self.state:SetText(not stats and L.runIdle or stats.done and L.runDone or not stats.running and L.runAway or "")
    local hours = stats and math.max(stats.seconds, 60) / 3600
    self.gold.value:SetText(stats and Gold(stats.gold) or "-")
    self.gold.sub:SetText(stats and stats.gold > 0 and L.perHour:format(Gold(math.floor(stats.gold / hours))) or "")
    local id = self.id
    local left, worth = ns.Reals.Instance(id)
    local icon = ("|T%d:0|t"):format(ns.Reals.ICON)
    local top, xp = AtTop(), self.xp
    xp.key = top and "runRealsTile" or "runXp"
    xp.label:SetText(L[xp.key])
    if top then  -- still to take of all here, green once all are taken; that they are daily: the tooltip
        xp.value:SetText(worth > 0 and ("%s %d / %d"):format(icon, left, worth) or "-")
        T.Paint(xp.value, worth > 0 and left == 0 and "success" or "text")
        xp.sub:SetText("")
        xp.tip = worth > 0 and L.runRealsTip:format(left, worth) or nil
    else
        xp.value:SetText(stats and Short(stats.xp) or "-")
        T.Paint(xp.value, "text")
        xp.sub:SetText(stats and stats.xp > 0 and L.perHour:format(Short(stats.xp / hours)) or "")
        xp.tip = nil
    end
    local down, all = ns.BossTally.Count(id, function(npc, info) return ns.Kills.Killed(id, info.enc, npc) end)
    self.bosses.value:SetText(all > 0 and ("%d / %d"):format(down, all) or "-")
    self.bosses.sub:SetText(not top and worth > 0 and L.runReals:format(icon, left, worth) or "")
    self.bosses.tip = not top and worth > 0 and L.runRealsTip:format(left, worth) or nil
    self.ticking = stats ~= nil and stats.running and not stats.done
end

function Methods:PaintQuests()
    local svc = Sendit.Service("quests")
    local list = svc and svc.ForInstance and self.id and svc.ForInstance(self.id)
    if list and self.match then  -- the search: by name, what to do and the log's lines
        local found = {}
        for _, q in ipairs(list) do
            if self.match(q.name, q.goal, table.concat(q.progress or {}, "\n")) then found[#found + 1] = q end
        end
        list = found
    end
    ns.RunQuests.Fill(self.rows, list or {}, self.list.content)
    self.questCount = list and #list or 0
    local finished = 0
    for _, q in ipairs(list or {}) do if q.state == "done" then finished = finished + 1 end end
    self.questHead.count:SetText(self.questCount > 0 and (finished .. " / " .. self.questCount) or "")
    self.empty:SetText(svc and L.noQuests or L.questsOff)
    self:Layout()
end

function Methods:PaintLoot() self.loot:Fill(self.id) end  -- counted as its slices come (onGrow)

function Methods:CountLoot()
    local n = self.loot:Count()
    self.lootHead.count:SetText(n > 0 and n or "")
    if self.match then self:PaintFound() end
    self:Layout()
end

-- the search: every part filtered by it, the map fading what it did not find
function Methods:Search(text)
    self.match = ns.RunSearch.Matcher(text)
    self.route.match = self.match
    self.loot:Match(self.match)
    self.list:SetVerticalScroll(0)
    self:PaintQuests()
    self:CountLoot()
    if not self.match then ns.Window.Highlight(nil) end
end

-- the map fades what was not found; first: the first boss found in the kill order (the map shows its level)
function Methods:PaintFound()
    local bosses, quests = self.loot:Hits(), {}
    local first
    for _, g in ipairs(self.loot:Order()) do
        local group = self.loot.groups[g]
        if not first and group and not group.anywhere and bosses[group.npc] then first = group.npc end
    end
    for _, b in ipairs(self.id and ns.Spots.Of(self.id, "boss") or {}) do  -- a boss without loot: by its name
        local info = ns.BossLine.Info(b.npc)
        if info and self.match(info.name) then
            bosses[b.npc] = true
            first = first or b.npc
        end
    end
    for i = 1, self.questCount or 0 do quests[self.rows[i].quest.id] = true end
    ns.Window.Highlight({ bosses = bosses, quests = quests, first = first })
end

-- Enter in the search: the way to the first boss found (in the kill order)
function Methods:SearchGo()
    if not self.match or not self.id then return end
    local hits = self.loot:Hits()
    for _, g in ipairs(self.loot:Order()) do
        local group = self.loot.groups[g]
        if group and not group.anywhere and hits[group.npc] then return ns.Nav.ToBoss(self.id, group.npc) end
    end
end

function Methods:OnlyBosses(keep)
    self.loot:Only(keep)
    self:CountLoot()
end

-- the parts one under the other, folded ones as their header only
function Methods:Layout()
    local open, content = self:Unfolded(), self.list.content
    local width = math.max(1, content:GetWidth())
    local y = 0
    local function Head(h)
        h:SetPoint("TOPLEFT", 0, -y)
        h:SetPoint("RIGHT", -GUTTER, 0)
        h.chevron:Point(open[h.key] and "down" or "right")
        y = y + HEAD + 4
    end
    if self.route:Has() then
        self.routeHead:Show()
        self.routeHead.count:SetText(self.route:Count())
        Head(self.routeHead)
        if open.route then y = y + self.route:Place(y, width - GUTTER) else self.route:Hide() end
        y = y + 8
    else
        self.routeHead:Hide()
        self.route:Hide()
    end
    Head(self.questHead)
    local extra = false
    for i = 1, #self.rows do
        local r = self.rows[i]
        if open.quests and i <= (self.questCount or 0) then
            if r.quest.extra and not extra then  -- the log's quests only an item from here makes part of
                extra = true
                self.extraHead:SetPoint("TOPLEFT", 4, -(y + 4))
                self.extraHead:SetPoint("RIGHT", -GUTTER, 0)
                y = y + EXTRA_HEAD
            end
            r:SetPoint("TOPLEFT", 0, -y)
            r:SetPoint("RIGHT", -GUTTER, 0)
            r:Show()
            y = y + r:GetHeight() + 4
        else
            r:Hide()
        end
    end
    self.extraHead:SetShown(extra)
    self.empty:SetPoint("TOPLEFT", 4, -y)
    self.empty:SetPoint("RIGHT", -GUTTER, 0)
    self.empty:SetShown(open.quests and (self.questCount or 0) == 0)
    if self.empty:IsShown() then y = y + self.empty:GetStringHeight() + 6 end
    y = y + 8
    Head(self.lootHead)
    if open.loot then
        local h = self.loot:Place(y, width - GUTTER)
        if self.loot:Count() == 0 then
            self.noLoot:SetPoint("TOPLEFT", 4, -y)
            self.noLoot:Show()
            h = 20
        else
            self.noLoot:Hide()
        end
        y = y + h
    else
        self.loot:Hide()
        self.noLoot:Hide()
    end
    content:SetHeight(math.max(1, y))
end

function Methods:PaintRoute()
    local switched = self.id and ns.RunWing.Switched(self.id)  -- the run switched to the wing walked into
    self.routeHead.title:SetText(switched and L.routeSwitched:format(switched) or L.route)
    self.route:Paint()
    self:Layout()
end

function Methods:ShowFor(id)
    if self.id ~= id and self.search:GetText() ~= "" then self.search:SetText("") end  -- another instance: no search
    self.id = id
    self.list:SetVerticalScroll(0)
    self.route:ShowFor(id)
    self:SetShown(self:Wanted())  -- shown now: OnShow refreshes
    self:Refresh()
    self:Place()
end

-- the run and the route at once; the quests and the loot (the costly parts) each a frame later, once however often asked
function Methods:Refresh()
    if not self:IsShown() then return end
    ns.Perf.Time("run panel route", self.route.Paint, self.route)
    ns.Perf.Time("run panel run", self.PaintRun, self)
    self:Layout()
    if self.due then return end
    self.due = true
    C_Timer.After(0, function()
        if not self:IsShown() then self.due = nil return end
        ns.Perf.Time("run panel quests", self.PaintQuests, self)
        C_Timer.After(0, function()
            self.due = nil
            if self:IsShown() then ns.Perf.Time("run panel loot", self.PaintLoot, self) end
        end)
    end)
end

function RunPanel.Create(window)
    local panel = CreateFrame("Frame", nil, window)
    for name, fn in pairs(Methods) do panel[name] = fn end
    panel.rows, panel.window = {}, window
    local tab = CreateFrame("Button", nil, window)  -- fold the panel away and back
    tab:SetSize(16, 64)
    tab:SetFrameLevel(window:GetFrameLevel() + 40)
    T.Fill(tab, "panelAlt", "BACKGROUND"):SetAllPoints()
    T.Border(tab, "border")
    T.Fill(tab, "hover", "HIGHLIGHT"):SetAllPoints()
    tab.chevron = W.Chevron(tab, "accent", "left")
    tab.chevron:SetPoint("CENTER")
    tab:SetScript("OnClick", function() panel:Toggle() end)
    tab:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(panel:IsShown() and L.runHide or L.runShow, T.Color("text"))
        GameTooltip:Show()
    end)
    tab:SetScript("OnLeave", function() GameTooltip:Hide() end)
    panel.tab = tab
    panel:SetWidth(WIDTH)
    panel:Hide()
    T.Fill(panel, "bg", "BACKGROUND"):SetAllPoints()
    T.Border(panel, "border")

    local title = T.Text(panel, "small", "textMuted")
    title:SetPoint("TOPLEFT", PAD, -PAD)
    title:SetText(L.runTitle)
    panel.titleText = title
    panel.clock = T.Text(panel, "hero", "text")
    panel.clock:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6)
    panel.state = T.Text(panel, "small", "textDim")
    panel.state:SetPoint("BOTTOMLEFT", panel.clock, "BOTTOMRIGHT", 10, 3)
    panel.state:SetPoint("RIGHT", -PAD, 0)

    local tiles = {}
    for i, key in ipairs({ "runGold", "runXp", "runBosses" }) do
        local t = Tile(panel)
        t.key = key
        tiles[i] = t
    end
    local tw = (WIDTH - 2 * PAD - 2 * 6) / 3
    for i, t in ipairs(tiles) do
        t:SetWidth(tw)
        t:SetPoint("TOPLEFT", panel.clock, "BOTTOMLEFT", (i - 1) * (tw + 6), -12)
    end
    panel.gold, panel.xp, panel.bosses = tiles[1], tiles[2], tiles[3]

    local rule = T.Fill(panel, "border", "ARTWORK")
    rule:SetHeight(1)
    rule:SetPoint("TOPLEFT", tiles[1], "BOTTOMLEFT", 0, -16)
    rule:SetPoint("RIGHT", -PAD, 0)
    panel.search = W.Search(panel, L.runSearch, function(text) panel:Search(text) end)
    panel.search:SetPoint("TOPLEFT", rule, "BOTTOMLEFT", 0, -8)
    panel.search:SetPoint("RIGHT", -PAD, 0)
    panel.search:SetScript("OnEscapePressed", function(self)
        if self:GetText() ~= "" then self:SetText("") else self:ClearFocus() end
    end)
    panel.search:SetScript("OnEnterPressed", function(self)
        panel:SearchGo()
        self:ClearFocus()
    end)
    panel.search:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:SetText(L.runSearch, T.Color("text"))
        GameTooltip:AddLine(L.runSearchTip, nil, nil, nil, true)
        GameTooltip:Show()
    end)
    panel.search:SetScript("OnLeave", function() GameTooltip:Hide() end)
    panel.list = W.ScrollArea(panel)
    panel.list:SetPoint("TOPLEFT", panel.search, "BOTTOMLEFT", 0, -8)
    panel.list:SetPoint("BOTTOMRIGHT", -PAD + 4, PAD)
    panel.questHead = Section(panel, "quests")
    panel.lootHead = Section(panel, "loot")
    panel.routeHead = Section(panel, "route")
    panel.route = ns.RunRoute.Create(panel.list, function() panel:Layout() end)
    panel.extraHead = T.Text(panel.list.content, "caption", "accent")
    panel.extraHead:SetJustifyH("LEFT")
    panel.empty = T.Text(panel.list.content, "note", "textMuted")
    panel.empty:SetWordWrap(true)
    panel.empty:SetJustifyH("LEFT")
    panel.noLoot = T.Text(panel.list.content, "note", "textMuted")
    panel.loot = ns.RunLoot.Create(panel.list.content)
    panel.loot.onGrow = function() panel:CountLoot() end
    local itemsDue  -- items the search asked the client for: filtered again once they came, at most every 0.3 s
    ns.RunSearch.OnItem(function()
        if itemsDue or not panel.match then return end
        itemsDue = true
        C_Timer.After(0.3, function()
            itemsDue = nil
            if panel.match and panel:IsShown() then panel:CountLoot() end
        end)
    end)
    -- the loot rows follow the width, a frame later (never inside the client's layout pass: see W.ScrollArea)
    local due
    panel.list:HookScript("OnSizeChanged", function()
        if due then return end
        due = true
        C_Timer.After(0, function()
            due = nil
            panel:Layout()
        end)
    end)

    -- labels follow a language switch
    function panel:Texts()
        title:SetText(L.runTitle)
        panel.questHead.title:SetText(L.quests)
        panel.extraHead:SetText(L.questsExtra:upper())
        panel.lootHead.title:SetText(L.loot)
        panel.routeHead.title:SetText(L.route)
        panel.route:Texts()
        panel.noLoot:SetText(L.noLoot)
        for _, t in ipairs(tiles) do t.label:SetText(L[t.key]) end
    end
    panel:Texts()
    panel:SetScript("OnShow", function(self)  -- also when the window opens again on the same instance
        self:Texts()
        self:Refresh()
    end)

    local wait = 0
    panel:SetScript("OnUpdate", function(self, elapsed)
        wait = wait + elapsed
        if wait < 1 or not self.ticking then return end
        wait = 0
        self:PaintRun()
    end)
    ns.RunStats.OnChange(function() if panel:IsShown() then panel:PaintRun() end end)
    ns.Reals.OnChange(function() if panel:IsShown() then panel:PaintRun() end end)
    -- the run's cards follow kills, skips, picks and the ways measured; the yards left follow the way
    local function Route(id) if panel:IsShown() and (id == nil or id == panel.id) then panel:PaintRoute() end end
    ns.Kills.OnChange(function() Route() end)
    ns.RunPlan.OnChange(Route)
    ns.TourBar.OnPick(Route)
    ns.BossOrder.OnChange(Route)
    ns.Reachable.OnChange(Route)
    ns.Nav.OnChange(function() if panel:IsShown() then panel.route:PaintDistance() end end)

    local pending
    local events = CreateFrame("Frame", nil, panel)
    for _, e in ipairs({ "QUEST_LOG_UPDATE", "QUEST_ACCEPTED", "QUEST_TURNED_IN", "QUEST_REMOVED", "PLAYER_LEVEL_UP" }) do
        events:RegisterEvent(e)
    end
    events:SetScript("OnEvent", function()
        if pending or not panel:IsShown() then return end
        pending = true
        C_Timer.After(0.3, function()
            pending = nil
            if panel:IsShown() then panel:PaintQuests() end
        end)
    end)
    panel:Place()  -- anchored once, right away; later only moved
    return panel
end
