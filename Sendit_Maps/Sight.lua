--[[
  Sight: where the client draws the navigation marker of a world point, and the camera that explains a set of such
  markers - the maths of the Locator, no client calls.
  A view: screen width/height and the marker's half size in the marker frame's units, the focal length from the
  client's cameraFov (the vertical half view is FOV_SHARE of it: 27 degrees at 90, measured).
  Camera: position c, yaw psi (counter-clockwise from world +x), pitch phi (down positive);
    ahead = (cos psi cos phi, sin psi cos phi, -sin phi), right = (sin psi, -cos psi, 0), up = right x ahead.
  The marker (its angles fitted to open-world readings with the client's own position, the camera on the plain zoom
  behind it: tools-local/lab/edgefit/refit.lua, median 1.2 px):
    on screen: the projection;  above or below: slid along the line to the screen's middle onto the edge row;
    beyond a side: clamped to the side column;  turned away more than F = half the view across + FRONT: pulled to
    the side edge over PULL while its height goes from where it would show at F down to the bottom as the angle
    goes on to B = BACK - half the view across;  behind more than B - BLEND: along the bottom towards the middle.
  Sight.View(width, height, halfMarker, fov) -> view
  Sight.Mark(view, c, psi, phi, p) -> x, y (marker centre, origin bottom left)
  Sight.Fit(view, readings, q, opts) -> q, rms (pixels), told, doubt (ground yards)
    readings = { { [1..3] target x, y, z, sx, sy (marker seen), dt (s from the fit's moment), dx, dy (where the
    player stood then against now), weight } }; q = { x, y, z, yaw, pitch [, yawRate, pitchRate] } (5 or 7
    unknowns); opts = { prior = { x, y, z, flat, tall } (yards), rounds, boom (yards) }.
    With opts.boom q[1..3] is the player's head and the camera hangs behind it on the boom along each reading's look
    (a camera swinging round the head). Levenberg-Marquardt, forward differences.
  Sight.Spot(view, q, reading, opts) -> x, y  where the reading's marker shows for q
]]
local _, ns = ...
local Sight = {}
ns.Sight = Sight

local FOV_SHARE = 0.3                 -- tan(half vertical view) = tan(0.3 * cameraFov): 27 degrees at 90 (measured)
local FRONT = math.rad(-4.5)          -- fitted on 307 open-world windows with the true position (median 1.2 px)
local PULL = math.rad(20.5)
local BACK = math.rad(154.4)
local BLEND = math.rad(5.1)
local TOLD = 20                       -- pixels: a reading explained
local STEP = { 0.5, 0.5, 0.5, 0.0005, 0.0005, 0.001, 0.001 }
local atan2 = math.atan2 or math.atan
local abs, cos, sin, sqrt, min, max = math.abs, math.cos, math.sin, math.sqrt, math.min, math.max

function Sight.View(width, height, halfMarker, fov)
    local tanV = math.tan(FOV_SHARE * math.rad(fov or 90))
    local half = atan2(tanV * width / height, 1)
    return { w = width, h = height, m = halfMarker, f = (height / 2) / tanV, tanV = tanV,
        front = half + FRONT, back = BACK - half }
end

-- the marker for a camera at cx, cy, cz looking with cos/sin of yaw and pitch at a point (numbers only: the fits
-- call it for every reading in every step)
local function MarkAt(v, ccx, ccy, ccz, cy, sy, cp, sp, x, y, z)
    local dx, dy, dz = x - ccx, y - ccy, z - ccz
    local level = dx * cy + dy * sy
    local right = dx * sy - dy * cy
    local up = level * sp + dz * cp
    local ahead = level * cp - dz * sp
    local depth = abs(ahead)
    if depth < 1e-6 then depth = 1e-6 end
    local w, h, m, f = v.w, v.h, v.m, v.f
    local cx, cyy = w / 2, h / 2
    local px, py = cx + right * f / depth, cyy + up * f / depth
    if py < m or py > h - m then  -- above or below: along the line to the middle onto the edge row
        local edge = py < m and m or h - m
        px, py = px + (cx - px) * (py - edge) / (py - cyy), edge
    end
    px = min(max(px, m), w - m)
    local side = right < 0 and -1 or 1
    local theta = atan2(abs(right), ahead)
    if theta > v.front then
        local edgeX = cx + side * (cx - m)
        if theta < v.back then
            local beyond = theta - v.front
            local level2 = cos(beyond) * level + sin(beyond) * abs(right)
            local a2, u2 = level2 * cp - dz * sp, level2 * sp + dz * cp
            local top = h - 2 * m
            if abs(a2) > 1e-6 then top = min(top, cyy + u2 * f / abs(a2) + m) end
            top = max(top, 2 * m)
            top = top - (top - 2 * m) * min(1, beyond / (v.back - v.front))
            local pull = min(1, beyond / PULL)
            px, py = px + (edgeX - px) * pull, py + (top - m - py) * pull
        else
            px, py = edgeX, m
        end
    end
    local start = v.back - BLEND
    if theta > start then
        local target = m + ((1 - (theta - start) / (math.pi - start)) * side + 1) / 2 * (w - 2 * m)
        local pull = theta < v.back and (theta - start) / BLEND or 1
        px, py = px + (target - px) * pull, py + (m - py) * pull * pull
    end
    return px, py
