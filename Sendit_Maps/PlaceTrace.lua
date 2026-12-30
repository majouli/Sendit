--[[
  PlaceTrace: in the suite's debug mode (Sendit.Debug) where the client says the player is, for analysis - on each
  loading screen, entering, map and zone change one "place" line: the instance (kind, map ID), the zone and sub zone,
  the client's map for the player, the map shown, the tracker and the Locator. And who else sets the navigation target
  (super-tracking, user waypoints): the calling addon with its count, at most one line per EVERY s each. Reads only;
  free while the mode is off.
]]
local _, ns = ...

local EVERY = 10
local Plain = Sendit.Safe.Plain

local function Text(v) return tostring(Plain(v, "string") or Plain(v, "number") or "-") end

local function Place(event, ...)
    if not Sendit.Debug.On() then return end
    local _, kind, _, _, _, _, _, id = GetInstanceInfo()
    local okMap, map = pcall(function() return C_Map.GetBestMapForUnit("player") end)
    local args = {}
    for i = 1, select("#", ...) do args[#args + 1] = Text((select(i, ...))) end
    ns.Trace("place", event, table.concat(args, ","), "instance", Text(kind), Text(id),
        "zone", Text(GetRealZoneText()), "/", Text(GetSubZoneText and GetSubZoneText()), "map", okMap and Text(map) or "-",
        "spot", tostring(ns.Catalog.Spot()), "tracker", tostring(ns.Tracker.Running()),
        "locator", ns.Locator.IsRunning() and "on" or "off")
end

local events = CreateFrame("Frame")
for _, e in ipairs({ "LOADING_SCREEN_ENABLED", "PLAYER_ENTERING_WORLD", "PLAYER_MAP_CHANGED", "ZONE_CHANGED_NEW_AREA" }) do
    pcall(events.RegisterEvent, events, e)
end
events:SetScript("OnEvent", function(_, event, ...) Place(event, ...) end)

-- another addon's navigation target: by whom, how often
local seen = {}
local function Caller()
    local ok, stack = pcall(debugstack, 3, 6, 0)
    if not ok or type(stack) ~= "string" then return "?" end
    local addon = stack:match("AddOns[/\\]([^/\\]+)[/\\]")
    if addon == "Sendit_Maps" then return nil end  -- ours (the Locator, the kept tracking)
    return addon or "client"
end

local function Hook(api, name)
    if not (api and type(api[name]) == "function") then return end
    hooksecurefunc(api, name, function()
        if not Sendit.Debug.On() then return end
        local who = Caller()
        if not who then return end
        local key = name .. " " .. who
        local s = seen[key] or { n = 0, at = -EVERY }
        seen[key] = s
        s.n = s.n + 1
        if GetTime() - s.at < EVERY then return end
        ns.Trace("navigation target", name, "by", who, s.n, "calls")
        s.at, s.n = GetTime(), 0
    end)
end
for _, name in ipairs({ "SetSuperTrackedMapPin", "SetSuperTrackedUserWaypoint", "SetSuperTrackedQuestID",
    "SetSuperTrackedContent", "SetSuperTrackedVignette", "ClearAllSuperTracked" }) do
    Hook(C_SuperTrack, name)
end
Hook(C_Map, "SetUserWaypoint")
