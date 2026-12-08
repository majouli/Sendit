--[[
  BossOrder: the numbers on an instance's boss pins - its bosses with a spot (Spots), each wing (an instance of
  wings: the dungeons service's own dungeon, e.g. Blackrock Spire's lower and upper) counted on its own: with an
  encounter of their own where the instance's data has encounters (no rares, no arena champions or helpers of
  another's fight), counted by the way walked from the entrance to the floor at the boss's height (Entrances,
  Route: a search to each boss in turn, run a slice a frame). Until that is done: by the straight line from the
  entrance; without an entrance: in the data's order. A boss no way reaches follows the reached ones by its line.
  BossOrder.Of(id) -> { [npc] = number };  BossOrder.OnChange(fn(id)) the walked numbers of a map are ready
]]
local _, ns = ...
local BossOrder = {}
ns.BossOrder = BossOrder

local BUDGET = 4000  -- search steps a frame

local done, listeners = {}, {}
local job  -- { id, search, list, at }

local function Bosses(id)
    local svc = Sendit.Service("dungeons")
    local list, encounters = {}, false
    for _, b in ipairs(ns.Spots.Of(id, "boss")) do
        local info = svc and svc.Boss and svc.Boss(b.npc)
        if info and not info.rare then
            encounters = encounters or (info.enc or 0) ~= 0
            list[#list + 1] = { npc = b.npc, x = b.x, y = b.y, z = b.z, level = b.levels and b.levels[1] or 0,
                index = info.boss or 0, enc = info.enc or 0, wing = info.id }
        end
    end
    if not encounters then return list end
    local own = {}
    for _, b in ipairs(list) do if b.enc ~= 0 then own[#own + 1] = b end end
    return own
end

local function Number(list, key)
    table.sort(list, function(a, b)
        if a[key] ~= b[key] then return a[key] < b[key] end
        return a.index < b.index
    end)
    local out, counted = {}, {}
    for _, b in ipairs(list) do
        local w = b.wing or 0
        counted[w] = (counted[w] or 0) + 1
        out[b.npc] = counted[w]
    end
    return out
end

local function Straight(list, at)
    for _, b in ipairs(list) do
        b.line = at and math.sqrt((b.x - at[2]) ^ 2 + (b.y - at[3]) ^ 2) or b.index
    end
end

-- the way from the entrance to each boss: a search to one boss after the other (Route searches towards a goal; a
-- drop or jump only goes one way, so the way back to the entrance is no measure)
local function Finish()
    local g, list, at = job.grid, job.list, job.at
    local far = 0
    for _, b in ipairs(list) do if b.walk then far = math.max(far, b.walk) end end
    for _, b in ipairs(list) do b.walk = b.walk or (far + 1 + b.line) end
    done[job.id] = Number(list, "walk")
    local id = job.id
    job = nil
    for _, fn in ipairs(listeners) do
        local ok, err = pcall(fn, id)
        if not ok and geterrorhandler then geterrorhandler()(err) end
    end
end

-- the next boss's search, or nil when every boss has one
local function NextSearch()
    local b = job.list[job.next]
    if not b then return nil end
    job.next = job.next + 1
    local s = ns.Route.Search(job.grid, b.z and 0 or b.level, b.x, b.y, b.z)
    if not s then return NextSearch() end
    return s, b
end

local runner = CreateFrame("Frame")
runner:Hide()
runner:SetScript("OnUpdate", function(self)
    if not job then self:Hide(); return end
    if not job.search then
        job.search, job.boss = NextSearch()
        if not job.search then
            self:Hide()
            return Finish()
        end
    end
    if job.search:Run(BUDGET) then
        local at, g, dist = job.at, job.grid, job.search.dist
        local n = at[4] and ns.Route.Near(g, 0, at[2], at[3], at[4], dist) or ns.Route.Near(g, at[1], at[2], at[3], nil, dist)
        job.boss.walk = n and dist[n] or nil
        job.search = nil
    end
end)

local function Start(id, list, at)
    if job and job.id == id then return end
    local g = ns.Route.Grid(id)
    if not g then return end
    job = { id = id, list = list, grid = g, at = at, next = 1 }
    runner:Show()
end

function BossOrder.Of(id)
    if done[id] then return done[id] end
    local list = Bosses(id)
    local at = ns.Entrances.Of(id)[1]
    Straight(list, at)
    if at and #list > 1 then Start(id, list, at) end
    return Number(list, "line")
end

function BossOrder.OnChange(fn) listeners[#listeners + 1] = fn end
