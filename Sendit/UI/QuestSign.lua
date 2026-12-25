--[[
  QuestSign: a quest's state as the game's own quest sign (quest rows, quest marks on a map):
  "!" yellow to take, grey waiting (level, an earlier quest); "?" yellow to turn in, grey in the log not done.
  Sendit.QuestSign.Paint(tex, state) -> shown (false for "done" and an unknown state: no sign)
]]
local _, ns = ...
local QuestSign = {}
ns.QuestSign = QuestSign

local TAKE = "Interface\\GossipFrame\\AvailableQuestIcon"
local TURN = "Interface\\GossipFrame\\ActiveQuestIcon"
local LOOK = { open = { TAKE, false }, later = { TAKE, true }, ready = { TURN, false }, active = { TURN, true } }

function QuestSign.Paint(tex, state)
    local look = LOOK[state]
    tex:SetShown(look ~= nil)
    if not look then return false end
    tex:SetTexture(look[1])
    tex:SetDesaturated(look[2])
    return true
end
