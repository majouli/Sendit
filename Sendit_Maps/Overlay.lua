--[[
  Overlay: the compact map - a small map of the instance or cave you are in (it covers what lies under it), centred on you, on your
  level, with the way to the goal (Nav). Shown while the profile's "overlay" is on and you are inside an
  instance with a map or in a cave (Caves). It starts in the screen's top right corner (where the minimap
  usually is) and lies in front of everything there, framed like the suite's windows (Theme.Decorate).
  Square knobs stacked up from its bottom left corner, outside: the lowest moves it; in a cave the cog opens the
  map options (MapOptions: quests and dungeon entrances in caves), the flag where to go in it (CavePanel.Popup: a
  click shows the way) and the exit sign the way to the nearest exit (again: off); after dragging the map to look
  around the arrow brings you back to the middle. A cave of several floors has small numbered tiles top left
  inside: the floor shown lit, a click shows another. Under the map the instance's bosses (BossBar): a click shows
  the way there, again: off. A shift-click sets a goal
  (Nav.SetOnMap), the wheel zooms, the corner bottom right sizes it, a click opens the map window.
  Account: overlay = { point, zoom, size = { w, h } }.
  Overlay.Refresh() / Overlay.Shown();  Overlay.Flash(quest) its goals flash (a quest just followed)  (the map itself: LiveMap)
]]
local _, ns = ...
local T, W = Sendit.Theme, Sendit.Widgets
local L = ns.L
local Overlay = {}
ns.Overlay = Overlay

local SIZE, MIN_ZOOM, MAX_ZOOM, STEP = 240, 0.1, 4, 1.2  -- out to a whole ruin or wing in the small window
local MIN_SIZE, MAX_SIZE = 160, 520
local LEVEL = 500
local CORNER = { "TOPRIGHT", "TOPRIGHT", -8, -8 }
local KNOB, ICON, GAP = 26, 18, 3  -- the knobs: square, one above the other left of the map
local TILE = 16                     -- a floor tile
local MOVE_ICON = "Interface\\Cursor\\UI-Cursor-Move"
local ME_ICON = "Interface\\Minimap\\MinimapArrow"
local EXIT_ICON = "Interface\\AddOns\\Sendit_Maps\\Media\\Exit"  -- our own pictograms, white: tinted
local GEAR_ICON = "Interface\\AddOns\\Sendit_Maps\\Media\\Gear"
local DOOR_ICON = "Interface\\Icons\\Spell_Arcane_PortalIronForge"  -- the dungeon entrance, as on the map

local frame, live, bar

