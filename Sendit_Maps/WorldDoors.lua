--[[
  WorldDoors: the dungeon and raid entrances in the open world (Data/WorldDoors.lua) as round pins on Blizzard's
  world map, on the zone map shown (profile worldDoors). An instance of wings names the wing a door leads into:
  the wing of the boss nearest the door's arrival point. Click: Blizzard's waypoint there (navigation arrow);
  right click: the instance's map window.
  Own frames on the map canvas only (no Blizzard fields written, no data provider), placed by the client's world ->
  map transform (Art.ZonePos); a watcher on the canvas re-lays them when the map, its zoom, the switch or the language changed.
  WorldDoors.Of(uiMapID) -> { { door, x, y (0..1) }, ... } (cached);  WorldDoors.Name(door) -> text
  WorldDoors.Near(instance, wx, wy) -> the door of that instance within NEAR yards | nil;  WorldDoors.Waypoint(ui, x, y)
  WorldDoors.Reset() after the doors changed (DoorLearn adds the learned ones to ns.worldDoors)
]]
local _, ns = ...
local T = Sendit.Theme
local L = ns.L
local WorldDoors = {}
ns.WorldDoors = WorldDoors

local SIZE = 22
local ICON = "Interface\\Icons\\Spell_Arcane_PortalIronForge"
local MASK = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
local ZONE = 3  -- Enum.UIMapType.Zone: pins on zone maps and closer, not on continents
local NEAR = 30  -- yards: a cave map's door is this world door
local byMap, names = {}, {}
local pins, watcher, shown = {}, nil, nil

function WorldDoors.Of(ui)
    if byMap[ui] then return byMap[ui] end
    local out = {}
    local ok, info = pcall(C_Map.GetMapInfo, ui)
    if ok and type(info) == "table" and (info.mapType or 0) >= ZONE then
        for _, d in ipairs(ns.worldDoors or {}) do
            local x, y = ns.Art.ZonePos(d[2], ui, d[3], d[4])
            if x and y and x >= 0 and x <= 1 and y >= 0 and y <= 1 then out[#out + 1] = { door = d, x = x, y = y } end
        end
    end
    byMap[ui] = out
    return out
end

-- the wing behind the door: the dungeon of the boss nearest its arrival, when the instance has several
local function Wing(d)
    if not d[5] then return nil end  -- a learned door: no arrival known
    local svc = Sendit.Service("dungeons")
    if not (svc and svc.Boss) then return nil end
    local best, wings, seen = nil, 0, {}
    for _, s in ipairs(ns.spots and ns.spots[d[1]] or {}) do
        local info = s.kind == "boss" and svc.Boss(s.npc)
        if info and info.dungeon then
            if not seen[info.dungeon] then seen[info.dungeon], wings = true, wings + 1 end
            local yards = (s.x - d[5]) ^ 2 + (s.y - d[6]) ^ 2
            if not best or yards < best[1] then best = { yards, info.dungeon } end
        end
    end
    return wings > 1 and best and best[2] or nil
end

function WorldDoors.Reset() byMap, names = {}, {} end

function WorldDoors.Name(d)
    local key = tostring(d) .. Sendit.Locale.Code()
    if not names[key] then names[key] = Wing(d) or ns.Catalog.Name(d[1]) end
    return names[key]
end

function WorldDoors.Near(id, wx, wy)
    for _, d in ipairs(ns.worldDoors or {}) do
        if d[1] == id and (d[3] - wx) ^ 2 + (d[4] - wy) ^ 2 <= NEAR * NEAR then return d end
    end
end

-- Blizzard's own waypoint at a spot of a zone map (x, y 0..1) and its navigation arrow
function WorldDoors.Waypoint(ui, x, y)
    local api, point = C_Map, _G["UiMapPoint"]
    if not (api and api.SetUserWaypoint and point and point.CreateFromCoordinates) then return end
    pcall(function()
        api.SetUserWaypoint(point.CreateFromCoordinates(ui, x, y))
        if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then C_SuperTrack.SetSuperTrackedUserWaypoint(true) end
    end)
end

local function Pin(canvas)
    local p = CreateFrame("Button", nil, canvas)
    p:SetSize(SIZE, SIZE)
    p:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    T.Circle(p, "accent", SIZE, "BACKGROUND", 0):SetPoint("CENTER")
    local icon = p:CreateTexture(nil, "ARTWORK")
    icon:SetSize(SIZE - 4, SIZE - 4)
    icon:SetPoint("CENTER")
    icon:SetTexture(ICON)
    pcall(icon.SetMask, icon, MASK)
    p:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(WorldDoors.Name(self.spot.door), 1, 0.82, 0)
        GameTooltip:AddLine(L.worldDoorTip, 0.8, 0.8, 0.8)
        GameTooltip:Show()
    end)
    p:SetScript("OnLeave", function() GameTooltip:Hide() end)
    p:SetScript("OnClick", function(self, button)
        local target = self.spot.door[1]
        if button == "RightButton" then
            if ns.Catalog.Has(target) then ns.Window.Open(target) end
        else
            WorldDoors.Waypoint(self.ui, self.spot.x, self.spot.y)
        end
    end)
    return p
end

local function Hide() for _, p in ipairs(pins) do p:Hide() end end

local function Lay(map, canvas)
    local okId, ui = pcall(map.GetMapID, map)
    local okScale, scale = pcall(map.GetCanvasScale, map)
    scale = (okScale and type(scale) == "number" and scale > 0) and scale or 1
    local on = (ns.module.profile or {}).worldDoors ~= false
    local key = okId and type(ui) == "number" and on and (ui .. ":" .. scale .. ":" .. Sendit.Locale.Code()) or "off"
    if key == shown then return end
    shown = key
    Hide()
    if key == "off" then return end
    local w, h = canvas:GetWidth(), canvas:GetHeight()
    for i, spot in ipairs(WorldDoors.Of(ui)) do
        local p = pins[i] or Pin(canvas)
        pins[i] = p
        p.spot, p.ui = spot, ui
        p:SetScale(1 / scale)
        p:SetFrameLevel(canvas:GetFrameLevel() + 1900)
        p:ClearAllPoints()
        p:SetPoint("CENTER", canvas, "TOPLEFT", w * spot.x * scale, -h * spot.y * scale)
        p:Show()
    end
end

local function Build()
    local map = _G["WorldMapFrame"]
    local ok, canvas = pcall(function() return map and map.GetCanvas and map:GetCanvas() end)
    if not (ok and canvas) or watcher then return end
    watcher = CreateFrame("Frame", nil, canvas)
    watcher:SetSize(1, 1)
    watcher:SetPoint("TOPLEFT")
    local wait = 0
    watcher:SetScript("OnUpdate", function(_, elapsed)
        wait = wait - elapsed
        if wait > 0 then return end
        wait = 0.2
        Lay(map, canvas)
    end)
end

local boot = CreateFrame("Frame")
boot:RegisterEvent("PLAYER_LOGIN")
boot:SetScript("OnEvent", function() Build() end)
