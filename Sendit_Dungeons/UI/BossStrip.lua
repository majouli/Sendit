--[[
  BossStrip: the page line under a dungeon's banner (it never scrolls) - one tab per registered view (Views: the
  ones ordered before the boss numbers on the left, e.g. "Overview", the others after them, e.g. "Drops", a global
  view's last, e.g. "Wishlist"), the boss
  numbers 01 02 03 ... and previous / next arrows. The page shown has a ring and the accent underline; a boss with an
  upgrade or one the search hits has a gold number, one killed this run (Facts.Killed) a dimmed one; the tooltip names
  the gain, set pieces, wished drops and the kill in words. More bosses than fit: a window of numbers
  that follows the page shown, "..." on a side with more (a click or the wheel shifts the window).
  BossStrip.Create(parent, onPick) -> s   onPick(page)   page: a view's key | boss index
  s:Set(d, page, width);  s:Shift(n) (the window n numbers on);  s.first, s.count: the numbers shown;  s.named[key]
  a view's tab;  BossStrip.Pages(d) -> the pages in order (Views.Pages);  BossStrip.Step(d, page, dir) -> page | nil
  BossStrip.Station(d, index, page) -> { current, upgrade (rating), sets (count), wished (count), killed, hit }
  BossStrip.Role(station) -> the number's colour role
  BossStrip.HEIGHT
]]
local _, ns = ...
local T, S, W, DB = Sendit.Theme, ns.Style, Sendit.Widgets, ns.Database
local L = ns.L
local Strip = {}
ns.BossStrip = Strip
Strip.HEIGHT = 26
local NUM_MAX, NUM_MIN, ARROW, GAP, MORE = 30, 18, 22, 2, 18
local RING = 20

function Strip.Pages(d) return ns.Views.Pages(d) end

function Strip.Step(d, page, dir)
    local pages = Strip.Pages(d)
    for i, p in ipairs(pages) do
        if p == page then return pages[i + dir] end
    end
    return nil
end

function Strip.Station(d, index, page)
    local boss = d.bosses[index]
    local sets = ns.Sets.On()
    local hits = sets and ns.Facts.SetHits(boss) or 0
    return { current = index == page, upgrade = ns.Facts.BossGain(boss),
        sets = hits > 0 and hits or nil, wished = ns.Facts.Wished(d, boss), killed = ns.Facts.Killed(d, boss) == true,
        hit = ns.Find.Active() and ns.Find.Boss(boss) == true }
end

local function Tip(self)
    if not self.tip then return end
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    GameTooltip:SetText(self.tip, T.Color("text"))
    local st = self.station
    if st then
        if st.upgrade then GameTooltip:AddLine(S.Upgrade(st.upgrade), T.Color("accent")) end
        if st.sets then GameTooltip:AddLine(st.sets == 1 and L.setCountOne or L.setCount:format(st.sets), T.Color("textDim")) end
        if st.wished then GameTooltip:AddLine(L.wishCount:format(st.wished), T.Color("textDim")) end
        if st.killed then GameTooltip:AddLine(L.killedRun, T.Color("success")) end
    end
    GameTooltip:Show()
end

local function Tab(s)
    local b = CreateFrame("Button", nil, s)
    b:SetHeight(Strip.HEIGHT)
    T.Fill(b, "hover", "HIGHLIGHT"):SetAllPoints()
    b.text = T.Text(b, S.font.caption, "textDim")
    b.text:SetPoint("CENTER", 0, 1)
    b.line = T.Fill(b, "accent", "ARTWORK")
    b.line:SetPoint("BOTTOMLEFT", 3, 0)
    b.line:SetPoint("BOTTOMRIGHT", -3, 0)
    b.line:SetHeight(2)
    b:SetScript("OnClick", function(self) s.onPick(self.page) end)
    b:SetScript("OnEnter", Tip)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return b
end

