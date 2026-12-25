--[[
  QuestBox: the quests of the dungeon on its overview (the "quests" service's ForInstance: this character's, in its
  order - to turn in, in the log, to take, later, done) as the core's quest rows (Sendit.Widgets.QuestRow: the game's
  quest sign, name, level, step, the log's progress or what to do); at most MAX, then "+N more" (a click opens the
  first of them). A click opens the quest in Sendit Quests, the tooltip names its state. Nothing without the module
  or without quests.
  QuestBox.Create(parent) -> q;  q:Set(d, width) -> height (0: none);  q:Release()
]]
local _, ns = ...
local T, S = Sendit.Theme, ns.Style
local L = ns.L
local Box = {}
ns.QuestBox = Box

local MAX = 8
local STATE = { ready = { "questReady", "success" }, active = { "questActive", "warning" }, open = { "questOpen", "text" },
    later = { "questLater", "textMuted" }, done = { "questDone", "textDim" } }

local function Tip(tip, e)
    local state = STATE[e.state] or STATE.later  -- a state it does not know is never "to take"
    tip:SetText(e.name or "", T.Color("text"))
    tip:AddLine(L[state[1]], T.Color(state[2]))
    tip:AddLine(L.questTip, T.Color("textMuted"))
end

local function Row(q)
    local r = Sendit.Widgets.QuestRow(q)
    r.tip = Tip
    r:SetScript("OnClick", function(self)
        local svc = Sendit.Service("quests")
        if svc and svc.Open then svc.Open(self.quest.id) end
    end)
    return r
end

local function Set(q, d, width)
    local svc = Sendit.Service("quests")
    local list = d and d.map ~= 0 and svc and svc.ForInstance and svc.ForInstance(d.map) or nil
    if not list or #list == 0 then
        q:Hide()
        return 0
    end
    q:SetWidth(width)
    q.caption:SetText(L.questsHere)
    local y, used = 36, 0
    for i = 1, math.min(#list, MAX) do
        used = used + 1
        local r = q.rows[used] or Row(q)
        q.rows[used] = r
        r:SetWidth(width - 24)
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", 12, -y)
        r:Show()
        y = y + r:SetQuest(list[i]) + 4
    end
    for i = used + 1, #q.rows do q.rows[i]:Hide() end
    local rest = #list - used
    q.more:SetShown(rest > 0)
    if rest > 0 then
        q.more.quest = list[used + 1].id
        q.more.text:SetText(L.moreQuests:format(rest))
        q.more:SetSize(q.more.text:GetStringWidth() + 8, 18)
        q.more:ClearAllPoints()
        q.more:SetPoint("TOPLEFT", 38, -y)
        y = y + 22
    end
    q:SetHeight(y + 6)
    q:Show()
    return y + 6
end

function Box.Create(parent)
    local q = CreateFrame("Frame", nil, parent)
    ns.Section.Head(q)
    q.rows = {}
    q.more = CreateFrame("Button", nil, q)
    q.more.text = T.Text(q.more, S.font.caption, "textDim")
    q.more.text:SetPoint("LEFT")
    T.Fill(q.more, "hover", "HIGHLIGHT"):SetAllPoints()
    q.more:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(L.questTip, T.Color("text"))
        GameTooltip:Show()
    end)
    q.more:SetScript("OnLeave", function() GameTooltip:Hide() end)
    q.more:SetScript("OnClick", function(self)
        local svc = Sendit.Service("quests")
        if svc and svc.Open then svc.Open(self.quest) end
    end)
    q.more:Hide()
    q.Set = Set
    function q:Release() for _, r in ipairs(self.rows) do r:Hide() end end
    return q
end
