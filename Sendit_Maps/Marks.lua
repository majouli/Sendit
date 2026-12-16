--[[
  Marks: what sits on the map at screen size.
  - level changes (Data/LevelLinks.lua: where the measured ways change level; else the map's own links): a
    gold-rimmed disc in the target level's colour with its number (click: that level); one
    closer than CROWD screen pixels to another stays hidden until zoomed in (doorways of open ruins);
  - the entrance (Entrances): a round portal emblem, nudged aside when a level change sits on it; on a drawn
    map on the floor that draws its room; a cave's exits the same, smaller (EXIT) - a click the way there;
  - bosses: round portraits from the "dungeons" service (rares silver) with their number by the way from the entrance
    (BossOrder, each wing its own; each wing's lowest living boss's number in gold; a ready-made run shown (TourBar):
    its numbers, each on its leg's colour) and their name where the screen
    has room (NAME_ROOM); a rare smaller (RARE), its name in the tooltip only. Pins
    overlapping on screen stand side by side; a level change on a pin moves beside it. A click shows the
    boss and its loot beside the map (ns.Window.ShowBoss), a shift-click makes it the goal (ns.Nav); a boss
    the service does not know gets no pin.
  A boss killed in this run (Kills) is greyed and crossed out; one not simply there (BossAppear: a quest, an event, a rare
  spawn) has a key or a star at its top and the way it comes in its tooltip.
  - the quests: the game's quest sign on a dark disc, as the run panel's rows (QuestLook) - in a
    cave (CaveQuests) on the floor whose ground holds it (every floor when unsure), in an instance (InstanceQuests)
    at its giver, its turn-in, or each place of a followed quest's objective not done (a boss's beside its pin): there
    the item's icon (a skull to kill) in a ring of the quest's colour; the tooltip has the log's objective line and
    the drop chance; a click opens the quest, a shift-click the way there.
  - an instance's closed doors (LockMarks: key, boss or event that opens each);
  - in a cave its dungeon entrances (map.doors, profile caveDoors): a portal emblem with the dungeon's name on
    its floor; a click shows the way there (ns.Nav), a right click opens the dungeon's map.
  marks.compact (the compact map): the emblems smaller (COMPACT) and without their names (the name in the tooltip);
  quests at one spot one mark with their count, every name in its tooltip.
  Marks.Create(view) -> marks;  marks:Show(id, map, level, onLevel(target)) on the room map;
  marks:ShowArt(id, floor) on the client's drawn map (bosses only; of an instance of wings only the wings Blizzard
    drew - set a pin of - there)
  marks:OnLevel(npc) -> the boss has a pin on the level / floor shown, or no spot on this map at all
  marks:Spotlight(npc | nil) that boss's pin in front, a gold glow breathing behind it and one hop (the run panel's
    boss row hovered); kept over a redraw, nil ends it
]]
local _, ns = ...
local T = Sendit.Theme
local L = ns.L
local Marks = {}
ns.Marks = Marks

local LINK, PORTAL, PIN, QUEST = 22, 26, 30, 22
local QUEST_BESIDE, QUEST_NEAR = 14, 6  -- screen pixels a quest mark sits off a boss's pin; map pixels counting as at it
local SPOT_INNER, SPOT_OUTER, SPOT_TIME, HOP, RAISE = 6, 22, 0.55, 6, 40  -- the spotlight: glow discs past the pin, seconds a breath; hop pixels
local RARE = 20  -- a rare's pin: smaller, its name in the tooltip only
local EXIT, DOOR = 18, 24  -- a cave's exits, its dungeon entrances
local QUEST_LABEL = { ready = "questReady", active = "questActive", open = "questOpen" }  -- a quest mark's state
local BADGE = 15
local APPEAR = 13        -- the badge of a boss not simply there (BossAppear)
local COMPACT = 0.7      -- the compact map's emblems: their share of the full size
local QUEST_MERGE = 20   -- map pixels: on the compact map quests this close share one mark (their count on it)
local NAME_ROOM = 96  -- screen pixels to the next pin: room for the name
local CROWD = 56  -- screen pixels: level changes closer than this to a shown one wait for more zoom
local NEAR = 12  -- map pixels: a level change this close pushes the portal emblem aside
local SKULL = "Interface\\TargetingFrame\\UI-TargetingFrame-Skull"
local PORTAL_ICON = "Interface\\Icons\\Spell_Arcane_PortalDarnassus"
local DOOR_ICON = "Interface\\Icons\\Spell_Arcane_PortalIronForge"
local MASK = "Interface\\CharacterFrame\\TempPortraitAlphaMask"

