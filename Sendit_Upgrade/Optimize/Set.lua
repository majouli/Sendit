--[[
  Optimize set: a whole virtual gear set and its exact rating (equip virtually, recompute the character).
  Set.New(ctx) -> ev { ctx, worn = { [slot] = cand }, base, runs }
    cand = { id, entry, item, price, count (copies on offer), itemID } (worn: entry.worn = true, price 0)
  Set.Value(ev, set) -> primary metric of the character wearing set ([slot] = cand | nil); memoised per set,
    ev.runs counts model runs;  Set.Raw(ev, delta, weapons) -> one uncached model run
  Set.With(set, change) -> copy with change ([slot] = cand | false = empty);  Set.Same(set, change)
  Set.Cost(set) -> copper of everything not owned (one cand in two slots = two copies, twice its price)
  Set.Clash(a, b) -> true when a and b cannot be worn together: one cand without a second copy, or one
    unique itemID twice;  Set.ItemID(item) -> itemID from its link
]]
local _, ns = ...

local Set = {}
ns.OptimizeSet = Set

local HANDS = { [16] = "main", [17] = "off", [18] = "ranged" }

function Set.Raw(ev, delta, weapons)
    ev.runs = ev.runs + 1
    local ctx = ev.ctx
    return ctx.spec.primary.fn(ns.Character.Apply(ctx.s, ns.Compare._Scaled(ctx, delta), weapons))
end

function Set.ItemID(item)
    return tonumber(type(item.link) == "string" and item.link:match("item:(%d+)") or nil)
end

function Set.Clash(a, b)
    if not a or not b then return false end
    if a == b then return a.item.unique or (a.count or 1) < 2 end
    return (a.item.unique or b.item.unique) and a.itemID ~= nil and a.itemID == b.itemID or false
end

function Set.New(ctx)
    local ev = { ctx = ctx, worn = {}, runs = 1, memo = {} }
    for slot, item in pairs(ctx.gear) do
        ev.worn[slot] = { id = "w" .. slot, item = item, price = 0, count = 1, itemID = Set.ItemID(item),
                          entry = { link = item.link, price = 0, worn = true } }
    end
    ev.base = ctx.spec.primary.fn(ctx.s)
    return ev
end

local function AddStats(into, cand, sign)
    if not cand then return end
    for k, v in pairs(cand.item.stats) do into[k] = (into[k] or 0) + sign * v end
end

function Set.Value(ev, set)
    local parts = {}
    for slot = 1, 18 do parts[slot] = set[slot] and set[slot].id or "-" end
    local key = table.concat(parts, ",")
    local v = ev.memo[key]
    if v then return v end
    local delta, weapons = {}, nil
    for slot = 1, 18 do
        local now, worn = set[slot], ev.worn[slot]
        if now ~= worn then
            AddStats(delta, worn, -1)
            AddStats(delta, now, 1)
            if HANDS[slot] then
                weapons = weapons or {}
                weapons[HANDS[slot]] = now and now.item.weapon or false
            end
        end
    end
    v = Set.Raw(ev, delta, weapons)
    ev.memo[key] = v
    return v
end

function Set.With(set, change)
    local out = {}
    for slot, cand in pairs(set) do out[slot] = cand end
    for slot, cand in pairs(change) do out[slot] = cand or nil end
    return out
end

function Set.Same(set, change)
    for slot, cand in pairs(change) do
        if (set[slot] or false) ~= cand then return false end
    end
    return true
end

function Set.Cost(set)
    local sum = 0
    for _, cand in pairs(set) do sum = sum + cand.price end
    return sum
end
