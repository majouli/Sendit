--[[
  JournalPanel: the Journal over the map window's map - where you were, when, how long, what it brought and with whom.
  On top four tiles over the runs shown (runs, time, gold, bosses; a fifth with the Reals they brought), then the filters: the span (today, 7 days, all),
  the state (all, complete, not finished, left), then a place dropdown (JournalPanel.Places: every place of the span with
  its runs, dungeons and raids apart, each most visited first; a place gone from the span falls back to all) beside a
  search over places and players. Below, one card per run, newest first: the instance's loading screen fading in at
  its left, place and day, its state as a pill, time, gold, bosses down, Reals got, experience (not at the top level), the group
  as class-coloured names with their role's glyph (passers-by as a count). On a card the bin deletes it - a second
  click within CONFIRM s, the first only arms it. Opened by the book in the window's header; the book again closes it.
  JournalPanel.Create(parent) -> panel;  panel:Toggle();  panel:Refresh()
  JournalPanel.Places(counts{id = runs}, total) -> dropdown options { { "all" | id, text } | { heading = true } }
]]
local _, ns = ...
local T, W = Sendit.Theme, Sendit.Widgets
local L = ns.L
local JournalPanel = {}
ns.JournalPanel = JournalPanel

local PAD, CARD_H, CARD_GAP, ART_W, PLACE_W = 20, 112, 10, 150, 280
local MEMBERS = 5      -- names on a card, the rest a count
local CONFIRM = 3      -- s a bin stays armed
local DAY = 24 * 3600
local ROLE = { TANK = "tank", HEALER = "healer", DAMAGER = "damage" }
-- a run's state: its word and colour
local STATE = { live = { "journalLive", "accent" }, open = { "journalOpen", "textMuted" },
    closed = { "journalUnfinished", "warning" }, done = { "journalDone", "success" } }
local SPANS = { { "today", "journalToday" }, { "week", "journalWeek" }, { "all", "journalAll" } }
local STATES = { { "all", "journalAll" }, { "done", "journalDone2" }, { "closed", "journalUnfinished2" },
    { "open", "journalOpen2" } }

local function ClassColor(class)
    local colors = _G["RAID_CLASS_COLORS"]  -- the client's class colours, read by name
    local c = class and colors and colors[class]
    if c and c.colorStr then return "|c" .. c.colorStr end
    return "|cffd0d0d0"
end

local function Art(id)
    local svc = Sendit.Service("dungeons")
    local info = svc and svc.Map and svc.Map(id)
    return info and info.art ~= 0 and info.art or nil
end

-- a tile on top: its name over a big value
local function Tile(parent)
    local t = CreateFrame("Frame", nil, parent)
    t:SetHeight(54)
    T.Fill(t, "panelAlt", "BACKGROUND"):SetAllPoints()
    T.Border(t, "border")
    t.label = T.Text(t, "caption", "textMuted")
    t.label:SetPoint("TOPLEFT", 12, -9)
    t.value = T.Text(t, "title", "text")
    t.value:SetPoint("BOTTOMLEFT", 12, 8)
    return t
end

-- a stat on a card: its value over its name
local function Stat(parent)
    local s = CreateFrame("Frame", nil, parent)
    s:SetSize(90, 34)
    s.value = T.Text(s, "label", "text")
    s.value:SetPoint("TOPLEFT", 0, 0)
    s.name = T.Text(s, "caption", "textMuted")
    s.name:SetPoint("TOPLEFT", 0, -20)
    function s:Set(value, name)
        self.value:SetText(value)
        self.name:SetText(name)
        self:SetWidth(math.max(self.value:GetStringWidth(), self.name:GetStringWidth()) + 2)
    end
    return s
end

-- a player on a card: the role's glyph, the name in class colour, the level muted
local function Member(parent)
    local m = CreateFrame("Frame", nil, parent)
    m:SetHeight(16)
    m.role = m:CreateTexture(nil, "ARTWORK")
    m.role:SetSize(12, 12)
    m.role:SetPoint("LEFT", 0, 0)
    m.text = T.Text(m, "small", "text")
    function m:Set(p)
        local glyph = ROLE[p.role or ""]
        self.role:SetShown(glyph ~= nil)
        if glyph then Sendit.Glyphs.Set(self.role, glyph, "textDim") end
        self.text:ClearAllPoints()
        self.text:SetPoint("LEFT", self, "LEFT", glyph and 16 or 0, 0)
        self.text:SetText(ClassColor(p.class) .. (p.name:match("^[^-]+") or p.name) .. "|r"
            .. (p.level and (" |cff8a8f9a" .. p.level .. "|r") or ""))
        self:SetWidth((glyph and 16 or 0) + self.text:GetStringWidth())
    end
    return m
end

