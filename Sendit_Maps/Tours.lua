--[[
  Tours: ready-made runs through an instance - per wing the order of its bosses that walks least from the entrance
  (BossOrder.Walks: the walked yards between the entrance and every boss and between the bosses), keeping
  TourRules (a boss after the ones it needs dead, the wing's last boss last, summoned ones out) and leaving out the
  bosses BossTally counts as optional (event, quest, rare or summoned ones):
    "all"  every boss a way reaches, ending at the wing's last boss (anywhere when it has none); the bosses no way
           from the entrance reaches (a gap in the walk data: a ladder, a lift) after the others, before the last boss,
           nearest first by the straight line - in tour.lost, they have no leg;
    "end"  to the wing's last boss with what it needs and only the bosses close to the way there (a detour of at most
           DETOUR of the entrance's way to it); left out when the wing has no last boss or it is the same run as "all";
    Where a wing has a recorded full run of SURE runs or more (Data/RunGuides.lua), "all" goes in its order (the bosses it lacks after them):
           the walk's shortest order knows no crystals, doors or events that set the order groups play in;
    "guide:<i>" a way groups really play it (Data/RunGuides.lua, recorded runs: the full run, a fast one to the same
           last boss, a popular one), right after its wing's runs, in the recorded order; tour.guide = the entry (kind,
           minutes, runs, of); one the same as a run above is left out;
    "own:<name>" a run the player saved (OwnTours), after the instance's own runs, with its name.
  Up to EXACT bosses the order is the best there is (every subset tried, Held-Karp); more get a nearest-neighbour
  start improved by reversing stretches (2-opt) until nothing gains.
  Tours.Of(id) -> { { key, name (own runs), wing, stops = { npc, ... }, yards, door = the entrance it starts at (Entrances.Of index),
    lost = { [npc] = true } | nil }, ... } | nil (the walks are not measured yet)
]]
local _, ns = ...
local Tours = {}
ns.Tours = Tours

local EXACT = 10     -- bosses a wing may have for the exact order
local DETOUR = 0.25  -- share of the way to the last boss a boss on the way may add
local SURE = 10      -- recorded runs a full run needs before the every-boss run takes its order

local cache = {}  -- [id] = { walks, tours }: built again when the walks are new

local function Has(mask, bit) return math.floor(mask / bit) % 2 == 1 end

