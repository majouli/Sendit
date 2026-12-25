--[[
  ZoneHints: after a settled zone change, at most one card (UI/ZoneCard.lua) with a step worth doing right here -
  first a step on the way to an access goal in reach (Advice.Keys: keys, attunements): the way's current step
  (Plan) when its place is on this map - take it (its giver), continue it (its objective) or turn it in; then the
  quests worth having here (ZoneLoot: a special reward to take, or a chain to start), then rewards here that make
  the character stronger (ZoneGear, rated before the card shows); at most MAX on one card, each quest once.
  Quiet in combat, on a flight, inside an instance, while the journal is open, with the setting off (account:
  zoneHints). Never twice for the same goal and step; a dismissed goal stays quiet for this character; a quest worth
  having (or its chain) is offered once.
  SenditQuestsHints (per character) = { [goal] = { step = id, dismissed = true | nil },
    loot = { ["take:id" | "chain:goal" | "gear:id"] = true },
    recent = { hint + map, time } }
  ZoneHints.Find(map) -> { what = "key", goal, id, action = "take" | "continue" | "turnIn", kind = "g" | "t" | "f" } | nil
  ZoneHints.Offer(map) -> the hints not offered before (remembered), key step first | nil;  ZoneHints.Dismiss(goal)
  ZoneHints.All(map) -> every hint of that map now (key step first), offered or not, no limit (gear: as last rated)
  ZoneHints.Recent() -> the last RECENT hints the card showed, newest first, each with map and time
  ZoneHints.Describe(hint) -> line, subline (the card's and the overview's texts)
]]
local _, ns = ...
local Z = {}
ns.ZoneHints = Z
local Read = ns.Read
local SETTLE = 4  -- seconds after the last zone change
local MAX = 3  -- hints on one card
local RECENT = 20  -- hints kept for the overview
local ACTIONS = { take = "hintTake", continue = "hintContinue", turnIn = "hintTurnIn" }
local HERE = { t = "hintHereT", g = "hintHereG", f = "hintHereF" }
local WHY = { mount = "hintMount", key = "hintKey", speed = "hintSpeed" }

local function Memory()
    if type(SenditQuestsHints) ~= "table" then SenditQuestsHints = {} end
    return SenditQuestsHints
end

local function Level()
    local level = Read(UnitLevel, "player")
    return Sendit.Safe.IsNumber(level) and level or nil
end

-- the way's current step: the first not done; a hint only when its place is on this map
local function Step(goal, map, level)
    for _, row in ipairs(ns.Plan.Path(goal)) do
        local id = row.id
        local state = ns.Progress.State(id)
        if state == "active" then
            local complete = Read(C_QuestLog and C_QuestLog.IsComplete, id) == true
            local kind = complete and "f" or "t"
            local spot = ns.Track.Places(id)[kind]
            if spot and spot[1] == map then
                return { what = "key", goal = goal, id = id, action = complete and "turnIn" or "continue", kind = kind }
            end
            return nil
        elseif state ~= "done" and not ns.Eligibility.Implied(id) then
            local q = ns.quests[id]
            local spot = ns.Track.Places(id).g
            if spot and spot[1] == map and (q.requiredLevel or 1) <= level
                and ns.Style.Show(id, ns.Database.Prerequisites(id)) == "next" then
                return { what = "key", goal = goal, id = id, action = "take", kind = "g" }
            end
            return nil
        end
    end
    return nil
end

function Z.Find(map)
    local level = Level()
    if not map or not level then return nil end
    for _, key in ipairs(ns.Advice.Keys(level)) do
        local hint = Step(key.goal, map, level)
        if hint then return hint end
    end
    return nil
end

local function Remember(hints, map)
    local mem = Memory()
    local list = type(mem.recent) == "table" and mem.recent or {}
    for i = #hints, 1, -1 do
        local copy = { map = map, time = time() }
        for k, v in pairs(hints[i]) do copy[k] = v end
        table.insert(list, 1, copy)
    end
    for i = #list, RECENT + 1, -1 do list[i] = nil end
    mem.recent = list
