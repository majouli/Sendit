--[[
  Doors: an instance's closed doors a run must open (Data/Doors.lua) - with a key, or by a boss's death or an event -
  on its map, and the doorway each closes on the walk floors (the room models know no doors: without this a way
  walks through them).
  Doors.Of(id) -> { { go, x, y (map pixels), level, z, key = item | nil, after = { npc } | nil, event = true | nil }, ... }
  Doors.Have(item) -> the bags hold it;  Doors.Shut(id, door) -> the door stops a way: a key the bags lack, a boss
    alive that opens it (an event door never: nothing tells when it opened). A key door a boss also opens is open once
    it is dead.
  Doors.Cut(grid, id, door) -> { [layer] = true }  the doorway: from the door's floor along the door's line (its turn, or
    across it, whichever meets the walls sooner - a door spans the narrow way) to the walls, CUT cells thick
  Doors.Level(id, door) -> the level of the door's floor (its map's walk floors) | nil while they are not ready (Route.Ready)
  Doors.Blocked(id, grid) -> { [layer] = true } | nil  every shut door's doorway (nil: none)
  Doors.OnWay(id, grid, way) -> { door, ... }  the shut doors a way walks through
]]
local _, ns = ...
local Doors = {}
ns.Doors = Doors

local REACH = 6       -- cells (twelve yards) the doorway may reach to each side
local STEP_DZ = 2.5   -- yards: a doorway's next cell holds a floor this near the last one's height
local CUT = 1.0       -- cells from the door's line that are cut
local TALL = 3        -- yards above and below the door's floor that are cut

local placed = {}

function Doors.Of(id)
    if placed[id] then return placed[id] end
    local map, list = ns.maps[id], {}
    local t = map and map.w2p
    for _, d in ipairs(t and ns.doors and ns.doors[id] or {}) do
        local x, y = t[1] * d.x + t[2] * d.y + t[3], t[4] * d.x + t[5] * d.y + t[6]
        list[#list + 1] = { go = d.go, x = x, y = y, z = d.z, o = d.o, key = d.key, after = d.after, event = d.event,
            dx = t[1] * math.cos(d.o) + t[2] * math.sin(d.o), dy = t[4] * math.cos(d.o) + t[5] * math.sin(d.o) }
    end
    placed[id] = list
    return list
end

local function Dead(id, door)
    for _, npc in ipairs(door.after or {}) do
        if ns.Kills.Killed(id, nil, npc) == true then return true end
    end
    return false
end

function Doors.Have(item)
    local name = "GetItemCount"  -- C_Item's where the client has it, else the old global (by name: no deprecation hint)
    local fn = (C_Item and C_Item[name]) or _G[name]
    local ok, n = pcall(fn, item)
    return ok and type(n) == "number" and n > 0
end

function Doors.Shut(id, door)
    if door.event then return false end
    if Dead(id, door) then return false end
    if door.key then return not Doors.Have(door.key) end
    return door.after ~= nil
end

-- the floor in a cell near a height
local function At(g, c, r, z)
    if c < 0 or r < 0 or c >= g.cols or r >= g.rows then return nil end
    local idx = r * g.cols + c
    local first = g.first[idx]
    if not first then return nil end
    local best, gap
    for n = first, first + g.count[idx] - 1 do
        local d = math.abs(g.z[n] - z)
        if d <= STEP_DZ and (not gap or d < gap) then best, gap = n, d end
    end
    return best
end

-- cells from the centre along a direction until the floor ends: steps to the walls on both sides
local function Span(g, c0, r0, z0, ux, uy)
    local reach = {}
    for side = 1, 2 do
        local s = side == 1 and 1 or -1
        local z, k = z0, 0
        while k < REACH do
            local n = At(g, math.floor(c0 + s * (k + 1) * ux + 0.5), math.floor(r0 + s * (k + 1) * uy + 0.5), z)
            if not n then break end
            z, k = g.z[n], k + 1
        end
        reach[side] = k
    end
    return reach[1], reach[2]
end

function Doors.Cut(g, id, door)
    g.doorCuts = g.doorCuts or {}
    if g.doorCuts[door] then return g.doorCuts[door] end
    local cut = {}
    g.doorCuts[door] = cut
    local centre = ns.Route.Near(g, 0, door.x, door.y, door.z)
    if not centre or math.abs(g.z[centre] - door.z) > TALL then return cut end
    door.level = g.level[centre]
    local c0, r0 = (door.x - g.x0) / g.cell, (door.y - g.y0) / g.cell
    local len = math.sqrt(door.dx ^ 2 + door.dy ^ 2)
    if len == 0 then return cut end
    local ax, ay = door.dx / len, door.dy / len
    local bx, by = -ay, ax
    local a1, a2 = Span(g, c0, r0, door.z, ax, ay)
    local b1, b2 = Span(g, c0, r0, door.z, bx, by)
    local ux, uy, p, q = ax, ay, a1, a2
    if b1 + b2 < a1 + a2 then ux, uy, p, q = bx, by, b1, b2 end
    p, q = p + 0.5, q + 0.5  -- to the wall's edge
    local sx, sy, ex, ey = c0 + p * ux, r0 + p * uy, c0 - q * ux, r0 - q * uy
    local vx, vy = ex - sx, ey - sy
    local vv = math.max(1e-6, vx * vx + vy * vy)
    local r1 = math.max(0, math.floor(math.min(sy, ey) - CUT - 1))
    local r2 = math.min(g.rows - 1, math.ceil(math.max(sy, ey) + CUT + 1))
    local c1 = math.max(0, math.floor(math.min(sx, ex) - CUT - 1))
    local c2 = math.min(g.cols - 1, math.ceil(math.max(sx, ex) + CUT + 1))
    for r = r1, r2 do
        for c = c1, c2 do
            -- the cell centre's distance to the door's line
            local cx, cy = c + 0.5, r + 0.5
            local t = math.max(0, math.min(1, ((cx - sx) * vx + (cy - sy) * vy) / vv))
            local first = g.first[r * g.cols + c]
            if first and math.sqrt((cx - sx - t * vx) ^ 2 + (cy - sy - t * vy) ^ 2) <= CUT then
                for n = first, first + g.count[r * g.cols + c] - 1 do
                    if math.abs(g.z[n] - door.z) <= TALL then cut[n] = true end
                end
            end
        end
    end
    return cut
end

function Doors.Level(id, door)
    if door.level then return door.level end
    local g = ns.Route.Ready(id)
    local n = g and ns.Route.Near(g, 0, door.x, door.y, door.z)
    if n then door.level = g.level[n] end
    return door.level
end

function Doors.Blocked(id, g)
    if not g then return nil end
    local blocked
    for _, door in ipairs(Doors.Of(id)) do
        if Doors.Shut(id, door) then
            blocked = blocked or {}
            for n in pairs(Doors.Cut(g, id, door)) do blocked[n] = true end
        end
    end
    return blocked
end

function Doors.OnWay(id, g, nodes)
    local out = {}
    for _, door in ipairs(Doors.Of(id)) do
        if Doors.Shut(id, door) then
            local cut = Doors.Cut(g, id, door)
            for _, n in ipairs(nodes or {}) do
                if cut[n] then out[#out + 1] = door; break end
            end
        end
    end
    return out
end
