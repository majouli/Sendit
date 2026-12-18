--[[
  CaveTargets: where the player can go inside a cave - its dungeon entrances (map.doors, profile caveDoors), its
  exits (Entrances) and the player's quests there (CaveQuests, profile caveQuests), each on its floor in the cave's
  room-map pixels, for the window's cave list (CavePanel) and the compact map's targets knob (Overlay).
  CaveTargets.Of(id) -> { { kind = "door" | "exit" | "quest", name, level, x, y, target (door: instance map ID),
    quest, state (quest) }, ... } in that order (empty: no cave with rooms)
  CaveTargets.Go(id, t) the way there (Nav);  CaveTargets.IsGoal(id, t) -> the way leads there
  CaveTargets.Door(id, level, x, y) the way to a door - a cave without walk (an open ruin): the straight line on the map
  and Blizzard's waypoint there (on the player's map, else its parent's);  CaveTargets.DoorName(id, d) -> a door's name: its wing where the instance has wings (WorldDoors)
]]
local _, ns = ...
local L = ns.L
local CaveTargets = {}
ns.CaveTargets = CaveTargets

function CaveTargets.Of(id)
    local map, out = ns.maps[id], {}
    if not (map and ns.Caves.Is(id)) then return out end
    local profile = ns.module.profile or {}
    if profile.caveDoors ~= false then
        for _, d in ipairs(map.doors or {}) do
            out[#out + 1] = { kind = "door", name = CaveTargets.DoorName(id, d), level = d[2], x = d[3], y = d[4],
                target = d[1] }
        end
    end
    for _, p in ipairs(ns.Entrances.Of(id)) do
        out[#out + 1] = { kind = "exit", name = L.exit, level = math.max(1, p[1]), x = p[2], y = p[3] }
    end
    local a = map.w2p
    for _, q in ipairs(ns.CaveQuests.Of(id)) do
        local x, y = a[1] * q.wx + a[2] * q.wy + a[3], a[4] * q.wx + a[5] * q.wy + a[6]
        out[#out + 1] = { kind = "quest", name = q.name, level = q.floor or ns.Nav.LevelAt(id, x, y), x = x, y = y,
            quest = q.id, state = q.state }
    end
    return out
end

-- a door's world spot from the cave's map pixels
local function World(id, x, y)
    local map = ns.maps[id]
    if map and map.w2p then return ns.Art.FromTiles(map, x, y) end
end

function CaveTargets.DoorName(id, d)
    local wx, wy = World(id, d[3], d[4])
    local near = wx and ns.WorldDoors.Near(d[1], wx, wy)
    return near and ns.WorldDoors.Name(near) or ns.Catalog.Name(d[1])
end

function CaveTargets.Door(id, level, x, y)
    ns.Nav.Set(id, level, x, y)  -- without walk: the straight line on the map
    if ns.walk and ns.walk[id] then return end
    local wx, wy = World(id, x, y)
    local cave = ns.art[id] and ns.art[id].cave
    local ui = Sendit.Safe.Plain(Sendit.Safe.Call(C_Map.GetBestMapForUnit, "player"), "number")
    for _ = 1, 3 do  -- the player's map, else its parents (a ruin's own small map may not take the spot)
        if not (wx and ui and cave) then return end
        local zx, zy = ns.Art.ZonePos(cave.continent, ui, wx, wy)
        if zx and zx >= 0 and zx <= 1 and zy >= 0 and zy <= 1 then return ns.WorldDoors.Waypoint(ui, zx, zy) end
        local info = Sendit.Safe.Call(C_Map.GetMapInfo, ui)
        ui = info and Sendit.Safe.Plain(info.parentMapID, "number")
    end
end

function CaveTargets.Go(id, t)
    if t.kind == "door" then return CaveTargets.Door(id, t.level, t.x, t.y) end
    ns.Nav.Set(id, t.level, t.x, t.y)
end

function CaveTargets.IsGoal(id, t)
    local goal = ns.Nav.Goal()
    return goal ~= nil and goal.id == id and goal.x == t.x and goal.y == t.y
end
