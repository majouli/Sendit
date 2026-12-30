--[[
  Walks: the walk data the ways run on. A cave's is here (Data/CaveWalk.lua, ns.walk); the instances' lives in the
  load-on-demand addon Sendit_Maps_Walk (service "mapsWalk"), loaded on entering an instance (under the loading
  screen) or when a way is first asked for - never in combat, and tried once.
  Walks.Of(id) -> walk | nil;  Walks.Settled() -> no load can still come (loaded, tried, or nothing to load)
]]
local _, ns = ...
local Walks = {}
ns.Walks = Walks

local ADDON = "Sendit_Maps_Walk"
local tried = false

local function Load()
    local svc = Sendit.Service("mapsWalk")
    if svc or tried or InCombatLockdown() then return svc end
    tried = true
    local api = C_AddOns
    local t0 = debugprofilestop and debugprofilestop()
    if api and api.LoadAddOn then pcall(api.LoadAddOn, ADDON) end
    if t0 then ns.Slow("walk part loaded", ("%.0f ms"):format(debugprofilestop() - t0)) end
    return Sendit.Service("mapsWalk")
end

function Walks.Of(id)
    if ns.walk and ns.walk[id] then return ns.walk[id] end
    local svc = Load()
    return svc and svc.Of(id)
end

function Walks.Settled() return tried or Sendit.Service("mapsWalk") ~= nil end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
ns.Arrival.Also(events)
events:SetScript("OnEvent", function()
    if IsInInstance() then Load() end
end)
