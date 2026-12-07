--[[
  Ease: what the arrow shows of the Locator's position - the player's own walk and steering pass at once, a fit's
  correction fades in over EASE s (the look's over EASE_TURN); a correction bigger than FAR yards waits HOLD s first
  (a stray fit the next one undoes never shows), one bigger than OFF is shown at once.
  Ease.New() -> ease;  ease:Show(now, x, y, z, yaw, walkedX, walkedY, steered) -> x, y, z, yaw
    walkedX/Y: the walk's total so far (yards), steered: the steering's total turn (radians); ease:Reset()
]]
local _, ns = ...
local Ease = {}
ns.Ease = Ease

local EASE, EASE_TURN = 0.5, 0.05     -- measured: 0.15 -> 0.5 took the walking jumps' p99 from 78 to 43 yd/s for 0.5 yd of error
local FAR, HOLD, OFF = 2, 0.3, 20
local GAP = 0.5          -- seconds between calls after which it starts afresh

local Set = {}
Set.__index = Set

local function Wrap(a) return (a + math.pi) % (2 * math.pi) - math.pi end

function Ease.New() return setmetatable({}, Set) end

function Set:Reset() self.at = nil end

function Set:Show(now, x, y, z, yaw, walkedX, walkedY, steered)
    local e = self
    if e.at and now - e.at <= GAP then
        local dt = now - e.at
        if now >= e.hold then
            local left = math.exp(-dt / EASE)
            e.x, e.y, e.z = e.x * left, e.y * left, e.z * left
        end
        -- the change since the last call that the walk does not explain: a correction
        local dx, dy = x - e.wasX - (walkedX - e.walkedX), y - e.wasY - (walkedY - e.walkedY)
        e.x, e.y, e.z = e.x + dx, e.y + dy, e.z + (z - e.wasZ)
        e.turn = Wrap(e.turn * math.exp(-dt / EASE_TURN) + Wrap(yaw - e.wasYaw - (steered - e.steered)))
        if e.x * e.x + e.y * e.y > OFF * OFF then
            e.x, e.y, e.z, e.turn, e.hold = 0, 0, 0, 0, 0
        elseif dx * dx + dy * dy > FAR * FAR and now >= e.free then
            e.hold, e.free = now + HOLD, now + 2 * HOLD
        end
    else
        e.x, e.y, e.z, e.turn, e.hold, e.free = 0, 0, 0, 0, 0, 0
    end
    e.at, e.wasX, e.wasY, e.wasZ, e.wasYaw, e.steered, e.walkedX, e.walkedY = now, x, y, z, yaw, steered, walkedX, walkedY
    return x - e.x, y - e.y, z - e.z, Wrap(yaw - e.turn)
end
