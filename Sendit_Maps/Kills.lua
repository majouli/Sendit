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
    lock       killed names mark their bosses (Forever's lock lists the bosses but never one killed: it ends no run)
    won        an encounter won: its ID, its boss by name and the bosses fought in it (the boss's with) are marked
    pulled     an encounter of a boss already killed in this run: another copy - the run ends
    creature   after entering, until decided: one creature with the run's copy key keeps the run; AGREE
               different creatures with one other key are another copy - the run ends, the key is learned
               (a run without a key learns it so); later creatures never change the copy (a summoned or event
               creature may carry another key in the same copy); a dead boss (unit) or a looted boss (corpse)
               is marked, a loot tells OnLooted
    reset      the client's reset message names an instance: its run ends (never the one the player is in)
  Precedence: the run-ending part of an evidence applies before its marks (the kill lands in the new run);
  marks only add; evidence about the place (lock, won, pulled, creature) counts only inside an instance;
  an away run past AWAY_LIMIT is gone for every reader (Peek), not only on entering.

  Kills.Killed(id, enc, npc) -> true | nil   (by encounter ID, NPC, or the NPC's encounter ID or with; the player's own
    word on an NPC first: Kills.ByHand(id, npc, killed), kept in run.hand = { [npc] = bool })
  Kills.OnChange(fn)          after a mark, a run ending, and every entering (also outside)
  Kills.OnLooted(fn(id, npc)) a boss's corpse was looted - the player stands at it
  Kills.OnEnd(fn(id, run, why)) a run ended, its record just gone (the Journal keeps it; Runs no longer holds it)
  Kills.OnEvidence(fn(kind, evidence, changed)) every evidence applied and every word by hand ("hand", { id, npc,
    killed }) - for the developers' Lab
  Kills.Current() -> instance map ID, its run (made when missing) | nil outside;  Kills.Runs() -> { [id] = run } kept now
  Kills.Peek(id) -> that instance's run | nil
  Kills.Own(id) -> that instance's run, made when missing (others keep their fields in it: RunPlan, RunStats)
  Kills.Report() -> lines (/maps probe)
  Kills.Apply(kind, evidence)  kinds above; evidence fields in each handler
]]
local _, ns = ...
local Kills = {}
ns.Kills = Kills

local FORMAT = 2
local AWAY_LIMIT = 30 * 60  -- seconds outside after which the client has reset an empty instance
local AGREE = 3  -- creatures of one copy key after entering that decide the copy (summoned and event creatures differ)

local here, hereZone  -- the instance the player is in (nil outside) and its client name
local settling  -- since entering, the copy not decided yet: { [copy key] = { [creature] = true, n } }
local changeFns, lootFns, evidenceFns, endFns = {}, {}, {}, {}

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
    local run = Store()[id]
    Store()[id] = nil  -- gone before anyone hears of it: a listener asking for the runs must not end it again
    if type(run) == "table" then for _, fn in ipairs(endFns) do pcall(fn, id, run, why) end end
    ns.Debug("kills end", id, why)
    ns.Trace("run ended", id, why)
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

local function Killed(id, enc, npc)
    local run = Peek(id)
    if not run then return nil end
    if npc and type(run.hand) == "table" and run.hand[npc] ~= nil then return run.hand[npc] or nil end
    if type(enc) == "number" and enc ~= 0 and run.encs[enc] then return true end
    if npc then
        if run.npcs[npc] then return true end
        local info = BossInfo(npc)
        if info and type(info.enc) == "number" and info.enc ~= 0 and run.encs[info.enc] then return true end
        if info and info.with and run.encs[info.with] then return true end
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
    settling = here and {} or nil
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
    local changed = Mark(run, "npcs", NpcByName(here, e.name))
    for _, b in ipairs(e.enc and ns.Spots.Of(here, "boss") or {}) do
        local info = BossInfo(b.npc)
        if info and info.with == e.enc then changed = Mark(run, "npcs", b.npc) or changed end
    end
    return byId or changed
end

