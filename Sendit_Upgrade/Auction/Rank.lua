--[[
  Rank: rates the auction candidates the filters show with Compare.Gain (each variant's own link: random suffixes
  count) while the window's view is shown (Auction/Live.lua starts and stops it), and keeps the upgrades per slot
  sorted as they come (Filter.Sort: best gain, cheapest, gain per gold; ties in the data's order).
  A pass takes the candidates in a part at a time (Rank.Start's feed decodes more while it runs), parks what the
  slot, price and type filters hide, asks the server for unloaded items within the suite's shared limit
  (Sendit.ItemLoader.Take: a request flood crashes the client), parks what the quality and level filters hide once
  the item is known, and only then rates - a hidden variant never reaches Compare.Gain. Narrowing the filters stops
  that work at once (each step looks again); widening (Rank.Dirty) takes the parked ones up again. A rating is kept
  per variant and never repeated.
  One character state per pass: the context read when the pass starts (a buff later does not count until the next
  pass). Gear, level, spec or enemy level changes (service "upgrade" OnChange) drop the ratings; a pass on starts
  again. Each step works STEP_MS ms, every STEP s while there is work at hand; an item the server has not sent is
  looked at again on GET_ITEM_INFO_RECEIVED (listened to from Rank.Start to Rank.Stop only) or after RETRY_AFTER s, given up after RETRIES looks (missing; a
  pass's first Compare.Gain error goes to the error log). Pauses in combat and inside dungeons and raids. The pass's item reads (Stats.Scope) and every list go with Rank.Stop.
  Kept: Sendit_UpgradeDB.auctionRatings = { print (spec, level, enemy level, worn links), version, map } - after a
  reload the list is there at once.
  Rank.Start(candidates[, feed]) - feed(list, Spent) -> true when no more come;  Rank.Stop();  Rank.Paused()
  Rank.Progress() -> settled (rated or hidden), total, running, missing (never loaded)
  Rank.Groups() -> { { key, group, list = { candidate + pct, unit (metric text key), gate } } } in Sendit.GearSlots order
  Rank.Count() -> upgrades shown;  Rank.Dirty() after a filter or sort change;  Rank.OnChange(fn)
  Rank.All() -> every candidate (rated ones: c.rated);  Rank.Shown(c) -> whether the filters show it
  Rank.Reads() -> the pass's table of short-lived item reads (Auction/Best.lua reads its pool into it too)
  Rank.Stats() -> { total, rated, missing, queued, kept, loads, limit, seconds, perSecond, eta } (/gc ah stats)
]]
local _, ns = ...
local Filter, Slots, Wearable = ns.AuctionFilter, Sendit.GearSlots, ns.AuctionWearable
local Rank = {}
ns.AuctionRank = Rank

local STEP_MS, STEP, COMBAT_WAIT, LATER = 6, 0.03, 1, 1  -- ms a step; s between steps; s waiting in combat; s again
local RETRIES, RETRY_AFTER, REQUESTS = 8, 1.5, 20          -- REQUESTS: Sendit.ItemLoader's shared limit a second
local SAVE_VERSION = 5                  -- 5: spell hit model; 4: unit is the metric's text key
local function Clock() return debugprofilestop and debugprofilestop() or 0 end
local listeners = {}

local function Changed() for _, fn in ipairs(listeners) do fn() end end
function Rank.OnChange(fn) listeners[#listeners + 1] = fn end

-- a first-in first-out list; taken entries are cleared (# of a table with holes is any border)
local function Queue() return { head = 1, tail = 0 } end
local function Push(q, v) q.tail = q.tail + 1; q[q.tail] = v end
local function Pop(q)
    if q.head > q.tail then return nil end
    local v = q[q.head]
    q[q.head], q.head = nil, q.head + 1
    return v
end
local function Size(q) return q.tail - q.head + 1 end

local all, feed, taken, generation, running = {}, nil, 0, 0, false
-- a candidate sits in one place at a time: ready, fetch (its item data to ask for), waits (with waitAt: when), parked
-- (hidden; review: looked at again after Rank.Dirty) or done. The work state lives here, not on the candidates
-- (thousands of tables: a field more can double their size).
local ready, fetch, waits, waitAt = Queue(), Queue(), Queue(), Queue()
local waitDue, tries = {}, {}  -- candidate -> when it is due again / requests and errors so far
local waiting = {}             -- itemID -> { candidate } asked for, woken by GET_ITEM_INFO_RECEIVED
local parked, review, reviewAt, reviewEnd = {}, {}, 1, 0
local settled, missing, parkedN = 0, 0, 0
local cache, attached = {}, false   -- variant key -> { pct, unit, gate } | false (no upgrade)
local ctx, ctxAt = nil, 0     -- the pass's character; when to try reading it again
local reads = {}              -- the pass's item reads (Stats.Scope)
local typeKeys = {}           -- itemID -> armor / weapon type key | false
local hits, bySlot, groups, count = {}, {}, {}, 0
local order                   -- the sort order in use
local stats = { loads = 0, started = 0, kept = 0 }
local tickSeq, tickAt = 0, math.huge
local failed = false          -- a Compare.Gain error was reported in this pass

local ORDER = {
    gain = function(a, b)
        if a.pct ~= b.pct then return a.pct > b.pct end
        if a.buyout ~= b.buyout then return a.buyout < b.buyout end
        return a.index < b.index
    end,
    price = function(a, b)
        if a.buyout ~= b.buyout then return a.buyout < b.buyout end
        if a.pct ~= b.pct then return a.pct > b.pct end
        return a.index < b.index
    end,
    value = function(a, b)
        local va, vb = a.pct / math.max(1, a.buyout), b.pct / math.max(1, b.buyout)
        if va ~= vb then return va > vb end
        if a.pct ~= b.pct then return a.pct > b.pct end
        return a.index < b.index
    end,
}

local function TypeKey(c)
    local key = typeKeys[c.itemID]
    if key == nil then
        key = Wearable.TypeKey(c.itemID, c.equipLoc) or false
        typeKeys[c.itemID] = key
    end
    return key or nil
end

-- what the slot, price and type filters say (no item data needed)
local function Plain(c)
    if not (Filter.Slot(c.equipLoc) and Filter.Price(c.buyout)) then return false end
    local key = TypeKey(c)
    return key == nil or Filter.TypeOn(key)
end

local function Shown(c)
    return Plain(c) and (c.quality == nil or Filter.Item(c.quality, c.reqLevel))
end

Rank.Shown = Shown
function Rank.All() return all end
function Rank.Reads() return reads end

function Rank.Paused()
    local inInstance, kind = IsInInstance()
    return InCombatLockdown() or (inInstance and (kind == "party" or kind == "raid"))
end

local function Cached(c)
    local fn = C_Item.IsItemDataCachedByID
    if not fn then return true end
    local ok, has = pcall(fn, c.itemID)
    return not ok or has == true
end

local function ReadContext()
    local ok, got = pcall(ns.Compare.Context)
    if ok and got and got.s then return got end
end

-- the character's fingerprint: ratings stay valid while it is the same
local function Fingerprint(of)
    local parts = { tostring(of.specKey), tostring(of.s.level), tostring(ns.Settings.TargetDelta()) }
    for slot = 1, 19 do
        local g = of.gear and of.gear[slot]
        parts[#parts + 1] = g and g.link or ""
    end
    return table.concat(parts, "|")
end

-- takes the saved ratings when the fingerprint matches, else starts a new save with what is rated
local function Attach()
    if attached or not ns.db or not ctx then return end
    local print = Fingerprint(ctx)
    local saved = ns.db.auctionRatings
    if saved and saved.print == print and saved.version == SAVE_VERSION and type(saved.map) == "table" then
        for key, v in pairs(cache) do saved.map[key] = v end
        cache = saved.map
    else
        ns.db.auctionRatings = { print = print, version = SAVE_VERSION, map = cache }
    end
    attached = true
end

-- the upgrades per slot: one sorted list each, groups in Sendit.GearSlots order
local function Listed(c) return c.pct and Filter.Gain(c.pct) and Shown(c) end

local function Regroup()
    groups = {}
    for _, g in ipairs(Slots.GROUPS) do
        local list = bySlot[g.key]
        if list and #list > 0 then groups[#groups + 1] = { key = g.key, group = g, list = list } end
    end
end

local function Insert(c)
    if not Listed(c) then return end
    local key = Slots.Group(c.equipLoc)
    if not key then return end
    local list = bySlot[key]
    if not list then
        list = {}
        bySlot[key] = list
    end
    local lo, hi = 1, #list + 1
    while lo < hi do
        local mid = math.floor((lo + hi) / 2)
        if order(list[mid], c) then lo = mid + 1 else hi = mid end
    end
    table.insert(list, lo, c)
    count = count + 1
    if #list == 1 then Regroup() end
end

local function Rebuild()
    order = ORDER[Filter.Sort()]
    bySlot, count = {}, 0
    for _, c in ipairs(hits) do
        if Listed(c) then
            local key = Slots.Group(c.equipLoc)
            if key then
                bySlot[key] = bySlot[key] or {}
                table.insert(bySlot[key], c)
                count = count + 1
            end
        end
    end
    for _, list in pairs(bySlot) do table.sort(list, order) end
    Regroup()
end

local function Park(c)
    parked[#parked + 1] = c
    parkedN, settled = parkedN + 1, settled + 1
end

local function Done(c, known)
    if known then
        c.pct, c.unit, c.gate = known.pct, known.unit, known.gate
        hits[#hits + 1] = c
        Insert(c)
    end
    c.rated = true
    settled = settled + 1
end

-- not there yet: looked at again after a while or when the server sends it; given up after RETRIES
local function Wait(c, now, after, counted)
    if counted then
        local n = (tries[c] or 0) + 1
        tries[c] = n
        if n > RETRIES then
            settled, missing = settled + 1, missing + 1
            return
        end
    end
    local due = now + after
    waitDue[c] = due
    Push(waits, c)
    Push(waitAt, due)
    local list = waiting[c.itemID]
    if not list then
        list = {}
        waiting[c.itemID] = list
    end
    list[#list + 1] = c
end

-- where a candidate goes now: parked (hidden), rated from the cache, ready to rate, or to fetch its item data
local function Route(c)
    if not Plain(c) or (c.quality ~= nil and not Filter.Item(c.quality, c.reqLevel)) then return Park(c) end
    local known = cache[c.key]
    if c.name and known ~= nil then
        stats.kept = stats.kept + 1
        return Done(c, known)
    end
    Push((c.name or Cached(c)) and ready or fetch, c)
end

local function Named(c)
    local name, _, quality, _, reqLevel = C_Item.GetItemInfo(c.link)
    if not name then return false end
    c.quality, c.reqLevel, c.name = quality, reqLevel, name
    return true
end

local function Gain(c)
    local before = ns.Stats.Scope(reads)
    local ok, r = pcall(ns.Compare.Gain, c.link, nil, ctx)
    ns.Stats.Scope(before)
    return ok, r
end

-- a ready candidate: filters first, then its item data, then the rating
local function Rate(c, now)
    if not Plain(c) then return Park(c) end
    if not c.name and not Named(c) then return Wait(c, now, RETRY_AFTER, true) end
    if c.quality ~= nil and not Filter.Item(c.quality, c.reqLevel) then return Park(c) end
    local known = cache[c.key]
    if known ~= nil then
        stats.kept = stats.kept + 1
        return Done(c, known)
    end
    local ok, r = Gain(c)
    if not ok then  -- retried, never kept as "no upgrade"; the pass's first error goes to the error log
        if not failed and geterrorhandler then geterrorhandler()(("auction rating %s: %s"):format(c.key, tostring(r))) end
        failed = true
        return Wait(c, now, RETRY_AFTER, true)
    end
    -- the character is not readable for a moment (gear loading, sheet secret): later, never "no upgrade"
    if r and r.item and (r.status == "loading" or r.status == "nodata") then return Wait(c, now, LATER, false) end
    if r and r.status == "loading" then return Wait(c, now, RETRY_AFTER, true) end
    local gain = r and r.status == "ok" and r.primary and type(r.primary.pct) == "number" and r.primary.pct > 0
    known = gain and { pct = r.primary.pct, unit = r.primary.key, gate = r.levelGate } or false
    cache[c.key] = known
    Done(c, known)
end

-- an unloaded item: asked for within the shared limit (GetItemInfo asks the server itself); false: no share left
local function Fetch(c, now)
    if not Plain(c) then
        Park(c)
        return true
    end
    if not Cached(c) then
        if not Sendit.ItemLoader.Take(now, "rank") then return false end
        stats.loads = stats.loads + 1
    end
    if Named(c) then Rate(c, now) else Wait(c, now, RETRY_AFTER, true) end
    return true
end

-- back from waiting (its time came or the server sent it): to rate, or to ask for again
local function Woken(c, known)
    waitDue[c] = nil
    Push((c.name or known) and ready or fetch, c)
end

-- the waits whose time came; -> when the next one is due | nil
local function Due(now)
    while Size(waits) > 0 do
        local c, due = waits[waits.head], waitAt[waitAt.head]
        if waitDue[c] == due then  -- else it left the wait earlier (the server's answer)
            if due > now then return due end
            Woken(c, Cached(c))
        end
        Pop(waits)
        Pop(waitAt)
    end
    return nil
end

local Tick

local function Schedule(delay)
    local at = GetTime() + delay
    if at >= tickAt then return end
    tickSeq, tickAt = tickSeq + 1, at
    local seq, gen = tickSeq, generation
    C_Timer.After(delay, function()
        if seq == tickSeq then
            tickAt = math.huge
            Tick(gen)
        end
    end)
end

local function Busy(limited)
    return taken < #all or feed ~= nil or reviewAt <= reviewEnd or Size(ready) > 0
        or (not limited and Size(fetch) > 0)
end

-- one step: ready ones first, then unloaded ones within the request limit, parked ones a wider filter shows, new
-- candidates, and the feed's next part; -> true when the request limit stopped the unloaded ones
local function Step(now, Spent)
    local limited = false
    repeat
        local c = Pop(ready)
        if c then
            Rate(c, now)
        elseif not limited and Size(fetch) > 0 then
            if Fetch(fetch[fetch.head], now) then Pop(fetch) else limited = true end
        elseif reviewAt <= reviewEnd then
            c = review[reviewAt]
            review[reviewAt], reviewAt = nil, reviewAt + 1
            parkedN, settled = parkedN - 1, settled - 1
            Route(c)
        elseif taken < #all then
            taken = taken + 1
            c = all[taken]
            c.index = taken
            Route(c)
        elseif feed then
            if feed(all, Spent) then feed = nil end
        else
            break
        end
    until Spent()
    return limited
end

function Tick(gen)
    if gen ~= generation then return end
    if Rank.Paused() then return Schedule(COMBAT_WAIT) end
    local now, start = GetTime(), Clock()
    if not ctx and now >= ctxAt then  -- unreadable for a moment: Compare.Gain reads it itself until then
        ctx, ctxAt = ReadContext(), now + LATER
        Attach()
    end
    local before, shownBefore = settled, count
    local nextDue = Due(now)
    local limited = Step(now, function() return Clock() - start >= STEP_MS end)
    running = Busy(false) or Size(waits) > 0
    if settled ~= before or count ~= shownBefore or not running then Changed() end
    if not running then return end
    if Busy(limited) then return Schedule(STEP) end
    local wake = limited and (math.floor(now) + 1 - now) or RETRY_AFTER
    if nextDue then wake = math.min(wake, nextDue - now) end
    Schedule(math.max(STEP, wake))
end

local function Clear()
    generation, tickSeq, tickAt = generation + 1, tickSeq + 1, math.huge
    ready, fetch, waits, waitAt, waiting, waitDue, tries = Queue(), Queue(), Queue(), Queue(), {}, {}, {}
    parked, review, reviewAt, reviewEnd = {}, {}, 1, 0
    hits, bySlot, groups, count = {}, {}, {}, 0
    settled, missing, parkedN, taken = 0, 0, 0, 0
    reads, typeKeys, ctx, ctxAt, failed = {}, {}, nil, 0, false
end

local events = CreateFrame("Frame")
events:SetScript("OnEvent", function(_, _, itemID)
    if not running or not Sendit.Safe.IsNumber(itemID) then return end
    local list = waiting[itemID]
    if not list then return end
    waiting[itemID] = nil
    for _, c in ipairs(list) do
        if waitDue[c] then Woken(c, true) end
    end
    Schedule(0)
end)

function Rank.Start(candidates, more)
    Clear()
    events:RegisterEvent("GET_ITEM_INFO_RECEIVED")
    all, feed = candidates, more
    order = ORDER[Filter.Sort()]
    stats = { loads = 0, started = GetTime(), kept = 0 }
    attached = false  -- the save is taken up again (it may belong to another fingerprint by now)
    for _, c in ipairs(all) do c.rated, c.pct = nil, nil end
    running = Busy(false)
    Changed()
    if running then Schedule(0) end
end

function Rank.Stop()
    Clear()
    events:UnregisterEvent("GET_ITEM_INFO_RECEIVED")
    all, feed, running = {}, nil, false
end

function Rank.Progress() return settled, #all, running, missing end

function Rank.Stats()
    local seconds = math.max(0, GetTime() - (stats.started or 0))
    local perSecond = seconds > 0 and settled / seconds or 0
    local left = #all - settled
    local queued = running and (#all - taken + Size(ready) + Size(fetch) + Size(waits) + reviewEnd - reviewAt + 1) or 0
    return { total = #all, rated = settled, missing = missing, queued = queued, kept = stats.kept,
        loads = stats.loads, limit = REQUESTS, seconds = seconds, perSecond = perSecond,
        eta = perSecond > 0 and left > 0 and left / perSecond or nil }
end

-- the filters or the sort changed: the list from what is rated, the parked ones looked at again
function Rank.Dirty()
    Rebuild()
    if parkedN == 0 then return end
    local rest = {}
    for i = reviewAt, reviewEnd do rest[#rest + 1] = review[i] end
    for _, c in ipairs(parked) do rest[#rest + 1] = c end
    parked, review, reviewAt, reviewEnd = {}, rest, 1, #rest
    if not running and #all > 0 then
        running = true
        Schedule(0)
    end
end

function Rank.Groups() return groups end
function Rank.Count() return count end

local service = Sendit.Service("upgrade")
if service then
    service.OnChange(function()
        cache, attached = {}, false
        if ns.db then ns.db.auctionRatings = nil end
        if #all > 0 then Rank.Start(all, feed) end
    end)
end
