--[[
  CaveQuests: this character's quests inside a cave - the "quests" service's places (Points: one to take at its
  giver, one in the log at its first objective, one done at its turn-in) that fall in the cave's floor boxes, in
  world yards. A place's map is a zone map: the cave's box corners go through the client's world -> map transform
  (Art.ZonePos) onto it, a place between them comes back by the same proportion (zone maps are north up). A cave
  with walk data keeps only places within NEAR yards of its walkable floor (the box also holds the slopes outside),
  their floor the one of the nearest walk cell (nil when floors lie above each other there: every floor); else the
  floor whose ground alone holds it (Caves.FloorAt). Profile caveQuests = false: none. Read again after the quest
  log or the level changed, then OnChange tells once things settled.
  CaveQuests.Of(id) -> { { id, name, state, wx, wy, floor | nil }, ... } (empty: not a cave, no service, off);
  CaveQuests.OnChange(fn)
]]
local _, ns = ...
local CaveQuests = {}
ns.CaveQuests = CaveQuests

local SETTLE = 1  -- seconds after the last quest event
local NEAR = 8    -- yards from the cave's walkable floor

local cache, listeners, pending = {}, {}, false

-- the cave's world box: { x0, y0, x1, y1 } over all its floors' boxes
local function Box(id)
    local x0, y0, x1, y1
    for _, floor in ipairs(ns.Art.Floors(id) or {}) do
        for _, r in ipairs(floor.regions or {}) do
            x0, y0 = math.min(x0 or r[5], r[5]), math.min(y0 or r[6], r[6])
            x1, y1 = math.max(x1 or r[8], r[8]), math.max(y1 or r[9], r[9])
        end
    end
    return x0 and { x0, y0, x1, y1 }
end

-- zone map -> world inside the box, per zone map (false: the box does not lie on it)
local function Projector(continent, box, ui)
    local ax, ay = ns.Art.ZonePos(continent, ui, box[1], box[2])
    local bx, by = ns.Art.ZonePos(continent, ui, box[3], box[4])
    if not (ax and bx) or ax == bx or ay == by then return false end
    return function(x, y)
        local u, v = (x - ax) / (bx - ax), (y - ay) / (by - ay)  -- map x runs along world y, map y along world x
        if u < 0 or u > 1 or v < 0 or v > 1 then return nil end
        return box[1] + v * (box[3] - box[1]), box[2] + u * (box[4] - box[2])
    end
end

-- inside the cave: walkable floor within NEAR yards -> true, the floor there | nil; false: outside
local function Inside(id, wx, wy)
    local map = ns.maps[id]
    local g = map and ns.walk and ns.walk[id] and ns.Route.Grid(id)
    if not g then return true, ns.Caves.FloorAt(id, wx, wy) end
    local a = map.w2p
    local px, py = a[1] * wx + a[2] * wy + a[3], a[4] * wx + a[5] * wy + a[6]
    local c, r = math.floor((px - g.x0) / g.cell), math.floor((py - g.y0) / g.cell)
    for ring = 0, math.ceil(NEAR * g.yards / g.cell) do
        local floor, found
        for dr = -ring, ring do
            for dc = -ring, ring do
                local cc, rr = c + dc, r + dr
                local first = math.max(math.abs(dr), math.abs(dc)) == ring and cc >= 0 and rr >= 0 and cc < g.cols
                    and rr < g.rows and g.first[rr * g.cols + cc]
                for n = first or 1, first and first + g.count[rr * g.cols + cc] - 1 or 0 do
                    if not found then floor, found = g.level[n], true elseif floor ~= g.level[n] then floor = nil end
                end
            end
        end
        if found then return true, floor end
    end
    return false
end

function CaveQuests.Of(id)
    if ns.module.profile and ns.module.profile.caveQuests == false then return {} end
    if cache[id] then return cache[id] end
    local out = {}
    local svc = Sendit.Service("quests")
    local art = ns.Caves.Is(id) and ns.art[id]
    local box = art and Box(id)
    if svc and svc.Points and box then
        local projectors = {}
        for _, p in ipairs(svc.Points()) do
            local project = projectors[p.ui]
            if project == nil then
                project = Projector(art.cave.continent, box, p.ui)
                projectors[p.ui] = project
            end
            local wx, wy
            if project then wx, wy = project(p.x, p.y) end
            local inside, floor
            if wx then inside, floor = Inside(id, wx, wy) end
            if inside then
                out[#out + 1] = { id = p.id, name = p.name, state = p.state, wx = wx, wy = wy, floor = floor }
            end
        end
    end
    cache[id] = out
    return out
end

function CaveQuests.OnChange(fn) listeners[#listeners + 1] = fn end

local events = CreateFrame("Frame")
for _, e in ipairs({ "QUEST_ACCEPTED", "QUEST_TURNED_IN", "QUEST_REMOVED", "QUEST_LOG_UPDATE", "PLAYER_LEVEL_UP" }) do
    events:RegisterEvent(e)
end
events:SetScript("OnEvent", function()
    cache = {}
    if pending then return end
    pending = true
    C_Timer.After(SETTLE, function()
        pending = false
        for _, fn in ipairs(listeners) do fn() end
    end)
end)
