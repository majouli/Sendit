--[[
  CavePanel: what lies in a cave (CaveTargets) as one list in two homes - beside the map window (where an instance
  shows its run panel) and as the compact map's flag popup. Groups dungeons, exits, quests under a quiet heading
  with a hairline; a row: its mark (the round portal, the exit sign, the quest disc), its name, its floor as a
  small numbered tile; the one the way leads to: a gold bar at its left, its name and tile in gold. A click shows
  the way there (the one lit: drops it; the popup closes); a right click opens a dungeon's map or a quest.
  The popup closes on a click elsewhere (the click still reaches the game), Escape or the flag again.
  CavePanel.Create(window) -> panel;  panel:ShowFor(id | nil) (nothing there: hidden);  panel:Place();  panel:Paint()
  CavePanel.Popup(anchor, id)
]]
local _, ns = ...
local T, W = Sendit.Theme, Sendit.Widgets
local L = ns.L
local CavePanel = {}
ns.CavePanel = CavePanel

local WIDTH, PAD = 290, 14           -- the window's panel
local POP_WIDTH, POP_PAD = 236, 10   -- the popup
local ROW, HEAD, MARK, TILE, GAP = 26, 22, 18, 16, 8
local GROUPS = { { "door", "caveDungeons" }, { "exit", "caveExits" }, { "quest", "quests" } }
local QUEST = { ready = { "success", "?" }, active = { "warning", "!" }, open = { "accent", "!" } }
local DOOR_ICON = "Interface\\Icons\\Spell_Arcane_PortalIronForge"
local EXIT_ICON = "Interface\\AddOns\\Sendit_Maps\\Media\\Exit"
local MASK = "Interface\\CharacterFrame\\TempPortraitAlphaMask"

-- the list: rows under headings in a frame of a fixed width; list:Fill(id) -> height
local List = {}

local function Click(row, button)
    local list, t = row.list, row.target
    if button == "RightButton" then
        if t.kind == "door" and ns.Catalog.Has(t.target) then return ns.Window.Open(t.target) end
        local svc = t.kind == "quest" and Sendit.Service("quests")
        if svc and svc.Open then svc.Open(t.quest) end
        return
    end
    if ns.CaveTargets.IsGoal(list.id, t) then ns.Nav.Clear() else ns.CaveTargets.Go(list.id, t) end
    if list.onPick then list.onPick() end
end

local function Row(list)
    local r = CreateFrame("Button", nil, list.frame)
    r.list = list
    r:SetSize(list.width, ROW)
    r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    T.Fill(r, "hover", "HIGHLIGHT"):SetAllPoints()
    r.lit = T.Fill(r, "selected", "BACKGROUND")
    r.lit:SetAllPoints()
    r.bar = T.Fill(r, "accent", "ARTWORK")
    r.bar:SetWidth(2)
    r.bar:SetPoint("TOPLEFT")
    r.bar:SetPoint("BOTTOMLEFT")
    r.icon = r:CreateTexture(nil, "ARTWORK")  -- a dungeon's portal, round
    r.icon:SetSize(MARK, MARK)
    r.icon:SetPoint("LEFT", 8, 0)
    r.icon:SetTexture(DOOR_ICON)
    pcall(r.icon.SetMask, r.icon, MASK)
    r.exit = r:CreateTexture(nil, "ARTWORK")
    r.exit:SetSize(MARK, MARK)
    r.exit:SetPoint("CENTER", r.icon)
    r.exit:SetTexture(EXIT_ICON)
    T.Paint(r.exit, "danger")
    r.disc = T.Circle(r, "accent", MARK, "ARTWORK")
    r.disc:SetPoint("CENTER", r.icon)
    r.sign = T.Text(r, "small", "onAccent", "OVERLAY")
    T.NoShadow(r.sign)
    r.sign:SetPoint("CENTER", r.icon, "CENTER", 0, 0)
    r.tile = CreateFrame("Frame", nil, r)
    r.tile:SetSize(TILE, TILE)
    r.tile:SetPoint("RIGHT", -6, 0)
    r.tile.bg = T.Fill(r.tile, "panelAlt", "BACKGROUND", 0, 1)
    r.tile.bg:SetAllPoints()
    T.Border(r.tile, "border")
    r.tile.num = T.Text(r.tile, "caption", "text", "OVERLAY")
    r.tile.num:SetPoint("CENTER", 0, 0)
    r.name = T.Text(r, "label", "text")
    r.name:SetPoint("LEFT", r.icon, "RIGHT", GAP, 0)
    r.name:SetPoint("RIGHT", r.tile, "LEFT", -GAP, 0)
    r.name:SetJustifyH("LEFT")
    r.name:SetWordWrap(false)
    r:SetScript("OnClick", Click)
    r:SetScript("OnEnter", function(self)
        local t = self.target
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(t.name, T.Color("text"))
        local cr, cg, cb = T.Color("textDim")
        GameTooltip:AddLine(L.onLevel:format(t.level or 1), cr, cg, cb)
        local tip = t.kind == "door" and L.doorTip or t.kind == "quest" and L.questWayTip or L.wayTip
        GameTooltip:AddLine(tip, cr, cg, cb, true)
        GameTooltip:Show()
    end)
    r:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return r
