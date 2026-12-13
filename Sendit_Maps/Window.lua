--[[
  Window: the map window - instances on the left (yours marked), the map with its levels on the right.
  Window.Open([id]) the instance or cave you are in, else the last instance shown / Toggle() / Hide() / Shown()
  A cave (Caves) shows like an instance (its rooms when it has them, else only Blizzard's map), outside the list
  and with its list of where to go (CavePanel) instead of the run panel; the level column picks its floor.
  Window.ShowBoss(npc) the boss and its loot beside the map;  Window.Spotlight(npc | nil) its pin lit on the map
  Looks (Catalog.Look, profile mapStyle, also switched in the header): the rooms in the drawn look (default)
  or as pictures (levels, level changes, the portal, the player's room tinted), or the client's own drawn map
  (its floors in the level column; raids without room data always).
  Inside the instance shown: the player's arrow (Tracker), the level / floor following the player when it
  changes; a level browsed by hand stays until the player walks on MOVE yards RETURN s after. The way to the goal
  (Nav, RouteLine); a shift-click on the room map sets the goal there.
  Window.Tracking() -> on;  Window.Level() -> the level / floor shown (0: all)
  Window.Refresh() after a settings or language change.  Account: ns.module.db.window (point); a fixed size.
]]
local _, ns = ...
local T, W = Sendit.Theme, Sendit.Widgets
local L = ns.L
local Window = {}
ns.Window = Window

local WIDTH, HEIGHT = 1040, 680
local HEADER, PAD, SIDE, ROW = 64, 16, 230, 26

local frame, canvas, rooms, drawn, view, marks, levels, boss, run, cave, player, route, tours
local mode  -- "art" | "rooms" for the map shown
local FLOOR = { 0.85, 0.72, 0.45 }  -- the level column's stripe for a drawn map's floors
local PARCHMENT = { 0.62, 0.5, 0.33 }  -- the ground under the drawn look
local follow, lastLevel, room  -- follow the first fix's level, the last fix's level, the room shown
local RETURN, MOVE = 3, 3  -- a level browsed by hand: seconds and yards walked before the map goes back to yours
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

local function SetLevelNow(value)
    if value ~= level and canvas.fade then canvas.fade:Restart() end  -- a new level blends in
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

local function SetLevel(value) return ns.Perf.Time("level", SetLevelNow, value) end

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
    frame.noArt:SetShown(not ns.Art.Has(id))
    frame.exit:SetShown(ns.Caves.Is(id) and ns.maps[id] ~= nil and #ns.Entrances.Of(id) > 0)
    frame.style:SetShown(ns.Catalog.HasRooms(id))  -- a cave without rooms has Blizzard's map only
    ns.Perf.Time("open run panel", run.ShowFor, run, id)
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

    frame.banner = frame:CreateTexture(nil, "BACKGROUND", nil, 2)
    frame.banner:SetPoint("TOPLEFT", 1, -1)
    frame.banner:SetPoint("TOPRIGHT", -1, -1)
    frame.banner:SetHeight(HEADER - 1)
    frame.banner:SetAlpha(0.55)
    local fade = frame:CreateTexture(nil, "BACKGROUND", nil, 3)
    fade:SetTexture(T.WHITE)
    fade:SetPoint("TOPLEFT", frame.banner)
    fade:SetPoint("BOTTOMRIGHT", frame.banner)
    local function FadeColor()
        local r, g, b = T.Color("bg")
        pcall(fade.SetGradient, fade, "HORIZONTAL", CreateColor(r, g, b, 0.95), CreateColor(r, g, b, 0.2))
    end
    FadeColor()
    frame.fadeColor = FadeColor
    local icon = frame:CreateTexture(nil, "ARTWORK")
    icon:SetSize(30, 30)
    icon:SetPoint("TOPLEFT", PAD, -17)
    icon:SetTexture(ns.ICON)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    frame.title = T.Text(frame, "title", "text")
    frame.title:SetPoint("TOPLEFT", icon, "TOPRIGHT", 10, 1)
    frame.sub = T.Text(frame, "small", "textMuted")
    frame.sub:SetPoint("BOTTOMLEFT", icon, "BOTTOMRIGHT", 10, 0)
    local close = W.Close(frame, Window.Hide)
    close:SetPoint("TOPRIGHT", -10, -12)
    -- the compact map on / off (it shows inside an instance with a map)
    frame.compact = W.Button(frame, Sendit.Locale.Text(L, "compact"), function()
        local p = ns.module.profile
        p.overlay = not p.overlay
        Sendit.SettingsChanged()
        local here = ns.Catalog.Spot()
        -- outside an instance nothing appears yet: say where it will
        if p.overlay and not ns.Catalog.Has(here) then frame.sub:SetText(L.compactLater) end
    end)
    frame.compact:SetPoint("RIGHT", close, "LEFT", -12, 0)
    frame.compact:SetFrameLevel(drag:GetFrameLevel() + 5)  -- above the drag area, or it never gets the click
    -- cave maps on / off
    frame.caves = W.Button(frame, Sendit.Locale.Text(L, "caves"), function()
        local p = ns.module.profile
        p.caves = p.caves == false
        Sendit.SettingsChanged()
    end)
    frame.caves:SetPoint("RIGHT", frame.compact, "LEFT", -8, 0)
    frame.caves:SetFrameLevel(drag:GetFrameLevel() + 5)
    -- the cog: what the map marks (MapOptions)
    frame.options = CreateFrame("Button", nil, frame)
    frame.options:SetSize(22, 22)
    frame.options:SetPoint("RIGHT", frame.caves, "LEFT", -6, 0)
    frame.options:SetFrameLevel(drag:GetFrameLevel() + 5)
    frame.options.icon = frame.options:CreateTexture(nil, "ARTWORK")
    frame.options.icon:SetTexture("Interface\\AddOns\\Sendit_Maps\\Media\\Gear")
    frame.options.icon:SetSize(16, 16)
    frame.options.icon:SetPoint("CENTER")
    T.Paint(frame.options.icon, "textDim")
    frame.options:SetScript("OnEnter", function(self)
        T.Paint(self.icon, "accent")
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:SetText(L.mapOptions, T.Color("text"))
        GameTooltip:Show()
    end)
    frame.options:SetScript("OnLeave", function(self)
        T.Paint(self.icon, "textDim")
        GameTooltip:Hide()
    end)
    frame.options:SetScript("OnClick", function(self) ns.MapOptions.Show(self) end)
    -- the client's own world map (inside an instance the map key opens this window instead)
    frame.world = W.Button(frame, Sendit.Locale.Text(L, "worldMap"), function()
        if InCombatLockdown() then return frame.sub:SetText(L.worldMapCombat) end
        Window.Hide()
        local toggle = _G["ToggleWorldMap"]
        if toggle then pcall(toggle) end
    end)
    frame.world:SetPoint("RIGHT", frame.options, "LEFT", -6, 0)
    frame.world:SetFrameLevel(drag:GetFrameLevel() + 5)
    -- the map style, switched right here (the same setting as on the Maps page)
    frame.style = W.Segmented(frame, { { "drawn", Sendit.Locale.Text(L, "styleDrawn") },
        { "blizzard", Sendit.Locale.Text(L, "styleBlizzard") }, { "rooms", Sendit.Locale.Text(L, "styleRooms") } },
        function() return ns.Catalog.Style() end,
        function(v)
            ns.module.profile.mapStyle = v
            Sendit.SettingsChanged()
        end)
    frame.style:SetPoint("RIGHT", frame.world, "LEFT", -12, 0)
    frame.style:SetFrameLevel(drag:GetFrameLevel() + 5)
    -- Blizzard drew no map of this instance: a small gold "!" on its style button says so
    local blizzard = frame.style.buttons[2]
    frame.noArt = CreateFrame("Frame", nil, blizzard)
    frame.noArt:SetSize(14, 14)
    frame.noArt:SetPoint("CENTER", blizzard, "TOPRIGHT", -3, -3)
    frame.noArt:SetFrameLevel(blizzard:GetFrameLevel() + 3)
    T.Circle(frame.noArt, "warning", 14, "ARTWORK"):SetPoint("CENTER")
    local mark = T.Text(frame.noArt, "caption", "onAccent", "OVERLAY")
    T.NoShadow(mark)
    mark:SetPoint("CENTER", 0, 0)
    mark:SetText("!")
    frame.noArt:Hide()
    blizzard:HookScript("OnEnter", function(self)
        if not frame.noArt:IsShown() then return end
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:SetText(L.noBlizzard, T.Color("warning"))
        GameTooltip:AddLine(L.noBlizzardTip, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    blizzard:HookScript("OnLeave", function() GameTooltip:Hide() end)
    close:SetFrameLevel(drag:GetFrameLevel() + 5)
    frame.compact.on = T.Fill(frame.compact, "accent", "ARTWORK")
    frame.compact.on:SetPoint("BOTTOMLEFT", 1, 1)
    frame.compact.on:SetPoint("BOTTOMRIGHT", -1, 1)
    frame.compact.on:SetHeight(2)
    frame.caves.on = T.Fill(frame.caves, "accent", "ARTWORK")
    frame.caves.on:SetPoint("BOTTOMLEFT", 1, 1)
    frame.caves.on:SetPoint("BOTTOMRIGHT", -1, 1)
    frame.caves.on:SetHeight(2)
    local rule = T.Fill(frame, "divider", "ARTWORK")
    rule:SetHeight(1)
    rule:SetPoint("TOPLEFT", 0, -HEADER)
    rule:SetPoint("TOPRIGHT", 0, -HEADER)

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
    run = ns.RunPanel.Create(frame)
    cave = ns.CavePanel.Create(frame)
    boss = ns.BossPanel.Create(frame)
    boss:SetFrameLevel(run:GetFrameLevel() + 20)  -- a boss lies over the run
    frame.mapBg = T.Fill(frame.mapArea, "panel", "BACKGROUND")
    frame.mapBg:SetAllPoints()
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
        if leg.yards then GameTooltip:AddLine(L.tourYards:format(math.floor(leg.yards + 0.5)), r, g, b) end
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
    frame:SetScript("OnShow", function() ns.Tracker.Want("window", true) end)
    frame:SetScript("OnHide", function() ns.Tracker.Want("window", false) end)
    frame.viewport:SetScript("OnSizeChanged", function() if view.canvas.map then view:Apply() end end)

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
        frame.sub:SetText(here and not ns.Catalog.Has(here) and L.noMap or L.subtitle)  -- inside one without a map
    end
    if id and id ~= current then
        Show(id)
    else
        PaintList()
        run:Refresh()
        cave:ShowFor(current and ns.Caves.Is(current) and current or nil)
    end
end

local function Status(text) frame.sub:SetText(text) end

function Window.Tracking() return Window.Shown() and ns.Tracker.Running() == current end

-- the drawn map: the floor whose world box holds the player, the arrow on it
-- a level browsed by hand: shown until the player walks on MOVE yards after RETURN s, then theirs again
function Browse(value)
    browsed = { at = GetTime() }
    SetLevel(value)
end

local function Back(s)
    if not (browsed and s and s.wx) then return false end
    if not browsed.wx then browsed.wx, browsed.wy = s.wx, s.wy end
    if GetTime() - browsed.at < RETURN or (s.wx - browsed.wx) ^ 2 + (s.wy - browsed.wy) ^ 2 < MOVE * MOVE then
        return false
    end
    browsed = nil
    return true
end

local function TrackArt(s)
    local floor, px, py = ns.Art.Player(current, s and s.wx, s and s.wy)  -- the client's own floor and transform
    if not floor and s and s.wx then floor, px, py = ns.Art.Locate(current, s.wx, s.wy, s.wz) end
    if not floor then
        player:Hide()
        Status(s and L.outside or (ns.Tracker.Locating() and L.locating or L.subtitle))
        return
    end
    local kept = steadyFloor:Take(floor)  -- a floor flipping at a boundary is no new floor (each one redraws)
    if kept ~= floor then
        floor = kept
        if s and s.wx then px, py = ns.Art.At(current, floor, s.wx, s.wy) end
    end
    local moved = floor ~= lastLevel
    lastLevel = floor
    if Back(s) then follow = true end
    if floor ~= level and (follow or moved) then SetLevel(floor) end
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
        Status(s and L.outside or (ns.Tracker.Locating() and L.locating or L.subtitle))
        if room then room = nil; PaintRoom() end
        return
    end
    player:Target(s.x, s.y, s.facing)
    local count = #ns.maps[current].levels
    local moved = s.level ~= nil and s.level ~= lastLevel
    lastLevel = s.level or lastLevel
    if Back(s) then follow = true end
    if s.level and count > 1 and level ~= s.level and (follow or (moved and level ~= 0)) then
        follow, room = false, s.room
        SetLevel(s.level)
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
function Window.Hide() if frame then frame:Hide() end end
function Window.Toggle() if frame and frame:IsShown() then Window.Hide() else Window.Open() end end
function Window.Shown() return frame ~= nil and frame:IsShown() end
function Window.Level() return level end

function Window.Refresh()
    if frame then
        frame.compact.on:SetShown(ns.module.profile.overlay == true)  -- the compact map's switch state
        frame.caves.on:SetShown(ns.module.profile.caves ~= false)
        frame.compact:Refresh()  -- labels follow a language switch
        frame.exit:Refresh()
        frame.caves:Refresh()
        frame.world:Refresh()
        frame.style:Refresh()  -- also a style chosen on the Maps page
        frame.fadeColor()
    end
    if not Window.Shown() then return end
    BuildList()
    frame.sub:SetText(L.subtitle)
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
ns.Nav.OnChange(function() if Window.Shown() then DrawRoute() end end)
ns.Kills.OnChange(function() if Window.Shown() and current then SetLevel(level) end end)  -- cross out the dead
ns.BossOrder.OnChange(function(id) if Window.Shown() and current == id then SetLevel(level) end end)
ns.CaveQuests.OnChange(function()  -- the quest marks (a cave's, an instance's) follow the quest log
    if not (Window.Shown() and current) then return end
    if mode == "art" then marks:ShowArt(current, level) else marks:Show(current, ns.maps[current], level, Browse) end
end)

