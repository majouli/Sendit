--[[
  Marks: what sits on the map at screen size, and where (the marks themselves: MarkPins).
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
  marks:Flash(quest) its goals' marks glow and hop a moment (a quest just followed);
  marks:Highlight({ bosses = { [npc] = true }, quests = { [quest] = true } } | nil): the run panel's search - the rest fade.
  A boss killed in this run (Kills) is greyed and crossed out; one not simply there (BossAppear: a quest, an event, a rare
  spawn) has a key or a star at its top and the way it comes in its tooltip. A boss the client has no portrait for
  shows its model's head on the big map (PinHead), the skull on the compact one.
  - the quests: the game's quest sign on a dark disc, as the run panel's rows (Sendit.QuestSign) - in a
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
    drew - set a pin of - there, and the bosses whose room the walk data names a floor); every mark read as the player standing there is (Art.FromRooms), a boss at its own
    spot (where the way ends), not at Blizzard's pin
  marks:OnLevel(npc) -> the boss has a pin on the level / floor shown, or no spot on this map at all
  marks:Spotlight(npc | nil) that boss's pin in front, a gold glow breathing behind it and one hop (the run panel's
    boss row hovered); kept over a redraw, nil ends it
]]
local _, ns = ...
local T = Sendit.Theme
local L = ns.L
local Marks = {}
ns.Marks = Marks
local function On(key) return ns.MapOptions.On(key) end  -- the kinds of mark switched on (MapOptions)
local QUEST_SWITCH = { open = "markQuestOpen", active = "markQuestActive", ready = "markQuestReady" }

local P = ns.MarkPins
local LINK, PORTAL, PIN = P.LINK, P.PORTAL, P.PIN
local QUEST_BESIDE, QUEST_NEAR = 14, 6  -- screen pixels a quest mark sits off a boss's pin; map pixels counting as at it
local RAISE = 40         -- frame levels a lit or flashing mark rises
local FADED = 0.25       -- alpha of a boss or quest the run panel's search did not find
local FLASH = 2          -- seconds a quest just followed flashes its goals
local COMPACT = 0.7      -- the compact map's emblems: their share of the full size
local QUEST_MERGE = 20   -- map pixels: on the compact map quests this close share one mark (their count on it)
local NAME_ROOM = 96  -- screen pixels to the next pin: room for the name
local CROWD = 56  -- screen pixels: level changes closer than this to a shown one wait for more zoom
local NEAR = 12  -- map pixels: a level change this close pushes the portal emblem aside

local function Has(list, value)
    for _, v in ipairs(list or {}) do if v == value then return true end end
    return false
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
    if level > 0 and On("markLinks") then
        for _, link in ipairs(ns.levelLinks and ns.levelLinks[id] or map.links or {}) do  -- where the measured ways change level
            if link[1] == level then
                used = used + 1
                local m, target = self:Pool("links", P.Link, used, 600), link[2]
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
    for _, portal in ipairs(On("markEntrances") and ns.Entrances.Of(id) or {}) do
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
        local at = ns.Doors.Level(id, d)
        if On("markLocks") and (level == 0 or not at or at == level) then return d.x, d.y end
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
            P.Fill(self:PinFor(b.npc, shown), id, b.npc, info, b.x, b.y)
        end
    end
    self:EndPins(shown, id)
    self:ShowQuests(id, level, function(wx, wy)
        local a = map.w2p
        return a[1] * wx + a[2] * wy + a[3], a[4] * wx + a[5] * wy + a[6]
    end)
    self.stale = true
    self.view:Apply()
end

-- pin i for a boss: the pin that showed it before (its portrait already rendered), else a fresh one - a pin of
-- another boss moves back, so every boss keeps its own pin
function Methods:PinFor(npc, i)
    local list = self.pins
    for k = i, #list do
        if list[k].npc == npc then
            list[i], list[k] = list[k], list[i]
            return self:Pool("pins", P.Pin, i, 620)
        end
    end
    if list[i] then table.insert(list, i, false) end
    return self:Pool("pins", P.Pin, i, 620)
end