local function Has(list, value)
    for _, v in ipairs(list or {}) do if v == value then return true end end
    return false
end

local function Tip(owner, title, ...)
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    GameTooltip:SetText(title, T.Color("text"))
    local r, g, b = T.Color("textDim")
    for i = 1, select("#", ...) do
        local line = select(i, ...)
        if line then GameTooltip:AddLine(line, r, g, b, true) end
    end
    GameTooltip:Show()
end

local function Round(parent, size, ringRole)
    local f = CreateFrame("Button", nil, parent)
    f:SetSize(size, size)
    f.ring = T.Circle(f, ringRole, size + 3, "BACKGROUND")
    f.ring:SetPoint("CENTER")
    f:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return f
end

local function LinkMark(parent)
    local m = Round(parent, LINK, "accent")
    m.disc = T.Circle(m, "text", LINK - 3, "ARTWORK")
    m.disc:SetPoint("CENTER")
    T.Own(m.disc)
    m.text = T.Text(m, "small", "text", "OVERLAY")
    m.text:SetPoint("CENTER", 0, 0)
    m:SetScript("OnEnter", function(self) Tip(self, self.title, L.goTip) end)
    return m
end

local function PortalMark(parent, size, icon)
    size = size or PORTAL
    local m = Round(parent, size, "accent")
    m.icon = m:CreateTexture(nil, "ARTWORK")
    m.icon:SetSize(size - 2, size - 2)
    m.icon:SetPoint("CENTER")
    m.icon:SetTexture(icon or PORTAL_ICON)
    pcall(m.icon.SetMask, m.icon, MASK)
    m:SetScript("OnEnter", function(self) Tip(self, L.portal, L.portalTip) end)
    m.label = T.Text(m, "label", "text", "OVERLAY")
    T.Own(m.label)
    m.label:SetTextColor(1, 0.85, 0.3)
    m.label:SetPoint("LEFT", m, "RIGHT", 6, 0)
    m.label:SetText(L.entrance)
    return m
end

local function ExitMark(parent)
    local m = PortalMark(parent, EXIT)
    m:SetScript("OnEnter", function(self) Tip(self, L.exit, L.wayTip) end)
    m:SetScript("OnClick", function(self)
        local s = self.spot
        if s then ns.Nav.Set(s[1], s[2], s[3], s[4], nil, s[5]) end
    end)
    return m
end

local function DoorMark(parent)
    local m = PortalMark(parent, DOOR, DOOR_ICON)
    m:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    m:SetScript("OnEnter", function(self) Tip(self, self.title, L.doorTip) end)
    m:SetScript("OnClick", function(self, button)
        if button ~= "RightButton" then return ns.Nav.Set(self.cave, self.level, self.x, self.y) end
        if ns.Catalog.Has(self.target) then ns.Window.Open(self.target) end
    end)
    return m
end

