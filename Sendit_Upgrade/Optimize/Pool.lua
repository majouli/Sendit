--[[
  Optimize pool: offered items -> a few ranked candidates per kind of slot for the best-gear search.
  Pool.Build(ev, pool, opts) -> kinds, pending
    pool = { { link, price (copper; 0/nil = owned), count (copies offered; nil = 1) } }; opts.perSlot (K), opts.budget
    kinds[kind] = { cand... } best first, then the worn ones; kind = slot number, "ring", "trinket",
    "two" (two-hander), "main" (main hand), "off" (off hand; one-handers too for dual wielders)
    pending = items not cached yet (skipped)
  Pool.Undominated(list, need[, pause]) -> the not worn candidates of one kind no `need` copies of others dominate
  opts.pause / pause: called between items (a caller running this in a coroutine may yield there)
  Pruning: unusable now (red lines, a level gate too); dominated (every stat and the weapon no better, price
  no lower) by as many wearable copies as the kind fills slots (a unique item counts once); a linear screen
  (each stat's worth measured once); then one exact run per survivor of the screen (its gain against the
  worn set) keeps the top K, under a budget also the best gain per copper. Items with unrated effects are
  never dominated and always get the exact run (the screen cannot see their effect).
]]
local _, ns = ...

local Pool = {}
ns.OptimizePool = Pool
local Set = ns.OptimizeSet

local PAIRED = { ring = true, trinket = true, main = true, off = true }
local HAND = { two = "main", main = "main", off = "off", [18] = "ranged" }
local OFF_HAND = { INVTYPE_SHIELD = true, INVTYPE_HOLDABLE = true, INVTYPE_WEAPONOFFHAND = true }

-- kinds of slot an item can fill
local function KindsOf(item)
    local loc, slots = item.equipLoc, ns.Compare.SlotsFor(item)
    if not slots then return nil end
    if loc == "INVTYPE_FINGER" then return { "ring" } end
    if loc == "INVTYPE_TRINKET" then return { "trinket" } end
    if loc == "INVTYPE_2HWEAPON" then return { "two" } end
    if OFF_HAND[loc] then return { "off" } end
    if slots[1] == 16 then return slots[2] == 17 and { "main", "off" } or { "main" } end
    return { slots[1] }
end
Pool.KindsOf = KindsOf

local function AtLeast(a, b)  -- every stat of a >= b's; strict: somewhere more
    local strict = false
    for k, v in pairs(b.stats) do
        local x = a.stats[k] or 0
        if x < v then return false end
        if x > v then strict = true end
    end
    for k, x in pairs(a.stats) do
        local v = b.stats[k] or 0
        if x < v then return false end
        if x > v then strict = true end
    end
    local wa, wb = a.weapon, b.weapon
    if (wa == nil) ~= (wb == nil) then return false end
    if wa then
        if wa.speed ~= wb.speed or (wa.dps or 0) < (wb.dps or 0) then return false end
        if (wa.dps or 0) > (wb.dps or 0) then strict = true end
    end
    return true, strict
end

local function HasUnrated(c) return #(c.item.unrated or {}) > 0 end
local function Nothing() end

