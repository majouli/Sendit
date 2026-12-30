--[[
  Journal: every run of an instance (SenditMapsJournal, account-wide, newest first, at most KEEP), one entry per run
  (key: instance and start), updated when the run comes back. A run here is one group's: when the group changes (less
  than half of it stays, or the player goes solo / joins one) a new run starts in the same instance copy - its time,
  gold, experience and bosses counted from there (run.seg: the baseline and the group of the part going on).
    { key, id, zone (with its wings where the instance has them), char, t (started), seconds, gold (copper), xp, reals, max
      (true: the player was at the top level - no xp to show), bosses = { npc, ... } killed, down / total (the
      bosses a run needs - BossTally - of the wings visited: down, all), state, group = { { name, class (file), level, role, seen (s in the group) }, ... }, gone (players there
      only a little while) }
  Wings visited: the wings of the bosses killed; a run without a kill there: the wing the player stood in most (RunWing,
  each EVERY s) - the way into one wing may lead through another (Blackrock Spire's upper through the lower).
  The group: who was in it each EVERY s inside (seen); the card shows those there most of the run, the rest as a count.
  state: "done" every boss it needs down; "closed" over without all of them - another instance entered, the instance reset, or
  the client's reset of an empty instance (Kills ends the run after 30 min away); "open" left, may go on (shown, not
  kept yet); "live" the player is in it.
  The group is gathered while inside: everyone seen in it (each roster change, read out of combat only - names and
  levels may come secret then), kept in the part going on (run.seg.group).
  Journal.Entries() -> the runs kept, the open ones and the one going on, newest first; a run of less than BRIEF s
  without a boss down (only in and out) is neither kept nor shown, but the one going on. A kept run not complete is
  counted again (BossTally changes: a boss found optional later) where the instance has no wings to tell apart.
  Journal.Visits(id) -> times kept for that instance, its newest entry | nil;  Journal.OnChange(fn)
  Journal.Store(id, run) (Kills.OnEnd; tests);  Journal.Look() (each EVERY s inside; tests)
  Journal.Delete(key) the run gone from the Journal for good (one going on or left too: it stays hidden, SenditMapsJournal.hidden)
]]
local _, ns = ...
local Journal = {}
ns.Journal = Journal

local KEEP = 500
local EVERY = 20     -- s between two looks at the group and the wing while inside
local MOST = 0.25    -- of the longest time anyone was in the group: less is a passer-by
local BRIEF = 180    -- s inside without a boss down: only in and out, no run
local Plain, Call, Bool = Sendit.Safe.Plain, Sendit.Safe.Call, Sendit.Safe.Bool
local listeners = {}

