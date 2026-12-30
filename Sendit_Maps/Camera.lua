--[[
  Camera: the direction the arrow shows inside an instance, where the client gives no facing - where the camera
  looks. The camera turns only while the player steers (a mouse button held, mouselook, the turn keys): then the
  arrow follows the Locator's shown look (eased, every frame), a key turn at the client's turn rate. Without steering
  the look is held - the markers' guess of it wanders (most markers sit on the screen's edge) while the camera cannot
  have turned; only when the guesses of the last DRIFT_SPAN s agree (spread under SPREAD) on a look over DRIFT off is
  the held look drawn towards it at DRIFT_RATE.
  Camera.Yaw() -> radians | nil
]]
local _, ns = ...
local Camera = {}
ns.Camera = Camera

local DRIFT, SPREAD = math.rad(20), math.rad(25)
local DRIFT_SPAN, DRIFT_RATE, SETTLE, KEEP = 2, math.rad(30), 0.4, 40
local PI2 = 2 * math.pi
local Call = Sendit.Safe.Call

local held, lastTime, releasedAt
local seen = {}  -- { t, yaw } guesses while held

local function Wrap(a) return (a + math.pi) % PI2 - math.pi end

local function Steering()
    return Call(IsMouselooking) == true or Call(IsMouseButtonDown, "LeftButton") == true
        or Call(IsMouseButtonDown, "RightButton") == true
end

-- the guesses' circular mean and spread over the last DRIFT_SPAN s | nil (too few)
local function Agreed(now)
    local sx, sy, n = 0, 0, 0
    for i = #seen, 1, -1 do
        local g = seen[i]
        if now - g[1] > DRIFT_SPAN then break end
        sx, sy, n = sx + math.cos(g[2]), sy + math.sin(g[2]), n + 1
    end
    if n < 4 then return nil end
    local r = math.sqrt(sx * sx + sy * sy) / n
    local spread = math.sqrt(math.max(0, -2 * math.log(math.max(r, 1e-6))))
    return math.atan2(sy, sx), spread
end

function Camera.Yaw()
    local live = select(8, ns.Locator.Shown())
    if not live then Camera.Reset() return nil end
    local now = GetTime()
    local dt = lastTime and math.min(0.5, now - lastTime) or 0
    lastTime = now
    if Steering() then
        held, releasedAt = live, now
        wipe(seen)
        return live
    end
    local turning = ns.Motion.Turning()
    if turning ~= 0 and held then
        held = Wrap(held + turning * ns.Motion.TURN_RATE * dt)
        releasedAt = now
        wipe(seen)
        return held
    end
    if not held then held = live return live end
    if live and now - (releasedAt or 0) > SETTLE then
        seen[#seen + 1] = { now, live }
        if #seen > KEEP then table.remove(seen, 1) end
        local mean, spread = Agreed(now)
        if mean and spread < SPREAD then
            local d = Wrap(mean - held)
            if math.abs(d) > DRIFT then
                local step = math.min(math.abs(d), DRIFT_RATE * dt)
                held = Wrap(held + (d > 0 and step or -step))
            end
        end
    end
    return held
end

function Camera.Reset() held, lastTime, releasedAt = nil, nil, nil; wipe(seen) end  -- the Locator stopped
