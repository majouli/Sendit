--[[
  Locator: the player's position inside an instance, where the client gives none (no position, no facing, no
  navigation distance since client 71309). Sightings makes flight masters the navigation target in turn; every marker
  the client draws - on screen or held at an edge - is a reading Sight explains.
  Kept: the player's head and the camera's look. The camera hangs behind the head on a boom: the zoom (eased like
  the client), shorter where a wall pushes the camera in - where the fits' sight
  lines cross (Lines). Each reading is explained at its own moment, so a camera swinging round the head is no move.
  Follow (every SOLVE_GAP s, one stage a frame): the last round of readings fitted from the head and look known so
  far (a prior as sure as the head: far markers barely tell how deep along the look the head stands), what it cannot
  explain left out and fitted again - a fit must explain the newest readings; failing that the camera turning at a
  steady rate, then the same over the last ROUGH_SPAN s (its head held by PRIOR: so few readings put it far along
  the look), then only the look (the head held) from the likely looks and from the other eighth turns. Every
  LOOSE.every s a free fit too: explaining clearly better, it moves the head at once. A fit joins the head by both
  doubts; a fit further off than GATE deviations counts at once when another one within CONFIRM.span s agrees,
  alone it is left out. Standing REST_AFTER s with the markers still nothing is fitted. Without a sure head, Search.
  Between fits the head walks: the speed (GetUnitSpeed; secret in combat, then the last pace while the client says
  the player moves, slower backwards) along the facing turned by the movement keys. The facing is the look while the
  mouse steers or a turn key turns, else it stays; walking without the mouse, every STRIDE yards FACE_GAIN of the
  difference between the fits' way and the walk's turns it. The head stays on the instance's walkable ground: the
  walk slides along its walls (Corridor), a head off it goes to the nearest floor.
  Shown look: each free marker alone tells where the camera looks (the head held; anchors nearer than PEEK.near
  doubts tell nothing) - newer than the last fit, it is shown, turned on by its own rate while steering, for
  PEEK.hold s; the fits and the walk never take it (a fit fails in a quick uneven turn, the markers keep coming).
  Locator.Available() / Start(instanceMapID | "world", center?) / Stop() / IsRunning()
  Locator.Get() -> x, y (world), height, heading (of the walk), age (0), speed, doubt (yards) | nil
  Locator.Shown() -> the same as the arrow shows it (Ease), and the look (8th)
  Locator.Yaw() -> the look (radians), time of the last fit | nil;  Locator.Center(id) -> { x, y, z }
  Locator.Feed(reading) a recorded reading (the lab's replay);  Locator.OnFix(fn(fix)) each fit taken
    (fix: x, y, z (camera), yaw, pitch, rms, doubt, targets, time, player, turning, taken, yawRate, boom)
]]
local _, ns = ...
local Locator = {}
ns.Locator = Locator

