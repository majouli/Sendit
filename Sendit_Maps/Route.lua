--[[
  Route: the way through an instance map, on a grid of cells over the map's pixel plane where each cell
  holds its floor layers (height, level). Two neighbouring layers join when the step between them can be
  walked: up at most UP, down at most DROP (a jump down is fine, not up), so passages above each other
  stay apart; the walk data's jumps across a gap join two layers one way. A fall (down more than STEP_DOWN a
  step) costs FALL yards once where it lands (steps on down without a step up or flat between belong to it), so the way
  takes stairs that are at most that much longer; each layer is searched as two states (its way on falls or not), so a
  step's cost is its own and the search exact. A step onto a
  layer near a wall costs a share more (NEAR_WALL by its clearance, grid.clear) where a middle of full clearance lies
  beyond it and the step is not steeper than FLAT (on a steep ramp the middle's steps would count as falls), so the way
  keeps to a corridor's middle and a narrow passage costs no more than its length. Floors
  come from the client's room models (Walks: Data/Walk.lua); a map without them falls back to its level outlines
  (one flat layer per level, the level changes joining them).
  A search from the goal gives every layer its next step towards it; the way from any spot follows those.
  The grids themselves (Route.Grid / Ready / Warm / OnWarm / Release): RouteGrid.
  Route.Search(grid, level, x, y[, z][, blocked]) -> search | nil (no floor near the goal); z (world height): the goal
    is the floor at that height where floors lie above each other; blocked = { [layer] = true }: never walked (a shut door)
  Route.Goals(grid, level, x, y[, z]) -> { layer, ... } | nil  the layers a search to that spot starts from (the floor
    nearest it, with a height the floors beside it at that height too, without one every floor of its level in its cell)
  search:Run(budget) -> done   (steps per call, at most SLICE_MS a call; nil = to the end)
  Route.Way(search, level, x, y[, z][, layer][, fixZ]) -> { { level, x, y, z }, ..., hints = { { "jump", level, x, y, yards down }, ... } }
    (map pixels, z the floor's height: a drawn map's floor by it; hints: where it jumps down), yards (Route.Yards of
    the start: every yards figure the player sees is that walk), layers walked | nil; layer: the layer walked on
    (Footing) - the start where it lies within SNAP of the spot, unless the located height fixZ lies on another floor
    of its cell (LAYER_TALL nearer: Footing kept a wrong floor stacked over the right one) - then fixZ picks the floor
    straightened: from each kept layer to the farthest one in clear sight (every cell the line touches walkable, none
    nearer a wall than MARGIN unless an end is, its floor within DIP of the line's height), looking on LOOK layers past
    one out of sight
    a point's level changes only where the way stays HOLD yards on the new level (rooms of two levels
    meet along walked borders), so the way shows unbroken on each level; the stretch before the first change is
    shown on the given level (level 0: its floor's), where the player is shown even when the floor's level differs; a
    straight stretch also ends where grid.split(layer) changes (the drawn floor: Art.NodeFloors), so a stretch over a
    third floor never hides from it
  Route.Near(grid, level, x, y[, z, want]) -> layer | nil  the floor nearest a spot (level 0: any level)
  Route.Under(grid, x, y[, z]) -> layer | nil  the layer of the spot's own cell nearest the height (none: its first),
    where a walker located there lands (Footing)
  Route.Centre(grid, layer) -> x, y (map pixels)  the middle of the layer's cell; grid.z[layer] its height (yards)
  Route.Next(search, layer) -> layer | nil  the next step of the way from the layer (nil: the goal)
  Route.WalkFrom(search, level, x, y[, z]) -> yards | nil  the yards Route.Way gives from that spot, without the way
  Route.Yards(search, layer) -> yards | nil  the walk from the layer to the goal (search.dist: its cost, with the wall
    and fall charges)
  Route.Clearance(grid[, pause]) -> one char per layer: its clearance k = 0 where a wall or a missing floor borders
    one of its straight steps, else the straight steps to such a layer (at most CLEAR_MAX); "0".."2" = k, charged;
    "a" / "b" = k 0 / 1 with no straight step onto a charged layer one ring further in (no middle of full clearance
    beyond): not charged, so a narrow ramp costs its length only (RouteGrid keeps it as grid.clear; Route.CLEAR_OF[byte] -> k)
  Route.Moves(grid, layer, fn(other, jump, walled))  every layer a walker on that layer reaches with one step by its
    height (jump: down further than a step up; walled: a wall stands between)
  Route.Walled(grid, layer, dc, dr) -> the layer's wall mask blocks the step to the neighbour cell (dc, dr)
]]
local _, ns = ...
local Route = {}
ns.Route = Route

local SNAP = 12           -- cells: how far a spot off the floor is moved onto it
local LAYER_TALL = 4      -- yards: another floor of the start layer's cell this much nearer the located height wins
local UP, DROP = 2.2, 5   -- yards per straight step: the climb a step allows, the jump down
local LINK_COST = 8       -- map pixels: taking a level change of the outline fallback
local HOLD = 8            -- yards on a new level before the way's level changes
local STEP_DOWN = 3       -- yards down in one step (two yards on) that no stair or ramp has: a fall
local JUMP = 5            -- yards a fall must reach to be named on the way
Route.FALL = 100         -- yards a fall costs on top of its steps
local CLEAR_MAX = 2       -- steps of wall clearance told apart (more counts as this)
local NEAR_WALL = { [0] = 0.25, 0.08, 0 }  -- a step's extra cost onto a layer by its clearance (share of the step)
local FLAT = 1.5          -- yards up or down per straight step beyond which a step is charged no wall (a steep ramp)
local MARGIN = 1          -- clearance a straight stretch keeps between its ends (less where an end has less)
local LOOK = 8            -- nodes looked at past one out of sight when straightening
local DIP = 6             -- yards a straight stretch's floor may leave the height of the line between its ends
local DIAG = math.sqrt(2)
local byte = string.byte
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

function Route.Under(g, x, y, z)
    local c, r = math.floor((x - g.x0) / g.cell), math.floor((y - g.y0) / g.cell)
    if c < 0 or r < 0 or c >= g.cols or r >= g.rows then return nil end
    local first = g.first[r * g.cols + c]
    if not first then return nil end
    local best = first
    for n = first + 1, first + g.count[r * g.cols + c] - 1 do
        if z and math.abs(g.z[n] - z) < math.abs(g.z[best] - z) then best = n end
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

function Route.Walled(g, n, dc, dr)
    local i = DIR[dc * 3 + dr]
    return i ~= nil and Walled(g, n, i)
end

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

-- each layer's wall clearance as one char: 0 where a wall or a missing floor borders one of its four straight steps,
-- else the straight steps to the nearest such layer, at most CLEAR_MAX (pause: called now and then - a warm-up's yield)
local PAUSE_LAYERS = 3000
local CHAR, CLEAR_OF, CHARGED = {}, {}, {}  -- clearance k: "0".."2" charged, "a".."b" in a passage with no middle
for k = 0, CLEAR_MAX do
    CHAR[k] = { [true] = string.char(48 + k), [false] = string.char(k < CLEAR_MAX and 97 + k or 48 + k) }
    CLEAR_OF[48 + k], CHARGED[48 + k] = k, true
    if k < CLEAR_MAX then CLEAR_OF[97 + k] = k end
end
Route.CLEAR_OF = CLEAR_OF
function Route.Clearance(g, pause)
    local z, at, mask, cols, rows, firsts, counts = g.z, g.at, g.mask, g.cols, g.rows, g.first, g.count
    local level, n = {}, #z
    -- the layer of cell idx a step from height zk reaches, the one nearest in height (false: none)
    local function Reach(idx, zk)
        local f = firsts[idx]
        if not f then return false end
        local cnt = counts[idx]
        if cnt == 1 then
            local dz = z[f] - zk
            return dz <= UP and -dz <= DROP and f
        end
        local best, gap = nil, nil
        for o = f, f + cnt - 1 do
            local dz = z[o] - zk
            if dz <= UP and -dz <= DROP then
                if dz < 0 then dz = -dz end
                if not gap or dz < gap then best, gap = o, dz end
            end
        end
        return best or false
    end
    local last = cols * rows
    for k = 1, n do
        if pause and k % PAUSE_LAYERS == 0 then pause() end
        local m, idx, zk = mask[k], at[k], z[k]
        local c = idx % cols
        level[k] = ((m ~= nil and m ~= 0) or c == 0 or c == cols - 1 or idx < cols or idx >= last - cols
            or not (Reach(idx + 1, zk) and Reach(idx - 1, zk) and Reach(idx + cols, zk) and Reach(idx - cols, zk)))
            and 0 or CLEAR_MAX
    end
    -- the rings outwards: a layer beside one of the ring before and not marked nearer
    for ring = 1, CLEAR_MAX - 1 do
        local want = ring - 1
        for k = 1, n do
            if pause and k % PAUSE_LAYERS == 0 then pause() end
            if level[k] == want then
                local idx, zk = at[k], z[k]
                local c = idx % cols
                local o = c < cols - 1 and Reach(idx + 1, zk)
                if o and level[o] == CLEAR_MAX then level[o] = ring end
                o = c > 0 and Reach(idx - 1, zk)
                if o and level[o] == CLEAR_MAX then level[o] = ring end
                o = idx + cols < last and Reach(idx + cols, zk)
                if o and level[o] == CLEAR_MAX then level[o] = ring end
                o = idx >= cols and Reach(idx - cols, zk)
                if o and level[o] == CLEAR_MAX then level[o] = ring end
            end
        end
    end
    -- charged only on the way to a middle: a layer of full clearance is; one nearer a wall is where a straight step
    -- leads onto a charged layer one ring further in (a passage with no middle CLEAR_MAX steps off its walls, or a
    -- bulge of it, costs its length only)
    local out, charged = {}, {}
    for ring = CLEAR_MAX, 0, -1 do
        for k = 1, n do
            if pause and k % PAUSE_LAYERS == 0 then pause() end
            if level[k] == ring then
                local yes = ring == CLEAR_MAX
                if not yes then
                    local idx, zk = at[k], z[k]
                    local c = idx % cols
                    for _, o in ipairs({ c < cols - 1 and Reach(idx + 1, zk), c > 0 and Reach(idx - 1, zk),
                        idx + cols < last and Reach(idx + cols, zk), idx >= cols and Reach(idx - cols, zk) }) do
                        if o and level[o] == ring + 1 and charged[o] then yes = true; break end
                    end
                end
                charged[k], out[k] = yes or nil, CHAR[ring][yes]
            end
        end
    end
    return table.concat(out)
end

local function Clearance(g, n) return g.clear and CLEAR_OF[byte(g.clear, n)] or CLEAR_MAX end

local Methods = {}
local SLICE_MS, CLOCK_EVERY = 2, 200  -- a sliced run stops after this many ms (the clock read every CLOCK_EVERY steps)

-- per diagonal step (STEPS 5..8) the two straight steps beside it
local BESIDE = { [5] = { 1, 3 }, [6] = { 1, 4 }, [7] = { 2, 3 }, [8] = { 2, 4 } }

-- the layer's cheapest state (the way from it follows that state's next steps)
local function Best(search, n)
    return search.walk[n] ~= nil and n + search.layers or n
end

-- a state's cost, next state (nil: the goal), whether that step is a link (Run's tables: a link's next is kept negative)
local function Of(search, state)
    local N = search.layers
    local d, onward
    if state > N then
        d, onward = search.fd[state - N], search.fn[state - N]
    else
        d, onward = search.walk[state], search.next[state]
        if d == nil then d = search.dist[state] end
    end
    if onward and onward < 0 then return d or nil, -onward, true end
    return d or nil, onward, false
end

-- a search's states: layer n (the way on from it is no fall, or it is the goal) and n + layers (the way on goes down
-- into a fall before any step up or flat); a fall is charged on the step into a state of the first kind: the cost of
-- every step depends on its two states alone. The first kind in dist / next (cost, next state), the second (few
-- layers) in fd / fn by layer; once done dist holds each layer's cheapest (Best)
function Methods:Run(budget)
    if self.done then return true end
    local g, dist, nextOf, heap, cost, blocked = self.grid, self.dist, self.next, self.heap, self.cost, self.blocked
    local fd, fn, N = self.fd, self.fn, self.layers
    local cols, rows, clear, at, zs, firsts, counts = g.cols, g.rows, self.clear, g.at, g.z, g.first, g.count
    -- per step: its length, the extra cost onto a layer by its clearance char
    local len, wall = {}, {}
    for si, s in ipairs(STEPS) do
        len[si], wall[si] = s[3] * g.cell, {}
        for b, k in pairs(CLEAR_OF) do wall[si][b] = CHARGED[b] and s[3] * g.cell * NEAR_WALL[k] or 0 end
    end
    local fall, huge = Route.FALL * g.yards, math.huge
    local beside = {}
    local done = 0
    local clock = budget and _G.debugprofilestop
    local began = clock and clock()
    while heap[1] do
        if budget and (done >= budget or (clock and done % CLOCK_EVERY == 0 and done > 0 and clock() - began >= SLICE_MS)) then
            return false
        end
        done = done + 1
        local state, d = Pop(heap, cost)
        local lands = state <= N  -- a fall onto this state lands here: charged on that step
        local node = lands and state or state - N
        if d <= (lands and dist[node] or fd[node]) then
            local idx, z = at[node], zs[node]
            local c = idx % cols
            local r = (idx - c) / cols
            for si = 1, 8 do
                local s = STEPS[si]
                local cc, rr = c + s[1], r + s[2]
                local idx2 = rr * cols + cc
                local first = cc >= 0 and rr >= 0 and cc < cols and rr < rows and firsts[idx2]
                if si <= 4 then
                    beside[si] = first and Step(g, idx2, z, 1, true) or false
                else  -- a diagonal step needs both straight neighbours walkable (no cutting corners)
                    local b = BESIDE[si]
                    first = first and beside[b[1]] and beside[b[2]] and first
                end
                if first then
                    local up, down = DROP * s[3], UP * s[3]  -- searched from the goal: the step runs the other way
                    local wallOf, step, falls = wall[si], len[si], STEP_DOWN * s[3]
                    for other = first, first + counts[idx2] - 1 do
                        local dz = zs[other] - z
                        if dz <= up and -dz <= down and Open(g, other, node, BACK[si]) and not (blocked and blocked[other]) then
                            local more = clear and dz < FLAT * s[3] and -dz < FLAT * s[3] and wallOf[byte(clear, other)] or 0
                            local falling = false
                            if dz > falls then  -- the walker falls
                                falling = true
                                if lands then more = more + fall end
                            elseif dz > 0 and not lands then  -- still going down: the fall below goes on
                                falling = true
                            end
                            local nd = d + step + more
                            if falling then
                                if nd < (fd[other] or huge) then
                                    fd[other], fn[other] = nd, state
                                    Push(heap, cost, other + N, nd)
                                end
                            elseif nd < (dist[other] or huge) then
                                dist[other], nextOf[other] = nd, state
                                Push(heap, cost, other, nd)
                            end
                        end
                    end
                end
            end
            for _, other in ipairs(g.extra[node] or {}) do  -- a jump across a gap, a level change: no fall
                local nd = d + LINK_COST
                if nd < (dist[other] or huge) and not (blocked and blocked[other]) then
                    dist[other], nextOf[other] = nd, -state
                    Push(heap, cost, other, nd)
                end
            end
        end
    end
    -- a layer whose falling state is the cheaper: dist takes that, its own kept in walk
    local walk = self.walk
    for n, d in pairs(fd) do
        if d < (dist[n] or huge) then walk[n], dist[n] = dist[n] or false, d end
    end
    self.done = true
    return true
