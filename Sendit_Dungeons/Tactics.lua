--[[
  Tactics: how to fight a boss (Data/Tactics_<locale>.lua, generated from the hand-written tactics, only the client's
  language) - a summary and lines per role, by the boss's npc, else (a boss without one) by "e" .. its encounter ID. No
  file or no entry: nothing (the page keeps its watch-out note then).
  Tactics.ROLES = { "tank", "healer", "damage" }
  who = an npc ID | a boss card or { npc, enc }
  Tactics.Has(who) -> a tactic exists
  Tactics.For(who, role) -> { sum, role, lines = { text, ... }, groups = { { role, lines }, ... } } | nil
    role "tank" | "healer" | "damage": its lines, one group; "all" (or anything else): every role's lines, a group each
]]
local _, ns = ...
local Tactics = {}
ns.Tactics = Tactics

Tactics.ROLES = { "tank", "healer", "damage" }
local FIELD = { tank = 2, healer = 3, damage = 4 }  -- compact: summary, tank, healer, damage by \t

local function Compact(who)
    local all = ns.bossTactics
    if not all then return nil end
    if type(who) ~= "table" then return who and all[who] or nil end
    local npc, enc = who.npc, who.enc
    return (npc and npc ~= 0 and all[npc]) or (enc and enc ~= 0 and all["e" .. enc]) or nil
end

function Tactics.Has(who) return Compact(who) ~= nil end

local function Split(s, sep)
    local out = {}
    for part in (s .. sep):gmatch("(.-)" .. sep) do out[#out + 1] = part end
    return out
end

function Tactics.For(who, role)
    local compact = Compact(who)
    if not compact then return nil end
    local fields = Split(compact, "\t")
    local roles = FIELD[role] and { role } or Tactics.ROLES
    local out = { sum = fields[1] ~= "" and fields[1] or nil, role = FIELD[role] and role or "all", lines = {}, groups = {} }
    for _, r in ipairs(roles) do
        local lines = {}
        for _, line in ipairs(Split(fields[FIELD[r]] or "", "\r")) do
            if line ~= "" then
                lines[#lines + 1] = line
                out.lines[#out.lines + 1] = line
            end
        end
        if #lines > 0 then out.groups[#out.groups + 1] = { role = r, lines = lines } end
    end
    return out
end