local SOLVE_GAP = 0.1
local SEARCH_GAP = 0.5
local SPAN = { least = 0.4, most = 2, rounds = 1.25 }   -- seconds of readings a fit uses: rounds of the ring
local NOISE = { free = 2, edge = 10 }                    -- pixels a reading is trusted to
local GOOD = 10                                          -- pixels rms: a fit that explains its readings (edges: ~8)
local CUT = 3                                            -- rms (at least CUT_LEAST pixels): readings beyond are left out
local CUT_LEAST = 25
local NEWEST, NEWEST_MISSED = 6, 1                       -- a fit must explain all but one of the newest readings
local MAX_READ = 18                                      -- readings a fit takes at most (a frame stays cheap)
local SCAN_ROUNDS = 2                                    -- steps of each look tried; the best one then fitted fully
local FIT_ROUNDS, REFIT_ROUNDS = 4, 3                    -- steps of a fit from the last position, after leaving out
local MIN_READ = 6
local ROUGH_SPAN, ROUGH_READ, ROUGH = 0.35, 5, 15       -- the camera's look alone: seconds, readings, pixels rms
local RATE_LEARN = 0.5                                   -- share of a new turn rate measurement
local RATE_TRUST, RATE_FADE = 0.15, 0.2                  -- s a turn rate holds without a fit; then it fades over this
local PEEK = { near = 10, hold = 0.3 }                   -- doubts an anchor must be away; s a marker's own look is shown
local BOOM_HOLD = 2                                      -- seconds a boom the sight lines told holds
local REST_AFTER, REST_DRIFT = 1, 2                      -- s standing with the markers still; their move (frame units)
local BOOM_SURE = 3                                      -- yards: a crossing less sure tells no boom
local STRIDE, FACE_GAIN = 3, 0.5                         -- yards walked between facing checks; share of the miss turned
local LOOSE = { every = 0.5, prior = 20, gain = 0.6 }  -- s between free fits; their prior (yards); rms share that wins
local CONFIRM = { span = 0.6, near = 6 }                -- s a far fit waits for another; yards it may lie apart
local GATE, FLOOR, PRIOR = 3, 3, 3                       -- deviations a fit may be off; least doubt; least fit prior (yards)
local FLOOR_EVERY = 0.1                                  -- seconds between keeping the head on walkable ground
local SEARCH_SPAN = 0.6                                  -- seconds of readings a search takes (a camera turning less)
local SURE = 15                                          -- yards of doubt: a search's find is taken
local LOST = 60                                          -- yards of doubt: searched again
local LOST_AFTER = 1.5                                   -- seconds of failed fits: searched again
local RECENTER = 150                                     -- yards from the ring's centre: a new ring
local PACE, PACE_BACK = 7, 4.5                           -- yards/s: run speed until measured, backwards (assumption)
local DRIFT = { still = 0.02, time = 0.2, walked = 0.5, steered = 0.2 }  -- doubt growth per s / per yard
local ZOOM_EASE = 0.12
local HEAD = 1.7                                         -- yards from the camera's target point down to the feet
local FAR = 2500
local atan2 = math.atan2 or math.atan
local abs, cos, sin, sqrt, min, max = math.abs, math.cos, math.sin, math.sqrt, math.min, math.max

local running, origin, box, samples, est, lens, track, face, pace, moving, turning, hunt, stage
local spots, stirred, still = {}, nil, 0
local lines
local groundAt = 0
local spin = 0                                           -- radians the camera turned by steering (walked turns)
local eased = ns.Ease.New()
local looseAt = 0
local solveAt, searchAt, failedSince, ringX, ringY, frameTime, fresh
local fixFns = {}

function Locator.OnFix(fn) fixFns[#fixFns + 1] = fn end

local Plain = Sendit.Safe.IsNumber

local Call = Sendit.Safe.Call

local function Debug(...) if ns.Debug then ns.Debug(...) end end
local function Wrap(a) return (a + math.pi) % (2 * math.pi) - math.pi end

-- the middle of the instance: its bosses' spots with a height, else its map's middle at its rooms' height - but
-- when that middle lies beyond the Locator's reach (FAR) of the bosses (a raid in the open like Hyjal Summit, whose
-- map spans the continent), the bosses' own middle
local function Center(id)
    local map = ns.maps and ns.maps[id]
    local z, zn = 0, 0
    for _, g in ipairs(map and map.groups or {}) do
        if g.z then z, zn = z + (g.z[1] + g.z[2]) / 2, zn + 1 end
    end
    local roomZ = zn > 0 and z / zn or 0
    local sx, sy, sz, n, ax, ay, an = 0, 0, 0, 0, 0, 0, 0
    for _, s in ipairs(ns.spots and ns.spots[id] or {}) do
        if s.z then sx, sy, sz, n = sx + s.x, sy + s.y, sz + s.z, n + 1 end
        ax, ay, an = ax + s.x, ay + s.y, an + 1
    end
    if n > 0 then return { x = sx / n, y = sy / n, z = sz / n } end
    local a = map and map.w2p
    local mid = { x = 0, y = 0, z = roomZ }
    if a then
        local det = a[1] * a[5] - a[2] * a[4]
        local px, py = (map.w or 0) / 2 - a[3], (map.h or 0) / 2 - a[6]
        mid.x, mid.y = (a[5] * px - a[2] * py) / det, (a[1] * py - a[4] * px) / det
    end
    if an > 0 and (mid.x - ax / an) ^ 2 + (mid.y - ay / an) ^ 2 > FAR * FAR then
        return { x = ax / an, y = ay / an, z = roomZ }
    end
    return mid
end
Locator.Center = Center

