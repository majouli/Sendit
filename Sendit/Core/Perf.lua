--[[
  Perf: a module's slow frames, recorded always (one clock read per timed call) - for analysis without a debug switch.
  A frame whose timed work took more than SLOW ms is reported (its total, each part's ms and calls, the frame rate);
  every PERIOD s in which timed work ran, or the frame rate was low, a period line (the frame rate, each part's ms and
  calls in it) - how often a module's work runs shows there.
  Sendit.Perf.New(sinks) -> perf;  perf.Time(label, fn, ...) -> fn's results (nested timed calls count in their own
    label, the frame's total once).  sinks = { slow = fn(ms, parts, fps), period = fn(fps, parts) | nil,
    fps = fn(fps) | nil, frame = fn(ms, work) | nil }; without slow: SenditLogDB.slow[sinks.name] (the last MAX_SLOW
    lines); frame: every frame with timed work, once the next frame's first timed call comes - its total and
    work[label] = ms (reused: read it during the call only)
]]
local _, ns = ...
local Perf = {}
ns.Perf = Perf

local SLOW = 25                -- ms of timed work in one frame
local PERIOD, LOW_FPS = 2, 30
local MAX_SLOW = 100

local function Store(name)
    return function(ms, parts, fps)
        if type(SenditLogDB) ~= "table" then SenditLogDB = {} end
        SenditLogDB.slow = type(SenditLogDB.slow) == "table" and SenditLogDB.slow or {}
        local list = type(SenditLogDB.slow[name]) == "table" and SenditLogDB.slow[name] or {}
        SenditLogDB.slow[name] = list
        list[#list + 1] = ("%s %.1f ms: %s fps %.0f"):format(date("%H:%M:%S"), ms, parts, fps)
        if #list > MAX_SLOW then table.remove(list, 1) end
    end
end

function Perf.New(sinks)
    local slow = sinks.slow or Store(sinks.name or "?")
    local stamp, work, calls, order = nil, {}, {}, {}
    local depth, total = 0, 0
    local period, periodCalls, periodOrder = {}, {}, {}

    local function Flush()
        if sinks.frame then sinks.frame(total, work) end
        if total > SLOW then
            local parts = {}
            for _, label in ipairs(order) do parts[#parts + 1] = ("%s %.1f/%d"):format(label, work[label], calls[label]) end
            slow(total, table.concat(parts, " "), GetFramerate and GetFramerate() or 0)
        end
        for k = #order, 1, -1 do  -- the same tables every frame (no garbage per frame)
            local label = order[k]
            work[label], calls[label], order[k] = nil, nil, nil
        end
        total = 0
    end

    local function Done(label, t0, ...)
        local ms = debugprofilestop() - t0
        if not period[label] then period[label], periodCalls[label], periodOrder[#periodOrder + 1] = 0, 0, label end
        period[label], periodCalls[label] = period[label] + ms, periodCalls[label] + 1
        depth = depth - 1
        if depth == 0 then total = total + ms end
        if not work[label] then work[label], calls[label], order[#order + 1] = 0, 0, label end
        work[label], calls[label] = work[label] + ms, calls[label] + 1
        return ...
    end

    local perf = {}
    function perf.Time(label, fn, ...)
        if not debugprofilestop then return fn(...) end
        local now = GetTime()
        if now ~= stamp then
            if stamp then Flush() end
            stamp, depth = now, 0  -- a call that raised last frame never came back
        end
        depth = depth + 1
        return Done(label, debugprofilestop(), fn(...))
    end

    if sinks.period or sinks.fps then
        local wait, frames = 0, 0
        local driver = CreateFrame("Frame")
        driver:SetScript("OnUpdate", function(_, elapsed)
            wait, frames = wait + elapsed, frames + 1
            if wait < PERIOD then return end
            local fps = frames / wait
            wait, frames = 0, 0
            if sinks.fps then sinks.fps(math.floor(fps + 0.5)) end
            if #periodOrder == 0 and fps >= LOW_FPS then return end
            local parts = {}
            for _, label in ipairs(periodOrder) do
                parts[#parts + 1] = ("%s %.0f/%d"):format(label, period[label], periodCalls[label])
            end
            period, periodCalls, periodOrder = {}, {}, {}
            if sinks.period then sinks.period(fps, table.concat(parts, " ")) end
        end)
    end
    return perf
end
