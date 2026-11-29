--[[
  Nav: the goal the player set (shift-click on a boss or a spot of a room map) and the way to it. The
  search over the instance (Route) runs a slice per frame; the way starts at the player inside that
  instance (their height picks the floor where floors lie above each other), else at the nearest entrance. Reaching the goal ends it; there is one goal at a time.
  Nav.Set(id, level, x, y) / Nav.ToBoss(id, npc) / Nav.Clear() / Nav.Goal() -> { id, level, x, y } | nil
  Nav.Way(id) -> { { level, x, y }, ... }, yards | nil  (nil: no goal there, or still searching)
  Nav.LevelAt(id, x, y, prefer) -> the level whose floor holds a spot (prefer first)
  Nav.OnChange(fn)  after the goal or the way changed
]]
local _, ns = ...
local Nav = {}
ns.Nav = Nav

local SLICE = 4000  -- search steps per frame
local REACH = 10    -- map pixels (five yards): the goal is reached

local goal, search, way, length, from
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
    for _, p in ipairs(ns.maps[goal.id].portals or {}) do
        local w, l = ns.Route.Way(search, math.max(1, p[1]), p[2], p[3])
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

function Nav.Set(id, level, x, y)
    if not ns.maps[id] then return end
    goal = { id = id, level = level, x = x, y = y }
    search = ns.Route.Search(ns.Route.Grid(id), level, x, y)
    way, length = nil, nil
    driver:SetShown(search ~= nil)
    if not search then goal = nil end
    Changed()
end

function Nav.ToBoss(id, npc)
    for _, b in ipairs(ns.bossPins[id] or {}) do
        if b.npc == npc then
            return Nav.Set(id, (b.levels and b.levels[1]) or Nav.LevelAt(id, b.x, b.y), b.x, b.y)
        end
    end
end

function Nav.Clear()
    goal, search, way, length, from = nil, nil, nil, nil, nil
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
    if not goal or goal.id ~= id or not s or s.outside or not s.x then return end
    local level = s.level or Nav.LevelAt(id, s.x, s.y)
    if level == goal.level and (s.x - goal.x) ^ 2 + (s.y - goal.y) ^ 2 <= REACH * REACH then return Nav.Clear() end
    if from and from[1] == level and math.abs(from[2] - s.x) + math.abs(from[3] - s.y) < 1 then return end
    from = { level, s.x, s.y, s.wz }
    if search and search.done then
        Walk()
        Changed()
    end
end)

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_ENTERING_WORLD")  -- a new place: the way starts at the entrance until a fix
events:SetScript("OnEvent", function()
    from = nil
    if search and search.done then
        Walk()
        Changed()
    end
end)