end

local function Head(list)
    local h = CreateFrame("Frame", nil, list.frame)
    h:SetSize(list.width, HEAD)
    h.text = T.Text(h, "caption", "textMuted")
    h.text:SetPoint("BOTTOMLEFT", 4, 5)
    h.rule = T.Fill(h, "divider", "ARTWORK")
    h.rule:SetHeight(1)
    h.rule:SetPoint("BOTTOMLEFT", 0, 0)
    h.rule:SetPoint("BOTTOMRIGHT", 0, 0)
    return h
end

local function Mark(row, t)
    local quest = t.kind == "quest" and QUEST[t.state] or nil
    row.disc:SetShown(quest ~= nil)
    row.sign:SetShown(quest ~= nil)
    row.icon:SetShown(t.kind == "door")
    row.exit:SetShown(t.kind == "exit")
    if quest then
        T.Paint(row.disc, quest[1])
        row.sign:SetText(quest[2])
    end
end

function List:Fill(id)
    self.id = id
    local targets = id and ns.CaveTargets.Of(id) or {}
    local y, r, h = 0, 0, 0
    for _, group in ipairs(GROUPS) do
        local first = true
        for _, t in ipairs(targets) do
            if t.kind == group[1] then
                if first then
                    first = false
                    h = h + 1
                    local head = self.heads[h] or Head(self)
                    self.heads[h] = head
                    head:ClearAllPoints()
                    head:SetPoint("TOPLEFT", 0, -y)
                    head.text:SetText(L[group[2]])
                    head:Show()
                    y = y + HEAD + 2
                end
                r = r + 1
                local row = self.rows[r] or Row(self)
                self.rows[r] = row
                row.target = t
                row:ClearAllPoints()
                row:SetPoint("TOPLEFT", 0, -y)
                Mark(row, t)
                row.name:SetText(t.name)
                row.tile.num:SetText(t.level or 1)
                row:Show()
                y = y + ROW
            end
        end
        if not first then y = y + 4 end
    end
    for i = h + 1, #self.heads do self.heads[i]:Hide() end
    for i = r + 1, #self.rows do self.rows[i]:Hide() end
    self.count = r
    self:Paint()
    return y
end

function List:Paint()
    for i = 1, self.count or 0 do
        local row = self.rows[i]
        local goal = ns.CaveTargets.IsGoal(self.id, row.target)
        row.lit:SetShown(goal)
        row.bar:SetShown(goal)
        T.Paint(row.name, goal and "accent" or "text")
        T.Paint(row.tile.bg, goal and "accent" or "panelAlt", 1)
        T.Paint(row.tile.num, goal and "onAccent" or "text")
    end
end

