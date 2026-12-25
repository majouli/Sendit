--[[
  BossSpells: a boss ability's name and description in the data language (ns.DataLocale) - the shipped texts
  (Data/BossSpells_<locale>.lua, kept only when the data language is not the client's), else the client's own.
  BossSpells.Get(id) -> name, text | nil   the shipped texts (text nil: the spell has none); nil: none shipped
  BossSpells.Name(id) -> name | nil        the shipped name, else the client's
]]
local _, ns = ...
local Safe = Sendit.Safe
local Spells = {}
ns.BossSpells = Spells

function Spells.Get(id)
    local entry = id and ns.bossSpells and ns.bossSpells[id]
    if not entry then return nil end
    local name, text = entry:match("^([^\t]*)\t?(.*)$")
    return name, text ~= "" and text or nil
end

function Spells.Name(id)
    if not id or id == 0 then return nil end
    local name = Spells.Get(id)
    if name then return name end
    local api = C_Spell or {}
    return Safe.Plain(Safe.Call(api.GetSpellName, id) or Safe.Call(_G["GetSpellInfo"], id), "string")
end
