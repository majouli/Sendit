--[[
  ZoneHints: after a settled zone change, at most one card (UI/ZoneCard.lua) with a step worth doing right here -
  for now a step on the way to an access goal in reach (Advice.Keys: keys, attunements): the way's current step
  (Plan) when its place is on this map - take it (its giver), continue it (its objective) or turn it in.
  Quiet in combat, on a flight, inside an instance, while the journal is open, with the setting off (account:
  zoneHints). Never twice for the same goal and step; a dismissed goal stays quiet for this character.
  SenditQuestsHints (per character) = { [goal] = { step = id, dismissed = true | nil } }
  ZoneHints.Find(map) -> { goal, id, action = "take" | "continue" | "turnIn", kind = "g" | "t" | "f" } | nil
  ZoneHints.Offer(map) -> the hint when it was not offered before (remembered) | nil;  ZoneHints.Dismiss(goal)
]]
local _, ns = ...
local Z = {}
ns.ZoneHints = Z
local Read = ns.Read
local SETTLE = 4  -- seconds after the last zone change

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
                return { goal = goal, id = id, action = complete and "turnIn" or "continue", kind = kind }
            end
            return nil
        elseif state ~= "done" and not ns.Eligibility.Implied(id) then
            local q = ns.quests[id]
            local spot = ns.Track.Places(id).g
            if spot and spot[1] == map and (q.requiredLevel or 1) <= level
                and ns.Style.Show(id, ns.Database.Prerequisites(id)) == "next" then
                return { goal = goal, id = id, action = "take", kind = "g" }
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

function Z.Offer(map)
    local hint = Z.Find(map)
    if not hint then return nil end
    local mem = Memory()
    local seen = mem[hint.goal]
    if seen and (seen.dismissed or seen.step == hint.id) then return nil end
    mem[hint.goal] = { step = hint.id }
    return hint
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
    local hint = type(map) == "number" and Z.Offer(map)
    if hint then ns.ZoneCard.Show(hint) end
end

local events = CreateFrame("Frame")
events:RegisterEvent("ZONE_CHANGED_NEW_AREA")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:SetScript("OnEvent", function()
    token = token + 1
    local mine = token
    C_Timer.After(SETTLE, function() Check(mine) end)
end)
