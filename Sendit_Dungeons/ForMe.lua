--[[
  ForMe: what a run of a dungeon gives this character, from figures the data reports only, no frames. Gain = the sum
  over its bosses' drops of the boost's rating (Facts.Gain: % of the spec's metric) times the drop chance the data
  states (Database.LootKind server, recorded, listed; a split group's share or no chance: not captured - such drops
  are counted, never summed); per hour = that gain over the median clear of recorded runs (RunStats.Clear; none, or a
  time of whole-instance runs: not captured). Beside it the wished drops (Wishlist.Count) and the quests to do there
  ("quests" service ForInstance: ready, active, open; module off: nil). Answers are cached until Facts.generation
  moves (boost batch, gear change, set filter: Signals "boost" through Facts.Bump) or a wish or an open changes; only
  a shown list asks (the window's boost throttle paces the repaints).
  ForMe.Of(d) -> { run = % per run | nil, hour = % per hour | nil, label (the metric), counted = drops that count,
    blind = of them without a known chance, seconds | nil (median clear), runs, wished, quests | nil }
  ForMe.Has(r) -> it gives something (a counted drop, a wish or a quest)
  ForMe.Before(a, b) -> a first: per hour, then per run, then wished, quests, then the lower level
  ForMe.Order(list, keepRest) -> the dungeons that give something in that order (keepRest: the others after them), n
  ForMe.Reset()
]]
local _, ns = ...
local DB = ns.Database
local ForMe = {}
ns.ForMe = ForMe
local KNOWN = { server = true, recorded = true, listed = true }
local QUEST = { ready = true, active = true, open = true }
local cache, cachedAt = {}, -1

function ForMe.Reset() cache = {} end
ns.Signals.On("wish", ForMe.Reset)
ns.Signals.On("show", ForMe.Reset)

local function Quests(d)
    local svc = Sendit.Service("quests")
    if not (svc and type(svc.ForInstance) == "function") or d.map == 0 then return nil end
    local ok, list = pcall(svc.ForInstance, d.map)
    if not ok then return nil end
    local n = 0
    for _, q in ipairs(type(list) == "table" and list or {}) do if QUEST[q.state] then n = n + 1 end end
    return n
end

local function Gain(d)
    local sum, counted, blind, label, known = 0, 0, 0, nil, false
    for _, boss in ipairs(d.bosses) do
        for _, row in ipairs(DB.Loot(boss)) do
            local r = ns.Facts.Gain(row[1])
            if r and r.pct then
                counted = counted + 1
                label = label or r.label
                if KNOWN[DB.LootKind(row)] and (row[2] or 0) > 0 then
                    sum, known = sum + r.pct * row[2] / 100, true
                else
                    blind = blind + 1
                end
            end
        end
    end
    return known and sum or nil, counted, blind, label
end

local function Compute(d)
    local run, counted, blind, label = Gain(d)
    local clear = ns.RunStats.Clear(d.id)
    local seconds = clear and not clear.whole and clear.seconds and clear.seconds > 0 and clear.seconds or nil
    return { run = run, hour = run and seconds and run * 3600 / seconds or nil, label = label, counted = counted,
        blind = blind, seconds = seconds, runs = clear and clear.runs or 0, wished = ns.Wishlist.Count(d.id),
        quests = Quests(d) }
end

function ForMe.Of(d)
    if cachedAt ~= ns.Facts.generation then cache, cachedAt = {}, ns.Facts.generation end
    local r = cache[d]
    if not r then
        r = Compute(d)
        cache[d] = r
    end
    return r
end

function ForMe.Has(r) return r.counted > 0 or r.wished > 0 or (r.quests or 0) > 0 end

function ForMe.Before(a, b)
    local x, y = ForMe.Of(a), ForMe.Of(b)
    for _, key in ipairs({ "hour", "run", "wished", "quests" }) do
        local p, q = x[key] or -1, y[key] or -1
        if p ~= q then return p > q end
    end
    if a.min ~= b.min then return a.min < b.min end
    return a.id < b.id
end

function ForMe.Order(list, keepRest)
    local out, rest = {}, {}
    for _, d in ipairs(list) do
        if ForMe.Has(ForMe.Of(d)) then out[#out + 1] = d elseif keepRest then rest[#rest + 1] = d end
    end
    table.sort(out, ForMe.Before)
    local n = #out
    for _, d in ipairs(rest) do out[#out + 1] = d end
    return out, n
end