-- a boss number's ring for the page shown (built on its first use)
local function Ringed(b)
    if b.ring then return b end
    b.ring = T.Circle(b, "accent", RING, "BACKGROUND", 1)
    b.ring:SetPoint("CENTER", 0, 1)
    b.hole = T.Circle(b, S.surface.window, RING - 4, "BACKGROUND", 2)
    b.hole:SetPoint("CENTER", 0, 1)
    return b
end

-- the number's colour: gold for an upgrade or a search hit, dimmed when killed (the page shown stays accent)
function Strip.Role(st)
    if st.current or st.hit or st.upgrade then return "accent" end
    return st.killed and "textMuted" or "textDim"
end

local function Mark(b, st)
    b.station = st
    b.ring:SetShown(st.current)
    b.hole:SetShown(st.current)
    T.Paint(b.text, Strip.Role(st))
end

local function Paint(b, page, current, text, width)
    b.page = page
    b.text:SetText(text)
    b:SetWidth(width or (b.text:GetStringWidth() + 20))
    local on = page == current
    b.line:SetShown(on)
    T.Paint(b.text, on and "accent" or "textDim")
    b:Show()
end

local function Arrow(s, dir)
    local b = CreateFrame("Button", nil, s)
    b:SetSize(ARROW, Strip.HEIGHT)
    T.Fill(b, "hover", "HIGHLIGHT"):SetAllPoints()
    b.chevron = W.Chevron(b, "textDim", dir < 0 and "left" or "right")
    b.chevron:SetPoint("CENTER")
    b:SetScript("OnClick", function(self) if self.target then s.onPick(self.target) end end)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:SetText(dir < 0 and L.previous or L.next, T.Color("text"))
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return b
end

-- the numbers that fit; more bosses than that: a window holding the page shown (else where it was)
local function Window(s, d, page, total, room, after)
    local fit = math.floor(room / (NUM_MIN + GAP))
    if total <= fit then return 1, total, false end
    local count = math.max(1, math.floor((room - 2 * MORE) / (NUM_MIN + GAP)))
    local first = s.d == d and s.first or 1
    if s.d ~= d or page ~= s.page then  -- a new page: into view; a repaint keeps a shifted window
        if type(page) == "number" then
            if page < first then first = page elseif page > first + count - 1 then first = page - count + 1 end
        elseif after[page] then
            first = total - count + 1
        end
    end
    return math.max(1, math.min(total - count + 1, first)), count, true
end

local function More(s, side)
    local b = CreateFrame("Button", nil, s)
    b:SetSize(MORE, Strip.HEIGHT)
    T.Fill(b, "hover", "HIGHLIGHT"):SetAllPoints()
    b.text = T.Text(b, S.font.caption, "textMuted")
    b.text:SetPoint("CENTER", 0, 1)
    b.text:SetText("...")
    b:SetScript("OnClick", function() s:Shift(side * s.count) end)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:SetText(L.moreBosses, T.Color("text"))
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return b
end

