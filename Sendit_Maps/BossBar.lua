--[[
  BossBar: one line under the compact map (Overlay) about where to go (BossLine). Big on the left the next boss
  (portrait in its leg's colour, name, the yards the player walks there - ns.Reach, the way's own while it leads
  there - and the leg), small beside it the other living ones nearest first, on the right a badge with the bosses
  done (hover: their names) and the chevron that opens the list (BossList; the name opens it too). A click on the big
  card shows the way there or turns it off; a small one becomes the goal. All done: the big card leads to the exit.
  A suggested way (Suggest) names its boss "Next: <boss>" without the glow; a click on the card takes it, the close
  button beside the text drops it. A boss no walk from here reaches says so instead of its yards. A new next boss
  slides in.
  BossBar.Create(map) -> bar (under `map`, as wide);  bar:ShowFor(id) (nil: hidden) -> height used (0: none);
  bar:Paint() (after kills, goal, run or yards changed);  bar:Open(on);  bar.list (BossList)
]]
local _, ns = ...
local T, W = Sendit.Theme, Sendit.Widgets
local L = ns.L
local Look, Line = ns.BossLook, ns.BossLine
local BossBar = {}
ns.BossBar = BossBar

local BIG, SMALL, GAP, PAD, TOP, CHEV = 34, 22, 6, 6, 6, 16  -- portraits; TOP: room above the bar; CHEV: chevron
local HEIGHT = BIG + 2 * PAD
local TEXT_MIN = 90  -- pixels the big card's text keeps before small ones fit beside it
local EXIT = "Interface\\AddOns\\Sendit_Maps\\Media\\Exit"
local CHECK = "|TInterface\\RaidFrame\\ReadyCheck-Ready:12:12|t "  -- game fonts lack a check mark glyph
local SLIDE = 18  -- pixels a new next boss slides in from

local function Small(bar)
    local s = CreateFrame("Button", nil, bar.frame)
    s:SetSize(SMALL, SMALL)
    s.ring = T.Circle(s, "accent", SMALL + 3, "BORDER")
    s.ring:SetPoint("CENTER")
    s.face = s:CreateTexture(nil, "ARTWORK")
    s.face:SetSize(SMALL, SMALL)
    s.face:SetPoint("CENTER")
    s:SetScript("OnEnter", function(self) Look.Tip(self, self.e.info.name, Look.About(bar.id, self.e), L.bossBarGo) end)
    s:SetScript("OnLeave", function() GameTooltip:Hide() end)
    s:SetScript("OnClick", function(self) ns.Nav.ToBoss(bar.id, self.e.npc) end)
    return s
end

local Methods = {}

