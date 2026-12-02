--[[
  Entrances: where an instance is entered, on its room map. The map data's portals, else the classic server's
  portal arrival point (Data/Entrances.lua); the spot the player stood on first after entering - learned
  while the map or the compact map tracks the player (account wide, SavedVariables SenditMapsEntrances =
  { [instance map ID] = { level, x, y } }) - where there is none, or where it lies more than OFF yards from it
  (the data's point is wrong there).
  Only a real way in teaches it, not a login or /reload inside the instance.
  Entrances.Of(id) -> { { level, x, y (map pixels) }, ... } (empty: none known yet);  Entrances.Seen(state, id)
]]
local _, ns = ...
local Entrances = {}
ns.Entrances = Entrances

local LEARN = 45  -- seconds after entering: a first position fix in this time is the entrance
local OFF = 40    -- yards: a learned arrival this far from the data's entrance replaces it

local entered, enteredAt  -- the instance the player came into, when

local LEARNED_VERSION = 3  -- 1 also learned on /reload and login (wrong spots); 2 in the old map pixels: dropped

---@return table<any, any>
local function Learned()
    if type(SenditMapsEntrances) ~= "table" or SenditMapsEntrances.version ~= LEARNED_VERSION then
        SenditMapsEntrances = { version = LEARNED_VERSION }
    end
    return SenditMapsEntrances
end

-- map pixels per yard (the map's world-to-pixel transform), 1 when unknown
local function Scale(map)
    local m = map and map.w2p
    if not m then return 1 end
    return math.sqrt(m[1] * m[1] + m[2] * m[2])
end

-- a learned arrival far from every known point: the data's point is wrong there
local function Contradicts(spot, known, map)
    local limit = OFF * Scale(map)
    for _, p in ipairs(known) do
        local dx, dy = p[2] - spot[2], p[3] - spot[3]
        if p[1] == spot[1] and dx * dx + dy * dy <= limit * limit then return false end
    end
    return true
end

function Entrances.Of(id)
    local map = ns.maps[id]
    local known = (map and map.portals and #map.portals > 0 and map.portals) or (ns.entrances and ns.entrances[id])
    local spot = id and Learned()[id]
    if type(spot) ~= "table" or not (spot[2] and spot[3]) then spot = nil end
    if known and not (spot and Contradicts(spot, known, map)) then return known end
    return spot and { spot } or {}
end

-- a tracked position (Tracker.On): the first fix after entering an instance without a known entrance
function Entrances.Seen(state, id)
    if not (state and id and id == entered and enteredAt) then return end
    if GetTime() - enteredAt > LEARN then
        enteredAt = nil
        return
    end
    enteredAt = nil
    if state.outside or not state.x then return end
    Learned()[id] = { state.level or 1, math.floor(state.x * 10 + 0.5) / 10, math.floor(state.y * 10 + 0.5) / 10 }
end
ns.Tracker.On(Entrances.Seen)

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
-- only a real way in counts (a loading screen from outside): a login or /reload inside starts wherever you stand
events:SetScript("OnEvent", function(_, _, isLogin, isReload)
    local here = ns.Catalog.Here()
    if here ~= entered then
        entered = here
        enteredAt = here and not isLogin and not isReload and GetTime() or nil
    end
end)
