--[[
  Role: the player's part in a group for the boss guide's role view - picked on the page (State role, this session), else
  the group role the client assigned, else the spec Sendit Upgrade rates ("upgrade" service Role), else nil (no role
  known: every guide part counts alike).
  Role.ALL = { "tank", "healer", "damage" }
  Role.Get() -> role | nil;  Role.Guess() -> role | nil (without the pick);  Role.Set(role | nil) nil: back to the guess
  Role.Flag(role) -> the guide's flag bit (BossGuide.Rows flags);  Role.Label(role) -> its text | nil
]]
local _, ns = ...
local Safe = Sendit.Safe
local Role = {}
ns.Role = Role

Role.ALL = { "tank", "healer", "damage" }
local FLAG = { tank = 1, damage = 2, healer = 4 }
local LABEL = { tank = "roleTank", healer = "roleHealer", damage = "roleDamage" }
local GROUP = { TANK = "tank", HEALER = "healer", DAMAGER = "damage" }

function Role.Flag(role) return FLAG[role] end
function Role.Label(role) return LABEL[role] and ns.L[LABEL[role]] or nil end

function Role.Guess()
    local assigned = Safe.Plain(Safe.Call(UnitGroupRolesAssigned, "player"), "string")
    if assigned and GROUP[assigned] then return GROUP[assigned] end
    local svc = Sendit.Service("upgrade")
    local ok, role = pcall(function() return svc and svc.Role and svc.Role() end)
    return ok and FLAG[role] and role or nil
end

function Role.Get()
    local picked = ns.State.Get("role")
    return FLAG[picked] and picked or Role.Guess()
end
function Role.Set(role) ns.State.Set("role", FLAG[role] and role or nil) end