-- the views' own tabs: those before the numbers, those after them (and their keys)
local function Named(s, d, page)
    local before, after, keys, numbers = {}, {}, {}, false
    for _, v in ipairs(ns.Views.List()) do
        if v.numbers then
            numbers = v.scope == "dungeon"
        elseif v.scope == "dungeon" or v.scope == "global" then
            local b = s.named[v.key] or Tab(s)
            s.named[v.key] = b
            local on = ns.Views.Available(v, d)
            b:SetShown(on)
            if on then
                Paint(b, v.key, page, v.label())
                b.tip = v.tip and v.tip(d) or nil
                local side = (numbers or v.scope == "global") and after or before
                side[#side + 1] = b
                if numbers and v.scope == "dungeon" then keys[v.key] = true end
            end
        end
    end
    for key, b in pairs(s.named) do if not ns.Views.Get(key) then b:Hide() end end
    return before, after, keys, numbers
end

local function Set(s, d, page, width)
    s:SetSize(width, Strip.HEIGHT)
    local before, after, afterKeys, numbers = Named(s, d, page)
    local bosses = numbers and d and d.bosses or {}
    local x, right = 0, 0
    for _, b in ipairs(before) do
        b:ClearAllPoints()
        b:SetPoint("LEFT", x, 0)
        x = x + b:GetWidth() + 4
    end
    for _, b in ipairs(after) do right = right + b:GetWidth() + 6 end
    local room = width - x - right - 2 * ARROW - 8
    local first, count, windowed = Window(s, d, page, #bosses, room, afterKeys)
    s.d, s.page, s.width, s.first, s.count = d, page, width, first, count
    local num = math.floor((room - (windowed and 2 * MORE or 0)) / math.max(1, count)) - GAP
    num = math.max(NUM_MIN, math.min(NUM_MAX, num))
    s.before:SetShown(windowed and first > 1)
    s.after:SetShown(windowed and first + count - 1 < #bosses)
    if windowed then
        s.before:ClearAllPoints()
        s.before:SetPoint("LEFT", x, 0)
        x = x + MORE
    end
    for i, boss in ipairs(bosses) do
        local b = s.tabs[i] or Ringed(Tab(s))
        s.tabs[i] = b
        if i < first or i > first + count - 1 then
            b:Hide()
        else
            Paint(b, i, page, ("%02d"):format(i), num)
            b:ClearAllPoints()
            b:SetPoint("LEFT", x, 0)
            x = x + num + GAP
            b.tip = DB.BossName(boss)
            Mark(b, Strip.Station(d, i, page))
        end
    end
    for i = #bosses + 1, #s.tabs do s.tabs[i]:Hide() end
    if windowed then
        s.after:ClearAllPoints()
        s.after:SetPoint("LEFT", x, 0)
        x = x + MORE
    end
    x = x + 2
    for _, b in ipairs(after) do
        b:ClearAllPoints()
        b:SetPoint("LEFT", x, 0)
        x = x + b:GetWidth() + 6
    end
    local prev, nextPage = Strip.Step(d, page, -1), Strip.Step(d, page, 1)
    for _, a in ipairs({ { s.prev, prev }, { s.next, nextPage } }) do
        a[1].target = a[2]
        a[1]:SetEnabled(a[2] ~= nil)
        T.Paint(a[1].chevron.lines[1], a[2] and "text" or "textMuted", a[2] and 1 or 0.4)
        T.Paint(a[1].chevron.lines[2], a[2] and "text" or "textMuted", a[2] and 1 or 0.4)
    end
end

-- the window on by n numbers (the page stays)
local function Shift(s, n)
    if not s.d or not s.first then return end
    local total = #s.d.bosses
    local first = math.max(1, math.min(total - s.count + 1, s.first + n))
    if first == s.first then return end
    s.first = first
    Set(s, s.d, s.page, s.width)
end

function Strip.Create(parent, onPick)
    local s = CreateFrame("Frame", nil, parent)
    s.onPick = onPick
    s.tabs, s.named = {}, {}
    s.before, s.after = More(s, -1), More(s, 1)
    s.prev, s.next = Arrow(s, -1), Arrow(s, 1)
    s.next:SetPoint("RIGHT", 0, 0)
    s.prev:SetPoint("RIGHT", s.next, "LEFT", -2, 0)
    for _, a in ipairs({ s.prev, s.next }) do a:SetFrameLevel(s:GetFrameLevel() + 3) end
    s:EnableMouseWheel(true)
    s:SetScript("OnMouseWheel", function(self, delta) self:Shift(-delta) end)
    local line = T.Fill(s, S.surface.hairline, "BACKGROUND")
    line:SetPoint("BOTTOMLEFT")
    line:SetPoint("BOTTOMRIGHT")
    line:SetHeight(1)
    s.Set, s.Shift = Set, Shift
    return s
end
