--[[
  Reachable: the bosses no walk from where the player stands reaches - below a one-way drop (a jump down, a fall)
  the bosses above are out of reach until a way leads back up. Per instance grid once, a slice a frame: its layers
  joined by steps that go both ways as pieces, the one-way steps (Route.Moves: falls, the walk data's jumps; the
  level changes of an outline grid) between pieces; from the player's piece (Footing's layer, else the floor nearest
  the spot) the pieces it reaches, kept per piece; a boss is in reach when one of the layers a search to it starts
  from (Route.Goals) lies on such a piece; on a piece that reaches no boss at all (a misread layer: a roof, a
  pit of one cell) the last verdict stands. A new verdict counts once it held SETTLE s (a fix on the wrong one of two
  stacked floors flips the layer for a moment).
  Reachable.Off(id, npc) -> true: no walk from the player's spot reaches the boss (nil: it does, or not known yet)
  Reachable.OnChange(fn(id)) after the bosses out of reach changed
  Reachable.Pieces(grid[, pause]) -> piece of each layer, onward = { [piece] = { [piece] = true } } (tools, tests)
]]
local _, ns = ...
local Reachable = {}
ns.Reachable = Reachable

local SLICE_MS = 2  -- ms a frame for the pieces
local PAUSE = 400   -- layers between looks at the clock
local SETTLE = 3    -- seconds a new verdict holds before it counts

local listeners = {}
local work          -- { grid, co }: the pieces worked out over frames
local shown = {}    -- { id, off = { [npc] = true } } the verdict told
local seen          -- { grid, piece, off } the verdict for the piece the player stands on now
local pending       -- { off, since } a new verdict waiting for SETTLE
local bosses        -- { id, grid, layers = { [npc] = layer } }

local function Find(parent, n)
    local root = n
    while parent[root] ~= root do root = parent[root] end
    while parent[n] ~= root do
        local up = parent[n]
        parent[n] = root
        n = up
    end
    return root
end

function Reachable.Pieces(g, pause)
    local parent, fromA, toB = {}, {}, {}
    local count = #g.z
    for k = 1, count do parent[k] = k end
    local at
    local function Step(other, jump, walled)
        if walled then return end
        if jump then
            fromA[#fromA + 1], toB[#toB + 1] = at, other
        else
            local a, b = Find(parent, at), Find(parent, other)
            if a ~= b then parent[a] = b end
        end
    end
    for k = 1, count do
        if pause and k % PAUSE == 0 then pause() end
        at = k
        ns.Route.Moves(g, k, Step)
        for _, from in ipairs(g.extra[k] or {}) do fromA[#fromA + 1], toB[#toB + 1] = from, k end  -- from -> k
    end
    for k = 1, count do
        if pause and k % (PAUSE * 4) == 0 then pause() end
        parent[k] = Find(parent, k)
    end
    local onward = {}
    for i = 1, #fromA do
        local a, b = parent[fromA[i]], parent[toB[i]]
        if a ~= b then
            onward[a] = onward[a] or {}
            onward[a][b] = true
        end
    end
    return parent, onward
end

local driver = CreateFrame("Frame")
driver:Hide()
driver:SetScript("OnUpdate", function(self)
    local w = work
    if not w then return self:Hide() end
    local clock = _G.debugprofilestop
    local began = clock and clock()
    repeat
        local ok, err = coroutine.resume(w.co)
        if not ok then
            work = nil
            self:Hide()
            error(err, 0)
        end
    until coroutine.status(w.co) == "dead" or (began and clock() - began >= SLICE_MS)
    if coroutine.status(w.co) == "dead" then
        work = nil
        self:Hide()
    end
end)

local function Start(g)
    if work and work.grid == g then return end
    work = { grid = g, co = coroutine.create(function()
        local piece, onward = Reachable.Pieces(g, coroutine.yield)
        g.piece, g.onward, g.reach = piece, onward, {}
    end) }
    driver:Show()
end

-- the pieces a walk from piece p reaches (kept per piece)
local function From(g, p)
    local got = g.reach[p]
    if got then return got end
    local set, queue, i = { [p] = true }, { p }, 1
    while queue[i] do
        for o in pairs(g.onward[queue[i]] or {}) do
            if not set[o] then
                set[o] = true
                queue[#queue + 1] = o
            end
        end
        i = i + 1
    end
    g.reach[p] = set
    return set
end

-- each boss's goal layers as Route.Search starts from them (Route.Goals: a boss on a step the grid misses has the
-- floors beside it too)
local function Bosses(id, g)
    if bosses and bosses.id == id and bosses.grid == g then return bosses.layers end
    local layers = {}
    for _, b in ipairs(ns.Spots.Of(id, "boss") or {}) do
        local level = (b.levels and b.levels[1]) or ns.Nav.LevelAt(id, b.x, b.y)
        layers[b.npc] = ns.Route.Goals(g, b.z and 0 or level, b.x, b.y, b.z)
    end
    bosses = { id = id, grid = g, layers = layers }
    return layers
end

local function PlayerLayer(id, g)
    local layer, grid = ns.Footing.Layer(id)
    if layer and grid == g then return layer end
    local h = ns.Nav.Here()
    if h and h.id == id and h.x then return ns.Route.Near(g, 0, h.x, h.y, h.wz) end
end

local function Same(a, b)
    for k in pairs(a) do if not b[k] then return false end end
    for k in pairs(b) do if not a[k] then return false end end
    return true
end

local function Tell(id) for _, fn in ipairs(listeners) do fn(id) end end

local function Look(s, id)
    if not (s and id) or ns.Caves.Is(id) then return end
    local g = ns.Route.Decoded(id)
    if not g or not (ns.Spots.Of(id, "boss") or {})[1] then return end
    if not g.piece then return Start(g) end
    local layer = PlayerLayer(id, g)
    if not layer then return end
    local piece = g.piece[layer]
    if not (seen and seen.grid == g and seen.piece == piece) then
        local set, off, all, out = From(g, piece), {}, 0, 0
        for npc, goals in pairs(Bosses(id, g)) do
            all = all + 1
            local reached = false
            for _, n in ipairs(goals) do reached = reached or set[g.piece[n]] == true end
            if not reached then off[npc], out = true, out + 1 end
        end
        -- a piece that reaches no boss at all: the layer misread (a roof, a pit) - no verdict
        seen = { grid = g, piece = piece, off = out < all and off or nil }
    end
    if not seen.off then  -- no verdict there: the last one stands
        pending = nil
        return
    end
    if Same(seen.off, shown.id == id and shown.off or {}) then
        pending = nil
        return
    end
    local now = GetTime()
    if not (pending and Same(pending.off, seen.off)) then
        pending = { off = seen.off, since = now }
        return
    end
    if now - pending.since < SETTLE then return end
    shown, pending = { id = id, off = seen.off }, nil
    if Sendit.Debug.On() then
        local names = {}
        for npc in pairs(seen.off) do names[#names + 1] = npc end
        ns.Trace("out of reach", id, table.concat(names, " "))
    end
    Tell(id)
end
ns.Tracker.On(Look, "reachable")

function Reachable.Off(id, npc) return shown.id == id and shown.off[npc] or nil end

function Reachable.OnChange(fn) listeners[#listeners + 1] = fn end

-- a new place: nothing is out of reach until the walk there says so
local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
ns.Arrival.Also(events)
events:SetScript("OnEvent", function()
    local was = shown.id
    shown, seen, pending, bosses = {}, nil, nil, nil
    if was then Tell(was) end
end)