-- the big card: the next boss, or the exit once all are done
function Methods:PaintCard(line)
    local c, id, e = self.card, self.id, line.next
    local leads = Line.Leads(id, e)
    local suggested = leads and ns.Nav.Goal().suggested == true
    c.e, self.suggested = e, suggested
    if e then
        Look.Face(c.face, e.info)
        Look.Ring(c.ring, e)
        c.name:SetText(suggested and L.suggestNext:format(e.info.name) or e.info.name)
    else
        c.face:SetTexture(EXIT)
        T.Paint(c.ring, "danger")
        c.name:SetText(L.bossBarExit)
    end
    local left = leads and select(2, ns.Nav.Way(id))
    local parts = {}
    if left then parts[#parts + 1] = Look.Yards(left) elseif e then parts[#parts + 1] = Look.Distance(e) end
    if e and e.leg then parts[#parts + 1] = L.bossBarLeg:format(e.leg) end
    if #parts == 0 then parts[1] = e and L.bossBarGo or L.exitTip end
    c.sub:SetText(table.concat(parts, ", "))
    T.Paint(c.sub, leads and not suggested and "text" or "textDim")
    c.halo:SetShown(leads and not suggested)
    if leads and not suggested then
        if e.leg then c.glow:SetVertexColor(ns.TourBar.Color(e.leg)) else c.glow:SetVertexColor(T.Color("accent")) end
        if not c.pulse:IsPlaying() then c.pulse:Play() end
    elseif c.pulse:IsPlaying() then
        c.pulse:Stop()
    end
    local key = e and e.npc or "exit"
    if self.shownKey ~= nil and self.shownKey ~= key then  -- a new next boss slides in
        c.slide:Stop()
        c.slide:Play()
    end
    self.shownKey = key
end

-- the small ones after it (as many as fit right of the card's text) and the badge of the bosses done
function Methods:PaintRest(line)
    local width = self.frame:GetWidth() or 0
    local badge = self.badge
    badge.done = line.done
    badge.text:SetText(CHECK .. #line.done)
    badge:SetWidth(badge.text:GetStringWidth() + 14)
    badge:SetShown(#line.done > 0)
    local right = width - PAD - CHEV - (badge:IsShown() and badge:GetWidth() + GAP or 0)
    local textLeft = PAD + BIG + GAP + 2
    local room = math.max(0, right - textLeft - TEXT_MIN)
    local n = math.min(math.floor((room + GAP) / (SMALL + GAP)), #line.after)
    for i = 1, n do
        local s = self.smalls[i] or Small(self)
        self.smalls[i] = s
        s.e = line.after[i]
        Look.Face(s.face, s.e.info)
        Look.Ring(s.ring, s.e)
        s:ClearAllPoints()
        s:SetPoint("LEFT", self.frame, "LEFT", right - (n - i + 1) * (SMALL + GAP) + GAP, 0)
        s:SetAlpha(1 - (i - 1) * 0.12)  -- the farther ones fade a little
        s:Show()
    end
    for i = n + 1, #self.smalls do self.smalls[i]:Hide() end
    local textRight = (n > 0 and right - n * (SMALL + GAP) or right) - GAP
    local drop = self.drop
    drop:SetShown(self.suggested == true)
    if self.suggested then
        drop:ClearAllPoints()
        drop:SetPoint("RIGHT", self.frame, "LEFT", textRight, 0)
        textRight = textRight - drop:GetWidth()
    end
    local w = math.max(20, textRight - textLeft)
    self.card.name:SetWidth(w)
    self.card.sub:SetWidth(w)
    self.label:SetWidth(w)
    self.chev.chevron:Point(self.list:IsShown() and "up" or "down")
end

function Methods:Paint()
    if not self.id or not self.frame:IsShown() then return end
    local line = Line.Of(self.id)
    self:PaintCard(line)
    self:PaintRest(line)
    if self.list:IsShown() then self.list:Paint(line) end
end

function Methods:Open(on) self.list:Open(on) end

function Methods:ShowFor(id)
    local any = false
    if id and not ns.Caves.Is(id) then
        for _, b in ipairs(ns.Spots.Of(id, "boss") or {}) do
            local info = Line.Info(b.npc)
            if info and not info.rare then
                any = true
                break
            end
        end
    end
    ns.Reach.Want("bossBar", any)
    if not any then
        self.id, self.shownKey = nil, nil
        self.list.frame:Hide()
        self.frame:Hide()
        return 0
    end
    if self.id ~= id then
        self.shownKey = nil  -- no slide on entering
        self.list.frame:Hide()
    end
    self.id = id
    self.frame:Show()
    self:Paint()
    return HEIGHT + TOP
end

local function Card(bar)
    local c = CreateFrame("Button", nil, bar.frame)
    c:SetSize(BIG, BIG)
    c:SetPoint("LEFT", PAD, 0)
    c.halo = CreateFrame("Frame", nil, c)  -- the glow while the way leads there, breathing (alpha of its frame)
    c.halo:SetSize(BIG + 10, BIG + 10)
    c.halo:SetPoint("CENTER")
    c.halo:SetFrameLevel(math.max(0, c:GetFrameLevel() - 1))
    c.glow = T.Circle(c.halo, "accent", BIG + 10, "BACKGROUND")
    c.glow:SetPoint("CENTER")
    T.Own(c.glow)
    c.halo:Hide()
    local pulse = c.halo:CreateAnimationGroup()
    pulse:SetLooping("BOUNCE")
    local a = pulse:CreateAnimation("Alpha")
    a:SetFromAlpha(0.9)
    a:SetToAlpha(0.2)
    a:SetDuration(0.9)
    a:SetSmoothing("IN_OUT")
    c.pulse = pulse
    c.ring = T.Circle(c, "accent", BIG + 4, "BORDER")
    c.ring:SetPoint("CENTER")
    c.face = c:CreateTexture(nil, "ARTWORK")
    c.face:SetSize(BIG, BIG)
    c.face:SetPoint("CENTER")
    c.name = T.Text(c, "label", "text")
    c.name:SetPoint("BOTTOMLEFT", c, "RIGHT", GAP + 2, 1)
    c.name:SetJustifyH("LEFT")
    c.name:SetWordWrap(false)
    c.sub = T.Text(c, "caption", "textDim")
    c.sub:SetPoint("TOPLEFT", c, "RIGHT", GAP + 2, -2)
    c.sub:SetJustifyH("LEFT")
    c.sub:SetWordWrap(false)
    -- a new next boss: in from the right (translation + alpha only)
    local slide = c:CreateAnimationGroup()
    local move = slide:CreateAnimation("Translation")
    move:SetOffset(-SLIDE, 0)
    move:SetDuration(0.28)
    move:SetSmoothing("OUT")
    local fade = slide:CreateAnimation("Alpha")
    fade:SetFromAlpha(0)
    fade:SetToAlpha(1)
    fade:SetDuration(0.28)
    local function Home() c:SetPoint("LEFT", PAD, 0) end
    slide:SetScript("OnPlay", function() c:SetPoint("LEFT", PAD + SLIDE, 0) end)
    slide:SetScript("OnFinished", Home)
    slide:SetScript("OnStop", Home)
    c.slide = slide
    c:SetScript("OnEnter", function(self)
        if not self.e then return Look.Tip(self, L.bossBarExit, L.exitTip) end
        local leads = Line.Leads(bar.id, self.e)
        Look.Tip(self, self.e.info.name, Look.About(bar.id, self.e),
            leads and (ns.Nav.Goal().suggested and L.suggestTip or L.bossBarOff) or L.bossBarGo)
    end)
    c:SetScript("OnLeave", function() GameTooltip:Hide() end)
    c:SetScript("OnClick", function(self)
        if not self.e then return ns.Nav.ToggleExit(bar.id) end
        Look.Toggle(bar.id, self.e)
    end)
    return c
end

local function Badge(bar)
    local b = CreateFrame("Button", nil, bar.frame)  -- the bosses done: a badge, their names on hover
    b:SetHeight(18)
    b.bg = T.Fill(b, "panelAlt", "BACKGROUND")
    b.bg:SetAllPoints()
    b.text = T.Text(b, "caption", "success")
    b.text:SetPoint("CENTER")
    b:SetPoint("RIGHT", bar.frame, "RIGHT", -(PAD + CHEV), 0)
    b:SetScript("OnEnter", function(self)
        local names = {}
        for _, e in ipairs(self.done or {}) do names[#names + 1] = e.info.name end
        Look.Tip(self, L.killed, table.concat(names, "\n"))
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return b
end

-- a button that opens / closes the list (the name over the big card's text, the chevron)
local function Opener(bar)
    local b = CreateFrame("Button", nil, bar.frame)
    b:SetScript("OnClick", function() bar:Open() end)
    b:SetScript("OnEnter", function(self) Look.Tip(self, L.bossBarPick) end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return b
end

function BossBar.Create(map)
    local bar = { map = map, smalls = {} }
    for name, fn in pairs(Methods) do bar[name] = fn end
    local f = CreateFrame("Frame", nil, map)
    f:SetPoint("TOPLEFT", map, "BOTTOMLEFT", 0, -TOP)
    f:SetPoint("TOPRIGHT", map, "BOTTOMRIGHT", 0, -TOP)
    f:SetHeight(HEIGHT)
    T.Fill(f, "bg", "BACKGROUND", 0, 0.9):SetAllPoints()
    T.Border(f, "border")
    f:Hide()
    f:SetScript("OnSizeChanged", function() bar:Paint() end)
    bar.frame = f
    bar.card = Card(bar)
    bar.label = Opener(bar)
    bar.label:SetPoint("TOPLEFT", bar.card, "TOPRIGHT", GAP, 0)
    bar.label:SetHeight(BIG)
    bar.badge = Badge(bar)
    bar.drop = W.Close(f, function() ns.Suggest.Dismiss() end)  -- drops a suggested way
    bar.drop:HookScript("OnEnter", function(self) Look.Tip(self, L.suggestDrop) end)
    bar.drop:HookScript("OnLeave", function() GameTooltip:Hide() end)
    bar.drop:Hide()
    bar.chev = Opener(bar)
    bar.chev:SetSize(CHEV, HEIGHT)
    bar.chev:SetPoint("RIGHT", -3, 0)
    bar.chev.chevron = W.Chevron(bar.chev, "textDim", "down")
    bar.chev.chevron:SetPoint("CENTER")
    bar.list = ns.BossList.Create(bar)
    ns.Reach.OnChange(function(id) if id == bar.id then bar:Paint() end end)
    return bar
end
