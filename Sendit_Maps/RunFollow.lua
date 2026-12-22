--[[
  RunFollow: the run picked follows the group. A boss of the run killed before the run's next one (the group took
  another order) moves the nearest boss still to do - by walk from the player (one search from their spot over the
  walk grid, a slice a frame), else in a straight line - to the top of the player's order (RunPlan.Move); the others
  keep theirs. The goal (RunGoal) follows the order.
  RunFollow.Look() (after each kill change; tests);  RunFollow.Busy() -> a search from the player is running (tests)
]]
local _, ns = ...
local RunFollow = {}
ns.RunFollow = RunFollow

local SLICE = 4000  -- search steps per frame

local snap      -- the picked run's state after the last look: { id, key, next, open = { [npc] = true } }
local pending   -- { id, run, ahead, around (the search from the player), grid }

local function Open(id, npc) return ns.Kills.Killed(id, nil, npc) ~= true and not ns.RunPlan.Skipped(id, npc) end

local function Ahead(id, t)
    local out = {}
    for _, npc in ipairs(ns.RunPlan.Stops(id, t)) do
        if Open(id, npc) then out[#out + 1] = npc end
    end
    return out
end

local function Snap(id, t)
    if not (id and t) then return nil end
    local open = {}
    for _, npc in ipairs(Ahead(id, t)) do open[npc] = true end
    return { id = id, key = ns.TourBar.Key(t), next = ns.RunGoal.Next(id), open = open }
end

-- the boss's spot as the walk grid knows it: level, x, y (map pixels), z
local function Spot(id, npc)
    for _, b in ipairs(ns.Spots.Of(id, "boss")) do
        if b.npc == npc then return (b.levels and b.levels[1]) or ns.Nav.LevelAt(id, b.x, b.y), b.x, b.y, b.z end
    end
end

-- the nearest boss to the top: walked yards from the player where the search reaches it, else a straight line
local function Reorder(p)
    local here = ns.Nav.Here()
    local best, bestD
    for _, npc in ipairs(p.ahead) do
        local level, x, y, z = Spot(p.id, npc)
        local d
        if x and p.around then
            local n = ns.Route.Near(p.grid, level or 0, x, y, z, p.around.dist)
            d = n and p.around.dist[n]
        end
        if not d and x and here then d = math.sqrt((x - here.x) ^ 2 + (y - here.y) ^ 2) + 1e6 end
        if d and (not bestD or d < bestD) then best, bestD = npc, d end
    end
    if not best or best == p.ahead[1] then return end
    local ahead = { best }
    for _, npc in ipairs(p.ahead) do if npc ~= best then ahead[#ahead + 1] = npc end end
    ns.Trace("run follows the group", p.id, best)
    ns.RunPlan.Move(p.id, p.run, ahead)
end

local driver = CreateFrame("Frame")
driver:Hide()
driver:SetScript("OnUpdate", function(self)
    local p = pending
    if not p then return self:Hide() end
    if not p.around:Run(SLICE) then return end
    pending = nil
    self:Hide()
    Reorder(p)
end)

local function Follow(id, t)
    local ahead = Ahead(id, t)
    if #ahead < 2 then return end
    local here = ns.Nav.Here()
    local grid = here and here.id == id and ns.Route.Grid(id)
    local around = grid and ns.Route.Search(grid, here.level, here.x, here.y, here.wz)
    local p = { id = id, run = t, ahead = ahead, around = around, grid = grid }
    if not around then return Reorder(p) end
    pending = p
    driver:Show()
end

function RunFollow.Look()
    local id = ns.Catalog.Here()
    local t = id and ns.TourBar.Picked(id)
    local was, now = snap, Snap(id, t)
    snap = now
    if not (was and now and was.id == now.id and was.key == now.key and was.next and now.open[was.next]) then return end
    for npc in pairs(was.open) do
        if not now.open[npc] and ns.Kills.Killed(id, nil, npc) == true then return Follow(id, t) end
    end
end

function RunFollow.Busy() return pending ~= nil end

local function Fresh() snap = Snap(ns.Catalog.Here(), ns.Catalog.Here() and ns.TourBar.Picked(ns.Catalog.Here())) end

ns.Kills.OnChange(RunFollow.Look)
ns.TourBar.OnPick(Fresh)
ns.RunPlan.OnChange(Fresh)
ns.Tracker.OnRun(Fresh)
