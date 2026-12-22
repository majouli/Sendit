--[[
  RunWing: walking into another wing of an instance switches the run picked to the same kind of run of that wing
  (else its first), openly - the run panel says so for a moment. Only a walk into another wing switches: a run picked
  for a wing the player is not in yet (the way there leads through another) stays until they walk elsewhere. A run kept
  from before the visit (a reload, a pick made outside) is no pick of this visit: at the visit's first look it switches
  at once when it is another wing's. The wing is the one of the boss nearest the player,
  height weighed (wings lie above each other); a switch waits until the player stood in the new wing for STEADY
  looks in a row, so a border does not flip it.
  RunWing.WingHere(id) -> the wing (the dungeons service's boss id) the player stands in | nil
  RunWing.Switched(id) -> the wing's name while the note shows | nil;  RunWing.Look() (each EVERY s on a fix; tests)
  RunWing.Visit(id | nil) the tracker started (a visit, also after a reload) or stopped (tests)
]]
local _, ns = ...
local RunWing = {}
ns.RunWing = RunWing

local Z = 3        -- a yard of height weighs this much in "nearest boss"
local EVERY = 2    -- s between two looks
local STEADY = 3   -- looks in a row in the new wing before the run switches
local NOTE = 8     -- s the run panel shows the switch

local seen, count, note = nil, 0, nil  -- the other wing seen, how often in a row; { id, name, at }
local base  -- the wing the player stood in at the pick (or the last switch): leaving it is a walk elsewhere
local fresh  -- a new visit with no pick made in it yet: the first look switches a run of another wing at once

function RunWing.WingHere(id)
    local x, y, z = ns.Locator.Get()
    local svc = Sendit.Service("dungeons")
    if not (x and svc and svc.Boss) then return nil end
    local best, bestD
    for _, b in ipairs(ns.spots and ns.spots[id] or {}) do  -- world spots (Data/Spots.lua)
        if b.kind == "boss" and b.z then
            local d = (b.x - x) ^ 2 + (b.y - y) ^ 2 + ((b.z - (z or b.z)) * Z) ^ 2
            local info = svc.Boss(b.npc)
            if info and info.id and (not bestD or d < bestD) then best, bestD = info.id, d end
        end
    end
    return best
end

-- the run of a wing to switch to: the same kind as the one picked, else the wing's first
local function RunOf(id, wing, like)
    local other
    for _, r in ipairs(ns.Tours.Of(id) or {}) do
        if r.wing == wing and (not other or (r.key == like.key and other.key ~= like.key)) then other = r end
    end
    return other
end

local function Switch(id, wing, t)
    seen, count = nil, 0
    local other = RunOf(id, wing, t)
    if not other then return end
    note = { id = id, name = ns.TourBar.Wing(id, other) or ns.TourBar.Name(id, other), at = GetTime() }
    ns.TourBar.Pick(id, other)
    base = wing
    C_Timer.After(NOTE, function() if note and GetTime() - note.at >= NOTE then note = nil; ns.TourBar.Refresh(id) end end)
end

function RunWing.Look()
    local id = ns.Catalog.Here()
    local t = id and ns.TourBar.Picked(id)
    local wing = t and t.wing and RunWing.WingHere(id)
    if fresh and wing then
        fresh = false
        if wing ~= t.wing then return Switch(id, wing, t) end
    end
    if base == nil then base = wing end
    if not wing or wing == t.wing or wing == base then seen, count = nil, 0 return end
    if wing ~= seen then seen, count = wing, 0 end
    count = count + 1
    if count < STEADY then return end
    Switch(id, wing, t)
end

function RunWing.Switched(id)
    if note and note.id == id and GetTime() - note.at < NOTE then return note.name end
end

-- a pick (the player's or ours) or a new visit: the wing stood in now is the base
ns.TourBar.OnPick(function() base, seen, count, fresh = nil, nil, 0, false end)
function RunWing.Visit(id) base, seen, count, fresh = nil, nil, 0, id ~= nil end
ns.Tracker.OnRun(RunWing.Visit)

local last = 0
ns.Locator.OnFix(function()
    local now = GetTime()
    if now - last < EVERY then return end
    last = now
    RunWing.Look()
end)
