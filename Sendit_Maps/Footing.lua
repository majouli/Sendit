--[[
  Footing: the walk layer (Route grid) the player stands on, from the path walked - inside a cave (the client gives
  no height there) and inside an instance with walk data (the Locator's height is off by yards, so where floors lie
  above each other the height alone flips between them and the way shown with it).
  It keeps every layer the walk so far can explain, each with its detour: the steps a walker on it needed beyond the
  cells the player crossed (Route.Moves: stairs up and down; a jump down costs JUMP more, a step through a wall WALL
  more - a read beside a railing lies behind it, the player does not). A move to
  another cell keeps the layers there within TOL of the least detour - a balcony over a spiral stair stays a
  candidate until the ways part, a layer only reached down a ramp and round under it drops out. The level is
  known while the least detour's layers share one; then a cave's Caves.Ground hears it.
  A read no candidate explains (an edge or a narrow ramp the walk cells miss, a fall, a port, a located spot thrown
  beside the way) is taken for an edge ASTRAY times in a row and within NEAR cells of the last cell explained; after
  that it starts over: in a cave with the layers of the floor that alone has ground there (Caves.FloorAt), else of
  every floor - the highest not above the last height (a fall lands on the next floor down); in an instance with the
  layer nearest the located height (its cell's; one a few cells off where the cell lacks a floor near it). Off the walk data (a rock) a cave's floor that alone has ground there counts,
  and the next walk cell starts over. In an instance a walk whose least detour's layers lie over OFF yards from the
  located height on every read for OFF_TIME s (fixes no more doubtful than OFF_DOUBT, not in the first SETTLE s)
  starts over there too (a start on the wrong one of two floors above each other is never undone by the walk alone,
  both explain it).
  Footing.Get(id) -> level, z (yards) | nil;  Footing.Layer(id) -> layer, grid | nil  the layer stood on (of the least
  detour's the lowest, the one Get's height is of) and the grid it is of;  Footing.Tracks(id) -> it follows that map
  (cave or instance with walk data);  Footing.Feed(wx, wy, wz[, doubt]) one read (tests, offline replays; doubt:
  the fix's, yards)
]]
local _, ns = ...
local Footing = {}
ns.Footing = Footing

local TICK = 0.1    -- seconds between reads of the position
local TOL = 4       -- steps of detour a candidate may have beyond the least
local JUMP = 2      -- steps a jump down counts extra (stairs are walked more often than ledges jumped off)
local WALL = 3      -- steps a step through a wall counts extra
local LONGEST = 40  -- cells a move may cross; a longer one starts over
local CLIMB = 2.2   -- yards: a layer this much above the last height still counts as landed on
local ASTRAY = 5    -- reads in a row no candidate explains before it starts over
local NEAR = 2      -- cells: closer to the last cell explained is never a start over
local OFF = 8       -- yards between the located height and every least detour layer: the walk may be on a wrong floor
local OFF_TIME = 3  -- seconds that must hold before it starts over (a located height strays that far for a moment)
local OFF_DOUBT = 6 -- yards: a fix more doubtful than this tells no floor by its height
local SETTLE = 10   -- seconds after following a map before the height may start the walk over (the first fixes are rough)

local on, cave, grid, w2p, held, cell, level, height, layer, offSince, followedAt
local astray = 0

local Plain = Sendit.Safe.IsNumber

-- one more read no candidate explains, at cell c, r: true while it is still taken for an edge
local function Astray(c, r)
    astray = astray + 1
    if not held then return false end
    local away = math.max(math.abs(c - cell % grid.cols), math.abs(r - math.floor(cell / grid.cols)))
    return astray < ASTRAY or away <= NEAR
end

-- the candidates in cell idx after a move across moved cells: { layer = detour } (least 0) | nil
local function Spread(idx, moved)
    local cost, buckets, limit = {}, {}, moved + TOL
    for node, detour in pairs(held) do
        cost[node] = detour
        buckets[detour] = buckets[detour] or {}
        table.insert(buckets[detour], node)
    end
    local found, least = {}, nil
    local k = 0
    while k <= limit do
        for _, node in ipairs(buckets[k] or {}) do
            if cost[node] == k then
                if grid.at[node] == idx then
                    found[node] = math.max(0, k - moved)
                    if not least then
                        least = found[node]
                        limit = math.min(limit, k + TOL)
                    end
                end
                ns.Route.Moves(grid, node, function(other, jump, walled)
                    local c = k + 1 + (jump and JUMP or 0) + (walled and WALL or 0)
                    if c <= limit and c < (cost[other] or math.huge) then
                        cost[other] = c
                        buckets[c] = buckets[c] or {}
                        table.insert(buckets[c], other)
                    end
                end)
            end
        end
        k = k + 1
    end
    if not least then return nil end
    local out = {}
    for node, detour in pairs(found) do
        if detour <= least + TOL then out[node] = detour - least end
    end
    return out
end

-- an instance's layer where a walker located at x, y (map pixels), height wz lands: of its own cell the one nearest the
-- height; where that lies over OFF yards off and a cell nearby has a floor nearer it, that floor (a doorway or stair
-- whose cell lacks the floor walked on)
local function AtHeight(x, y, wz)
    local under = ns.Route.Under(grid, x, y, wz)
    if not (wz and under) or math.abs(grid.z[under] - wz) <= OFF then return under end
    local near = ns.Route.Near(grid, 0, x, y, wz)
    if near and math.abs(grid.z[near] - wz) < math.abs(grid.z[under] - wz) then return near end
    return under
end

-- a start over in cell idx (map pixels x, y): a cave's floor with ground there (the highest not above the last
-- height); an instance's layer nearest the located height wz
local function Landed(idx, x, y, wx, wy, wz)
    local first = grid.first[idx]
    if not cave then return { [AtHeight(x, y, wz)] = 0 } end
    local only = ns.Caves.FloorAt(cave, wx, wy)
    local out, best = {}, nil
    for n = first, first + grid.count[idx] - 1 do
        if not only or grid.level[n] == only then out[n] = 0 end
    end
    if not next(out) then
        for n = first, first + grid.count[idx] - 1 do out[n] = 0 end
    end
    for n in pairs(out) do
        if height and grid.z[n] <= height + CLIMB and (not best or grid.z[n] > grid.z[best]) then best = n end
    end
    return best and { [best] = 0 } or out
end

local function Settle()
    local lv, low
    layer = nil
    for node, detour in pairs(held) do
        if detour == 0 then
            if lv == nil then lv = grid.level[node] elseif lv ~= grid.level[node] then lv = false end
            if not low or grid.z[node] < low then low, layer = grid.z[node], node end
        end
    end
    height = low
    level = lv or nil
    if level and cave then ns.Caves.Ground(cave, level) end
end

-- every read: true once the least detour's layers all lay over OFF yards from the located height wz on each read of
-- OFF_TIME s (each with doubt known and at most OFF_DOUBT, SETTLE s after following); any other read starts it anew
local function Strayed(wz, doubt)
    local now = GetTime()
    local off = 0
    if held and wz and doubt and doubt <= OFF_DOUBT and followedAt and now - followedAt >= SETTLE then
        off = math.huge
        for node, detour in pairs(held) do
            if detour == 0 then off = math.min(off, math.abs(grid.z[node] - wz)) end
        end
    end
    if off <= OFF then
        offSince = nil
        return false
    end
    offSince = offSince or now
    if now - offSince < OFF_TIME then return false end
    offSince = nil
    return true
end

-- a start over at the located height where Strayed says so
local function Restart(x, y, wz, doubt)
    if cave or not Strayed(wz, doubt) then return end
    local under = AtHeight(x, y, wz)
    if held[under] ~= 0 then
        held = { [under] = 0 }
        Settle()
    end
end

function Footing.Feed(wx, wy, wz, doubt)
    if not grid then return end
    local x = w2p[1] * wx + w2p[2] * wy + w2p[3]
    local y = w2p[4] * wx + w2p[5] * wy + w2p[6]
    local c, r = math.floor((x - grid.x0) / grid.cell), math.floor((y - grid.y0) / grid.cell)
    if c < 0 or r < 0 or c >= grid.cols or r >= grid.rows then
        offSince = nil
        return
    end
    local idx = r * grid.cols + c
    if idx == cell then
        astray = 0
        return Restart(x, y, wz, doubt)
    end
    if not grid.first[idx] then
        offSince = nil
        if Astray(c, r) or not cave then return end
        local only = ns.Caves.FloorAt(cave, wx, wy)
        if only then
            held, cell, level, layer, astray = nil, nil, only, nil, 0
            ns.Caves.Ground(cave, only)
        end
        return
    end
    local spread
    if held then
        local moved = math.max(math.abs(c - cell % grid.cols), math.abs(r - math.floor(cell / grid.cols)))
        spread = moved <= LONGEST and Spread(idx, moved)
        if not spread and Astray(c, r) then
            offSince = nil
            return
        end
    end
    held, cell, astray = spread or Landed(idx, x, y, wx, wy, wz), idx, 0
    Settle()
    Restart(x, y, wz, doubt)
end

-- the position read: a cave's from the client; an instance's as the Locator shows it
local function Read()
    if cave then
        local wx, wy = UnitPosition("player")
        if Plain(wx) and Plain(wy) then return wx, wy end
        return nil
    end
    local x, y, z, _, _, _, doubt = ns.Locator.Shown()
    if Plain(x) and Plain(y) then return x, y, Plain(z) and z or nil, Plain(doubt) and doubt or nil end
end

local ticker = CreateFrame("Frame")
ticker:Hide()
ticker:SetScript("OnUpdate", function(self, elapsed)
    self.wait = (self.wait or 0) - elapsed
    if self.wait > 0 then return end
    self.wait = TICK
    local wx, wy, wz, doubt = Read()
    if wx then Footing.Feed(wx, wy, wz, doubt) end
end)

-- follow the cave the player is in, else the instance (once its floors are decoded: Route.Ready never decodes at once)
local function Follow(id)
    on, cave, grid, w2p, held, cell, level, height, layer, astray, offSince = nil, nil, nil, nil, nil, nil, nil, nil, nil, 0, nil
    followedAt = GetTime()
    local map = id and ns.maps[id]
    if map and map.cave and ns.walk and ns.walk[id] then
        on, cave, grid, w2p = id, id, ns.Route.Grid(id), map.w2p
    else
        id = ns.Catalog.Here()
        map = id and ns.maps[id]
        if map and not map.cave and ns.Walks.Of(id) then
            local g = ns.Route.Ready(id)
            if g then on, grid, w2p = id, g, map.w2p end
        end
    end
    ticker:SetShown(grid ~= nil)
    if grid then
        local wx, wy, wz, doubt = Read()
        if wx then Footing.Feed(wx, wy, wz, doubt) end
    end
end

function Footing.Get(id)
    if id ~= nil and id == on and level then return level, height end
    return nil
end

function Footing.Layer(id)
    if id ~= nil and id == on and layer then return layer, grid end
    return nil
end

function Footing.Tracks(id) return id ~= nil and id == on end

ns.Caves.OnChange(Follow)
ns.Route.OnWarm(function(id) if id == ns.Catalog.Here() and id ~= on then Follow(ns.Caves.Here()) end end)
local events = CreateFrame("Frame")
pcall(events.RegisterEvent, events, "PLAYER_ENTERING_WORLD")
ns.Arrival.Also(events)
events:SetScript("OnEvent", function() Follow(ns.Caves.Here()) end)
