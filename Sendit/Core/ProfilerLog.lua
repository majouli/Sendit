--[[
  ProfilerLog: the System page's history - while switched on (account: ns.db.perfLog.on), also with the page closed,
  a measuring pass (Profiler, a few addons a frame) every PASS seconds: an addon whose count of frames over 50 ms
  grew is a stutter, written with where it happened (zone, sub zone, the boss fight going on); every MINUTE the
  costliest addons (TOP), the frame rate, the addons' share and memory. Kept KEEP seconds back (SenditLogDB.perf,
  written on logout / reload).
  ProfilerLog.On() / SetOn(on);  ProfilerLog.Stutters() -> { { t, addon, title, count, zone, boss }, ... } newest first;
  ProfilerLog.Minutes() -> { { t, fps, share, mem, zone, boss, top = { { addon, title, cpu }, ... } }, ... } newest
  first;  ProfilerLog.Clear();  ProfilerLog.OnChange(fn)
]]
local _, ns = ...
local ProfilerLog = {}
ns.ProfilerLog = ProfilerLog
local Profiler, Safe = ns.Profiler, ns.Safe

local PASS, MINUTE, PER_FRAME = 15, 60, 25
local TOP, KEEP = 5, 2 * 3600
local listeners = {}
local before = {}           -- addon -> frames over 50 ms at the last pass
local boss                  -- the encounter going on

local function Store()
    if type(SenditLogDB) ~= "table" then SenditLogDB = {} end
    local p = SenditLogDB.perf
    if type(p) ~= "table" then
        p = { stutters = {}, minutes = {} }
        SenditLogDB.perf = p
    end
    return p
end

local function Settings()
    local db = ns.db or {}
    db.perfLog = db.perfLog or {}
    return db.perfLog
end

function ProfilerLog.On() return Settings().on == true end
function ProfilerLog.OnChange(fn) listeners[#listeners + 1] = fn end
local function Changed() for _, fn in ipairs(listeners) do pcall(fn) end end

local function Where()
    local zone = Safe.Plain(Safe.Call(_G["GetRealZoneText"]), "string") or ""
    local sub = Safe.Plain(Safe.Call(_G["GetSubZoneText"]), "string") or ""
    return sub ~= "" and sub ~= zone and (zone .. ", " .. sub) or zone
end

local function Trim(list, now)
    while #list > 0 and now - (list[1].t or 0) > KEEP do table.remove(list, 1) end
end

-- a finished pass: the stutters since the last, now and then the minute
local lastMinute = 0
local function Take(result)
    local now, store = time(), Store()
    local where = Where()
    for _, r in ipairs(result.rows) do
        local count = r.over[50]
        if count then
            local was = before[r.name]
            if was and count > was then
                store.stutters[#store.stutters + 1] = { t = now, addon = r.name, title = r.title, count = count - was,
                    zone = where, boss = boss }
            end
            before[r.name] = count
        end
    end
    if now - lastMinute >= MINUTE then
        lastMinute = now
        local top = {}
        for _, r in ipairs(result.rows) do if r.cpu and r.cpu > 0 then top[#top + 1] = r end end
        table.sort(top, function(a, b) return a.cpu > b.cpu end)
        local keep = {}
        for i = 1, math.min(TOP, #top) do keep[i] = { addon = top[i].name, title = top[i].title, cpu = top[i].cpu } end
        local t = result.total
        store.minutes[#store.minutes + 1] = { t = now, fps = t.fps, share = t.share, mem = t.mem, zone = where,
            boss = boss, top = keep }
    end
    Trim(store.stutters, now)
    Trim(store.minutes, now)
    Changed()
end

local runner = CreateFrame("Frame")
runner:Hide()
local since, pass = PASS, nil
runner:SetScript("OnUpdate", function(_, elapsed)
    if pass then
        if pass:Step(PER_FRAME) then
            local done = pass
            pass = nil
            Take(done.result)
        end
        return
    end
    since = since + elapsed
    if since >= PASS then
        since = 0
        pass = Profiler.Pass(true)
    end
end)
runner:RegisterEvent("ENCOUNTER_START")
runner:RegisterEvent("ENCOUNTER_END")
runner:SetScript("OnEvent", function(_, event, _, name)
    boss = event == "ENCOUNTER_START" and Safe.Plain(name, "string") or nil
end)

function ProfilerLog.SetOn(on)
    Settings().on = on == true
    before, pass, since = {}, nil, PASS
    runner:SetShown(on == true and Profiler.Has().cpu)
    Changed()
end

local function Newest(list)
    local out = {}
    for i = #list, 1, -1 do out[#out + 1] = list[i] end
    return out
end

function ProfilerLog.Stutters() return Newest(Store().stutters) end
function ProfilerLog.Minutes() return Newest(Store().minutes) end

function ProfilerLog.Clear()
    local store = Store()
    store.stutters, store.minutes = {}, {}
    Changed()
end

ns.OnReady(function() if ProfilerLog.On() then ProfilerLog.SetOn(true) end end)
