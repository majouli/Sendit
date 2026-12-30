--[[
  BossOrder: the numbers on an instance's boss pins - its bosses with a spot (Spots), each wing (an instance of
  wings: the dungeons service's own dungeon, e.g. Blackrock Spire's lower and upper) counted on its own: with an
  encounter of their own where the instance's data has encounters (no rares, no arena champions or helpers of
  another's fight), counted by the way walked from the nearest entrance to the floor at the boss's height (Entrances,
  Route: a search to each boss in turn, run a slice a frame, its walks measured MEASURE_MS a frame, on a grid decoded a
  slice a frame - never at once). Until that is done: by the straight line from the
  entrance; without an entrance: in the data's order. A boss no way reaches follows the reached ones by its line.
  BossOrder.Of(id) -> { [npc] = number } (the wing's first run's order once the walks are known, else by walk);  BossOrder.OnChange(fn(id)) the walked numbers of a map are ready
  BossOrder.Walks(id) -> { bosses = { { npc, wing, index, level, x, y, z }, ... }, entry = { [i] = yards from the
    nearest entrance }, door = { [i] = that entrance's index in Entrances.Of },
    pair = { [i] = { [j] = yards from boss i to boss j } }, ways = { [i] = { [j] = way } }, entryWays = { [i] = way } }
    | nil (not walked yet; a pair no way joins: nil). ways / entryWays (Route.Way's points) only where measured beforehand.
  Measured beforehand: the walk part's walks of an instance (service "mapsWalk" Walked(id), made by BossOrder.Measure
    offline) are taken when every boss they measured is still there - no search in the game; a boss whose spot was
    learned elsewhere since (Spots) keeps the measured walk (its leg ends at the measured spot); a boss only learned in
    game (not in the data) has none (bosses[i].unmeasured: numbered after the walked ones, its legs searched).
  BossOrder.Measure(id) -> walks with the ways, every search run at once (tools; seconds for a big instance)
]]
local _, ns = ...
local BossOrder = {}
ns.BossOrder = BossOrder

local BUDGET = 4000  -- search steps a frame

local done, walks, listeners = {}, {}, {}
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

-- the walks of a list measured (each boss its walk from the nearest entrance, the yards from each other boss): the
-- table Walks gives; a boss no way reaches is numbered after the reached ones, by its line
local function Table(list)
    local w = { bosses = {}, entry = {}, door = {}, pair = {}, ways = {}, entryWays = {} }
    for i, b in ipairs(list) do
        w.bosses[i] = { npc = b.npc, wing = b.wing, index = b.index, level = b.level, x = b.x, y = b.y, z = b.z }
        w.entry[i], w.door[i], w.entryWays[i] = b.entry, b.door, b.entryWay
        w.pair[i], w.ways[i] = {}, {}
    end
    for j, b in ipairs(list) do
        for i, yards in pairs(b.from or {}) do w.pair[i][j] = yards end
        for i, way in pairs(b.ways or {}) do w.ways[i][j] = way end
    end
    return w
end

local function Numbers(id, list, w)
    local far = 0
    for i in ipairs(list) do if w.entry[i] then far = math.max(far, w.entry[i]) end end
    for i, b in ipairs(list) do b.walk = w.entry[i] or (far + 1 + b.line) end
    walks[id], done[id] = w, Number(list, "walk")
end

local function Tell(id)
    for _, fn in ipairs(listeners) do
        local ok, err = pcall(fn, id)
        if not ok and geterrorhandler then geterrorhandler()(err) end
    end
end

