--[[
  KillEvidence: reads the client for Kills and hands every finding to Kills.Apply as typed evidence.
    enter     PLAYER_ENTERING_WORLD (or an Arrival without one): the instance (party or raid) the player is in, else none
    lock      the client's lock of that instance (GetInstanceLockTimeRemaining / ...Encounter(i) -> name, _,
              killed): LOCK_DELAY s after entering (the client fills it late; that read may end a run),
              LOCK_DELAY s after every won fight, and on UPDATE_INSTANCE_INFO
    won       ENCOUNTER_END with success, BOSS_KILL;  pulled  ENCOUNTER_START
    won       an encounter that never ends (Forever's summoned bosses send no ENCOUNTER_END): combat over, the
              player alive, a dead target seen in the fight and still no end RECHECK s later
    creature  a creature as target, under the mouse or a new nameplate (its GUID's copy key, dead or not);
              again when combat ends and RECHECK s later - unit values may be secret until then
    creature  + looted: LOOT_OPENED, the corpses' GUIDs (GetLootSourceInfo) - works solo
    reset     CHAT_MSG_SYSTEM matching the client's INSTANCE_RESET_SUCCESS
  Never the combat log or the death chat lines (forbidden to addons in this client). Every client value
  passes Plain (secret, missing or of another type = unknown); calls the client may refuse run in pcall.
  A timer set before the player entered somewhere else does nothing.
  KillEvidence.LockLines() -> lines (the probe);  KillEvidence.Parse(guid) -> { npc, map, copy, unit } | nil (a creature's)
]]
local _, ns = ...
local KillEvidence = {}
ns.KillEvidence = KillEvidence

local LOCK_DELAY = 2  -- seconds after entering or a kill before the client's lock is current
local RECHECK = 1.5   -- seconds after combat until unit values are readable
local PLATES = 40

local Plain = Sendit.Safe.Plain

local function Call(fn, ...)
    if type(fn) ~= "function" then return false end
    return pcall(fn, ...)
end

local function Pack(...) return { n = select("#", ...), ... } end

local function Apply(kind, e) ns.Kills.Apply(kind, e) end

local stamp = 0  -- counts the enterings: a timer from before one is stale
local function Later(delay, fn)
    local mine = stamp
    C_Timer.After(delay, function() if mine == stamp then fn() end end)
end

local function Where()
    local r = Pack(Call(GetInstanceInfo))
    if not r[1] then return nil end
    local kind, id = Plain(r[3], "string"), Plain(r[9], "number")
    if (kind == "party" or kind == "raid") and id and id > 0 then return id, Plain(r[2], "string") end
    return nil
end

-- the lock: { total, killed = { names }, complete, rows = { { name, killed } } } | nil without one
local function ReadLock()
    local r = Pack(Call(GetInstanceLockTimeRemaining))
    local total = r[1] and Plain(r[4], "number")
    if not total then return nil end
    local lock = { total = total, killed = {}, complete = true, rows = {} }
    for i = 1, total do
        local row = Pack(Call(GetInstanceLockTimeRemainingEncounter, i))
        local name, killed
        if row[1] then name, killed = Plain(row[2], "string"), Plain(row[4], "boolean") end
        if killed == nil or (killed and not name) then lock.complete = false end
        if killed and name then lock.killed[#lock.killed + 1] = name end
        lock.rows[i] = { name, killed }
    end
    return lock
end

local function Lock(entering)
    if not Where() then return end
    local lock = ReadLock()
    if not lock then return end
    lock.entering = entering
    Apply("lock", lock)
end

-- a creature's GUID: "Creature-0-<server>-<instance map>-<copy>-<npc>-<spawn>" (unit: npc and spawn, one creature)
local function Parse(guid)
    if not guid then return nil end
    local kind, server, map, copy, npc, spawn = guid:match("^(%a+)%-%d+%-(%d+)%-(%d+)%-(%d+)%-(%d+)%-(%x+)")
    if kind ~= "Creature" and kind ~= "Vehicle" then return nil end
    return { npc = tonumber(npc), map = tonumber(map), copy = server .. ":" .. copy, unit = npc .. "-" .. spawn }
end

KillEvidence.Parse = Parse

local fight  -- the encounter running: { enc, name, dead = a dead target seen in it }

local function Dead(unit)
    local d = Pack(Call(UnitIsDead, unit))
    return d[1] and Plain(d[2], "boolean") == true
end

local function Look(unit)
    if fight and unit == "target" and Dead(unit) then fight.dead = true end  -- its GUID may be secret, not its death
    local r = Pack(Call(UnitGUID, unit))
    local e = Parse(r[1] and Plain(r[2], "string") or nil)
    if not e then return end
    e.dead = Dead(unit)
    Apply("creature", e)
end

local function Sweep()
    if not Where() then return end
    Look("target")
    Look("mouseover")
    for i = 1, PLATES do Look("nameplate" .. i) end
end

local function Loot()
    if not Where() then return end
    local r = Pack(Call(GetNumLootItems))
    local slots = r[1] and Plain(r[2], "number")
    if not slots then return end
    local seen = {}
    for slot = 1, slots do
        local src = Pack(Call(GetLootSourceInfo, slot))
        if src[1] then
            for i = 2, src.n, 2 do  -- guid, quantity, guid, quantity, ...
                local e = Parse(Plain(src[i], "string"))
                if e and not seen[e.npc] then
                    seen[e.npc] = true
                    e.looted = true
                    Apply("creature", e)
                end
            end
        end
    end
end

local resetSource, resetPattern
local function ResetPattern()
    local source = Plain(_G["INSTANCE_RESET_SUCCESS"], "string")
    if source ~= resetSource then
        resetSource = source
        resetPattern = source and "^" .. source:gsub("%%%d?%$?s", "\001")
            :gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0"):gsub("\001", "(.+)") .. "$"
    end
    return resetPattern
end

local function Encounter(event, enc, name, _, _, success)
    enc, name = Plain(enc, "number"), Plain(name, "string")
    if event == "ENCOUNTER_START" then
        fight = { enc = enc, name = name }
        return Apply("pulled", { enc = enc, name = name })
    end
    fight = nil
    if event == "ENCOUNTER_END" and Plain(success, "number") ~= 1 and Plain(success, "boolean") ~= true then return end
    Apply("won", { enc = enc, name = name })
    Later(LOCK_DELAY, function() Lock(false) end)
end

local On = {}

function On.PLAYER_ENTERING_WORLD()
    stamp, fight = stamp + 1, nil
    local id, zone = Where()
    Apply("enter", { id = id, zone = zone })
    if id then Later(LOCK_DELAY, function() Lock(true) end) end
end

function On.UPDATE_INSTANCE_INFO() Lock(false) end

On.ENCOUNTER_START, On.ENCOUNTER_END, On.BOSS_KILL = Encounter, Encounter, Encounter

function On.PLAYER_TARGET_CHANGED() if Where() then Look("target") end end

function On.UPDATE_MOUSEOVER_UNIT() if Where() then Look("mouseover") end end

function On.NAME_PLATE_UNIT_ADDED(_, unit)
    if Where() and Plain(unit, "string") then Look(unit) end
end

-- combat over in an encounter that sent no end: won once the player lives and a dead target was seen in it
local function Unended()
    local open = fight
    if not open then return end
    Later(RECHECK, function()
        if fight ~= open then return end  -- its end came, or another fight began
        local d = Pack(Call(UnitIsDeadOrGhost, "player"))
        local alive = d[1] and Plain(d[2], "boolean") == false
        fight = nil
        if alive and open.dead then Apply("won", { enc = open.enc, name = open.name }) end
    end)
end

function On.PLAYER_REGEN_ENABLED()
    Sweep()
    Unended()
    Later(RECHECK, Sweep)
end

function On.LOOT_OPENED() Loot() end

function On.CHAT_MSG_SYSTEM(_, text)
    text = Plain(text, "string")
    local pattern = ResetPattern()
    local zone = text and pattern and text:match(pattern)
    if zone then Apply("reset", { zone = zone }) end
end

local frame = CreateFrame("Frame")
for event in pairs(On) do pcall(frame.RegisterEvent, frame, event) end
ns.Arrival.Also(frame)
frame:SetScript("OnEvent", function(_, event, ...) On[event](event, ...) end)

function KillEvidence.LockLines()
    local lock = Where() and ReadLock()
    if not lock then return { "lock: none" } end
    local lines = { ("lock: %d encounters"):format(lock.total) }
    for i, row in ipairs(lock.rows) do
        lines[#lines + 1] = ("  %d %s: %s"):format(i, tostring(row[1]),
            row[2] == nil and "unreadable" or (row[2] and "killed" or "alive"))
    end
    return lines
end
