--[[
  Nav: the goal the player set (shift-click on a boss or a spot of a room map) and the way to it. The
  search over the instance (Route) runs a slice per frame; the way starts at the player inside that
  instance (their height picks the floor where floors lie above each other), else at the nearest entrance.
  Reaching the goal ends it; there is one goal at a time.
  Nav.Set(id, level, x, y[, npc, z]) (z: the goal's world height) / Nav.ToBoss(id, npc) / Nav.ToExit(id) -> found:
  the entrance the shortest walk from the player (a cave's exit; that walk searched a slice per frame too, the goal set once it is known) /
  Nav.Clear()
  Nav.ToggleExit(id) the way to the nearest exit, or off when it is the way shown
  Nav.SetOnMap(id, art, level, x, y[, prefer]) a spot of a view's canvas (art: a cave's drawn floor) as the goal / Nav.Goal() -> { id, level, x, y, npc } | nil
  Nav.Way(id) -> { { level, x, y }, ... }, yards | nil  (nil: no goal there, or still searching)
  Nav.LevelAt(id, x, y, prefer) -> the level whose floor holds a spot (prefer first)
  Nav.OnChange(fn)  after the goal or the way changed
]]
local _, ns = ...
local Nav = {}
ns.Nav = Nav

local SLICE = 4000  -- search steps per frame
local REACH = 10    -- map pixels (five yards): the goal is reached
local REWALK = 4    -- map pixels (two yards) the player moves before the way is drawn again from there

local goal, search, way, length, from
local choosing  -- the exit being chosen: { id, grid, around (the search from the player), exits }
local here  -- the player's last spot: { id, level, x, y, wz }, kept with or without a goal
local listeners = {}

local function Changed() for _, fn in ipairs(listeners) do fn() end end

local driver = CreateFrame("Frame")
driver:Hide()

-- the way from the player's last fix, else from the entrance with the shortest way
local function Walk()
    way, length = nil, nil
    if not (search and search.done) then return end
    if from then way, length = ns.Route.Way(search, from[1], from[2], from[3], from[4]) end
    if way then return end
    for _, p in ipairs(ns.Entrances.Of(goal.id)) do
        local w, l = ns.Route.Way(search, math.max(1, p[1]), p[2], p[3], p[4])
        if w and (not length or l < length) then way, length = w, l end
    end
end

driver:SetScript("OnUpdate", function(self)
    if not search or search:Run(SLICE) then
        self:Hide()
        Walk()
        Changed()
    end
end)

function Nav.Set(id, level, x, y, npc, z)
    if not ns.maps[id] then return end
    goal = { id = id, level = level, x = x, y = y, npc = npc, z = z }
    if here and here.id == id then from = { here.level, here.x, here.y, here.wz } end
    search = ns.Route.Search(ns.Route.Grid(id), level, x, y, z)
    way, length = nil, nil
    driver:SetShown(search ~= nil)
    if not search then goal = nil end
    Changed()
end

function Nav.ToBoss(id, npc)
    for _, b in ipairs(ns.Spots.Of(id, "boss")) do
        if b.npc == npc then
            return Nav.Set(id, (b.levels and b.levels[1]) or Nav.LevelAt(id, b.x, b.y), b.x, b.y, npc, b.z)
        end
    end
end

-- the walk from the player to each exit: one search from the player's spot (a cave is small enough to search at once)
local function Choose(id, exits, grid, around)
    local best, bestD = exits[1], nil
    for _, p in ipairs(around and exits or {}) do
        local n = ns.Route.Near(grid, p[4] and 0 or math.max(1, p[1]), p[2], p[3], p[4], around.dist)
        local d = n and around.dist[n]
        if d and (not bestD or d < bestD) then best, bestD = p, d end
    end
    Nav.Set(id, math.max(1, best[1]), best[2], best[3], nil, best[4])
    if goal then goal.exit = true end
end

local chooser = CreateFrame("Frame")
chooser:Hide()
chooser:SetScript("OnUpdate", function(self)
    local c = choosing
    if not c then return self:Hide() end
    if not c.around:Run(SLICE) then return end
    choosing = nil
    self:Hide()
    Choose(c.id, c.exits, c.grid, c.around)
end)

function Nav.ToExit(id)
    local exits = ns.Entrances.Of(id)
    if not exits[1] then return false end
    local grid = here and here.id == id and ns.Route.Grid(id)
    local around = grid and ns.Route.Search(grid, here.level, here.x, here.y, here.wz)
    if not around then
        Choose(id, exits)
        return true
    end
    choosing = { id = id, grid = grid, around = around, exits = exits }
    chooser:Show()
    return true
end

function Nav.ToggleExit(id)
    if (goal and goal.id == id and goal.exit) or (choosing and choosing.id == id) then return Nav.Clear() end
    return Nav.ToExit(id)
end

function Nav.SetOnMap(id, art, level, x, y, prefer)
    local map = ns.maps[id]
    if not map then return end
    if art then
        if not map.cave then return end
        local wx, wy = ns.Art.WorldAt(id, level, x, y)
        if not wx then return end
        local a = map.w2p
        x, y = a[1] * wx + a[2] * wy + a[3], a[4] * wx + a[5] * wy + a[6]
    end
    Nav.Set(id, Nav.LevelAt(id, x, y, prefer), x, y)
end

function Nav.Clear()
    goal, search, way, length, from, choosing = nil, nil, nil, nil, nil, nil
    driver:Hide()
    Changed()
end

function Nav.Goal() return goal end

function Nav.Way(id)
    if not goal or goal.id ~= id or not way then return nil end
    return way, length
end

function Nav.LevelAt(id, x, y, prefer)
    local grid = ns.Route.Grid(id)
    if not grid then return 1 end
    if prefer and prefer > 0 and ns.Route.Near(grid, prefer, x, y) then return prefer end
    local n = ns.Route.Near(grid, 0, x, y)
    return n and grid.level[n] or 1
end

function Nav.OnChange(fn) listeners[#listeners + 1] = fn end

-- the player moved: the way from there, or the goal reached
ns.Tracker.On(function(s, id)
    if not s or s.outside or not s.x then return end
    local level = s.walkLevel or s.level or Nav.LevelAt(id, s.x, s.y)  -- a cave: the floor walked on, not the one shown
    here = { id = id, level = level, x = s.x, y = s.y, wz = s.wz }
    if not goal or goal.id ~= id then return end
    if level == goal.level and (s.x - goal.x) ^ 2 + (s.y - goal.y) ^ 2 <= REACH * REACH then return Nav.Clear() end
    if from and from[1] == level and math.abs(from[2] - s.x) + math.abs(from[3] - s.y) < REWALK then return end
    from = { level, s.x, s.y, s.wz }
    if search and search.done then
        Walk()
        Changed()
    end
end)

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_ENTERING_WORLD")  -- a new place: the way starts at the entrance until a fix
events:SetScript("OnEvent", function()
    from, here = nil, nil
    if not goal then ns.Route.Release() end  -- no way kept: the last map's decoded floors go
    if search and search.done then
        Walk()
        Changed()
    end
end)
