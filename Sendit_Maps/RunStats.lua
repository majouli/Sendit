--[[
  RunStats: time, gold and experience of an instance run, kept in the run record of Kills (a new run
  starts them anew). Time counts only while inside (run.spent + since run.since) and stops for good when
  every boss of the map is down; gold and experience count what came in while inside (spending takes
  nothing away). A run.since left by a crash is dropped (its end is unknown).
  RunStats.Get(id) -> { seconds, gold (copper), xp, done, running } | nil (no run of that instance yet)
  RunStats.OnChange(fn)  after gold, experience or the bosses changed
]]
local _, ns = ...
local RunStats = {}
ns.RunStats = RunStats

local listeners = {}
local money, xp, xpMax, level  -- the last readings while inside
local active  -- the instance whose run.since this session set

local function Plain(v) return v ~= nil and not (issecretvalue and issecretvalue(v)) and type(v) == "number" end

local function Changed() for _, fn in ipairs(listeners) do pcall(fn) end end

function RunStats.OnChange(fn) listeners[#listeners + 1] = fn end

local function Read(fn, ...)
    local ok, v = pcall(fn, ...)
    return ok and Plain(v) and v or nil
end

-- every boss of the map down: the clock stops
local function AllDown(id, run)
    local pins = ns.Spots.Of(id, "boss")
    if not pins or #pins == 0 then return false end
    local svc = Sendit.Service("dungeons")
    for _, b in ipairs(pins) do
        local info = svc and svc.Boss and svc.Boss(b.npc)
        if not (info and info.rare) and not ns.Kills.Killed(id, info and info.enc, b.npc) then return false end
    end
    return true
end

-- the time inside so far goes into run.spent
local function Close(run)
    if run and run.since then
        run.spent = (run.spent or 0) + math.max(0, time() - run.since)
        run.since = nil
    end
end

local function Finish(id, run)
    if run.ended or not AllDown(id, run) then return end
    Close(run)
    run.ended = time()
end

local function Start()
    local id, run = ns.Kills.Current()
    money, xp, xpMax, level = Read(GetMoney), Read(UnitXP, "player"), Read(UnitXPMax, "player"), Read(UnitLevel, "player")
    if active and active ~= id then Close(ns.Kills.Peek(active)) end
    if not run then
        active = nil
        return
    end
    if not run.started then run.started, run.spent, run.gold, run.xp = time(), 0, 0, 0 end
    if active ~= id then run.since = nil end  -- one from an earlier session
    active = id
    if not run.ended and not run.since then run.since = time() end
    Finish(id, run)
end

local function Money()
    local _, run = ns.Kills.Current()
    local now = Read(GetMoney)
    if run and run.started and now and money and now > money then run.gold = (run.gold or 0) + now - money end
    money = now or money
    Changed()
end

local function Experience()
    local _, run = ns.Kills.Current()
    local now, nowLevel = Read(UnitXP, "player"), Read(UnitLevel, "player")
    if run and run.started and now and xp then
        local gain = now - xp
        if nowLevel and level and nowLevel > level and xpMax then gain = xpMax - xp + now end  -- a level up
        if gain > 0 then run.xp = (run.xp or 0) + gain end
    end
    xp, level, xpMax = now or xp, nowLevel or level, Read(UnitXPMax, "player") or xpMax
    Changed()
end

function RunStats.Get(id)
    local run = ns.Kills.Peek(id)
    if not (run and run.started) then return nil end
    local running = run.since ~= nil and active == id
    return { seconds = (run.spent or 0) + (running and math.max(0, time() - run.since) or 0), gold = run.gold or 0,
        xp = run.xp or 0, done = run.ended ~= nil, running = running }
end

-- Kills tells of entering and leaving too (after it knows where the player is): no own entering event
ns.Kills.OnChange(function()
    local id, run = ns.Kills.Current()
    if id ~= active or (run and not run.started) then Start() end  -- moved, or a new run of this instance
    if run and run.started then Finish(id, run) end
    Changed()
end)

local events = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_LEAVING_WORLD", "PLAYER_MONEY", "PLAYER_XP_UPDATE" }) do events:RegisterEvent(e) end
events:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_LEAVING_WORLD" then  -- logout, reload, a loading screen
        if active then Close(ns.Kills.Peek(active)) end
        active = nil
    elseif event == "PLAYER_MONEY" then
        Money()
    else
        Experience()
    end
end)
