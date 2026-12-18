--[[
  RunQuests: the run panel's quest rows - the game's quest sign (QuestLook, a check once turned in), name, level, the
  chain's step or the level it waits for, the log's objective lines (else what to do in short), and for a quest in the
  log a spyglass that follows its goals on the map (QuestTrack; followed: the map shows the level of its nearest goal
  and its marks flash). Tooltip: state, level, step, why not yet, what to do; a click opens the quest in Sendit
  Quests, a right click pins its giver.
  RunQuests.Fill(rows, list, parent) the rows for the "quests" service's list (rows made on parent as needed, the rest hidden)
]]
local _, ns = ...
local T = Sendit.Theme
local L = ns.L
local RunQuests = {}
ns.RunQuests = RunQuests

local ROW, LINE = 22, 15
local CHECK = "Interface\\RaidFrame\\ReadyCheck-Ready"
local SIGN, FOLLOW = 18, 16  -- a quest row's sign (QuestLook); the spyglass
local SPYGLASS = "Interface\\Icons\\INV_Misc_Spyglass_03"
local STATE = {  -- the label's colour role, the label
    ready = { "success", "questReady" }, active = { "warning", "questActive" },
    open = { "accent", "questOpen" }, later = { "textMuted", "questLater" },
    done = { "success", "questDone" },
}

local function QuestRow(parent)
    local r = CreateFrame("Button", nil, parent)
    r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    r.hover = T.Fill(r, "hover", "BACKGROUND")
    r.hover:SetAllPoints()
    r.hover:Hide()
    r.mark = r:CreateTexture(nil, "ARTWORK")  -- the game's quest sign (QuestLook)
    r.mark:SetSize(SIGN, SIGN)
    r.mark:SetPoint("TOPLEFT", 1, -1)
    r.check = r:CreateTexture(nil, "OVERLAY")  -- turned in
    r.check:SetSize(14, 14)
    r.check:SetPoint("CENTER", r.mark)
    r.check:SetTexture(CHECK)
    r.name = T.Text(r, "label", "text")
    r.name:SetPoint("TOPLEFT", r.mark, "TOPRIGHT", 7, 0)
    r.name:SetPoint("RIGHT", -30, 0)
    r.sub = T.Text(r, "small", "textMuted")  -- under the name (made after it): the chain's step, the level it waits for
    r.sub:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -2)
    r.sub:SetPoint("RIGHT", -4, 0)
    r.sub:SetJustifyH("LEFT")
    r.level = T.Text(r, "small", "textMuted")
    r.level:SetPoint("TOPRIGHT", -4, -3)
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
    r.lines = {}
    r:SetScript("OnEnter", function(self)
        self.hover:Show()
        local q = self.quest
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(q.name, T.Color("text"))
        local cr, cg, cb = T.Color("textDim")
        GameTooltip:AddLine(L[STATE[q.state][2]], T.Color(STATE[q.state][1]))
        GameTooltip:AddLine(L.questLevel:format(q.level), cr, cg, cb)
        if q.steps then GameTooltip:AddLine(L.questStep:format(q.step, q.steps), cr, cg, cb) end
        if q.why == "level" then GameTooltip:AddLine(L.questFrom:format(q.minLevel), T.Color("warning")) end
        if q.why == "quest" then GameTooltip:AddLine(L.questNeedsQuest, T.Color("warning")) end
        if q.goal then GameTooltip:AddLine(q.goal, 1, 1, 1, true) end
        if q.extra then GameTooltip:AddLine(L.questExtraTip, cr, cg, cb, true) end
        GameTooltip:AddLine(L.questTip, cr, cg, cb)
        if q.state == "open" or q.state == "later" then GameTooltip:AddLine(L.questPinTip, cr, cg, cb) end
        GameTooltip:Show()
    end)
    r:SetScript("OnLeave", function(self)
        self.hover:Hide()
        GameTooltip:Hide()
    end)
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
        r.quest = q
        local done = q.state == "done"
        ns.QuestLook.Paint(r.mark, q.state)
        r.follow:SetShown(q.state == "active")
        if q.state == "active" then r:PaintFollow() end
        r.name:SetPoint("RIGHT", q.state == "active" and -(30 + FOLLOW + 4) or -30, 0)
        r.check:SetShown(done)
        r.name:SetText(q.name)
        T.Paint(r.name, (q.state == "later" or done) and "textMuted" or "text")
        r.level:SetText(q.level)
        local parts = {}
        if q.steps then parts[#parts + 1] = L.questStep:format(q.step, q.steps) end
        if q.why == "level" then parts[#parts + 1] = L.questFrom:format(q.minLevel) end
        r.sub:SetText(table.concat(parts, ", "))
        r.sub:SetShown(#parts > 0)
        local below = #parts > 0 and LINE or 0
        local lines = q.progress or (q.goal and { q.goal }) or {}
        for j, text in ipairs(lines) do
            local fs = r.lines[j] or T.Text(r, "small", "textDim")
            r.lines[j] = fs
            fs:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -3 - below - (j - 1) * LINE)
            fs:SetPoint("RIGHT", -4, 0)
            fs:SetText(text)
            fs:Show()
        end
        for j = #lines + 1, #r.lines do r.lines[j]:Hide() end
        r:SetHeight(ROW + below + #lines * LINE)
    end
    for i = #list + 1, #rows do rows[i]:Hide() end
end
