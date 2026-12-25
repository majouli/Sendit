--[[
  BossTactics: the boss card's tactic from Sendit Dungeons' "dungeons" service - the same card as its boss page
  (TacticsCard without its own head: the role tabs, the summary set apart, the role's lines numbered) under the panel's
  section caption like its other sections (folded there, BossFold "tactics"); the role is the boss page's.
  BossTactics.Of(npc, enc) -> { sum, role, lines, groups = { { role, lines }, ... } } | nil (none, or no Dungeons module)
  BossTactics.Card(parent, onChange) -> card | nil (no Dungeons module);  card:Set({ npc, enc }, width) -> height (0: none)
    onChange(): a fold or the role changed (the body lays out again)
]]
local _, ns = ...
local BossTactics = {}
ns.BossTactics = BossTactics

function BossTactics.Of(npc, enc)  -- by the npc, else (a boss without one) by its encounter
    local svc = Sendit.Service("dungeons")
    local ok, tactic = pcall(function() return svc and svc.Tactics and svc.Tactics({ npc = npc, enc = enc }) end)
    return ok and type(tactic) == "table" and tactic or nil
end

function BossTactics.Card(parent, onChange)
    local svc = Sendit.Service("dungeons")
    if not (svc and svc.TacticsCard) then return nil end
    local ok, card = pcall(svc.TacticsCard, parent, {
        compact = true,
        headless = true,  -- the card's caption is the panel's own, like its other sections
        onChange = onChange,
    })
    return ok and card or nil
end
