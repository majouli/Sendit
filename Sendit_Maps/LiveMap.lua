--[[
  LiveMap: the instance map around the player as the compact map and the minimap cover show it - the window's
  look (Catalog.Look), the player's level or floor, the bosses, the way to the goal - centred on the player and
  following the Tracker while its parent is visible.
  LiveMap.Create(parent, zoom) -> live;  live:Build(id);  live:Zoom(zoom);  live:Center()
  live.shown (instance map ID), live.view;  live.onDrawn = fn() after its textures were rebuilt
]]
local _, ns = ...
local LiveMap = {}
ns.LiveMap = LiveMap

local Methods = {}

local function Drawn(self) if self.onDrawn then self.onDrawn() end end

-- the way to the goal on the level / floor shown
function Methods:DrawRoute()
    local way = self.shown and ns.Nav.Way(self.shown)
    if not way then return self.route:Hide() end
    self.route:Show(way, function(p)
        if self.art then
            local f, x, y = ns.Art.FromRooms(self.shown, p[2], p[3], p[1])
            if f == self.level then return x, y, true end
        else
            return p[2], p[3], (self.level or 0) == 0 or p[1] == self.level
        end
    end)
    Drawn(self)
end

function Methods:ShowMarks()
    if self.art then
        self.marks:ShowArt(self.shown, self.level or 1)
    else
        self.marks:Show(self.shown, ns.maps[self.shown], self.level or 0, function() end)
    end
    Drawn(self)
end

function Methods:Build(id)
    local map = ns.maps[id]
    self.shown, self.level, self.room = id, nil, nil
    local look, style = ns.Catalog.Look(id)
    self.art = look == "art"
    self.style = ns.module.profile.mapStyle
    self.rooms.style = style
    self.view.canvas = self.art and self.drawn or self.rooms
    self.rooms:SetShown(not self.art)
    self.drawn:SetShown(self.art)
    if self.art then
        self.drawn:Build(ns.Art.Floor(id, 1))
        self.level = 1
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

function Methods:Center()
    if self.player:IsShown() then self.view:CenterOn(self.player.mapX, self.player.mapY) else self.view:Apply() end
end

function Methods:Zoom(zoom)
    self.zoom = zoom
    self.view.zoom = zoom
    self:Center()
end

function Methods:Track(s, id)
    if id ~= self.shown or self.style ~= ns.module.profile.mapStyle then self:Build(id) end
    if self.art then
        local floor, px, py = ns.Art.Player(id, s and s.wx, s and s.wy)
        if not floor and s and s.wx then floor, px, py = ns.Art.Locate(id, s.wx, s.wy, s.wz) end
        if not floor then return self.player:Hide() end
        if floor ~= self.level then
            self.level = floor
            self.drawn:Build(ns.Art.Floor(id, floor))
            self:ShowMarks()
            self:DrawRoute()
        end
        return self.player:Target(px, py, s.facing)
    end
    if not s or s.outside or not s.x then return self.player:Hide() end
    local want = (#ns.maps[id].levels > 1 and s.level) or 0
    if want ~= self.level or s.room ~= self.room then  -- a repaint walks every tile: only on a change
        local moved = want ~= self.level
        self.level, self.room = want, s.room
        self.rooms:Paint(self.level, false, self.room)
        if moved then
            self:ShowMarks()
            self:DrawRoute()
        else
            Drawn(self)
        end
    end
    self.player:Target(s.x, s.y, s.facing)
end

function LiveMap.Create(parent, zoom)
    local live = { parent = parent, zoom = zoom or 1.2 }
    for name, fn in pairs(Methods) do live[name] = fn end
    live.rooms = ns.Canvas.Create(parent)
    live.drawn = ns.Art.CreateCanvas(parent)
    live.view = ns.View.Create(parent, live.rooms, true)
    live.view.zoom = live.zoom
    live.marks = ns.Marks.Create(live.view)
    live.player = ns.Arrow.Create(live.view, function(x, y) live.view:CenterOn(x, y) end)  -- keeps you centred
    live.route = ns.RouteLine.Create(live.view)
    local function Visible() return live.shown and parent:IsVisible() end
    ns.Tracker.On(function(s, id) if parent:IsVisible() then live:Track(s, id) end end)
    ns.Kills.OnChange(function() if Visible() then live:ShowMarks() end end)  -- cross out the dead
    ns.Nav.OnChange(function() if Visible() then live:DrawRoute() end end)
    return live
end