end

function Sight.Mark(v, c, psi, phi, p)
    return MarkAt(v, c[1], c[2], c[3], cos(psi), sin(psi), cos(phi), sin(phi), p[1], p[2], p[3])
end

-- where reading r's marker shows for unknowns q: q[1..3] the camera, or with opts.boom the player's head and the
-- camera on the boom behind it along the look of the reading's moment (the camera swings round the head)
local function SpotAt(v, q, r, boom, cy, sy, cp, sp)
    if q[6] ~= nil then  -- turning: the look of the reading's moment
        local dt = r.dt or 0
        local yaw, pitch = q[4] + q[6] * dt, q[5] + q[7] * dt
        cy, sy, cp, sp = cos(yaw), sin(yaw), cos(pitch), sin(pitch)
    end
    local x, y, z = q[1] + (r.dx or 0), q[2] + (r.dy or 0), q[3]
    if boom then x, y, z = x - boom * cp * cy, y - boom * cp * sy, z + boom * sp end
    return MarkAt(v, x, y, z, cy, sy, cp, sp, r[1], r[2], r[3])
end

function Sight.Spot(v, q, r, opts)
    return SpotAt(v, q, r, opts and opts.boom, cos(q[4]), sin(q[4]), cos(q[5]), sin(q[5]))
end

-- weighted residuals (pixels), then the priors (in units of their spreads)
local function Residuals(v, readings, q, opts, out)
    local n = 0
    local prior, boom = opts.prior, opts.boom
    local turning = q[6] ~= nil
    local cy, sy, cp, sp = cos(q[4]), sin(q[4]), cos(q[5]), sin(q[5])
    for i = 1, #readings do
        local r = readings[i]
        local x, y = SpotAt(v, q, r, boom, cy, sy, cp, sp)
        local wgt = r.weight or 1
        out[n + 1], out[n + 2] = (x - r.sx) * wgt, (y - r.sy) * wgt
        n = n + 2
    end
    if prior then
        out[n + 1] = (q[1] - prior.x) / prior.flat
        out[n + 2] = (q[2] - prior.y) / prior.flat
        out[n + 3] = (q[3] - prior.z) / prior.tall
        n = n + 3
    end
    if turning then  -- a turn rate is small unless the readings ask for it
        out[n + 1], out[n + 2] = q[6] * 0.5, q[7] * 2
        n = n + 2
    end
    for i = n + 1, #out do out[i] = nil end
    return out
end

local function Linear(A, b, n, x)
    for col = 1, n do
        local p = col
        for r = col + 1, n do if abs(A[r][col]) > abs(A[p][col]) then p = r end end
        if abs(A[p][col]) < 1e-12 then return nil end
        A[col], A[p], b[col], b[p] = A[p], A[col], b[p], b[col]
        for r = col + 1, n do
            local f = A[r][col] / A[col][col]
            for k = col, n do A[r][k] = A[r][k] - f * A[col][k] end
            b[r] = b[r] - f * b[col]
        end
    end
    for i = n, 1, -1 do
        local s = b[i]
        for k = i + 1, n do s = s - A[i][k] * x[k] end
        x[i] = s / A[i][i]
    end
    return x
end

local function SumSq(r) local s = 0 for i = 1, #r do s = s + r[i] * r[i] end return s end

