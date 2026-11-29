--[[
  RunPanel: the panel beside the map window for the instance shown - this run (time, gold, experience,
  bosses down; RunStats) and the instance's quests from the "quests" service: to turn in, in the log (with
  their objectives), can be taken, not yet (level or an earlier quest). A quest row opens the quest in
  Sendit Quests, a right click pins its giver. The boss panel lies over it while a boss is shown.
  RunPanel.Create(window) -> panel;  panel:ShowFor(id);  panel:Place()
]]
local _, ns = ...
local T, W = Sendit.Theme, Sendit.Widgets
local L = ns.L
local RunPanel = {}
ns.RunPanel = RunPanel

local WIDTH, PAD, ROW, LINE = 290, 14, 22, 15
local STATE = {  -- role of the mark, its sign, the label
    ready = { "success", "?", "questReady" }, active = { "warning", "!", "questActive" },
    open = { "accent", "!", "questOpen" }, later = { "textMuted", "!", "questLater" },
}

local function Clock(seconds)
    local h, m, s = math.floor(seconds / 3600), math.floor(seconds / 60) % 60, seconds % 60
    if h > 0 then return ("%d:%02d:%02d"):format(h, m, s) end
    return ("%d:%02d"):format(m, s)
end

local function Gold(copper)
    if copper >= 10000 then copper = copper - copper % 100 end  -- copper only below a gold
    local fn = C_CurrencyInfo and C_CurrencyInfo.GetCoinTextureString
    if fn then
        local ok, text = pcall(fn, copper)
        if ok and type(text) == "string" then return text end
    end
    return ("%dg %ds %dc"):format(math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100)
end

local function Short(n)
    if n >= 10000 then return ("%.1fk"):format(n / 1000) end
    return tostring(math.floor(n))
end

local function Tile(parent)
    local t = CreateFrame("Frame", nil, parent)
    t:SetHeight(46)
    T.Fill(t, "panelAlt", "BACKGROUND"):SetAllPoints()
    t.label = T.Text(t, "caption", "textMuted")
    t.label:SetPoint("TOPLEFT", 8, -6)
    t.value = T.Text(t, "label", "text")
    t.value:SetPoint("TOPLEFT", t.label, "BOTTOMLEFT", 0, -3)
    t.value:SetPoint("RIGHT", -6, 0)
    t.sub = T.Text(t, "caption", "textDim")
    t.sub:SetPoint("TOPLEFT", t.value, "BOTTOMLEFT", 0, -1)
    return t
end

