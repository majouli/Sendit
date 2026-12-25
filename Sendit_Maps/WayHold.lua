--[[
  WayHold: the way shown does not flicker with the located spot. A way that grows by more than GROW yards while the
  player's spot moved less than NEAR yards from where the way shown starts (a fix jumping across a wall) is held back
  until it stayed for HOLD seconds; a way no longer than that, a real walk or a new goal (Reset) takes at once.
  WayHold.New() -> hold;  hold:Take(now, moved, shown, new) -> true: show the new way | false: keep the one shown and
  ask again after WayHold.HOLD seconds (moved: yards from the way shown's start, nil when unknown; shown, new: yards);
  hold:Reset()
]]
local _, ns = ...
local WayHold = {}
ns.WayHold = WayHold

local GROW = 30      -- yards a way may grow at once without a walk to explain it
local NEAR = 12      -- yards the spot moves at most for the growth to count as a jump
WayHold.HOLD = 2     -- seconds a grown way must stay before it shows

local Hold = {}
Hold.__index = Hold

function WayHold.New() return setmetatable({}, Hold) end

function Hold:Reset() self.since = nil end

function Hold:Take(now, moved, shown, new)
    if new - shown <= GROW or not moved or moved >= NEAR then
        self.since = nil
        return true
    end
    self.since = self.since or now
    if now - self.since >= WayHold.HOLD then
        self.since = nil
        return true
    end
    return false
end
