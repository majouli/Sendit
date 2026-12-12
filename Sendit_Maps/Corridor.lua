--[[
  Corridor: the Locator's walk kept on the instance's walkable ground (the walk grid, Route). A step into a wall, up a
  rise no step takes or off the floor slides along it instead: the step turned up to 60 degrees either way (shortened
  by the turn's cosine); with none of those it stays. So where the facing is a guess (no mouse steering), the
  corridor leads the walk. Off the floor (a fit put the head there) or with no walk grid it steps freely, and a walk
  blocked STUCK s on end steps freely too (the walk grid may miss a way the player takes).
  Corridor.Step(id, x, y, feet, dx, dy, elapsed) -> x, y, feet (world yards) | nil: step freely
]]
local _, ns = ...
local Corridor = {}
ns.Corridor = Corridor

local TURNS = { 0, math.rad(30), -math.rad(30), math.rad(60), -math.rad(60) }
local TALL = 4     -- yards between the feet and a floor of their cell that is theirs
local STUCK = 1    -- seconds blocked on end before stepping freely

local blocked = 0

local function Grid(id)
    local map = ns.maps and ns.maps[id]
    local a = map and map.w2p
    local g = a and ns.Walks.Of(id) and ns.Route.Grid(id)
    return g, a
end

local function Cell(g, a, x, y)
    local mx, my = a[1] * x + a[2] * y + a[3], a[4] * x + a[5] * y + a[6]
    local c, r = math.floor((mx - g.x0) / g.cell), math.floor((my - g.y0) / g.cell)
    if c < 0 or r < 0 or c >= g.cols or r >= g.rows then return nil end
    return r * g.cols + c
end

-- the cell's floor at the feet | nil
local function Floor(g, idx, feet)
    local first, best, gap = g.first[idx], nil, TALL
    for n = first or 1, first and first + g.count[idx] - 1 or 0 do
        local d = math.abs(g.z[n] - feet)
        if d <= gap then best, gap = n, d end
    end
    return best
end

-- the floor of cell idx a walker on layer `from` stands on after one step (or the same) | nil
local function Reach(g, from, idx)
    if g.at[from] == idx then return from end
    local found
    ns.Route.Moves(g, from, function(other, _, walled)
        if not found and not walled and g.at[other] == idx then found = other end
    end)
    return found
end

function Corridor.Step(id, x, y, feet, dx, dy, elapsed)
    local g, a = Grid(id)
    local idx = g and Cell(g, a, x, y)
    local layer = idx and Floor(g, idx, feet)
    if not layer then return nil end
    local len = math.sqrt(dx * dx + dy * dy)
    local parts = math.max(1, math.ceil(len / (g.cell / g.yards / 2)))  -- each part at most half a cell
    local sx, sy = dx / parts, dy / parts
    local moved = false
    for _ = 1, parts do
        local took
        for _, turn in ipairs(TURNS) do
            local c, s = math.cos(turn), math.sin(turn)
            local tx, ty = (sx * c - sy * s) * c, (sx * s + sy * c) * c
            local to = Cell(g, a, x + tx, y + ty)
            local next = to and Reach(g, layer, to)
            if next then
                x, y, layer, took = x + tx, y + ty, next, true
                break
            end
        end
        if not took then break end
        moved = true
    end
    blocked = moved and 0 or blocked + (elapsed or 0)
    if blocked >= STUCK then return nil end
    return x, y, g.z[layer]
end