-- the boss bar under the map (an instance's bosses; none in caves); the knobs and the bar stay on the screen
local function Bar(id)
    local h = bar:ShowFor(id)
    frame:SetClampRectInsets(-(KNOB + GAP), 0, 0, -h)
end

local function Store()
    local db = ns.module.db
    db.overlay = type(db.overlay) == "table" and db.overlay or {}
    return db.overlay
end

-- a square knob in the panel's colours, gold edge on hover
local function Knob(icon, tip, tint)
    local k = CreateFrame("Button", nil, frame)
    k:SetSize(KNOB, KNOB)
    k:SetFrameLevel(frame:GetFrameLevel() + 20)
    T.Fill(k, "panel", "BACKGROUND", 0, 1):SetAllPoints()
    local edges = T.Border(k, "border")
    k.icon = k:CreateTexture(nil, "ARTWORK")
    k.icon:SetTexture(icon)
    k.icon:SetSize(ICON, ICON)
    k.icon:SetPoint("CENTER")
    if tint then
        T.Paint(k.icon, tint)
    else  -- a picture of the game's own: round, a little bigger
        k.icon:SetSize(ICON + 4, ICON + 4)
        T.RoundOff(k.icon)
    end
    k:SetScript("OnEnter", function(self)
        for _, e in ipairs(edges) do T.Paint(e, "accent") end
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText(tip(), T.Color("text"))
        GameTooltip:Show()
    end)
    k:SetScript("OnLeave", function()
        for _, e in ipairs(edges) do T.Paint(e, "border") end
        GameTooltip:Hide()
    end)
    return k
end

-- the shown knobs stacked up from beside the map's bottom left corner
local function Stack()
    local below
    for _, k in ipairs({ frame.move, frame.gear, frame.targets, frame.exit, frame.follow }) do
        if k:IsShown() then
            k:ClearAllPoints()
            if below then k:SetPoint("BOTTOM", below, "TOP", 0, GAP) else k:SetPoint("BOTTOMRIGHT", frame, "BOTTOMLEFT", -GAP, 0) end
            below = k
        end
    end
end

local function FloorTile(i)
    local t = CreateFrame("Button", nil, frame)
    t:SetSize(TILE, TILE)
    t:SetFrameLevel(frame:GetFrameLevel() + 20)
    t.bg = T.Fill(t, "panel", "BACKGROUND", 0, 1)
    t.bg:SetAllPoints()
    T.Border(t, "border")
    t.num = T.Text(t, "caption", "text", "OVERLAY")
    t.num:SetPoint("CENTER", 0, 0)
    t.num:SetText(i)
    t:SetPoint("TOPLEFT", 4, -4 - (i - 1) * (TILE + 2))
    t:SetScript("OnClick", function()
        ns.Caves.Pick(live.shown, i)
        live:ShowFloor(i)
    end)
    return t
end

-- a cave's floors: one tile each (none for a single floor), the floor shown lit
local function Floors()
    local id = live.shown
    local n = id and ns.Caves.Is(id) and #(ns.Art.Floors(id) or {}) or 0
    for i = 1, math.max(n, #frame.floors) do
        local t = frame.floors[i]
        if n > 1 and i <= n then
            t = t or FloorTile(i)
            frame.floors[i] = t
            local on = live.level == i
            T.Paint(t.bg, on and "accent" or "panel", 1)
            T.Paint(t.num, on and "onAccent" or "text")
            t:Show()
        elseif t then
            t:Hide()
        end
    end
end

local function Create()
    local db = Store()
    frame = CreateFrame("Frame", "SenditMapsOverlay", UIParent)
    Sendit.ownFrames[frame] = true
    local size = type(db.size) == "table" and db.size or {}
    frame:SetSize(size[1] or SIZE, size[2] or SIZE)
    frame:SetResizable(true)
    if frame.SetResizeBounds then frame:SetResizeBounds(MIN_SIZE, MIN_SIZE, MAX_SIZE, MAX_SIZE) end
    frame:SetFrameStrata("HIGH")  -- above the minimap and the UI suites' frames around it
    frame:SetFrameLevel(LEVEL)
    frame:Hide()
    T.Fill(frame, "bg", "BACKGROUND", 0, 1):SetAllPoints()
    local borders = T.Border(frame, "border")
    T.Decorate(frame, "panel", { level = 10, onApply = function(_, on)
        for _, edge in ipairs(borders) do edge:SetShown(not on) end
    end })
    frame.viewport = CreateFrame("Frame", nil, frame)
    frame.viewport:SetPoint("TOPLEFT", 1, -1)
    frame.viewport:SetPoint("BOTTOMRIGHT", -1, 1)
    live = ns.LiveMap.Create(frame.viewport, db.zoom)

    frame.move = Knob(MOVE_ICON, function() return L.overlayMove end)
    W.Movable(frame, frame.move, { store = db, key = "point", default = CORNER })
    frame.gear = Knob(GEAR_ICON, function() return L.mapOptions end, "text")
    frame.gear:SetScript("OnClick", function(self) ns.MapMenu.Show(self) end)
    frame.gear:Hide()
    frame.targets = Knob(DOOR_ICON, function() return L.caveTargets end)
    frame.targets:SetScript("OnClick", function(self) ns.CavePanel.Popup(self, live.shown) end)
    frame.targets:Hide()
    frame.exit = Knob(EXIT_ICON, function() return L.exitTip end, "danger")
    frame.exit:SetScript("OnClick", function() ns.Nav.ToggleExit(live.shown) end)
    frame.exit:Hide()
    frame.follow = Knob(ME_ICON, function() return L.overlayFollow end)
    frame.follow:SetScript("OnClick", function() live:Follow() end)
    frame.follow:Hide()
    frame.floors = {}
    live.onLevel = Floors
    live.onFree = function(free)
        frame.follow:SetShown(free)
        Stack()
    end
    Stack()

    local vp = frame.viewport
    vp:EnableMouse(true)
    vp:EnableMouseWheel(true)
    vp:SetScript("OnMouseWheel", function(_, delta)
        db.zoom = math.max(MIN_ZOOM, math.min(MAX_ZOOM, live.zoom * (delta > 0 and STEP or 1 / STEP)))
        live:Zoom(db.zoom)
    end)
    vp:SetScript("OnMouseDown", function(_, button)
        if button ~= "LeftButton" then return end
        local view = live.view
        if IsShiftKeyDown() then
            local cx, cy = view:Cursor()
            return ns.Nav.SetOnMap(live.shown, live.art, live.level or 0, (cx - view.x) / view.zoom,
                (cy - view.y) / view.zoom, live.level)
        end
        view:BeginDrag()
    end)
    vp:SetScript("OnMouseUp", function(_, button)
        if IsShiftKeyDown() then return end
        local drag = live.view.drag
        live.view.drag = nil
        if button == "LeftButton" and not (drag and drag.moved) then ns.Window.Open() end
    end)
    -- the corner: drag to size it; the map keeps you in its middle meanwhile
    frame.grip = W.Grip(frame, function(w, h)
        db.size = { math.floor(w + 0.5), math.floor(h + 0.5) }
        local point, _, rel, x, y = frame:GetPoint(1)  -- sizing may re-anchor it: keep where it is now
        if point then db.point = { point, rel, x, y } end
    end)
    bar = ns.BossBar.Create(frame)
    frame.bar = bar
    frame:SetScript("OnSizeChanged", function()
        live:Center()
        Bar(bar.id)
    end)
    local function Repaint() if frame:IsShown() then bar:Paint() end end
    local function Rebuild(id) if frame:IsShown() and (id == nil or id == bar.id) then Bar(bar.id) end end
    ns.Nav.OnChange(Repaint)
    ns.Kills.OnChange(Repaint)
    ns.Reachable.OnChange(Repaint)
    ns.TourBar.OnPick(Rebuild)
    ns.RunPlan.OnChange(Rebuild)
    ns.BossOrder.OnChange(Rebuild)
end

function Overlay.Refresh()
    local here = ns.Catalog.Spot()
    local want = ns.module.profile and ns.module.profile.overlay == true and ns.Catalog.Has(here)
    if want and not frame then Create() end
    if frame then
        frame:SetShown(want)
        if want and (live.shown ~= here or live.style ~= ns.module.profile.mapStyle) then live:Build(here) end
        frame.exit:SetShown(want and ns.Caves.Is(here) and ns.maps[here] ~= nil and #ns.Entrances.Of(here) > 0)
        frame.gear:SetShown(want and ns.Caves.Is(here))
        frame.targets:SetShown(want and #ns.CaveTargets.Of(here) > 0)
        if want then live:ShowMarks() end  -- the options may have changed what it marks
        Bar(want and here or nil)
        Stack()
        Floors()
    end
    ns.Tracker.Want("overlay", want)
end

function Overlay.Shown() return frame ~= nil and frame:IsShown() end

-- a quest just followed: its goals flash on the compact map (the level stays the player's)
function Overlay.Flash(quest) if live and frame and frame:IsShown() then live.marks:Flash(quest) end end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("ZONE_CHANGED_NEW_AREA")
events:SetScript("OnEvent", Overlay.Refresh)
Sendit.OnSettingsChanged(Overlay.Refresh)

-- the instance's ways decoded: the marks on the level of their floors
ns.Route.OnWarm(function(id)
    ns.InstanceQuests.Changed()
    if live and live.shown == id and frame and frame:IsShown() then ns.Perf.Time("compact marks", live.ShowMarks, live) end
end)
ns.Caves.OnChange(Overlay.Refresh)
