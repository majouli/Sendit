--[[
  BossOrder: the numbers on an instance's boss pins - its bosses (rares not) with a spot (Spots), counted by the
  way walked from the entrance (Entrances, Route: a search from the entrance, run a slice a frame). Until that
  search is done: by the straight line from the entrance; without an entrance: in the data's order. A boss the
  search cannot reach follows the reached ones by its straight line.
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
    local list = {}
    for _, b in ipairs(ns.Spots.Of(id, "boss")) do
        local info = svc and svc.Boss and svc.Boss(b.npc)
        if info and not info.rare then
            list[#list + 1] = { npc = b.npc, x = b.x, y = b.y, level = b.levels and b.levels[1] or 0, index = info.boss or 0 }
        end
    end
    return list
end

local function Number(list, key)
    table.sort(list, function(a, b)
        if a[key] ~= b[key] then return a[key] < b[key] end
        return a.index < b.index
    end)
    local out = {}
    for i, b in ipairs(list) do out[b.npc] = i end
    return out
end

local function Straight(list, at)
    for _, b in ipairs(list) do
        b.line = at and math.sqrt((b.x - at[2]) ^ 2 + (b.y - at[3]) ^ 2) or b.index
    end
end

local function Finish()
    local g, search, list = job.search.grid, job.search, job.list
    local far = 0
    for _, b in ipairs(list) do
        local n = ns.Route.Near(g, b.level, b.x, b.y, nil, search.dist) or ns.Route.Near(g, 0, b.x, b.y, nil, search.dist)
        b.walk = n and search.dist[n] or nil
        if b.walk then far = math.max(far, b.walk) end
    end
    for _, b in ipairs(list) do b.walk = b.walk or (far + 1 + b.line) end
    done[job.id] = Number(list, "walk")
    local id = job.id
    job = nil
    for _, fn in ipairs(listeners) do
        local ok, err = pcall(fn, id)
        if not ok and geterrorhandler then geterrorhandler()(err) end
    end
end

local runner = CreateFrame("Frame")
runner:Hide()
runner:SetScript("OnUpdate", function(self)
    if not job then self:Hide(); return end
    if job.search:Run(BUDGET) then
        self:Hide()
        Finish()
    end
end)

local function Start(id, list, at)
    if job and job.id == id then return end
    local g = ns.Route.Grid(id)
    local search = g and ns.Route.Search(g, at[1], at[2], at[3])
    if not search then return end
    job = { id = id, search = search, list = list }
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
