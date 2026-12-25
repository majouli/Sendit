--[[
  FloorHere: the drawn floor the player is on and the spot on it (the window, the compact map). The client's own floor
  and transform first (Art.Player); else the layer walked on (Footing) where the walk data names its floor
  (Art.LayerFloor: the client's own room assignment); else the box reading (Art.Locate). Each is held (Hold): at the
  border of two rooms on two floors the walk crosses back and forth, and the floor shown must not flicker with it.
  FloorHere.Read(steady, id, s) -> floor, x, y (art pixels) | nil  (steady: Steady.New(), one per map shown;
    s: Position's state)
  FloorHere.Hold(steady, id, floor, x, y, s) -> floor, x, y  the floor read, held through flips at a boundary;
    once the spot lies off the held floor the new one is taken at once
]]
local _, ns = ...
local FloorHere = {}
ns.FloorHere = FloorHere

function FloorHere.Hold(steady, id, f, x, y, s)
    local kept = steady:Take(f)
    if kept == f then return f, x, y end
    local kx, ky
    if s and s.wx then kx, ky = ns.Art.At(id, kept, s.wx, s.wy) end
    if kx then return kept, kx, ky end
    steady:Reset()
    return steady:Take(f), x, y
end

-- the floor of the layer walked on, when the walk data names one -> floor, x, y | nil
local function Walked(id, s)
    local layer, grid = ns.Footing.Layer(id)
    local f = layer and ns.Art.LayerFloor(id, grid, layer)
    if not f then return nil end
    local x, y = ns.Art.Place(id, f, s.wx, s.wy)
    if x then return f, x, y end
end

function FloorHere.Read(steady, id, s)
    local f, x, y = ns.Art.Player(id, s and s.wx, s and s.wy)
    if not f and s and s.wx then
        f, x, y = Walked(id, s)
        if f then return FloorHere.Hold(steady, id, f, x, y, s) end
        f, x, y = ns.Art.Locate(id, s.wx, s.wy, s.wz, s.room)
    end
    if not f then return nil end
    return FloorHere.Hold(steady, id, f, x, y, s)
end
