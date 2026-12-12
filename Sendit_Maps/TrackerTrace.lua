--[[
  TrackerTrace: in the suite's debug mode (Sendit.Debug) the position finding's course for analysis - each change
  between "a position" and "none" with what the Locator has then (running, its flight masters in sight, the place
  they are for, the world map open, the doubt), and while there is none a line every QUIET s; the seconds from
  the tracker's start to the first position. Reads only; free while the mode is off.
]]
local _, ns = ...

local QUIET = 5  -- seconds between lines while no position comes

local shown, since, startedAt, lastLine

local function Details()
    local nodes = ns.Sightings.Nodes()
    local map = _G["WorldMapFrame"]
    local okMap, open = pcall(function() return map and map:IsShown() end)
    local _, _, _, _, _, _, doubt = ns.Locator.Get()
    return ("locator %s, flight masters %d, for %s, world map %s, doubt %s"):format(
        ns.Locator.IsRunning() and "running" or "off", nodes and #nodes or 0, tostring(ns.Sightings.Place()),
        okMap and open and "open" or "closed", doubt and ("%.1f"):format(doubt) or "-")
end

ns.Tracker.OnRun(function(id)
    if not Sendit.Debug.On() then return end
    shown, since, startedAt, lastLine = nil, GetTime(), GetTime(), nil
    ns.Trace("tracker", id and ("start " .. id) or "stop", id and Details() or "")
end)

ns.Tracker.On(function(state, id)
    if not Sendit.Debug.On() then return end
    local now = GetTime()
    local has = state ~= false and state ~= nil
    if has ~= shown then
        if has and startedAt then
            ns.Value("first position after", now - startedAt)
            ns.Trace("first position", id, ("%.1f s after the start"):format(now - startedAt), Details())
            startedAt = nil
        else
            ns.Trace(has and "position" or "no position", id, ("after %.1f s"):format(now - (since or now)), Details())
        end
        shown, since, lastLine = has, now, now
    elseif not has and now - (lastLine or 0) >= QUIET then
        lastLine = now
        ns.Trace("still no position", id, ("%.0f s"):format(now - (since or now)), Details())
    end
end, "trace")
