--[[
  RunQuests: the run panel's quest rows - the core's quest row (Sendit.Widgets.QuestRow: the game's quest sign, name,
  level, step, objective lines) and for a quest in the log a spyglass that follows its goals on the map (QuestTrack;
  followed: the map shows the level of its nearest goal and its marks flash). Tooltip: state, level, step, why not
  yet, what to do; a click opens the quest in Sendit Quests, a right click pins its giver.
  RunQuests.Fill(rows, list, parent) the rows for the "quests" service's list (rows made on parent as needed, the rest hidden)
]]
local _, ns = ...
local T, CL = Sendit.Theme, Sendit.L
local L = ns.L
local RunQuests = {}
ns.RunQuests = RunQuests

local FOLLOW = 16  -- the spyglass
local SPYGLASS = "Interface\\Icons\\INV_Misc_Spyglass_03"
local STATE = {  -- the label's colour role, the label
    ready = { "success", "questReady" }, active = { "warning", "questActive" },
    open = { "accent", "questOpen" }, later = { "textMuted", "questLater" },
    done = { "success", "questDone" },
}

local function Tip(tip, q)
    tip:SetText(q.name, T.Color("text"))
    local cr, cg, cb = T.Color("textDim")
    tip:AddLine(L[STATE[q.state][2]], T.Color(STATE[q.state][1]))
    tip:AddLine(L.questLevel:format(q.level), cr, cg, cb)
    if q.steps then tip:AddLine(CL.QUEST_STEP:format(q.step, q.steps), cr, cg, cb) end
    if q.why == "level" then tip:AddLine(CL.QUEST_FROM:format(q.minLevel), T.Color("warning")) end
    if q.why == "quest" then tip:AddLine(L.questNeedsQuest, T.Color("warning")) end
    if q.goal then tip:AddLine(q.goal, 1, 1, 1, true) end
    if q.extra then tip:AddLine(L.questExtraTip, cr, cg, cb, true) end
    tip:AddLine(L.questTip, cr, cg, cb)
    if q.state == "open" or q.state == "later" then tip:AddLine(L.questPinTip, cr, cg, cb) end
end

local function QuestRow(parent)
    local r = Sendit.Widgets.QuestRow(parent)
    r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    r.tip = Tip
    r.follow = CreateFrame("Button", nil, r)  -- a quest in the log: follow its goals on the map (QuestTrack)
    r.follow:SetSize(FOLLOW, FOLLOW)
    r.follow:SetPoint("TOPRIGHT", -26, -1)
    r.follow.icon = r.follow:CreateTexture(nil, "ARTWORK")
    r.follow.icon:SetAllPoints()
    r.follow.icon:SetTexture(SPYGLASS)
    r.follow:SetScript("OnClick", function(self)
        local id = self:GetParent().quest.id
        ns.QuestTrack.Toggle(id)
        self:GetParent():PaintFollow()
        if ns.QuestTrack.Is(id) then  -- followed now: where its goals are
            ns.Window.ShowQuest(id)
            ns.Overlay.Flash(id)
        end
    end)
    r.follow:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        local id = self:GetParent().quest.id
        GameTooltip:SetText(ns.QuestTrack.Is(id) and L.questUnfollow or L.questFollow, T.Color("text"))
        local map, goals = ns.Window.Current(), false
        for _, q in ipairs(map and ns.InstanceQuests.Of(map) or {}) do
            if q.quest == id and q.kind == "goal" then goals = true end
        end
        if ns.QuestTrack.Is(id) and not goals then GameTooltip:AddLine(L.questNoSpots, T.Color("textMuted")) end
        GameTooltip:Show()
    end)
    r.follow:SetScript("OnLeave", function() GameTooltip:Hide() end)
    function r:PaintFollow()
        local on = ns.QuestTrack.Is(self.quest.id)
        self.follow.icon:SetDesaturated(not on)
        self.follow:SetAlpha(on and 1 or 0.45)
    end
    r:SetScript("OnClick", function(self, button)
        local svc = Sendit.Service("quests")
        if not svc then return end
        if button == "RightButton" then
            local note = svc.PinGiver and svc.PinGiver(self.quest.id)
            local errors = _G["UIErrorsFrame"]
            if type(note) == "string" and errors then pcall(errors.AddMessage, errors, note, 1, 0.82, 0) end
        elseif svc.Open then
            svc.Open(self.quest.id)
        end
    end)
    return r
end

function RunQuests.Fill(rows, list, parent)
    for i, q in ipairs(list) do
        local r = rows[i] or QuestRow(parent)
        rows[i] = r
        local active = q.state == "active"
        r:SetQuest(q, active and (30 + FOLLOW + 4) or 30)
        r.follow:SetShown(active)
        if active then r:PaintFollow() end
    end
    for i = #list + 1, #rows do rows[i]:Hide() end
end
