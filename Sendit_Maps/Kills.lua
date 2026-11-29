--[[
  Kills: the bosses killed in this run of an instance, per character (SavedVariablesPerCharacter
  SenditMapsKills = { [instance map ID] = { encs = { [encounterID] = true }, npcs = { [npcID] = true },
  left = time the player left } }). Any of these marks a boss:
  - the client's lock of the instance the player is in (GetInstanceLockTimeRemainingEncounter: killed
    bosses by name, also those killed before the addon ran), read on entering and after every kill;
  - a won encounter (ENCOUNTER_END, BOSS_KILL), by its ID and by its name (bosses without an encounter ID
    in the data);
  - a dead boss as target or under the mouse (on targeting or hovering it, when combat ends and DEAD_LATE
    seconds later - unit values can stay secret until then);
  - looting a boss (the loot's source is its corpse: GetLootSourceInfo) - works solo, where the lock keeps
    nothing and not every boss fight sends an encounter.
  Not used: the combat log and its death chat lines (forbidden to addons in this client).
  A run ends when
  - the instance is reset: the client's reset message (in a group only the one who resets gets it), or on
    entering the lock lists the bosses with none killed;
  - a boss of the run is pulled again (ENCOUNTER_START): another copy;
  - the player comes back into a run with every boss down (RunStats' run.ended);
  - the player stayed out longer than EMPTY_RESET (the client resets an empty instance by then; also checked
    while the map shows it from outside); a run left unseen (logout, crash) ends on entering anywhere else;
  - a creature of another copy shows (the copy's ID in its GUID - secret in Forever dungeons; run.uid). A run
    without run.uid but with kills (kept from before run.uid existed) counts as another copy.
  Kills.Killed(id, enc, npc) -> true | nil;  Kills.OnChange(fn);  Kills.Report() -> lines (/maps probe kills)
  Kills.Current() -> instance map ID, its run (the record other run data may join) | nil outside
  Kills.Peek(id) -> that instance's run | nil
]]
local _, ns = ...
local Kills = {}
ns.Kills = Kills

local EMPTY_RESET = 30 * 60  -- seconds
local SYNC_DELAY = 2         -- seconds after entering: the lock is known by then
local DEAD_LATE = 1.5        -- seconds after combat: the target checked once more

local listeners = {}
local inside  -- the instance map ID the player is in

local function Plain(v) return v ~= nil and not (issecretvalue and issecretvalue(v)) end

local function Store()
    if type(SenditMapsKills) ~= "table" then SenditMapsKills = {} end
    return SenditMapsKills
end

local function Run(id)
    local store = Store()
    local run = store[id] or {}
    run.encs, run.npcs = run.encs or {}, run.npcs or {}
    store[id] = run
    return run
end

local function Changed() for _, fn in ipairs(listeners) do pcall(fn) end end

function Kills.OnChange(fn) listeners[#listeners + 1] = fn end

function Kills.Current()
    if not inside then return nil end
    return inside, Run(inside)
end

-- a run of an instance the player is not in: over once the client has reset the empty instance
local function Live(id)
    local store = Store()
    local run = id and store[id]
    if run and id ~= inside and run.left and time() - run.left > EMPTY_RESET then
        store[id] = nil
        return nil
    end
    return run
end

function Kills.Peek(id) return Live(id) end

function Kills.Killed(id, enc, npc)
    local run = Live(id)
    if not run then return nil end
    if enc and enc ~= 0 and run.encs and run.encs[enc] then return true end
    if npc and run.npcs and run.npcs[npc] then return true end
    return nil
end

local function Mark(npc, enc)
    if not inside then return end
    local run, changed = Run(inside), false
    if enc and enc ~= 0 and not run.encs[enc] then run.encs[enc], changed = true, true end
    if npc and not run.npcs[npc] then run.npcs[npc], changed = true, true end
    if changed then Changed() end
end

-- the client's own record of this instance's killed bosses (by name). On entering, a record that lists the
-- bosses with none killed while the run has kills: a fresh copy (a reset the player did not do) - a new run
local function Sync(entering)
    local lock, encounter = _G["GetInstanceLockTimeRemaining"], _G["GetInstanceLockTimeRemainingEncounter"]
    local svc = Sendit.Service("dungeons")
    if not (inside and lock and encounter and svc and svc.BossByName) then return end
    local ok, _, _, total, done = pcall(lock)
    if not ok or not Plain(total) or type(total) ~= "number" then return end
    local run = Store()[inside]
    if entering and total > 0 and Plain(done) and done == 0 and run
        and (next(run.encs or {}) or next(run.npcs or {})) then
        Store()[inside] = nil
        Run(inside)
        Changed()
    end
    for i = 1, total do
        local ok2, name, _, killed = pcall(encounter, i)
        if ok2 and Plain(name) and killed == true then
            local npc = svc.BossByName(inside, name)
            if npc then Mark(npc) end
        end
    end
end

-- a client text like "%s dies." as a pattern capturing the %s (nil without the text)
local function Pattern(global)
    local text = _G[global]
    if type(text) ~= "string" then return nil end
    return "^" .. text:gsub("([%(%)%.%%%+%-%*%?%[%]%^%$])", "%%%1"):gsub("%%%%s", "(.+)") .. "$"
end

local GLOBALS = { reset = "INSTANCE_RESET_SUCCESS" }
local patterns = {}
local function Patterns()
    for key, global in pairs(GLOBALS) do patterns[key] = patterns[key] or Pattern(global) end
    return patterns
end

local function NpcOf(guid)
    if not (Plain(guid) and type(guid) == "string") then return nil end
    local kind, npc = guid:match("^(%a+)%-%d+%-%d+%-%d+%-%d+%-(%d+)%-")
    if kind ~= "Creature" and kind ~= "Vehicle" then return nil end
    return tonumber(npc)
end

-- a creature's instance copy: map ID, copy ID (nil for anything else)
local function CopyOf(guid)
    if not (Plain(guid) and type(guid) == "string") then return nil end
    local kind, map, uid = guid:match("^(%a+)%-%d+%-%d+%-(%d+)%-(%d+)%-")
    if kind ~= "Creature" and kind ~= "Vehicle" then return nil end
    return tonumber(map), uid
end

-- a unit of this instance names its copy: another copy than the run's starts a new run
local function Seen(unit)
    if not inside then return end
    local ok, guid = pcall(UnitGUID, unit)
    local map, uid = CopyOf(ok and guid)
    if map ~= inside or not uid then return end
    local store = Store()
    local run = store[inside]
    if run and run.uid == uid then return end
    if run and (run.uid or next(run.encs or {}) or next(run.npcs or {})) then  -- another copy
        store[inside] = nil
        run = Run(inside)
        run.uid = uid
        return Changed()
    end
    Run(inside).uid = uid
end

-- the loot window's sources: a boss's corpse marks the boss
local function Looted()
    local count, source = _G["GetNumLootItems"], _G["GetLootSourceInfo"]
    local svc = Sendit.Service("dungeons")
    if not (inside and count and source and svc and svc.Boss) then return end
    local ok, n = pcall(count)
    for slot = 1, (ok and Plain(n) and n or 0) do
        local ok2, guid = pcall(source, slot)
        local npc = ok2 and NpcOf(guid)
        if npc and svc.Boss(npc) then Mark(npc) end
    end
end

-- the won encounter's boss by its name
local function Won(name)
    local svc = Sendit.Service("dungeons")
    local npc = inside and Plain(name) and svc and svc.BossByName and svc.BossByName(inside, name)
    if npc then Mark(npc) end
end

-- the unit is a dead boss (unit values can be secret: then nothing)
local function DeadUnit(unit)
    local svc = Sendit.Service("dungeons")
    if not (inside and svc and svc.Boss) then return end
    local ok, dead = pcall(UnitIsDead, unit)
    if not (ok and Plain(dead) and dead == true) then return end
    local ok2, guid = pcall(UnitGUID, unit)
    local npc = ok2 and NpcOf(guid)
    if npc and svc.Boss(npc) then Mark(npc) end
end

local events = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "ENCOUNTER_START", "ENCOUNTER_END", "BOSS_KILL", "CHAT_MSG_SYSTEM", "LOOT_OPENED",
    "PLAYER_TARGET_CHANGED", "PLAYER_REGEN_ENABLED", "UPDATE_MOUSEOVER_UNIT", "NAME_PLATE_UNIT_ADDED" }) do
    events:RegisterEvent(e)
end
events:SetScript("OnEvent", function(_, event, a, b, _, _, success)
    local store = Store()
    if event == "PLAYER_ENTERING_WORLD" then
        local here = ns.Catalog.Here()
        if inside and inside ~= here and store[inside] then store[inside].left = time() end
        for id, kept in pairs(store) do  -- left unseen (logout, crash): when is unknown, the run is over
            if id ~= here and type(kept) == "table" and not kept.left then store[id] = nil end
        end
        inside = here
        local run = here and store[here]
        if run and run.left and (time() - run.left > EMPTY_RESET or run.ended) then store[here] = nil end
        if here and store[here] then store[here].left = nil end
        C_Timer.After(SYNC_DELAY, function() Sync(true) end)
        Changed()
    elseif event == "ENCOUNTER_START" then  -- a boss of this run pulled again: another copy
        local run = inside and Store()[inside]
        local svc = Sendit.Service("dungeons")
        local npc = Plain(b) and svc and svc.BossByName and svc.BossByName(inside, b)
        if run and ((Plain(a) and a ~= 0 and run.encs[a]) or (npc and run.npcs[npc])) then
            store[inside] = nil
            Run(inside)
            Changed()
        end
    elseif event == "LOOT_OPENED" then
        Looted()
    elseif event == "ENCOUNTER_END" then
        if Plain(a) and Plain(success) and success == 1 then
            Mark(nil, a)
            Won(b)
        end
        C_Timer.After(SYNC_DELAY, Sync)
    elseif event == "BOSS_KILL" then
        if Plain(a) then Mark(nil, a) end
        Won(b)
        C_Timer.After(SYNC_DELAY, Sync)
    elseif event == "PLAYER_TARGET_CHANGED" then
        Seen("target")
        DeadUnit("target")
    elseif event == "PLAYER_REGEN_ENABLED" then
        DeadUnit("target")
        C_Timer.After(DEAD_LATE, function() DeadUnit("target") end)
    elseif event == "UPDATE_MOUSEOVER_UNIT" then
        Seen("mouseover")
        DeadUnit("mouseover")
    elseif event == "NAME_PLATE_UNIT_ADDED" then
        if Plain(a) and type(a) == "string" then Seen(a) end
    elseif event == "CHAT_MSG_SYSTEM" then
        local pattern = Patterns().reset
        if not (pattern and Plain(a) and type(a) == "string" and a:match(pattern)) then return end
        -- a reset only happens from outside: every run but the one the player is in ends
        for id in pairs(store) do if id ~= inside then store[id] = nil end end
        Changed()
    end
end)

-- what the client says about this instance's lock, and what is marked (for /maps probe kills)
function Kills.Report()
    local out = { "inside: " .. tostring(inside) }
    local lock, encounter = _G["GetInstanceLockTimeRemaining"], _G["GetInstanceLockTimeRemainingEncounter"]
    if lock then
        local ok, left, previous, total, done = pcall(lock)
        out[#out + 1] = ("lock: ok=%s left=%s previous=%s total=%s done=%s"):format(tostring(ok), tostring(left),
            tostring(previous), tostring(total), tostring(done))
        for i = 1, (ok and type(total) == "number" and total or 0) do
            local ok2, name, _, killed = pcall(encounter, i)
            out[#out + 1] = ("  %d %s killed=%s"):format(i, tostring(ok2 and name), tostring(ok2 and killed))
        end
    else
        out[#out + 1] = "lock: no API"
    end
    local run = inside and Store()[inside]
    local encs, npcs = {}, {}
    for k in pairs(run and run.encs or {}) do encs[#encs + 1] = k end
    for k in pairs(run and run.npcs or {}) do npcs[#npcs + 1] = k end
    for _, unit in ipairs({ "target", "mouseover" }) do
        local ok, dead = pcall(UnitIsDead, unit)
        local ok2, guid = pcall(UnitGUID, unit)
        out[#out + 1] = ("%s: dead=%s guid=%s"):format(unit, ok and (Plain(dead) and tostring(dead) or "secret") or "error",
            ok2 and (Plain(guid) and tostring(guid) or "secret") or "error")
    end
    out[#out + 1] = "marked encounters: " .. table.concat(encs, ", ") .. " | npcs: " .. table.concat(npcs, ", ")
    return out
end
