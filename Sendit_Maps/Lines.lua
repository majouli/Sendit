--[[
  Lines: where the player's head is, from the sight lines of the camera fits - no client calls. Each fit gives the
  camera's spot and its look; the head lies on that look ahead of the camera, at most the zoom ahead (a wall may push
  the camera nearer). Looks from different directions - turning, walking round a corner - cross at the head; the
  player's walk since each fit moves its line along (the track), so lines from a walk count too.
  Lines.New() -> lines
  lines:Add(x, y, lx, ly, reach, trackX, trackY, weight, time)  a camera spot (yards, ground), its look (unit, ground),
    how far ahead the head may lie (yards, ground), the track then, the fit's weight (1 / doubt^2)
  lines:Meet(trackX, trackY, now) -> x, y, doubt | nil  the head now: least squares over the lines kept (each line's
    distance ahead held within 0..reach), the worst line left out while one misses by more than OUT deviations;
    nil while the looks span less than SPREAD (lines nearly parallel cross anywhere along them)
  lines:Clear()
]]
local _, ns = ...
local Lines = {}
ns.Lines = Lines

local KEEP = 24          -- lines at most
local AGE = 6            -- seconds a line is kept
local WALKED = 40        -- yards walked since: the walk's own error would show
local SPREAD = 0.35      -- radians the looks must span
local OUT = 3            -- deviations a line may miss the meeting point by
local atan2 = math.atan2 or math.atan
local abs, sqrt, min, max = math.abs, math.sqrt, math.min, math.max

local Set = {}
Set.__index = Set

function Lines.New() return setmetatable({ list = {} }, Set) end

function Set:Clear() self.list = {} end

function Set:Add(x, y, lx, ly, reach, trackX, trackY, weight, time)
    local list = self.list
    list[#list + 1] = { x = x, y = y, lx = lx, ly = ly, reach = max(reach, 0), tx = trackX, ty = trackY, w = weight, t = time }
    if #list > KEEP then table.remove(list, 1) end
end

local function Wrap(a) return (a + math.pi) % (2 * math.pi) - math.pi end

-- solve the 2x2 normal equations with each line's distance ahead free or held at a bound
local function Solve(used, held)
    local a11, a12, a22, r1, r2 = 0, 0, 0, 0, 0
    for i, l in ipairs(used) do
        local w, px, py = l.w, l.px, l.py
        if held[i] then
            a11, a22 = a11 + w, a22 + w
            r1, r2 = r1 + w * (px + held[i] * l.lx), r2 + w * (py + held[i] * l.ly)
        else  -- only across the line counts: (I - l l^T)
            local m11, m12, m22 = 1 - l.lx * l.lx, -l.lx * l.ly, 1 - l.ly * l.ly
            a11, a12, a22 = a11 + w * m11, a12 + w * m12, a22 + w * m22
            r1, r2 = r1 + w * (m11 * px + m12 * py), r2 + w * (m12 * px + m22 * py)
        end
    end
    local det = a11 * a22 - a12 * a12
    if det <= 1e-12 then return nil end
    return (a22 * r1 - a12 * r2) / det, (a11 * r2 - a12 * r1) / det, sqrt((a11 + a22) / det)
end

function Set:Meet(trackX, trackY, now)
    local used = {}
    for _, l in ipairs(self.list) do
        local walkedX, walkedY = trackX - l.tx, trackY - l.ty
        if now - l.t <= AGE and walkedX * walkedX + walkedY * walkedY <= WALKED * WALKED then
            l.px, l.py = l.x + walkedX, l.y + walkedY
            used[#used + 1] = l
        end
    end
    while #used >= 3 do
        local lo, hi, base = 0, 0, atan2(used[1].ly, used[1].lx)
        for _, l in ipairs(used) do
            local d = Wrap(atan2(l.ly, l.lx) - base)
            lo, hi = min(lo, d), max(hi, d)
        end
        if hi - lo < SPREAD then return nil end
        local held, hx, hy, doubt = {}, nil, nil, nil
        for _ = 1, 4 do
            hx, hy, doubt = Solve(used, held)
            if not hx then return nil end
            local changed = false
            for i, l in ipairs(used) do
                local ahead = (hx - l.px) * l.lx + (hy - l.py) * l.ly
                local h = (ahead < 0 and 0) or (ahead > l.reach and l.reach) or nil
                if h ~= held[i] then held[i], changed = h, true end
            end
            if not changed then break end
        end
        local worst, at = 0, nil
        for i, l in ipairs(used) do
            local ahead = held[i] or ((hx - l.px) * l.lx + (hy - l.py) * l.ly)
            local dx, dy = hx - l.px - ahead * l.lx, hy - l.py - ahead * l.ly
            local miss = (dx * dx + dy * dy) * l.w
            if miss > worst then worst, at = miss, i end
        end
        if worst <= OUT * OUT then return hx, hy, doubt end
        table.remove(used, at)
    end
    return nil
end