-- e = { enc, name } of an encounter starting
function Handle.pulled(e)
    if not here then return false end
    if not Killed(here, e.enc, NpcByName(here, e.name)) then return false end
    End(here, "pulled again")
    Open()
    return true
end

-- the copy after entering: one creature of the run's copy settles it; AGREE creatures of one key decide it
-- (the run's first key is learned, another one ends the run). Settled, a creature of another key changes nothing.
-- -> changed, held (a boss seen dead with another key while undecided: marked once decided)
local function Settle(e)
    local run = Open()
    if not settling or not e.copy or e.map ~= here then return false end
    if run.uid == e.copy then
        local changed = false
        for npc in pairs(settling.kills or {}) do changed = Mark(run, "npcs", npc) or changed end
        settling = nil
        return changed
    end
    local votes = settling[e.copy] or { n = 0, units = {} }
    settling[e.copy] = votes
    local held = run.uid ~= nil
    if held and (e.dead or e.looted) and BossInfo(e.npc) then settling.kills = settling.kills or {}; settling.kills[e.npc] = true end
    if votes.units[e.unit or e.npc] then return false, held end
    votes.units[e.unit or e.npc] = true
    votes.n = votes.n + 1
    if votes.n < AGREE then return false, held end
    local kills = settling.kills or {}
    settling = nil
    if run.uid then
        End(here, "another copy")
        run = Open()
    end
    run.uid = e.copy
    for npc in pairs(kills) do Mark(run, "npcs", npc) end
    return true, false
end

-- e = { npc, map, copy (from its GUID), unit (npc and spawn), dead = bool, looted = bool }
function Handle.creature(e)
    if not here then return false end
    local changed, held = Settle(e)
    if (e.dead or e.looted) and BossInfo(e.npc) then
        if not held then changed = Mark(Open(), "npcs", e.npc) or changed end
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

-- the run of an instance, made when there is none (outside it: as one left now)
function Kills.Own(id)
    if type(id) ~= "number" then return nil end
    local run = id == here and Open() or Peek(id)
    if not run then
        run = { encs = {}, npcs = {}, left = time() }
        Store()[id] = run
    end
    return run
end

-- the player's own word on a boss: killed or not, over any evidence, for this run (a run made for it when there is none)
function Kills.ByHand(id, npc, killed)
    if type(id) ~= "number" or not npc then return end
    local run = Kills.Own(id)
    if not run then return end
    run.hand = type(run.hand) == "table" and run.hand or {}
    run.hand[npc] = killed == true
    ns.Trace("by hand", id, npc, killed == true)
    for _, fn in ipairs(evidenceFns) do fn("hand", { id = id, npc = npc, killed = killed == true }, true) end
    Tell(changeFns)
end

-- an evidence's plain fields for the debug trace: "key=value ..."
local function Fields(e)
    local out = {}
    for k, v in pairs(e) do
        if type(v) ~= "table" then out[#out + 1] = tostring(k) .. "=" .. tostring(v) end
    end
    table.sort(out)
    return table.concat(out, " ")
end

function Kills.Apply(kind, e)
    local fn = Handle[kind]
    if not fn then return end
    e = e or {}
    local changed = fn(e)
    if Sendit.Debug.On() then ns.Trace("evidence", kind, changed and "changed" or "-", Fields(e), "here", here) end
    for _, f in ipairs(evidenceFns) do f(kind, e, changed and true or false) end
    if changed then Tell(changeFns) end
end

Kills.Killed = Killed
Kills.Peek = Peek

function Kills.OnChange(fn) changeFns[#changeFns + 1] = fn end
function Kills.OnEnd(fn) endFns[#endFns + 1] = fn end

function Kills.OnLooted(fn) lootFns[#lootFns + 1] = fn end

function Kills.OnEvidence(fn) evidenceFns[#evidenceFns + 1] = fn end

-- every run kept now (an away run past AWAY_LIMIT is gone): { [instance map ID] = run }
function Kills.Runs()
    local out = {}
    for id in pairs(Store()) do
        if type(id) == "number" then out[id] = Peek(id) end
    end
    return out
end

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
