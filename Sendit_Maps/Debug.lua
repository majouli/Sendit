--[[
  Debug (diagnostic, English): /maps debug on | off | clear - while on, what the position finding does goes into
  SenditMapsDebug.log (account SavedVariables; written on /reload or logout) for analysis: who asks the tracker to
  run (with the caller), the tracker and locator starting and stopping, every flight master the locator tracks,
  and every super-tracking call of ANY addon on the client (hooked, with its caller), zone changes. Off again at
  every login and /reload (it costs: the position finding switches the tracking many times a second).
  ns.Debug(...)  one line (only while on);  ns.DebugOn() -> on;  ns.Slow(...) a slow line, kept even while off
  Slow frames (Perf, recorded always) go into SenditMapsDebug.slow (the last MAX_SLOW), which the log's flood cannot
  push out.
  The suite's debug mode (Sendit.Debug, the Errors page's switch): ns.Trace(...) a line of what the map decided
  (kills, runs, goals, ways, walks), ns.Value(key, value) a measure - both free while that mode is off.
]]
local _, ns = ...

local MAX_LINES, TRIM = 4000, 500   -- the oldest TRIM lines go at once
local MAX_SLOW = 100

local function Store()
    if type(SenditMapsDebug) ~= "table" then SenditMapsDebug = {} end
    SenditMapsDebug.log = type(SenditMapsDebug.log) == "table" and SenditMapsDebug.log or {}
    return SenditMapsDebug
end

local function On() return type(SenditMapsDebug) == "table" and SenditMapsDebug.on == true end

-- the caller, shortened: "File.lua:12 < File.lua:40"
local function Caller(skip)
    local ok, stack = pcall(debugstack, (skip or 3), 4, 0)
    if not ok or type(stack) ~= "string" then return "?" end
    local out = {}
    for file, line in stack:gmatch("([%w_]+%.lua)\"?%]?:(%d+)") do out[#out + 1] = file .. ":" .. line end
    return table.concat(out, " < ")
end

-- the time and the parts as one line
local function Line(...)
    local parts = {}
    for i = 1, select("#", ...) do parts[#parts + 1] = tostring((select(i, ...))) end
    return ("%.2f %s"):format(GetTime(), table.concat(parts, " "))
end

function ns.Debug(...)
    if not On() then return end
    local db = Store()
    db.log[#db.log + 1] = Line(...)
    local log = db.log
    if #log > MAX_LINES + TRIM then
        local kept = {}
        for i = #log - MAX_LINES + 1, #log do kept[#kept + 1] = log[i] end
        db.log = kept
    end
end

-- a slow line (Perf) kept in SenditMapsDebug.slow, whether the log is on or not (while on: in the log too)
function ns.Slow(...)
    ns.Debug(...)
    Sendit.Debug.Log("maps", ...)
    local db = Store()
    db.slow = type(db.slow) == "table" and db.slow or {}
    db.slow[#db.slow + 1] = Line(...)
    if #db.slow > MAX_SLOW then table.remove(db.slow, 1) end
end
ns.DebugCaller = Caller
ns.DebugOn = On

-- every super-tracking call on the client, ours or another addon's / Blizzard's
local function Hook(name)
    local api = C_SuperTrack
    if not (api and type(api[name]) == "function") then return end
    hooksecurefunc(api, name, function(...)
        if not On() then return end
        local args = {}
        for i = 1, select("#", ...) do args[#args + 1] = tostring((select(i, ...))) end
        ns.Debug("SuperTrack." .. name, table.concat(args, ","), "by", Caller(3))
    end)
end
for _, name in ipairs({ "SetSuperTrackedMapPin", "ClearSuperTrackedMapPin", "SetSuperTrackedUserWaypoint",
    "SetSuperTrackedQuestID", "SetSuperTrackedContent", "SetSuperTrackedVignette", "ClearAllSuperTracked" }) do
    Hook(name)
end

local events = CreateFrame("Frame")
pcall(events.RegisterEvent, events, "PLAYER_LOGIN")
for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "SUPER_TRACKING_CHANGED" }) do
    pcall(events.RegisterEvent, events, e)
end
events:SetScript("OnEvent", function(_, event, ...)
    if event == "PLAYER_LOGIN" then
        if On() then SenditMapsDebug.on = false end
        if type(SenditMapsDebug) == "table" then SenditMapsDebug.restrict = nil end  -- a dropped Lab switch
        return
    end
    if not On() then return end
    local _, kind, _, _, _, _, _, id = GetInstanceInfo()
    ns.Debug("event", event, "instance", tostring(kind), tostring(id), "locator", tostring(ns.Locator.IsRunning()),
        "tracker", tostring(ns.Tracker.Running()), ...)
end)

function ns.DebugCommand(arg)
    local db = Store()
    if arg == "on" then
        db.on = true
        print("Sendit Maps debug: ON - reproduce, then /reload so the log is saved; it is off again then (" .. #db.log .. " lines)")
        ns.Debug("debug on", "locator", tostring(ns.Locator.IsRunning()), "tracker", tostring(ns.Tracker.Running()))
    elseif arg == "off" then
        ns.Debug("debug off")
        db.on = false
        print("Sendit Maps debug: off (" .. #db.log .. " lines kept)")
    elseif arg == "clear" then
        db.log, db.slow, db.fps = {}, nil, nil
        print("Sendit Maps debug: log cleared")
    else
        print("Sendit Maps debug: " .. (db.on and "on" or "off") .. ", " .. #db.log .. " lines. /maps debug on | off | clear")
    end
end

function ns.Trace(...) Sendit.Debug.Log("maps", ...) end
function ns.Value(key, value) Sendit.Debug.Value("maps", key, value) end