-- the instance's plan as a world box: middle, half sizes, height range (camera height)
local function Plan(id, center)
    local map = ns.maps and ns.maps[id]
    local a = map and map.w2p
    if not (a and map.w and map.h) then
        return { x = center.x, y = center.y, z = center.z + HEAD, halfX = 300, halfY = 300, tall = 60 }
    end
    local det = a[1] * a[5] - a[2] * a[4]
    local function World(px, py) return (a[5] * (px - a[3]) - a[2] * (py - a[6])) / det, (a[1] * (py - a[6]) - a[4] * (px - a[3])) / det end
    local x0, y0 = World(0, 0)
    local x1, y1 = World(map.w, map.h)
    local low, high
    for _, g in ipairs(map.groups or {}) do
        if g.z then low, high = min(low or g.z[1], g.z[1]), max(high or g.z[2], g.z[2]) end
    end
    low, high = low or center.z - 50, high or center.z + 50
    return { x = (x0 + x1) / 2, y = (y0 + y1) / 2, z = (low + high) / 2 + HEAD, halfX = abs(x1 - x0) / 2 + 50,
        halfY = abs(y1 - y0) / 2 + 50, tall = (high - low) / 2 + 30 }
end

local view  -- the last screen's view, made again only when the screen or the field of view changes
local function View(r)
    local fov = C_CVar and tonumber(Call(C_CVar.GetCVar, "cameraFov"))
    local w, h, m = r.view.w, r.view.h, r.view.m
    if not (view and view.w == w and view.h == h and view.m == m and view.fov == fov) then
        view = ns.Sight.View(w, h, m, fov)
        view.fov = fov
    end
    return view
end

