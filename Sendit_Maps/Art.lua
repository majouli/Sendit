--[[
  Art: the drawn dungeon and raid maps the client ships (Data/Art.lua), and where a world position lies on
  them. A floor's regions map a world box onto a part of its art (several boxes per floor, by height).
  Art.Has(id) / Art.Floors(id) -> floors | nil
  Art.Locate(id, wx, wy[, wz][, room]) -> floor index, x, y (art pixels) | nil  (in the room of a boss Blizzard pinned on
    another floor than its spot reads (PIN_ROOM): the pin's floor; else the floor whose rooms hold the point,
    as the client assigns floors by room (Data/ArtGroups.lua); else, where the client's rooms are unknown (Dire Maul)
    and the room the player stands in is (room: its group index on the room map), that room's floor - one per room,
    so the floor holds still while the player walks inside it; else the floor whose box holds it - with a
    height the box must hold that too; of several (floors drawn one above the other) the one whose pinned boss is
    nearest (its server spot, height counted), else the smallest box; a cave: the floor picked, Caves - a spot beyond its
    drawn part sits on the drawing's edge towards it)
  Art.Pins(id, floor) -> { { npc, x, y (art pixels) }, ... }  Blizzard's hand-set boss spots - a pin over FAR yards
    from the boss's own spot is dropped (the journal drew a later layout: Wailing Caverns' Pythas 627 yd off)
  Art.Wings(id) -> { [wing] = true } | nil  the wings (the dungeons service's boss ids) Blizzard pinned a boss of; nil: none
    pinned (every wing counts as drawn)
  Art.At(id, floor, wx, wy) -> x, y (art pixels) | nil  a world spot on that floor (inside its boxes);
  Art.WorldAt(id, floor, x, y) -> wx, wy | nil  back
  Art.Place(id, floor, wx, wy) -> x, y (art pixels) | nil  a world spot on a floor known already, mapped as Locate maps it
  Art.LayerFloor(id, grid, layer) -> floor | false | nil  a walk layer's drawn floor by the client's own room assignment
    (grid.art: 1..62 the floor, 63 a room the client puts on no drawn floor: false); nil where the data does not say
    (no field, 0: no room of the client's, a floor this map lacks) - then the box reading; a 0 amid one floor's layers
    (two or more of its walk neighbours name one floor and outnumber the unnamed) is that floor
  Art.ZonePos(continent, ui, wx, wy) -> x, y (0..1) | nil  the client's world -> map transform
  A world point goes through the box's mapping, the one the client itself uses for the player on these maps.
  A boss's pin sits at its own spot through that mapping (where the player stands at it and the way ends); Blizzard's
  hand-set pins only pick its floor.
  Art.FromTiles(map, mx, my) -> wx, wy  (a room-tile map pixel back to world, for the boss pins)
  Art.Height(map, x, y, level) -> the height of the room (WMO group) under a room-map pixel | nil
  Art.FromRooms(id, x, y, level[, z]) -> floor index, x, y (art pixels) | nil  a room-map spot on the drawn map, read as
    the player standing there is (a cave: its level is the floor); z the spot's own height (feet), else its room's;
    with z and a decoded grid the layer the spot lands on (Route.Under) decides by LayerFloor (false: on no floor, nil)
  Art.NodeFloors(id, grid) -> fn(layer) -> floor (0: none) | nil  the drawn floor of each walk layer (worked out once
    each: LayerFloor, else the box reading of its middle; a layer on no drawn floor: 0); nil where the map has one
    drawn floor or none
  Art.Turn(id, floor) -> turn, sign  a world facing f shows on that floor as turn + sign * f (a hand-drawn floor's
    frame may lie turned or mirrored against the world; Blizzard's floors: 0, 1)
  Art.PlaceAny(id, art, level, p) -> x, y, here | nil  a way's point { level, x, y, z } on the level / floor shown (art:
    a drawn floor; a point of another floor goes through this floor's box) - here: it lies on that level
  Art.Player(id) -> floor index, x, y | nil  the player through the client's own map API: its floor
    (C_Map.GetBestMapForUnit) and its world -> map transform for Forever (C_Map.GetMapPosFromWorldPos)
  The client's map API comes first everywhere (its art layers, its transform); Data/Art.lua (the retail
  tables) only where the API gives nothing.
  A floor may be one picture instead of the client's tiles (Data/Completed.lua: Blizzard's map with its
  missing parts painted in; file, crop = the map's part of it); it keeps its client map ID, box and spots.
  Instances Blizzard drew no map of (the new Forever dungeons) have hand-drawn floors (Data/Atlas.lua, by
  Santiago Reyes): one picture each with its own world -> map frame and its sub zone names - the player's
  floor is the one named like the sub zone.
]]
local _, ns = ...
local Art = {}
ns.Art = Art

function Art.Has(id) return ns.art ~= nil and ns.art[id] ~= nil end
function Art.Floors(id) return ns.art and ns.art[id] and ns.art[id].floors end

local function Inside(r, wx, wy, wz)
    if wx < r[5] or wx > r[8] or wy < r[6] or wy > r[9] then return false end
    return wz == nil or (wz >= r[7] and wz <= r[10])
end

local MapPos  -- below: the client's world -> map transform

-- a hand-drawn floor: its own world -> map frame
local function Framed(floor, wx, wy)
    local t = floor.frame
    return (t[1] * wx + t[2] * wy + t[3]) * floor.w, (t[4] * wx + t[5] * wy + t[6]) * floor.h
end

local FAR = 100  -- yards between a pin's world spot and the boss's own: beyond it the pin shows another layout

-- a pin's world spot through its floor's boxes (u, v 0..1 on the art) -> wx, wy | nil
local function PinWorld(floor, u, v)
    for _, r in ipairs(floor.regions or {}) do
        local a, b = (u - r[1]) / (r[3] - r[1]), (v - r[2]) / (r[4] - r[2])
        if a >= 0 and a <= 1 and b >= 0 and b <= 1 then return r[8] - b * (r[8] - r[5]), r[9] - a * (r[9] - r[6]) end
    end
end

-- the pins of a floor that lie near their boss's own spot (or whose boss has none) (built once per floor)
local kept = {}
local function Kept(id, f, floor)
    local key = id .. ":" .. f
    if kept[key] then return kept[key] end
    local at = {}
    for _, s in ipairs(ns.spots and ns.spots[id] or {}) do
        if s.kind == "boss" then at[s.npc] = s end
    end
    local out = {}
    for _, pin in ipairs(floor.pins or {}) do
        local s, wx, wy = at[pin[1]], PinWorld(floor, pin[2], pin[3])
        if not (s and wx and (wx - s.x) ^ 2 + (wy - s.y) ^ 2 > FAR * FAR) then out[#out + 1] = pin end
    end
    kept[key] = out
    return out
end

-- the server spots of the bosses Blizzard pins: { floor, x, y, z } per instance (built once)
local pinned = {}
local function Pinned(id, floors)
    if pinned[id] then return pinned[id] end
    local at = {}
    for _, s in ipairs(ns.spots and ns.spots[id] or {}) do
        if s.kind == "boss" and s.z then at[s.npc] = s end
    end
    local out = {}
    for f, floor in ipairs(floors) do
        for _, pin in ipairs(Kept(id, f, floor)) do
            local s = at[pin[1]]
            if s then out[#out + 1] = { f, s.x, s.y, s.z } end
        end
    end
    pinned[id] = out
    return out
end

-- of the floors whose boxes hold a point, the one with the nearest pinned boss (nil: none pinned on them)
local function NearestPinned(id, floors, held, wx, wy, wz)
    local best, bestD
    for _, p in ipairs(Pinned(id, floors)) do
        if held[p[1]] then
            local d = (p[2] - wx) ^ 2 + (p[3] - wy) ^ 2 + (wz and (p[4] - wz) ^ 2 or 0)
            if not bestD or d < bestD then best, bestD = p[1], d end
        end
    end
    return best
end

local Find

-- the room of each boss Blizzard pinned on another floor than its own spot reads (Shadowfang's Silverlaine, Dire Maul's
-- Kalendris): the pin floor's smallest room over the boss (its box), else PIN_ROOM yards round it, PIN_ROOM_Z yards
-- under and over the boss's feet (a spot without a height: never) - inside, the pin's floor (built once per instance)
local PIN_ROOM, PIN_ROOM_Z = 12, 4
local pinRooms = {}
local function PinRooms(id, floors)
    if pinRooms[id] then return pinRooms[id] end
    local out = {}
    pinRooms[id] = out
    local map = ns.maps[id]
    local index = map and not floors[1].groups and ns.Rooms.Index(map)
    for _, p in ipairs(Pinned(id, floors)) do
        local f, x, y, z = p[1], p[2], p[3], p[4]
        local room
        if index then
            local px, py = index:Pixels(x, y)
            room = ns.Rooms.At(index, px, py, z)
        end
        if Find(id, floors, x, y, z, room) ~= f then
            local area = { f = f, x = x, y = y, z = z }
            for _, g in ipairs(floors[f].groups or {}) do
                if x >= g[1] and x <= g[4] and y >= g[2] and y <= g[5] and z <= g[6] and g[3] <= z + PIN_ROOM_Z
                    and (not area.box or (g[4] - g[1]) * (g[5] - g[2]) < (area.box[4] - area.box[1]) * (area.box[5] - area.box[2])) then
                    area.box = g
                end
            end
            out[#out + 1] = area
        end
    end
    return out
end

-- the pin's floor where the point lies in such a room
local function InPinRoom(id, floors, wx, wy, wz)
    for _, a in ipairs(PinRooms(id, floors)) do
        if wz and math.abs(wz - a.z) <= PIN_ROOM_Z then
            local b = a.box
            if b and wx >= b[1] and wx <= b[4] and wy >= b[2] and wy <= b[5] then return a.f end
            if not b and (wx - a.x) ^ 2 + (wy - a.y) ^ 2 <= PIN_ROOM * PIN_ROOM then return a.f end
        end
    end
end

-- the floor whose rooms (Data/ArtGroups.lua: the client's own floor assignment by room) hold the point: with a
-- height the room whose bottom lies nearest under it (the one stood in; one hall on several floors: the part from
-- the highest height up), the smaller room on a level bottom, Blizzard's nearest pinned boss between floors whose
-- rooms are the same; without a height the smallest room; with a height in no room's the room whose bottom lies up
-- to UNDER over the feet (located feet a little under its floor; over a room's top is no room). Its first region maps it
local LEVEL = 1  -- yards: two room bottoms this close are one level
local UNDER = 3  -- yards located feet may lie under a room's bottom and still stand on its floor
local function ByRoom(id, floors, wx, wy, wz)
    local best, tied = nil, {}
    for f, floor in ipairs(floors) do
        for _, g in ipairs(floor.groups or {}) do
            if wx >= g[1] and wx <= g[4] and wy >= g[2] and wy <= g[5] and (wz == nil or (wz >= g[3] and wz <= g[6])) then
                local c = { f = f, above = wz and (wz - g[3]) or 0, area = (g[4] - g[1]) * (g[5] - g[2]), low = g[3] }
                if not best then
                    best = c
                else
                    local d = c.above - best.above
                    local level = math.abs(d) <= LEVEL
                    if d < -LEVEL or level and (c.area < best.area or c.area == best.area and c.low > best.low) then
                        if level and c.area == best.area then tied[best.f] = true else tied = {} end
                        best = c
                    elseif level and c.area == best.area and c.f ~= best.f then
                        tied[c.f] = true
                    end
                end
            end
        end
    end
    if not best and wz then  -- the feet in no room's height: the room whose bottom lies up to UNDER over them
        local gap, near = nil, {}
        for f, floor in ipairs(floors) do
            for _, g in ipairs(floor.groups or {}) do
                local d = g[3] - wz
                if wx >= g[1] and wx <= g[4] and wy >= g[2] and wy <= g[5] and d > 0 and d <= UNDER then
                    if not gap or d < gap - LEVEL then gap, near = d, { [f] = true }
                    elseif d <= gap + LEVEL then near[f] = true end
                end
            end
        end
        if not gap then return nil end
        local only, count = nil, 0
        for f in pairs(near) do only, count = f, count + 1 end
        return count == 1 and only or NearestPinned(id, floors, near, wx, wy, wz) or only
    end
    if not best then return nil end
    if next(tied) then
        tied[best.f] = true
        return NearestPinned(id, floors, tied, wx, wy, wz) or best.f
    end
    return best.f
end

-- a room's floor where the client's room assignment is unknown: of the floors whose boxes hold the room's middle,
-- the one with the nearest pinned boss (its height counted) - worked out once per room
local roomFloor = {}
local function RoomFloor(id, floors, gi)
    local map = ns.maps[id]
    local g = map and map.groups and map.groups[gi]
    if not (g and g.box) then return nil end
    roomFloor[id] = roomFloor[id] or {}
    local known = roomFloor[id][gi]
    if known ~= nil then return known or nil end
    local wx, wy = Art.FromTiles(map, g.box[1] + g.box[3] / 2, g.box[2] + g.box[4] / 2)
    local wz = g.z and (g.z[1] + g.z[2]) / 2
    local held, count, only = {}, 0, nil
    for f, floor in ipairs(wx and floors or {}) do
        for _, r in ipairs(floor.regions) do
            if not held[f] and Inside(r, wx, wy) then held[f], count, only = r, count + 1, f end
        end
    end
    local f = count == 1 and only or (count > 1 and NearestPinned(id, floors, held, wx, wy, wz)) or nil
    roomFloor[id][gi] = f or false
    return f
end

-- the floor and box that hold a world point: by room, else by box (with a height: in its height range too; of
-- floors drawn one above the other the nearest pinned boss's, else the smallest box)
function Find(id, floors, wx, wy, wz, room)
    local byRoom = ByRoom(id, floors, wx, wy, wz)
    if byRoom then return byRoom, floors[byRoom].regions[1] end
    if room and not floors[1].groups then
        local f = RoomFloor(id, floors, room)
        for _, r in ipairs(f and floors[f].regions or {}) do
            if Inside(r, wx, wy, wz) then return f, r end
        end
    end
    local best, bestArea, bestFloor
    local held, count = {}, 0
    for f, floor in ipairs(floors) do
        for _, r in ipairs(floor.regions) do
            if Inside(r, wx, wy, wz) then
                if not held[f] then held[f], count = r, count + 1 end
                local area = (r[8] - r[5]) * (r[9] - r[6])
                if not bestArea or area < bestArea then best, bestArea, bestFloor = r, area, f end
            end
        end
    end
    if count > 1 then
        local f = NearestPinned(id, floors, held, wx, wy, wz)
        if f then return f, held[f] end
    end
    return bestFloor, best
end

-- the plain mapping of a box: the art's x runs against world Y, its y against world X (north is up)
local function Plain(floor, r, wx, wy)
    local u = (r[9] - wy) / (r[9] - r[6])
    local v = (r[8] - wx) / (r[8] - r[5])
    return (r[1] + u * (r[3] - r[1])) * floor.w, (r[2] + v * (r[4] - r[2])) * floor.h
end

function Art.At(id, f, wx, wy)
    local floor = Art.Floors(id) and Art.Floors(id)[f]
    for _, r in ipairs(floor and floor.regions or {}) do
        if Inside(r, wx, wy) and floor.frame then return Framed(floor, wx, wy) end
        if Inside(r, wx, wy) then
            local drawn = Art.Floor(id, f) or floor
            local x, y = Plain(floor, r, wx, wy)
            return x * drawn.w / floor.w, y * drawn.h / floor.h
        end
    end
    return nil
end

function Art.WorldAt(id, f, x, y)
    local floor = Art.Floors(id) and Art.Floors(id)[f]
    if not floor then return nil end
    local drawn = Art.Floor(id, f) or floor
    local fx, fy = x / drawn.w, y / drawn.h
    for _, r in ipairs(floor.regions or {}) do
        local u, v = (fx - r[1]) / (r[3] - r[1]), (fy - r[2]) / (r[4] - r[2])
        if u >= 0 and u <= 1 and v >= 0 and v <= 1 then return r[8] - v * (r[8] - r[5]), r[9] - u * (r[9] - r[6]) end
    end
    return nil
end

-- the floor's box that holds the point, else its first
local function BoxOf(floor, wx, wy)
    for _, box in ipairs(floor.regions) do
        if Inside(box, wx, wy) then return box end
    end
    return floor.regions[1]
end

-- a world point on floor f through box r: its own frame, the client's transform, else the box (edge: kept on the art)
local function Placed(id, floors, f, r, wx, wy, pick, edge)
    if floors[f].frame then return Framed(floors[f], wx, wy) end
    local drawn = Art.Floor(id, f) or floors[f]
    local mx, my
    if floors[f].ui and not pick then mx, my = MapPos(id, floors[f].ui, wx, wy) end
    if mx and my then return mx * drawn.w, my * drawn.h end
    if not r then return nil end
    local x, y = Plain(floors[f], r, wx, wy)
    x, y = x * drawn.w / floors[f].w, y * drawn.h / floors[f].h
    if edge then x, y = math.max(0, math.min(drawn.w, x)), math.max(0, math.min(drawn.h, y)) end
    return x, y
end

function Art.Place(id, f, wx, wy)
    local floors = Art.Floors(id)
    if not (floors and floors[f]) then return nil end
    return Placed(id, floors, f, BoxOf(floors[f], wx, wy), wx, wy)
end

function Art.Locate(id, wx, wy, wz, room)
    local floors = Art.Floors(id)
    if not floors then return nil end
    local f, r
    local pick = ns.art[id].pick  -- a cave: the floor picked, its box that holds the point
    local edge
    if pick then
        for _, box in ipairs(floors[pick].regions) do
            if not r and Inside(box, wx, wy) then f, r = pick, box end
        end
        if not r and floors[pick].regions[1] then f, r, edge = pick, floors[pick].regions[1], true end
    else
        f = #floors > 1 and InPinRoom(id, floors, wx, wy, wz)
        if f then
            r = BoxOf(floors[f], wx, wy)
        else
            f, r = Find(id, floors, wx, wy, wz, room)
        end
    end
    if not f then return nil end
    return f, Placed(id, floors, f, r, wx, wy, pick, edge)
end

local NOT_DRAWN = 63  -- grid.art: a room the client puts on no drawn floor

-- a layer of no room of the client's (0) amid one floor's: the floor its walk neighbours (a step, no wall) name, when
-- at least two agree and outnumber the unnamed ones (a hole the client's rooms leave, not a wing it lacks) | nil
local function Hole(g, n)
    local found, named, unnamed = nil, 0, 0
    ns.Route.Moves(g, n, function(o, jump, walled)
        if jump or walled then return end
        local v = g.art[o]
        if v == NOT_DRAWN then return end  -- a room on no drawn floor tells nothing of this one
        if not v or v == 0 then
            unnamed = unnamed + 1
        elseif found == nil or found == v then
            found, named = v, named + 1
        else
            found = false
        end
    end)
    return found and named >= 2 and named > unnamed and found or nil
end

function Art.LayerFloor(id, g, n)
    local v = g and g.art and n and g.art[n]
    if v == 0 then v = Hole(g, n) end
    if not v then return nil end
    if v == NOT_DRAWN then return false end
    local floors = Art.Floors(id)
    return floors and floors[v] and v or nil
end

local function Number(v) return Sendit.Safe.Plain(v, "number") end

-- the client's art for a floor: { w, h, tw, th, cols, tiles } | nil
local function ClientArt(ui)
    local api = C_Map
    if not (api and api.GetMapArtLayers and api.GetMapArtLayerTextures) then return nil end
    local ok, layers = pcall(api.GetMapArtLayers, ui)
    local layer = ok and type(layers) == "table" and layers[1]
    if not layer then return nil end
    local ok2, textures = pcall(api.GetMapArtLayerTextures, ui, 1)
    if not (ok2 and type(textures) == "table" and #textures > 0) then return nil end
    local w, h = Number(layer.layerWidth), Number(layer.layerHeight)
    local tw, th = Number(layer.tileWidth), Number(layer.tileHeight)
    if not (w and h and tw and th) then return nil end
    return { w = w, h = h, tw = tw, th = th, cols = math.ceil(w / tw), tiles = textures }
end

-- a floor as drawn: the client's art when it has it, else the bundled one
function Art.Floor(id, f)
    local floor = Art.Floors(id) and Art.Floors(id)[f]
    if not floor then return nil end
    if floor.file then return floor end
    if floor.client == nil then floor.client = ClientArt(floor.ui) or false end
    local c = floor.client
    if c then return { ui = floor.ui, w = c.w, h = c.h, tw = c.tw, th = c.th, cols = c.cols, tiles = c.tiles } end
    return floor
end

function MapPos(id, ui, wx, wy)
    local api = C_Map
    if not (api and api.GetMapPosFromWorldPos) then return nil end
    local vec = CreateVector2D and CreateVector2D(wx, wy) or { x = wx, y = wy }
    local ok, _, pos = pcall(api.GetMapPosFromWorldPos, id, vec, ui)
    if not ok or type(pos) ~= "table" then return nil end
    local x, y = pos.x, pos.y
    if (x == nil or y == nil) and pos.GetXY then x, y = pos:GetXY() end
    return Number(x), Number(y)
end

function Art.ZonePos(continent, ui, wx, wy) return MapPos(continent, ui, wx, wy) end

-- a hand-drawn dungeon: the floor named like the player's sub zone
local function NamedFloor(floors, wx, wy)
    local ok, zone = pcall(GetSubZoneText)
    if not (ok and type(zone) == "string") or (issecretvalue and issecretvalue(zone)) or zone == "" then return nil end
    for f, floor in ipairs(floors) do
        for _, name in ipairs(floor.names or {}) do
            if name == zone then return f, Framed(floor, wx, wy) end
        end
    end
    return nil
end

function Art.Player(id, wx, wy)
    local floors, api = Art.Floors(id), C_Map
    if floors and ns.art[id].atlas then
        if not wx then return nil end
        return NamedFloor(floors, wx, wy)
    end
    if not (floors and api and api.GetBestMapForUnit) then return nil end
    local ok, ui = pcall(api.GetBestMapForUnit, "player")
    ui = ok and Number(ui) or nil
    if not ui then return nil end
    for f, floor in ipairs(floors) do
        if floor.ui == ui then
            local x, y
            if api.GetPlayerMapPosition then
                local ok2, pos = pcall(api.GetPlayerMapPosition, ui, "player")
                if ok2 and type(pos) == "table" then
                    x, y = pos.x, pos.y
                    if (x == nil or y == nil) and pos.GetXY then x, y = pos:GetXY() end
                    x, y = Number(x), Number(y)
                end
            end
            if not x and wx then x, y = MapPos(id, ui, wx, wy) end
            if not x then return nil end
            local drawn = Art.Floor(id, f) or floor
            return f, x * drawn.w, y * drawn.h
        end
    end
    return nil
end

function Art.Pins(id, f)
    local floor, drawn = Art.Floors(id) and Art.Floors(id)[f], Art.Floor(id, f)
    local out = {}
    if not (floor and drawn) then return out end
    for _, pin in ipairs(Kept(id, f, floor)) do
        out[#out + 1] = { pin[1], pin[2] * drawn.w, pin[3] * drawn.h }
    end
    return out
end

local wings = {}
function Art.Wings(id)
    if wings[id] ~= nil then return wings[id] or nil end
    local svc, out = Sendit.Service("dungeons"), nil
    for f in ipairs(Art.Floors(id) or {}) do
        for _, p in ipairs(Art.Pins(id, f)) do
            local info = svc and svc.Boss and svc.Boss(p[1])
            if info and info.id then
                out = out or {}
                out[info.id] = true
            end
        end
    end
    wings[id] = out or false
    return out
end

function Art.FromTiles(map, mx, my)
    local t = map.w2p
    local det = t[1] * t[5] - t[2] * t[4]
    if det == 0 then return nil end
    return ((mx - t[3]) * t[5] - t[2] * (my - t[6])) / det, (t[1] * (my - t[6]) - (mx - t[3]) * t[4]) / det
end

local function Has(list, value)
    for _, v in ipairs(list or {}) do if v == value then return true end end
    return false
end

-- the smallest room under the spot (a big hall spans several floors; its middle may lie on none of them)
function Art.Height(map, x, y, level)
    local z, bestArea
    for _, g in ipairs(map.groups) do
        local box = g.box
        if box and g.z and x >= box[1] and x <= box[1] + box[3] and y >= box[2] and y <= box[2] + box[4]
            and (not level or Has(g.levels, level)) and (not bestArea or box[3] * box[4] < bestArea) then
            z, bestArea = (g.z[1] + g.z[2]) / 2, box[3] * box[4]
        end
    end
    return z
end

-- a room-map spot by the boxes (and Dire Maul's rooms): Locate at its height, else its room's
local function ByBox(id, map, x, y, level, z, wx, wy)
    z = z or Art.Height(map, x, y, level)
    local floors, room = Art.Floors(id), nil
    if floors and #floors > 1 and not floors[1].groups then  -- floors by room (Dire Maul): the room holding the spot
        local index = ns.Rooms.Index(map)
        room = index and ns.Rooms.At(index, x, y, z)
    end
    return Art.Locate(id, wx, wy, z, room)
end

function Art.FromRooms(id, x, y, level, z)
    local map = ns.maps[id]
    if not map then return nil end
    local wx, wy = Art.FromTiles(map, x, y)
    if not wx then return nil end
    if map.cave then
        local ax, ay = Art.At(id, level, wx, wy)
        if ax then return level, ax, ay end
        return nil
    end
    local g = z and ns.Route.Decoded(id)
    if g and g.art then
        local f = Art.LayerFloor(id, g, ns.Route.Under(g, x, y, z))
        if f then return f, Art.Place(id, f, wx, wy) end
        if f == false then return nil end
    end
    return ByBox(id, map, x, y, level, z, wx, wy)
end

function Art.NodeFloors(id, g)
    local floors, map = Art.Floors(id), ns.maps[id]
    if not (floors and #floors > 1 and map and not map.cave and not ns.art[id].atlas) then return nil end
    local known = {}
    return function(n)
        local f = known[n]
        if f == nil then
            f = Art.LayerFloor(id, g, n)
            if f == nil then
                local x, y = ns.Route.Centre(g, n)
                local wx, wy = Art.FromTiles(map, x, y)
                f = wx and ByBox(id, map, x, y, g.level[n], g.z[n], wx, wy)
            end
            known[n] = f or 0
            f = known[n]
        end
        return f
    end
end

function Art.Turn(id, f)
    local floor = Art.Floors(id) and Art.Floors(id)[f]
    local t = floor and floor.frame
    if not t then return 0, 1 end
    local nx, ny = t[1] * floor.w, t[4] * floor.h  -- world north on the art (x right, y down)
    local wx, wy = t[2] * floor.w, t[5] * floor.h  -- world west
    return math.atan2(-nx, -ny), (nx * wy - ny * wx < 0) and 1 or -1
end

function Art.PlaceAny(id, art, level, p)
    if not art then return p[2], p[3], (level or 0) == 0 or p[1] == level end
    local f, x, y = Art.FromRooms(id, p[2], p[3], p[1], p[4])
    if f == level then return x, y, true end
    local map = ns.maps[id]
    if not map then return nil end
    local wx, wy = Art.FromTiles(map, p[2], p[3])
    if not wx then return nil end
    local ax, ay = Art.At(id, level, wx, wy)
    return ax, ay, false
end

-- ArtCanvas: one floor's art as a canvas the View can zoom and move (same calls as Canvas)
local Methods = {}

-- a texture a cave from the minimap turned and layered before: straight again
local function Straight(tex)
    tex:SetRotation(0)
    tex:SetDrawLayer("ARTWORK", 0)
end

function Methods:Build(floor)
    self.map = { w = floor.w, h = floor.h }
    self:SetSize(floor.w, floor.h)
    if floor.file then  -- one picture, the map in its top left part
        local tex = self.tiles[1] or self:CreateTexture(nil, "ARTWORK")
        self.tiles[1] = tex
        Straight(tex)
        tex:ClearAllPoints()
        tex:SetAllPoints(self)
        tex:SetTexture(floor.file)
        local crop = type(floor.crop) == "table" and floor.crop or { 1, floor.crop or 1 }  -- a number: the height part
        tex:SetTexCoord(0, crop[1], 0, crop[2])
        tex:Show()
        for i = 2, #self.tiles do self.tiles[i]:Hide() end
        return
    end
    if floor.pieces then  -- a cave from the minimap: turned squares, the picture in each one's bottom left
        local n = #floor.pieces
        for i, p in ipairs(floor.pieces) do
            local tex = self.tiles[i] or self:CreateTexture(nil, "ARTWORK")
            self.tiles[i] = tex
            tex:SetDrawLayer("ARTWORK", math.min(7, math.floor((i - 1) * 16 / n) - 8))  -- the lowest first
            tex:ClearAllPoints()
            tex:SetPoint("CENTER", self, "TOPLEFT", p[2], -p[3])
            tex:SetSize(p[4], p[4])
            tex:SetTexture(p[1], "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
            tex:SetTexCoord(0, p[6], p[7], 1)
            tex:SetRotation(p[5])
            tex:Show()
        end
        for i = n + 1, #self.tiles do self.tiles[i]:Hide() end
        return
    end
    for i, file in ipairs(floor.tiles) do
        local tex = self.tiles[i] or self:CreateTexture(nil, "ARTWORK")
        self.tiles[i] = tex
        local col, row = (i - 1) % floor.cols, math.floor((i - 1) / floor.cols)
        Straight(tex)
        tex:ClearAllPoints()
        tex:SetPoint("TOPLEFT", self, "TOPLEFT", col * floor.tw, -row * floor.th)
        tex:SetSize(floor.tw, floor.th)
        tex:SetTexCoord(0, 1, 0, 1)
        tex:SetTexture(tonumber(file))
        tex:SetShown(file ~= "0" and file ~= 0)
    end
    for i = #floor.tiles + 1, #self.tiles do self.tiles[i]:Hide() end
end

function Methods:SetZoom() end

function Art.CreateCanvas(parent)
    local canvas = CreateFrame("Frame", nil, parent)
    canvas.tiles = {}
    for name, fn in pairs(Methods) do canvas[name] = fn end
    return canvas
end
