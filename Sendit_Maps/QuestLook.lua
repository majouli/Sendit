--[[
  QuestLook: a quest's state as the game's own quest sign (the run panel's rows, the quest marks on the map):
  "!" yellow to take, grey waiting (level, an earlier quest); "?" yellow to turn in, grey in the log not done.
  QuestLook.Paint(tex, state) -> shown (false for "done": no sign)
]]
local _, ns = ...
local QuestLook = {}
ns.QuestLook = QuestLook

local TAKE = "Interface\\GossipFrame\\AvailableQuestIcon"
local TURN = "Interface\\GossipFrame\\ActiveQuestIcon"
local LOOK = { open = { TAKE, false }, later = { TAKE, true }, ready = { TURN, false }, active = { TURN, true } }

function QuestLook.Paint(tex, state)
    local look = LOOK[state]
    tex:SetShown(look ~= nil)
    if not look then return false end
    tex:SetTexture(look[1])
    tex:SetDesaturated(look[2])
    return true
end
