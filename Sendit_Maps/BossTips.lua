--[[
  BossTips: what to watch out for at a boss, hand-written where it matters (a real trap, not a list of its
  spells) - the boss card's "watch out" line. Texts in Locale (tip_<npc>), every language.
  BossTips.Of(npc) -> text | nil
]]
local _, ns = ...
local L = ns.L
local BossTips = {}
ns.BossTips = BossTips

function BossTips.Of(npc)
    local key = "tip_" .. npc
    local text = L[key]
    return text ~= key and text or nil
end
