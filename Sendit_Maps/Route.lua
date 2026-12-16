--[[
  Route: the way through an instance map, on a grid of cells over the map's pixel plane where each cell
  holds its floor layers (height, level). Two neighbouring layers join when the step between them can be
  walked: up at most UP, down at most DROP (a jump down is fine, not up), so passages above each other
  stay apart; the walk data's jumps across a gap join two layers one way. A fall (down more than STEP_DOWN a
  step) costs FALL yards once where it lands, so the way takes stairs that are at most that much longer. Floors
  come from the client's room models (Walks: Data/Walk.lua); a map without them falls back to its level outlines
  (one flat layer per level, the level changes joining them).
  A search from the goal gives every layer its next step towards it; the way from any spot follows those.
  Route.Grid(id) -> grid (the last map's kept; not while the walk data may still load);  Route.Release() lets it go
  Route.Warm(id) -> decoded: the map's floors decoded a slice a frame (on entering an instance); Grid finishes it at once
  Route.Search(grid, level, x, y[, z][, blocked]) -> search | nil (no floor near the goal); z (world height): the goal
    is the floor at that height where floors lie above each other; blocked = { [layer] = true }: never walked (a shut door)
  search:Run(budget) -> done   (steps per call, at most SLICE_MS a call; nil = to the end)
  Route.Way(search, level, x, y[, z]) -> { { level, x, y, z }, ..., hints = { { "jump", level, x, y, yards down }, ... } }
    (map pixels, straightened, z the floor's height: a drawn map's floor by it; hints: where it jumps down), yards,
    layers walked | nil
    a point's level changes only where the way stays HOLD yards on the new level (rooms of two levels
    meet along walked borders), so the way shows unbroken on each level; the stretch before the first change is
    shown on the given level (level 0: its floor's), where the player is shown even when the floor's level differs
  Route.Near(grid, level, x, y[, z, want]) -> layer | nil  the floor nearest a spot (level 0: any level)
  Route.Centre(grid, layer) -> x, y (map pixels)  the middle of the layer's cell; grid.z[layer] its height (yards)
  Route.Moves(grid, layer, fn(other, jump, walled))  every layer a walker on that layer reaches with one step by its
    height (jump: down further than a step up; walled: a wall stands between)
]]
local _, ns = ...
local Route = {}
ns.Route = Route

local MIN_CELL = 4        -- map pixels (two yards)
local MAX_CELLS = 160000  -- outline grids: larger maps get coarser cells
local SNAP = 12           -- cells: how far a spot off the floor is moved onto it
local UP, DROP = 2.2, 5   -- yards per straight step: the climb a step allows, the jump down
local LINK_COST = 8       -- map pixels: taking a level change of the outline fallback
local HOLD = 8            -- yards on a new level before the way's level changes
local STEP_DOWN = 3       -- yards down in one step (two yards on) that no stair or ramp has: a fall
local JUMP = 5            -- yards a fall must reach to be named on the way
Route.FALL = 100         -- yards a fall costs on top of its steps
local FLAT = 1000         -- yards between the outline fallback's levels (never a step)
local DIAG = math.sqrt(2)
local B64 = {}
for i, ch in ipairs({ ("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"):byte(1, -1) }) do B64[ch] = i - 1 end

