--[[
  Perf: slow frames of the map's work, recorded always (one clock read per timed call): a frame whose timed work took
  more than SLOW ms goes into SenditMapsDebug.slow ("slow frame", each part's ms and calls, the frame rate) - for
  analysis without the debug log switched on. And every PERIOD s in which timed work ran, or the frame rate was low,
  one line into SenditMapsDebug.fps (the last MAX_PERIODS): the frame rate and each part's ms and calls in it - how
  often a map redraws shows there.
  Perf.Time(label, fn, ...) -> fn's results; its time counts towards this frame's and this period's work
]]
local _, ns = ...
local Perf = {}
ns.Perf = Perf

local SLOW = 25  -- ms of timed work in one frame
local PERIOD, MAX_PERIODS, LOW_FPS = 2, 150, 30

local stamp, work, calls, order = nil, {}, {}, {}
local depth, total = 0, 0  -- nested timed calls count in their own label, the frame's total only once

local function Flush()
    local parts = {}
    for _, label in ipairs(order) do
        parts[#parts + 1] = ("%s %.1f/%d"):format(label, work[label], calls[label])
    end
    if total > SLOW then
        ns.Slow("slow frame", ("%.1f ms:"):format(total), table.concat(parts, " "),
            ("fps %.0f"):format(GetFramerate and GetFramerate() or 0))
    end
    work, calls, order, total = {}, {}, {}, 0
end

local period, periodCalls, periodOrder = {}, {}, {}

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

function Perf.Time(label, fn, ...)
    if not debugprofilestop then return fn(...) end
    local now = GetTime()
    if now ~= stamp then
        if stamp then Flush() end
        stamp, depth = now, 0  -- a call that raised last frame never came back
    end
    depth = depth + 1
    return Done(label, debugprofilestop(), fn(...))
end

local wait, frames = 0, 0
local driver = CreateFrame("Frame")
driver:SetScript("OnUpdate", function(_, elapsed)
    wait, frames = wait + elapsed, frames + 1
    if wait < PERIOD then return end
    local fps = frames / wait
    wait, frames = 0, 0
    ns.Value("fps", math.floor(fps + 0.5))
    if #periodOrder == 0 and fps >= LOW_FPS then return end
    local parts = {}
    for _, label in ipairs(periodOrder) do
        parts[#parts + 1] = ("%s %.0f/%d"):format(label, period[label], periodCalls[label])
    end
    period, periodCalls, periodOrder = {}, {}, {}
    if type(SenditMapsDebug) ~= "table" then SenditMapsDebug = {} end
    local db = SenditMapsDebug
    db.fps = type(db.fps) == "table" and db.fps or {}
    db.fps[#db.fps + 1] = ("%.0f fps %.0f: %s"):format(GetTime(), fps, table.concat(parts, " "))
    if #db.fps > MAX_PERIODS then table.remove(db.fps, 1) end
end)