local function Pin(parent)
    local pin = Round(parent, PIN, "accent")
    pin.face = pin:CreateTexture(nil, "ARTWORK")
    pin.face:SetSize(PIN, PIN)
    pin.face:SetPoint("CENTER")
    pin.dead = pin:CreateTexture(nil, "OVERLAY")
    pin.dead:SetSize(PIN - 6, PIN - 6)
    pin.dead:SetPoint("CENTER")
    pin.dead:SetTexture("Interface\\RaidFrame\\ReadyCheck-NotReady")
    pin.dead:Hide()
    -- the spotlight: a glow behind the pin, its inner and outer disc breathing in turn (alpha only: a scaled masked
    -- texture may lose its mask); the pin hops once
    pin.spot = CreateFrame("Frame", nil, pin)
    pin.spot:SetSize(PIN + SPOT_OUTER, PIN + SPOT_OUTER)
    pin.spot:SetPoint("CENTER")
    pin.spot:SetFrameLevel(math.max(0, pin:GetFrameLevel() - 1))
    pin.spot.outer = T.Circle(pin.spot, "accent", PIN + SPOT_OUTER, "BACKGROUND")
    pin.spot.outer:SetPoint("CENTER")
    pin.spot.inner = T.Circle(pin.spot, "accent", PIN + SPOT_INNER, "BORDER")
    pin.spot.inner:SetPoint("CENTER")
    T.Paint(pin.spot.outer, "accent", 0.35)
    pin.spot:Hide()
    local pulse = pin.spot:CreateAnimationGroup()
    pulse:SetLooping("BOUNCE")
    local breathe = pulse:CreateAnimation("Alpha")
    breathe:SetFromAlpha(1)
    breathe:SetToAlpha(0.35)
    breathe:SetDuration(SPOT_TIME)
    breathe:SetSmoothing("IN_OUT")
    pin.spot.pulse = pulse
    local hop = pin:CreateAnimationGroup()
    local up = hop:CreateAnimation("Translation")
    up:SetOffset(0, HOP)
    up:SetDuration(0.14)
    up:SetSmoothing("OUT")
    up:SetOrder(1)
    local down = hop:CreateAnimation("Translation")
    down:SetOffset(0, -HOP)
    down:SetDuration(0.22)
    down:SetSmoothing("IN")
    down:SetOrder(2)
    pin.hop = hop
    pin.badge = T.Circle(pin, "onAccent", BADGE, "OVERLAY")
    pin.badge:SetPoint("CENTER", pin, "BOTTOMRIGHT", -2, 2)
    pin.number = T.Text(pin, "caption", "text", "OVERLAY")
    pin.number:SetDrawLayer("OVERLAY", 7)
    pin.number:SetPoint("CENTER", pin.badge, "CENTER", 0, 0)
    pin.name = T.Text(pin, "small", "text", "OVERLAY")
    pin.name:SetPoint("TOP", pin, "BOTTOM", 0, -3)
    pin.appear = pin:CreateTexture(nil, "OVERLAY")  -- not simply there (BossAppear): a key, a star for a rare one
    pin.appear:SetSize(APPEAR, APPEAR)
    pin.appear:SetPoint("CENTER", pin, "TOPRIGHT", -2, -2)
    pcall(pin.appear.SetMask, pin.appear, MASK)
    pin:SetScript("OnEnter", function(self)
        Tip(self, self.title, self.killed and L.killed or (self.rare and L.rare or L.boss), self.appearText, L.bossTip,
            ns.maps[self.mapId] and L.routeTip or nil, self.killed and L.killUndoTip or L.killTip)
    end)
    pin:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    pin:SetScript("OnClick", function(self, button)
        if button == "RightButton" then return ns.Kills.ByHand(self.mapId, self.npc, not self.killed) end
        if IsShiftKeyDown() then return ns.Nav.ToBoss(self.mapId, self.npc) end
        ns.Window.ShowBoss(self.npc)
    end)
    return pin
end