-- a plain cell (one layer, the last layer's level, no wall) as one char: its height step from the last layer
local DELTA, used = {}, 0
for c = 33, 126 do
    if used < 61 and c ~= 126 and c ~= 34 and c ~= 92 and (c < 48 or c > 57) then
        DELTA[c] = used - 30
        used = used + 1
    end
end

local grids = {}

local function New(x0, y0, cell, cols, rows, yards)
    return { x0 = x0, y0 = y0, cell = cell, cols = cols, rows = rows, yards = yards,
        first = {}, count = {}, z = {}, level = {}, at = {}, extra = {}, leaps = {}, mask = {} }
end

local function AddLayer(g, idx, z, level, mask)
    local n = #g.z + 1
    g.z[n], g.level[n], g.at[n], g.mask[n] = z, level, idx, mask
    if not g.first[idx] then g.first[idx], g.count[idx] = n, 0 end
    g.count[idx] = g.count[idx] + 1
    return n
end

-- the client's floors: "~" + 2 digits skips cells; a DELTA char is a plain cell; else n then n layers of
-- height (2 digits, quarter yards) + level (+32: 2 digits follow, the steps a wall blocks)
-- (pause: called every PAUSE_CELLS cells - a warm-up's yield)
local PAUSE_CELLS = 3000
local function Decode(w, yards, pause)
    local g = New(w.x0, w.y0, w.cell, w.cols, w.rows, yards)
    local s, i, idx = w.data, 1, 0
    local lastQ, lastLevel = 0, 1
    local byte = string.byte
    local cells = 0
    while i <= #s do
        cells = cells + 1
        if pause and cells % PAUSE_CELLS == 0 then pause() end
        local c = byte(s, i)
        if c == 126 then  -- "~"
            idx = idx + B64[byte(s, i + 1)] * 64 + B64[byte(s, i + 2)]
            i = i + 3
        elseif DELTA[c] then
            lastQ = lastQ + DELTA[c]
            AddLayer(g, idx, w.z0 + lastQ / 4, lastLevel)
            i = i + 1
            idx = idx + 1
        else
            for _ = 1, c - 48 do
                local q = B64[byte(s, i + 1)] * 64 + B64[byte(s, i + 2)]
                local level, mask = B64[byte(s, i + 3)], nil
                if level >= 32 then
                    level, mask = level - 32, B64[byte(s, i + 4)] * 64 + B64[byte(s, i + 5)]
                    i = i + 2
                end
                AddLayer(g, idx, w.z0 + q / 4, level, mask)
                lastQ, lastLevel = q, level
                i = i + 3
            end
            i = i + 1
            idx = idx + 1
        end
    end
    local j = w.jumps or {}
    for k = 1, #j - 3, 4 do
        local fa, fb = g.first[j[k]], g.first[j[k + 2]]
        if fa and fb and j[k + 1] < g.count[j[k]] and j[k + 3] < g.count[j[k + 2]] then
            local a, b = fa + j[k + 1], fb + j[k + 3]
            g.extra[b] = g.extra[b] or {}
            table.insert(g.extra[b], a)  -- searched from the goal: the way back over the jump
            g.leaps[a] = g.leaps[a] or {}
            table.insert(g.leaps[a], b)
        end
    end
    return g
end

-- the spans of one scan line inside the level's loops (non-zero winding: overlapping rooms stay floor)
local function Spans(loops, y)
    local hits = {}
    for _, p in ipairs(loops) do
        local n = #p
        for i = 1, n, 2 do
            local x1, y1 = p[i], p[i + 1]
            local j = i + 2 > n and 1 or i + 2
            local x2, y2 = p[j], p[j + 1]
            if (y1 <= y) ~= (y2 <= y) then
                hits[#hits + 1] = { x1 + (y - y1) / (y2 - y1) * (x2 - x1), y2 > y1 and 1 or -1 }
            end
        end
    end
    table.sort(hits, function(a, b) return a[1] < b[1] end)
    local spans, wind, from = {}, 0, nil
    for _, h in ipairs(hits) do
        local was = wind
        wind = wind + h[2]
        if was == 0 and wind ~= 0 then from = h[1]
        elseif was ~= 0 and wind == 0 then spans[#spans + 1] = { from, h[1] } end
    end
    return spans
end

-- the outline fallback: a cell is floor when the outline touches its top, middle or bottom line
local function Outlines(map, yards)
    local x0, y0, x1, y1 = math.huge, math.huge, -math.huge, -math.huge
    for _, loops in ipairs(map.outlines or {}) do
        for _, p in ipairs(loops) do
            for i = 1, #p, 2 do
                x0, x1 = math.min(x0, p[i]), math.max(x1, p[i])
                y0, y1 = math.min(y0, p[i + 1]), math.max(y1, p[i + 1])
            end
        end
    end
    if x0 > x1 then return nil end
    local cell = math.max(MIN_CELL, math.sqrt((x1 - x0) * (y1 - y0) / MAX_CELLS))
    local g = New(x0, y0, cell, math.floor((x1 - x0) / cell) + 1, math.floor((y1 - y0) / cell) + 1, yards)
    local levels = {}  -- per cell its levels; the layers of a cell must lie together
    for level, loops in ipairs(map.outlines) do
        for r = 0, g.rows - 1 do
            local top = y0 + r * cell
            for _, y in ipairs({ top + 0.01, top + cell / 2, top + cell - 0.01 }) do
                for _, s in ipairs(Spans(loops, y)) do
                    local c0 = math.max(0, math.floor((s[1] - x0) / cell))
                    local c1 = math.min(g.cols - 1, math.floor((s[2] - x0) / cell))
                    for c = c0, c1 do
                        local idx = r * g.cols + c
                        local list = levels[idx] or {}
                        levels[idx] = list
                        list[level] = true
                    end
                end
            end
        end
    end
    for idx = 0, g.cols * g.rows - 1 do
        for level in pairs(levels[idx] or {}) do AddLayer(g, idx, level * FLAT, level) end
    end
    g.outline = true  -- heights are levels here, no falls
    for _, link in ipairs(map.links or {}) do
        local a = Route.Near(g, link[1], link[3], link[4])
        local b = Route.Near(g, link[2], link[3], link[4])
        if a and b then
            g.extra[b] = g.extra[b] or {}
            table.insert(g.extra[b], a)  -- searched from the goal: the way back over the link
        end
    end
    return g
end

local warming  -- { id, co }: a decode spread over frames (Route.Warm)

local function Finish()
    local w = warming
    warming = nil
    while coroutine.status(w.co) ~= "dead" do
        local ok, err = coroutine.resume(w.co)
        if not ok then error(err, 0) end
    end
end

function Route.Grid(id)
    if warming and warming.id == id then Finish() end
    if grids[id] ~= nil then return grids[id] or nil end
    warming = nil
    grids = {}  -- one map's grid at a time (a decoded map holds a lot)
    local map = ns.maps[id]
    local t = map and map.w2p
    local yards = t and math.sqrt(t[1] ^ 2 + t[2] ^ 2) or 2  -- map pixels per yard
    local walk = ns.Walks.Of(id)
    local g = (walk and Decode(walk, yards)) or (map and Outlines(map, yards))
    if walk or ns.Walks.Settled() then grids[id] = g or false end
    return g
end

function Route.Release() grids, warming = {}, nil end

-- the decode of an instance's floors a slice a frame (WARM_MS), so the first way asked for finds them ready
local WARM_MS = 3
local warmer = CreateFrame("Frame")
warmer:Hide()
warmer:SetScript("OnUpdate", function(self)
    local w = warming
    if not w then return self:Hide() end
    local clock = debugprofilestop
    local began = clock and clock()
    repeat
        local ok, err = coroutine.resume(w.co)
        if not ok then
            warming = nil
            self:Hide()
            error(err, 0)
        end
    until coroutine.status(w.co) == "dead" or (began and clock() - began >= WARM_MS)
    if coroutine.status(w.co) == "dead" then
        warming = nil
        self:Hide()
    end
end)

function Route.Warm(id)
    if grids[id] ~= nil then return true end
    if warming and warming.id == id then return false end
    local map, walk = ns.maps[id], ns.Walks.Of(id)
    if not (map and walk) then return false end
    local t = map.w2p
    local yards = t and math.sqrt(t[1] ^ 2 + t[2] ^ 2) or 2
    warming = { id = id }
    warming.co = coroutine.create(function()
        local g = Decode(walk, yards, coroutine.yield)
        grids = { [id] = g or false }
    end)
    warmer:Show()
    return false
end

-- entering an instance (after the walk data's load and the last map's release, both on this event)
warmer:RegisterEvent("PLAYER_ENTERING_WORLD")
warmer:SetScript("OnEvent", function()
    C_Timer.After(0, function()
        local id = select(8, GetInstanceInfo())
        if IsInInstance() and id then Route.Warm(id) end
    end)
end)

local function Centre(g, n)
    local idx = g.at[n]
    return g.x0 + (idx % g.cols + 0.5) * g.cell, g.y0 + (math.floor(idx / g.cols) + 0.5) * g.cell
end

function Route.Centre(g, n) return Centre(g, n) end

function Route.Near(g, level, x, y, z, want)
    local c, r = math.floor((x - g.x0) / g.cell), math.floor((y - g.y0) / g.cell)
    local best, gap
    for ring = 0, SNAP do
        for dr = -ring, ring do
            for dc = -ring, ring do
                if math.max(math.abs(dr), math.abs(dc)) == ring then
                    local cc, rr = c + dc, r + dr
                    if cc >= 0 and rr >= 0 and cc < g.cols and rr < g.rows then
                        local idx = rr * g.cols + cc
                        local first = g.first[idx]
                        for n = first or 1, first and first + g.count[idx] - 1 or 0 do
                            if (level == 0 or g.level[n] == level) and (not want or want[n]) then
                                local d = dc * dc + dr * dr + (z and ((g.z[n] - z) / 4) ^ 2 or 0)
                                if not gap or d < gap then best, gap = n, d end
                            end
                        end
                    end
                end
            end
        end
        -- with a height a floor a ring further out may still lie nearer (one at the right height beside a wrong one)
        if best and (not z or gap <= (ring + 1) ^ 2) then return best end
    end
    return best
end

-- a binary heap of layers by cost
local function Push(heap, cost, node, value)
    local n = #heap + 1
    heap[n], cost[n] = node, value
    while n > 1 do
        local p = math.floor(n / 2)
        if cost[p] <= cost[n] then break end
        heap[p], heap[n] = heap[n], heap[p]
        cost[p], cost[n] = cost[n], cost[p]
        n = p
    end
end

local function Pop(heap, cost)
    local top, value = heap[1], cost[1]
    local n = #heap
    heap[1], cost[1] = heap[n], cost[n]
    heap[n], cost[n] = nil, nil
    n = n - 1
    local i = 1
    while true do
        local l, s = i * 2, i
        if l <= n and cost[l] < cost[s] then s = l end
        if l + 1 <= n and cost[l + 1] < cost[s] then s = l + 1 end
        if s == i then break end
        heap[i], heap[s] = heap[s], heap[i]
        cost[i], cost[s] = cost[s], cost[i]
        i = s
    end
    return top, value
end

-- the layer of the cell nearest in height that a walker on height z (yards) reaches with one step there
-- (or from there: back)
local function Step(g, idx, z, reach, back)
    local first = g.first[idx]
    if not first then return nil end
    local up, down = UP * reach, DROP * reach
    if back then up, down = down, up end  -- searched from the goal: the step runs the other way
    local best, bestDz
    for n = first, first + g.count[idx] - 1 do
        local dz = g.z[n] - z
        local ad = math.abs(dz)
        if dz <= up and -dz <= down and (not best or ad < bestDz) then best, bestDz = n, ad end
    end
    return best
end

-- the eight steps; a layer's wall mask has bit i set when a wall blocks step i (STEPS order)
local STEPS = { { 1, 0, 1 }, { -1, 0, 1 }, { 0, 1, 1 }, { 0, -1, 1 },
    { 1, 1, DIAG }, { 1, -1, DIAG }, { -1, 1, DIAG }, { -1, -1, DIAG } }
local BACK = { 2, 1, 4, 3, 8, 7, 6, 5 }
local DIR = {}
for i, s in ipairs(STEPS) do DIR[s[1] * 3 + s[2]] = i end

local function Walled(g, n, i)
    local m = g.mask[n]
    return m ~= nil and math.floor(m / 2 ^ (i - 1)) % 2 == 1
end

-- step i from layer a to layer b: no wall on either side
local function Open(g, a, b, i) return not (Walled(g, a, i) or Walled(g, b, BACK[i])) end

function Route.Moves(g, n, fn)
    local idx, z, cols = g.at[n], g.z[n], g.cols
    local c, r = idx % cols, math.floor(idx / cols)
    for si, s in ipairs(STEPS) do
        local cc, rr = c + s[1], r + s[2]
        local first = cc >= 0 and rr >= 0 and cc < cols and rr < g.rows and g.first[rr * cols + cc]
        if first and (s[3] == 1 or (Step(g, r * cols + cc, z, 1) and Step(g, rr * cols + c, z, 1))) then
            for other = first, first + g.count[rr * cols + cc] - 1 do
                local dz = g.z[other] - z
                if dz <= UP * s[3] and -dz <= DROP * s[3] then fn(other, -dz > UP * s[3], not Open(g, n, other, si)) end
            end
        end
    end
    for _, other in ipairs(g.leaps[n] or {}) do fn(other, true, false) end
end

local Methods = {}
local SLICE_MS, CLOCK_EVERY = 2, 200  -- a sliced run stops after this many ms (the clock read every CLOCK_EVERY steps)

function Methods:Run(budget)
    local g, dist, nextOf, heap, cost, blocked = self.grid, self.dist, self.next, self.heap, self.cost, self.blocked
    local falls = self.falls  -- falls charged from a layer to the goal (taken off the way's yards)
    local cols, rows = g.cols, g.rows
    local done = 0
    local clock = budget and _G.debugprofilestop
    local began = clock and clock()
    while heap[1] do
        if budget and (done >= budget or (clock and done % CLOCK_EVERY == 0 and done > 0 and clock() - began >= SLICE_MS)) then
            return false
        end
        done = done + 1
        local node, d = Pop(heap, cost)
        if d <= dist[node] then
            local idx, z = g.at[node], g.z[node]
            local c, r = idx % cols, math.floor(idx / cols)
            local onward = nextOf[node]  -- a fall landing here is charged once, not for each of its steps
            local lands = not (onward and z - g.z[onward] > STEP_DOWN)
            for si, s in ipairs(STEPS) do
                local cc, rr = c + s[1], r + s[2]
                local idx2 = rr * cols + cc
                local first = cc >= 0 and rr >= 0 and cc < cols and rr < rows and g.first[idx2]
                -- a diagonal step needs both straight neighbours walkable (no cutting corners)
                if first and (s[3] == 1 or (Step(g, r * cols + cc, z, 1, true) and Step(g, rr * cols + c, z, 1, true))) then
                    local up, down = DROP * s[3], UP * s[3]  -- searched from the goal: the step runs the other way
                    for other = first, first + g.count[idx2] - 1 do
                        local dz = g.z[other] - z
                        if dz <= up and -dz <= down and Open(g, other, node, BACK[si]) and not (blocked and blocked[other]) then
                            local nd, fell = d + s[3] * g.cell, lands and dz > STEP_DOWN * s[3]  -- the walker falls
                            if fell then nd = nd + Route.FALL * g.yards end
                            if nd < (dist[other] or math.huge) then
                                dist[other], nextOf[other] = nd, node
                                falls[other] = (falls[node] or 0) + (fell and 1 or 0)
                                Push(heap, cost, other, nd)
                            end
                        end
                    end
                end
            end
            for _, other in ipairs(g.extra[node] or {}) do
                local nd = d + LINK_COST
                if nd < (dist[other] or math.huge) and not (blocked and blocked[other]) then
                    dist[other], nextOf[other], falls[other] = nd, node, falls[node]
                    Push(heap, cost, other, nd)
                end
            end
        end
    end
    self.done = true
    return true
end

local GOAL_TALL = 4  -- yards: a goal with a height takes the floors this near to it in its cell and the next ones

function Route.Search(g, level, x, y, z, blocked)
    if not g then return nil end
    local goal = Route.Near(g, z and 0 or level, x, y, z)
    if not goal then return nil end
    local search = { grid = g, goal = goal, dist = {}, next = {}, falls = {}, heap = {}, cost = {}, blocked = blocked }
    for name, fn in pairs(Methods) do search[name] = fn end
    local function Seed(n)
        if search.dist[n] or (blocked and blocked[n]) then return end
        search.dist[n] = 0
        Push(search.heap, search.cost, n, 0)
    end
    local at = g.at[goal]
    if z then  -- its own floor only (with the floors beside it at that height: a boss on a step the grid misses)
        Seed(goal)
        local c, r = at % g.cols, math.floor(at / g.cols)
        for dr = -1, 1 do
            for dc = -1, 1 do
                local cc, rr = c + dc, r + dr
                local first = cc >= 0 and rr >= 0 and cc < g.cols and rr < g.rows and g.first[rr * g.cols + cc]
                for n = first or 1, first and first + g.count[rr * g.cols + cc] - 1 or 0 do
                    if math.abs(g.z[n] - g.z[goal]) <= GOAL_TALL then Seed(n) end
                end
            end
        end
        return search
    end
    -- a goal without a height: every floor of its level in that cell (one may be a rock top no one reaches)
    local first = g.first[at]
    for n = first, first + g.count[at] - 1 do
        if g.level[n] == g.level[goal] then Seed(n) end
    end
    return search
end

-- a straight walk from layer a to layer b: every cell between holds a floor a step from the last one
local function Clear(g, a, b)
    local ia, ib = g.at[a], g.at[b]
    local c0, r0 = ia % g.cols, math.floor(ia / g.cols)
    local c1, r1 = ib % g.cols, math.floor(ib / g.cols)
    local n = math.max(math.abs(c1 - c0), math.abs(r1 - r0))
    local z, last, lc, lr = g.z[a], a, c0, r0
    for k = 1, n do
        local c = math.floor(c0 + (c1 - c0) * k / n + 0.5)
        local r = math.floor(r0 + (r1 - r0) * k / n + 0.5)
        local at = Step(g, r * g.cols + c, z, 1)
        if not at or not Open(g, last, at, DIR[(c - lc) * 3 + (r - lr)]) then return false end
        -- a diagonal step: both straight neighbours open too (no slipping through a wall's corner)
        if c ~= lc and r ~= lr and not (Step(g, lr * g.cols + c, z, 1) and Step(g, r * g.cols + lc, z, 1)) then return false end
        z, last, lc, lr = g.z[at], at, c, r
    end
    return math.abs(z - g.z[b]) < 0.01
end

-- where a way jumps down: a one-way jump across a gap, or a drop deeper than JUMP (a fall of several steps counts
-- once, at its top) -> { { "jump", level, x, y, yards down }, ... }
local function Hints(g, nodes, shown)
    local out, last = {}, nil
    if g.outline then return out end
    for i = 1, #nodes - 1 do
        local a, b = nodes[i], nodes[i + 1]
        local leap = false
        for _, o in ipairs(g.leaps[a] or {}) do if o == b then leap = true end end
        local drop = g.z[a] - g.z[b]
        if leap or drop > STEP_DOWN then
            if last and last.to == i then
                last.to, last[5] = i + 1, last[5] + math.max(0, drop)
            else
                local px, py = Centre(g, a)
                last = { "jump", shown[i], px, py, math.max(0, drop), to = i + 1 }
                out[#out + 1] = last
            end
        end
    end
    for k = #out, 1, -1 do
        if out[k][5] < JUMP then table.remove(out, k) else out[k].to = nil end
    end
    return out
end

-- the level each node of the way is shown on: runs of one level shorter than HOLD keep the level before
-- (the first and the last run keep their own: the start's floor, the goal's)
local function Levels(search, nodes)
    local g, dist, shown = search.grid, search.dist, {}
    local i, current = 1, nil
    while i <= #nodes do
        local level, j = g.level[nodes[i]], i
        while j < #nodes and g.level[nodes[j + 1]] == level do j = j + 1 end
        if not current or j == #nodes or (dist[nodes[i]] - dist[nodes[j + 1]]) / g.yards >= HOLD then current = level end
        for k = i, j do shown[k] = current end
        i = j + 1
    end
    return shown
end

function Route.Way(search, level, x, y, z)
    if not search.done then return nil end
    local g = search.grid
    local start = Route.Near(g, z and 0 or level, x, y, z, search.dist)  -- a height picks the floor itself
    if not start and level ~= 0 then start = Route.Near(g, 0, x, y, z, search.dist) end
    if not start then return nil end
    local nodes, node = {}, start
    while node do
        nodes[#nodes + 1] = node
        node = search.next[node]
    end
    -- straighten: from each kept layer on to the farthest one in clear sight on the same shown level
    local shown = Levels(search, nodes)
    local first = shown[1]
    if level ~= 0 and first ~= level then  -- the start's stretch on the level the caller shows the player on
        for k = 1, #nodes do
            if shown[k] ~= first then break end
            shown[k] = level
        end
    end
    local way, i = {}, 1
    while i <= #nodes do
        local px, py = Centre(g, nodes[i])
        way[#way + 1] = { shown[i], px, py, g.z[nodes[i]] }
        if i == #nodes then break end
        local j = i + 1
        while j + 1 <= #nodes and shown[j + 1] == shown[i] and Clear(g, nodes[i], nodes[j + 1]) do j = j + 1 end
        i = j
    end
    way[1] = { way[1][1], x, y, z or way[1][4] }
    way.hints = Hints(g, nodes, shown)
    return way, search.dist[start] / g.yards - (search.falls[start] or 0) * Route.FALL, nodes
end
