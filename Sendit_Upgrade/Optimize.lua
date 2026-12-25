--[[
  Optimize: the best whole set of gear for the rated spec, every slot chosen jointly and every set rated
  exactly (equipped virtually, the character recomputed).
  Optimize.Best(pool, opts) -> { status "ok" | Compare.Context's reason,
    set = { [slot] = entry } (worn: { link, price = 0, worn = true }), buys = { entry... } (slot order; an
    item bought twice is listed twice); entries of items with unrated effects are copies with unrated = true,
    cost (copper), abs / pct (primary metric of the whole set vs worn), unit (the metric's text key),
    changes = { { slot, entry, pct } } (what each changed slot adds, Optimize/Share.lua), runs (model runs), pending }
    pool = { { link, price (copper; 0/nil = owned), count (auction: offers of that variant; owned: one entry
    per item; nil = 1) } }; opts = { budget (copper; nil = unlimited),
    perSlot (candidates per slot, default 4), perPair (per list in paired moves, default 4), pause (called between
    the pool's items: a caller in a coroutine may yield there; never inside a pcall) }
  Search: coordinate ascent from the worn set; rings, trinkets and both hands move as pairs (a two-hander
  against main hand + off hand). A unique item (Stats: item.unique) is never worn twice, any other item
  twice only with count >= 2, at twice its price. A budget: the price is weighed in (gain - lambda * cost, lambda bisected
  until the set fits), then filled greedily under the budget.
]]
local _, ns = ...

local Optimize = {}
ns.Optimize = Optimize
local Set, Pool, Share = ns.OptimizeSet, ns.OptimizePool, ns.OptimizeShare

local SINGLES = { 1, 2, 3, 5, 6, 7, 8, 9, 10, 15, 18 }
local MAX_PASSES = 4
local BISECTIONS = 4

-- the first n candidates of a list, the worn ones always
local function Top(list, n)
    local out = {}
    for _, c in ipairs(list or {}) do
        if c.entry.worn or n > 0 then
            out[#out + 1] = c
            if not c.entry.worn then n = n - 1 end
        end
    end
    return out
end

local function PairMoves(list, a, b, out)
    if #list == 1 then out[#out + 1] = { [a] = list[1], [b] = false } end
    for i = 1, #list do
        for j = i, #list do
            local x, y = list[i], list[j]
            if not Set.Clash(x, y) then
                if x.id == "w" .. b or y.id == "w" .. a then x, y = y, x end  -- worn items keep their slot
                out[#out + 1] = { [a] = x, [b] = y }
            end
        end
    end
    return out
end

local function WeaponMoves(kinds, n, out)
    for _, c in ipairs(kinds.two or {}) do out[#out + 1] = { [16] = c, [17] = false } end
    local offs, freeOff = Top(kinds.off, n), false
    for _, o in ipairs(offs) do if o.price == 0 then freeOff = true end end
    for _, m in ipairs(Top(kinds.main, n)) do
        if not freeOff then out[#out + 1] = { [16] = m, [17] = false } end
        for _, o in ipairs(offs) do
            if not Set.Clash(m, o) then out[#out + 1] = { [16] = m, [17] = o } end
        end
    end
    return out
end

local function Groups(kinds, perPair)
    local groups = {}
    for _, slot in ipairs(SINGLES) do
        local moves = {}
        for _, c in ipairs(kinds[slot] or {}) do moves[#moves + 1] = { [slot] = c } end
        groups[#groups + 1] = moves
    end
    groups[#groups + 1] = PairMoves(Top(kinds.ring, perPair), 11, 12, {})
    groups[#groups + 1] = PairMoves(Top(kinds.trinket, perPair), 13, 14, {})
    groups[#groups + 1] = WeaponMoves(kinds, perPair, {})
    local out = {}
    for _, moves in ipairs(groups) do if #moves > 0 then out[#out + 1] = moves end end
    return out
end

-- best set reachable by changing one group at a time: value - lambda * cost, the cost within cap
local function Nothing() end

local function Ascent(ev, groups, set, lambda, cap, pause)
    local eps = 1e-9 * math.max(1, math.abs(ev.base))
    local Pause = pause or Nothing
    local function Score(s)
        local cost = Set.Cost(s)
        if cap and cost > cap then return nil end
        return Set.Value(ev, s) - lambda * cost
    end
    local now, calm = Score(set), 0
    for _ = 1, MAX_PASSES do
        for _, moves in ipairs(groups) do
            local best, bestScore = nil, now
            for _, move in ipairs(moves) do
                Pause()
                if not Set.Same(set, move) then
                    local s = Set.With(set, move)
                    local v = Score(s)
                    if v and v > bestScore + eps then best, bestScore = s, v end
                end
            end
            if best then set, now, calm = best, bestScore, 0 else calm = calm + 1 end
            if calm >= #groups then return set end
        end
    end
    return set
end

local function Budget(ev, groups, free, budget, pause)
    local cheapest
    for _, c in pairs(free) do
        if c.price > 0 and (not cheapest or c.price < cheapest) then cheapest = c.price end
    end
    local lo = 0
    local hi = 2 * math.max(Set.Value(ev, free) - ev.base, 1e-6) / (cheapest or 1)
    local best
    for i = 0, BISECTIONS do
        local lambda = i == 0 and hi or (lo + hi) / 2
        local s = Ascent(ev, groups, best or ev.worn, lambda, nil, pause)
        if Set.Cost(s) <= budget then
            hi = lambda
            if not best or Set.Value(ev, s) > Set.Value(ev, best) then best = s end
        else
            lo = lambda
        end
    end
    return Ascent(ev, groups, best or ev.worn, 0, budget, pause)
end

function Optimize.Best(pool, opts)
    opts = opts or {}
    local ctx, reason = ns.Compare.Context()
    if not ctx then return { status = reason } end
    local ev = Set.New(ctx)
    local kinds, pending = Pool.Build(ev, pool or {}, opts)
    local groups = Groups(kinds, opts.perPair or 4)
    local set = Ascent(ev, groups, ev.worn, 0, nil, opts.pause)
    if opts.budget and Set.Cost(set) > opts.budget then set = Budget(ev, groups, set, opts.budget, opts.pause) end
    local value = Set.Value(ev, set)
    local out = { status = "ok", set = {}, buys = {}, cost = Set.Cost(set), abs = value - ev.base,
                  pct = ev.base > 1e-6 and (value / ev.base - 1) * 100 or nil, unit = ctx.spec.primary.key,
                  changes = {}, pending = pending }
    for slot = 1, 18 do
        local c = set[slot]
        if c then
            local entry = c.entry
            if #(c.item.unrated or {}) > 0 then
                entry = {}
                for k, v in pairs(c.entry) do entry[k] = v end
                entry.unrated = true
            end
            out.set[slot] = entry
            if c.price > 0 then out.buys[#out.buys + 1] = entry end
        end
    end
    for _, row in ipairs(Share.Rows(ev, set, value)) do
        out.changes[#out.changes + 1] = { slot = row.slot, entry = out.set[row.slot], pct = row.pct }
    end
    out.runs = ev.runs
    return out
end
