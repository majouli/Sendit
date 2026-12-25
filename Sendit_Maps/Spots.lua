--[[
  Spots: the points of an instance map by kind ("boss" now; rares, entrances and more share the form) from
  Data/Spots.lua: ns.spots[instance map] = { { kind, npc, x, y (world), z (height) or levels, src }, ... }; a spot
  without a height takes the one Data/SpotHeights.lua measured from the walk data.
  World spots stay right when the map's drawing changes; they are put on the map here by its w2p, their levels
  are the given ones, else those of the smallest room holding the spot at its height (none in the open).
  Spots learned in game (account wide, SavedVariables SenditMapsSpots = { version, [instance map ID] =
  { [kind] = { [npc] = { x, y, z, n } } } }, n = visits averaged) replace a data spot more than OFF yards from
  them (the data is wrong there) - never one measured from combat logs (src "combat log ..."): a learned spot rests on
  the player's located position, which can be off by more than that - and add the ones the data lacks (after the data's, src "learned"). A boss only a
  drawn floor's pin knows (ns.Art: one who appears by transforming) comes last, from the pin (src "drawn").
  Spots.Of(id, kind) -> { { npc, x, y (map pixels), z (world height | nil), levels, src }, ... } in data order, cached;
  Spots.Learn(id, kind, npc, wx, wy, wz) one visit of the spot;  Spots.Changed(id) drops the map's cache
]]
local _, ns = ...
local Spots = {}
ns.Spots = Spots

local SLACK = { 3, 30 }  -- yards: a room at the spot's height, else one this far above or below
local OFF = 40           -- yards: a learned spot this far from the data's replaces it
local KEEP = 20          -- visits a learned spot averages; later ones still move it by 1/KEEP
local LEARNED_VERSION = 1

local cache = {}

---@return table<any, any>
local function Learned()
    if type(SenditMapsSpots) ~= "table" or SenditMapsSpots.version ~= LEARNED_VERSION then
        SenditMapsSpots = { version = LEARNED_VERSION }
    end
    return SenditMapsSpots
end

local function LearnedOf(id, kind)
    local map = Learned()[id]
    return type(map) == "table" and type(map[kind]) == "table" and map[kind] or {}
end

local function AsSpot(npc, l)
    return { npc = npc, x = l[1], y = l[2], z = l[3], src = "learned" }
end

local function LevelsAt(map, px, py, z)
    for _, slack in ipairs(SLACK) do
        local levels, best
        for _, g in ipairs(map.groups or {}) do
            local b, gz = g.box, g.z
            if b and gz and px >= b[1] and px <= b[1] + b[3] and py >= b[2] and py <= b[2] + b[4]
                and z >= gz[1] - slack and z <= gz[2] + slack and (not best or b[3] * b[4] < best) then
                levels, best = g.levels, b[3] * b[4]
            end
        end
        if levels then return levels end
    end
    return {}
end

-- height: the spot's own, else the one measured from the walk data (Data/SpotHeights.lua) for that map
local function Place(map, s, height)
    local a = map.w2p
    local px = math.floor((a[1] * s.x + a[2] * s.y + a[3]) * 10 + 0.5) / 10
    local py = math.floor((a[4] * s.x + a[5] * s.y + a[6]) * 10 + 0.5) / 10
    local levels = s.levels or (s.z and LevelsAt(map, px, py, s.z)) or {}
    return { npc = s.npc, x = px, y = py, z = s.z or height, levels = levels, src = s.src }
end

function Spots.Of(id, kind)
    local key = id .. ":" .. kind
    if cache[key] then return cache[key] end
    local map, list = ns.maps and ns.maps[id], {}
    if map and map.w2p then
        local learned, used = LearnedOf(id, kind), {}
        local heights = ns.spotHeights and ns.spotHeights[id] or {}
        for _, s in ipairs(ns.spots and ns.spots[id] or {}) do
            if s.kind == kind then
                local l = learned[s.npc]
                used[s.npc] = true
                local measured = type(s.src) == "string" and s.src:find("combat log", 1, true) ~= nil
                if l and not measured and (l[1] - s.x) ^ 2 + (l[2] - s.y) ^ 2 > OFF * OFF then s = AsSpot(s.npc, l) end
                list[#list + 1] = Place(map, s, heights[s.npc])
            end
        end
        local extra = {}
        for npc in pairs(learned) do
            if not used[npc] then extra[#extra + 1] = npc end
        end
        table.sort(extra)
        for _, npc in ipairs(extra) do list[#list + 1] = Place(map, AsSpot(npc, learned[npc])) end
        if kind == "boss" then  -- bosses only Blizzard's drawn floors pin (one who appears by transforming)
            for f, floor in ipairs(ns.Art.Floors(id) or {}) do
                for _, pin in ipairs(floor.pins or {}) do
                    local npc = pin[1]
                    local drawn = ns.Art.Floor(id, f) or floor
                    local wx, wy = ns.Art.WorldAt(id, f, pin[2] * drawn.w, pin[3] * drawn.h)
                    if not used[npc] and not learned[npc] and wx then
                        used[npc] = true
                        list[#list + 1] = Place(map, { npc = npc, x = wx, y = wy, src = "drawn" }, heights[npc])
                    end
                end
            end
        end
    end
    cache[key] = list
    return list
end

function Spots.Learn(id, kind, npc, wx, wy, wz)
    local store = Learned()
    store[id] = type(store[id]) == "table" and store[id] or {}
    store[id][kind] = type(store[id][kind]) == "table" and store[id][kind] or {}
    local l = store[id][kind][npc]
    if type(l) ~= "table" or not (l[1] and l[2] and l[4]) then
        store[id][kind][npc] = { wx, wy, wz, 1 }
    else
        local n = math.min(l[4] + 1, KEEP)
        l[1], l[2] = l[1] + (wx - l[1]) / n, l[2] + (wy - l[2]) / n
        l[3] = (l[3] and wz) and l[3] + (wz - l[3]) / n or wz or l[3]
        l[4] = n
    end
    Spots.Changed(id)
end

function Spots.Changed(id)
    local prefix = id .. ":"
    for key in pairs(cache) do
        if key:sub(1, #prefix) == prefix then cache[key] = nil end
    end
end
