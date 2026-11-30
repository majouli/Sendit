--[[
  Overlay: the compact map - a small see-through map of the instance you are in, centred on you, on your
  level, with the way to the goal (Nav). Shown while the profile's "overlay" is on and you are inside an
  instance with a map. It starts in the screen's top right corner (where the minimap usually is) and lies in
  front of everything there. Drag moves it, the wheel zooms, the corner bottom right sizes it, a click opens the map window.
  Account: overlay = { point, zoom, size = { w, h } }.
  Overlay.Refresh() / Overlay.Shown()  (the map itself: LiveMap)
]]
local _, ns = ...
local T, W = Sendit.Theme, Sendit.Widgets
local Overlay = {}
ns.Overlay = Overlay

local SIZE, MIN_ZOOM, MAX_ZOOM, STEP = 240, 0.4, 4, 1.2
local MIN_SIZE, MAX_SIZE = 160, 520
local ALPHA = 0.85
local LEVEL = 500
local CORNER = { "TOPRIGHT", "TOPRIGHT", -8, -8 }

local frame, live

local function Store()
    local db = ns.module.db
    db.overlay = type(db.overlay) == "table" and db.overlay or {}
    return db.overlay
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
    frame:SetAlpha(ALPHA)
    frame:Hide()
    T.Fill(frame, "bg", "BACKGROUND", 0, 0.75):SetAllPoints()
    T.Border(frame, "border")
    frame.viewport = CreateFrame("Frame", nil, frame)
    frame.viewport:SetPoint("TOPLEFT", 1, -1)
    frame.viewport:SetPoint("BOTTOMRIGHT", -1, 1)
    live = ns.LiveMap.Create(frame.viewport, db.zoom)

    W.Movable(frame, frame.viewport, { store = db, key = "point", default = CORNER })
    frame.viewport:EnableMouseWheel(true)
    frame.viewport:SetScript("OnMouseWheel", function(_, delta)
        db.zoom = math.max(MIN_ZOOM, math.min(MAX_ZOOM, live.zoom * (delta > 0 and STEP or 1 / STEP)))
        live:Zoom(db.zoom)
    end)
    frame.viewport:SetScript("OnMouseUp", function(_, button)
        if button == "LeftButton" and not frame.moved then ns.Window.Open() end
        frame.moved = nil
    end)
    frame.viewport:HookScript("OnDragStart", function() frame.moved = true end)
    -- the corner: drag to size it; the map keeps you in its middle meanwhile
    frame.grip = W.Grip(frame, function(w, h)
        db.size = { math.floor(w + 0.5), math.floor(h + 0.5) }
        local point, _, rel, x, y = frame:GetPoint(1)  -- sizing may re-anchor it: keep where it is now
        if point then db.point = { point, rel, x, y } end
    end)
    frame:SetScript("OnSizeChanged", function() live:Center() end)
end

function Overlay.Refresh()
    local here = ns.Catalog.Here()
    local want = ns.module.profile and ns.module.profile.overlay == true and ns.Catalog.Has(here)
    if want and not frame then Create() end
    if frame then
        frame:SetShown(want)
        if want and (live.shown ~= here or live.style ~= ns.module.profile.mapStyle) then live:Build(here) end
    end
    ns.Tracker.Want("overlay", want)
end

function Overlay.Shown() return frame ~= nil and frame:IsShown() end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("ZONE_CHANGED_NEW_AREA")
events:SetScript("OnEvent", Overlay.Refresh)
Sendit.OnSettingsChanged(Overlay.Refresh)