-- the drawn map: the entrance and the bosses (stairs are drawn on it) - each boss on the floor its spot reads, at that
-- spot (one Blizzard pinned whose spot reads no floor: on the pin's floor; a pin without a spot of ours at Blizzard's)
function Methods:ShowArt(id, floor)
    for _, m in ipairs(self.links) do
        m.wanted = nil
        m:Hide()
    end
    local used = 0  -- the entrance, on the floor that draws its room (also where Blizzard drew none)
    for _, p in ipairs(On("markEntrances") and ns.Entrances.Of(id) or {}) do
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
        if not On("markLocks") then return nil end
        local f, x, y = ns.Art.FromRooms(id, d.x, d.y, ns.Doors.Level(id, d) or 1, d.z)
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
        P.Fill(self:PinFor(npc, shown), id, npc, info, px, py)
    end
    local map = ns.maps[id]
    local spot = {}
    for _, b in ipairs(map and ns.Spots.Of(id, "boss") or {}) do spot[b.npc] = b end
    -- a boss Blizzard pinned: on the floor the player standing at its spot reads (a room drawn on two floors: the one
    -- shown there), at that spot; where its spot reads no floor, on the pin's floor (at the spot through that floor's
    -- box, else at the pin)
    local setElsewhere, pinned = {}, {}
    for k in ipairs(ns.Art.Floors(id) or {}) do
        for _, p in ipairs(ns.Art.Pins(id, k)) do
            if not setElsewhere[p[1]] then pinned[#pinned + 1] = { p[1], k, p[2], p[3] } end
            setElsewhere[p[1]], mapped[p[1]] = true, true
        end
    end
    for _, p in ipairs(pinned) do
        local b, f, px, py = spot[p[1]], nil, nil, nil
        if b then f, px, py = ns.Art.FromRooms(id, b.x, b.y, b.levels and b.levels[1], b.z) end
        if f == floor then
            Put(p[1], px, py)
        elseif not f and p[2] == floor then
            local wx, wy
            if b then wx, wy = ns.Art.FromTiles(map, b.x, b.y) end
            if wx then px, py = ns.Art.At(id, floor, wx, wy) end
            Put(p[1], px or p[3], py or p[4])
        end
    end
    local drawn = ns.Art.Wings(id)  -- the wings Blizzard drew
    for _, b in ipairs(map and ns.Spots.Of(id, "boss") or {}) do
        mapped[b.npc] = true
        local info = svc and svc.Boss and svc.Boss(b.npc)
        -- another wing: on the room map only, unless the walk data names its spot's room a floor (Blizzard drew it)
        local wing = not drawn or (info and drawn[info.id])
        if not wing and b.z then
            local g = ns.Route.Decoded(id)
            local n = g and g.art and ns.Route.Under(g, b.x, b.y, b.z)
            wing = n and ns.Art.LayerFloor(id, g, n) and true or false
        end
        if wing and not placed[b.npc] and not setElsewhere[b.npc] then
            local f, px, py = ns.Art.FromRooms(id, b.x, b.y, b.levels and b.levels[1], b.z)
            if f == floor then Put(b.npc, px, py) end
        end
    end
    self:EndPins(shown, id)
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
    local names = On("markBossNames")
    for _, p in ipairs(pins) do p.name:SetShown(names and not p.rare and not Near(pins, p.sx, p.sy, NAME_ROOM, p)) end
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
    return self:Pool(cave and "exits" or "portals", cave and P.Exit or P.Portal, i, 610)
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
            local m = self:Pool("doors", P.Door, shown, 612)
            m.mapX, m.mapY = x, y
            m.cave, m.target, m.level, m.x, m.y = id, d[1], d[2], d[3], d[4]
            m.title = ns.CaveTargets.DoorName(id, d)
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
        P.Stack(pin)
        pin.spot:Show()
        if T.Animated() then
            pin.spot.pulse:Play()
            pin.hop:Stop()
            pin.hop:Play()
        end
    else
        if pin.baseLevel then pin:SetFrameLevel(pin.baseLevel) end
        P.Stack(pin)
        pin.spot.pulse:Stop()
        pin.spot:Hide()
    end
end

function Methods:Spotlight(npc)
    self.spotNpc = npc
    for _, p in ipairs(self.pins) do Lit(p, npc ~= nil and p.npc == npc and p:IsShown()) end
end

function Methods:OnLevel(npc) return self.pinned[npc] or not self.mapped[npc] end

-- the pins placed: the rest hidden, numbered; switched off (markBosses) all hidden - still counted as on the level;
-- a boss without a portrait its model's head (PinHead)
function Methods:EndPins(shown, id)
    for i = shown + 1, #self.pins do self.pins[i]:Hide() end
    P.Number(self.pins, shown)
    if not On("markBosses") then
        for i = 1, shown do self.pins[i]:Hide() end
    end
    ns.PinHead.Show(self, id)
    self:Spotlight(self.spotNpc)
end

-- the quests on the level / floor shown (0: all): a cave's (CaveQuests; place(wx, wy) -> x, y on this map | nil),
-- an instance's (InstanceQuests: on the room map at their map pixels, on a drawn floor through Art.FromRooms)
function Methods:ShowQuests(id, level, place, art)
    local shown = 0
    local function Put(q, x, y)
        if q.kind ~= "goal" and QUEST_SWITCH[q.state] and not On(QUEST_SWITCH[q.state]) then return end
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
        local m = self:Pool("quests", P.Quest, shown, 625)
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
            m.goalIcon:SetTexture(icon or (q.target == "monster" and P.SKULL) or "Interface\\GossipFrame\\ActiveQuestIcon")
            T.Own(m.ring)
            m.ring:SetVertexColor(ns.TourBar.Color(q.colour or 1))
            m.icon:Hide()
        else
            T.Paint(m.ring, "accent")
            Sendit.QuestSign.Paint(m.icon, q.state)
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
    self:ApplyFound()
end

-- a quest just followed: its goals' marks glow and hop for FLASH seconds
function Methods:Flash(quest)
    for _, m in ipairs(self.quests) do
        if m:IsShown() and m.quest == quest and m.goal then
            m.flashBase = m.flashBase or m:GetFrameLevel()
            m:SetFrameLevel(m.flashBase + RAISE)
            m.glow:Show()
            if T.Animated() then
                m.glow.breathe:Play()
                m.hop:Stop()
                m.hop:Play()
            end
            C_Timer.After(FLASH, function()
                m.glow.breathe:Stop()
                m.glow:Hide()
                if m.flashBase then m:SetFrameLevel(m.flashBase) end
                m.flashBase = nil
            end)
        end
    end
end

-- the run panel's search: what it found stays as it is, the other bosses and quests fade
function Methods:Highlight(found)
    self.found = found
    self:ApplyFound()
end

function Methods:ApplyFound()
    local f = self.found
    for _, p in ipairs(self.pins) do
        p:SetAlpha((p.baseAlpha or 1) * ((not f or f.bosses[p.npc]) and 1 or FADED))
    end
    for _, m in ipairs(self.quests) do m:SetAlpha((not f or f.quests[m.quest]) and 1 or FADED) end
end

function Marks.Create(view)
    local marks = { view = view, links = {}, portals = {}, exits = {}, doors = {}, locks = {}, pins = {}, quests = {},
        pinned = {}, mapped = {} }
    for name, fn in pairs(Methods) do marks[name] = fn end
    view:AddLayer(marks)
    return marks
end
