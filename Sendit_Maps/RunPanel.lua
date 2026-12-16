--[[
  RunPanel: the panel beside the map window for the instance shown - this run (time, gold, experience,
  bosses down; RunStats), below it parts that fold (account: db.runOpen) in one scrolling list: the run picked
  as boss cards (RunRoute; only where runs exist), the instance's quests from the "quests" service - to turn in, in
  the log (with their objectives), can be taken (with what to do in short), not yet (level or an earlier quest), each
  with the game's quest sign, one in the log with a spyglass that follows its goals on the map (QuestTrack); under a heading the log's quests only an item from here makes part of; a row opens the quest in Sendit
  Quests, a right click pins its giver - and its loot (RunLoot). The boss panel lies over it while a boss is shown. A tab on its outer edge folds the
  whole panel away and back (account: db.runShown).
  RunPanel.Create(window) -> panel;  panel:ShowFor(id);  panel:Place();  panel:OnlyBosses(keep(npc) | nil) the
  bosses whose loot is listed (the level shown)
]]
local _, ns = ...
local T, W = Sendit.Theme, Sendit.Widgets
local L = ns.L
local RunPanel = {}
ns.RunPanel = RunPanel

local WIDTH, PAD, ROW, LINE, HEAD, GUTTER = 290, 14, 22, 15, 26, 12  -- GUTTER: room for the scroll bar
local CHECK = "Interface\\RaidFrame\\ReadyCheck-Ready"
local SIGN, EXTRA_HEAD, FOLLOW = 18, 20, 16  -- a quest row's sign (QuestLook); the heading over the log's other quests; the spyglass
local SPYGLASS = "Interface\\Icons\\INV_Misc_Spyglass_03"
local STATE = {  -- the label's colour role, the label
    ready = { "success", "questReady" }, active = { "warning", "questActive" },
    open = { "accent", "questOpen" }, later = { "textMuted", "questLater" },
    done = { "success", "questDone" },
}

local function Clock(seconds)
    local h, m, s = math.floor(seconds / 3600), math.floor(seconds / 60) % 60, seconds % 60
    if h > 0 then return ("%d:%02d:%02d"):format(h, m, s) end
    return ("%d:%02d"):format(m, s)
end

local function Gold(copper)
    if copper >= 10000 then copper = copper - copper % 100 end  -- copper only below a gold
    local fn = C_CurrencyInfo and C_CurrencyInfo.GetCoinTextureString
    if fn then
        local ok, text = pcall(fn, copper)
        if ok and type(text) == "string" then return text end
    end
    return ("%dg %ds %dc"):format(math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100)
end

local function Short(n)
    if n >= 10000 then return ("%.1fk"):format(n / 1000) end
    return tostring(math.floor(n))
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
    return t
end

