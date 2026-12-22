--[[
  QuestBox: the quests of the dungeon at its page's end (the "quests" service's ForInstance: this character's, in its
  order - to turn in, in the log, to take, later, done) - a dot in the state's colour, the name and level, the state in
  words (the log's progress while active). A click opens the quest in Sendit Quests. Nothing without the module or
  without quests.
  QuestBox.Create(parent) -> q;  q:Set(d, width) -> height (0: none);  q:Release()
]]
local _, ns = ...
local T, S = Sendit.Theme, ns.Style
local L = ns.L
local Box = {}
ns.QuestBox = Box

local ROW, MAX = 34, 12
local STATE = { ready = { "questReady", "success" }, active = { "questActive", "warning" }, open = { "questOpen", "accent" },
    later = { "questLater", "textMuted" }, done = { "questDone", "textDim" } }

local function Row(q)
    local r = CreateFrame("Button", nil, q)
    r:SetHeight(ROW)
    T.Fill(r, "hover", "HIGHLIGHT"):SetAllPoints()
    r.dot = T.Circle(r, "accent", 8, "ARTWORK")
    r.dot:SetPoint("TOPLEFT", 4, -7)
    r.name = T.Text(r, S.font.name, "text")
    r.name:SetPoint("TOPLEFT", 20, -2)
    r.name:SetJustifyH("LEFT")
    r.state = T.Text(r, S.font.caption, "textMuted")
    r.state:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -3)
    r.state:SetJustifyH("LEFT")
    r:SetScript("OnClick", function(self)
        local svc = Sendit.Service("quests")
        if svc and svc.Open then svc.Open(self.quest) end
    end)
    r:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(self.name:GetText() or "", T.Color("text"))
        GameTooltip:AddLine(L.questTip, T.Color("textMuted"))
        GameTooltip:Show()
    end)
    r:SetScript("OnLeave", function() GameTooltip:Hide() end)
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
        local e = list[i]
        local state = STATE[e.state] or STATE.later  -- a state it does not know is never "to take"
        used = used + 1
        local r = q.rows[used] or Row(q)
        q.rows[used] = r
        r.quest = e.id
        r:SetWidth(width - 24)
        r.name:SetWidth(width - 60)
        r.name:SetText(e.level and ("%s  [%d]"):format(e.name, e.level) or e.name)
        local words = L[state[1]]
        if e.state == "active" and e.progress and e.progress[1] then words = words .. ": " .. tostring(e.progress[1]) end
        r.state:SetWidth(width - 60)
        r.state:SetText(words)
        T.Paint(r.dot, state[2])
        T.Paint(r.state, state[2])
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", 12, -y)
        r:Show()
        y = y + ROW + 4
    end
    for i = used + 1, #q.rows do q.rows[i]:Hide() end
    q:SetHeight(y + 6)
    q:Show()
    return y + 6
end

function Box.Create(parent)
    local q = CreateFrame("Frame", nil, parent)
    T.Fill(q, S.surface.card, "BACKGROUND"):SetAllPoints()
    q.glyph = q:CreateTexture(nil, "ARTWORK")
    q.glyph:SetSize(14, 14)
    q.glyph:SetPoint("TOPLEFT", 12, -11)
    Sendit.Glyphs.Set(q.glyph, "quest", "accent")
    q.caption = T.Text(q, S.font.caption, "accent")
    q.caption:SetPoint("TOPLEFT", 32, -12)
    q.rows = {}
    q.Set = Set
    function q:Release() for _, r in ipairs(self.rows) do r:Hide() end end
    return q
end
