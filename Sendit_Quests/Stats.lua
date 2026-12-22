--[[
  Stats: this character's quest balance over the quests it may do (race / class mask, released content);
  a quest whose way is closed for good (Eligibility.Gone) is no longer possible.
  Only what the game reported counts - never a figure from the data: a turn-in in the Ledger (what it paid, the
  level), else the figures the game showed for that quest on this account (Recorder: XP, money and the level
  then). A done quest without either is "not captured". At the level cap the game pays money instead of XP:
  the cap's share is kept apart.
  Reputation: per faction the quests reward, the client's live standing (Stats.Standing at render) and what
  the possible quests not done still give (the data's base amounts, Human +10 %, the racial).
  Stats.Mine() -> { id, ... }   Stats.Possible(id) -> bool   Stats.Paid(id) -> { xp, money, level } | nil
  Stats.Build() -> totals, factions (Tally runs it)   Stats.Add(totals, id, entry) (a turn-in, no pass)
  totals = { done, possible, captured, xp, money, capXP, capMoney, since }
  factions = { { id, name, open, quests } }   (every faction a possible quest rewards)
  Stats.Standing(id) -> { reaction, label, value, min, max } | nil;  Stats.Rewards(id, factionID) -> bool
]]
local _, ns = ...
local Stats = {}
ns.Stats = Stats
local Read = ns.Read
local HUMAN = 1  -- race index; Diplomacy: +10 % reputation
local CAP = 60
local mine, mineOf

function Stats.Mine()
    if mine and mineOf == ns.quests then return mine end
    mine, mineOf = {}, ns.quests
    for id in pairs(ns.quests) do
        if ns.Track.Allowed(id) and ns.Released.Quest(id) then mine[#mine + 1] = id end
    end
    table.sort(mine)
    return mine
end

local function Done(id) return ns.Progress.State(id) == "done" end

-- done, or its way not closed for good (Eligibility.Gone: an alternative, its next step or target taken, ...)
function Stats.Possible(id)
    if Done(id) then return true end
    return not ns.Eligibility.Gone(id)
end

local function Number(v) return type(v) == "number" and v or nil end

-- a turn-in's pay, a repeatable's every counted turn-in summed (Ledger: xpAll / moneyAll)
function Stats.Paid(id)
    local e = ns.Ledger.Get(id)
    if e then return { xp = e.xpAll or e.xp or 0, money = e.moneyAll or e.money or 0, level = e.level } end
    local seen = ns.Recorder.Seen(id)
    if seen and Number(seen.level) and (Number(seen.xp) or Number(seen.money)) then
        return { xp = Number(seen.xp) or 0, money = Number(seen.money) or 0, level = seen.level }
    end
    return nil
end

local function Count(t, paid, again)
    if not again then t.captured = t.captured + 1 end
    t.xp, t.money = t.xp + paid.xp, t.money + paid.money
    if paid.level and paid.level >= CAP then
        t.capXP, t.capMoney = t.capXP + paid.xp, t.capMoney + paid.money
    end
end

-- one turn-in as it happens: a quest counted once, every turn-in's pay (a repeatable's again too)
function Stats.Add(t, id, entry)
    local again = t.counted[id]
    if not again then
        t.counted[id] = true
        t.done = t.done + 1
    end
    Count(t, { xp = entry.xp or 0, money = entry.money or 0, level = entry.level }, again)
end

local function Bonus()
    local _, _, race = Read(UnitRace, "player")
    return race == HUMAN and 1.1 or 1
end

local function Name(id)
    local names = ns.factionNames or {}
    local own = names[Sendit.Locale.Code()]
    return own and own[id] or names.enUS and names.enUS[id]
end

function Stats.Build()
    local t = { done = 0, possible = 0, captured = 0, xp = 0, money = 0, capXP = 0, capMoney = 0,
        since = ns.Ledger.Since(), counted = {} }
    local bonus, byId = Bonus(), {}
    for _, id in ipairs(Stats.Mine()) do
        ns.Tally.Step()
        local done = Done(id)
        local possible = done or Stats.Possible(id)
        if possible then t.possible = t.possible + 1 end
        if done then
            t.done, t.counted[id] = t.done + 1, true
            local paid = Stats.Paid(id)
            if paid then Count(t, paid) end
        end
        local q = ns.quests[id]
        for _, rep in ipairs(q.rewards and q.rewards.reputation or {}) do
            local fid = rep.factionId
            if Name(fid) and possible then
                local f = byId[fid] or { id = fid, open = 0, quests = 0 }
                byId[fid] = f
                if not done and rep.amount > 0 then f.open, f.quests = f.open + rep.amount * bonus, f.quests + 1 end
            end
        end
    end
    for _, e in ipairs(ns.Ledger.Recent()) do  -- turned in, but not in the data
        if not t.counted[e.id] and not ns.quests[e.id] then Stats.Add(t, e.id, e) end
    end
    local factions = {}
    for fid, f in pairs(byId) do
        f.name = Name(fid)
        factions[#factions + 1] = f
    end
    table.sort(factions, function(a, b) return a.name < b.name end)
    return t, factions
end

-- the client's standing: the modern call, else the classic one; nil when neither answers plainly
function Stats.Standing(id)
    local reaction, value, min, max
    local data = C_Reputation and C_Reputation.GetFactionDataByID and Read(C_Reputation.GetFactionDataByID, id)
    if type(data) == "table" then
        reaction, value = data.reaction, data.currentStanding
        min, max = data.currentReactionThreshold, data.nextReactionThreshold
    else
        local _, _, r, lo, hi, v = Read(_G["GetFactionInfoByID"], id)
        reaction, value, min, max = r, v, lo, hi
    end
    local N = Sendit.Safe.IsNumber
    if not (N(reaction) and N(value) and N(min) and N(max)) then return nil end
    return { reaction = reaction, value = value, min = min, max = max,
        label = _G["FACTION_STANDING_LABEL" .. reaction] or tostring(reaction) }
end

-- the quest rewards reputation with that faction (the list's "rep:<id>" filter)
function Stats.Rewards(id, factionID)
    local q = ns.quests[id]
    for _, rep in ipairs(q and q.rewards and q.rewards.reputation or {}) do
        if rep.factionId == factionID and rep.amount > 0 then return true end
    end
    return false
end
