--[[
  Kills: the bosses killed in this run of an instance, per character - one small state machine per run,
  fed with typed evidence (KillEvidence reads the client and calls Kills.Apply).

  SavedVariablesPerCharacter SenditMapsKills = { version = 2, [instance map ID] = run }
    run = { encs = { [encounterID] = true }, npcs = { [npcID] = true }, left = time the player left | nil,
            uid = copy key "<server>:<copy>" of the creatures seen, zone = the instance's client name }
    Other modules keep their own fields in a run (RunStats: started, spent, ended, ...); they stay untouched,
    only run.ended is read here. Version 2: older copy keys are dropped (the next creature teaches it again).

  States of a run (its record and where the player is):
    none    no record
    inside  the player is in its instance
    away    the player left it (run.left)
    unseen  no run.left and the player elsewhere: its leaving was missed (logout, crash)
  Evidence -> transition:
    enter X    the previous instance -> away; every unseen run ends, every away run past AWAY_LIMIT ends
               (the client resets an empty instance); X: back into a finished run (run.ended) ends it;
               X -> inside (a new run when it had none)
    lock       killed names mark their bosses; on the entering read a lock that lists bosses with none
               killed ends a run holding kills (someone reset the instance)
    won        an encounter won: its ID and its boss by name are marked
    pulled     an encounter of a boss already killed in this run: another copy - the run ends
    creature   its copy key differs from the run's: another copy - the run ends, the key is learned;
               a dead boss (unit) or a looted boss (corpse) is marked, a loot tells OnLooted
    reset      the client's reset message names an instance: its run ends (never the one the player is in)
  Precedence: the run-ending part of an evidence applies before its marks (the kill lands in the new run);
  marks only add; evidence about the place (lock, won, pulled, creature) counts only inside an instance;
  an away run past AWAY_LIMIT is gone for every reader (Peek), not only on entering.

  Kills.Killed(id, enc, npc) -> true | nil   (by encounter ID, NPC, or the NPC's encounter ID)
  Kills.OnChange(fn)          after a mark, a run ending, and every entering (also outside)
  Kills.OnLooted(fn(id, npc)) a boss's corpse was looted - the player stands at it
  Kills.Current() -> instance map ID, its run (made when missing) | nil outside
  Kills.Peek(id) -> that instance's run | nil
  Kills.Report() -> lines (/maps probe)
  Kills.Apply(kind, evidence)  kinds above; evidence fields in each handler
]]
local _, ns = ...
local Kills = {}
ns.Kills = Kills

local FORMAT = 2
local AWAY_LIMIT = 30 * 60  -- seconds outside after which the client has reset an empty instance

local here, hereZone  -- the instance the player is in (nil outside) and its client name
local changeFns, lootFns = {}, {}

local function Store()
    local store = SenditMapsKills
    if type(store) ~= "table" then
        store = {}
        SenditMapsKills = store
    end
    if store.version ~= FORMAT then
        for _, run in pairs(store) do
            if type(run) == "table" then run.uid = nil end
        end
        store.version = FORMAT
    end
    return store
end

local function Tell(fns, ...)
    for _, fn in ipairs(fns) do
        local ok, err = pcall(fn, ...)
        if not ok and geterrorhandler then geterrorhandler()(err) end
    end
end

local function Dungeons() return Sendit.Service("dungeons") end

local function BossInfo(npc)
    local svc = Dungeons()
    return npc and svc and svc.Boss and svc.Boss(npc) or nil
end

local function NpcByName(id, name)
    local svc = Dungeons()
    return name and svc and svc.BossByName and svc.BossByName(id, name) or nil
end

local function Fold(s) return type(s) == "string" and s:lower():gsub("[%s%p]", "") or nil end

-- the record as stored, its kill sets repaired
local function Record(id)
    local run = id and Store()[id]
    if type(run) ~= "table" then return nil end
    if type(run.encs) ~= "table" then run.encs = {} end
    if type(run.npcs) ~= "table" then run.npcs = {} end
    return run
end

local function Away(run) return type(run.left) == "number" and run.left or nil end

local function End(id, why)
    Store()[id] = nil
    ns.Debug("kills end", id, why)
end

local function Peek(id)
    local run = Record(id)
    if run and id ~= here and Away(run) and time() - Away(run) > AWAY_LIMIT then
        End(id, "away")
        return nil
    end
    return run
end

-- the run of the instance the player is in, made when missing
local function Open()
    local run = Peek(here)
    if not run then
        run = { encs = {}, npcs = {} }
        Store()[here] = run
    end
    run.zone = hereZone or run.zone
    return run
end

local function Holds(run) return next(run.encs) ~= nil or next(run.npcs) ~= nil end

local function Killed(id, enc, npc)
    local run = Peek(id)
    if not run then return nil end
    if type(enc) == "number" and enc ~= 0 and run.encs[enc] then return true end
    if npc then
        if run.npcs[npc] then return true end
        local info = BossInfo(npc)
        if info and type(info.enc) == "number" and info.enc ~= 0 and run.encs[info.enc] then return true end
    end
    return nil
end

local function Mark(run, set, key)
    if key == nil or key == 0 or run[set][key] then return false end
    run[set][key] = true
    return true
end

local Handle = {}

-- e = { id = instance map ID | nil (outside), zone = its client name }
function Handle.enter(e)
    local before, now = here, time()
    here, hereZone = e.id, e.zone
    if before and before ~= here then
        local run = Record(before)
        if run then run.left = now end
    end
    for id, run in pairs(Store()) do
        if type(id) == "number" and id ~= here and type(run) == "table" then
            if not Away(run) then End(id, "unseen")
            elseif now - Away(run) > AWAY_LIMIT then End(id, "away") end
        end
    end
    if not here then return true end
    local run = Record(here)
    if run and Away(run) then
        if now - Away(run) > AWAY_LIMIT then End(here, "away")
        elseif run.ended then End(here, "finished")
        else run.left = nil end
    end
    Open()
    return true
end

-- e = { total = encounters listed, killed = { names }, complete = every row readable, entering = bool }
function Handle.lock(e)
    if not here then return false end
    local run = Open()
    if e.entering and e.complete and e.total > 0 and #e.killed == 0 then
        if not Holds(run) then return false end
        End(here, "lock lists none killed")
        Open()
        return true
    end
    local changed = false
    for _, name in ipairs(e.killed) do
        changed = Mark(run, "npcs", NpcByName(here, name)) or changed
    end
    return changed
end

-- e = { enc = encounter ID | nil, name = encounter name | nil }
function Handle.won(e)
    if not here then return false end
    local run = Open()
    local byId = Mark(run, "encs", e.enc)
    local byName = Mark(run, "npcs", NpcByName(here, e.name))
    return byId or byName
end

-- e = { enc, name } of an encounter starting
function Handle.pulled(e)
    if not here then return false end
    if not Killed(here, e.enc, NpcByName(here, e.name)) then return false end
    End(here, "pulled again")
    Open()
    return true
end

-- e = { npc, map, copy (from its GUID), dead = bool, looted = bool }
function Handle.creature(e)
    if not here then return false end
    local run, changed = Open(), false
    if e.copy and e.map == here then
        if run.uid and run.uid ~= e.copy then
            End(here, "another copy")
            run, changed = Open(), true
        end
        run.uid = e.copy
    end
    if (e.dead or e.looted) and BossInfo(e.npc) then
        changed = Mark(run, "npcs", e.npc) or changed
        if e.looted then Tell(lootFns, here, e.npc) end
    end
    return changed
end

-- every name a reset message may give an instance
local function Names(id, run)
    local names = { [Fold(run.zone) or ""] = true }
    local ok, real = pcall(GetRealZoneText, id)
    if ok and type(real) == "string" then names[Fold(real)] = true end
    names[Fold(ns.Catalog.Name(id)) or ""] = true
    local svc = Dungeons()
    local map = svc and svc.Map and svc.Map(id)
    if map and map.name then names[Fold(map.name)] = true end
    names[""] = nil
    return names
end

-- e = { zone = the instance name in the client's reset message }
function Handle.reset(e)
    local want = Fold(e.zone)
    if not want or want == "" then return false end
    local changed = false
    for id, run in pairs(Store()) do
        if type(id) == "number" and id ~= here and type(run) == "table" and Names(id, run)[want] then
            End(id, "reset")
            changed = true
        end
    end
    return changed
end

function Kills.Apply(kind, e)
    local fn = Handle[kind]
    if not fn then return end
    if fn(e or {}) then Tell(changeFns) end
end

Kills.Killed = Killed
Kills.Peek = Peek

function Kills.OnChange(fn) changeFns[#changeFns + 1] = fn end

function Kills.OnLooted(fn) lootFns[#lootFns + 1] = fn end

function Kills.Current()
    if not here then return nil end
    return here, Open()
end

local function Keys(set, name)
    local out = {}
    for k in pairs(set) do
        local info = name and BossInfo(k)
        out[#out + 1] = tostring(k) .. (info and info.name and (" " .. info.name) or "")
    end
    table.sort(out)
    return #out > 0 and table.concat(out, ", ") or "-"
end

function Kills.Report()
    local lines = { here and ("inside %d (%s)"):format(here, tostring(hereZone)) or "outside an instance" }
    for _, line in ipairs(ns.KillEvidence and ns.KillEvidence.LockLines() or {}) do lines[#lines + 1] = line end
    local ids = {}
    for id in pairs(Store()) do if type(id) == "number" then ids[#ids + 1] = id end end
    table.sort(ids)
    for _, id in ipairs(ids) do
        local run = Peek(id)
        if run then
            local left = Away(run)
            lines[#lines + 1] = ("run %d %s: encounters %s; bosses %s; copy %s%s%s"):format(id, tostring(run.zone),
                Keys(run.encs), Keys(run.npcs, true), tostring(run.uid),
                left and (" - left %d min ago"):format(math.floor((time() - left) / 60)) or "",
                run.ended and " - finished" or "")
        end
    end
    return lines
end