-- what AtLeast(o, c) needs at the least, cheap to test first: the same weapon speed, every stat c has above zero,
-- a stat sum no lower, a price no higher. Items of one shape (weapon speed, stats above zero) are kept together,
-- sorted by price and by stat sum: a look goes through the shorter of the two runs that can qualify.
local function Shape(c)
    local pos, sum = {}, 0
    for k, v in pairs(c.item.stats) do
        sum = sum + v
        if v > 0 then pos[#pos + 1] = k end
    end
    table.sort(pos)
    local w = c.item.weapon
    local weapon = w and tostring(w.speed) or "-"
    c.shape = { sum = sum, pos = pos, weapon = weapon, key = weapon .. "|" .. table.concat(pos, ",") }
end

local function Index(list, Pause)
    local byKey, byWeapon = {}, {}
    for _, c in ipairs(list) do
        Pause()
        Shape(c)
        local s = c.shape
        local g = byKey[s.key]
        if not g then
            g = { byPrice = {}, bySum = {}, has = {}, covers = {} }
            for _, k in ipairs(s.pos) do g.has[k] = true end
            byKey[s.key] = g
            byWeapon[s.weapon] = byWeapon[s.weapon] or {}
            table.insert(byWeapon[s.weapon], g)
        end
        table.insert(g.byPrice, c)
        table.insert(g.bySum, c)
    end
    for _, g in pairs(byKey) do
        table.sort(g.byPrice, function(a, b) return a.price < b.price end)
        table.sort(g.bySum, function(a, b) return a.shape.sum > b.shape.sum end)
    end
    return byWeapon
end

local function Covers(g, s)
    local yes = g.covers[s.key]
    if yes == nil then
        yes = true
        for _, k in ipairs(s.pos) do if not g.has[k] then yes = false break end end
        g.covers[s.key] = yes
    end
    return yes
end

-- how many of the sorted list come before the first that fails ok(x)
local function Run(list, ok)
    local lo, hi = 1, #list + 1
    while lo < hi do
        local mid = math.floor((lo + hi) / 2)
        if ok(list[mid]) then lo = mid + 1 else hi = mid end
    end
    return lo - 1
end

-- dominated by as many copies as the kind fills slots; the answer depends only on which items qualify, not on
-- the order they are looked at
local function Dominated(c, index, need, Pause)
    if HasUnrated(c) then return false end
    local count, uniques, s = 0, {}, c.shape
    local least = s.sum - 1e-6 * (1 + math.abs(s.sum))  -- sums of equal stats may differ in the last bit
    local function Cheap(o) return o.price <= c.price end
    local function Rich(o) return o.shape.sum >= least end
    for _, g in ipairs(index[s.weapon] or {}) do
        if Covers(g, s) then
            local cheap, rich = Run(g.byPrice, Cheap), Run(g.bySum, Rich)
            local list, n, other = g.byPrice, cheap, Rich
            if rich < cheap then list, n, other = g.bySum, rich, Cheap end
            for i = 1, n do
                local o = list[i]
                if i % 32 == 0 then Pause() end
                if o ~= c and other(o) then
                    local ok, strict = AtLeast(o.item, c.item)
                    if ok and (strict or o.price < c.price or o.order < c.order) then
                        if not o.item.unique then
                            count = count + o.count
                        elseif not uniques[o.itemID or o] then
                            uniques[o.itemID or o] = true
                            count = count + 1
                        end
                        if count >= need then return true end
                    end
                end
            end
        end
    end
    return false
end

function Pool.Undominated(list, need, pause)
    local Pause = pause or Nothing
    local keep, index = {}, Index(list, Pause)
    for _, c in ipairs(list) do
        if not c.entry.worn and not Dominated(c, index, need, Pause) then keep[#keep + 1] = c end
        Pause()
    end
    return keep
end

-- each stat's worth per point at the worn set (one run per stat key), each hand's worth per weapon dps
local function Screen(ev, lists)
    local amount, dps = {}, {}
    for kind, list in pairs(lists) do
        for _, c in ipairs(list) do
            for k, v in pairs(c.item.stats) do amount[k] = math.max(amount[k] or 0, math.abs(v)) end
            local w, hand = c.item.weapon, HAND[kind]
            if w and w.dps and w.speed and hand and (not dps[hand] or w.dps > dps[hand].dps) then dps[hand] = w end
        end
    end
    local per, slope = {}, {}
    for k, a in pairs(amount) do
        if a > 0 then per[k] = (Set.Raw(ev, { [k] = a }) - ev.base) / a end
    end
    for hand, w in pairs(dps) do
        local half = { min = w.min / 2, max = w.max / 2, speed = w.speed, dps = w.dps / 2 }
        slope[hand] = (Set.Raw(ev, {}, { [hand] = w }) - Set.Raw(ev, {}, { [hand] = half })) / (w.dps / 2)
    end
    return function(c, kind)
        local v = 0
        for k, x in pairs(c.item.stats) do v = v + x * (per[k] or 0) end
        local w, hand = c.item.weapon, HAND[kind]
        if w and w.dps and hand then v = v + w.dps * (slope[hand] or 0) end
        return v
    end
end

-- the worn set with c in its kind's slot
local function Single(ev, c, kind)
    local change
    if kind == "ring" then change = { [11] = c }
    elseif kind == "trinket" then change = { [13] = c }
    elseif kind == "two" then change = { [16] = c, [17] = false }
    elseif kind == "off" then
        change = { [17] = c }
        local main = ev.worn[16]
        if main and main.item.equipLoc == "INVTYPE_2HWEAPON" then change[16] = false end
    elseif kind == "main" then change = { [16] = c }
    else change = { [kind] = c } end
    return Set.Value(ev, Set.With(ev.worn, change)) - ev.base
end

-- the best K by exact gain among the screen's best K + 2; under a budget also the best K per copper
local function Keep(ev, list, kind, proxy, opts)
    local K = opts.perSlot or 4
    local score, gain, rated = {}, {}, {}
    for _, c in ipairs(list) do score[c] = proxy(c, kind) end
    local function PerCopper(v, c) return v / math.max(c.price, 1) end
    local function Rate(n)
        for i = 1, math.min(#list, n) do
            local c = list[i]
            if not gain[c] then
                gain[c] = Single(ev, c, kind)
                rated[#rated + 1] = c
                if opts.pause then opts.pause() end
            end
        end
    end
    table.sort(list, function(a, b) return score[a] > score[b] end)
    Rate(K + 2)
    for _, c in ipairs(list) do
        if not gain[c] and HasUnrated(c) then
            gain[c] = Single(ev, c, kind)
            rated[#rated + 1] = c
            if opts.pause then opts.pause() end
        end
    end
    if opts.budget then
        table.sort(list, function(a, b) return PerCopper(score[a], a) > PerCopper(score[b], b) end)
        Rate(K)
    end
    local out, seen = {}, {}
    local function Add(c) if not seen[c] then seen[c] = true; out[#out + 1] = c end end
    table.sort(rated, function(a, b) return gain[a] > gain[b] end)
    for i = 1, math.min(#rated, K) do Add(rated[i]) end
    if opts.budget then
        table.sort(rated, function(a, b) return PerCopper(gain[a], a) > PerCopper(gain[b], b) end)
        for i = 1, math.min(#rated, K) do if gain[rated[i]] > 0 then Add(rated[i]) end end
    end
    return out
end

function Pool.Build(ev, pool, opts)
    local level, lists, worn, pending = ev.ctx.s.level, {}, {}, 0
    local order = 0
    local function Put(c)
        order = order + 1
        c.order = order
        for _, kind in ipairs(KindsOf(c.item) or {}) do
            lists[kind] = lists[kind] or {}
            table.insert(lists[kind], c)
            if c.entry.worn then
                worn[kind] = worn[kind] or {}
                table.insert(worn[kind], c)
            end
        end
    end
    for slot = 1, 18 do
        if ev.worn[slot] then Put(ev.worn[slot]) end
    end
    local Pause = opts.pause or Nothing
    for i, entry in ipairs(pool) do
        Pause()
        local item = ns.Stats.Read(entry.link)
        if not item then
            pending = pending + 1
        else
            local unusable, gate = ns.Compare.Usability(item, level)
            if not unusable and not gate and KindsOf(item) then
                Put({ id = "p" .. i, entry = entry, item = item, price = entry.price or 0,
                      count = math.max(1, math.floor(tonumber(entry.count) or 1)), itemID = Set.ItemID(item) })
            end
        end
    end
    for kind, list in pairs(lists) do
        lists[kind] = Pool.Undominated(list, PAIRED[kind] and 2 or 1, opts.pause)
    end
    local proxy = Screen(ev, lists)
    local kinds = {}
    for kind, list in pairs(lists) do
        local out = Keep(ev, list, kind, proxy, opts)
        for _, c in ipairs(worn[kind] or {}) do table.insert(out, c) end
        kinds[kind] = out
    end
    for kind, list in pairs(worn) do kinds[kind] = kinds[kind] or list end
    return kinds, pending
end
