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
  layer nearest the located height. Off the walk data (a rock) a cave's floor that alone has ground there counts,
  and the next walk cell starts over.
  Footing.Get(id) -> level, z (yards) | nil;  Footing.Tracks(id) -> it follows that map (cave or instance with walk
  data);  Footing.Feed(wx, wy, wz) one read (tests, offline replays)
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

local on, cave, grid, w2p, held, cell, level, height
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

-- a start over in cell idx: a cave's floor with ground there (the highest not above the last height); an
-- instance's layer nearest the located height wz
local function Landed(idx, wx, wy, wz)
    local first = grid.first[idx]
    if not cave then
        local best
        for n = first, first + grid.count[idx] - 1 do
            if not best or (wz and math.abs(grid.z[n] - wz) < math.abs(grid.z[best] - wz)) then best = n end
        end
        return { [best] = 0 }
    end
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
    for node, detour in pairs(held) do
        if detour == 0 then
            if lv == nil then lv = grid.level[node] elseif lv ~= grid.level[node] then lv = false end
            if not low or grid.z[node] < low then low = grid.z[node] end
        end
    end
    height = low
    level = lv or nil
    if level and cave then ns.Caves.Ground(cave, level) end
end

function Footing.Feed(wx, wy, wz)
    if not grid then return end
    local x = w2p[1] * wx + w2p[2] * wy + w2p[3]
    local y = w2p[4] * wx + w2p[5] * wy + w2p[6]
    local c, r = math.floor((x - grid.x0) / grid.cell), math.floor((y - grid.y0) / grid.cell)
    if c < 0 or r < 0 or c >= grid.cols or r >= grid.rows then return end
    local idx = r * grid.cols + c
    if idx == cell then
        astray = 0
        return
    end
    if not grid.first[idx] then
        if Astray(c, r) or not cave then return end
        local only = ns.Caves.FloorAt(cave, wx, wy)
        if only then
            held, cell, level, astray = nil, nil, only, 0
            ns.Caves.Ground(cave, only)
        end
        return
    end
    local spread
    if held then
        local moved = math.max(math.abs(c - cell % grid.cols), math.abs(r - math.floor(cell / grid.cols)))
        spread = moved <= LONGEST and Spread(idx, moved)
        if not spread and Astray(c, r) then return end
    end
    held, cell, astray = spread or Landed(idx, wx, wy, wz), idx, 0
    Settle()
end

-- the position read: a cave's from the client; an instance's as the Locator shows it
local function Read()
    if cave then
        local wx, wy = UnitPosition("player")
        if Plain(wx) and Plain(wy) then return wx, wy end
        return nil
    end
    local x, y, z = ns.Locator.Shown()
    if Plain(x) and Plain(y) then return x, y, Plain(z) and z or nil end
end

local ticker = CreateFrame("Frame")
ticker:Hide()
ticker:SetScript("OnUpdate", function(self, elapsed)
    self.wait = (self.wait or 0) - elapsed
    if self.wait > 0 then return end
    self.wait = TICK
    local wx, wy, wz = Read()
    if wx then Footing.Feed(wx, wy, wz) end
end)

-- follow the cave the player is in, else the instance (once its floors are decoded: Route.Ready never decodes at once)
local function Follow(id)
    on, cave, grid, w2p, held, cell, level, height, astray = nil, nil, nil, nil, nil, nil, nil, nil, 0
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
        local wx, wy, wz = Read()
        if wx then Footing.Feed(wx, wy, wz) end
    end
end

function Footing.Get(id)
    if id ~= nil and id == on and level then return level, height end
    return nil
end

function Footing.Tracks(id) return id ~= nil and id == on end

ns.Caves.OnChange(Follow)
ns.Route.OnWarm(function(id) if id == ns.Catalog.Here() and id ~= on then Follow(ns.Caves.Here()) end end)
local events = CreateFrame("Frame")
pcall(events.RegisterEvent, events, "PLAYER_ENTERING_WORLD")
events:SetScript("OnEvent", function() Follow(ns.Caves.Here()) end)
