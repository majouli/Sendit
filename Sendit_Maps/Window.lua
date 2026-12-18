--[[
  Window: the map window - instances on the left (yours marked), the map with its levels on the right.
  Window.Open([id]) the instance or cave you are in, else the last instance shown / Toggle() / Hide() / Shown()
  A cave (Caves) shows like an instance (its rooms when it has them, else only Blizzard's map), outside the list
  and with its list of where to go (CavePanel) instead of the run panel; the level column picks its floor.
  Window.ShowBoss(npc) the boss and its loot beside the map;  Window.Spotlight(npc | nil) its pin lit on the map;  Window.Highlight(found | nil) the run panel's search (no boss found on the level shown: the first one's level shows)
  what the run panel's search found (Marks:Highlight);  Window.Current() -> the instance shown;  Window.ShowQuest(quest) a quest just followed: the level of
  its goal and its goals flashing
  Looks (Catalog.Look, profile mapStyle, also switched in the header): the rooms in the drawn look (default)
  or as pictures (levels, level changes, the portal, the player's room tinted), or the client's own drawn map
  (its floors in the level column; raids without room data always).
  Inside the instance shown: the player's arrow (Tracker), the level / floor following the player when it
  changes; a level browsed by hand stays until the player walks on MOVE yards RETURN s after. The way to the goal
  (Nav, RouteLine); a shift-click on the room map sets the goal there.
  Window.Tracking() -> on;  Window.Level() -> the level / floor shown (0: all)
  Window.Refresh() after a settings or language change.  Account: ns.module.db.window (point, listFolded: the list folded away by SideToggle); a fixed size.
]]
local _, ns = ...
local T, W = Sendit.Theme, Sendit.Widgets
local L = ns.L
local Window = {}
ns.Window = Window

local WIDTH, HEIGHT = 1040, 680
local HEADER, PAD, SIDE, ROW = ns.WindowHeader.HEIGHT, 16, 230, 26

local frame, canvas, rooms, drawn, view, marks, levels, boss, run, cave, player, route, tours
local mode  -- "art" | "rooms" for the map shown
local FLOOR = { 0.85, 0.72, 0.45 }  -- the level column's stripe for a drawn map's floors
local PARCHMENT = { 0.62, 0.5, 0.33 }  -- the ground under the drawn look
local follow, lastLevel, room  -- follow the first fix's level, the last fix's level, the room shown
local RETURN, MOVE, MOVE_PX = 3, 3, 6  -- a level browsed by hand: seconds, then yards (or map pixels) walked, before it goes back to yours
local browsed  -- { at, wx, wy }: when (and where the player stood) a level was browsed by hand
local Browse
local current, level = nil, 0
local steadyFloor = ns.Steady.New()  -- the drawn floor the player is on, held through flips at a boundary
local rows, heads = {}, {}

local function Profile() return ns.module.profile end

-- the drawn map: the room tiles' map only where the player picked them and they exist
local function Mode(id) return ns.Catalog.Look(id) end

local floorLevels = {}
local function Floors(n)  -- the level column's model of n drawn floors
    if not floorLevels[n] then
        local list = {}
        for i = 1, n do list[i] = FLOOR end
        floorLevels[n] = { levels = list }
    end
    return floorLevels[n]
end

local function Place(p)
    if mode == "art" then
        local f, x, y = ns.Art.FromRooms(current, p[2], p[3], p[1], p[4])
        if f == level then return x, y, true end
    else
        return p[2], p[3], level == 0 or p[1] == level
    end
end

-- any point of a way on the level / floor shown: a drawn floor maps a point of another floor through its own box
local function PlaceAny(p)
    if mode ~= "art" then return p[2], p[3], level == 0 or p[1] == level end
    local f, x, y = ns.Art.FromRooms(current, p[2], p[3], p[1], p[4])
    if f == level then return x, y, true end
    local map = ns.maps[current]
    if not map then return nil end
    local wx, wy = ns.Art.FromTiles(map, p[2], p[3])
    if not wx then return nil end
    local ax, ay = ns.Art.At(current, level, wx, wy)
    return ax, ay, false
end

-- the way to the goal and the ready-made run picked (TourBar, the whole run on every level) on the level shown
local function DrawRouteNow()
    tours:Draw(PlaceAny)
    local way = current and ns.Nav.Way(current)
    if not way then return route:Hide() end
    route:SetColor(ns.TourBar.GoalColor(current))
    route:Show(way, Place)
end

local function DrawRoute() return ns.Perf.Time("route lines", DrawRouteNow) end

local why = "repaint"     -- the reason of the next level change (ViewLog)

local function SetLevelNow(value)
    if value ~= level and canvas.fade then canvas.fade:Restart() end  -- a new level blends in
    ns.ViewLog.Level(level, value, why, mode)
    why = "repaint"
    level = value
    if mode == "art" then
        ns.Caves.Pick(current, value)  -- a cave: the arrow goes onto the floor shown
        local floors = ns.Art.Floors(current)
        if canvas.floor ~= floors[level] then
            canvas.floor = floors[level]
            ns.Perf.Time("level art", canvas.Build, canvas, ns.Art.Floor(current, level))
            view:Fit()
        end
        ns.Perf.Time("level marks", marks.ShowArt, marks, current, level)
        ns.Perf.Time("level loot", run.OnlyBosses, run, function(npc) return marks:OnLevel(npc) end)
        levels:Set(Floors(#floors), level, lastLevel, true)
        return ns.Perf.Time("level route", DrawRoute)
    end
    ns.Caves.Pick(current, value)  -- a cave: the arrow goes onto the floor shown
    ns.Perf.Time("level rooms", canvas.Paint, canvas, level, Profile().others ~= false, room)
    ns.Perf.Time("level marks", marks.Show, marks, current, ns.maps[current], level, Browse)
    ns.Perf.Time("level loot", run.OnlyBosses, run, level > 0 and function(npc) return marks:OnLevel(npc) end or nil)
    levels:Set(ns.maps[current], level, lastLevel)
    ns.Perf.Time("level route", DrawRoute)
end

local function SetLevel(value, reason)
    why = reason or why
    return ns.Perf.Time("level", SetLevelNow, value)
end

-- the player's room tinted: only the canvas (a new room is no new level - pins, run and ways stay)
local function PaintRoom()
    if mode ~= "art" and current then canvas:Paint(level, Profile().others ~= false, room) end
end

-- the header: the instance's loading screen behind the title, fading into the window
local function Banner(id)
    local svc = Sendit.Service("dungeons")
    local info = svc and svc.Map and svc.Map(id)
    local art = info and info.art
    frame.banner:SetShown(art ~= nil and art ~= 0)
    if art and art ~= 0 then
        frame.banner:SetTexture(art)
        frame.banner:SetTexCoord(0, 1, 0.38, 0.52)
    end
end

local function PaintList()
    local here = ns.Catalog.Here()
    for _, row in ipairs(rows) do
        row.sel:SetShown(row.id == current)
        row.here:SetShown(row.id == here)
        T.Paint(row.text, row.id == current and "accent" or "text")
    end
end

-- the edges of the map darken (a vignette over the plain map background)
local function Vignette()
    for _, e in ipairs(frame.vignette) do
        local v, s = e.tex, e.side
        pcall(v.SetGradient, v, s[2], CreateColor(0, 0, 0, s[3]), CreateColor(0, 0, 0, s[4]))
    end
end

local function Show(id)
    if not ns.Catalog.Has(id) then return end
    current = id
    if not ns.Caves.Is(id) then ns.module.db.last = id end
    boss:Close()
    frame.exit:SetShown(ns.Caves.Is(id) and ns.maps[id] ~= nil and #ns.Entrances.Of(id) > 0)
    ns.Perf.Time("open run panel", run.ShowFor, run, id)
    ns.BossRows.Prepare(id)  -- the bosses' ability texts asked for now: a boss card opens whole
    cave:ShowFor(ns.Caves.Is(id) and id or nil)
    follow, lastLevel, room, browsed = true, nil, nil, nil
    if player then player:Hide() end
    local style
    mode, style = Mode(id)
    rooms.style = style
    canvas = mode == "art" and drawn or rooms
    -- the drawn look lies on parchment
    if style == "drawn" and mode == "rooms" then
        T.Own(frame.mapBg)
        frame.mapBg:SetColorTexture(PARCHMENT[1], PARCHMENT[2], PARCHMENT[3], 1)
    else
        T.Paint(frame.mapBg, "panel")
    end
    view.canvas = canvas
    rooms:SetShown(mode == "rooms")
    drawn:SetShown(mode == "art")
    frame.title:SetText(ns.Catalog.Name(id))
    Banner(id)
    if mode == "art" then
        drawn.floor = nil
        level = 0
        SetLevel(1)
    else
        ns.Perf.Time("open canvas", canvas.Build, canvas, ns.maps[id])
        level = 0
        view:Fit()
        SetLevel(0)
    end
    steadyFloor:Reset()
    ns.Perf.Time("open runs", tours.ShowFor, tours, id)
    PaintList()
end

local function BuildList()
    local y, r, h = 0, 0, 0
    local lastRaid
    for _, e in ipairs(ns.Catalog.List()) do
        if e.raid ~= lastRaid then
            lastRaid = e.raid
            h = h + 1
            local head = heads[h] or T.Text(frame.list.content, "small", "textMuted")
            heads[h] = head
            head:ClearAllPoints()
            head:SetPoint("TOPLEFT", 8, -y - 8)
            head:SetText((e.raid and L.raids or L.dungeons):upper())
            head:Show()
            y = y + 28
        end
        r = r + 1
        local row = rows[r]
        if not row then
            row = CreateFrame("Button", nil, frame.list.content)
            row:SetHeight(ROW)
            row:SetPoint("RIGHT")
            row.sel = T.Fill(row, "selected", "BACKGROUND")
            row.sel:SetAllPoints()
            T.Fill(row, "hover", "HIGHLIGHT"):SetAllPoints()
            row.here = T.Circle(row, "accent", 6, "ARTWORK")
            row.here:SetPoint("LEFT", 8, 0)
            row.text = T.Text(row, "label", "text")
            row.text:SetPoint("LEFT", 20, 0)
            row.text:SetPoint("RIGHT", -36, 0)
            row.text:SetJustifyH("LEFT")
            row.text:SetWordWrap(false)
            row.lvl = T.Text(row, "small", "textMuted")
            row.lvl:SetPoint("RIGHT", -8, 0)
            row:SetScript("OnClick", function(self) Show(self.id) end)
            rows[r] = row
        end
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", 0, -y)
        row:SetPoint("RIGHT")
        row.id = e.id
        row.text:SetText(e.name)
        row.lvl:SetText(e.min > 0 and tostring(e.min) or "")
        row:Show()
        y = y + ROW
    end
    for i = r + 1, #rows do rows[i]:Hide() end
    for i = h + 1, #heads do heads[i]:Hide() end
    frame.list.content:SetHeight(y + 8)
    PaintList()
end

local function Create()
    local db = ns.module.db.window
    frame = CreateFrame("Frame", "SenditMaps", UIParent)
    Sendit.ownFrames[frame] = true
    Sendit.Widgets.Stacked(frame)
    tinsert(UISpecialFrames, "SenditMaps")
    frame:Hide()
    frame:SetSize(WIDTH, HEIGHT)
    frame:SetFrameStrata("DIALOG")
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    T.Fill(frame, "bg", "BACKGROUND"):SetAllPoints()
    local borders = T.Border(frame, "border")
    T.Decorate(frame, "window", { level = 10, onApply = function(_, on)
        for _, edge in ipairs(borders) do edge:SetShown(not on) end
    end })
    local drag = CreateFrame("Frame", nil, frame)
    drag:SetPoint("TOPLEFT")
    drag:SetPoint("TOPRIGHT", -40, 0)
    drag:SetHeight(HEADER)
    W.Movable(frame, drag, { store = db, key = "point", default = { "CENTER", "CENTER", 0, 20 },
        onDrop = function()  -- the side panels may change sides
            if boss:IsShown() then boss:Place() end
            run:Place()
            if cave:IsShown() then cave:Place() end
        end })

    ns.WindowHeader.Build(frame, drag, Window.Hide)

    frame.list = W.ScrollArea(frame)
    frame.list:SetPoint("TOPLEFT", 0, -HEADER - 4)
    frame.list:SetPoint("BOTTOMLEFT", 0, PAD)
    frame.list:SetWidth(SIDE)
    local split = T.Fill(frame, "divider", "ARTWORK")
    split:SetWidth(1)
    split:SetPoint("TOPLEFT", SIDE, -HEADER)
    split:SetPoint("BOTTOMLEFT", SIDE, 0)

    frame.mapArea = CreateFrame("Frame", nil, frame)
    frame.mapArea:SetPoint("TOPLEFT", SIDE + 1, -HEADER - 1)
    frame.mapArea:SetPoint("BOTTOMRIGHT", -1, 1)
    frame.fold = ns.SideToggle.Create(frame, frame.list, split, frame.mapArea, SIDE, db)
    run = ns.RunPanel.Create(frame)
    cave = ns.CavePanel.Create(frame)
    boss = ns.BossPanel.Create(frame)
    boss:SetFrameLevel(math.max(run:GetFrameLevel(), run.tab:GetFrameLevel()) + 20)  -- a boss lies over the run and its tab
    frame.mapBg = T.Fill(frame.mapArea, "panel", "BACKGROUND")
    frame.mapBg:SetAllPoints()
    frame.journalPanel = ns.JournalPanel.Create(frame.mapArea)
    frame.journalPanel:SetScript("OnHide", function() frame.journal:SetActive(false) end)
    frame.viewport = CreateFrame("Frame", nil, frame.mapArea)
    frame.viewport:SetAllPoints()
    rooms = ns.Canvas.Create(frame.viewport)
    drawn = ns.Art.CreateCanvas(frame.viewport)
    for _, c in ipairs({ rooms, drawn }) do
        c.fade = c:CreateAnimationGroup()
        local blend = c.fade:CreateAnimation("Alpha")
        blend:SetFromAlpha(0.25)
        blend:SetToAlpha(1)
        blend:SetDuration(0.22)
    end
    canvas = rooms
    -- the map's edges darken: a vignette over the plain map background
    frame.vignette = {}
    for _, side in ipairs({ { "TOP", "VERTICAL", 0, 0.55 }, { "BOTTOM", "VERTICAL", 0.55, 0 } }) do
        local v = frame.mapArea:CreateTexture(nil, "BACKGROUND", nil, 1)
        frame.vignette[#frame.vignette + 1] = { tex = v, side = side }
        v:SetTexture(T.WHITE)
        v:SetPoint(side[1] .. "LEFT")
        v:SetPoint(side[1] .. "RIGHT")
        v:SetHeight(90)
    end
    Vignette()
    levels = ns.LevelBar.Create(frame.mapArea, function(value) Browse(value) end)
    levels:SetPoint("TOPRIGHT", -10, -10)
    levels:SetFrameLevel(frame.viewport:GetFrameLevel() + 700)
    -- in a cave: the way to its nearest exit
    frame.exit = W.Button(frame.mapArea, Sendit.Locale.Text(L, "exit"), function() ns.Nav.ToggleExit(current) end)
    frame.exit:SetPoint("TOPLEFT", 10, -10)
    frame.exit:SetFrameLevel(frame.viewport:GetFrameLevel() + 700)
    frame.exit:Hide()
    view = ns.View.Create(frame.viewport, canvas)
    marks = ns.Marks.Create(view)
    player = ns.Arrow.Create(view)
    route = ns.RouteLine.Create(view)
    tours = ns.TourBar.Create(frame.mapArea, view, function() if current then SetLevel(level) end end)
    tours:SetPoint("BOTTOMRIGHT", -10, 10)
    tours:SetFrameLevel(frame.viewport:GetFrameLevel() + 700)
    -- a leg of the run shown under the cursor: where it leads (its boss lit), a click shows that boss
    local hovered
    view.onHover = function(cx, cy)
        local k, leg = nil, nil
        if cx then k, leg = tours:At(cx, cy) end
        if k == hovered then return end
        hovered = k
        if not leg then
            Window.Spotlight(nil)
            return GameTooltip:Hide()
        end
        local svc = Sendit.Service("dungeons")
        local info = svc and svc.Boss and svc.Boss(leg.npc)
        GameTooltip:SetOwner(frame.viewport, "ANCHOR_CURSOR")
        GameTooltip:SetText(L.legTo:format(k, info and info.name or "?"), ns.TourBar.Color(k))
        local r, g, b = T.Color("textDim")
        if leg.yards then GameTooltip:AddLine(ns.BossLook.Yards(leg.yards), r, g, b) end
        GameTooltip:AddLine(L.legTip, r, g, b, true)
        GameTooltip:Show()
        Window.Spotlight(leg.npc)
    end
    view.onClick = function(cx, cy)
        local _, leg = tours:At(cx, cy)
        if leg then boss:ShowBoss(leg.npc) end
    end
    view.onShiftClick = function(x, y)  -- a spot of the room map becomes the goal (a cave's drawn map too)
        ns.Nav.SetOnMap(current, mode ~= "rooms", level, x, y, level ~= 0 and level or lastLevel)
    end
    frame.routes, frame.runPanel = tours, run
    frame:SetScript("OnShow", function()
        ns.Tracker.Want("window", true)
        Sendit.Tours.Offer(ns.TOUR)  -- what is new in this version, once
    end)
    frame:SetScript("OnHide", function() ns.Tracker.Want("window", false) end)
    local lastW = frame.viewport:GetWidth()
    frame.viewport:SetScript("OnSizeChanged", function(_, w)  -- a wider or narrower map (the list folded) keeps its middle
        if lastW and w and lastW > 0 then view.x = view.x + (w - lastW) / 2 end
        lastW = w
        if view.canvas.map then view:Apply() end
    end)

end

function Window.Open(id)
    if not frame then Create() end
    BuildList()
    local here = ns.Catalog.Here()
    id = id or ns.Catalog.Spot() or ns.module.db.last
    if not ns.Catalog.Has(id) then
        local first = ns.Catalog.List()[1]
        id = first and first.id
    end
    frame:Show()
    if not (id == current and ns.Tracker.Running() == current) then  -- still tracking here: the status stays
        frame.Say(here and not ns.Catalog.Has(here) and L.noMap or nil)  -- inside one without a map
    end
    if id and id ~= current then
        Show(id)
    else
        -- opened again on the same map: it shows where the player is (a level browsed before, or one left while the
        -- window was closed and saw no fixes, is not kept) - the next fix sets the level
        follow, browsed, why = true, nil, "open"
        PaintList()
        run:Refresh()
        cave:ShowFor(current and ns.Caves.Is(current) and current or nil)
    end
end

local function Status(text) frame.Say(text) end

-- a word in the header's status line (nil: none)
function Window.Say(text) if frame then frame.Say(text) end end

function Window.Tracking() return Window.Shown() and ns.Tracker.Running() == current end

-- the drawn map: the floor whose world box holds the player, the arrow on it
-- a level browsed by hand: shown until the player walks on MOVE yards after RETURN s, then theirs again (walked by
-- the world position, else by the map position: MOVE_PX map pixels - the return must never hang)
function Browse(value, reason)
    browsed = { at = GetTime() }
    SetLevel(value, reason or "click")
end

local function Back(s, px, py)
    if not (browsed and s) then return false end
    local x, y, far = s.wx, s.wy, MOVE
    if not x then x, y, far = px or s.x, py or s.y, MOVE_PX end
    if not x then return false end
    if not browsed.x then browsed.x, browsed.y = x, y end
    if GetTime() - browsed.at < RETURN or (x - browsed.x) ^ 2 + (y - browsed.y) ^ 2 < far * far then
        return false
    end
    browsed = nil
    return true
end

local function TrackArt(s)
    local floor, px, py = ns.Art.Player(current, s and s.wx, s and s.wy)  -- the client's own floor and transform
    if not floor and s and s.wx then floor, px, py = ns.Art.Locate(current, s.wx, s.wy, s.wz, nil, s.room) end
    if not floor then
        player:Hide()
        Status(s and L.outside or (ns.Tracker.Locating() and L.locating or nil))
        return
    end
    floor, px, py = ns.Art.Hold(steadyFloor, current, floor, px, py, s)
    local moved = floor ~= lastLevel
    lastLevel = floor
    if moved then ns.ViewLog.Floor(floor, px, py) end
    local back = Back(s, px, py)
    if back then follow = true end
    if floor ~= level and (follow or moved) then SetLevel(floor, back and "back" or "fix") end
    follow = false
    if floor == level then player:Target(px, py, s.facing) else player:Hide() end
    local count = #ns.Art.Floors(current)
    Status(count > 1 and L.hereLevel:format(floor) or L.here)
    if moved then levels:Set(Floors(count), level, lastLevel, true) end
end

local function Track(s, id)
    if not Window.Shown() or id ~= current then return end
    if mode == "art" then return TrackArt(s) end
    if not s or s.outside or not s.x then
        player:Hide()
        Status(s and L.outside or (ns.Tracker.Locating() and L.locating or nil))
        if room then room = nil; PaintRoom() end
        return
    end
    player:Target(s.x, s.y, s.facing)
    local count = #ns.maps[current].levels
    local moved = s.level ~= nil and s.level ~= lastLevel
    lastLevel = s.level or lastLevel
    if moved then ns.ViewLog.Floor(s.level, s.x, s.y) end
    local back = Back(s)
    if back then follow = true end
    if s.level and count > 1 and level ~= s.level and (follow or (moved and level ~= 0)) then
        follow, room = false, s.room
        SetLevel(s.level, back and "back" or "fix")
    elseif s.room ~= room then
        room = s.room
        PaintRoom()
    end
    if s.level then follow = false end
    Status(s.level and count > 1 and L.hereLevel:format(s.level) or L.here)
    if moved then levels:Set(ns.maps[current], level, lastLevel) end
end
ns.Tracker.On(Track, "window")

function Window.ShowBoss(npc)
    if not Window.Shown() then Window.Open() end
    boss:ShowBoss(npc)
end
function Window.Spotlight(npc) if marks then marks:Spotlight(npc) end end

-- the level or floor a boss shows on in the look shown (nil: every level, or no spot here)
local function LevelOf(npc)
    if mode == "art" then
        for f, floor in ipairs(ns.Art.Floors(current) or {}) do
            for _, p in ipairs(floor.pins or {}) do if p[1] == npc then return f end end
        end
    end
    for _, b in ipairs(ns.Spots.Of(current, "boss")) do
        if b.npc == npc then
            local at = b.levels and b.levels[1]
            if mode == "art" then return (ns.Art.FromRooms(current, b.x, b.y, at, b.z)) end
            return at
        end
    end
end

-- the run panel's search: the rest fades; no boss found on the level shown - the level of the first one found
function Window.Highlight(found)
    if not marks then return end
    marks:Highlight(found)
    if not (found and found.first and current) then return end
    for npc in pairs(found.bosses) do
        if marks.pinned[npc] then return end
    end
    local want = LevelOf(found.first)
    if want and want ~= level then Browse(want, "search") end
end

-- a quest just followed: the level of its goal nearest the player (else its first) shown, its goals flashing
function Window.ShowQuest(quest)
    if not (frame and frame:IsShown() and current) then return end
    local here, best, bestD = ns.Nav.Here(), nil, nil
    for _, q in ipairs(ns.InstanceQuests.Of(current)) do
        if q.quest == quest and q.kind == "goal" then
            local d = here and here.id == current and (q.x - here.x) ^ 2 + (q.y - here.y) ^ 2 or 0
            if not bestD or d < bestD then best, bestD = q, d end
        end
    end
    if best then
        local want = best.level
        if mode == "art" then want = ns.Art.FromRooms(current, best.x, best.y, best.level or 1, best.z) end
        if want and want ~= level then Browse(want, "quest") end
    end
    marks:Flash(quest)
end
function Window.Hide() if frame then frame:Hide() end end
function Window.Toggle() if frame and frame:IsShown() then Window.Hide() else Window.Open() end end
function Window.Shown() return frame ~= nil and frame:IsShown() end
function Window.Level() return level end
function Window.Current() return current end

function Window.Refresh()
    if frame then
        frame.exit:Refresh()  -- labels follow a language switch
        frame.fadeColor()
    end
    if not Window.Shown() then return end
    BuildList()
    frame.Say(nil)
    if current then
        local look, style = Mode(current)
        if look ~= mode or (look == "rooms" and style ~= rooms.style) then return Show(current) end  -- the style changed
        frame.title:SetText(ns.Catalog.Name(current))
        SetLevel(level)
        run:Texts()
        run:Refresh()
        cave:Texts()
        cave:ShowFor(ns.Caves.Is(current) and current or nil)  -- also the cog's switches
    end
end

Sendit.OnSettingsChanged(function() Window.Refresh() end)

-- the map's ways decoded: its marks on the level of their floors (they stood on every level until then)
ns.Route.OnWarm(function(id)
    ns.InstanceQuests.Changed()
    if frame and frame:IsShown() and current == id and level then SetLevel(level) end
end)
ns.Nav.OnChange(function() if Window.Shown() then DrawRoute() end end)
ns.Kills.OnChange(function() if Window.Shown() and current then SetLevel(level) end end)  -- cross out the dead
ns.BossOrder.OnChange(function(id) if Window.Shown() and current == id then SetLevel(level) end end)
ns.CaveQuests.OnChange(function()  -- the quest marks (a cave's, an instance's) follow the quest log
    if not (Window.Shown() and current) then return end
    if mode == "art" then marks:ShowArt(current, level) else marks:Show(current, ns.maps[current], level, Browse) end
end)

