--[[
  Arrival: an instance entered or left without a loading screen (no PLAYER_ENTERING_WORLD: the client moves the player
  between the open world and an instance laid out in it) counts as entering - each frame given here gets its
  PLAYER_ENTERING_WORLD handler called as after a loading screen from outside (no login, no reload). A move is the
  instance map ID changing on PLAYER_MAP_CHANGED or ZONE_CHANGED_NEW_AREA outside a loading screen.
  Arrival.Also(frame)  frames in the order given (the order the client calls them on the real event)
]]
local _, ns = ...
local Arrival = {}
ns.Arrival = Arrival

local frames = {}
local last, loading

local function Place() return Sendit.Safe.Plain(select(8, GetInstanceInfo()), "number") end

function Arrival.Also(frame) frames[#frames + 1] = frame end

local function Moved()
    local here = Place()
    if loading or here == nil or here == last then return end
    last = here
    ns.Trace("arrival without a loading screen", here)
    for _, frame in ipairs(frames) do
        local fn = frame:GetScript("OnEvent")
        if fn then xpcall(function() fn(frame, "PLAYER_ENTERING_WORLD", false, false) end, geterrorhandler()) end
    end
end

local events = CreateFrame("Frame")
for _, e in ipairs({ "LOADING_SCREEN_ENABLED", "LOADING_SCREEN_DISABLED", "PLAYER_ENTERING_WORLD", "PLAYER_MAP_CHANGED",
    "ZONE_CHANGED_NEW_AREA" }) do
    pcall(events.RegisterEvent, events, e)
end
events:SetScript("OnEvent", function(_, event)
    if event == "LOADING_SCREEN_ENABLED" then loading = true
    elseif event == "LOADING_SCREEN_DISABLED" then loading = nil
    elseif event == "PLAYER_ENTERING_WORLD" then loading, last = nil, Place()
    else Moved() end
end)