-- the cheapest open path from the entrance through every stop of list (indices) with each stop after the ones in
-- pre[stop], ending at last when given
local function Exact(entry, pair, pre, list, last)
    local n, pow, need = #list, {}, {}
    for k = 1, n do pow[k] = 2 ^ (k - 1) end
    for k = 1, n do
        need[k] = {}
        for m = 1, n do if pre[list[k]] and pre[list[k]][list[m]] then need[k][#need[k] + 1] = pow[m] end end
    end
    local function Ready(mask, k)
        for _, bit in ipairs(need[k]) do if not Has(mask, bit) then return false end end
        return true
    end
    local full = 2 ^ n - 1
    local cost, back = {}, {}
    for k = 1, n do
        local d = entry[list[k]]
        if d and Ready(0, k) and (n == 1 or list[k] ~= last) then cost[pow[k] * 64 + k] = d end
    end
    for mask = 1, full do
        for k = 1, n do
            local c = cost[mask * 64 + k]
            if c then
                local row = pair[list[k]]
                for m = 1, n do
                    if not Has(mask, pow[m]) and (list[m] ~= last or mask + pow[m] == full) and Ready(mask, m) then
                        local d = row[list[m]]
                        if d then
                            local key, sum = (mask + pow[m]) * 64 + m, c + d
                            if not cost[key] or sum < cost[key] then cost[key], back[key] = sum, k end
                        end
                    end
                end
            end
        end
    end
    local best, bestK
    for k = 1, n do
        local c = cost[full * 64 + k]
        if c and (not last or list[k] == last) and (not best or c < best) then best, bestK = c, k end
    end
    if not best then return nil end
    local order, mask, k = {}, full, bestK
    while k do
        table.insert(order, 1, list[k])
        local prev = back[mask * 64 + k]
        mask = mask - pow[k]
        k = prev
    end
    return order, best
end

-- the yards of an order, nil when a stop comes before one it needs or no way joins two stops
local function Length(entry, pair, pre, order)
    local seen, sum = {}, 0
    for k, i in ipairs(order) do
        for p in pairs(pre[i] or {}) do if not seen[p] then return nil end end
        local d = k == 1 and entry[i] or pair[order[k - 1]][i]
        if not d then return nil end
        sum, seen[i] = sum + d, true
    end
    return sum
end

-- many stops: nearest neighbour from the entrance, then 2-opt (the last stop stays last when given)
local function Near(entry, pair, pre, list, last)
    local left, order = {}, {}
    for _, i in ipairs(list) do if i ~= last then left[i] = true end end
    local at
    while next(left) do
        local pick, d
        for i in pairs(left) do
            local ready = true
            for p in pairs(pre[i] or {}) do if left[p] then ready = false end end
            local c = ready and (at and pair[at][i] or (not at and entry[i]))
            if c and (not d or c < d or (c == d and i < pick)) then pick, d = i, c end
        end
        if not pick then return nil end
        order[#order + 1], left[pick], at = pick, nil, pick
    end
    if last then order[#order + 1] = last end
    local best = Length(entry, pair, pre, order)
    if not best then return nil end
    local fixed = last and 1 or 0
    local better = true
    while better do
        better = false
        for a = 1, #order - 1 - fixed do
            for b = a + 1, #order - fixed do
                local try = {}
                for i = 1, a - 1 do try[#try + 1] = order[i] end
                for i = b, a, -1 do try[#try + 1] = order[i] end
                for i = b + 1, #order do try[#try + 1] = order[i] end
                local len = Length(entry, pair, pre, try)
                if len and len < best - 0.01 then order, best, better = try, len, true end
            end
        end
    end
    return order, best
end

local function Solve(entry, pair, pre, list, last)
    if #list == 0 then return nil end
    if #list <= EXACT then return Exact(entry, pair, pre, list, last) end
    return Near(entry, pair, pre, list, last)
end

local function Same(a, b)
    if #a ~= #b then return false end
    for i = 1, #a do if a[i] ~= b[i] then return false end end
    return true
end

-- the bosses no way reaches, each the nearest by the straight line to the one before (from the run's last boss)
local function Nearest(w, from, list)
    local left, out = {}, {}
    for _, i in ipairs(list or {}) do left[#left + 1] = i end
    local at = from and w.bosses[from]
    while #left > 0 do
        local pick, d = 1, nil
        for k, i in ipairs(left) do
            local b = w.bosses[i]
            local dd = at and (b.x - at.x) ^ 2 + (b.y - at.y) ^ 2 or i
            if not d or dd < d then pick, d = k, dd end
        end
        at = w.bosses[left[pick]]
        out[#out + 1] = table.remove(left, pick)
    end
    return out
end

-- a run in a given order (a run the player saved): the bosses this instance has; one no way
-- from the entrance reaches keeps its place without a leg (in lost) | nil (none of its bosses here)
local function Ordered(w, key, wing, order, name)
    local at = {}
    for i, b in ipairs(w.bosses) do if b.wing == wing or (b.wing or 0) == 0 then at[b.npc] = i end end
    local stops, yards, last, lost, door = {}, 0, nil, nil, nil
    for _, npc in ipairs(order) do
        local i = at[npc]
        if i then
            stops[#stops + 1] = npc
            local step = last and w.pair[last][i] or (not last and w.entry[i])
            if step then
                yards, last = yards + step, i
                door = door or (w.door and w.door[i])
            else
                lost = lost or {}
                lost[npc] = true
            end
        end
    end
    if #stops == 0 and not name then return nil end  -- the player's own may be empty (a new route)
    return { key = key, name = name, wing = wing ~= 0 and wing or nil, stops = stops, yards = yards, door = door, lost = lost }
end

local function Build(w, id)
    local rules = ns.TourRules or {}
    local wings, keys, index, lost = {}, {}, {}, {}
    for i, b in ipairs(w.bosses) do
        local key = b.wing or 0
        if not wings[key] then wings[key], lost[key] = {}, {}; keys[#keys + 1] = key end
        local rule = rules[b.npc] or {}
        if rule.skip or ns.BossTally.Optional(id, b.npc) then  -- summoned, event or optional: no run counts it
        elseif w.entry[i] then table.insert(wings[key], i); index[b.npc] = i
        else table.insert(lost[key], i) end
    end
    local pre = {}  -- [i] = { [j] = true }: boss j before boss i (both in a tour)
    for npc, i in pairs(index) do
        for _, need in ipairs((rules[npc] or {}).after or {}) do
            if index[need] then pre[i] = pre[i] or {}; pre[i][index[need]] = true end
        end
    end
    local tours = {}
    local function Add(key, wing, order, yards, unreached, last)
        local stops, missing = {}, nil
        for k, i in ipairs(order) do stops[k] = w.bosses[i].npc end
        local at = (last and order[#order] == last) and #stops or #stops + 1  -- before the wing's last boss
        for _, i in ipairs(unreached or {}) do
            table.insert(stops, at, w.bosses[i].npc)
            at = at + 1
            missing = missing or {}
            missing[w.bosses[i].npc] = true
        end
        tours[#tours + 1] = { key = key, wing = wing ~= 0 and wing or nil, stops = stops, yards = yards or 0,
            door = order[1] and w.door and w.door[order[1]] or nil, lost = missing }
    end
    for _, wing in ipairs(keys) do
        local list, last = wings[wing], nil
        for _, i in ipairs(list) do if (rules[w.bosses[i].npc] or {}).final then last = i end end
        local order, yards = Solve(w.entry, w.pair, pre, list, last)
        local unreached = Nearest(w, order and order[#order], lost[wing])
        if order or #unreached > 0 then Add("all", wing, order or {}, yards, unreached, last) end
        local straight = last and w.entry[last]
        if straight then
            local keep = { [last] = true }
            for _, i in ipairs(list) do
                local via = w.pair[i][last]
                if via and w.entry[i] + via - straight <= DETOUR * straight then keep[i] = true end
            end
            local grew = true
            while grew do  -- what a kept boss needs is kept too
                grew = false
                for i in pairs(keep) do
                    for p in pairs(pre[i] or {}) do if not keep[p] then keep[p], grew = true, true end end
                end
            end
            local near = {}
            for _, i in ipairs(list) do if keep[i] then near[#near + 1] = i end end
            local o2, y2 = Solve(w.entry, w.pair, pre, near, last)
            if o2 and not (order and Same(o2, order)) then Add("end", wing, o2, y2) end
        end
    end
    return tours
end

-- the instance's runs (the same tables while the walks hold), the recorded ones after their wing's, then the ones the
-- player saved (key "own:<name>")
-- the every-boss runs in their wing's recorded full order (header), once per built set
local function Recorded(id, w, built)
    for k, t in ipairs(built) do
        for _, g in ipairs(ns.runGuides and ns.runGuides[id] or {}) do
            if t.key == "all" and g.kind == "full" and g.wing == (t.wing or 0) and g.runs >= SURE then
                local order, used = {}, {}
                for _, npc in ipairs(g.stops) do used[npc] = true end
                for _, npc in ipairs(g.stops) do
                    for _, s in ipairs(t.stops) do if s == npc then order[#order + 1] = npc end end
                end
                for _, s in ipairs(t.stops) do if not used[s] then order[#order + 1] = s end end
                built[k] = Ordered(w, "all", g.wing, order) or t
            end
        end
    end
    return built
end

local function All(id, w, built)
    local tours = {}
    for k, t in ipairs(built) do tours[k] = t end
    for i, g in ipairs(ns.runGuides and ns.runGuides[id] or {}) do
        local t = Ordered(w, "guide:" .. i, g.wing, g.stops)
        local same = false
        for _, o in ipairs(tours) do
            if t and (o.wing or 0) == (t.wing or 0) and Same(o.stops, t.stops) then same = true end
        end
        if t and not same then
            t.guide = g
            local at = #tours + 1
            for k, o in ipairs(tours) do if (o.wing or 0) == (t.wing or 0) then at = k + 1 end end
            table.insert(tours, at, t)
        end
    end
    for _, own in ipairs(ns.OwnTours.Of(id)) do
        local t = Ordered(w, "own:" .. own.name, own.wing or 0, own.stops, own.name)
        if t then tours[#tours + 1] = t end
    end
    return tours
end

function Tours.Of(id)
    local w = ns.BossOrder.Walks(id)
    if not w then return nil end
    local c = cache[id]
    local own = ns.OwnTours.Version()
    if not (c and c.walks == w and c.own == own) then
        local built = c and c.walks == w and c.built or Recorded(id, w, Build(w, id))
        c = { walks = w, own = own, built = built, tours = All(id, w, built) }
        cache[id] = c
        if Sendit.Debug.On() then
            for _, t in ipairs(c.tours) do ns.Trace("run built", id, t.key, t.wing, #t.stops, "bosses", math.floor(t.yards)) end
        end
    end
    return c.tours
end