local function QuestMark(parent)
    local m = Round(parent, QUEST, "accent")
    m.disc = T.Circle(m, "bg", QUEST, "BORDER")  -- a dark disc: the sign stands out on any floor
    m.disc:SetPoint("CENTER")
    m.icon = m:CreateTexture(nil, "ARTWORK")  -- the game's quest sign (QuestLook)
    m.icon:SetSize(QUEST, QUEST)
    m.icon:SetPoint("CENTER")
    m.goalIcon = m:CreateTexture(nil, "ARTWORK")  -- a followed quest's goal: the item's icon, a skull to kill
    m.goalIcon:SetSize(QUEST - 2, QUEST - 2)
    m.goalIcon:SetPoint("CENTER")
    pcall(m.goalIcon.SetMask, m.goalIcon, MASK)
    m.sign = T.Text(m, "caption", "text", "OVERLAY")  -- how many quests share the mark (compact map)
    m.sign:SetPoint("CENTER", m, "BOTTOMRIGHT", -2, 3)
    m:SetScript("OnEnter", function(self)
        Tip(self, self.title, L[QUEST_LABEL[self.state]], self.goal and self.text or nil,
            self.goal and self.chance and L.questChance:format(self.chance) or nil,
            self.goal and (self.count or 0) > 1 and L.questSpawns:format(self.count) or nil, L.questTip,
            self.px and ns.maps[self.mapId] and L.routeTip or nil)
        local r, g, b = T.Color("text")
        for _, name in ipairs(self.more or {}) do GameTooltip:AddLine(name, r, g, b, true) end
        if self.more and #self.more > 0 then GameTooltip:Show() end
    end)
    m:SetScript("OnClick", function(self)
        if IsShiftKeyDown() and self.px and ns.maps[self.mapId] then
            return ns.Nav.Set(self.mapId, self.level or ns.Nav.LevelAt(self.mapId, self.px, self.py), self.px, self.py, nil, self.z)
        end
        local svc = Sendit.Service("quests")
        if svc and svc.Open then svc.Open(self.quest) end
    end)
    return m
end

local function Face(tex, display)
    local fn = _G["SetPortraitTextureFromCreatureDisplayID"]
    if fn and display and display > 0 and pcall(fn, tex, display) then return end
    tex:SetTexture(SKULL)
end

-- a boss killed in this run: the portrait greyed, a red cross over it
local function Dead(pin, id, info)
    pin.killed = ns.Kills.Killed(id, info.enc, pin.npc)
    pin.face:SetDesaturated(pin.killed == true)
    pin.dead:SetShown(pin.killed == true)
    pin:SetAlpha(pin.killed and 0.75 or 1)
end

local function Fill(pin, id, npc, info, x, y)
    pin.mapX, pin.mapY = x, y
    pin.title, pin.npc, pin.rare, pin.mapId, pin.wing = info.name, npc, info.rare, id, info.id
    local tour = ns.TourBar.Order(id)
    pin.order = not info.rare and (tour or ns.BossOrder.Of(id))[npc] or nil
    pin.leg = tour and pin.order
    local size = info.rare and RARE or PIN
    pin:SetSize(size, size)
    pin.ring:SetSize(size + 3, size + 3)
    pin.face:SetSize(size, size)
    pin.dead:SetSize(size - 6, size - 6)
    Face(pin.face, info.display)
    Dead(pin, id, info)
    T.Paint(pin.ring, info.rare and "textDim" or "accent")
    pin.name:SetText(info.name)
    T.Paint(pin.name, pin.killed and "textMuted" or "text")
    pin.badge:SetShown(pin.order ~= nil)
    pin.number:SetText(pin.order or "")
    local appear = ns.BossAppear.Of(id, npc, info)
    pin.appearText = appear and appear.text
    pin.appear:SetShown(appear ~= nil)
    if appear then pin.appear:SetTexture(ns.BossAppear.BADGE[appear.badge]) end
    pin:Show()
end

