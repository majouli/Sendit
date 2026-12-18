--[[
  ItemRatings: rates items through Sendit Upgrade (Service "upgrade"), each item once; one scanner per
  module (Sendit.ItemRatings.New(name)). Each frame rates until BUDGET ms are used (one whole-character
  recalculation per item can be slow: a fixed count per frame ran into "script ran too long").
  Before the server is asked, Upgrade's Wearable drops items the class can never wear. An uncached item waits
  aside in an ItemLoader and never blocks the queue (asked in turn, within its request limit); when the queue is done the items that timed out get one more round (the server may have been busy) -
  never those the server said it does not have. An item that never arrives counts as "not loaded", never
  "no upgrade".
  Ratings.Start(itemIDs, onProgress, onDone[, opts]) / Stop()   onProgress at most every PROGRESS s
    opts.skip(itemID) -> true: known not to be on the server - counted missing at once, never asked for
  Ratings.Prefer(itemIDs)   items of the running scan rated before the rest (what is on screen)
  Ratings.Get(itemID) -> rating | false (no upgrade / unusable / above level) | nil (not yet / not loaded)
  Ratings.Gated(itemID) -> rating of an item that needs a higher level (rating.gate = that level)
  Ratings.Progress() -> rated, total, running, missing
  Ratings.Why(itemID) -> "missing" | "worse" | "nogain" | "gate" | "error" | Upgrade's status
  Ratings.Note(key, value)   a module's own fact about the running scan into its RatingLog record
  Sendit.ItemRatings.New(name)   name: the module, for the RatingLog (SenditLogDB.ratings)
]]
local _, ns = ...
local BUDGET, FALLBACK_COUNT = 5, 8           -- ms per frame; items per frame without a clock
local ROUNDS, PROGRESS = 2, 0.5

local function Service() return ns.Service("upgrade") end

