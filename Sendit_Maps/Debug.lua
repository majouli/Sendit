--[[
  Debug (diagnostic, English): /maps debug on | off | clear - while on, what the position finding does goes into
  SenditMapsDebug.log (account SavedVariables; written on /reload or logout) for analysis: who asks the tracker to
  run (with the caller), the tracker and locator starting and stopping, every flight master the locator tracks,
  and every super-tracking call of ANY addon on the client (hooked, with its caller), zone changes. Off again at
  every login and /reload (it costs: the position finding switches the tracking many times a second).
  ns.Debug(...)  one line (only while on)
]]
local _, ns = ...

local MAX_LINES, TRIM = 4000, 500   -- the oldest TRIM lines go at once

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

function ns.Debug(...)
    if not On() then return end
    local db = Store()
    local parts = {}
    for i = 1, select("#", ...) do parts[#parts + 1] = tostring((select(i, ...))) end
    db.log[#db.log + 1] = ("%.2f %s"):format(GetTime(), table.concat(parts, " "))
    local log = db.log
    if #log > MAX_LINES + TRIM then
        local kept = {}
        for i = #log - MAX_LINES + 1, #log do kept[#kept + 1] = log[i] end
        db.log = kept
    end
end
ns.DebugCaller = Caller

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
        db.log = {}
        print("Sendit Maps debug: log cleared")
    else
        print("Sendit Maps debug: " .. (db.on and "on" or "off") .. ", " .. #db.log .. " lines. /maps debug on | off | clear")
    end
end
