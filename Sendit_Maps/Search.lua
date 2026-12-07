--[[
  Search: the Locator's search for the head when it has none it is sure of - a grid over an area (CELL yards,
  PITCHES) scored by how well every marker fits a camera there (its yaw from the markers in view or on the top row:
  their direction turned by how far across the screen they show; else eight yaws round the circle), then the best
  TRIES fitted (the Locator's explain) and the first that explains the readings taken. A few milliseconds a frame.
  Search.New(view, readings, area { x, y, z, halfX, halfY, tall }, boom) -> search
  search:Step(explain(q, opts) -> fit, rms, told, doubt, kept, accept(fit, rms, doubt, kept) -> taken?) -> done
    done: true when it found one or tried every candidate; false: call again next frame
]]
local _, ns = ...
local Search = {}
ns.Search = Search

local CELL = 150
local PITCHES = { -0.17, 0, 0.17, 0.35, 0.52, 0.7, 0.87, 1.05, 1.22 }
local TRIES = 6
local CLIP = 150         -- pixels: a marker this far off counts no worse
local BUDGET = 3         -- milliseconds a frame
local atan2 = math.atan2 or math.atan
local cos, sin, min, max = math.cos, math.sin, math.min, math.max

local Hunt = {}
Hunt.__index = Hunt

local function Clock() return debugprofilestop and debugprofilestop() or 0 end

-- mean clipped squared misfit (pixels) of every marker for a camera at c looking at yaw, pitch
local function Fits(v, readings, c, yaw, pitch)
    local sum = 0
    for _, r in ipairs(readings) do
        local mx, my = ns.Sight.Mark(v, c, yaw, pitch, r)
        sum = sum + min((mx - r.sx) ^ 2 + (my - r.sy) ^ 2, CLIP * CLIP)
    end
    return sum / #readings
end

local function Score(v, readings, x, y, z, pitch)
    local sx, sy = 0, 0
    for _, r in ipairs(readings) do
        if r.sx > v.m + 1 and r.sx < v.w - v.m - 1 and r.sy > v.m + 1 then  -- in view or on the top row
            local yaw = atan2(r[2] - y, r[1] - x) + atan2((r.sx - v.w / 2) / v.f, 1)
            local wgt = r.weight or 1
            sx, sy = sx + wgt * cos(yaw), sy + wgt * sin(yaw)
        end
    end
    local c = { x, y, z }
    if sx ~= 0 or sy ~= 0 then
        local yaw = atan2(sy, sx)
        return Fits(v, readings, c, yaw, pitch), yaw
    end
    local best, bestYaw
    for k = 0, 7 do
        local yaw = k * math.pi / 4
        local e = Fits(v, readings, c, yaw, pitch)
        if not best or e < best then best, bestYaw = e, yaw end
    end
    return best, bestYaw
end

function Search.New(view, readings, area, boom)
    return setmetatable({ v = view, readings = readings, area = area, boom = boom, cell = 0, tries = {}, at = 0,
        nx = max(1, math.ceil(2 * area.halfX / CELL)), ny = max(1, math.ceil(2 * area.halfY / CELL)) }, Hunt)
end

function Hunt:Step(explain, accept)
    local began, area, v = Clock(), self.area, self.v
    while self.cell < self.nx * self.ny do
        if debugprofilestop and Clock() - began > BUDGET then return false end
        local i, j = math.floor(self.cell / self.ny) + 1, self.cell % self.ny + 1
        self.cell = self.cell + 1
        local x = area.x + area.halfX * ((2 * i - 1) / self.nx - 1)
        local y = area.y + area.halfY * ((2 * j - 1) / self.ny - 1)
        for _, pitch in ipairs(PITCHES) do
            local score, yaw = Score(v, self.readings, x, y, area.z, pitch)
            local tries, at = self.tries, #self.tries + 1
            for k = 1, #tries do if score < tries[k].score then at = k break end end
            if at <= TRIES then
                table.insert(tries, at, { score = score, x = x, y = y, yaw = yaw, pitch = pitch })
                tries[TRIES + 1] = nil
            end
        end
    end
    local boom = self.boom
    while self.at < #self.tries do
        if debugprofilestop and self.at > 0 and Clock() - began > BUDGET then return false end
        self.at = self.at + 1
        local t = self.tries[self.at]
        -- the cell is the camera: the head lies ahead of it on the boom
        local cp = cos(t.pitch)
        local q = { t.x + boom * cp * cos(t.yaw), t.y + boom * cp * sin(t.yaw), area.z - boom * sin(t.pitch), t.yaw, t.pitch, 0, 0 }
        local fit, rms, told, doubt, kept = explain(q, { boom = boom,
            prior = { x = area.x, y = area.y, z = area.z, flat = max(area.halfX, area.halfY), tall = area.tall } })
        local inside = math.abs(fit[1] - area.x) <= area.halfX + 100 and math.abs(fit[2] - area.y) <= area.halfY + 100
        if inside and accept(fit, rms, doubt, kept, told) then return true end
    end
    return true
end

Search.CELL = CELL
