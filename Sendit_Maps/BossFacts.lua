--[[
  BossFacts: what Sendit Dungeons knows about a boss (its "dungeons" service: level, rank, creature type, abilities,
  the hand-written watch-out line) for the boss card - nil without the Dungeons module.
  BossFacts.Info(npc) -> { min, max, rank, kind, spells } | nil;  BossFacts.Tip(npc) -> text | nil
  BossFacts.Hints(spellID) -> "Interruptible, Area damage" | nil   an ability's hints in one line
  BossFacts.Spell(spellID) -> name, text | nil   an ability's name and description in Dungeons' data language (nil:
    the client's own then)
]]
local _, ns = ...
local BossFacts = {}
ns.BossFacts = BossFacts

local function Service() return Sendit.Service("dungeons") end

function BossFacts.Info(npc)
    local svc = Service()
    return svc and svc.BossInfo and svc.BossInfo(npc) or nil
end

function BossFacts.Hints(spellID)
    local svc = Service()
    local list = svc and svc.Hints and svc.Hints(spellID)
    return list and #list > 0 and table.concat(list, ", ") or nil
end

function BossFacts.Spell(spellID)
    local svc = Service()
    if not (svc and svc.Spell) then return nil end
    return svc.Spell(spellID)
end

function BossFacts.Tip(npc)
    local svc = Service()
    return svc and svc.Tip and svc.Tip(npc) or nil
end
