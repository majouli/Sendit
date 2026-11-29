--[[
  BossPanel: a panel flush beside the map window (right, or left when the screen ends) - the boss whose pin was clicked - portrait, name, its loot with drop chance and
  what it gains you (Sendit Upgrade, when on), and a button to the dungeon browser (opens next to the map).
  BossPanel.Create(window) -> panel;  panel:ShowBoss(npc) / panel:Close().  It moves and hides with the window.
  BossPanel.Beside(panel, window, width): flush on the window's right edge, on its left when the screen ends.
]]
local _, ns = ...
local T, W = Sendit.Theme, Sendit.Widgets
local L = ns.L
local BossPanel = {}
ns.BossPanel = BossPanel

local WIDTH, PAD, ICON, GAP, PER_ROW = 290, 14, 40, 10, 5
local SKULL = "Interface\\TargetingFrame\\UI-TargetingFrame-Skull"

local ratings = Sendit.ItemRatings and Sendit.ItemRatings.New()

local Methods = {}

function Methods:PaintLoot()
    for _, cell in ipairs(self.cells) do
        if cell:IsShown() then cell:Paint(ratings) end
    end
end

function Methods:ShowBoss(npc)
    local svc = Sendit.Service("dungeons")
    local info = svc and svc.Boss and svc.Boss(npc)
    if not info then return self:Hide() end
    self.info, self.npc = info, npc
    local fn = _G["SetPortraitTextureFromCreatureDisplayID"]
    if not (fn and (info.display or 0) > 0 and pcall(fn, self.face, info.display)) then self.face:SetTexture(SKULL) end
    self.name:SetText(info.name)
    self.kind:SetText(L.boss)
    local ids = {}
    for i, drop in ipairs(info.loot or {}) do
        local cell = self.cells[i] or ns.LootCells.Create(self.body, ICON)
        self.cells[i] = cell
        cell:SetItem(drop[1], drop[2])
        ids[#ids + 1] = drop[1]
        local col, row = (i - 1) % PER_ROW, math.floor((i - 1) / PER_ROW)
        cell:SetPoint("TOPLEFT", col * (ICON + GAP), -row * (ICON + 26))
        cell:Show()
    end
    for i = #(info.loot or {}) + 1, #self.cells do self.cells[i]:Hide() end
    self.empty:SetShown(#(info.loot or {}) == 0)
    if ratings and #ids > 0 and ns.LootCells.Wanted() then ratings.Start(ids, function() self:PaintLoot() end, function() self:PaintLoot() end) end
    self:PaintLoot()
    if not self:IsShown() then
        self:Place()
        self:Show()
    end
end

function Methods:Close()
    if ratings then ratings.Stop() end
    if self:IsShown() then
        self:Hide()
    end
end

-- The panel hangs on the window's TOP and BOTTOM for good; a side change only moves these two anchors (never
-- ClearAllPoints: the client may refuse to connect it again - "SetPoint would result in anchor family connection")
function BossPanel.Beside(panel, window, width)
    local right = window:GetRight()
    local left = right and right + width > UIParent:GetRight()
    local x = ((window:GetWidth() or 0) + width) / 2 - 1
    if left then x = -x end
    if panel.besideX == x then return end
    panel:SetWidth(width)
    local ok = pcall(panel.SetPoint, panel, "TOP", window, "TOP", x, 0)
    ok = pcall(panel.SetPoint, panel, "BOTTOM", window, "BOTTOM", x, 0) and ok
    if ok then panel.besideX = x end
end

function Methods:Place() BossPanel.Beside(self, self.window, WIDTH) end

function BossPanel.Create(window)
    local panel = CreateFrame("Frame", nil, window)
    for name, fn in pairs(Methods) do panel[name] = fn end
    panel.cells, panel.window = {}, window
    panel:SetWidth(WIDTH)
    panel:Hide()
    T.Fill(panel, "bg", "BACKGROUND"):SetAllPoints()
    T.Border(panel, "border")
    W.Close(panel, function() panel:Close() end):SetPoint("TOPRIGHT", -8, -8)

    local ring = T.Circle(panel, "accent", 64, "BACKGROUND", 1)
    ring:SetPoint("TOPLEFT", PAD, -PAD)
    panel.face = panel:CreateTexture(nil, "ARTWORK")
    panel.face:SetSize(60, 60)
    panel.face:SetPoint("CENTER", ring)
    panel.kind = T.Text(panel, "small", "textMuted")
    panel.kind:SetPoint("TOPLEFT", ring, "TOPRIGHT", 12, -10)
    panel.name = T.Text(panel, "heading", "text")
    panel.name:SetPoint("TOPLEFT", panel.kind, "BOTTOMLEFT", 0, -4)
    panel.name:SetPoint("RIGHT", -PAD, 0)
    panel.name:SetJustifyH("LEFT")

    panel.body = CreateFrame("Frame", nil, panel)
    panel.body:SetPoint("TOPLEFT", PAD, -(PAD + 64 + 20))
    panel.body:SetPoint("RIGHT", -PAD, 0)
    panel.body:SetHeight(1)
    panel.empty = T.Text(panel.body, "note", "textMuted")
    panel.empty:SetPoint("TOPLEFT")
    panel.empty:SetText(L.noLoot)

    local open = W.Button(panel, Sendit.Locale.Text(L, "inDungeons"), function()
        local svc = Sendit.Service("dungeons")
        if svc and svc.Open and panel.info then svc.Open(panel.info.id, panel.info.boss) end
    end)
    open:SetPoint("BOTTOMLEFT", PAD, PAD)
    open:SetPoint("BOTTOMRIGHT", -PAD, PAD)

    local events = CreateFrame("Frame", nil, panel)
    events:RegisterEvent("GET_ITEM_INFO_RECEIVED")
    Sendit.OnSettingsChanged(function()  -- the upgrades switch: rate or clear
        if panel:IsShown() and panel.npc then panel:ShowBoss(panel.npc) end
    end)
    events:SetScript("OnEvent", function() if panel:IsShown() then panel:PaintLoot() end end)
    panel:Place()  -- anchored once, right away; later only moved
    return panel
end
