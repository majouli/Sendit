--[[
  Floors: the Navigator's walk floors for the 3D map part (Sendit_Maps_3D, load on demand) as service "mapsFloors" -
  the same grid, step rules, rooms, boss spots and ways, so what the 3D view shows is what the route does. Nothing here
  runs until the part asks; /maps 3d loads the part (never in combat) and opens it.
  Grid(id) -> grid | nil (Route.Grid, decoded at once; walk floors only);  Moves(grid, layer, fn) (Route.Moves);
  Under(grid, x, y[, z]) / Near(grid, level, x, y[, z]) -> layer | nil;  Centre(grid, layer) -> x, y (map px)
  Room(id, grid, layer) -> room, group id | 0: the layer's room - its index in the map's groups (the walk data's group
    field; 0 = none) and that group's id (the world model's group index: the 3D map's room key)
  Walled(grid, layer, dc, dr) -> a wall blocks the step to the neighbour cell (dc, dr) (Route.Walled)
  RoomName(id, room) -> the room's subzone text in the suite language | nil (Data/AreaNames.lua)
  ToMap(id, wx, wy) -> px, py;  ToWorld(id, px, py) -> wx, wy (the map's w2p and back)
  Spots(id) -> Spots.Of(id, "boss");  Entry(id) -> level, px, py, z | nil (the first known way in)
  Search(grid, level, x, y[, z]) -> search | nil;  Run(search[, budget]) -> done;  Yards(search, layer) -> yards | nil
  Way(search, level, x, y[, z][, layer]) -> Route.Way's points | nil
  Floors.Open3D([run]) (/maps 3d; /maps 3d run: with a recorded run of the dev part Sendit_Maps_3D_Runs when installed)
]]
local _, ns = ...
local Floors = {}
ns.Floors = Floors

local UP = 2.2  -- yards: a room prediction's reach in height (walk_rooms, as Route's step up)
local PART, RUNS = "Sendit_Maps_3D", "Sendit_Maps_3D_Runs"
local B64 = {}
for i, ch in ipairs({ ("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"):byte(1, -1) }) do B64[ch] = i - 1 end

-- the walk data's group field, per layer in data order: "~" + k = the next k + 1 layers take their prediction (the
-- layer nearest in height within UP in the cell above, else to the left), else 2 chars = the index
local function Decode(g, field)
    local cols, z, at, first, count = g.cols, g.z, g.at, g.first, g.count
    local function Predict(n)
        local idx = at[n]
        for k = 1, 2 do
            local nb = k == 1 and idx - cols or idx - 1
            local ok = k == 1 and idx >= cols or (k == 2 and idx % cols > 0)
            local f = ok and first[nb]
            if f then
                local best, gap
                for o = f, f + count[nb] - 1 do
                    local d = math.abs(z[o] - z[n])
                    if not gap or d < gap then best, gap = o, d end
                end
                if gap <= UP then return best end
            end
        end
    end
    local out, i, n, byte = {}, 1, 0, string.byte
    while i <= #field do
        if byte(field, i) == 126 then
            for _ = 1, B64[byte(field, i + 1)] + 1 do
                n = n + 1
                local p = Predict(n)
                out[n] = p and out[p] or 0
            end
        else
            n = n + 1
            out[n] = B64[byte(field, i)] * 64 + B64[byte(field, i + 1)]
        end
        i = i + 2
    end
    return #out == #z and out or nil
end

local function Room(id, g, layer)
    if not (g and layer) then return 0 end
    if g.rooms == nil then
        local w = ns.Walks.Of(id)
        g.rooms = type(w and w.group) == "string" and Decode(g, w.group) or false
    end
    local r = g.rooms and g.rooms[layer] or 0
    local group = r > 0 and ns.maps[id] and ns.maps[id].groups and ns.maps[id].groups[r]
    return r, group and group.id or nil
end

local LANG = { enUS = 1, deDE = 2, frFR = 3, esES = 4, ruRU = 5 }
local function RoomName(id, room)
    local a = ns.areaNames and ns.areaNames[id]
    if not (a and room and room > 0) then return nil end
    local k = B64[string.byte(a.groups, room) or 0]
    local names = k and k > 0 and a.names[k]
    return names and (names[LANG[Sendit.Locale.Code()] or 1] or names[1]) or nil
end

local function ToMap(id, wx, wy)
    local t = ns.maps[id] and ns.maps[id].w2p
    if not t then return nil end
    return t[1] * wx + t[2] * wy + t[3], t[4] * wx + t[5] * wy + t[6]
end

local function ToWorld(id, px, py)
    local t = ns.maps[id] and ns.maps[id].w2p
    if not t then return nil end
    local det = t[1] * t[5] - t[2] * t[4]
    px, py = px - t[3], py - t[6]
    return (t[5] * px - t[2] * py) / det, (t[1] * py - t[4] * px) / det
end

local function Entry(id)
    local e = ns.Entrances.Of(id)[1]
    if e then return e[1], e[2], e[3], e[4] end
end

local function Grid(id)
    local g = ns.Route.Grid(id)
    return g and not g.outline and g or nil
end

Sendit.Provide("mapsFloors", {
    Grid = Grid,
    Moves = ns.Route.Moves,
    Walled = ns.Route.Walled,
    Under = ns.Route.Under,
    Near = ns.Route.Near,
    Centre = ns.Route.Centre,
    Room = Room,
    RoomName = RoomName,
    ToMap = ToMap,
    ToWorld = ToWorld,
    Spots = function(id) return ns.Spots.Of(id, "boss") end,
    Entry = Entry,
    Search = ns.Route.Search,
    Run = function(search, budget) return search:Run(budget) end,
    Yards = ns.Route.Yards,
    Way = ns.Route.Way,
})

-- the instance the player is in when the part has it, else the map the window shows, else the part's first
function Floors.Open3D(run)
    if InCombatLockdown() then return end
    local api = C_AddOns
    if not Sendit.Service("maps3d") and api and api.LoadAddOn then pcall(api.LoadAddOn, PART) end
    if run and not Sendit.Service("maps3dRuns") and api and api.LoadAddOn then pcall(api.LoadAddOn, RUNS) end
    local svc = Sendit.Service("maps3d")
    if not svc then return end
    local here = select(8, GetInstanceInfo())
    local id = svc.Has(here) and here or (svc.Has(ns.module.db and ns.module.db.last) and ns.module.db.last) or nil
    svc.Open(id, run)
end
