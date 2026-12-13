--[[
  Sightings: the flight masters (Data/Anchors.lua nodes) seen on screen. While someone wants them it makes them the
  navigation target in turn and reads where the client draws the marker HOLD frames after each switch (the marker
  follows a switch in 1-2 frames): one reading per switch, every marker counts - on screen or held at an edge
  (Sight.Mark knows where the client puts it).
  The ring: the RING nodes nearest to the centre beyond AWAY yards, at least one in each of SECTORS directions; ordered round the
  circle and stepped by a stride coprime to its size near STRIDE of it, so readings in a row look far apart; the next
  is the one read longest ago. Recenter(x, y) builds it again around a new spot (the Locator, when the player moved
  far). Only our own marker is read: a switch the client does not take is skipped (REFUSALS of them drop that flight
  master), while another target (a quest) outranks ours the readings wait. The player's own tracking is kept aside
  meanwhile and given back (Tracking).
  Sightings.Want(who, place, center?) place = instance map ID | "world" | nil (let go); an instance wins over
    "world"; center { x, y } (default: the instance's middle, the player's position in the open world)
  Sightings.On(fn(reading))  reading = { node, anchor = { x, y, z }, x, y (marker centre, frame units, bottom left),
    view = { w, h, m } (screen and the edge row in the same units: m learned from held markers, MARKER at first), clamped, state, valid, time, frames }
  Sightings.Nodes() -> the ring now | nil;  Sightings.Place() -> what it runs for | nil
  Sightings.Recenter(x, y);  Sightings.Hold(on) stop switching while someone else sets the navigation target.
  While the world map is open nothing is switched (each switch makes the map redraw its pins; the marker shows there).
]]
local _, ns = ...
local Sightings = {}
ns.Sightings = Sightings

local HOLD = 2                -- frames from a switch to its reading; 1 once the marker proved to follow in one frame
local PROVE = { agree = 8, ratio = 4 }  -- one-frame spots that equal the two-frame spot (vs. still the old one)
local RING, SECTORS = 20, 16
local AWAY = 900              -- yards: nearer flight masters move on screen with every step (kept only to fill the ring)
local STRIDE = 0.45
local MARKER = 12.5           -- units from the screen's edge to a held marker's centre (measured, every session)
local LEARN = 20              -- held markers at one distance from the edge that make it the edge row
local PIN = Enum and Enum.SuperTrackingMapPinType and Enum.SuperTrackingMapPinType.TaxiNode or 2
local MAP_PIN = Enum and Enum.SuperTrackingType and Enum.SuperTrackingType.MapPin
local REFUSALS = 3            -- switches the client did not take: that flight master leaves the ring
local OUTRANKED = 1           -- seconds to wait while another target (a quest) shows instead of ours
local atan2 = math.atan2 or math.atan