local function QuestRow(parent)
    local r = CreateFrame("Button", nil, parent)
    r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    r.hover = T.Fill(r, "hover", "BACKGROUND")
    r.hover:SetAllPoints()
    r.hover:Hide()
    r.mark = r:CreateTexture(nil, "ARTWORK")  -- the game's quest sign (QuestLook)
    r.mark:SetSize(SIGN, SIGN)
    r.mark:SetPoint("TOPLEFT", 1, -1)
    r.check = r:CreateTexture(nil, "OVERLAY")  -- turned in
    r.check:SetSize(14, 14)
    r.check:SetPoint("CENTER", r.mark)
    r.check:SetTexture(CHECK)
    r.name = T.Text(r, "label", "text")
    r.name:SetPoint("TOPLEFT", r.mark, "TOPRIGHT", 7, 0)
    r.name:SetPoint("RIGHT", -30, 0)
    r.sub = T.Text(r, "small", "textMuted")  -- under the name (made after it): the chain's step, the level it waits for
    r.sub:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -2)
    r.sub:SetPoint("RIGHT", -4, 0)
    r.sub:SetJustifyH("LEFT")
    r.level = T.Text(r, "small", "textMuted")
    r.level:SetPoint("TOPRIGHT", -4, -3)
    r.follow = CreateFrame("Button", nil, r)  -- a quest in the log: follow its goals on the map (QuestTrack)
    r.follow:SetSize(FOLLOW, FOLLOW)
    r.follow:SetPoint("TOPRIGHT", -26, -1)
    r.follow.icon = r.follow:CreateTexture(nil, "ARTWORK")
    r.follow.icon:SetAllPoints()
    r.follow.icon:SetTexture(SPYGLASS)
    r.follow:SetScript("OnClick", function(self)
        ns.QuestTrack.Toggle(self:GetParent().quest.id)
        self:GetParent():PaintFollow()
    end)
    r.follow:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(ns.QuestTrack.Is(self:GetParent().quest.id) and L.questUnfollow or L.questFollow, T.Color("text"))
        GameTooltip:Show()
    end)
    r.follow:SetScript("OnLeave", function() GameTooltip:Hide() end)
    function r:PaintFollow()
        local on = ns.QuestTrack.Is(self.quest.id)
        self.follow.icon:SetDesaturated(not on)
        self.follow:SetAlpha(on and 1 or 0.45)
    end
    r.lines = {}
    r:SetScript("OnEnter", function(self)
        self.hover:Show()
        local q = self.quest
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(q.name, T.Color("text"))
        local cr, cg, cb = T.Color("textDim")
        GameTooltip:AddLine(L[STATE[q.state][2]], T.Color(STATE[q.state][1]))
        GameTooltip:AddLine(L.questLevel:format(q.level), cr, cg, cb)
        if q.steps then GameTooltip:AddLine(L.questStep:format(q.step, q.steps), cr, cg, cb) end
        if q.why == "level" then GameTooltip:AddLine(L.questFrom:format(q.minLevel), T.Color("warning")) end
        if q.why == "quest" then GameTooltip:AddLine(L.questNeedsQuest, T.Color("warning")) end
        if q.goal then GameTooltip:AddLine(q.goal, 1, 1, 1, true) end
        if q.extra then GameTooltip:AddLine(L.questExtraTip, cr, cg, cb, true) end
        GameTooltip:AddLine(L.questTip, cr, cg, cb)
        if q.state == "open" or q.state == "later" then GameTooltip:AddLine(L.questPinTip, cr, cg, cb) end
        GameTooltip:Show()
    end)
    r:SetScript("OnLeave", function(self)
        self.hover:Hide()
        GameTooltip:Hide()
    end)
    r:SetScript("OnClick", function(self, button)
        local svc = Sendit.Service("quests")
        if not svc then return end
        if button == "RightButton" then
            local note = svc.PinGiver and svc.PinGiver(self.quest.id)
            local errors = _G["UIErrorsFrame"]
            if type(note) == "string" and errors then pcall(errors.AddMessage, errors, note, 1, 0.82, 0) end
        elseif svc.Open then
            svc.Open(self.quest.id)
        end
    end)
    return r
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
    self.xp.value:SetText(stats and Short(stats.xp) or "-")
    self.xp.sub:SetText(stats and stats.xp > 0 and L.perHour:format(Short(stats.xp / hours)) or "")
    local down, all = 0, 0
    local svc = Sendit.Service("dungeons")
    for _, b in ipairs(self.id and ns.Spots.Of(self.id, "boss") or {}) do
        local info = svc and svc.Boss and svc.Boss(b.npc)
        if info and not info.rare then
            all = all + 1
            if ns.Kills.Killed(self.id, info.enc, b.npc) then down = down + 1 end
        end
    end
    self.bosses.value:SetText(all > 0 and ("%d / %d"):format(down, all) or "-")
    self.ticking = stats ~= nil and stats.running and not stats.done
end

function Methods:PaintQuests()
    local svc = Sendit.Service("quests")
    local list = svc and svc.ForInstance and self.id and svc.ForInstance(self.id)
    local content = self.list.content
    for i, q in ipairs(list or {}) do
        local r = self.rows[i] or QuestRow(content)
        self.rows[i] = r
        r.quest = q
        local done = q.state == "done"
        ns.QuestLook.Paint(r.mark, q.state)
        r.follow:SetShown(q.state == "active")
        if q.state == "active" then r:PaintFollow() end
        r.name:SetPoint("RIGHT", q.state == "active" and -(30 + FOLLOW + 4) or -30, 0)
        r.check:SetShown(done)
        r.name:SetText(q.name)
        T.Paint(r.name, (q.state == "later" or done) and "textMuted" or "text")
        r.level:SetText(q.level)
        local parts = {}
        if q.steps then parts[#parts + 1] = L.questStep:format(q.step, q.steps) end
        if q.why == "level" then parts[#parts + 1] = L.questFrom:format(q.minLevel) end
        r.sub:SetText(table.concat(parts, "  ·  "))
        r.sub:SetShown(#parts > 0)
        local below = #parts > 0 and LINE or 0
        local lines = q.progress or (q.goal and { q.goal }) or {}
        for j, text in ipairs(lines) do
            local fs = r.lines[j] or T.Text(r, "small", "textDim")
            r.lines[j] = fs
            fs:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -3 - below - (j - 1) * LINE)
            fs:SetPoint("RIGHT", -4, 0)
            fs:SetText(text)
            fs:Show()
        end
        for j = #lines + 1, #r.lines do r.lines[j]:Hide() end
        r:SetHeight(ROW + below + #lines * LINE)
    end
    for i = #(list or {}) + 1, #self.rows do self.rows[i]:Hide() end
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
    self:Layout()
end

function Methods:OnlyBosses(keep)
    self.loot:Only(keep)
    self:CountLoot()
end

-- the parts one under the other, folded ones as their header only
function Methods:Layout()
    local open, content = self:Open(), self.list.content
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
    self.route:Paint()
    self:Layout()
end

function Methods:ShowFor(id)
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
    panel.list = W.ScrollArea(panel)
    panel.list:SetPoint("TOPLEFT", rule, "BOTTOMLEFT", 0, -8)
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
    -- the run's cards follow kills, skips, picks and the ways measured; the yards left follow the way
    local function Route(id) if panel:IsShown() and (id == nil or id == panel.id) then panel:PaintRoute() end end
    ns.Kills.OnChange(function() Route() end)
    ns.RunPlan.OnChange(Route)
    ns.TourBar.OnPick(Route)
    ns.BossOrder.OnChange(Route)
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
