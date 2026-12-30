--[[
  Tracker: one player position for the window and the compact map. It runs while one of them wants it and
  the player is inside an instance with a map or in a cave (Caves); the Locator runs only in an instance, and not in
  one the client lays on a continent map (The Shaper's Terrace): there each flight master it makes the navigation
  target turns the minimap's guide arrow, which no addon can hide (emptying its texture did not hold). When the
  last one lets go it runs on LINGER s more, so the window opened again finds the player at once (a new place
  stops it at once).
  Tracker.Want(who, on)  "window" / "overlay"
  Tracker.On(fn(state | false, id)[, name])  every TICK s while running; false: no position yet (Locator busy);
    name: its part in the slow frames Perf records
  Tracker.OnRun(fn(instance map ID | nil)) it starts / stops
  Tracker.Running() -> instance map ID | nil;  Tracker.Locating() -> the Locator is looking
  state = Position's { x, y, facing, outside, room, level }
]]
local _, ns = ...
local Tracker = {}
ns.Tracker = Tracker

local TICK = 1 / 30       -- the located position moves smoothly only when read this often
local LINGER = 60
local wants, listeners, names, runs = {}, {}, {}, {}
local pos, lingering

local driver = CreateFrame("Frame")
driver:Hide()

local CONTINENT = Enum and Enum.UIMapType and Enum.UIMapType.Continent or 2

-- the client lays the player on a continent map (an instance built in the open world); logs whether that map gives a
-- position there, for a later position source
local function OnContinent()
    local api = C_Map
    if not (api and api.GetBestMapForUnit and api.GetMapInfo) then return false end
    local ok, raw = pcall(api.GetBestMapForUnit, "player")
    local id = ok and Sendit.Safe.Plain(raw, "number") or nil
    local info = id and api.GetMapInfo(id)
    if not (info and Sendit.Safe.Plain(info.mapType, "number") == CONTINENT) then return false end
    local pos = api.GetPlayerMapPosition and select(2, pcall(api.GetPlayerMapPosition, id, "player"))
    ns.Debug("tracker continent map", id, "position", type(pos) == "table" and "yes" or "no")
    return true
end

local function Stop()
    if pos or ns.Locator.IsRunning() then ns.Debug("tracker stop") end
    driver:Hide()
    if ns.Locator.IsRunning() then ns.Locator.Stop() end
    local was = pos
    pos = nil
    if was then for _, fn in ipairs(runs) do fn(nil) end end
end

local function Update()
    local here = ns.Catalog.Spot()
    if not ((next(wants) or (lingering and pos)) and ns.Catalog.Has(here)) then return Stop() end
    if pos and pos.id == here then return end
    pos = ns.Position.New(here, ns.maps[here])
    ns.Debug("tracker start", here)
    if ns.Locator.Available() and here == ns.Catalog.Here() and not OnContinent() then  -- not in a cave
        ns.Locator.Start(here)
    end
    driver:Show()
    for _, fn in ipairs(runs) do fn(here) end
end

function Tracker.Want(who, on)
    if (wants[who] ~= nil) ~= (on == true) then ns.Debug("tracker want", who, tostring(on), "by", ns.DebugCaller(3)) end
    wants[who] = on or nil
    if not next(wants) and pos then
        local token = {}
        lingering = token
        C_Timer.After(LINGER, function()
            if lingering ~= token then return end
            lingering = nil
            Update()
        end)
    elseif next(wants) then
        lingering = nil
    end
    Update()
end

function Tracker.On(fn, name)
    listeners[#listeners + 1] = fn
    names[#listeners] = name or ("listener" .. #listeners)
end
function Tracker.OnRun(fn) runs[#runs + 1] = fn end
function Tracker.Running() return pos and pos.id or nil end
function Tracker.Locating() return ns.Locator.IsRunning() end

local wait = 0
driver:SetScript("OnUpdate", function(_, elapsed)
    wait = wait + elapsed
    if wait < TICK or not pos then return end
    wait = 0
    local state = ns.Perf.Time("read", pos.Read, pos) or false
    for i, fn in ipairs(listeners) do
        if pos then ns.Perf.Time(names[i], fn, state, pos.id) end
    end
end)

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_ENTERING_WORLD")  -- entering or leaving an instance
ns.Arrival.Also(events)
events:SetScript("OnEvent", function()
    lingering = nil
    Stop()
    Update()
end)
ns.Caves.OnChange(function()
    lingering = nil
    Stop()
    Update()
end)
