--[[
  Scan: the players around inspected one after another while the setting "scan" is on - the group and raid first,
  then target, focus and the name plates near (a unit whose GUID reads secret is passed over). Every EVERY s, out of
  combat and with no inspect window open, the first one Inspect.Request takes (in range, not read within its refresh
  time); Inspect keeps the one-request throttle. So a group member's frame tooltip has a score without a mouseover.
]]
local _, ns = ...
local Scan = {}
ns.Scan = Scan

local EVERY, PLATES = 2, 40
local wait = 0

function Scan.Units()
    local list = {}
    local raid = ns.Call(IsInRaid) == true
    local n = ns.Call(GetNumGroupMembers) or 0
    if type(n) ~= "number" then n = 0 end
    for i = 1, raid and n or math.min(4, math.max(0, n - 1)) do list[#list + 1] = (raid and "raid" or "party") .. i end
    list[#list + 1] = "target"
    list[#list + 1] = "focus"
    for i = 1, PLATES do list[#list + 1] = "nameplate" .. i end
    return list
end

function Scan.Step()
    if not (ns.db and ns.db.scan) or InCombatLockdown() or not ns.Inspect.Ready() then return false end
    for _, unit in ipairs(Scan.Units()) do
        if ns.Call(UnitExists, unit) == true and ns.Inspect.Request(unit, true) then return true end
    end
    return false
end

local ticker = CreateFrame("Frame")
ticker:SetScript("OnUpdate", function(_, elapsed)
    wait = wait + elapsed
    if wait < EVERY then return end
    wait = 0
    Scan.Step()
end)
