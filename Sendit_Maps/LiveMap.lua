--[[
  LiveMap: the instance map around the player as the compact map shows it - the window's
  look (Catalog.Look), the player's level or floor, the bosses, the way to the goal - centred on the player and
  following the Tracker while its parent is visible.
  Panning the view (view.onPan) frees it from the player until live:Follow(); a new map follows again.
  LiveMap.Create(parent, zoom) -> live;  live:Build(id);  live:Zoom(zoom);  live:Center();  live:Follow();
  live:ShowFloor(level) that level / floor at once (the arrow only where the player stands on it)
  live.shown (instance map ID), live.view, live.free, live.level;  live.onFree(free) / live.onLevel(level) after
  they changed
]]
local _, ns = ...
local LiveMap = {}
ns.LiveMap = LiveMap

local Methods = {}

-- the way to the goal on the level / floor shown
function Methods:DrawRoute()
    local way = self.shown and ns.Nav.Way(self.shown)
    if not way then return self.route:Hide() end
    self.route:SetColor(ns.TourBar.GoalColor(self.shown))
    self.route:Show(way, function(p)
        if self.art then
            local f, x, y = ns.Art.FromRooms(self.shown, p[2], p[3], p[1], p[4])
            if f == self.level then return x, y, true end
        else
            return p[2], p[3], (self.level or 0) == 0 or p[1] == self.level
        end
    end)
end

function Methods:ShowMarks()
    if self.art then
        self.marks:ShowArt(self.shown, self.level or 1)
    else
        self.marks:Show(self.shown, ns.maps[self.shown], self.level or 0, function() end)
    end
end

local function SetFree(self, free)
    if self.free == free then return end
    self.free = free
    if self.onFree then self.onFree(free) end
end

local function Level(self, level)
    self.level = level
    if self.onLevel then self.onLevel(level) end
end

function Methods:Build(id)
    local map = ns.maps[id]
    self.shown, self.level, self.room = id, nil, nil
    self.steady:Reset()
    SetFree(self, false)
    local look, style = ns.Catalog.Look(id)
    self.art = look == "art"
    self.style = ns.module.profile.mapStyle
    self.rooms.style = style
    self.view.canvas = self.art and self.drawn or self.rooms
    self.rooms:SetShown(not self.art)
    self.drawn:SetShown(self.art)
    if self.art then
        self.drawn:Build(ns.Art.Floor(id, 1))
        Level(self, 1)
    else
        self.rooms:Build(map)
        self.rooms:Paint(0, false)
    end
    self:ShowMarks()
    self.player:Hide()
    self.view:Fit()
    self.view.zoom = self.zoom
    self.view:Apply()
    self:DrawRoute()
end

function Methods:ShowFloor(level)
    if level == self.level then return end
    Level(self, level)
    if self.art then self.drawn:Build(ns.Art.Floor(self.shown, level)) else self.rooms:Paint(level, false, self.room) end
    self:ShowMarks()
    self:DrawRoute()
end

function Methods:Center()
    if self.player:IsShown() and not self.free then
        self.view:CenterOn(self.player.mapX, self.player.mapY)
    else
        self.view:Apply()
    end
end

function Methods:Follow()
    SetFree(self, false)
    self:Center()
end

-- a free view zooms about its middle, a following one about the player
function Methods:Zoom(zoom)
    local view = self.view
    if self.free then
        local w, h = view:Size()
        local mx, my = (w / 2 - view.x) / view.zoom, (h / 2 - view.y) / view.zoom
        view.x, view.y = w / 2 - mx * zoom, h / 2 - my * zoom
    end
    self.zoom = zoom
    view.zoom = zoom
    self:Center()
end

function Methods:Track(s, id)
    if id ~= self.shown or self.style ~= ns.module.profile.mapStyle then self:Build(id) end
    if self.art then
        local floor, px, py = ns.Art.Player(id, s and s.wx, s and s.wy)
        if not floor and s and s.wx then floor, px, py = ns.Art.Locate(id, s.wx, s.wy, s.wz) end
        if not floor then return self.player:Hide() end
        local kept = self.steady:Take(floor)  -- a floor flipping at a boundary is no new floor (each one redraws)
        if kept ~= floor then
            floor = kept
            if s and s.wx then px, py = ns.Art.At(id, floor, s.wx, s.wy) end
            if not px then return self.player:Hide() end
        end
        if floor ~= self.level then
            Level(self, floor)
            ns.Perf.Time("compact floor", self.drawn.Build, self.drawn, ns.Art.Floor(id, floor))
            ns.Perf.Time("compact marks", self.ShowMarks, self)
            ns.Perf.Time("compact route", self.DrawRoute, self)
        end
        return self.player:Target(px, py, s.facing)
    end
    if not s or s.outside or not s.x then return self.player:Hide() end
    local want = (#ns.maps[id].levels > 1 and s.level) or 0
    if want ~= self.level or s.room ~= self.room then  -- a repaint walks every tile: only on a change
        local moved = want ~= self.level
        self.room = s.room
        if moved then Level(self, want) end
        ns.Perf.Time(moved and "compact level" or "compact room", self.rooms.Paint, self.rooms, self.level, false, self.room)
        if moved then
            ns.Perf.Time("compact marks", self.ShowMarks, self)
            ns.Perf.Time("compact route", self.DrawRoute, self)
        end
    end
    self.player:Target(s.x, s.y, s.facing)
end

function LiveMap.Create(parent, zoom)
    local live = { parent = parent, zoom = zoom or 1.2, free = false, steady = ns.Steady.New() }
    for name, fn in pairs(Methods) do live[name] = fn end
    live.rooms = ns.Canvas.Create(parent)
    live.drawn = ns.Art.CreateCanvas(parent)
    live.view = ns.View.Create(parent, live.rooms, true)
    live.view.zoom = live.zoom
    live.view.clamped = true  -- a small window: always full of map
    live.marks = ns.Marks.Create(live.view)
    live.marks.compact = true  -- emblems without names: the small map stays readable
    live.player = ns.Arrow.Create(live.view, function(x, y)  -- keeps you centred
        if not live.free then live.view:CenterOn(x, y) end
    end)
    live.view.onPan = function() SetFree(live, true) end
    live.route = ns.RouteLine.Create(live.view)
    local function Visible() return live.shown and parent:IsVisible() end
    ns.Tracker.On(function(s, id) if parent:IsVisible() then live:Track(s, id) end end, "liveMap")
    ns.Kills.OnChange(function() if Visible() then live:ShowMarks() end end)  -- cross out the dead
    ns.BossOrder.OnChange(function(id) if Visible() and live.shown == id then live:ShowMarks() end end)
    ns.CaveQuests.OnChange(function() if Visible() then live:ShowMarks() end end)
    ns.Nav.OnChange(function() if Visible() then live:DrawRoute() end end)
    return live
end
