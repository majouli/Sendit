--[[
  Fix: the position maths of the Locator, no client calls.
  Fix.Solve(readings, prior) -> x, y, z, rms | nil  the point whose distances to the anchors best match the readings
    ({ { x, y, z (anchor), r (range) }, ... }); the height is held near prior.z (anchors lie almost in one plane, so
    ranges barely tell the height). Gauss-Newton from the prior and a ring of starts around it, the best fit wins.
  Fix.Filter(x, y, z, now) -> filter  a Kalman filter over position and walking velocity:
    filter:Predict(now);  filter:Update(anchor, range, now) -> accepted, innovation (yards);  filter:Halt() (the
    player stopped: no velocity);  filter:Walk() (moving again);  filter:At(now) -> x, y, z, vx, vy;
    filter:Pace(now) the player walks at the usual speed (a soft measurement of the speed, RUN +- RUN_SD);
    filter:Noise() -> the ranges' noise (yards) as measured so far;  filter:Doubt() -> the position's standard
    deviation on the ground (yards)
    A range further than GATE standard deviations from the prediction is turned down. The ranges' noise is learned
    from how far they miss the prediction (NOISE_LEARN of each miss, between NOISE_MIN and NOISE_MAX).
]]
local _, ns = ...
local Fix = {}
ns.Fix = Fix

local HEIGHT_SD = 40     -- yards: how far the height may stray from the prior's in a solve
local STARTS = 8         -- starts on a ring around the prior (besides the prior itself)
local RING = 150         -- yards: the ring's radius
local ITERATIONS = 20
local RANGE_SD = 0.6     -- yards: a range reading's noise to start with (rounding and timing)
local NOISE_MIN, NOISE_MAX = 0.2, 6
local NOISE_LEARN = 0.05
-- yards/s^2: how hard a walk may change (turns): ACCEL.k / the ranges' noise, between ACCEL.min and ACCEL.max -
-- clean ranges follow every turn, noisy ones are smoothed harder (measured on the locator bench)
local ACCEL = { k = 12, min = 6, max = 25 }
local CLIMB = 2          -- yards/s: how fast the height drifts unseen (stairs, ramps)
local GATE = 4           -- standard deviations: a range beyond this is not believed
local START_SD = 3       -- yards: a fresh filter's position doubt
local RUN, RUN_SD = 7, 1.5  -- yards/s: a running player's speed (assumption: run speed; buffs and slows vary it)
local DIRECTION = 0.3
local SPEED_SD = 7       -- yards/s: a fresh filter's velocity doubt (run speed)

-- 3x3 solve by Cramer's rule; nil when singular
local function Solve3(a, b)
    local det = a[1][1] * (a[2][2] * a[3][3] - a[2][3] * a[3][2]) - a[1][2] * (a[2][1] * a[3][3] - a[2][3] * a[3][1])
        + a[1][3] * (a[2][1] * a[3][2] - a[2][2] * a[3][1])
    if math.abs(det) < 1e-9 then return nil end
    local function Col(c)
        local m = { { a[1][1], a[1][2], a[1][3] }, { a[2][1], a[2][2], a[2][3] }, { a[3][1], a[3][2], a[3][3] } }
        for r = 1, 3 do m[r][c] = b[r] end
        return m[1][1] * (m[2][2] * m[3][3] - m[2][3] * m[3][2]) - m[1][2] * (m[2][1] * m[3][3] - m[2][3] * m[3][1])
            + m[1][3] * (m[2][1] * m[3][2] - m[2][2] * m[3][1])
    end
    return Col(1) / det, Col(2) / det, Col(3) / det
end

