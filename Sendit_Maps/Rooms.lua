--[[
  Rooms: which room (WMO group) of a room map a position lies in - a Bayes filter over the rooms (a hidden
  Markov model), so the answer stays put in doorways and on noisy fixes and still follows a real move.
  Rooms.Index(map) -> index | nil (no room map: no w2p or no room boxes); built once per map
    index.n rooms;  index:Pixels(wx, wy) -> x, y (map pixels);  index:Outside(x, y, doubt) -> true when the
    point lies beyond the plan: farther than OUTSIDE yards plus its doubt from every room (on a map in the
    open: from the map's edge - the ground between the buildings belongs to the plan)
  Rooms.Filter(index) -> filter;  filter:Step(x, y, z | nil, doubt, zDoubt, dt | nil) -> room (group index) | nil, taken
    (between the rooms / in the open), whether the fix was taken. doubt, zDoubt: the position's standard deviation on the ground and in
    height (yards); dt: seconds since the last step, nil for the first. A fix doubtful beyond ROOM_DOUBT
    changes nothing.
  Rooms.At(index, x, y, z | nil) -> room | nil  the room a still spot lies in (a fix without doubt or history: what a
    filter's first step on it says; nil between the rooms)
  Rooms.Level(index, room, z | nil, current) -> the room's level for that height (first of its levels when
    the height is unknown), keeping current until another level fits LEVEL_SLACK yards better.
  Model: a room's floor is its box (map pixels) times its height range, the player anywhere on it alike;
  a position is that point blurred by the fix's doubt plus the box's own blur (EDGE, Z_EDGE), so a room's
  likelihood is the Gaussian's mass over the box divided by the box's size (small rooms win inside big
  boxes). "None" (state 0) is the plan's whole area. The player leaves a room at MOVE_RATE into a touching
  room or "none", and at JUMP_RATE anywhere (a fix jumping to a new solve). The fix is a smoothed track, so
  its errors are alike over CORRELATION seconds: one look per CORRELATION s counts fully (likelihood^(dt/CORRELATION)).
]]
local _, ns = ...
local Rooms = {}
ns.Rooms = Rooms

local EDGE = 2           -- yards: a room's walls and doorways stray this far from its box (wall thickness)
local Z_EDGE = 2         -- yards: the feet stand this far off the room's height range (floor thickness, slopes)
local MOVE_RATE = 0.5    -- per second: leaving into a touching room (a doorway takes ~0.5 s through, assumption)
local JUMP_RATE = 0.01   -- per second: landing in any room at all (a new solve, a teleport); keeps every room possible
local CORRELATION = 0.2  -- seconds: a fix's error stays alike this long (it follows a turn within a few frames)
local ROOM_DOUBT = 6     -- yards: a fix doubtful beyond this cannot tell two rooms a doorway apart (rooms ~10-20 yd)
local REACH = 25         -- yards: rooms farther away have no likelihood (4 sigma at ROOM_DOUBT with EDGE)
local TOUCH = 3          -- yards: boxes (and height ranges) this close touch - a doorway between them
local CELL = 32          -- yards: grid bucket size (a lookup sees the rooms within REACH of one bucket)
local OUTSIDE = 15       -- yards: beyond the plan this far past its doubt (a step off the drawn rooms is not out)
local LEVEL_SLACK = 1.5  -- yards: another level must fit the height this much better to take over (stairs, cuts)
local SQRT2 = math.sqrt(2)

local indexes = setmetatable({}, { __mode = "k" })

-- upper tail of the standard normal, with small relative error far out (Chebyshev fit of erfc)
local function Tail(k)
    local z = k / SQRT2
    local neg = z < 0
    if neg then z = -z end
    local t = 1 / (1 + 0.5 * z)
    local e = t * math.exp(-z * z - 1.26551223 + t * (1.00002368 + t * (0.37409196 + t * (0.09678418
        + t * (-0.18628806 + t * (0.27886807 + t * (-1.13520398 + t * (1.48851587 + t * (-0.82215223
        + t * 0.17087277)))))))))
    return neg and 1 - e / 2 or e / 2
end

-- the mass of N(u, s) over [a, b], divided by b - a (a uniform floor seen through Gaussian noise)
local function Density(u, a, b, s)
    local mass
    if u < a then mass = Tail((a - u) / s) - Tail((b - u) / s)
    elseif u > b then mass = Tail((u - b) / s) - Tail((u - a) / s)
    else mass = 1 - Tail((u - a) / s) - Tail((b - u) / s) end
    return math.max(mass, 0) / (b - a)
end

local function Gap(u, a, b)
    if u < a then return a - u end
    if u > b then return u - b end
    return 0
end

local function Key(cx, cy) return cx * 65536 + cy end

local Index = {}
Index.__index = Index

function Index:Pixels(wx, wy)
    local a = self.w2p
    return a[1] * wx + a[2] * wy + a[3], a[4] * wx + a[5] * wy + a[6]
end

function Index:Near(x, y)
    return self.grid[Key(math.floor(x / self.cell), math.floor(y / self.cell))]
end

-- yards from the point to the room's box on the ground
function Index:Distance(i, x, y)
    local b = self.rooms[i].box
    local dx, dy = Gap(x, b[1], b[1] + b[3]), Gap(y, b[2], b[2] + b[4])
    return math.sqrt(dx * dx + dy * dy) / self.scale
end

function Index:Outside(x, y, doubt)
    local limit = OUTSIDE + math.min(doubt or 0, REACH - OUTSIDE)
    if self.ground then
        local dx, dy = Gap(x, 0, self.w), Gap(y, 0, self.h)
        return math.sqrt(dx * dx + dy * dy) / self.scale > limit
    end
    for _, i in ipairs(self:Near(x, y) or {}) do
        if self:Distance(i, x, y) <= limit then return false end
    end
    return true
end

local function Build(map)
    local a = map.w2p
    if not a or not map.groups then return nil end
    local scale = math.sqrt(a[1] * a[1] + a[2] * a[2])
    if scale == 0 then return nil end
    local index = setmetatable({ w2p = a, scale = scale, cell = CELL * scale, grid = {}, rooms = {}, near = {},
        ground = map.ground, w = map.w or 0, h = map.h or 0, map = map }, Index)
    local zLow, zHigh = math.huge, -math.huge
    local reach = REACH * scale
    for i, g in ipairs(map.groups) do
        local b = g.box
        if b and b[3] > 0 and b[4] > 0 then
            index.rooms[i] = g
            if g.z then zLow, zHigh = math.min(zLow, g.z[1]), math.max(zHigh, g.z[2]) end
            for cx = math.floor((b[1] - reach) / index.cell), math.floor((b[1] + b[3] + reach) / index.cell) do
                for cy = math.floor((b[2] - reach) / index.cell), math.floor((b[2] + b[4] + reach) / index.cell) do
                    local k = Key(cx, cy)
                    local list = index.grid[k] or {}
                    index.grid[k] = list
                    list[#list + 1] = i
                end
            end
        end
    end
    if not next(index.rooms) then return nil end
    index.n = #map.groups
    index.zSpan = zHigh > zLow and zHigh - zLow + 2 * Z_EDGE or nil
    -- "none" spreads over the whole plan (pixels^2) and its height span
    index.open = 1 / math.max(index.w * index.h, 1) / (index.zSpan or 1)
    local touch = TOUCH * scale
    for i, g in pairs(index.rooms) do
        local list, seen, b = {}, { [i] = true }, g.box
        for cx = math.floor(b[1] / index.cell), math.floor((b[1] + b[3]) / index.cell) do
            for cy = math.floor(b[2] / index.cell), math.floor((b[2] + b[4]) / index.cell) do
                for _, j in ipairs(index.grid[Key(cx, cy)] or {}) do
                    local o = index.rooms[j]
                    if not seen[j] then
                        seen[j] = true
                        local ob = o.box
                        local gx = math.max(ob[1] - b[1] - b[3], b[1] - ob[1] - ob[3], 0)
                        local gy = math.max(ob[2] - b[2] - b[4], b[2] - ob[2] - ob[4], 0)
                        local gz = (g.z and o.z) and math.max(o.z[1] - g.z[2], g.z[1] - o.z[2], 0) or 0
                        if gx <= touch and gy <= touch and gz <= TOUCH then list[#list + 1] = j end
                    end
                end
            end
        end
        list[#list + 1] = 0  -- every room opens onto "none" (gaps between boxes, the open ground)
        index.near[i] = list
    end
    return index
end

function Rooms.Index(map)
    if not map then return nil end
    if indexes[map] == nil then indexes[map] = Build(map) or false end
    return indexes[map] or nil
end

-- the likelihood of the point for room i (per pixel^2, per yard of height when z is known)
local function Likelihood(index, i, x, y, z, s, sz)
    local g = index.rooms[i]
    local b = g.box
    local p = Density(x, b[1], b[1] + b[3], s) * Density(y, b[2], b[2] + b[4], s)
    if z and g.z and index.zSpan then
        p = p * Density(z, g.z[1], math.max(g.z[2], g.z[1] + 1), sz)
    end
    return p
end

local Filter = {}
Filter.__index = Filter

function Rooms.Filter(index)
    -- belief: mass[room] (sparse) + base (the same small mass on every room); mass[0] = "none"
    local n = 0
    for _ in pairs(index.rooms) do n = n + 1 end
    return setmetatable({ index = index, count = n, mass = { [0] = 1 / (n + 1) }, base = 1 / (n + 1) }, Filter)
end

-- prediction over dt seconds: a share of each room's mass moves to its touching rooms, a little anywhere
function Filter:Predict(dt)
    local move, jump = 1 - math.exp(-MOVE_RATE * dt), 1 - math.exp(-JUMP_RATE * dt)
    local index, nextMass, pool = self.index, {}, 0
    local spread = 0  -- "none" leads into any room alike
    for i, m in pairs(self.mass) do
        pool = pool + m * jump
        m = m * (1 - jump)
        local out = m * move
        nextMass[i] = (nextMass[i] or 0) + m - out
        if i == 0 then
            spread = spread + out / self.count
        else
            local list = index.near[i]
            for _, j in ipairs(list) do nextMass[j] = (nextMass[j] or 0) + out / #list end
        end
    end
    local all = self.base * self.count  -- the base mass moves too, but spread evenly it stays even
    pool = pool + all * jump
    self.base = self.base * (1 - jump) + spread + pool / (self.count + 1)
    nextMass[0] = (nextMass[0] or 0) + pool / (self.count + 1)
    self.mass = nextMass
end

function Filter:Step(x, y, z, doubt, zDoubt, dt)
    if doubt > ROOM_DOUBT then return self.room, false end
    local index = self.index
    local weight = 1
    if dt then
        if dt <= 0 then return self.room, false end
        self:Predict(dt)
        weight = math.min(1, dt / CORRELATION)
    end
    local s = math.sqrt(doubt * doubt + EDGE * EDGE) * index.scale
    local sz = math.sqrt((zDoubt or 0) ^ 2 + Z_EDGE * Z_EDGE)
    local post, total = {}, 0
    local none = index.open
    if not (z and index.zSpan) then none = none * (index.zSpan or 1) end
    post[0] = (self.mass[0] or 0) * none ^ weight
    total = post[0]
    for _, i in ipairs(index:Near(x, y) or {}) do
        local p = Likelihood(index, i, x, y, z, s, sz)
        if p > 0 then
            post[i] = (self.base + (self.mass[i] or 0)) * p ^ weight
            total = total + post[i]
        end
    end
    if total <= 0 then return self.room, false end
    local best, bestMass = 0, -1
    for i, m in pairs(post) do
        post[i] = m / total
        if post[i] > bestMass or (post[i] == bestMass and i == self.room) then best, bestMass = i, post[i] end
    end
    self.mass, self.base = post, 0
    self.room = best ~= 0 and best or nil
    return self.room, true
end

function Rooms.At(index, x, y, z)
    local s, best, bestP = EDGE * index.scale, nil, index.open * ((z and index.zSpan) and 1 or (index.zSpan or 1))
    for _, i in ipairs(index:Near(x, y) or {}) do
        local p = Likelihood(index, i, x, y, z, s, Z_EDGE)
        if p > bestP then best, bestP = i, p end
    end
    return best
end

local function Has(list, v)
    for _, x in ipairs(list) do if x == v then return true end end
    return false
end

function Rooms.Level(index, room, z, current)
    local g = index.rooms[room]
    local levels = g and g.levels
    if not levels or #levels == 0 then return current end
    if #levels == 1 then return levels[1] end
    local keep = current and Has(levels, current)
    if not z then return keep and current or levels[1] end
    local map = index.map
    local cuts = (g.b and map.buildings and map.buildings[g.b] and map.buildings[g.b].cuts) or map.cuts or {}
    local function Miss(level)
        local lo, hi = cuts[level - 1] or -math.huge, cuts[level] or math.huge
        if lo > hi then lo, hi = hi, lo end
        return Gap(z, lo, hi)
    end
    local best, bestMiss = levels[1], Miss(levels[1])
    for k = 2, #levels do
        local miss = Miss(levels[k])
        if miss < bestMiss then best, bestMiss = levels[k], miss end
    end
    if keep and Miss(current) <= bestMiss + LEVEL_SLACK then return current end
    return best
end