local function Finish()
    local id, list = job.id, job.list
    local w = Table(list)
    local lost = {}
    for i, b in ipairs(list) do if not w.entry[i] then lost[#lost + 1] = b.npc end end
    ns.Trace("walks searched done", id, #list, "bosses, no way from an entrance:", table.concat(lost, " "))
    Numbers(id, list, w)
    job = nil
    Tell(id)
end

-- the next boss's search, or nil when every boss has one
local function NextSearch(j)
    local b = j.list[j.next]
    if not b then return nil end
    j.next = j.next + 1
    local s = ns.Route.Search(j.grid, b.z and 0 or b.level, b.x, b.y, b.z)
    if not s then return NextSearch(j) end
    return s, b
end

-- a boss's search done: its walk from the nearest entrance (an instance of wings has one per wing) and the way from
-- every other boss to it (j.keep: the ways too, straightened, as Route.Way gives them); timed: at most MEASURE_MS a
-- call, then false - called again it goes on (j.mi: the next boss to measure from)
local MEASURE_MS = 2
local function Measured(j, b, search, timed)
    local g, dist = j.grid, search.dist
    local clock = timed and _G.debugprofilestop
    local began = clock and clock()
    if not j.mi then
        b.walk, b.entry, b.door, b.entryWay = nil, nil, nil, nil
        for e, at in ipairs(j.doors) do
            local n = at[4] and ns.Route.Near(g, 0, at[2], at[3], at[4], dist) or ns.Route.Near(g, at[1], at[2], at[3], nil, dist)
            if n and dist[n] and (not b.walk or dist[n] < b.walk) then b.walk, b.entry, b.door = dist[n], ns.Route.Yards(search, n), e end
        end
        if j.keep and b.door then
            local at = j.doors[b.door]
            b.entryWay = ns.Route.Way(search, at[4] and 0 or at[1], at[2], at[3], at[4])
        end
        b.from, b.ways, j.mi = {}, j.keep and {} or nil, 1
    end
    while j.list[j.mi] do
        local i, o = j.mi, j.list[j.mi]
        j.mi = i + 1
        if o ~= b then
            local m = ns.Route.Near(g, o.z and 0 or o.level, o.x, o.y, o.z, dist)
            if m and dist[m] then
                b.from[i] = ns.Route.Yards(search, m)
                if j.keep then b.ways[i] = ns.Route.Way(search, o.z and 0 or o.level, o.x, o.y, o.z) end
            end
        end
        if began and clock() - began >= MEASURE_MS then return false end
    end
    j.mi = nil
    return true
end

local runner = CreateFrame("Frame")
runner:Hide()
local function Step(self)
    if not job then self:Hide(); return end
    if not job.search then
        job.search, job.boss = NextSearch(job)
        if not job.search then
            self:Hide()
            return Finish()
        end
    end
    if job.search.done then  -- measured the frames after the search's last slice
        if Measured(job, job.boss, job.search, true) then job.search = nil end
    else
        job.search:Run(BUDGET)
    end
end
runner:SetScript("OnUpdate", function(self) ns.Perf.Time("boss order", Step, self) end)


-- the walks measured beforehand (the walk part's, tools: BossOrder.Measure) when they are of these very bosses
local function Ready(id, list)
    local svc = Sendit.Service("mapsWalk")
    local w = svc and svc.Walked and svc.Walked(id)
    if not w then return nil, svc and "none for this map" or "walk part not loaded" end
    local at, known = {}, 0
    for i, o in ipairs(w.bosses) do at[o.npc] = i end
    for _, b in ipairs(list) do if at[b.npc] then known = known + 1 end end
    if known ~= #w.bosses then return nil, ("%d bosses measured, %d of them now"):format(#w.bosses, known) end
    if known == #list then
        local same = true
        for i, b in ipairs(list) do same = same and at[b.npc] == i end
        if same then return w end
    end
    -- the list's own order, a boss only learned in game (Spots) without walks: no way known to it yet
    local r = { bosses = {}, entry = {}, door = {}, pair = {}, ways = {}, entryWays = {} }
    for i, b in ipairs(list) do
        local m = at[b.npc]
        r.bosses[i] = m and w.bosses[m] or { npc = b.npc, wing = b.wing, index = b.index, level = b.level, x = b.x,
            y = b.y, z = b.z, unmeasured = true }
        r.pair[i], r.ways[i] = {}, {}
        if m then
            r.entry[i], r.door[i], r.entryWays[i] = w.entry[m], w.door[m], w.entryWays and w.entryWays[m]
            for j, o in ipairs(list) do
                local n = at[o.npc]
                if n then r.pair[i][j], r.ways[i][j] = w.pair[m] and w.pair[m][n], w.ways and w.ways[m] and w.ways[m][n] end
            end
        end
    end
    return r
end

-- the walks measured beforehand need no grid; a search waits for the grid's decode a slice a frame (Route.Ready) -
-- never decoded at once here (a pin's drawing asks for the order: 100-580 ms frames on each instance browsed)
local waiting = {}
local function Start(id, list, at)
    if job and job.id == id then return end
    ns.Walks.Of(id)  -- the walk part loads (out of combat) before its measured walks are asked
    local w, why = Ready(id, list)
    if w then
        ns.Trace("walks measured beforehand", id, #list, "bosses")
        Numbers(id, list, w)
        return C_Timer.After(0, function() Tell(id) end)  -- not inside the caller's drawing
    end
    local g = ns.Route.Ready(id)
    if not g then
        waiting[id] = { list = list, at = at }
        return
    end
    ns.Slow("boss order searched", id, why)  -- in the slow list: why the walks measured beforehand were not taken
    ns.Trace("walks searched", id, why)
    job = { id = id, list = list, grid = g, at = at, doors = ns.Entrances.Of(id), next = 1 }
    runner:Show()
end
ns.Route.OnWarm(function(id)
    local w = waiting[id]
    if not w or done[id] then return end
    waiting[id] = nil
    Start(id, w.list, w.at)
end)

-- the numbers of the wing's first run (every boss in the shortest order keeping TourRules):
-- the order a group walks, not the distance from the door (bosses 80 yd left and 85 yd right were 1 and 2); bosses no
-- run takes (events, summons) after them by their walk
local function RunNumbers(id, byWalk)
    local tours = ns.Tours and ns.Tours.Of(id)
    if not tours then return nil end
    local first, out, counted = {}, {}, {}
    for _, t in ipairs(tours) do
        local w = t.wing or 0
        if not first[w] and not t.name then first[w] = t end  -- the player's own runs number nothing
    end
    for w, t in pairs(first) do
        for _, npc in ipairs(t.stops or {}) do
            counted[w] = (counted[w] or 0) + 1
            out[npc] = counted[w]
        end
    end
    local rest = {}
    for npc, n in pairs(byWalk) do if not out[npc] then rest[#rest + 1] = { npc = npc, n = n } end end
    table.sort(rest, function(a, b) return a.n < b.n end)
    local wingOf = {}
    for _, b in ipairs(Bosses(id)) do wingOf[b.npc] = b.wing or 0 end
    for _, r in ipairs(rest) do
        local w = wingOf[r.npc] or 0
        counted[w] = (counted[w] or 0) + 1
        out[r.npc] = counted[w]
    end
    return out
end

function BossOrder.Of(id)
    if done[id] then return RunNumbers(id, done[id]) or done[id] end
    local list = Bosses(id)
    local at = ns.Entrances.Of(id)[1]
    Straight(list, at)
    if at and #list > 1 then Start(id, list, at) end
    return done[id] or Number(list, "line")
end

function BossOrder.Measure(id)
    local g = ns.Route.Grid(id)
    ns.Route.Clear(g)  -- as the game walks once the clearance is worked out
    local list = Bosses(id)
    local at = ns.Entrances.Of(id)[1]
    if not (g and at and #list > 1) then return nil end
    Straight(list, at)
    local j = { id = id, list = list, grid = g, doors = ns.Entrances.Of(id), next = 1, keep = true }
    while true do
        local search, b = NextSearch(j)
        if not search then break end
        search:Run()
        Measured(j, b, search)
    end
    return Table(list)
end

function BossOrder.Walks(id) return walks[id] end

function BossOrder.OnChange(fn) listeners[#listeners + 1] = fn end