local wants, listeners = {}, {}
local held = false
local place, ring, current, switchedAt, frames
local hold, first, lastSpot, agree, differ = HOLD, nil, nil, 0, 0
local proven = false          -- the marker followed in one frame: kept for the next start
local refused = {}            -- [node id] = switches the client did not take
local builtX, builtY, waitUntil
local edge, edgeSeen = MARKER, {}  -- the edge row: where the client holds markers (not the frame's half width)

local function Call(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, a, b, c = pcall(fn, ...)
    if ok then return a, b, c end
end

local function Plain(v) return type(v) == "number" and not (issecretvalue and issecretvalue(v)) end

local function Coprime(a, b)
    while b ~= 0 do a, b = b, a % b end
    return a == 1
end

local function Build(x, y)
    builtX, builtY = x, y
    local list = {}
    for id, n in pairs(ns.anchors and ns.anchors.nodes or {}) do
        if (refused[id] or 0) < REFUSALS then
            list[#list + 1] = { id = id, range = (n[1] - x) ^ 2 + (n[2] - y) ^ 2, bearing = atan2(n[2] - y, n[1] - x) }
        end
    end
    table.sort(list, function(a, b) if a.range ~= b.range then return a.range < b.range end return a.id < b.id end)
    local far, near = {}, {}
    for _, n in ipairs(list) do
        if n.range >= AWAY * AWAY then far[#far + 1] = n else near[#near + 1] = n end
    end
    local chosen, taken, sectors = {}, {}, {}
    for _, n in ipairs(far) do
        local sector = math.floor((n.bearing + math.pi) / (2 * math.pi) * SECTORS) % SECTORS
        if not sectors[sector] then sectors[sector], taken[n] = true, true; chosen[#chosen + 1] = n end
    end
    for _, group in ipairs({ far, near }) do
        for _, n in ipairs(group) do
            if #chosen >= RING then break end
            if not taken[n] then taken[n] = true; chosen[#chosen + 1] = n end
        end
    end
    table.sort(chosen, function(a, b) return a.bearing < b.bearing end)
    local stride = math.max(1, math.floor(#chosen * STRIDE + 0.5))
    while #chosen > 1 and not Coprime(stride, #chosen) do stride = stride + 1 end
    ring = {}
    for i = 1, #chosen do ring[i] = { id = chosen[(i * stride) % #chosen + 1].id, read = 0 } end
end

local function Track(index)
    current, switchedAt = index, frames
    pcall(C_SuperTrack.SetSuperTrackedMapPin, PIN, ring[index].id)
end

local function Next()
    local best
    for i, n in ipairs(ring) do
        if i ~= current and (not best or n.read < ring[best].read) then best = i end
    end
    if best then Track(best) end
end

-- the marker now, in its frame's units, with the screen in the same units
local function Read(now)
    local nav = C_Navigation
    local frame = Call(nav.GetFrame)
    if not (frame and current) then return nil end
    local x, y = Call(frame.GetCenter, frame)
    if not (Plain(x) and Plain(y)) then return nil end
    local world, fs = WorldFrame, Call(frame["GetEffectiveScale"], frame)
    local ws = world and Call(world.GetEffectiveScale, world)
    if not (Plain(fs) and Plain(ws) and fs > 0) then return nil end
    local scale = ws / fs
    local w, h = Call(world.GetWidth, world), Call(world.GetHeight, world)
    if not (Plain(w) and Plain(h)) then return nil end
    w, h = w * scale, h * scale
    local clamped = Call(nav.WasClampedToScreen)
    if clamped == true then  -- a held marker sits the edge row away from the nearest edge
        local near = x < w - x and x or w - x
        if y < near then near = y end
        if h - y < near then near = h - y end
        local d = math.floor(near * 10 + 0.5) / 10
        local n = d < 4 * MARKER and (edgeSeen[d] or 0) + 1 or 0
        if n > 0 then edgeSeen[d] = n end
        if n >= LEARN and n > (edgeSeen[edge] or 0) then edge = d end
    end
    local node = ring[current]
    local n = ns.anchors.nodes[node.id]
    node.read = now
    return { node = node.id, anchor = { x = n[1], y = n[2], z = n[3] }, x = x, y = y,
        view = { w = w, h = h, m = edge },
        clamped = clamped, state = Call(nav.GetTargetState), valid = Call(nav.HasValidScreenPosition),
        time = now, frames = frames - switchedAt }
end

-- does the marker follow a switch in one frame? Its spot one frame after against two frames after and the one
-- before the switch: the same as two frames after counts for, still the old one against
local function Prove(x)
    if not (first and lastSpot) or math.abs(x - lastSpot) < 5 then return end
    if math.abs(first - x) < 0.25 * math.abs(x - lastSpot) then agree = agree + 1
    elseif math.abs(first - lastSpot) < 0.25 * math.abs(x - lastSpot) then differ = differ + 1 end
    if agree >= PROVE.agree and agree >= PROVE.ratio * differ then hold, proven = 1, true end
end

-- the marker shows our flight master: the client took the switch and nothing ranks above it.
-- -> ours, outranked (another target shows instead)
local function Ours(id)
    local get = C_SuperTrack.GetSuperTrackedMapPin
    if type(get) ~= "function" then return true end
    local kind, pin = Call(get)
    if kind ~= PIN or pin ~= id then return false, false end
    local top = MAP_PIN and Call(C_SuperTrack.GetHighestPrioritySuperTrackingType)
    if MAP_PIN and Plain(top) and top ~= MAP_PIN then return false, true end
    return true
end

local driver = CreateFrame("Frame")
local Stop
local function Tick()
    frames = frames + 1
    if held or not ring then return end
    -- the world map open: no switching (header)
    local map = _G["WorldMapFrame"]
    if map and Call(map.IsShown, map) == true then return end
    if waitUntil then
        if GetTime() < waitUntil then return end
        waitUntil = nil
        Next()
        return
    end
    local age = frames - switchedAt
    if age < hold then
        if hold == 2 and age == 1 then
            local frame = Call(C_Navigation.GetFrame)
            first = frame and Plain((Call(frame.GetCenter, frame))) and (Call(frame.GetCenter, frame)) or nil
        end
        return
    end
    local id = ring[current] and ring[current].id
    local ours, outranked = Ours(id)
    if not ours then  -- no reading of another target's marker
        if outranked then waitUntil = GetTime() + OUTRANKED return end
        refused[id] = (refused[id] or 0) + 1
        if refused[id] >= REFUSALS then Build(builtX, builtY); current = nil end
        if ring and #ring > 0 then Next() else Stop() end
        return
    end
    local reading = Read(GetTime())
    if reading and hold == 2 then Prove(reading.x) end
    if reading then lastSpot = reading.x end
    if reading then for _, fn in ipairs(listeners) do pcall(fn, reading) end end
    if ring then Next() end
end

function Stop()
    if not place then return end
    driver:SetScript("OnUpdate", nil)
    ns.Tracking.Release()
    place, ring, current = nil, nil, nil
end

local function Start(want, center)
    if not (C_SuperTrack and C_SuperTrack.SetSuperTrackedMapPin and C_Navigation and C_Navigation.GetFrame) then return end
    local x, y
    if center then x, y = center.x, center.y
    elseif want == "world" then x, y = Call(UnitPosition, "player")
    else local c = ns.Locator.Center(want); x, y = c.x, c.y end
    if not (Plain(x) and Plain(y)) then return end
    Build(x, y)
    if #ring == 0 then ring = nil return end
    place, frames, hold, first, lastSpot, agree, differ, waitUntil = want, 0, proven and 1 or HOLD, nil, nil, 0, 0, nil
    ns.Tracking.Hold(function(kind, pin) return kind == PIN and ns.anchors.nodes[pin] ~= nil end)
    Track(1)
    driver:SetScript("OnUpdate", Tick)
end

function Sightings.Want(who, where, center)
    wants[who] = where and { place = where, center = center } or nil
    local want, at
    for _, w in pairs(wants) do
        if w.place ~= "world" then want, at = w.place, w.center elseif not want then want, at = w.place, w.center end
    end
    if want == place then return end
    Stop()
    if want then Start(want, at) end
end

function Sightings.Recenter(x, y)
    if place and Plain(x) and Plain(y) then Build(x, y); current = nil; Next() end
end

function Sightings.On(fn) listeners[#listeners + 1] = fn end
function Sightings.Nodes()
    if not ring then return nil end
    local out = {}
    for i, n in ipairs(ring) do out[i] = n.id end
    return out
end
function Sightings.Place() return place end
function Sightings.Hold(on) held = on == true end