local function New(name)
    local Ratings = {}
    local results, queue, why, gated, timedOut, inScan, urgent = {}, {}, {}, {}, {}, {}, {}
    local head, total, rated, missing, round, ticker = 1, 0, 0, 0, 1, nil
    local progressAt = 0
    local onProgress, onDone, log, loader

    local function Cancel()
        if ticker then ticker:Cancel() ticker = nil end
        if loader then loader.Clear() end
    end

    function Ratings.Stop()
        if ticker then ns.RatingLog.Finish(log, "stopped") end
        Cancel()
    end

    local function Store(itemID, r)
        local gain = r.status == "ok" and type(r.pct) == "number" and r.pct > 0
        local rating = gain and { pct = r.pct, slotPct = r.slotPct, label = r.label, equipLoc = r.equipLoc,
            secondaryPct = r.secondaryPct, secondaryLabel = r.secondaryLabel, gate = r.gate }
        if gain and r.gate then gated[itemID] = rating end
        if gain and not r.gate then
            results[itemID] = rating
        else
            results[itemID] = false
            why[itemID] = r.status ~= "ok" and tostring(r.status) or r.gate and "gate"
                or (type(r.pct) == "number" and r.pct < 0) and "worse" or "nogain"
        end
        rated = rated + 1
    end

    -- true when it is answered; false: it is loading. An item the class can never wear is answered at once.
    local function Rate(svc, itemID)
        if svc.Wearable then
            local ok, wearable, reason = pcall(svc.Wearable, itemID)
            if ok and wearable == false then
                results[itemID], why[itemID] = false, tostring(reason or "unusable")
                rated = rated + 1
                ns.RatingLog.Add(log, "unwearable")
                return true
            end
        end
        local Clock = debugprofilestop
        local start = Clock and Clock()
        local ok, r = pcall(svc.Rate, itemID)
        if start and ok and type(r) == "table" and r.status ~= "loading" then ns.RatingLog.Time(log, "cpu", Clock() - start) end
        if not ok or type(r) ~= "table" then
            results[itemID], why[itemID] = false, "error"
            rated = rated + 1
            return true
        end
        if r.status == "loading" then return false end
        Store(itemID, r)
        return true
    end

    local function Lost(itemID, reason)
        missing = missing + 1
        why[itemID] = "missing"
        if reason == "timeout" then timedOut[itemID] = true end
    end

    local function Finish()
        Cancel()
        ns.RatingLog.Note(log, "rated", rated)
        ns.RatingLog.Note(log, "missing", missing)
        ns.RatingLog.Finish(log, "done")
        if onDone then onDone() end
    end

    -- one more round for the items that timed out: the server may have been busy
    local function NextRound()
        if round >= ROUNDS or next(timedOut) == nil then return false end
        round, queue, head = round + 1, {}, 1
        for itemID in pairs(timedOut) do
            why[itemID], queue[#queue + 1] = nil, itemID
            missing = missing - 1
        end
        timedOut = {}
        table.sort(queue)
        ns.RatingLog.Note(log, "round", round)
        return true
    end

    local function Tick()
        local svc = Service()
        if not svc then Cancel() return end
        local Clock = debugprofilestop
        local now, start, count = GetTime(), Clock and Clock(), 0
        local function Spent()
            if start then return Clock() - start >= BUDGET end
            return count >= FALLBACK_COUNT
        end
        loader.Step(now, Spent, function(itemID)
            count = count + 1
            return Rate(svc, itemID)
        end, Lost)
        local function Open(itemID)
            return results[itemID] == nil and why[itemID] == nil and not loader.Has(itemID)
        end
        while #urgent > 0 and not Spent() do
            local itemID = table.remove(urgent, 1)
            if Open(itemID) then
                count = count + 1
                if not Rate(svc, itemID) then loader.Wait(itemID, now) end
            end
        end
        while head <= #queue and not Spent() do
            local itemID = queue[head]
            queue[head], head = false, head + 1
            if Open(itemID) then
                count = count + 1
                if not Rate(svc, itemID) then loader.Wait(itemID, now) end
            end
        end
        if head > #queue and loader.Count() == 0 and not NextRound() then return Finish() end
        if start then ns.RatingLog.Time(log, "frame", Clock() - start) end
        if Sendit.Debug and Sendit.Debug.On() then
            Sendit.Debug.Value("ratings", "frameMs", start and (Clock() - start) or count)
            Sendit.Debug.Value("ratings", "progress", ("%d/%d missing %d round %d"):format(rated, total, missing, round))
        end
        if onProgress and now - progressAt >= PROGRESS then
            progressAt = now
            onProgress()
        end
    end

    function Ratings.Start(itemIDs, progress, done, opts)
        Ratings.Stop()
        results, queue, why, gated, timedOut, inScan, urgent = {}, {}, {}, {}, {}, {}, {}
        head, rated, missing, round, progressAt = 1, 0, 0, 1, 0
        onProgress, onDone = progress, done
        local skip = opts and opts.skip
        local seen, skipped = {}, 0
        for _, itemID in ipairs(itemIDs) do
            if type(itemID) == "number" and not seen[itemID] then
                seen[itemID] = true
                if skip and skip(itemID) then
                    Lost(itemID, "skipped")
                    skipped = skipped + 1
                else
                    queue[#queue + 1] = itemID
                    inScan[itemID] = true
                end
            end
        end
        total = #queue + skipped
        log = ns.RatingLog.Start(name, total)
        ns.RatingLog.Note(log, "skipped", skipped)
        loader = ns.ItemLoader.New(log)
        if #queue == 0 then
            ns.RatingLog.Finish(log, "done")
            if onDone then onDone() end
            return
        end
        ticker = C_Timer.NewTicker(0, Tick)
        Tick()
    end

    function Ratings.Prefer(itemIDs)
        if not ticker then return end
        for _, itemID in ipairs(itemIDs) do
            if inScan[itemID] then urgent[#urgent + 1] = itemID end
        end
    end

    function Ratings.Note(key, value) ns.RatingLog.Note(log, key, value) end
    function Ratings.Get(itemID) return results[itemID] end
    function Ratings.Why(itemID) return why[itemID] end
    function Ratings.Gated(itemID) return gated[itemID] end
    function Ratings.Progress() return rated, total, ticker ~= nil, missing end
    return Ratings
end

ns.ItemRatings = { New = New }
