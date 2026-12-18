--[[
  Caves: Blizzard's drawn maps of open-world caves and dungeon fore-areas (Data/Caves.lua) as drawn maps of
  their own - ns.art[-(first floor's map ID)] - so the window and the compact map show them like an instance's
  drawn map; every other cave as the minimap draws it inside (Data/CaveMinimap.lua: one floor of turned
  pictures, ns.art[-(100000 + its place)]); most drawn caves also have their rooms (Data/CaveRooms.lua:
  ns.maps[id] with cave = true, a floor a level) for the Rooms and Drawn looks. A minimap cave with walk data
  (Data/CaveMinimapWalk.lua) gets a room map too, ns.maps[id] with minimap = true: its exits (portals, from
  Data/CaveMinimap.lua), its dungeon entrances (doors) and the way there; its minimap pictures stay its only
  look. An open ruin (Data/CaveMinimap.lua outdoor = true: Dire Maul's) is drawn from the terrain's minimap pictures,
  is here outdoors too, and its doors have no walk. Never in the instance list, no
  locator (the client gives the position outside instances), no bosses, kills or run panel. The player is in a
  cave while indoors (an open ruin: also outdoors) inside one of its floor boxes on its continent. The client says nothing about a cave's floor
  (no height, the zone's map): a cave with walk data follows the path walked (Footing), else where only one floor
  has ground (Data/CaveFloors.lua) that floor is picked once the player reaches it and where floors lie above each
  other the last one stays; a floor the player picks by hand stays until the ground says another (Caves.Ground), or
  walking on RETURN s after picking it brings the floor walked on back. The arrow goes onto the floor picked.
  Profile caves = false: no cave is ever here.
  Caves.Is(id) / Caves.Here() -> cave id | nil (the smallest box) / Caves.Name(id) (the sub zone seen there,
    else Blizzard's English name, else "Cave")
  Caves.Pick(id, floor) (by hand) / Caves.Picked(id) -> floor;  Caves.FloorAt(id, wx, wy) -> the one floor with ground
  there | nil;  Caves.Ground(id, floor) the floor under the player (picked when it changed);
  Caves.OnChange(fn(id | nil))  the player entered / left one
]]
local _, ns = ...
local Caves = {}
ns.Caves = Caves

local CHECK = 1  -- seconds between checks of where the player is
local RETURN = 3  -- seconds after a floor picked by hand before walking on brings back the floor walked on
local names, listeners = {}, {}
local current, found  -- the cave the player is in; the floor its ground said last
local handAt  -- when a floor was picked by hand

local PX = 2       -- map pixels a yard on a cave drawn from the minimap
local CELL = 2     -- yards: Data/CaveFloors.lua's cells
local MINIMAP = 100000  -- the minimap caves' ids: -(MINIMAP + their place in Data/CaveMinimap.lua)

ns.art = ns.art or {}
for _, cave in ipairs(ns.caves or {}) do
    ns.art[-cave.floors[1].ui] = { floors = cave.floors, cave = cave, pick = 1 }
end

-- a cave Blizzard drew no map of: one floor of its minimap pictures, each a square turned about its centre
local function MinimapFloor(c)
    local x0, y0, x1, y1, p = c[2], c[3], c[4], c[5], c[6]
    local pieces = {}
    for j = 1, #p, 7 do
        pieces[#pieces + 1] = { p[j], (y1 - p[j + 2]) * PX, (x1 - p[j + 1]) * PX, p[j + 3] * PX, p[j + 4], p[j + 5], p[j + 6] }
    end
    return { w = (y1 - y0) * PX, h = (x1 - x0) * PX, pieces = pieces,
        regions = { { 0, 0, 1, 1, x0, y0, -10000, x1, y1, 1000000 } } }
end

-- its room map for the exits and the way there (Entrances, Nav, Route): the floor's box its one room, the
-- floor's pixels; minimap = no Rooms look (Catalog.Look)
local function MinimapMap(c, floor)
    local portals = {}
    for j = 1, #c[7], 2 do portals[#portals + 1] = { 1, c[7][j], c[7][j + 1] } end
    local doors = {}
    for j = 1, #(c[8] or {}), 3 do doors[#doors + 1] = { c[8][j], 1, c[8][j + 1], c[8][j + 2] } end
    return { w = floor.w, h = floor.h, q = 1, w2p = { 0, -PX, c[5] * PX, -PX, 0, c[4] * PX },
        levels = { { 0.37, 0.64, 0.83 } }, groups = { { id = 0, box = { 0, 0, floor.w, floor.h }, levels = { 1 }, tiles = {} } },
        portals = portals, doors = #doors > 0 and doors or nil, cave = true, minimap = true }
end

for i, c in ipairs(ns.caveMinimap or {}) do
    local floor = MinimapFloor(c)
    ns.art[-(MINIMAP + i)] = { floors = { floor }, cave = { continent = c[1], floors = { floor }, outdoor = c.outdoor }, pick = 1 }
    if c[7] then ns.maps[-(MINIMAP + i)] = MinimapMap(c, floor) end
    if c.outdoor then ns.outdoorCaves = true end
end

local Plain = Sendit.Safe.IsPlain

function Caves.Is(id) return type(id) == "number" and id < 0 and ns.art[id] ~= nil and ns.art[id].cave ~= nil end

-- the cave the player is in (the smallest box), and where
local function Locate()
    if ns.module.profile and ns.module.profile.caves == false then return nil end
    if IsInInstance() then return nil end
    local indoors = IsIndoors and IsIndoors()
    if not (indoors or ns.outdoorCaves) then return nil end
    local wx, wy, _, map = Sendit.Safe.Call(UnitPosition, "player")
    if not (Plain(wx) and Plain(wy) and Plain(map)) then return nil end
    local best, bestArea
    for id, art in pairs(ns.art) do
        local cave = art.cave
        if cave and cave.continent == map and (indoors or cave.outdoor) then
            for _, floor in ipairs(cave.floors) do
                for _, r in ipairs(floor.regions) do
                    if wx >= r[5] and wx <= r[8] and wy >= r[6] and wy <= r[9] then
                        local area = (r[8] - r[5]) * (r[9] - r[6])
                        if not bestArea or area < bestArea then best, bestArea = id, area end
                    end
                end
            end
        end
    end
    return best, wx, wy
end

function Caves.Here() return (Locate()) end

-- a cell of Data/CaveFloors.lua: "1".."9" one floor, "+" floors above each other, "." no ground; nil: off the grid
local function Cell(g, row, col)
    if row < 0 or col < 0 or row >= g.rows or col >= g.cols then return nil end
    local at = row * g.cols + col + 1
    return g.data:sub(at, at)
end

-- the cell's own floor; a cell without ground (an edge) takes its neighbours' when they agree
function Caves.FloorAt(id, wx, wy)
    local g = ns.caveFloors and ns.caveFloors[id]
    if not g then return nil end
    local row, col = math.floor((wx - g.x0) / CELL), math.floor((wy - g.y0) / CELL)
    local own = Cell(g, row, col)
    if own ~= "." then return own and tonumber(own) end
    local agreed
    for dr = -1, 1 do
        for dc = -1, 1 do
            local f = tonumber(Cell(g, row + dr, col + dc) or "")
            if f then
                if agreed and agreed ~= f then return nil end
                agreed = f
            end
        end
    end
    return agreed
end

function Caves.Name(id)
    local art = ns.art[id]
    return names[id] or (art and art.cave and art.cave.name) or ns.L.cave
end

local function Set(id, floor)
    if Caves.Is(id) and ns.art[id].floors[floor] then ns.art[id].pick = floor end
end

function Caves.Pick(id, floor)
    Set(id, floor)
    handAt = GetTime()
end

function Caves.Picked(id) return Caves.Is(id) and ns.art[id].pick or nil end

function Caves.OnChange(fn) listeners[#listeners + 1] = fn end

function Caves.Ground(id, floor)
    if id ~= current then return end
    local back = handAt and GetTime() - handAt >= RETURN and Caves.Picked(id) ~= floor  -- heard while walking on
    if floor and (floor ~= found or back) then
        Set(id, floor)
        handAt = nil
    end
    found = floor or found
end

local function Check()
    local here, wx, wy = Locate()
    local entered = here ~= current
    if entered then current, found = here, nil end
    if here then
        if not ns.Footing.Tracks(here) then Caves.Ground(here, Caves.FloorAt(here, wx, wy)) end
        local ok, zone = pcall(GetSubZoneText)
        if ok and Plain(zone) and type(zone) == "string" and zone ~= "" then names[here] = zone end
    end
    if not entered then return end
    ns.Debug("cave", tostring(here))
    for _, fn in ipairs(listeners) do fn(here) end
end

C_Timer.NewTicker(CHECK, Check)
Sendit.OnSettingsChanged(Check)  -- switched off or on: at once