local function Refine(readings, prior, x, y, z)
    local wz = (RANGE_SD / HEIGHT_SD) ^ 2
    for _ = 1, ITERATIONS do
        local a = { { 0, 0, 0 }, { 0, 0, 0 }, { 0, 0, wz } }
        local b = { 0, 0, wz * (prior.z - z) }
        for _, r in ipairs(readings) do
            local dx, dy, dz = x - r.x, y - r.y, z - r.z
            local d = math.sqrt(dx * dx + dy * dy + dz * dz)
            if d < 1e-6 then d = 1e-6 end
            local j = { dx / d, dy / d, dz / d }
            local e = r.r - d
            for i = 1, 3 do
                b[i] = b[i] + j[i] * e
                for k = 1, 3 do a[i][k] = a[i][k] + j[i] * j[k] end
            end
        end
        local sx, sy, sz = Solve3(a, b)
        if not sx then return nil end
        x, y, z = x + sx, y + sy, z + sz
        if sx * sx + sy * sy + sz * sz < 1e-4 then break end
    end
    local sum = 0
    for _, r in ipairs(readings) do
        local d = math.sqrt((x - r.x) ^ 2 + (y - r.y) ^ 2 + (z - r.z) ^ 2)
        sum = sum + (r.r - d) ^ 2
    end
    return x, y, z, math.sqrt(sum / #readings)
end

function Fix.Solve(readings, prior)
    if #readings < 3 then return nil end
    local bx, by, bz, best
    for i = 0, STARTS do
        local angle = i * 2 * math.pi / STARTS
        local r = i == 0 and 0 or RING
        local x, y, z, rms = Refine(readings, prior, prior.x + r * math.cos(angle), prior.y + r * math.sin(angle), prior.z)
        if x and (not best or rms < best) then bx, by, bz, best = x, y, z, rms end
    end
    return bx, by, bz, best
end

-- the filter: state s = { x, y, z, vx, vy }, covariance p (5x5)
local Filter = {}
local VELOCITY = { { 1, 4 }, { 2, 5 } }  -- the state's position and velocity pairs (x, vx), (y, vy)
Filter.__index = Filter

function Fix.Filter(x, y, z, now)
    local p = {}
    for i = 1, 5 do
        p[i] = { 0, 0, 0, 0, 0 }
    end
    p[1][1], p[2][2], p[3][3] = START_SD ^ 2, START_SD ^ 2, (START_SD * 3) ^ 2
    p[4][4], p[5][5] = SPEED_SD ^ 2, SPEED_SD ^ 2
    return setmetatable({ s = { x, y, z, 0, 0 }, p = p, t = now, halted = false, r2 = RANGE_SD * RANGE_SD }, Filter)
end

function Filter:Predict(now)
    local dt = now - self.t
    if dt <= 0 then return end
    self.t = now
    local s, p = self.s, self.p
    if not self.halted then
        s[1], s[2] = s[1] + s[4] * dt, s[2] + s[5] * dt
        -- P = F P F' with F = identity plus dt on (x, vx) and (y, vy)
        for _, pair in ipairs(VELOCITY) do
            local i, v = pair[1], pair[2]
            for k = 1, 5 do p[i][k] = p[i][k] + dt * p[v][k] end
            for k = 1, 5 do p[k][i] = p[k][i] + dt * p[k][v] end
        end
        local accel = math.min(ACCEL.max, math.max(ACCEL.min, ACCEL.k / math.sqrt(self.r2)))
        local q = accel * accel
        for _, pair in ipairs(VELOCITY) do
            local i, v = pair[1], pair[2]
            p[i][i] = p[i][i] + q * dt ^ 4 / 4
            p[i][v] = p[i][v] + q * dt ^ 3 / 2
            p[v][i] = p[v][i] + q * dt ^ 3 / 2
            p[v][v] = p[v][v] + q * dt ^ 2
        end
    end
    p[3][3] = p[3][3] + CLIMB * CLIMB * dt
end

function Filter:Update(anchor, range, now)
    self:Predict(now)
    local s, p = self.s, self.p
    local dx, dy, dz = s[1] - anchor.x, s[2] - anchor.y, s[3] - anchor.z
    local d = math.sqrt(dx * dx + dy * dy + dz * dz)
    if d < 1e-6 then return false, range end
    local h = { dx / d, dy / d, dz / d, 0, 0 }
    local ph = {}
    for i = 1, 5 do
        local v = 0
        for k = 1, 5 do v = v + p[i][k] * h[k] end
        ph[i] = v
    end
    local own = 0
    for i = 1, 5 do own = own + h[i] * ph[i] end
    local spread = self.r2 + own
    local innovation = range - d
    -- the noise: what the miss shows beyond the position's own doubt (a turned-down miss counts only up to the gate)
    local miss = math.min(innovation * innovation, GATE * GATE * spread)
    self.r2 = math.min(NOISE_MAX ^ 2, math.max(NOISE_MIN ^ 2, self.r2 + NOISE_LEARN * (miss - own - self.r2)))
    if innovation * innovation > GATE * GATE * spread then return false, innovation end
    for i = 1, 5 do s[i] = s[i] + ph[i] / spread * innovation end
    for i = 1, 5 do
        for k = 1, 5 do p[i][k] = p[i][k] - ph[i] * ph[k] / spread end
    end
    if self.halted then s[4], s[5] = 0, 0 end
    return true, innovation
end

-- a measurement of the speed sqrt(vx^2 + vy^2) = RUN; nothing while the velocity's doubt exceeds DIRECTION of
-- its size (the direction is not known yet: the speed would be pushed along a wrong one)
function Filter:Pace(now)
    if self.halted then return end
    self:Predict(now)
    local s, p = self.s, self.p
    local speed = math.sqrt(s[4] * s[4] + s[5] * s[5])
    if speed < 1 or math.sqrt(p[4][4] + p[5][5]) > DIRECTION * speed then return end
    local h = { 0, 0, 0, s[4] / speed, s[5] / speed }
    local ph = {}
    for i = 1, 5 do ph[i] = p[i][4] * h[4] + p[i][5] * h[5] end
    local spread = RUN_SD * RUN_SD + h[4] * ph[4] + h[5] * ph[5]
    local innovation = RUN - speed
    for i = 1, 5 do s[i] = s[i] + ph[i] / spread * innovation end
    for i = 1, 5 do
        for k = 1, 5 do p[i][k] = p[i][k] - ph[i] * ph[k] / spread end
    end
end

function Filter:Noise() return math.sqrt(self.r2) end

function Filter:Doubt() return math.sqrt(math.max(0, self.p[1][1] + self.p[2][2])) end

function Filter:Halt()
    local s, p = self.s, self.p
    self.halted = true
    s[4], s[5] = 0, 0
    for k = 1, 5 do
        p[4][k], p[k][4], p[5][k], p[k][5] = 0, 0, 0, 0
    end
end

function Filter:Walk()
    if not self.halted then return end
    self.halted = false
    self.p[4][4], self.p[5][5] = SPEED_SD ^ 2, SPEED_SD ^ 2
end

function Filter:At(now)
    local s = self.s
    local dt = self.halted and 0 or math.max(0, now - self.t)
    return s[1] + s[4] * dt, s[2] + s[5] * dt, s[3], s[4], s[5]
end
