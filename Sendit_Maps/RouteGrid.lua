--[[
  RouteGrid: the grids Route walks - an instance's floors decoded from the client's room models (Walks: Data/Walk.lua),
  else its level outlines (one flat layer per level, the level changes joining them).
  Route.Grid(id) -> grid (kept: the instance the player is in and the last other map; not while the walk data may
    still load; grid.split: each layer's drawn floor, Art.NodeFloors; grid.art[layer]: the walk data's art field, one
    char per layer in the order they are added - the drawn floor the client assigns the room the layer lies in, read
    by Art.LayerFloor; a field of another length or with a stray char is ignored; grid.clear: each layer's wall
    clearance (Route.Clearance), worked out a slice a frame once the grid is there - nil until then (searches begun
    before it walk without the wall charge); walk floors only);  Route.Release() lets them go
  Route.Clear(grid) works a grid's clearance out at once (tools, tests)
  Route.Decoded(id) -> grid | nil  the grid when it is decoded already - never a decode, a warm-up or a load
  Route.Warm(id) -> decoded: the map's floors decoded a slice a frame (on entering an instance); Grid finishes it at once
  Route.Ready(id) -> grid | nil: never a decode at once (a hitch) - nil while it warms (a slice a frame), then
    Route.OnWarm(fn(id)) tells - also when Grid finishes a warm-up or decodes a map's walk floors at once; a map
    without walk data gets its outline grid (cheap)
]]
local _, ns = ...
local Route = ns.Route

local MIN_CELL = 4        -- map pixels (two yards)
local MAX_CELLS = 160000  -- outline grids: larger maps get coarser cells
local FLAT = 1000         -- yards between the outline fallback's levels (never a step)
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
-- height (2 digits, in 1/zq yards above z0: quarters unless the map's span needs a coarser zq) + level (+32: 2 digits
-- follow, the steps a wall blocks)
-- (pause: called every PAUSE_CELLS cells - a warm-up's yield)
local PAUSE_CELLS = 3000
local function Decode(w, yards, pause)
    local g = New(w.x0, w.y0, w.cell, w.cols, w.rows, yards)
    local s, i, idx = w.data, 1, 0
    local lastQ, lastLevel = 0, 1
    local zq = w.zq or 4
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
            AddLayer(g, idx, w.z0 + lastQ / zq, lastLevel)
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
                AddLayer(g, idx, w.z0 + q / zq, level, mask)
                lastQ, lastLevel = q, level
                i = i + 3
            end
            i = i + 1
            idx = idx + 1
        end
    end
    local art = w.art
    if type(art) == "string" and #art == #g.z then
        local a = {}
        for n = 1, #art do
            if pause and n % PAUSE_CELLS == 0 then pause() end
            a[n] = B64[byte(art, n)]
            if not a[n] then a = nil; break end
        end
        g.art = a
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
local clearing -- { g, co }: a decoded grid's clearance worked out over frames
local warmer
local onWarm = {}

-- a map's walk floors decoded (sliced, finished at once or decoded at once): its listeners hear it
local function Warmed(id) for _, fn in ipairs(onWarm) do fn(id) end end

-- a decoded grid's clearance, a slice a frame after the warm-up (never inside a decode at once); one at a time
local function Clearing(g)
    if not g or g.outline or g.clear then return end
    if not clearing then
        clearing = { g = g, co = coroutine.create(function() g.clear = Route.Clearance(g, coroutine.yield) end) }
    end
    warmer:Show()
end

-- after a clearance ended: a kept grid still without one (asked for while another worked) is next
local function Next()
    clearing = nil
    for _, g in pairs(grids) do
        if g and not g.outline and not g.clear then return Clearing(g) end
    end
end

function Route.Clear(g)
    if g and not g.outline and not g.clear then g.clear = Route.Clearance(g) end
    if clearing and clearing.g == g then Next() end
end

local function Finish()
    local w = warming
    warming = nil
    while coroutine.status(w.co) ~= "dead" do
        local ok, err = coroutine.resume(w.co)
        if not ok then error(err, 0) end
    end
end

-- a decoded map holds a lot: kept are the instance the player is in (its ways are asked for all the time) and the
-- map asked for now
local function Kept()
    local here = IsInInstance() and select(8, GetInstanceInfo())
    return here and grids[here] ~= nil and { [here] = grids[here] } or {}
end

function Route.Grid(id)
    local finished = warming and warming.id == id
    if finished then Finish() end
    if grids[id] ~= nil then
        if finished then Clearing(grids[id] or nil); Warmed(id) end
        return grids[id] or nil
    end
    warming = nil
    grids = Kept()
    local map = ns.maps[id]
    local t = map and map.w2p
    local yards = t and math.sqrt(t[1] ^ 2 + t[2] ^ 2) or 2  -- map pixels per yard
    local walk = ns.Walks.Of(id)
    local g = (walk and Decode(walk, yards)) or (map and Outlines(map, yards))
    if g and walk then g.split = ns.Art.NodeFloors(id, g) end
    if walk or ns.Walks.Settled() then grids[id] = g or false end
    if g and walk then Clearing(g); Warmed(id) end
    return g
end

function Route.Release() grids, warming, clearing = {}, nil, nil end

function Route.Decoded(id) return grids[id] or nil end

function Route.OnWarm(fn) onWarm[#onWarm + 1] = fn end

function Route.Ready(id)
    if grids[id] ~= nil then return grids[id] or nil end
    if not ns.Walks.Of(id) then return Route.Grid(id) end  -- outlines only: cheap
    Route.Warm(id)
    return nil
end

-- the decode of an instance's floors a slice a frame (WARM_MS), so the first way asked for finds them ready
local WARM_MS = 3
warmer = CreateFrame("Frame")
warmer:Hide()
local function Holds(g) for _, k in pairs(grids) do if k == g then return true end end end
warmer:SetScript("OnUpdate", function(self)
    local w = warming
    if not w then
        local c = clearing
        if not c or not Holds(c.g) then
            Next()
            if not clearing then self:Hide() end
            return
        end
        local clock = debugprofilestop
        local began = clock and clock()
        repeat
            local ok, err = coroutine.resume(c.co)
            if not ok then clearing = nil; self:Hide(); error(err, 0) end
        until coroutine.status(c.co) == "dead" or (began and clock() - began >= WARM_MS)
        if coroutine.status(c.co) == "dead" then Next() end
        return
    end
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
        Clearing(grids[w.id] or nil)
        if not clearing then self:Hide() end
        Warmed(w.id)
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
        if g then g.split = ns.Art.NodeFloors(id, g) end
        grids = Kept()
        grids[id] = g or false
    end)
    warmer:Show()
    return false
end

-- entering an instance (after the walk data's load and the last map's release, both on this event)
warmer:RegisterEvent("PLAYER_ENTERING_WORLD")
ns.Arrival.Also(warmer)
warmer:SetScript("OnEvent", function()
    C_Timer.After(0, function()
        local id = select(8, GetInstanceInfo())
        if IsInInstance() and id then Route.Warm(id) end
    end)
end)
