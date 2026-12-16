--[[
  ItemRatings: rates items through Sendit Upgrade (Service "upgrade"), each item once; one scanner per
  module (Sendit.ItemRatings.New()). Each frame rates until BUDGET ms are used (one whole-character
  recalculation per item can be slow: a fixed count per frame ran into "script ran too long").
  An uncached item waits aside and never blocks the queue: requested at most REQUESTS per second,
  asked again every RETRY_AFTER s, RETRIES times; when the queue is done the missing items get one
  more round. An item that never arrives counts as "not loaded", never "no upgrade".
  Ratings.Start(itemIDs, onProgress, onDone) / Stop()   onProgress at most every PROGRESS s
  Ratings.Get(itemID) -> rating | false (no upgrade / unusable / above level) | nil (not yet / not loaded)
  Ratings.Gated(itemID) -> rating of an item that needs a higher level (rating.gate = that level)
  Ratings.Progress() -> rated, total, running, missing
  Ratings.Why(itemID) -> "missing" | "worse" | "nogain" | "gate" | "error" | Upgrade's status
]]
local _, ns = ...
local BUDGET, FALLBACK_COUNT = 5, 8           -- ms per frame; items per frame without a clock
local RETRIES, RETRY_AFTER, REQUESTS = 8, 1.5, 20
local ROUNDS, PROGRESS = 2, 0.5

local function Request(itemID)
    local api = C_Item or {}
    if api.RequestLoadItemDataByID then pcall(api.RequestLoadItemDataByID, itemID) end
end

-- cached means the item's data arrived (a cheap check before a whole recalculation); unknown: rate it
local function Arrived(itemID)
    local api = C_Item or {}
    if not api.IsItemDataCachedByID then return true end
    local ok, cached = pcall(api.IsItemDataCachedByID, itemID)
    return not ok or cached ~= false
end

local function Service() return ns.Service("upgrade") end

local function New()
    local Ratings = {}
    local results, queue, waiting, why, gated = {}, {}, {}, {}, {}
    local head, total, rated, missing, round, ticker = 1, 0, 0, 0, 1, nil
    local requestSecond, requestCount, progressAt = 0, 0, 0
    local onProgress, onDone

    local function Stop()
        if ticker then ticker:Cancel() ticker = nil end
    end
    Ratings.Stop = Stop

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

    -- true when it is answered; false: it is loading
    local function Rate(svc, itemID)
        local ok, r = pcall(svc.Rate, itemID)
        if not ok or type(r) ~= "table" then
            results[itemID], why[itemID] = false, "error"
            rated = rated + 1
            return true
        end
        if r.status == "loading" then return false end
        Store(itemID, r)
        return true
    end

    local function MayRequest(now)
        local second = math.floor(now)
        if second ~= requestSecond then requestSecond, requestCount = second, 0 end
        if requestCount >= REQUESTS then return false end
        requestCount = requestCount + 1
        return true
    end

    local function Wait(itemID, now)
        waiting[itemID] = { at = now - RETRY_AFTER, tries = 0 }  -- due at once: the first request
    end

    -- asks for due items within the request limit; rates the ones that arrived
    local function Waiting(svc, now, Spent)
        for itemID, w in pairs(waiting) do
            if Spent() then return end
            if w.tries > 0 and Arrived(itemID) and Rate(svc, itemID) then
                waiting[itemID] = nil
            elseif now - w.at >= RETRY_AFTER then
                if w.tries >= RETRIES then
                    waiting[itemID] = nil
                    missing = missing + 1
                    why[itemID] = "missing"
                elseif MayRequest(now) then
                    w.tries, w.at = w.tries + 1, now
                    Request(itemID)
                end
            end
        end
    end

    local function Finish()
        Stop()
        if onDone then onDone() end
    end

    local function Tick()
        local svc = Service()
        if not svc then Stop() return end
        local Clock = debugprofilestop
        local now, start, count = GetTime(), Clock and Clock(), 0
        local function Spent()
            if start then return Clock() - start >= BUDGET end
            return count >= FALLBACK_COUNT
        end
        Waiting(svc, now, Spent)
        while head <= #queue and not Spent() do
            local itemID = queue[head]
            queue[head], head, count = false, head + 1, count + 1
            if not Rate(svc, itemID) then Wait(itemID, now) end
        end
        if head > #queue and next(waiting) == nil then
            -- one more round for the items the server did not send: it may have been busy
            if missing > 0 and round < ROUNDS then
                round, queue, head = round + 1, {}, 1
                for itemID, reason in pairs(why) do
                    if reason == "missing" then why[itemID], queue[#queue + 1] = nil, itemID end
                end
                missing = 0
                table.sort(queue)
            else
                return Finish()
            end
        end
        if Sendit.Debug and Sendit.Debug.On() then
            Sendit.Debug.Value("ratings", "frameMs", start and (Clock() - start) or count)
            Sendit.Debug.Value("ratings", "progress", ("%d/%d missing %d round %d"):format(rated, total, missing, round))
        end
        if onProgress and now - progressAt >= PROGRESS then
            progressAt = now
            onProgress()
        end
    end

    function Ratings.Start(itemIDs, progress, done)
        Stop()
        results, queue, waiting, why, gated = {}, {}, {}, {}, {}
        head, rated, missing, round, progressAt = 1, 0, 0, 1, 0
        onProgress, onDone = progress, done
        local seen = {}
        for _, itemID in ipairs(itemIDs) do
            if type(itemID) == "number" and not seen[itemID] then
                seen[itemID] = true
                queue[#queue + 1] = itemID
            end
        end
        total = #queue
        if total == 0 then
            if onDone then onDone() end
            return
        end
        ticker = C_Timer.NewTicker(0, Tick)
        Tick()
    end

    function Ratings.Get(itemID) return results[itemID] end
    function Ratings.Why(itemID) return why[itemID] end
    function Ratings.Gated(itemID) return gated[itemID] end
    function Ratings.Progress() return rated, total, ticker ~= nil, missing end
    return Ratings
end

ns.ItemRatings = { New = New }