end

-- the quests worth having and the stronger gear of this map, without the key step's quest, each quest once
local function Others(map, level, key)
    local out, seen = {}, { [key and key.id or false] = true }
    local function Add(h)
        if not seen[h.id] then
            seen[h.id] = true
            out[#out + 1] = h
        end
    end
    for _, h in ipairs(ns.ZoneLoot.Find(map, level)) do Add(h) end
    for _, h in ipairs(ns.ZoneGear.Find(map)) do Add(h) end
    return out
end

local function LootKey(h)
    if h.what == "chain" then return "chain:" .. h.goal end
    return h.what .. ":" .. h.id
end

function Z.Offer(map)
    local mem, out = Memory(), {}
    local hint = Z.Find(map)
    local seen = hint and mem[hint.goal]
    if hint and not (seen and (seen.dismissed or seen.step == hint.id)) then
        mem[hint.goal] = { step = hint.id }
        out[1] = hint
    end
    local level = Level()
    if map and level then
        mem.loot = type(mem.loot) == "table" and mem.loot or {}
        for _, h in ipairs(Others(map, level, hint)) do
            if #out >= MAX then break end
            local key = LootKey(h)
            if not mem.loot[key] then
                mem.loot[key] = true
                out[#out + 1] = h
            end
        end
    end
    if #out == 0 then return nil end
    Remember(out, map)
    return out
end

function Z.All(map)
    local level = Level()
    if not map or not level then return {} end
    local out, key = {}, Z.Find(map)
    if key then out[1] = key end
    for _, h in ipairs(Others(map, level, key)) do out[#out + 1] = h end
    return out
end

function Z.Recent()
    local list = Memory().recent
    return type(list) == "table" and list or {}
end

function Z.Describe(h)
    local L, DB = ns.L, ns.Database
    if h.what == "key" then
        return L[ACTIONS[h.action]]:format(DB.Name(h.id)), L.hintGoal:format(DB.Name(h.goal))
    elseif h.what == "take" then
        return L.hintTake:format(DB.Name(h.id)), L[WHY[h.why]]
    elseif h.what == "gear" then
        local gain = ns.Style.Upgrade({ pct = h.pct, label = h.label })
        local line = h.kind == "f" and L.hintTurnIn or L.hintTake
        return line:format(DB.Name(h.id)), (h.choice and L.hintGearChoice or L.hintGear):format(gain)
    end
    local here = (h.at == "t" and h.elite) and L.hintHereElite or L[HERE[h.at]]
    return here:format(DB.Name(h.id)), L.hintChainStart:format(DB.Name(h.goal), DB.Name(h.start))
end

function Z.Dismiss(goal)
    local mem = Memory()
    mem[goal] = mem[goal] or {}
    mem[goal].dismissed = true
end

local function Quiet()
    if ns.disabled or (ns.module.db and ns.module.db.zoneHints == false) then return true end
    if Read(InCombatLockdown) or Read(UnitOnTaxi, "player") then return true end
    if Read(IsInInstance) then return true end
    return ns.Window and ns.Window.IsShown and ns.Window:IsShown() or false
end

local token = 0
local function Check(mine)
    if mine ~= token or Quiet() then return end
    local map = Read(C_Map and C_Map.GetBestMapForUnit, "player")
    if type(map) ~= "number" then return end
    local function Show()
        if mine ~= token or Quiet() then return end
        local hints = Z.Offer(map)
        if hints then ns.ZoneCard.Show(hints) end
    end
    if not ns.ZoneGear.Rate(map, Level(), Show) then Show() end
end

local events = CreateFrame("Frame")
events:RegisterEvent("ZONE_CHANGED_NEW_AREA")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:SetScript("OnEvent", function()
    token = token + 1
    local mine = token
    C_Timer.After(SETTLE, function() Check(mine) end)
end)
