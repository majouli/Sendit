--[[
  Reach: the yards the player walks to each boss of the instance they are in - one search from the player's spot
  (Route) a slice a frame, then each boss's walk from it (Route.WalkFrom) for BOSS_MS a frame; again once the player
  walked MOVED map pixels. Only while someone wants it (Reach.Want).
  Reach.Want(name, on)  a user of the yards (the compact map's boss bar);  Reach.Of(id) -> { [npc] = yards } | nil
  (the last measure there; a boss no way reaches is missing);  Reach.OnChange(fn(id)) after a new measure
]]
local _, ns = ...
local Reach = {}
ns.Reach = Reach

local SLICE = 4000     -- search steps a frame
local BOSS_MS = 2      -- ms a frame for the bosses' yards once the search is done (at least one boss)
local MOVED = 16       -- map pixels (eight yards) the player walks before a new measure

local wanted, listeners = {}, {}
local result      -- { id, yards = { [npc] = yards } }
local job         -- { id, search, bosses, at, yards, origin }
local last        -- { id, x, y, t } of the measure started last

local driver = CreateFrame("Frame")
driver:Hide()

local function Any() return next(wanted) ~= nil end

local function Start(spot)
    local grid = ns.Route.Warm(spot.id) and ns.Route.Grid(spot.id)  -- never a decode at once (a hitch)
    local search = grid and ns.Route.Search(grid, spot.level, spot.x, spot.y, spot.wz)
    if not search then return end
    last = { id = spot.id, x = spot.x, y = spot.y }
    job = { id = spot.id, search = search, bosses = ns.Spots.Of(spot.id, "boss") or {}, at = 1, yards = {} }
    driver:Show()
end

driver:SetScript("OnUpdate", function(self)
    local j = job
    if not j then return self:Hide() end
    if not j.search.done then
        j.search:Run(SLICE)
        return
    end
    local clock = _G.debugprofilestop
    local began = clock and clock()
    repeat
        local b = j.bosses[j.at]
        if not b then
            job = nil
            self:Hide()
            result = { id = j.id, yards = j.yards }
            for _, fn in ipairs(listeners) do fn(j.id) end
            return
        end
        local level = (b.levels and b.levels[1]) or ns.Nav.LevelAt(j.id, b.x, b.y)
        local yards = ns.Route.WalkFrom(j.search, level, b.x, b.y, b.z)
        if yards then j.yards[b.npc] = yards end
        j.at = j.at + 1
    until began and clock() - began >= BOSS_MS
end)

function Reach.Want(name, on)
    wanted[name] = on or nil
    if not Any() then
        job, last = nil, nil
        driver:Hide()
    end
end

function Reach.Of(id) return result and result.id == id and result.yards or nil end

function Reach.OnChange(fn) listeners[#listeners + 1] = fn end

ns.Tracker.On(function(s, id)
    if not (Any() and s and not s.outside and s.x) or job or ns.Caves.Is(id) then return end
    local spot = ns.Nav.Here()
    if not (spot and spot.id == id) then return end
    if last and last.id == id and (spot.x - last.x) ^ 2 + (spot.y - last.y) ^ 2 < MOVED * MOVED then return end
    Start(spot)
end, "reach")