local function QuestRow(parent)
    local r = CreateFrame("Button", nil, parent)
    r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    r.hover = T.Fill(r, "hover", "BACKGROUND")
    r.hover:SetAllPoints()
    r.hover:Hide()
    r.mark = T.Circle(r, "accent", 16, "ARTWORK")
    r.mark:SetPoint("TOPLEFT", 2, -3)
    r.sign = T.Text(r, "caption", "onAccent", "OVERLAY")
    r.sign:SetPoint("CENTER", r.mark)
    T.NoShadow(r.sign)
    r.name = T.Text(r, "label", "text")
    r.name:SetPoint("TOPLEFT", r.mark, "TOPRIGHT", 7, 0)
    r.name:SetPoint("RIGHT", -30, 0)
    r.level = T.Text(r, "small", "textMuted")
    r.level:SetPoint("TOPRIGHT", -4, -3)
    r.lines = {}
    r:SetScript("OnEnter", function(self)
        self.hover:Show()
        local q = self.quest
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(q.name, T.Color("text"))
        local cr, cg, cb = T.Color("textDim")
        GameTooltip:AddLine(L[STATE[q.state][3]], T.Color(STATE[q.state][1]))
        GameTooltip:AddLine(L.questLevel:format(q.level), cr, cg, cb)
        if q.why == "level" then GameTooltip:AddLine(L.questFrom:format(q.minLevel), T.Color("warning")) end
        if q.why == "quest" then GameTooltip:AddLine(L.questNeedsQuest, T.Color("warning")) end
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

local Methods = {}

function Methods:Place()
    ns.BossPanel.Beside(self, self.window, WIDTH)
end

function Methods:PaintRun()
    local stats = self.id and ns.RunStats.Get(self.id)
    self.clock:SetText(stats and Clock(stats.seconds) or "--:--")
    T.Paint(self.clock, stats and (stats.done and "success" or stats.running and "text" or "textDim") or "textMuted")
    self.state:SetText(not stats and L.runIdle or stats.done and L.runDone or not stats.running and L.runAway or "")
    local hours = stats and math.max(stats.seconds, 60) / 3600
    self.gold.value:SetText(stats and Gold(stats.gold) or "-")
    self.gold.sub:SetText(stats and stats.gold > 0 and L.perHour:format(Gold(math.floor(stats.gold / hours))) or "")
    self.xp.value:SetText(stats and Short(stats.xp) or "-")
    self.xp.sub:SetText(stats and stats.xp > 0 and L.perHour:format(Short(stats.xp / hours)) or "")
    local down, all = 0, 0
    local svc = Sendit.Service("dungeons")
    for _, b in ipairs(self.id and ns.bossPins[self.id] or {}) do
        local info = svc and svc.Boss and svc.Boss(b.npc)
        if info and not info.rare then
            all = all + 1
            if ns.Kills.Killed(self.id, info.enc, b.npc) then down = down + 1 end
        end
    end
    self.bosses.value:SetText(all > 0 and ("%d / %d"):format(down, all) or "-")
    self.ticking = stats ~= nil and stats.running and not stats.done
end

function Methods:PaintQuests()
    local svc = Sendit.Service("quests")
    local list = svc and svc.ForInstance and self.id and svc.ForInstance(self.id)
    local content, y = self.list.content, 0
    for i, q in ipairs(list or {}) do
        local r = self.rows[i] or QuestRow(content)
        self.rows[i] = r
        r.quest = q
        local look = STATE[q.state]
        T.Paint(r.mark, look[1])
        r.sign:SetText(look[2])
        r.name:SetText(q.name)
        T.Paint(r.name, q.state == "later" and "textMuted" or "text")
        r.level:SetText(q.level)
        local lines = q.progress or {}
        for j, text in ipairs(lines) do
            local fs = r.lines[j] or T.Text(r, "small", "textDim")
            r.lines[j] = fs
            fs:ClearAllPoints()
            fs:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -3 - (j - 1) * LINE)
            fs:SetPoint("RIGHT", -4, 0)
            fs:SetText(text)
            fs:Show()
        end
        for j = #lines + 1, #r.lines do r.lines[j]:Hide() end
        local h = ROW + #lines * LINE
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", 0, -y)
        r:SetPoint("RIGHT")
        r:SetHeight(h)
        r:Show()
        y = y + h + 4
    end
    for i = #(list or {}) + 1, #self.rows do self.rows[i]:Hide() end
    content:SetHeight(math.max(1, y))
    self.count:SetText(list and #list > 0 and #list or "")
    self.empty:SetShown(not list or #list == 0)
    self.empty:SetText(svc and L.noQuests or L.questsOff)
end

function Methods:ShowFor(id)
    self.id = id
    self.list:SetVerticalScroll(0)
    self:PaintRun()
    self:PaintQuests()
    self:Place()
    self:Show()
end

function Methods:Refresh()
    if not self:IsShown() then return end
    self:PaintRun()
    self:PaintQuests()
end

function RunPanel.Create(window)
    local panel = CreateFrame("Frame", nil, window)
    for name, fn in pairs(Methods) do panel[name] = fn end
    panel.rows, panel.window = {}, window
    panel:SetWidth(WIDTH)
    panel:Hide()
    T.Fill(panel, "bg", "BACKGROUND"):SetAllPoints()
    T.Border(panel, "border")

    local title = T.Text(panel, "small", "textMuted")
    title:SetPoint("TOPLEFT", PAD, -PAD)
    title:SetText(L.runTitle)
    panel.titleText = title
    panel.clock = T.Text(panel, "hero", "text")
    panel.clock:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6)
    panel.state = T.Text(panel, "small", "textDim")
    panel.state:SetPoint("BOTTOMLEFT", panel.clock, "BOTTOMRIGHT", 10, 3)
    panel.state:SetPoint("RIGHT", -PAD, 0)

    local tiles = {}
    for i, key in ipairs({ "runGold", "runXp", "runBosses" }) do
        local t = Tile(panel)
        t.key = key
        tiles[i] = t
    end
    local tw = (WIDTH - 2 * PAD - 2 * 6) / 3
    for i, t in ipairs(tiles) do
        t:SetWidth(tw)
        t:SetPoint("TOPLEFT", panel.clock, "BOTTOMLEFT", (i - 1) * (tw + 6), -12)
    end
    panel.gold, panel.xp, panel.bosses = tiles[1], tiles[2], tiles[3]

    local rule = T.Fill(panel, "border", "ARTWORK")
    rule:SetHeight(1)
    rule:SetPoint("TOPLEFT", tiles[1], "BOTTOMLEFT", 0, -16)
    rule:SetPoint("RIGHT", -PAD, 0)
    local heading = T.Text(panel, "heading", "text")
    heading:SetPoint("TOPLEFT", rule, "BOTTOMLEFT", 0, -12)
    panel.heading = heading
    panel.count = T.Text(panel, "small", "textMuted")
    panel.count:SetPoint("LEFT", heading, "RIGHT", 8, 0)

    panel.list = W.ScrollArea(panel)
    panel.list:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 0, -10)
    panel.list:SetPoint("BOTTOMRIGHT", -PAD + 4, PAD)
    panel.empty = T.Text(panel.list.content, "note", "textMuted")
    panel.empty:SetPoint("TOPLEFT")
    panel.empty:SetPoint("RIGHT")
    panel.empty:SetWordWrap(true)
    panel.empty:SetJustifyH("LEFT")

    -- labels follow a language switch
    function panel:Texts()
        title:SetText(L.runTitle)
        heading:SetText(L.quests)
        for _, t in ipairs(tiles) do t.label:SetText(L[t.key]) end
    end
    panel:Texts()
    panel:SetScript("OnShow", function(self)  -- also when the window opens again on the same instance
        self:Texts()
        self:Refresh()
    end)

    local wait = 0
    panel:SetScript("OnUpdate", function(self, elapsed)
        wait = wait + elapsed
        if wait < 1 or not self.ticking then return end
        wait = 0
        self:PaintRun()
    end)
    ns.RunStats.OnChange(function() if panel:IsShown() then panel:PaintRun() end end)

    local pending
    local events = CreateFrame("Frame", nil, panel)
    for _, e in ipairs({ "QUEST_LOG_UPDATE", "QUEST_ACCEPTED", "QUEST_TURNED_IN", "QUEST_REMOVED", "PLAYER_LEVEL_UP" }) do
        events:RegisterEvent(e)
    end
    events:SetScript("OnEvent", function()
        if pending or not panel:IsShown() then return end
        pending = true
        C_Timer.After(0.3, function()
            pending = nil
            if panel:IsShown() then panel:PaintQuests() end
        end)
    end)
    return panel
end