-- buffers the fits reuse (a fit never runs inside another): no garbage a frame
local scratch, columns, normalA, normalG, damped, rhs, stepBuf, trial, resA, resB, var = {}, {}, {}, {}, {}, {}, {}, {}, {}, {}, {}
for a = 1, 7 do normalA[a], damped[a] = {}, {} end

-- J^T J and -J^T r at q (forward differences)
local function Normal(v, readings, q, opts, base)
    local n, m = #q, #base
    for j = 1, n do
        local save, step = q[j], STEP[j]
        q[j] = save + step
        local r = Residuals(v, readings, q, opts, scratch)
        q[j] = save
        local col = columns[j] or {}
        columns[j] = col
        for i = 1, m do col[i] = (r[i] - base[i]) / step end
    end
    local A, g = normalA, normalG
    for a = 1, n do
        local ca, s = columns[a], 0
        for i = 1, m do s = s + ca[i] * base[i] end
        g[a] = -s
        for b = a, n do
            local cb, t = columns[b], 0
            for i = 1, m do t = t + ca[i] * cb[i] end
            A[a][b], A[b][a] = t, t
        end
    end
    return A, g
end

function Sight.Fit(v, readings, q, opts)
    opts = opts or {}
    local rounds = opts.rounds or 8
    local n = #q
    local res, spare, own = Residuals(v, readings, q, opts, resA), resB, nil
    local cost, lambda = SumSq(res), 1e-3
    local A
    for _ = 1, rounds do
        local g
        A, g = Normal(v, readings, q, opts, res)
        local improved = false
        for _ = 1, 4 do
            local D, b = damped, rhs
            for a = 1, n do
                local row = D[a]
                for k = 1, n do row[k] = A[a][k] end
                row[a] = A[a][a] * (1 + lambda) + 1e-9
                b[a] = g[a]
            end
            local step = Linear(D, b, n, stepBuf)
            if not step then break end
            local t = trial
            for a = 1, n do t[a] = q[a] + step[a] end
            for a = n + 1, #t do t[a] = nil end
            local r2 = Residuals(v, readings, t, opts, spare)
            local c2 = SumSq(r2)
            if c2 < cost then
                improved = cost - c2 > cost * 1e-4  -- a step gaining this little ends the search
                own = own or {}  -- the caller's q stays as it was; the result is a table of its own
                for a = 1, n do own[a] = t[a] end
                q, res, spare, cost, lambda = own, r2, res, c2, lambda * 0.3
                break
            end
            lambda = lambda * 10
        end
        if not improved then break end
    end
    -- the readings' own misfit (pixels) and how many of them it explains
    local told, sum = 0, 0
    for i = 1, #readings do
        local wgt = readings[i].weight or 1
        local ex, ey = res[2 * i - 1] / wgt, res[2 * i] / wgt
        local e = ex * ex + ey * ey
        sum = sum + e
        if e < TOLD * TOLD then told = told + 1 end
    end
    local rms = sqrt(sum / max(#readings, 1))
    -- the ground doubt: the position block of the inverse normal matrix (one weighted pixel of noise), the readings'
    -- alone, times the noise they show
    local doubt = math.huge
    local prior = opts.prior
    if A then
        var[1], var[2] = nil, nil
        for axis = 1, 2 do
            local M, e = damped, rhs
            for a = 1, n do
                local row = M[a]
                for k = 1, n do row[k] = A[a][k] end
                e[a] = a == axis and 1 or 0
            end
            if prior then  -- the readings' own doubt: the prior is the caller's, it joins it by its own doubt
                M[1][1], M[2][2] = M[1][1] - prior.flat ^ -2, M[2][2] - prior.flat ^ -2
                M[3][3] = M[3][3] - prior.tall ^ -2
            end
            local col = Linear(M, e, n, stepBuf)
            var[axis] = col and col[axis]
        end
        if var[1] and var[2] and var[1] >= 0 and var[2] >= 0 then
            -- the noise: weighted misfit over the degrees of freedom, never below one unit (far markers that miss
            -- widely leave a long valley of places that explain them alike)
            local wsum = 0
            for i = 1, 2 * #readings do wsum = wsum + res[i] * res[i] end
            doubt = sqrt(var[1] + var[2]) * max(1, sqrt(wsum / max(2 * #readings - n, 1)))
        end
    end
    return q, rms, told, doubt
end
