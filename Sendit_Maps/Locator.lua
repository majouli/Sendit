--[[
  Locator: the player's position inside an instance, where the client gives none. The client tells the navigation
  distance to its super-tracked target; flight masters (taxi nodes, Data/Anchors.lua: the best ones for this
  instance first) have known world spots, so the Locator tracks them in turn and turns their distances into a
  position (Fix: a first solve, then a filter that takes every distance as it comes).
  A distance belongs to the flight master tracked now only once the client has switched: before the first position
  it must jump away from the one read before the switch (two flight masters lie far apart; a small change is
  noise - measured from how a distance wavers from frame to frame while standing) or STALE s pass; afterwards it must fit the predicted distance to the new flight master better than to
  the one before. A noisy distance is read over several frames before the next switch (DWELL: more the noisier). Walking, the
  filter also knows the walk's usual speed (Fix: a player runs at one speed, only the direction is open).
  Standing still for STILL_AFTER s the switches slow to one per STILL_SWITCH s (each switch redraws the quest tracker).
  Locator.Available() / Start(instanceMapID) / Stop() / IsRunning()
  Locator.Get() -> x, y (world), height, heading, age (s), speed, doubt (the position's standard deviation, yards)
    | nil (no confirmed position)
  Locator.OnReading(fn(anchor { id, x, y, z }, now)) a distance was taken from the flight master tracked now
]]
local _, ns = ...
local Locator = {}
ns.Locator = Locator

local atan2 = math.atan2 or math.atan
local PIN = Enum and Enum.SuperTrackingMapPinType and Enum.SuperTrackingMapPinType.TaxiNode or 2

local LIVE = 6            -- flight masters in turn; the rest stand by for ones that never answer
local SILENT = 1.5        -- seconds without a usable distance: that flight master is dropped
local JUMP = 3            -- yards (at least, else NOISES times the noise): a switch's distance differs this much
local NOISES = 4
local STALE = 0.6         -- seconds: a distance close to the one before the switch is believed after this
local SAME = 1.5          -- yards (at least, else SAME_NOISES times the noise): the old and new flight master's
local SAME_NOISES = 3     -- distances closer than this cannot be told apart
local SOLVE_SPAN = { walking = 2.5, standing = 6 }  -- seconds of distances the first solve takes
local SOLVE_MIN = 5       -- distances (from at least SOLVE_ANCHORS flight masters) for the first solve
local SOLVE_ANCHORS = 4
local SOLVE_RMS = 5       -- yards (at least, else SOLVE_NOISES times the noise): a first solve fitting worse is none
local SOLVE_NOISES = 3
local WAVER = 20          -- yards: a change from frame to frame up to this is the noise (more: a switch)
local WAVER_LEARN = 0.05
local CONFIRM = 3         -- distances the filter must take after the solve before the position is given out
local TRUST = { give = 4, take = 8 }  -- yards of doubt: below give the position is given out, above take no more
local LOST = 6            -- distances in a row the filter turns down: start over
local STILL_AFTER = 2      -- seconds standing still with a position: switch slowly
local STILL_SWITCH = 0.5
local WALK_HEADING = 1   -- yards/s: slower, the heading of the walk is kept
-- readings per switch: (noise / quiet)^2, at most most (walking: at most walking - the directions must turn over)
local DWELL = { quiet = 0.5, most = 6, walking = 3 }

local running, anchors, pool, current, previous
local switchedAt, beforeSwitch, lastRead, taken, readings
local first, filter, confirmed, rejects, accepted, lastTaken, heading
local moving, stoppedAt, prior, noise

local listeners = {}
function Locator.OnReading(fn) listeners[#listeners + 1] = fn end

local function Plain(v) return v ~= nil and not (issecretvalue and issecretvalue(v)) end

local function Debug(...) if ns.Debug then ns.Debug(...) end end

local function Anchor(id)
    local n = ns.anchors and ns.anchors.nodes[id]
    return n and { id = id, x = n[1], y = n[2], z = n[3] }
end

-- where the instance lies (world): the mean of its spots with a height, else its map's middle at its rooms' height
local function Prior(id)
    local sx, sy, sz, n = 0, 0, 0, 0
    for _, s in ipairs(ns.spots and ns.spots[id] or {}) do
        if s.z then sx, sy, sz, n = sx + s.x, sy + s.y, sz + s.z, n + 1 end
    end
    if n > 0 then return { x = sx / n, y = sy / n, z = sz / n } end
    local map = ns.maps and ns.maps[id]
    local a = map and map.w2p
    if not a then return { x = 0, y = 0, z = 0 } end
    local det = a[1] * a[5] - a[2] * a[4]
    local px, py = (map.w or 0) / 2 - a[3], (map.h or 0) / 2 - a[6]
    local z, zn = 0, 0
    for _, g in ipairs(map.groups or {}) do
        if g.z then z, zn = z + (g.z[1] + g.z[2]) / 2, zn + 1 end
    end
    return { x = (a[5] * px - a[2] * py) / det, y = (a[1] * py - a[4] * px) / det, z = zn > 0 and z / zn or 0 }
end

local function Track(index)
    previous, current = current, index
    beforeSwitch = lastRead
    switchedAt, taken, readings = GetTime(), false, 0
    if not pcall(C_SuperTrack.SetSuperTrackedMapPin, PIN, anchors[index].id) then anchors[index].silent = true end
end

local function Next()
    for step = 1, #anchors do
        local i = (current + step - 1) % #anchors + 1
        if not anchors[i].silent then return Track(i) end
    end
end

local function Drop(index)
    Debug("locator silent", anchors[index].id)
    local spare = table.remove(pool, 1)
    if spare then anchors[index] = spare else anchors[index].silent = true end
    Next()
end

local function Reset()
    first, filter, confirmed, rejects, accepted = {}, nil, false, 0, 0
end

local function Taken(anchor, now)
    taken, lastTaken, readings = true, now, readings + 1
    for _, fn in ipairs(listeners) do pcall(fn, anchor, now) end
end

local function FirstSolve(anchor, range, now)
    first[#first + 1] = { x = anchor.x, y = anchor.y, z = anchor.z, r = range, t = now, id = anchor.id }
    local span = moving and SOLVE_SPAN.walking or SOLVE_SPAN.standing
    while first[1] and now - first[1].t > span do table.remove(first, 1) end
    local seen, count = {}, 0
    for _, r in ipairs(first) do
        if not seen[r.id] then seen[r.id], count = true, count + 1 end
    end
    if #first < SOLVE_MIN or count < SOLVE_ANCHORS then return end
    local x, y, z, rms = ns.Fix.Solve(first, prior)
    if not x or rms > math.max(SOLVE_RMS, SOLVE_NOISES * noise) then return end
    filter = ns.Fix.Filter(x, y, z, now)
    if not moving then filter:Halt() end
    Debug("locator solved", math.floor(x), math.floor(y), math.floor(z), "rms", rms)
end

local function Use(anchor, range, now)
    if not filter then
        FirstSolve(anchor, range, now)
        Taken(anchor, now)
        return
    end
    local ok = filter:Update(anchor, range, now)
    if not ok then
        rejects = rejects + 1
        if rejects >= LOST then
            Debug("locator lost")
            Reset()
        end
        return
    end
    rejects, accepted = 0, accepted + 1
    if moving then filter:Pace(now) end
    local doubt = filter:Doubt()
    if accepted >= CONFIRM and doubt <= TRUST.give then confirmed = true elseif doubt > TRUST.take then confirmed = false end
    Taken(anchor, now)
end

local function Predicted(anchor, now)
    local x, y, z = filter:At(now)
    return math.sqrt((x - anchor.x) ^ 2 + (y - anchor.y) ^ 2 + (z - anchor.z) ^ 2)
end

-- the distance read now belongs to the flight master tracked now?
local function Belongs(d, now)
    local anchor = anchors[current]
    if filter and previous and anchors[previous] then
        local here, before = Predicted(anchor, now), Predicted(anchors[previous], now)
        if math.abs(here - before) >= math.max(SAME, SAME_NOISES * filter:Noise()) then
            return math.abs(d - here) < math.abs(d - before)
        end
    end
    local jump = math.max(JUMP, NOISES * (filter and filter:Noise() or noise))
    return not beforeSwitch or math.abs(d - beforeSwitch) > jump or now - switchedAt >= STALE
end

local function Idle(now)
    return confirmed and not moving and stoppedAt and now - stoppedAt >= STILL_AFTER
end

local function Tick()
    local now = GetTime()
    local anchor = anchors[current]
    if not anchor then return end
    local ok, d = pcall(C_Navigation.GetDistance)
    if not (ok and Plain(d) and d > 0) then
        if now - switchedAt >= SILENT and not taken then Drop(current) end
        lastRead = nil
        return
    end
    if lastRead and not moving and math.abs(d - lastRead) < WAVER then
        -- consecutive readings standing still: their difference has twice the noise's variance
        noise = math.sqrt(noise * noise + WAVER_LEARN * ((d - lastRead) ^ 2 / 2 - noise * noise))
    end
    if not taken then
        if Belongs(d, now) then Use(anchor, d, now) end
    elseif d ~= lastRead then
        Use(anchor, d, now)  -- the same flight master again: one more reading of it
    end
    lastRead = d
    if taken then
        local level = filter and filter:Noise() or noise
        local dwell = math.min(moving and DWELL.walking or DWELL.most, math.max(1, math.floor((level / DWELL.quiet) ^ 2)))
        if readings >= dwell and not (Idle(now) and now - switchedAt < STILL_SWITCH) then Next() end
    elseif now - switchedAt >= SILENT then
        Drop(current)
    end
end

local frame = CreateFrame("Frame")
frame:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_STARTED_MOVING" then
        moving, stoppedAt = true, nil
        if filter then filter:Walk() end
    elseif event == "PLAYER_STOPPED_MOVING" then
        moving, stoppedAt = false, GetTime()
        if filter then filter:Halt() end
    end
end)
frame:RegisterEvent("PLAYER_STARTED_MOVING")
frame:RegisterEvent("PLAYER_STOPPED_MOVING")

function Locator.Available()
    return C_SuperTrack ~= nil and C_SuperTrack.SetSuperTrackedMapPin ~= nil and C_Navigation ~= nil
        and C_Navigation.GetDistance ~= nil
end

function Locator.IsRunning() return running ~= nil end

function Locator.Start(id)
    if running == id then return end
    if running then Locator.Stop() end
    local list = ns.anchors and (ns.anchors.maps[id] or ns.anchors.fallback) or {}
    anchors, pool = {}, {}
    for _, nodeId in ipairs(list) do
        local a = Anchor(nodeId)
        if a then
            if #anchors < LIVE then anchors[#anchors + 1] = a else pool[#pool + 1] = a end
        end
    end
    if #anchors < 3 then return end
    local mine = {}
    for _, a in ipairs(anchors) do mine[a.id] = true end
    for _, a in ipairs(pool) do mine[a.id] = true end
    running, prior, noise = id, Prior(id), 0.5
    moving = IsPlayerMoving and IsPlayerMoving() or false
    stoppedAt = not moving and GetTime() or nil
    Reset()
    ns.Tracking.Hold(function(kind, pin) return kind == PIN and mine[pin] end)
    current, previous, lastRead = 0, nil, nil
    Next()
    frame:SetScript("OnUpdate", Tick)
    Debug("locator start", id, #anchors, "anchors")
end

function Locator.Stop()
    if not running then return end
    frame:SetScript("OnUpdate", nil)
    ns.Tracking.Release()
    Debug("locator stop", running)
    running, anchors, pool, filter, confirmed = nil, nil, nil, nil, false
end

function Locator.Get()
    if not (running and filter and confirmed) then return nil end
    local now = GetTime()
    local x, y, z, vx, vy = filter:At(now)
    local speed = math.sqrt(vx * vx + vy * vy)
    if speed >= WALK_HEADING then heading = atan2(vy, vx) end
    return x, y, z, heading, now - (lastTaken or now), speed, filter:Doubt()
end
