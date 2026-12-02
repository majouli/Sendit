--[[
  CaveTargets: where the player can go inside a cave - its dungeon entrances (map.doors, profile caveDoors), its
  exits (Entrances) and the player's quests there (CaveQuests, profile caveQuests), each on its floor in the cave's
  room-map pixels, for the window's cave list (CavePanel) and the compact map's targets knob (Overlay).
  CaveTargets.Of(id) -> { { kind = "door" | "exit" | "quest", name, level, x, y, target (door: instance map ID),
    quest, state (quest) }, ... } in that order (empty: no cave with rooms)
  CaveTargets.Go(id, t) the way there (Nav);  CaveTargets.IsGoal(id, t) -> the way leads there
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
            out[#out + 1] = { kind = "door", name = ns.Catalog.Name(d[1]), level = d[2], x = d[3], y = d[4],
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

function CaveTargets.Go(id, t) ns.Nav.Set(id, t.level, t.x, t.y) end

function CaveTargets.IsGoal(id, t)
    local goal = ns.Nav.Goal()
    return goal ~= nil and goal.id == id and goal.x == t.x and goal.y == t.y
end