local function NewList(frame, width)
    local list = { frame = frame, width = width, rows = {}, heads = {}, count = 0 }
    for name, fn in pairs(List) do list[name] = fn end
    ns.Nav.OnChange(function() if frame:IsVisible() then list:Paint() end end)
    return list
end

-- beside the window
local Methods = {}

function Methods:ShowFor(id)
    self.id = id
    local height = self.list:Fill(id)
    self:SetShown(self.list.count > 0)
    self.scroll.content:SetHeight(math.max(1, height))
    if self:IsShown() then self:Place() end
end

function Methods:Paint() self.list:Paint() end
function Methods:Place() ns.BossPanel.Beside(self, self.window, WIDTH) end

function CavePanel.Create(window)
    local panel = CreateFrame("Frame", nil, window)
    for name, fn in pairs(Methods) do panel[name] = fn end
    panel.window = window
    panel:SetWidth(WIDTH)
    panel:Hide()
    T.Fill(panel, "bg", "BACKGROUND"):SetAllPoints()
    T.Border(panel, "border")
    panel.title = T.Text(panel, "small", "textMuted")
    panel.title:SetPoint("TOPLEFT", PAD, -PAD)
    panel.scroll = W.ScrollArea(panel)
    panel.scroll:SetPoint("TOPLEFT", panel.title, "BOTTOMLEFT", 0, -6)
    panel.scroll:SetPoint("BOTTOMRIGHT", -PAD + 4, PAD)
    panel.list = NewList(panel.scroll.content, WIDTH - 2 * PAD - 8)
    function panel:Texts() self.title:SetText(L.caveTitle) end
    panel:Texts()
    ns.CaveQuests.OnChange(function() if panel:IsShown() then panel:ShowFor(panel.id) end end)
    return panel
end

-- the compact map's flag popup
local popup

local function BuildPopup()
    popup = CreateFrame("Frame", "SenditMapsCaveTargets", UIParent)
    Sendit.ownFrames[popup] = true
    popup:SetFrameStrata("FULLSCREEN_DIALOG")
    popup:SetClampedToScreen(true)
    popup:SetWidth(POP_WIDTH)
    popup:EnableMouse(true)
    popup:Hide()
    tinsert(UISpecialFrames, "SenditMapsCaveTargets")
    T.Fill(popup, "panel", "BACKGROUND", 0, 1):SetAllPoints()
    T.Border(popup, "border")
    local edge = T.Fill(popup, "accent", "ARTWORK")
    edge:SetPoint("TOPLEFT")
    edge:SetPoint("TOPRIGHT")
    edge:SetHeight(2)
    popup.title = T.Text(popup, "small", "textMuted")
    popup.title:SetPoint("TOPLEFT", POP_PAD + 4, -POP_PAD - 2)
    popup.body = CreateFrame("Frame", nil, popup)
    popup.body:SetPoint("TOPLEFT", POP_PAD, -POP_PAD - 16)
    popup.body:SetSize(POP_WIDTH - 2 * POP_PAD, 1)
    popup.list = NewList(popup.body, POP_WIDTH - 2 * POP_PAD)
    popup.list.onPick = function() popup:Hide() end
    popup:RegisterEvent("GLOBAL_MOUSE_DOWN")
    popup:SetScript("OnEvent", function(self)
        if not self:IsShown() or self:IsMouseOver() then return end
        if self.anchor and self.anchor:IsMouseOver() then return end  -- the flag toggles it itself
        self:Hide()
    end)
end

function CavePanel.Popup(anchor, id)
    if not popup then BuildPopup() end
    if popup:IsShown() and popup.anchor == anchor then return popup:Hide() end
    popup.anchor = anchor
    popup.title:SetText(L.caveTargets)
    local height = popup.list:Fill(id)
    popup.body:SetHeight(math.max(1, height))
    popup:SetHeight(height + 2 * POP_PAD + 16)
    popup:ClearAllPoints()
    popup:SetPoint("BOTTOMRIGHT", anchor, "BOTTOMLEFT", -4, 0)
    popup:Show()
    T.FadeIn(popup, 0.12, 4)
end
