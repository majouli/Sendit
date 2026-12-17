--[[
  Profiler: what the loaded addons cost, for the System page - the client's own addon profiler (C_AddOnProfiler:
  time per frame without the script profiling CVar) and its memory count (GetAddOnMemoryUsage), the frame rate and
  latency. Every read goes through Sendit.Safe; a source the client lacks reports nil (its column then shows none).
  Profiler.Has() -> { cpu = bool, memory = bool }
  Profiler.Pass([quiet]) -> pass (quiet: kept out of the History);  pass:Step(n) -> done (n more addons measured: a frame never measures them all - with
    150 addons that ran too long);  pass.result = { rows = { row, ... }, total = {...} }; row = { name, title, sendit,
    cpu (ms a frame, the last 60 frames), share (% of the frame), peak (ms), over = { [50] = frames over 50 ms since
    start }, mem (KB, as last counted) }; total = { cpu, app (the whole frame, ms), share, mem, fps, home, world (ms) }
  Profiler.CountMemory() every addon's memory counted anew (costly: a frame of its own, now and then)
  Profiler.Sample(memory) -> result: every addon at once (tests);  Profiler.Details(name) -> { session, boss (the
    last encounter's), over = { [5], [50], [100], [500] } } for one addon's tooltip
  Profiler.Of(name) -> { cpu, peak, mem } one addon now
  Profiler.History(key) -> the last HISTORY totals of "share" / "mem" / "fps" (oldest first)
  Profiler.Level(kind, value) -> 0 fine, 1 high, 2 too high;  Profiler.Heat(kind, value) -> 0..1 (cpu / mem / spikes)
]]
local _, ns = ...
local Profiler = {}
ns.Profiler = Profiler
local Safe = ns.Safe

local HISTORY = 60
-- warn / too high: ms a frame, KB, frames over 50 ms since start
local LIMITS = { cpu = { 1, 5 }, mem = { 50 * 1024, 150 * 1024 }, spikes = { 1, 10 } }
Profiler.LIMITS = LIMITS
local METRIC = {  -- Enum.AddOnProfilerMetric (the documented values where the enum is missing)
    recent = 1, session = 0, boss = 2, peak = 4, [5] = 6, [50] = 8, [100] = 9, [500] = 10,
}

local history = { share = {}, mem = {}, fps = {} }
local lastMem = {}  -- addon -> KB (kept between memory counts)

local function Api() return _G["C_AddOnProfiler"] end

local function Metric(fn, ...)
    return Safe.Plain(Safe.Call(fn, ...), "number")
end

function Profiler.Has()
    local api = Api()
    local cpu = api ~= nil and api.GetAddOnMetric ~= nil and Safe.Call(api.IsEnabled) ~= false
    return { cpu = cpu, memory = _G["GetAddOnMemoryUsage"] ~= nil }
end

local function Enum(key)
    local e = _G["Enum"] and _G["Enum"].AddOnProfilerMetric
    local names = { recent = "RecentAverageTime", session = "SessionAverageTime", boss = "EncounterAverageTime",
        peak = "PeakTime", [5] = "CountTimeOver5Ms", [50] = "CountTimeOver50Ms", [100] = "CountTimeOver100Ms",
        [500] = "CountTimeOver500Ms" }
    return e and e[names[key]] or METRIC[key]
end

local function Title(name, title)
    title = Safe.Plain(title, "string") or name
    return (title:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", ""))
end

local function Push(list, value)
    list[#list + 1] = value or 0
    if #list > HISTORY then table.remove(list, 1) end
end

-- the memory of every loaded addon counted anew: costly with many addons - call it in a frame of its own
function Profiler.CountMemory()
    if not Profiler.Has().memory then return end
    Safe.Call(_G["UpdateAddOnMemoryUsage"])
    local addons = _G["C_AddOns"] or {}
    for i = 1, Safe.Plain(Safe.Call(addons.GetNumAddOns), "number") or 0 do
        local name = Safe.Plain((Safe.Call(addons.GetAddOnInfo, i)), "string")
        if name and Safe.Call(addons.IsAddOnLoaded, i) == true then lastMem[name] = Metric(_G["GetAddOnMemoryUsage"], name) end
    end
end

local Pass = {}
Pass.__index = Pass

-- n more addons measured (what the table shows: CPU now, peak, stutters; memory as last counted) -> done
function Pass:Step(n)
    local api, addons, has = Api(), _G["C_AddOns"] or {}, self.has
    local last = math.min(self.count, self.i + n - 1)
    for i = self.i, last do
        local name, title = Safe.Call(addons.GetAddOnInfo, i)
        name = Safe.Plain(name, "string")
        if name and Safe.Call(addons.IsAddOnLoaded, i) == true then
            local r = { name = name, title = Title(name, title), sendit = name:find("^Sendit") ~= nil, over = {} }
            if has.cpu then
                r.cpu = Metric(api.GetAddOnMetric, name, Enum("recent"))
                r.peak = Metric(api.GetAddOnMetric, name, Enum("peak"))
                r.over[50] = Metric(api.GetAddOnMetric, name, Enum(50))
            end
            if has.memory then r.mem = lastMem[name] end
            self.rows[#self.rows + 1] = r
        end
    end
    self.i = last + 1
    if self.i <= self.count then return false end
    self:Finish()
    return true
end

function Pass:Finish()
    local api, rows, total = Api(), self.rows, {}
    if self.has.cpu then
        total.cpu = Metric(api.GetOverallMetric, Enum("recent"))
        total.app = Metric(api.GetApplicationMetric, Enum("recent"))
        if total.cpu and total.app and total.app > 0 then total.share = total.cpu / total.app * 100 end
        for _, r in ipairs(rows) do
            if r.cpu and total.app and total.app > 0 then r.share = r.cpu / total.app * 100 end
        end
    end
    if self.has.memory then
        local sum = 0
        for _, r in ipairs(rows) do sum = sum + (r.mem or 0) end
        total.mem = sum
    end
    total.fps = Metric(_G["GetFramerate"])
    local _, _, home, world = Safe.Call(_G["GetNetStats"])
    total.home, total.world = Safe.Plain(home, "number"), Safe.Plain(world, "number")
    if not self.quiet then  -- the page's last minute; the log's passes stay out of it
        Push(history.share, total.share)
        Push(history.mem, total.mem)
        Push(history.fps, total.fps)
    end
    self.result = { rows = rows, total = total }
end

-- a measuring pass over the loaded addons, a few at a time (pass:Step(n) -> done; then pass.result)
function Profiler.Pass(quiet)
    local addons = _G["C_AddOns"] or {}
    return setmetatable({ i = 1, rows = {}, has = Profiler.Has(), quiet = quiet,
        count = Safe.Plain(Safe.Call(addons.GetNumAddOns), "number") or 0 }, Pass)
end

-- every addon at once (memory: counted anew first)
function Profiler.Sample(memory)
    if memory then Profiler.CountMemory() end
    local pass = Profiler.Pass()
    pass:Step(math.huge)
    return pass.result
end

-- one addon's measures beyond the table's, for its tooltip
function Profiler.Details(name)
    local api, out = Api(), { over = {} }
    if not Profiler.Has().cpu then return out end
    out.session = Metric(api.GetAddOnMetric, name, Enum("session"))
    out.boss = Metric(api.GetAddOnMetric, name, Enum("boss"))
    for _, ms in ipairs({ 5, 50, 100, 500 }) do out.over[ms] = Metric(api.GetAddOnMetric, name, Enum(ms)) end
    return out
end

function Profiler.History(key) return history[key] or {} end

-- one addon now: CPU (ms a frame), its peak, its memory (KB, as last counted)
function Profiler.Of(name)
    local api, has = Api(), Profiler.Has()
    local out = {}
    if has.cpu then
        out.cpu = Metric(api.GetAddOnMetric, name, Enum("recent"))
        out.peak = Metric(api.GetAddOnMetric, name, Enum("peak"))
    end
    if has.memory then out.mem = lastMem[name] or Metric(_G["GetAddOnMemoryUsage"], name) end
    return out
end

function Profiler.Level(kind, value)
    local l = LIMITS[kind]
    if not (l and value) then return 0 end
    return value >= l[2] and 2 or value >= l[1] and 1 or 0
end

-- how warm a cell is: rising to the "too high" mark
function Profiler.Heat(kind, value)
    local l = LIMITS[kind]
    if not (l and value and value > 0) then return 0 end
    return math.min(1, value / l[2])
end