end

local GOAL_TALL = 4  -- yards: a goal with a height takes the floors this near to it in its cell and the next ones

function Route.Goals(g, level, x, y, z)
    if not g then return nil end
    local goal = Route.Near(g, z and 0 or level, x, y, z)
    if not goal then return nil end
    local out, at = { goal }, g.at[goal]
    if z then  -- its own floor only (with the floors beside it at that height: a boss on a step the grid misses)
        local c, r = at % g.cols, math.floor(at / g.cols)
        for dr = -1, 1 do
            for dc = -1, 1 do
                local cc, rr = c + dc, r + dr
                local first = cc >= 0 and rr >= 0 and cc < g.cols and rr < g.rows and g.first[rr * g.cols + cc]
                for n = first or 1, first and first + g.count[rr * g.cols + cc] - 1 or 0 do
                    if n ~= goal and math.abs(g.z[n] - g.z[goal]) <= GOAL_TALL then out[#out + 1] = n end
                end
            end
        end
        return out
    end
    -- a goal without a height: every floor of its level in that cell (one may be a rock top no one reaches)
    local first = g.first[at]
    for n = first, first + g.count[at] - 1 do
        if n ~= goal and g.level[n] == g.level[goal] then out[#out + 1] = n end
    end
    return out
end

function Route.Search(g, level, x, y, z, blocked)
    local goals = Route.Goals(g, level, x, y, z)
    if not goals then return nil end
    local search = { grid = g, goal = goals[1], dist = {}, next = {}, fd = {}, fn = {}, walk = {},
        layers = #g.z, heap = {}, cost = {}, blocked = blocked, clear = g.clear }  -- the clearance as it is now: a whole search with or without
                                                         -- the wall charge
    for name, fn in pairs(Methods) do search[name] = fn end
    for _, n in ipairs(goals) do
        if not (search.dist[n] or (blocked and blocked[n])) then
            search.dist[n] = 0
            Push(search.heap, search.cost, n, 0)
        end
    end
    return search
end

-- a straight walk from layer a to layer b: every cell the line between their middles touches holds a floor a step
-- from the last one (through a corner exactly: both cells beside it too), none of them nearer a wall than need, none
-- more than DIP above or below the line's height there
local function Clear(g, a, b, need)
    local cols = g.cols
    local ia, ib = g.at[a], g.at[b]
    local c, r = ia % cols, math.floor(ia / cols)
    local dc, dr = ib % cols - c, math.floor(ib / cols) - r
    local sc, sr = dc > 0 and 1 or -1, dr > 0 and 1 or -1
    local nc, nr = math.abs(dc), math.abs(dr)
    local ic, ir = 0, 0
    local z, last = g.z[a], a
    local za, zb = g.z[a], g.z[b]
    while ic < nc or ir < nr do
        local tc, tr = (1 + 2 * ic) * nr, (1 + 2 * ir) * nc  -- when the line leaves the cell across a column, a row
        local lc, lr = c, r
        if tc == tr then
            c, r, ic, ir = c + sc, r + sr, ic + 1, ir + 1
            if not (Step(g, lr * cols + c, z, 1) and Step(g, r * cols + lc, z, 1)) then return false end
        elseif tc < tr then c, ic = c + sc, ic + 1
        else r, ir = r + sr, ir + 1 end
        local at = Step(g, r * cols + c, z, 1)
        if not at or not Open(g, last, at, DIR[(c - lc) * 3 + (r - lr)]) then return false end
        if at ~= b and need > 0 and Clearance(g, at) < need then return false end
        z, last = g.z[at], at
        local share = (ic + ir) / (nc + nr)  -- the floor keeps near the line's own height (a dip: drawn as another floor)
        if math.abs(z - (za + (zb - za) * share)) > DIP then return false end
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
local function Levels(g, nodes, dist)
    local shown = {}
    local i, current = 1, nil
    while i <= #nodes do
        local level, j = g.level[nodes[i]], i
        while j < #nodes and g.level[nodes[j + 1]] == level do j = j + 1 end
        if not current or j == #nodes or (dist[i] - dist[j + 1]) / g.yards >= HOLD then current = level end
        for k = i, j do shown[k] = current end
        i = j + 1
    end
    return shown
end

-- the layer a way from a spot starts on (a height picks the floor itself)
local function Start(search, level, x, y, z)
    local g = search.grid
    local start = Route.Near(g, z and 0 or level, x, y, z, search.dist)
    if not start and level ~= 0 then start = Route.Near(g, 0, x, y, z, search.dist) end
    return start
end

function Route.WalkFrom(search, level, x, y, z)
    local start = search.done and Start(search, level, x, y, z)
    return start and Route.Yards(search, start)
end

-- the layer walked on, unless the located height lies on another floor of its cell (more than LAYER_TALL nearer)
local function Walked(g, layer, fixZ)
    if not fixZ then return layer end
    local idx = g.at[layer]
    local own = math.abs(g.z[layer] - fixZ)
    for n = g.first[idx], g.first[idx] + g.count[idx] - 1 do
        if own - math.abs(g.z[n] - fixZ) > LAYER_TALL then return nil end
    end
    return layer
end

function Route.Way(search, level, x, y, z, layer, fixZ)
    if not search.done then return nil end
    local g = search.grid
    local start
    if layer and not Walked(g, layer, fixZ) then layer, z = nil, fixZ end  -- the located floor, not the one walked
    if layer and search.dist[layer] then  -- the layer walked on
        local cx, cy = Centre(g, layer)
        if (cx - x) ^ 2 + (cy - y) ^ 2 <= (SNAP * g.cell) ^ 2 then start = layer end
    end
    start = start or Start(search, level, x, y, z)
    if not start then return nil end
    local nodes, costs, state, N = {}, {}, Best(search, start), search.layers
    while state do
        local k = #nodes + 1
        local d, onward = Of(search, state)
        nodes[k], costs[k] = state > N and state - N or state, d
        state = onward
    end
    -- straighten: from each kept layer on to the farthest one in clear sight on the same shown level
    local shown = Levels(g, nodes, costs)
    local first = shown[1]
    if level ~= 0 and first ~= level then  -- the start's stretch on the level the caller shows the player on
        for k = 1, #nodes do
            if shown[k] ~= first then break end
            shown[k] = level
        end
    end
    local way, i, split = {}, 1, g.split
    while i <= #nodes do
        local px, py = Centre(g, nodes[i])
        way[#way + 1] = { shown[i], px, py, g.z[nodes[i]] }
        if i == #nodes then break end
        -- the farthest node in sight, looking on LOOK nodes past one out of sight (a pillar, a stair's corner)
        local j, k, miss = i + 1, i + 1, 0
        local a, key = nodes[i], split and split(nodes[i])
        local ca = Clearance(g, a)
        while k + 1 <= #nodes and miss < LOOK and shown[k + 1] == shown[i] and (not split or split(nodes[k + 1]) == key) do
            k = k + 1
            local b = nodes[k]
            if Clear(g, a, b, math.min(MARGIN, ca, Clearance(g, b))) then j, miss = k, 0 else miss = miss + 1 end
        end
        i = j
    end
    way[1] = { way[1][1], x, y, z or way[1][4] }
    way.hints = Hints(g, nodes, shown)
    return way, Route.Yards(search, start), nodes
end

function Route.Next(search, n)
    local _, state = Of(search, Best(search, n))
    return state and (state > search.layers and state - search.layers or state)
end

-- the walk: each step's length, a link's cost (no charges)
function Route.Yards(search, n)
    if not search.dist[n] then return nil end
    local g, N = search.grid, search.layers
    local cols, at, state, yards = g.cols, g.at, Best(search, n), 0
    while true do
        local d, onward, link = Of(search, state)
        if not onward then return yards / g.yards end
        local a, b = state > N and state - N or state, onward > N and onward - N or onward
        if link then
            yards = yards + d - Of(search, onward)
        else
            local diag = at[a] % cols ~= at[b] % cols and math.floor(at[a] / cols) ~= math.floor(at[b] / cols)
            yards = yards + (diag and DIAG or 1) * g.cell
        end
        state = onward
    end
end
