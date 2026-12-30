--[[
  Nav: the goal the player set (shift-click on a boss or a spot of a room map) and the way to it. The
  search over the instance (Route) runs a slice per frame; the way starts at the player inside that
  instance (on the layer walked on, Footing, else their height picks the floor where floors lie above each other),
  else at the nearest entrance.
  Reaching the goal ends it; there is one goal at a time. While the search runs, a player standing at a boss sees the
  way measured beforehand from it (BossOrder.Walks), so a kill never leaves the map without a way for seconds.
  Nav.Set(id, level, x, y[, npc, z]) (z: the goal's world height) / Nav.ToBoss(id, npc[, suggested]) / Nav.ToExit(id) -> found:
  the entrance the shortest walk from the player (a cave's exit; that walk searched a slice per frame too, the goal set once it is known) /
  Nav.Clear()
  A suggested goal (Suggest: goal.suggested) is one nobody picked - the run's goal or the player's own replaces it;
  Nav.Take() makes it the player's own.
  Nav.ToggleExit(id) the way to the nearest exit, or off when it is the way shown
  Nav.SetOnMap(id, art, level, x, y[, prefer]) a spot of a view's canvas (art: a cave's drawn floor) as the goal / Nav.Goal() -> { id, level, x, y, npc, suggested } | nil
  Nav.Way(id) -> { { level, x, y }, ... }, yards | nil  (nil: no goal there, or still searching); a map without walk
  data (an open ruin) gets the straight line from the player
  Nav.LevelAt(id, x, y, prefer) -> the level whose floor holds a spot (prefer first);  Nav.Here() -> the player's
  last spot { id, level, x, y, wz } | nil
  Nav.OnChange(fn)  after the goal or the way changed
  A way that grows at once while the spot barely moved (a fix jumping across a wall) waits a moment (WayHold). A way
  ends at the goal: where the floors stop short of it, its last stretch goes straight there.
  Shut doors (Doors) stop the way; when no way goes round them it walks through them: Nav.Locked(id) -> { door, ... }
  the shut doors the way shown walks through (a key the bags lack, a boss alive). A kill or the bags changing plans
  the way again.
]]
local _, ns = ...
local Nav = {}
ns.Nav = Nav

local SLICE = 4000  -- search steps per frame
local AT_BOSS = 30  -- yards: standing this near a boss, the way measured beforehand from it shows until the search is done
local REACH = 10    -- map pixels (five yards): the goal is reached
local REWALK = 4    -- map pixels (two yards) the player moves before the way is drawn again from there

local goal, search, way, length, from, locked
local shownFrom, waiting  -- the fix the way shown starts at; a look again after a held way is due
local hold = ns.WayHold.New()
local choosing  -- the exit being chosen: { id, grid, around (the search from the player), exits }
local here  -- the player's last spot: { id, level, x, y, wz }, kept with or without a goal
local suggesting  -- Nav.Set from a suggestion (Nav.ToBoss)
local listeners = {}

local function Changed() for _, fn in ipairs(listeners) do fn() end end

-- which of an instance's doors are shut, as a key
local function Shut(id)
    local out = {}
    for i, d in ipairs(ns.Doors.Of(id)) do out[i] = ns.Doors.Shut(id, d) and "1" or "0" end
    return table.concat(out)
end

local driver = CreateFrame("Frame")
driver:Hide()

-- map pixels a yard on an instance's map
local function PxPerYard(id)
    local a = ns.maps[id].w2p
    return a and math.max(math.abs(a[1]), math.abs(a[2])) or 1
end

-- a way that ends on the floor nearest the goal but short of it (the goal off the walk data's floors: a gate, a ledge)
-- goes on straight to the goal; its end has the goal's height (a drawn map shows it on the goal's floor)
local function ToGoal()
    local last = way[#way]
    local gap = math.sqrt((goal.x - last[2]) ^ 2 + (goal.y - last[3]) ^ 2)
    if gap <= REACH then
        if goal.z then way[#way] = { last[1], last[2], last[3], goal.z } end  -- it ends on the goal's own floor
        return
    end
    way[#way + 1] = { goal.level, goal.x, goal.y, goal.z or last[4] }
    length = length + gap / PxPerYard(goal.id)
end

-- while the search runs: the player stands at a boss (a kill just moved the goal on) - the way measured beforehand from
-- that boss to the goal (BossOrder.Walks), from the player's spot; never past a shut door (those ways know none)
local function Measured(id)
    if not (goal.npc and from) or goal.shut:find("1", 1, true) then return end
    local w = ns.BossOrder.Walks(id)
    if not (w and w.ways) then return end
    local j
    for k, b in ipairs(w.bosses) do if b.npc == goal.npc then j = k end end
    if not j then return end
    local reach, best, gap = (AT_BOSS * PxPerYard(id)) ^ 2, nil, nil
    for i, b in ipairs(w.bosses) do
        local d = (b.x - from[2]) ^ 2 + (b.y - from[3]) ^ 2
        if i ~= j and w.ways[i] and w.ways[i][j] and w.pair[i][j] and d <= reach and (not gap or d < gap) then best, gap = i, d end
    end
    if not (best and gap) then return end
    local measured = w.ways[best][j]
    way = { { from[1], from[2], from[3], from[4] } }
    for k = 2, #measured do way[#way + 1] = measured[k] end
    length = w.pair[best][j] + math.sqrt(gap) / PxPerYard(id)
    goal.measured = true
    ToGoal()
end

-- the way from the player's last fix (none when no way joins it to the goal - never the entrance's instead), else
-- (no fix, outside) from the entrance with the shortest way; it ends at the goal itself
local function Walk()
    way, length, locked = nil, nil, nil
    if not (search and search.done) then return end
    local nodes
    if from then
        local layer, walked = ns.Footing.Layer(goal.id)  -- the layer walked on: never the far side of a wall (unless the
        -- located height lies on another floor stacked there: Route.Way)
        way, length, nodes = ns.Route.Way(search, from[1], from[2], from[3], from[4], walked == search.grid and layer or nil,
            from[5])
        if not way then ns.Trace("no way from the player", goal.id, from[1], from[2], from[3], from[4]) end
    else
        for _, p in ipairs(ns.Entrances.Of(goal.id)) do
            local w, l, n = ns.Route.Way(search, math.max(1, p[1]), p[2], p[3], p[4])
            if w and (not length or l < length) then way, length, nodes = w, l, n end
        end
    end
    if not way and search.blocked then  -- no way round the shut doors: search again through them
        search = ns.Route.Search(search.grid, goal.level, goal.x, goal.y, goal.z)
        ns.Trace("way through shut doors", goal.id)
        return "again"
    end
    if way and not search.blocked then locked = ns.Doors.OnWay(goal.id, search.grid, nodes) end
    if way and #way > 0 then ToGoal() end
end

local Rewalk

-- the way just walked is shown, or (it grew at once while the spot barely moved) the one shown before stays and the
-- way is looked at again a moment later
local function Show(was, wasLength, wasLocked)
    if was and way and wasLength and length then
        local moved = shownFrom and from and math.sqrt((from[2] - shownFrom[2]) ^ 2 + (from[3] - shownFrom[3]) ^ 2)
            / PxPerYard(goal.id)
        if not hold:Take(GetTime(), moved, wasLength, length) then
            way, length, locked = was, wasLength, wasLocked
            if not waiting then
                waiting = true
                C_Timer.After(ns.WayHold.HOLD, function()
                    waiting = false
                    if search and search.done then Rewalk() end
                end)
            end
            return false
        end
    end
    shownFrom = from
    return true
end

-- the way again from the last fix (a search through the shut doors first when none goes round them)
function Rewalk()
    local was, wasLength, wasLocked = way, length, locked
    if Walk() == "again" then return driver:Show() end
    if Show(was, wasLength, wasLocked) then Changed() end
end

driver:SetScript("OnUpdate", function(self)
    if not search or search:Run(SLICE) then
        if Walk() == "again" then return end
        self:Hide()
        shownFrom = from
        Changed()
    end
end)

-- a map without walk data (an open ruin): the way is the straight line from the player
local function Straight()
    way, length, locked = nil, nil, nil
    if not (goal and from) then return end
    way = { { from[1], from[2], from[3] }, { goal.level, goal.x, goal.y } }
    length = math.sqrt((goal.x - from[2]) ^ 2 + (goal.y - from[3]) ^ 2) / PxPerYard(goal.id)
end

function Nav.Set(id, level, x, y, npc, z)
    if not ns.maps[id] then return end
    ns.Trace("goal", id, level, x, y, npc, z)
    goal = { id = id, level = level, x = x, y = y, npc = npc, z = z, shut = Shut(id), suggested = suggesting or nil }
    hold:Reset()
    shownFrom = nil
    if here and here.id == id then from = { here.level, here.x, here.y, here.wz } end
    local grid = ns.Route.Grid(id)
    if not grid then
        goal.straight, search = true, nil
        driver:Hide()
        Straight()
        return Changed()
    end
    search = ns.Route.Search(grid, level, x, y, z, ns.Doors.Blocked(id, grid))
    way, length, locked = nil, nil, nil
    driver:SetShown(search ~= nil)
    if not search then goal = nil else Measured(id) end
    Changed()
end

function Nav.ToBoss(id, npc, suggested)
    for _, b in ipairs(ns.Spots.Of(id, "boss")) do
        if b.npc == npc then
            local level = (b.levels and b.levels[1]) or Nav.LevelAt(id, b.x, b.y)
            if not suggested then return Nav.Set(id, level, b.x, b.y, npc, b.z) end
            suggesting = true
            Nav.Set(id, level, b.x, b.y, npc, b.z)
            suggesting = false
            return
        end
    end
end

function Nav.Take()
    if not (goal and goal.suggested) then return end
    goal.suggested = nil
    ns.Trace("goal taken", goal.id, goal.npc)
    Changed()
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

function Nav.Locked(id) return goal and goal.id == id and locked or nil end

function Nav.Clear()
    if goal and Sendit.Debug.On() then ns.Trace("goal cleared", goal.id, goal.npc, ns.DebugCaller(3)) end
    goal, search, way, length, from, choosing, locked = nil, nil, nil, nil, nil, nil, nil
    driver:Hide()
    Changed()
end

function Nav.Goal() return goal end

-- the player's last spot inside an instance: { id, level, x, y, wz } | nil
function Nav.Here() return here end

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
    from = { level, s.x, s.y, s.wz, s.fixZ }
    if goal.straight then
        Straight()
        return Changed()
    end
    if search and search.done then Rewalk()
    elseif way and goal.measured then  -- the measured way follows the player until the search is done
        way[1] = { level, s.x, s.y, s.wz }
        Changed()
    end
end, "nav")

-- a door opened or shut (a kill, a key into or out of the bags): the way planned again
local function Replan()
    local g = goal
    if not g or #ns.Doors.Of(g.id) == 0 or g.shut == Shut(g.id) then return end
    suggesting = g.suggested
    Nav.Set(g.id, g.level, g.x, g.y, g.npc, g.z)
    suggesting = false
    if goal then goal.exit = g.exit end
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
ns.Arrival.Also(events)
events:RegisterEvent("BAG_UPDATE_DELAYED")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", function(_, event)
    if event == "BAG_UPDATE_DELAYED" then return Replan() end
    if event == "PLAYER_LOGIN" then return ns.Kills.OnChange(Replan) end  -- Kills loads after this file
    -- a new place: the way starts at the entrance until a fix
    from, here = nil, nil
    if not goal then ns.Route.Release() end  -- no way kept: the last map's decoded floors go
    if search and search.done then Rewalk() end
end)