local function Changed() for _, fn in ipairs(listeners) do pcall(fn) end end
function Journal.OnChange(fn) listeners[#listeners + 1] = fn end

local function Db()
    SenditMapsJournal = type(SenditMapsJournal) == "table" and SenditMapsJournal or {}
    SenditMapsJournal.runs = type(SenditMapsJournal.runs) == "table" and SenditMapsJournal.runs or {}
    SenditMapsJournal.hidden = type(SenditMapsJournal.hidden) == "table" and SenditMapsJournal.hidden or {}
    return SenditMapsJournal.runs, SenditMapsJournal.hidden
end

function Journal.Delete(key)
    local list, hidden = Db()
    for i = #list, 1, -1 do if list[i].key == key then table.remove(list, i) end end
    hidden[key] = true
    Changed()
end

local function MaxLevel()
    return Plain(Call(GetMaxPlayerLevel), "number") or 60
end

local function Me()
    local name = Plain(Call(UnitName, "player"), "string")
    local realm = Plain(Call(GetRealmName), "string")
    return name and (realm and realm ~= "" and (name .. "-" .. realm) or name) or nil
end

local function Bosses(run)
    local out = {}
    for npc, on in pairs(type(run.npcs) == "table" and run.npcs or {}) do
        if on then out[#out + 1] = npc end
    end
    for npc, killed in pairs(type(run.hand) == "table" and run.hand or {}) do
        if killed and not (run.npcs and run.npcs[npc]) then out[#out + 1] = npc end
    end
    table.sort(out)
    return out
end

-- the part of a run going on: its baseline and group (an older run: the whole run)
local function Seg(run)
    if type(run.seg) ~= "table" then
        run.seg = { t = run.started, spent0 = 0, gold0 = 0, xp0 = 0, reals0 = 0, npcs0 = {},
            group = type(run.group) == "table" and run.group or {}, wings = type(run.wings) == "table" and run.wings or {} }
        run.group, run.wings = nil, nil
    end
    return run.seg
end

-- a new part from now: the run's totals so far are its baseline
local function NewSeg(id, run, now)
    local stats = ns.RunStats.Get(id)
    local npcs0 = {}
    for _, npc in ipairs(Bosses(run)) do npcs0[npc] = true end
    run.seg = { t = time(), spent0 = stats and stats.seconds or run.spent or 0, gold0 = run.gold or 0, xp0 = run.xp or 0,
        reals0 = run.reals or 0, npcs0 = npcs0, group = {}, wings = {}, now = now }
end

-- a group change ends the part: less than half of the last group stays, or solo <-> group
local function GroupChanged(before, now)
    local nb, nn, both = 0, 0, 0
    for k in pairs(before) do nb = nb + 1; if now[k] then both = both + 1 end end
    for _ in pairs(now) do nn = nn + 1 end
    if nb == 0 and nn == 0 then return false end
    return both * 2 < math.max(nb, nn)
end

-- the group as it is now, into the part going on (merged: whoever was there once stays); tick: EVERY s more seen
local function Gather(tick)
    if InCombatLockdown() then return end
    local id, run = ns.Kills.Current()
    if not run then return end
    local seg = Seg(run)
    if not run.lvl then
        run.lvl = Plain(Call(UnitLevel, "player"), "number")
        run.max = run.lvl ~= nil and run.lvl >= MaxLevel() or nil
    end
    local raid = Bool(Call(IsInRaid))
    local n = Plain(Call(GetNumGroupMembers), "number") or 0
    local units, now, unsure = {}, {}, false
    local unknown = _G["UNKNOWNOBJECT"]  -- the client's name of a member it has not loaded (zoning, far away)
    for i = 1, raid and n or math.max(0, n - 1) do
        local unit = (raid and "raid" or "party") .. i
        local name, realm = Call(UnitName, unit)
        name, realm = Plain(name, "string"), Plain(realm, "string")
        if not name or name == "" or name == unknown then
            unsure = true
        elseif not Bool(Call(UnitIsUnit, unit, "player")) then
            local key = realm and realm ~= "" and (name .. "-" .. realm) or name
            units[key], now[key] = unit, true
        end
    end
    if unsure then return end  -- a member not known yet: no verdict on the group, nothing gathered
    -- a new group counts once it is seen twice in a row (a roster read while people zone in can look new)
    if seg.now and GroupChanged(seg.now, now) and run.started then
        if seg.next and not GroupChanged(seg.next, now) then
            Journal.Store(id, run)  -- the last group's part is over
            NewSeg(id, run, now)
            seg = run.seg
        else
            seg.next = now
            return
        end
    end
    seg.now, seg.next = now, nil
    for key, unit in pairs(units) do
        do
            local _, class = Call(UnitClass, unit)
            local m = seg.group[key] or {}
            m.class = Plain(class, "string") or m.class
            m.level = Plain(Call(UnitLevel, unit), "number") or m.level
            local role = Plain(Call(UnitGroupRolesAssigned, unit), "string")
            if role and role ~= "NONE" then m.role = role end
            if tick then m.seen = (m.seen or 0) + EVERY end
            seg.group[key] = m
        end
    end
end

-- the wing the player stands in, into the run (instances of wings only)
local function Wing()
    local id, run = ns.Kills.Current()
    local wing = id and ns.RunWing and ns.RunWing.WingHere(id)
    if not wing then return end
    local wings = Seg(run).wings
    wings[wing] = (tonumber(wings[wing]) or 0) + 1
end

-- the wings of a run (stood in, bosses killed) -> set | nil (no wings), and their names
local function Wings(id, run, bosses)
    local svc = Sendit.Service("dungeons")
    local wings, names, all = {}, {}, {}
    for _, b in ipairs(ns.Spots.Of(id, "boss") or {}) do
        local info = svc and svc.Boss and svc.Boss(b.npc)
        if info and info.id then all[info.id] = info.dungeon end
    end
    local n = 0
    for _ in pairs(all) do n = n + 1 end
    if n < 2 then return nil end
    for _, npc in ipairs(bosses) do
        local info = svc and svc.Boss and svc.Boss(npc)
        if info and info.id then wings[info.id] = true end
    end
    if not next(wings) then  -- no kill: the wing stood in most (a saved run of before: each stood in, true)
        local most, best = 0, nil
        for w, looks in pairs(Seg(run).wings) do
            looks = looks == true and math.huge or tonumber(looks) or 0
            if looks > most then most, best = looks, w end
        end
        if best then wings[best] = true end
    end
    for w in pairs(wings) do if all[w] then names[#names + 1] = all[w] end end
    table.sort(names)
    return next(wings) and wings or nil, names
end


local function Entry(id, run, state)
    local live = state == "live"
    -- its time so far, the part inside now too (run.spent grows only on leaving) - when this is the instance's own run
    local stats = ns.Kills.Runs()[id] == run and ns.RunStats.Get(id) or nil
    local seg = Seg(run)
    local all, most = {}, 0
    for name, m in pairs(seg.group) do
        all[#all + 1] = { name = name, class = m.class, level = m.level, role = m.role, seen = m.seen or 0 }
        most = math.max(most, m.seen or 0)
    end
    local group, gone = {}, 0
    for _, m in ipairs(all) do
        if m.seen >= most * MOST then group[#group + 1] = m else gone = gone + 1 end
    end
    table.sort(group, function(a, b) return a.seen > b.seen or a.seen == b.seen and a.name < b.name end)
    local bosses = {}
    for _, npc in ipairs(Bosses(run)) do
        if not seg.npcs0[npc] then bosses[#bosses + 1] = npc end
    end
    local wings, names = Wings(id, run, bosses)
    local set = {}
    for _, npc in ipairs(bosses) do set[npc] = true end
    -- the bosses a run needs (BossTally): of the wings visited, else of the whole map
    local down, total = ns.BossTally.Count(id, function(npc) return set[npc] end, wings)
    if total > 0 and down >= total then state = "done" end
    local zone = ns.Catalog.Name(id) or run.zone
    if names and #names > 0 then zone = table.concat(names, ", ") end
    return { key = id .. ":" .. tostring(seg.t), id = id, zone = zone, char = Me(), gone = gone > 0 and gone or nil,
        t = seg.t, seconds = math.max(0, (stats and stats.seconds or run.spent or 0) - seg.spent0),
        gold = math.max(0, (run.gold or 0) - seg.gold0), xp = math.max(0, (run.xp or 0) - seg.xp0),
        reals = math.max(0, (run.reals or 0) - (seg.reals0 or 0)),
        max = run.max, bosses = bosses, down = down, total = total, group = group, state = state, live = live or nil }
end

-- only in and out: too short and no boss down
local function Brief(e) return (e.seconds or 0) < BRIEF and #(e.bosses or {}) == 0 end

-- a run kept as over (or updated: it came back and is over again)
function Journal.Store(id, run)
    if not (run and run.started) then return end  -- never inside long enough to count
    local list, hidden = Db()
    local e = Entry(id, run, "closed")
    if hidden[e.key] or Brief(e) then return end
    for i, old in ipairs(list) do
        if old.key == e.key then table.remove(list, i) break end
    end
    table.insert(list, 1, e)
    table.sort(list, function(a, b) return (a.t or 0) > (b.t or 0) end)
    for i = #list, KEEP + 1, -1 do list[i] = nil end
    Changed()
end

-- a kept run that missed a boss counted as needed then: counted again by today's tally (one-wing instances only:
-- a kept run does not know the wings it visited)
local function Recount(e)
    if e.state == "done" or not e.id or not ns.BossTally.OneWing(e.id) then return e end
    local set = {}
    for _, npc in ipairs(e.bosses or {}) do set[npc] = true end
    local down, total = ns.BossTally.Count(e.id, function(npc) return set[npc] end)
    e.down, e.total = down, total
    if total > 0 and down >= total then e.state = "done" end
    return e
end

function Journal.Entries()
    local out, kept = {}, {}
    local here, run = ns.Kills.Current()
    if here and run and run.started then out[1] = Entry(here, run, "live") end
    for _, e in ipairs(Db()) do kept[e.key] = true end
    for id, r in pairs(ns.Kills.Runs()) do  -- left, may go on: shown until it is over
        if id ~= here and r.started and not kept[id .. ":" .. tostring(Seg(r).t)] then out[#out + 1] = Entry(id, r, "open") end
    end
    for _, e in ipairs(Db()) do
        if not (out[1] and out[1].live and out[1].key == e.key) then out[#out + 1] = Recount(e) end
    end
    local _, hidden = Db()
    for i = #out, 1, -1 do
        local e = out[i]
        if hidden[e.key] or (not e.live and Brief(e)) then table.remove(out, i) end
    end
    table.sort(out, function(a, b)
        if a.live ~= b.live then return a.live == true end
        return (a.t or 0) > (b.t or 0)
    end)
    return out
end

-- another instance entered: the runs left elsewhere are over (the client keeps an instance 30 min, but a player who
-- went on to another one has finished the last)
local inside
ns.Kills.OnChange(function()
    local here = ns.Kills.Current()
    if here and here ~= inside then
        for id, r in pairs(ns.Kills.Runs()) do
            if id ~= here and r.started then Journal.Store(id, r) end
        end
    end
    inside = here or inside
end)

function Journal.Visits(id)
    local n, last = 0, nil
    for _, e in ipairs(Journal.Entries()) do
        if e.id == id then
            n = n + 1
            last = last or e
        end
    end
    return n, last
end

ns.Kills.OnEnd(function(id, run) Journal.Store(id, run) end)

local events = CreateFrame("Frame")
for _, ev in ipairs({ "GROUP_ROSTER_UPDATE", "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED" }) do events:RegisterEvent(ev) end
ns.Arrival.Also(events)
events:SetScript("OnEvent", function()
    C_Timer.After(1, function() Gather() end)  -- after Kills took the entering
end)
function Journal.Look()
    if not ns.Kills.Current() then return end
    Gather(true)
    Wing()
end
C_Timer.NewTicker(EVERY, Journal.Look)