-- each wing's next living boss in the kill order: its number in gold
local function Next(pins, shown)
    local first = {}
    for i = 1, shown do
        local p = pins[i]
        local w = p.wing or 0
        if p.order and not p.killed and (not first[w] or p.order < first[w]) then first[w] = p.order end
    end
    for i = 1, shown do
        local p = pins[i]
        local next = p.order ~= nil and p.order == first[p.wing or 0]
        T.Paint(p.badge, next and "accent" or "onAccent")
        if p.leg and not next then  -- a run shown: the number on its leg's colour
            T.Own(p.badge)
            local r, g, b = ns.TourBar.Color(p.leg)
            p.badge:SetVertexColor(r, g, b, 1)
        end
        T.Paint(p.number, next and "onAccent" or "text")
    end
end

local Methods = {}

function Methods:Pool(kind, make, i, level)
    local list = self[kind]
    local m = list[i]
    if not m then
        m = make(self.view.viewport)
        list[i] = m
        self.view:Add(m)
    end
    m:SetFrameLevel(self.view.viewport:GetFrameLevel() + level)
    m:SetScale(self.compact and COMPACT or 1)
    m.dx, m.dy = 0, 0
    return m
end

function Methods:Show(id, map, level, onLevel)
    local used, links = 0, {}
    if level > 0 then
        for _, link in ipairs(ns.levelLinks and ns.levelLinks[id] or map.links or {}) do  -- where the measured ways change level
            if link[1] == level then
                used = used + 1
                local m, target = self:Pool("links", LinkMark, used, 600), link[2]
                local c = map.levels[target] or { 1, 1, 1 }
                m.mapX, m.mapY = link[3], link[4]
                m.disc:SetVertexColor(c[1], c[2], c[3], 1)
                m.text:SetText(target)
                m.title = (target > level and L.upTip or L.downTip):format(target)
                m:SetScript("OnClick", function() onLevel(target) end)
                m.wanted = true
                m:Show()
                links[#links + 1] = m
            end
        end
    end
    for i = used + 1, #self.links do
        self.links[i].wanted = nil
        self.links[i]:Hide()
    end

    used = 0
    for _, portal in ipairs(ns.Entrances.Of(id)) do
        if level == 0 or portal[1] == level or portal[1] == 0 then
            used = used + 1
            local m = self:Portal(id, used)
            m.mapX, m.mapY, m.dy = portal[2], portal[3], 0
            m.spot = { id, math.max(1, portal[1]), portal[2], portal[3], portal[4] }
            m.label:SetText(ns.Caves.Is(id) and L.exit or L.entrance)
            m.label:SetShown(not self.compact)
            for _, l in ipairs(links) do
                if math.abs(l.mapX - m.mapX) + math.abs(l.mapY - m.mapY) < NEAR then m.dy = PORTAL + 4 end
            end
            m:Show()
        end
    end
    self:EndPortals(id, used)
    self:ShowDoors(id, function(d) if level == 0 or d[2] == level then return d[3], d[4] end end)
    ns.LockMarks.Show(self, id, function(d)
        if level == 0 or ns.Doors.Level(id, d) == level then return d.x, d.y end
    end)

    local shown = 0
    local svc = Sendit.Service("dungeons")
    self.pinned, self.mapped = {}, {}
    for _, b in ipairs(ns.Spots.Of(id, "boss")) do
        local info = svc and svc.Boss and svc.Boss(b.npc)
        self.mapped[b.npc] = true
        if info and (level == 0 or not b.levels or #b.levels == 0 or Has(b.levels, level)) then
            shown = shown + 1
            self.pinned[b.npc] = true
            Fill(self:Pool("pins", Pin, shown, 620), id, b.npc, info, b.x, b.y)
        end
    end
    for i = shown + 1, #self.pins do self.pins[i]:Hide() end
    Next(self.pins, shown)
    self:Spotlight(self.spotNpc)
    self:ShowQuests(id, level, function(wx, wy)
        local a = map.w2p
        return a[1] * wx + a[2] * wy + a[3], a[4] * wx + a[5] * wy + a[6]
    end)
    self.stale = true
    self.view:Apply()
end

-- the drawn map: the entrance and the bosses (stairs are drawn on it) - a boss at Blizzard's hand-set spot on
-- this floor, else through the world (Art.Locate) unless Blizzard set it onto another floor
function Methods:ShowArt(id, floor)
    for _, m in ipairs(self.links) do
        m.wanted = nil
        m:Hide()
    end
    local used = 0  -- the entrance, on the floor that draws its room (also where Blizzard drew none)
    for _, p in ipairs(ns.Entrances.Of(id)) do
        local f, px, py = ns.Art.FromRooms(id, p[2], p[3], math.max(1, p[1]), p[4])
        if f == floor then
            used = used + 1
            local m = self:Portal(id, used)
            m.mapX, m.mapY, m.dy = px, py, 0
            m.spot = { id, math.max(1, p[1]), p[2], p[3] }
            m.label:SetText(ns.Caves.Is(id) and L.exit or L.entrance)
            m.label:SetShown(not self.compact)
            m:Show()
        end
    end
    self:EndPortals(id, used)
    self:ShowDoors(id, function(d)
        local f, x, y = ns.Art.FromRooms(id, d[3], d[4], d[2])
        if f == floor then return x, y end
    end)
    ns.LockMarks.Show(self, id, function(d)
        local f, x, y = ns.Art.FromRooms(id, d.x, d.y, ns.Doors.Level(id, d), d.z)
        if f == floor then return x, y end
    end)
    local svc = Sendit.Service("dungeons")
    local shown, placed, mapped = 0, {}, {}
    self.pinned, self.mapped = placed, mapped
    local function Put(npc, px, py)
        local info = svc and svc.Boss and svc.Boss(npc)
        if not info or placed[npc] then return end
        placed[npc] = true
        shown = shown + 1
        Fill(self:Pool("pins", Pin, shown, 620), id, npc, info, px, py)
    end
    for _, p in ipairs(ns.Art.Pins(id, floor)) do Put(p[1], p[2], p[3]) end
    local setElsewhere, drawn = {}, {}  -- a boss set onto another floor shows only there; the wings Blizzard drew
    for _, other in ipairs(ns.Art.Floors(id) or {}) do
        for _, p in ipairs(other.pins or {}) do
            setElsewhere[p[1]], mapped[p[1]] = true, true
            local info = svc and svc.Boss and svc.Boss(p[1])
            if info then drawn[info.id] = true end
        end
    end
    local map = ns.maps[id]
    for _, b in ipairs(map and ns.Spots.Of(id, "boss") or {}) do
        mapped[b.npc] = true
        local info = svc and svc.Boss and svc.Boss(b.npc)
        local wing = not next(drawn) or (info and drawn[info.id])  -- another wing: on the room map only
        if wing and not placed[b.npc] and not setElsewhere[b.npc] then
            local f, px, py = ns.Art.FromRooms(id, b.x, b.y, b.levels and b.levels[1], b.z)
            if f == floor then Put(b.npc, px, py) end
        end
    end
    for i = shown + 1, #self.pins do self.pins[i]:Hide() end
    Next(self.pins, shown)
    self:Spotlight(self.spotNpc)
    self:ShowQuests(id, floor, function(wx, wy) return ns.Art.At(id, floor, wx, wy) end, true)
    self.stale = true
    self.view:Apply()
end

-- pins overlapping on screen: each group side by side, centred on its first pin
local function Spread(pins, zoom)
    local groups = {}
    for _, p in ipairs(pins) do
        if p:IsShown() then
            local x, y = p.mapX * zoom, p.mapY * zoom
            local home
            for _, g in ipairs(groups) do
                if math.abs(g.x - x) < PIN + 4 and math.abs(g.y - y) < PIN + 4 then home = g break end
            end
            if home then home[#home + 1] = p else groups[#groups + 1] = { p, x = x, y = y } end
        end
    end
    for _, g in ipairs(groups) do
        for i, p in ipairs(g) do
            p.dx = g.x - p.mapX * zoom + (i - (#g + 1) / 2) * (PIN + 6)
            p.dy = g.y - p.mapY * zoom
        end
    end
end

local function Near(list, x, y, room, skip)
    for _, q in ipairs(list) do
        if q ~= skip and (q.sx - x) ^ 2 + (q.sy - y) ^ 2 < room * room then return true end
    end
    return false
end

-- after every zoom or pan: pins apart, names where there is room, level changes far enough apart and off
-- the pins
-- the pins spread, names and crowded level changes: by the zoom and the marks shown only, so a pan (the compact
-- map follows the player every frame) keeps them - the view itself places every mark
function Methods:Layout()
    local view, zoom = self.view, self.view.zoom
    if self.laidZoom == zoom and not self.stale then return end
    self.laidZoom, self.stale = zoom, false
    Spread(self.pins, zoom)
    local pins = {}
    for _, p in ipairs(self.pins) do
        if p:IsShown() then
            p.sx, p.sy = p.mapX * zoom + p.dx, p.mapY * zoom + p.dy
            pins[#pins + 1] = p
            view:Place(p)
        end
    end
    for _, p in ipairs(pins) do p.name:SetShown(not p.rare and not Near(pins, p.sx, p.sy, NAME_ROOM, p)) end
    local kept = {}
    for _, m in ipairs(self.links) do
        local show = m.wanted or false
        m.dx, m.dy = 0, 0
        if show then
            local x, y = m.mapX * zoom, m.mapY * zoom
            show = not Near(kept, x, y, CROWD)
            if show then
                if Near(pins, x, y, (PIN + LINK) / 2 + 2) then m.dx = -((PIN + LINK) / 2 + 4) end
                kept[#kept + 1] = { sx = x, sy = y }
            end
        end
        m:SetShown(show)
        if show then view:Place(m) end
    end
end

-- the entrance emblem i: an instance's, or a cave's exit (smaller, its own pool)
function Methods:Portal(id, i)
    local cave = ns.Caves.Is(id)
    return self:Pool(cave and "exits" or "portals", cave and ExitMark or PortalMark, i, 610)
end

function Methods:EndPortals(id, used)
    local kind = ns.Caves.Is(id) and "exits" or "portals"
    for _, k in ipairs({ "portals", "exits" }) do
        for i = (k == kind and used or 0) + 1, #self[k] do self[k][i]:Hide() end
    end
end

-- a cave's dungeon entrances; place(door) -> x, y on the level / floor shown | nil
function Methods:ShowDoors(id, place)
    local map, shown = ns.maps[id], 0
    local on = ns.Caves.Is(id) and ns.module.profile.caveDoors ~= false
    for _, d in ipairs(on and map and map.doors or {}) do
        local x, y = place(d)
        if x then
            shown = shown + 1
            local m = self:Pool("doors", DoorMark, shown, 612)
            m.mapX, m.mapY = x, y
            m.cave, m.target, m.level, m.x, m.y = id, d[1], d[2], d[3], d[4]
            m.title = ns.Catalog.Name(d[1])
            m.label:SetText(m.title)
            m.label:SetShown(not self.compact)
            m:Show()
        end
    end
    for i = shown + 1, #self.doors do self.doors[i]:Hide() end
end

local function Lit(pin, on)
    if pin.spotlit == on then return end
    pin.spotlit = on
    if on then
        pin.baseLevel = pin:GetFrameLevel()
        pin:SetFrameLevel(pin.baseLevel + RAISE)
        pin.spot:Show()
        if T.Animated() then
            pin.spot.pulse:Play()
            pin.hop:Stop()
            pin.hop:Play()
        end
    else
        if pin.baseLevel then pin:SetFrameLevel(pin.baseLevel) end
        pin.spot.pulse:Stop()
        pin.spot:Hide()
    end
end

function Methods:Spotlight(npc)
    self.spotNpc = npc
    for _, p in ipairs(self.pins) do Lit(p, npc ~= nil and p.npc == npc and p:IsShown()) end
end

function Methods:OnLevel(npc) return self.pinned[npc] or not self.mapped[npc] end

-- the quests on the level / floor shown (0: all): a cave's (CaveQuests; place(wx, wy) -> x, y on this map | nil),
-- an instance's (InstanceQuests: on the room map at their map pixels, on a drawn floor through Art.FromRooms)
function Methods:ShowQuests(id, level, place, art)
    local shown = 0
    local function Put(q, x, y)
        if self.compact then  -- one mark for the quests at a spot: the first's look, the others in its tooltip
            for i = 1, shown do
                local o = self.quests[i]
                if (o.mapX - x) ^ 2 + (o.mapY - y) ^ 2 < QUEST_MERGE ^ 2 then
                    o.more[#o.more + 1] = q.name
                    o.sign:SetText(#o.more + 1)
                    o.sign:Show()
                    return
                end
            end
        end
        shown = shown + 1
        local m = self:Pool("quests", QuestMark, shown, 625)
        m.mapX, m.mapY, m.quest, m.state, m.title, m.mapId = x, y, q.id or q.quest, q.state, q.name, id
        m.goal, m.text, m.count = q.kind == "goal", q.text, q.count
        m.level, m.px, m.py, m.z, m.more = q.level, q.x, q.y, q.z, {}
        -- at a boss (its objective, or a giver / turn-in where a pin stands): beside the pin, not under it
        local near = q.npc and self.pinned[q.npc]
        for _, p in ipairs(self.pins) do
            if not near and p:IsShown() and p.mapX and (p.mapX - x) ^ 2 + (p.mapY - y) ^ 2 < QUEST_NEAR ^ 2 then near = true end
        end
        m.dx, m.dy = 0, 0
        if near then m.dx, m.dy = QUEST_BESIDE, -QUEST_BESIDE end
        m.chance = q.chance
        local goal = q.kind == "goal"
        if goal then  -- a followed quest's goal: what to get there, the ring in the quest's colour
            local icon = q.item and (C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(q.item))
            m.goalIcon:SetTexture(icon or (q.target == "monster" and SKULL) or "Interface\\GossipFrame\\ActiveQuestIcon")
            T.Own(m.ring)
            m.ring:SetVertexColor(ns.TourBar.Color(q.colour or 1))
            m.icon:Hide()
        else
            T.Paint(m.ring, "accent")
            ns.QuestLook.Paint(m.icon, q.state)
        end
        m.goalIcon:SetShown(goal)
        m.sign:Hide()
        m:Show()
    end
    if ns.Caves.Is(id) then
        for _, q in ipairs(ns.CaveQuests.Of(id)) do
            local x, y
            if level == 0 or not q.floor or q.floor == level then x, y = place(q.wx, q.wy) end
            if x then Put(q, x, y) end
        end
    else
        for _, q in ipairs(ns.InstanceQuests.Of(id)) do
            if art then
                local f, x, y = ns.Art.FromRooms(id, q.x, q.y, q.level or 1, q.z)
                if f == level then Put(q, x, y) end
            elseif level == 0 or not q.level or q.level == level then
                Put(q, q.x, q.y)
            end
        end
    end
    for i = shown + 1, #self.quests do self.quests[i]:Hide() end
end

function Marks.Create(view)
    local marks = { view = view, links = {}, portals = {}, exits = {}, doors = {}, locks = {}, pins = {}, quests = {},
        pinned = {}, mapped = {} }
    for name, fn in pairs(Methods) do marks[name] = fn end
    view:AddLayer(marks)
    return marks
end