-- the readings of the last span as Sight takes them (walked offsets and turn time against now): at most MAX_READ,
-- spread evenly over the span, the NEWEST always. reuse: the list and its readings are the ones the last reuse
-- gave (no garbage a solve) - only for a list used up within the call (Follow), never one kept (the search's)
local pool, pooled = {}, {}
local function Take(now, since, reuse)
    local from = 1
    if since then
        from = #samples + 1
        while from > 1 and samples[from - 1].time >= since do from = from - 1 end
    end
    local count = #samples - from + 1
    local list = reuse and pooled or {}
    local old = count - NEWEST
    local step = old > MAX_READ - NEWEST and old / (MAX_READ - NEWEST) or 1
    local i, n = from, 0
    while i <= #samples do
        local s = samples[math.floor(i)]
        n = n + 1
        local r = reuse and pool[n] or {}
        if reuse then pool[n] = r end
        r[1], r[2], r[3], r.sx, r.sy, r.dt = s.anchor.x, s.anchor.y, s.anchor.z, s.x, s.y, s.time - now
        r.dx, r.dy, r.weight = s.trackX - track.x, s.trackY - track.y, 1 / (s.free and NOISE.free or NOISE.edge)
        list[n] = r
        i = (math.floor(i) < #samples - NEWEST + 1) and i + step or math.floor(i) + 1
    end
    for k = n + 1, #list do list[k] = nil end
    return list
end

local keptBuf = {}
-- fit, leave out what it cannot explain, fit again; a fit that leaves out the newest readings is none (the many
-- older ones from before a turn or a step would win against what the player does now)
local function Explain(v, readings, q, opts)
    opts.rounds = opts.rounds or FIT_ROUNDS
    local fit, rms, told, doubt = ns.Sight.Fit(v, readings, q, opts)
    local cut = opts.cut or max(CUT * rms, CUT_LEAST)
    local kept = keptBuf  -- used up within the call
    for k = #kept, 1, -1 do kept[k] = nil end
    for _, r in ipairs(readings) do
        local x, y = ns.Sight.Spot(v, fit, r, opts)
        if (x - r.sx) ^ 2 + (y - r.sy) ^ 2 <= cut * cut then kept[#kept + 1] = r end
    end
    if #kept < #readings and #kept >= MIN_READ then
        opts.rounds = opts.refit or REFIT_ROUNDS
        fit, rms, told, doubt = ns.Sight.Fit(v, kept, fit, opts)
    end
    local missed = 0
    for i = max(1, #readings - NEWEST + 1), #readings do
        local r = readings[i]
        local x, y = ns.Sight.Spot(v, fit, r, opts)
        if (x - r.sx) ^ 2 + (y - r.sy) ^ 2 > cut * cut then missed = missed + 1 end
    end
    if missed > NEWEST_MISSED then rms = math.huge end
    return fit, rms, told, doubt, #kept
end

-- the camera turned to yaw: the player's facing turns along while the mouse steers or a turn key turns; while
-- steering the turn rate is learned from the looks in a row (the yaw goes on turning between fits)
local function Turned(yaw, now)
    local looking = Call(IsMouselooking)
    local steering = looking or turning or ns.Motion.Turning() ~= 0
    if looking or not face then face = yaw
    elseif steering then face = Wrap(face + Wrap(yaw - est.yaw)) end
    if steering and est.lookAt and now - est.lookAt > 0.02 then
        local rate = Wrap(yaw - est.lookYaw) / (now - est.lookAt)
        est.rate = (est.rate or 0) + RATE_LEARN * (rate - (est.rate or 0))
    elseif not steering then
        est.rate = 0
    end
    est.yaw, est.lookYaw, est.lookAt = yaw, yaw, now
end

-- the camera hangs on a boom behind the player's head: its length is the zoom, shorter where a wall pushes the camera
-- in - as the fits' sight lines tell where they cross (Lines), for BOOM_HOLD s after
local function Boom()
    local zoom = lens or 0
    if est and est.boom and GetTime() - est.boomAt <= BOOM_HOLD then return min(est.boom, zoom) end
    return zoom
end

local function Ahead(yaw, pitch) return cos(pitch) * cos(yaw), cos(pitch) * sin(yaw), -sin(pitch) end

-- the camera from the player's head along the boom
local function Hang()
    local ax, ay, az = Ahead(est.yaw, est.pitch)
    local b = Boom()
    est.x, est.y, est.z = est.px - b * ax, est.py - b * ay, est.pz - b * az
end

-- a fit far off moves the head only when another one agrees within CONFIRM.span s: a lone fit from few readings
-- lands far along the look and the next one jumps back (measured: truth error 3.5 -> 12.3 -> 3.3 yards in 0.1 s)
local function Confirmed(hx, hy, doubt, now)
    local p = est.pending
    local ok = p and now - p.at <= CONFIRM.span
        and (hx - track.x - p.x) ^ 2 + (hy - track.y - p.y) ^ 2 <= max(CONFIRM.near, doubt) ^ 2
    est.pending = not ok and { x = hx - track.x, y = hy - track.y, at = now } or nil
    return ok
end

-- a fit of the head (q[1..3]) joins the head known so far by both doubts
local function Accept(q, rms, doubt, count, now, turn, taken)
    local first = not est or taken == "search"
    est = est or { yaw = Wrap(q[4]) }
    Turned(Wrap(q[4]), now)
    est.pitch = q[5]
    local hx, hy, hz = q[1], q[2], q[3]
    if first then lines:Clear() else
        -- the fit's camera on its sight line; where the lines cross, the head - and the boom it hangs on now
        local b = Boom()
        local ax, ay, az = Ahead(q[4], q[5])
        local cx, cy, cz = hx - b * ax, hy - b * ay, hz - b * az
        local lx, ly, ground = cos(q[4]), sin(q[4]), cos(q[5])
        lines:Add(cx, cy, lx, ly, (lens or 0) * ground, track.x, track.y, 1 / max(doubt, 1) ^ 2, now)
        local mx, my, sure = lines:Meet(track.x, track.y, now)
        if mx and sure <= BOOM_SURE and ground > 0.1 then
            local ahead = min(max(((mx - cx) * lx + (my - cy) * ly) / ground, 0), lens or 0)
            est.boom, est.boomAt = ahead, now
            hx, hy, hz = cx + ahead * ax, cy + ahead * ay, cz + ahead * az
        end
    end
    if first or not est.px then
        est.px, est.py, est.pz, est.flat, est.tall = hx, hy, hz, max(doubt, 1), max(doubt, 2)
    else
        -- a fit further off than both doubts allow, or a free fit that explains clearly better than the held one: the
        -- head moved unseen (pushed, a bad walk) - it counts at once (one further off only once another fit agrees)
        local off = sqrt((hx - est.px) ^ 2 + (hy - est.py) ^ 2)
        local over = off > GATE * sqrt(est.flat * est.flat + doubt * doubt)
        if over and taken ~= "loose" and not Confirmed(hx, hy, doubt, now) then return end
        if over or taken == "loose" then est.flat = off end
        local k = est.flat * est.flat / (est.flat * est.flat + doubt * doubt)
        -- the walk's facing learned from the fits: where they put the head against where the walk took it
        local sx, sy = k * (hx - est.px), k * (hy - est.py)
        est.slipX, est.slipY = (est.slipX or 0) + sx, (est.slipY or 0) + sy
        local wentX, wentY = track.x - (est.markX or track.x), track.y - (est.markY or track.y)
        local went = sqrt(wentX * wentX + wentY * wentY)
        if not est.markX or went >= STRIDE then
            if est.markX and face and not Call(IsMouselooking) then
                local off = Wrap(atan2(wentY + est.slipY, wentX + est.slipX) - atan2(wentY, wentX))
                face = Wrap(face + FACE_GAIN * off)
            end
            est.markX, est.markY, est.slipX, est.slipY = track.x, track.y, 0, 0
        end
        est.px, est.py, est.pz = est.px + k * (hx - est.px), est.py + k * (hy - est.py), est.pz + k * (hz - est.pz)
        if k > 0 then
            est.flat = max(sqrt(est.flat * est.flat * doubt * doubt / (est.flat * est.flat + doubt * doubt)), FLOOR)
        end
        est.tall = max(est.flat, 1)
    end
    est.seen = now
    Hang()
    failedSince = nil
    local fix = { x = est.x, y = est.y, z = est.z, yaw = est.yaw, pitch = est.pitch, rms = rms, doubt = doubt,
        targets = count, time = now, turning = turn or false, taken = taken, yawRate = est.rate, boom = Boom(),
        player = { x = est.px, y = est.py, z = est.pz - HEAD } }
    for _, fn in ipairs(fixFns) do pcall(fn, fix) end
    if (est.px - ringX) ^ 2 + (est.py - ringY) ^ 2 > RECENTER * RECENTER then
        ringX, ringY = est.px, est.py
        ns.Sightings.Recenter(est.px, est.py)
    end
end

local function Good(rms, kept, told, least) return rms <= GOOD and kept >= least and told >= kept * 0.7 end

-- the head with the camera on its boom; the prior as sure as the head is known: far markers barely tell how deep along
-- the look the head stands, a loose prior lets every fit wander there (measured: truth error p90 22 -> 15 yards)
local function Opts(boom, flat)
    return { boom = boom, prior = { x = est.px, y = est.py, z = est.pz, flat = flat or max(est.flat, PRIOR),
        tall = flat or max(est.tall, PRIOR) } }
end

-- only where the camera looks now from the last ROUGH_SPAN s, the head held, from the given looks; while steering
-- its turn rate along
local function Look(now, v, recent, starts)
    local boom = Boom()
    local steering = Call(IsMouselooking) or turning or ns.Motion.Turning() ~= 0
    local best, bestRms
    for _, yaw in ipairs(starts) do
        for _, rate in ipairs(steering and { est.rate or 0, 0 } or { false }) do
            local q = { est.px, est.py, est.pz, yaw, est.pitch }
            if rate then q[6], q[7] = rate, 0 end
            local e, _, _, kept
            local opts = Opts(boom, 0.3)
            opts.cut = CUT_LEAST  -- readings from a turn's other rate left out
            opts.rounds, opts.refit = SCAN_ROUNDS, SCAN_ROUNDS
            q, e, _, _, kept = Explain(v, recent, q, opts)
            if kept >= ROUGH_READ and (not bestRms or e < bestRms) then best, bestRms = q, e end
        end
    end
    if best then  -- the best look fitted fully
        local opts = Opts(boom, 0.3)
        opts.cut = CUT_LEAST
        local q, e, _, _, kept = Explain(v, recent, best, opts)
        if kept >= ROUGH_READ and e <= bestRms then best, bestRms = q, e end
    end
    if not (bestRms and bestRms <= ROUGH) then return false end
    Turned(Wrap(best[4]), now)
    if best[6] then est.rate = best[6] end
    est.pitch, est.seen = best[5], now
    Hang()
    local fix = { x = est.x, y = est.y, z = est.z, yaw = est.yaw, pitch = est.pitch, rms = bestRms, doubt = est.flat,
        targets = #recent, time = now, turning = best[6] ~= nil, taken = "look", yawRate = est.rate, boom = boom,
        player = { x = est.px, y = est.py, z = est.pz - HEAD } }
    for _, fn in ipairs(fixFns) do pcall(fn, fix) end
    return true
end

-- the fits of one solve, one stage a frame (a frame stays cheap): the round, the round turning, the last span
-- turning, the look from the last look and the one a marker in view tells, the look from the other eighth turns
local STAGES = 5
local function Follow(now, v, stage)
    if stage == 1 or stage == 2 or stage == 3 then
        local readings = stage == 3 and Take(now, now - ROUGH_SPAN, true) or Take(now, nil, true)
        if #readings < (stage == 3 and MIN_READ + 2 or MIN_READ) then return stage < 3 end
        local q = { est.px, est.py, est.pz, est.yaw, est.pitch }
        if stage > 1 then q[6], q[7] = est.rate or 0, 0 end
        local least = stage == 1 and MIN_READ or MIN_READ + 2
        local fit, rms, told, doubt, kept = Explain(v, readings, q, Opts(Boom(), stage == 3 and PRIOR or nil))
        local good = Good(rms, kept, told, least)
        if good then
            local taken = stage == 1 and "follow" or stage == 2 and "turning" or "swing"
            if now >= looseAt then  -- held wrongly yet explained: a free fit explains the readings clearly better
                looseAt = now + LOOSE.every
                local q2 = { fit[1], fit[2], fit[3], fit[4], fit[5], fit[6], fit[7] }
                local fit2, rms2, told2, doubt2, kept2 = Explain(v, readings, q2, Opts(Boom(), LOOSE.prior))
                if Good(rms2, kept2, told2, MIN_READ) and rms2 < LOOSE.gain * rms
                    and (fit2[1] - est.px) ^ 2 + (fit2[2] - est.py) ^ 2 > (2 * est.flat) ^ 2 then
                    fit, rms, doubt, kept, taken = fit2, rms2, doubt2, kept2, "loose"
                end
            end
            Accept(fit, rms, doubt, kept, now, stage > 1, taken)
            return false
        end
        if stage == 2 then failedSince = failedSince or now end
        return true
    end
    local recent = Take(now, now - ROUGH_SPAN, true)
    if #recent < ROUGH_READ then return false end
    local starts = {}
    if stage == 4 then
        starts[1] = est.yaw
        for i = #recent, 1, -1 do
            local r = recent[i]
            if r.sx > v.m + 1 and r.sx < v.w - v.m - 1 and r.sy > v.m + 1 and r.sy < v.h - v.m - 1 then
                starts[2] = atan2(r[2] - est.y, r[1] - est.x) + atan2((r.sx - v.w / 2) / v.f, 1)
                break
            end
        end
    else
        for k = 1, 7 do starts[k] = est.yaw + k * math.pi / 4 end
    end
    return not Look(now, v, recent, starts)
end

-- the search, a few milliseconds a frame: over the instance's plan, or round the head when it is roughly known
local function Hunt(now, v)
    if not hunt then
        local readings = Take(now, now - SEARCH_SPAN)
        if #readings < MIN_READ then return end
        local area = box
        if est and est.flat < 3 * ns.Search.CELL then
            local half = max(2 * est.flat, 60)
            area = { x = est.px, y = est.py, z = est.pz, halfX = half, halfY = half, tall = max(est.tall, 40) }
        end
        hunt = ns.Search.New(v, readings, area, Boom())
        hunt.trackX, hunt.trackY = track.x, track.y
    end
    local h = hunt
    local done = h:Step(function(q, opts) return Explain(v, h.readings, q, opts) end, function(fit, rms, doubt, kept, told)
        if not (rms <= GOOD and doubt <= SURE and kept >= MIN_READ + 2 and told >= kept * 0.7) then return false end
        -- the readings were taken at the search's start: walked on since by the track
        fit[1], fit[2] = fit[1] + (track.x - h.trackX), fit[2] + (track.y - h.trackY)
        Accept(fit, rms, doubt, kept, now, true, "search")
        return true
    end)
    if done then hunt = nil end
end

-- a free marker's own look (the head held), shown until a fit comes; while steering its rate learned from the last
local function Peek(r)
    if not (est and est.seen and r.clamped == false) then return end
    local dx, dy = r.anchor.x - est.x, r.anchor.y - est.y
    if dx * dx + dy * dy <= (PEEK.near * est.flat) ^ 2 then return end
    local v = View(r)
    local yaw = Wrap(atan2(dy, dx) + atan2((r.x - v.w / 2) / v.f, 1))
    local steering = Call(IsMouselooking) or turning or ns.Motion.Turning() ~= 0
    local p = est.peek
    if p and steering and r.time - p.at > 0.02 and r.time - p.at < PEEK.hold then
        p.rate = p.rate + RATE_LEARN * (Wrap(yaw - p.yaw) / (r.time - p.at) - p.rate)
    elseif not (p and steering) then
        p = { rate = 0 }
    end
    p.yaw, p.at = yaw, r.time
    est.peek = p
end

local function OnReading(r)
    if not running or r.valid == false or r.clamped == nil then return end
    local was = spots[r.node]
    if was and (abs(was.x - r.x) > REST_DRIFT or abs(was.y - r.y) > REST_DRIFT) then stirred = r.time end
    if was then was.x, was.y = r.x, r.y else spots[r.node] = { x = r.x, y = r.y } end
    samples[#samples + 1] = { node = r.node, anchor = r.anchor, x = r.x, y = r.y, free = r.clamped == false,
        time = r.time, trackX = track.x, trackY = track.y, view = r.view }
    fresh = fresh + 1
    Peek(r)
end

-- the player walks the camera along (per frame); returns the speed
local function Walk(elapsed)
    local value = Call(GetUnitSpeed, "player")
    local offset = ns.Motion.Offset()
    local back = offset and abs(offset) > math.pi / 2
    local going
    if Plain(value) then
        going = value
        if value > 0 and not back then pace = value end
    else
        going = moving and (back and PACE_BACK or pace) or 0
    end
    local zoom = Call(GetCameraZoom)
    if Plain(zoom) then
        -- the camera stands the zoom away, no distance factor on top (measured with the client's own position)
        lens = (lens or zoom) + (zoom - (lens or zoom)) * (1 - math.exp(-elapsed / ZOOM_EASE))
    end
    if not est then return going end
    local steered = Call(IsMouselooking)
    if not (steered or turning or ns.Motion.Turning() ~= 0) then est.rate = 0  -- nothing turns the camera on
    elseif est.seen and GetTime() - est.seen > RATE_TRUST then  -- no fit says the turn goes on: it fades
        est.rate = (est.rate or 0) * math.exp(-elapsed / RATE_FADE)
    end
    local turned = (est.rate or 0) * elapsed
    est.yaw = Wrap(est.yaw + turned)
    spin = spin + turned
    if steered then face = est.yaw
    elseif turning or ns.Motion.Turning() ~= 0 then face = Wrap((face or est.yaw) + turned) end
    local step = going * elapsed
    if step > 0 then
        local along = (face or est.yaw) + (offset or 0)
        local dx, dy = cos(along) * step, sin(along) * step
        local x, y, feet = nil, nil, nil
        if type(running) == "number" then x, y, feet = ns.Corridor.Step(running, est.px, est.py, est.pz - HEAD, dx, dy, elapsed) end
        if x then  -- slid along a wall: the way it went
            dx, dy = x - est.px, y - est.py
            est.pz = feet + HEAD
            if dx ~= 0 or dy ~= 0 then along = atan2(dy, dx) end
        end
        track.x, track.y = track.x + dx, track.y + dy
        est.px, est.py = est.px + dx, est.py + dy
        est.heading = along
    end
    Hang()
    -- the client says moving but not how fast (pushed, carried): the head may go as far as a walk would, unseen
    local unseen = step == 0 and moving and (pace or PACE) * elapsed or 0
    est.flat = est.flat + (step == 0 and DRIFT.still or DRIFT.time) * elapsed + (steered and DRIFT.steered or DRIFT.walked) * (step + unseen)
    est.tall = est.tall + DRIFT.time * elapsed
    return going
end

-- the head stays on walkable ground (the instance's walk grid): off it - inside a wall, over a gap - it goes to the
-- nearest floor's cell, at that floor's height
local function Ground(now)
    if now - groundAt < FLOOR_EVERY or type(running) ~= "number" or not est or not est.px then return end
    groundAt = now
    local map = ns.maps and ns.maps[running]
    local a = map and map.w2p
    local g = a and ns.Walks.Of(running) and ns.Route.Grid(running)
    if not g then return end
    local mx, my = a[1] * est.px + a[2] * est.py + a[3], a[4] * est.px + a[5] * est.py + a[6]
    local layer = ns.Route.Near(g, 0, mx, my, est.pz - HEAD)
    if not layer then return end
    local cx, cy = ns.Route.Centre(g, layer)
    local half = g.cell / 2
    if math.abs(cx - mx) <= half and math.abs(cy - my) <= half then return end  -- on that floor's cell
    local det = a[1] * a[5] - a[2] * a[4]
    local px, py = cx - a[3], cy - a[6]
    est.px, est.py = (a[5] * px - a[2] * py) / det, (a[1] * py - a[4] * px) / det
    est.pz = g.z[layer] + HEAD
    Hang()
end

local function Span()
    local n = #(ns.Sightings.Nodes() or {})
    return min(SPAN.most, max(SPAN.least, SPAN.rounds * n * 2 * (frameTime or (1 / 60))))
end

local driver = CreateFrame("Frame")
local function Step(_, elapsed)
    local now = GetTime()
    frameTime = (frameTime or elapsed) + 0.1 * (min(elapsed, 0.2) - (frameTime or elapsed))
    local going = Walk(elapsed)
    if est then est.speed = going end
    Ground(now)
    local span = Span()
    while samples[1] and now - samples[1].time > span do table.remove(samples, 1) end
    local last = samples[#samples]
    if not last then return end
    local v = View(last)
    local standing = est and going == 0 and not moving
    if not standing then still = now end
    -- at rest (standing REST_AFTER s, the markers still): nothing to solve, the arrow keeps still
    local resting = standing and now - still >= REST_AFTER and now - (stirred or 0) >= REST_AFTER and est.flat <= LOST
    if est and stage then
        stage = Follow(now, v, stage) and stage < STAGES and stage + 1 or nil
    elseif est and not resting and now >= solveAt and fresh >= 3 then
        solveAt, fresh = now + SOLVE_GAP, 0
        stage = Follow(now, v, 1) and 2 or nil
    end
    local lost = not est or est.flat > LOST or (failedSince and now - failedSince >= LOST_AFTER)
    if hunt or (lost and now >= searchAt) then
        if not hunt then searchAt = now + SEARCH_GAP end
        Hunt(now, v)
    end
end

function Locator.Available()
    return C_SuperTrack ~= nil and C_SuperTrack.SetSuperTrackedMapPin ~= nil and C_Navigation ~= nil
        and C_Navigation.GetFrame ~= nil
end

function Locator.IsRunning() return running ~= nil end

function Locator.Start(id, center)
    if running == id then return end
    if running then Locator.Stop() end
    origin = center or Center(id)
    box = id == "world" and { x = origin.x, y = origin.y, z = origin.z + HEAD, halfX = 300, halfY = 300, tall = 60 } or Plan(id, origin)
    running, samples, est, track, face, lens, hunt, stage = id, {}, nil, { x = 0, y = 0 }, nil, nil, nil, nil
    spots, stirred, still = {}, nil, 0
    lines = ns.Lines.New()
    eased:Reset()
    spin = 0
    solveAt, searchAt, failedSince, fresh, pace = 0, 0, nil, 0, PACE
    moving = Call(IsPlayerMoving) == true
    ringX, ringY = origin.x, origin.y
    ns.Sightings.Want("locator", id, center)
    driver:SetScript("OnUpdate", Step)
    Debug("locator start", id)
end

function Locator.Stop()
    if not running then return end
    driver:SetScript("OnUpdate", nil)
    ns.Sightings.Want("locator", nil)
    Debug("locator stop", running)
    running, samples, est = nil, nil, nil
end

function Locator.Get()
    if not (running and est and est.px and est.flat <= LOST) then return nil end
    local x, y = est.px, est.py
    if (x - origin.x) ^ 2 + (y - origin.y) ^ 2 > FAR * FAR then return nil end
    return x, y, est.pz - HEAD, (est.speed or 0) > 0 and est.heading or nil, 0, est.speed or 0, est.flat
end

function Locator.Shown()
    local x, y, z, heading, age, speed, doubt = Locator.Get()
    if not x then eased:Reset() return nil end
    local now, look, p = GetTime(), est.yaw, est.peek
    if p and p.at > est.seen and now - p.at < PEEK.hold then look = Wrap(p.yaw + p.rate * (now - p.at)) end
    local sx, sy, sz, yaw = eased:Show(now, x, y, z, look, track.x, track.y, spin)
    return sx, sy, sz, heading, age, speed, doubt, yaw
end

function Locator.Yaw()
    if est then return est.yaw, est.seen end
end

ns.Sightings.On(OnReading)
Locator.Feed = OnReading  -- a recorded reading (the lab's replay, tests)

local events = CreateFrame("Frame")
events:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_STARTED_TURNING" or event == "PLAYER_STOPPED_TURNING" then
        turning = event == "PLAYER_STARTED_TURNING"
    else
        moving = event == "PLAYER_STARTED_MOVING"
    end
end)
for _, event in ipairs({ "PLAYER_STARTED_MOVING", "PLAYER_STOPPED_MOVING", "PLAYER_STARTED_TURNING", "PLAYER_STOPPED_TURNING" }) do
    pcall(events.RegisterEvent, events, event)
end
