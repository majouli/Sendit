--[[
  DoorLearn: the dungeon and raid entrances the data lacks (Forever's own instances: their portals are only on the
  server), learned where the player walked in - the open-world spot (continents 0 / 1) the player stood on as the
  loading screen into an instance began. Only a real way in counts (no login, no /reload); a door the data already
  has within KNOWN yards is not learned again. Up to KEEP sightings per instance (account wide, SavedVariables
  SenditMapsDoors = { [instance map ID] = { { continent, x, y, z }, ... } }); its door is the sighting most others
  lie within SAME yards of (a summon into the instance stays one stray sighting), the latest on a tie.
  Each learned door joins ns.worldDoors (world map pins, WorldDoors) and the map.doors of every cave whose floor
  holds it (its pixels by the cave map's w2p, its level from the walk data) - for the cave maps, CaveTargets and the
  compact map's targets.
  DoorLearn.Doors() -> { { instance, continent, x, y, learned = true }, ... };  DoorLearn.Apply() after a change
]]
local _, ns = ...
local Safe = Sendit.Safe
local DoorLearn = {}
ns.DoorLearn = DoorLearn

local KEEP, SAME, KNOWN = 5, 30, 60
local WORLD = { [0] = true, [1] = true }
local left  -- { continent, x, y, z } where the player stood as the last loading screen began

local function Store()
    if type(SenditMapsDoors) ~= "table" then SenditMapsDoors = {} end
    return SenditMapsDoors
end

local function Near(a, b, yards) return (a[2] - b[2]) ^ 2 + (a[3] - b[3]) ^ 2 <= yards * yards end

-- the sighting most others agree with (the latest on a tie)
local function Best(list)
    local best, most
    for i, s in ipairs(list) do
        local n = 0
        for _, o in ipairs(list) do if o[1] == s[1] and Near(s, o, SAME) then n = n + 1 end end
        if not most or n >= most then best, most = list[i], n end
    end
    return best
end

local function Known(id, spot)
    for _, d in ipairs(ns.worldDoors or {}) do
        if not d.learned and d[1] == id and d[2] == spot[1] and (d[3] - spot[2]) ^ 2 + (d[4] - spot[3]) ^ 2 <= KNOWN * KNOWN then
            return true
        end
    end
end

function DoorLearn.Doors()
    local out = {}
    for id, list in pairs(Store()) do
        local s = type(id) == "number" and type(list) == "table" and Best(list)
        if s then out[#out + 1] = { id, s[1], s[2], s[3], learned = true } end
    end
    table.sort(out, function(a, b) return a[1] < b[1] end)
    return out
end

-- the cave floor regions holding a world spot
local function InCave(art, d)
    if art.cave.continent ~= d[2] then return false end
    for _, floor in ipairs(art.cave.floors) do
        for _, r in ipairs(floor.regions) do
            if d[3] >= r[5] and d[3] <= r[8] and d[4] >= r[6] and d[4] <= r[9] then return true end
        end
    end
end

local function Strip(list)
    for i = #(list or {}), 1, -1 do if list[i].learned then table.remove(list, i) end end
end

function DoorLearn.Apply()
    Strip(ns.worldDoors)
    for _, map in pairs(ns.maps) do Strip(map.doors) end
    ns.worldDoors = ns.worldDoors or {}
    for _, d in ipairs(DoorLearn.Doors()) do
        ns.worldDoors[#ns.worldDoors + 1] = d
        for id, art in pairs(ns.art or {}) do
            local map = ns.maps[id]
            if art.cave and map and map.w2p and InCave(art, d) then
                local a = map.w2p
                local x, y = a[1] * d[3] + a[2] * d[4] + a[3], a[4] * d[3] + a[5] * d[4] + a[6]
                map.doors = map.doors or {}
                map.doors[#map.doors + 1] = { d[1], ns.Nav.LevelAt(id, x, y), x, y, learned = true }
            end
        end
    end
    ns.WorldDoors.Reset()
end

local function Learn(id)
    local spot = left
    left = nil
    if not (spot and WORLD[spot[1]]) or Known(id, spot) then return end
    local list = Store()[id] or {}
    Store()[id] = list
    list[#list + 1] = spot
    while #list > KEEP do table.remove(list, 1) end
    DoorLearn.Apply()
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("PLAYER_LEAVING_WORLD")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:SetScript("OnEvent", function(_, event, isLogin, isReload)
    if event == "PLAYER_LOGIN" then return DoorLearn.Apply() end
    if event == "PLAYER_LEAVING_WORLD" then
        local x, y, z, map = Safe.Call(UnitPosition, "player")
        local plain = Safe.IsPlain
        left = (plain(x) and plain(y) and plain(map)) and { map, math.floor(x * 10 + 0.5) / 10,
            math.floor(y * 10 + 0.5) / 10, plain(z) and math.floor(z * 10 + 0.5) / 10 or nil } or nil
        return
    end
    local inside, kind = IsInInstance()
    if isLogin or isReload or not inside or (kind ~= "party" and kind ~= "raid") then
        left = nil
        return
    end
    local id = Safe.Plain(select(8, GetInstanceInfo()), "number")
    if id then Learn(id) else left = nil end
end)