-- the state's pill at a card's top right: a rounded label in the state's colour
local function SetPill(c, text, role)
    c.pillText:SetText(text)
    local w = c.pillText:GetStringWidth() + 20
    c.pill:SetWidth(w)
    c.pillBg:Paint(role)
    c.pillBg:SetPoint("LEFT", c.pill, "LEFT", 0, 0)
    for _, part in ipairs(c.pillBg.parts) do part:Show() end
    c.pillBg.parts[2]:ClearAllPoints()
    c.pillBg.parts[2]:SetPoint("LEFT", c.pillBg.parts[1], "LEFT", w - 20, 0)
end

local function Card(parent)
    local c = CreateFrame("Frame", nil, parent)
    c:SetHeight(CARD_H)
    c:EnableMouse(true)
    T.Fill(c, "panelAlt", "BACKGROUND"):SetAllPoints()
    c.edges = T.Border(c, "border")
    c.art = c:CreateTexture(nil, "BACKGROUND", nil, 1)
    c.art:SetPoint("TOPLEFT", 1, -1)
    c.art:SetPoint("BOTTOMLEFT", 1, 1)
    c.art:SetWidth(ART_W)
    c.fade = c:CreateTexture(nil, "BACKGROUND", nil, 2)  -- the picture fading into the card
    c.fade:SetTexture(T.WHITE)
    c.fade:SetAllPoints(c.art)
    c.place = T.Text(c, "label", "text")
    c.day = T.Text(c, "small", "textMuted")
    c.day:SetPoint("TOPLEFT", c.place, "BOTTOMLEFT", 0, -3)
    c.pill = CreateFrame("Frame", nil, c)
    c.pill:SetSize(60, 20)
    c.pill:SetPoint("TOPRIGHT", -12, -12)
    c.pillBg = T.Pill(c.pill, "accent", 60, 20, "ARTWORK")
    c.pillText = T.Text(c.pill, "caption", "onAccent", "OVERLAY")
    T.NoShadow(c.pillText)
    c.pillText:SetPoint("CENTER", 0, 0)
    c.stats = {}
    for i = 1, 5 do c.stats[i] = Stat(c) end
    c.members = {}
    c.more = T.Text(c, "small", "textMuted")
    c.bin = ns.IconButton.Create(c, "trash", function() return c.armed and L.journalDeleteSure or L.journalDelete end)
    c.bin:SetPoint("BOTTOMRIGHT", -8, 6)
    c.bin.hot = "danger"
    c.bin:Hide()
    local function Hover()
        local over = c:IsMouseOver()
        c.bin:SetShown(over or c.armed ~= nil)
        for _, e in ipairs(c.edges) do T.Paint(e, over and "accent" or c.edgeRole, over and 0.5 or c.edgeAlpha) end
    end
    c.bin:SetScript("OnClick", function(self)
        if c.armed then
            PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_OFF)
            c.armed = nil
            ns.Journal.Delete(c.key)
            return
        end
        PlaySound(SOUNDKIT.IG_MAINMENU_OPTION)
        c.armed = GetTime()
        self:SetActive(true)
        self:GetScript("OnEnter")(self)
        C_Timer.After(CONFIRM, function()
            if c.armed and GetTime() - c.armed >= CONFIRM - 0.05 then
                c.armed = nil
                self:SetActive(false)
                Hover()
            end
        end)
    end)
    c:SetScript("OnEnter", Hover)
    c:SetScript("OnLeave", Hover)
    c.bin:HookScript("OnLeave", Hover)

    function c:Set(e)
        self.key, self.armed = e.key, nil
        self.bin:SetActive(false)
        self.bin:Hide()
        local art = Art(e.id)
        self.art:SetShown(art ~= nil)
        self.fade:SetShown(art ~= nil)
        if art then
            self.art:SetTexture(art)
            self.art:SetTexCoord(0.08, 0.5, 0.22, 0.78)
            local r, g, b = T.Color("panelAlt")
            pcall(self.fade.SetGradient, self.fade, "HORIZONTAL", CreateColor(r, g, b, 0.1), CreateColor(r, g, b, 1))
        end
        local left = art and (ART_W - 20) or 16
        self.place:ClearAllPoints()
        self.place:SetPoint("TOPLEFT", left, -14)
        self.place:SetText(e.zone or "?")
        self.day:SetText(e.t and date(L.journalDate, e.t) or "")
        local state = STATE[e.state or "closed"] or STATE.closed
        SetPill(self, L[state[1]], state[2])
        self.edgeRole, self.edgeAlpha = e.state == "live" and "accent" or "border", e.state == "live" and 0.8 or nil
        for _, edge in ipairs(self.edges) do T.Paint(edge, self.edgeRole, self.edgeAlpha) end
        local shown = {
            { ns.Fmt.Clock(e.seconds or 0), L.journalTime },
            { ns.Fmt.Gold(e.gold or 0), L.journalGold },
            { (e.total or 0) > 0 and ((e.down or 0) .. " / " .. e.total) or #(e.bosses or {}), L.journalBosses },
        }
        if (e.reals or 0) > 0 then shown[#shown + 1] = { ("|T%d:0|t "):format(ns.Reals.ICON) .. e.reals, L.journalReals } end
        if not e.max and (e.xp or 0) > 0 then shown[#shown + 1] = { ns.Fmt.Short(e.xp), L.journalXp } end
        local x = left
        for i, s in ipairs(self.stats) do
            local v = shown[i]
            s:SetShown(v ~= nil)
            if v then
                s:Set(v[1], v[2])
                s:ClearAllPoints()
                s:SetPoint("TOPLEFT", self, "TOPLEFT", x, -52)
                x = x + s:GetWidth() + 30
            end
        end
        local mx = left
        local group = e.group or {}
        for i = 1, math.max(#group, #self.members) do
            local p = i <= MEMBERS and group[i] or nil
            local m = self.members[i]
            if p and not m then
                m = Member(self)
                self.members[i] = m
            end
            if m then
                m:SetShown(p ~= nil)
                if p then
                    m:Set(p)
                    m:ClearAllPoints()
                    m:SetPoint("BOTTOMLEFT", self, "BOTTOMLEFT", mx, 12)
                    mx = mx + m:GetWidth() + 16
                end
            end
        end
        local extra = math.max(0, #group - MEMBERS) + (e.gone or 0)
        self.more:ClearAllPoints()
        self.more:SetPoint("BOTTOMLEFT", self, "BOTTOMLEFT", mx, 13)
        self.more:SetText(#group == 0 and L.journalSolo or (extra > 0 and L.journalMore:format(extra) or ""))
    end
    return c
end

local function Matches(e, words)
    if words == "" then return true end
    if (e.zone or ""):lower():find(words, 1, true) then return true end
    for _, m in ipairs(e.group or {}) do
        if m.name:lower():find(words, 1, true) then return true end
    end
    return false
end

local function InSpan(e, span)
    if span == "all" or not e.t then return true end
    local now = time()
    if span == "week" then return now - e.t <= 7 * DAY end
    local d = date("*t", now)
    return e.t >= time({ year = d.year, month = d.month, day = d.day, hour = 0 })
end

local function Options(list)
    local o = {}
    for i, s in ipairs(list) do o[i] = { s[1], function() return L[s[2]] end } end
    return o
end

function JournalPanel.Places(counts, total)
    local svc = Sendit.Service("dungeons")
    local groups = { [false] = {}, [true] = {} }
    for id, n in pairs(counts) do
        local info = svc and svc.Map and svc.Map(id)
        local g = groups[info and info.raid == true or false]
        g[#g + 1] = { id = id, n = n, name = ns.Catalog.Name(id) or "?" }
    end
    local out = { { "all", L.journalPlaces:format(total) } }
    for _, raid in ipairs({ false, true }) do
        local g = groups[raid]
        table.sort(g, function(a, b) return a.n > b.n or a.n == b.n and a.name < b.name end)
        if g[1] then out[#out + 1] = { "", raid and L.raids or L.dungeons, heading = true } end
        for _, t in ipairs(g) do out[#out + 1] = { t.id, ("%s  (%d)"):format(t.name, t.n) } end
    end
    return out
end

function JournalPanel.Create(parent)
    local p = CreateFrame("Frame", nil, parent)
    p:SetAllPoints()
    p:SetFrameLevel(parent:GetFrameLevel() + 800)
    p:EnableMouse(true)
    p:Hide()
    T.Fill(p, "bg", "BACKGROUND"):SetAllPoints()
    p.span, p.state = "all", "all"
    p.title = T.Text(p, "title", "text")
    p.title:SetPoint("TOPLEFT", PAD, -PAD)
    p.sub = T.Text(p, "small", "textMuted")
    p.sub:SetPoint("BOTTOMLEFT", p.title, "BOTTOMRIGHT", 12, 1)
    p.tiles = {}
    for i = 1, 5 do p.tiles[i] = Tile(p) end
    p.spans = W.Segmented(p, Options(SPANS), function() return p.span end, function(v) p.span = v; p:Refresh() end)
    p.spans:SetPoint("TOPLEFT", PAD, -PAD - 102)
    p.states = W.Segmented(p, Options(STATES), function() return p.state end, function(v) p.state = v; p:Refresh() end)
    p.states:SetPoint("LEFT", p.spans, "RIGHT", 12, 0)
    p.places = W.Dropdown(p, PLACE_W, function() return p.placeOptions or JournalPanel.Places({}, 0) end,
        function() return p.only or "all" end,
        function(v) p.only = v ~= "all" and v or nil; p:Refresh() end)
    p.places:SetPoint("TOPLEFT", PAD, -PAD - 140)
    p.search = W.Search(p, L.journalSearch, function() p:Refresh() end)
    p.search:SetPoint("TOPRIGHT", -PAD, -PAD - 140)
    p.search:SetPoint("LEFT", p.places, "RIGHT", 12, 0)
    p.list = W.ScrollArea(p)
    p.list:SetPoint("TOPLEFT", PAD, -PAD - 178)
    p.list:SetPoint("BOTTOMRIGHT", -PAD + 8, PAD)
    p.cards = {}
    p.empty = CreateFrame("Frame", nil, p)
    p.empty:SetSize(340, 90)
    p.empty:SetPoint("TOP", p.list, "TOP", 0, -40)
    p.empty.icon = ns.IconButton.Create(p.empty, "book", "")
    p.empty.icon:SetPoint("TOP")
    p.empty.icon:EnableMouse(false)
    p.empty.text = T.Text(p.empty, "label", "textMuted")
    p.empty.text:SetPoint("TOP", p.empty.icon, "BOTTOM", 0, -10)
    p.empty.text:SetWidth(340)

    function p:Draw()
        if not self:IsShown() then return end
        self.title:SetText(L.journal)
        self.search.hint:SetText(L.journalSearch)
        self.spans:Refresh()
        self.states:Refresh()
        local words = (self.search:GetText() or ""):lower()
        local all, shown, counts, inSpan = ns.Journal.Entries(), {}, {}, 0
        for _, e in ipairs(all) do
            local span = InSpan(e, self.span)
            if span then counts[e.id], inSpan = (counts[e.id] or 0) + 1, inSpan + 1 end
        end
        if self.only and not counts[self.only] then self.only = nil end
        self.placeOptions = JournalPanel.Places(counts, inSpan)
        self.places:Refresh()
        for _, e in ipairs(all) do
            local span = InSpan(e, self.span)
            local stateOk = self.state == "all" or e.state == self.state or (self.state == "open" and e.state == "live")
            if span and stateOk and (not self.only or e.id == self.only) and Matches(e, words) then
                shown[#shown + 1] = e
            end
        end
        self.sub:SetText(L.journalSub:format(#all))
        local seconds, gold, bosses, reals = 0, 0, 0, 0
        for _, e in ipairs(shown) do
            seconds, gold, bosses = seconds + (e.seconds or 0), gold + (e.gold or 0), bosses + #(e.bosses or {})
            reals = reals + (e.reals or 0)
        end
        local values = { { L.journalRuns, tostring(#shown) }, { L.journalTime, ns.Fmt.Clock(seconds) },
                         { L.journalGold, ns.Fmt.Gold(gold) }, { L.journalBosses, tostring(bosses) } }
        if reals > 0 then values[5] = { L.journalReals, ("|T%d:0|t "):format(ns.Reals.ICON) .. reals } end
        local tw = ((self:GetWidth() or 640) - 2 * PAD - (#values - 1) * 10) / #values
        self.tiles[5]:SetShown(reals > 0)
        for i, v in ipairs(values) do
            local t = self.tiles[i]
            t:ClearAllPoints()
            t:SetPoint("TOPLEFT", PAD + (i - 1) * (tw + 10), -PAD - 36)
            t:SetWidth(tw)
            t.label:SetText(v[1]:upper())
            t.value:SetText(v[2])
        end
        local content = self.list.content
        content:SetWidth(self.list:GetWidth() - 14)
        local y = 0
        for i, e in ipairs(shown) do
            local c = self.cards[i] or Card(content)
            self.cards[i] = c
            c:ClearAllPoints()
            c:SetPoint("TOPLEFT", 0, -y)
            c:SetPoint("RIGHT", content, "RIGHT", 0, 0)
            c:Set(e)
            c:Show()
            y = y + CARD_H + CARD_GAP
        end
        for i = #shown + 1, #self.cards do self.cards[i]:Hide() end
        self.empty:SetShown(#shown == 0)
        self.empty.text:SetText(#all == 0 and L.journalEmpty or L.journalNone)
        content:SetHeight(math.max(y, 160))
    end

    function p:Toggle()
        self:SetShown(not self:IsShown())
        if self:IsShown() then
            self:Refresh()
            T.FadeIn(self, 0.18, 8)
        end
    end
    -- a change told while the panel refreshes (reading the runs may end one) waits for that refresh to finish
    local busy, again
    function p:Refresh()
        if busy then again = true return end
        busy = true
        repeat
            again = false
            local ok, err = pcall(self.Draw, self)
            if not ok then busy = false error(err, 0) end
        until not again
        busy = false
    end
    ns.Journal.OnChange(function() if p:IsShown() then p:Refresh() end end)
    ns.RunStats.OnChange(function() if p:IsShown() then p:Refresh() end end)
    return p
end
