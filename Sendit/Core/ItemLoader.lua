--[[
  ItemLoader: brings the data of items a scanner (ItemRatings) waits for from the server. The items wait in their
  order and are asked for in turn (round robin: every waiting item gets its request before any is asked again), at
  most REQUESTS a second over all loaders and ItemLoader.Take's callers, again after growing gaps (GAPS s); after the last gap the item is lost
  ("timeout"). The server's own "no such item" (GET_ITEM_INFO_RECEIVED with success false) loses it at once
  ("failed"); its "here it is" lets the scanner try it in the next step (an asked item is also looked at every POLL s:
  the event may have gone to another addon's earlier request).
  local loader = Sendit.ItemLoader.New(log)   log: a RatingLog record | nil (requests, answered, failed, timedOut, wait)
  loader.Wait(itemID, now)                     an item that is not there yet (a waiting one stays where it is)
  loader.Step(now, Spent, Try, Lost)           Try(itemID) -> true: answered, it leaves; Lost(itemID, "failed" | "timeout");
                                               Spent() -> true: the frame's budget is used up
  loader.Count() -> items waiting;  loader.Has(itemID) -> it waits here;  loader.Clear()
  Sendit.ItemLoader.Take([now, who]) -> true: one request of this second's shared REQUESTS may go out (for code that
  asks the server itself: who = "scan", "rank", "wardrobe", ...). Fair shares: while others asked within ACTIVE s,
  each caller (every loader is one) gets at most an equal part of the second, so nobody starves another.
]]
local _, ns = ...
local ItemLoader = {}
ns.ItemLoader = ItemLoader

local REQUESTS = 20            -- item requests a second (an assumption: more is unproven, RatingLog counts them)
local GAPS = { 2, 4, 8 }       -- seconds after the 1st, 2nd and 3rd request before the next (or giving up)
local POLL = 0.25              -- seconds between looks whether an asked item came without its event

local watchers = {}            -- itemID -> { [loader] = true }: who waits for the server's answer
local ACTIVE = 2               -- seconds a caller counts as asking (for the fair share)
local second, sent = 0, 0      -- the shared limit: requests in this second
local asked, used = {}, {}     -- caller -> when it last asked / requests in this second

function ItemLoader.Take(now, who)
    now = now or GetTime()
    who = who or "other"
    local s = math.floor(now)
    if s ~= second then second, sent, used = s, 0, {} end
    asked[who] = now
    local callers = 0
    for k, at in pairs(asked) do
        if now - at <= ACTIVE then callers = callers + 1 else asked[k] = nil end
    end
    if sent >= REQUESTS or (used[who] or 0) >= math.ceil(REQUESTS / callers) then return false end
    sent, used[who] = sent + 1, (used[who] or 0) + 1
    return true
end

local function Answer(itemID, success)
    if not ns.Safe.IsNumber(itemID) or ns.Safe.IsSecret(success) then return end
    local list = watchers[itemID]
    if not list then return end
    for loader in pairs(list) do loader.Answered(itemID, success) end
end

local events = CreateFrame("Frame")
events:RegisterEvent("GET_ITEM_INFO_RECEIVED")
events:SetScript("OnEvent", function(_, _, itemID, success) Answer(itemID, success) end)

local function Request(itemID)
    local api = C_Item or {}
    if api.RequestLoadItemDataByID then pcall(api.RequestLoadItemDataByID, itemID) end
end

-- the item's data is there (a cheap check before trying it); without the call: try it
local function Cached(itemID)
    local api = C_Item or {}
    if not api.IsItemDataCachedByID then return true end
    local ok, cached = pcall(api.IsItemDataCachedByID, itemID)
    return not ok or cached ~= false
end

function ItemLoader.New(log)
    local loader = {}
    local order, state, cursor = {}, {}, 1

    local function Watch(itemID, on)
        local list = watchers[itemID]
        if on then
            if not list then list = {} watchers[itemID] = list end
            list[loader] = true
        elseif list then
            list[loader] = nil
            if next(list) == nil then watchers[itemID] = nil end
        end
    end

    function loader.Answered(itemID, success)
        local s = state[itemID]
        if not s then return end
        if success == false then s.failed = true else s.arrived = true end
    end

    function loader.Wait(itemID, now)
        if state[itemID] then return end
        state[itemID] = { tries = 0, due = now, since = now, look = now }
        order[#order + 1] = itemID
        Watch(itemID, true)
    end

    local function MayRequest(now) return ItemLoader.Take(now, loader) end

    -- "done" (it leaves), "denied" (due, but the request limit is used up) or nil (it waits on)
    local function Visit(itemID, s, now, Try, Lost)
        if s.failed then
            ns.RatingLog.Add(log, "failed")
            Lost(itemID, "failed")
            return "done"
        end
        local ready = s.arrived
        if not ready and s.tries > 0 and now >= s.look then
            s.look = now + POLL
            ready = Cached(itemID)
        end
        if ready then
            s.arrived = false
            if Try(itemID) then
                ns.RatingLog.Add(log, "answered")
                ns.RatingLog.Time(log, "wait", now - s.since)
                return "done"
            end
        end
        if now < s.due then return nil end
        if s.tries >= #GAPS then
            ns.RatingLog.Add(log, "timedOut")
            Lost(itemID, "timeout")
            return "done"
        end
        if MayRequest(now) then
            s.tries = s.tries + 1
            s.due = now + GAPS[s.tries]
            Request(itemID)
            ns.RatingLog.Add(log, "requests")
            return nil
        end
        return "denied"
    end

    function loader.Step(now, Spent, Try, Lost)
        local n = #order
        if n == 0 then return end
        if cursor > n then cursor = 1 end
        -- the next step starts at the first item the limit turned away: each gets its turn before any is asked again
        local gone, denied, visited, i = nil, nil, 0, cursor
        while visited < n and not Spent() do
            local itemID = order[i]
            local result = Visit(itemID, state[itemID], now, Try, Lost)
            if result == "done" then
                gone = gone or {}
                gone[itemID] = true
            elseif result == "denied" and not denied then
                denied = i
            end
            visited = visited + 1
            i = i % n + 1
        end
        cursor = denied or i
        if not gone then return end
        local kept, before = {}, 0
        for k, itemID in ipairs(order) do
            if gone[itemID] then
                state[itemID] = nil
                Watch(itemID, false)
            else
                kept[#kept + 1] = itemID
                if k < cursor then before = before + 1 end
            end
        end
        order, cursor = kept, before + 1
    end

    function loader.Count() return #order end
    function loader.Has(itemID) return state[itemID] ~= nil end

    function loader.Clear()
        for _, itemID in ipairs(order) do Watch(itemID, false) end
        order, state, cursor = {}, {}, 1
    end

    return loader
end
