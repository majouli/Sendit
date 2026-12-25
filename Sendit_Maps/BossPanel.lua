--[[
  BossPanel: the boss card flush beside the map window (right, or left when the screen ends) for the boss whose pin
  was clicked. A banner on top: the dungeon's loading-screen art, darkened toward the card, the boss's 3D model
  turning slowly on it (by its NPC where the data has no display), framed whole ("down this run" over it once dead).
  Under it the name, creature type, level and
  rank (BossFacts: Sendit Dungeons) and the wing. A scrolling body: how it comes when it does not simply stand there
  (BossAppear) in a framed note, the Reals it gives today or when again (Reals), a "watch out" note where one is
  written and no tactic is (BossFacts), its tactic card with the role tabs (BossTactics), its abilities one under the other - icon, name and the client's own description of the spell (a spell the client lacks is left out) - and its
  loot as rows - icon, name in its quality's colour, slot and type, drop chance, what it gains you (Sendit Upgrade,
  when on) - the parts BossRows lays out. Tactic, abilities and loot fold by their captions (BossFold: no height
  folded, kept per kind). At the foot the way there (again: off) and the dungeon browser. Opaque,
  above the run panel.
  BossPanel.Create(window) -> panel;  panel:ShowBoss(npc) / panel:Close().  It moves and hides with the window.
  BossPanel.Beside(panel, window, width): flush on the window's right edge, on its left when the screen ends.
]]
local _, ns = ...
local T, W = Sendit.Theme, Sendit.Widgets
local L = ns.L
local BossPanel = {}
ns.BossPanel = BossPanel

local WIDTH, PAD = 320, 14
local BANNER = 150                    -- the art and model on top
local GUTTER = 10                     -- room for the body's scroll bar
local TURN = 0.45                     -- radians a second the model turns
local CAMERA = 1.25                   -- the model's camera distance: the whole boss in frame
local SCREEN_ASPECT = 4 / 3           -- the loading-screen art
local SKULL = "Interface\\TargetingFrame\\UI-TargetingFrame-Skull"
local WATCH = "Interface\\DialogFrame\\UI-Dialog-Icon-AlertNew"
local MASK = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
local CHECK = "|TInterface\\RaidFrame\\ReadyCheck-Ready:14:14|t "
local RANK = { [1] = "bossElite", [2] = "bossRareElite", [3] = "bossBoss", [4] = "bossRare" }

local ratings = Sendit.ItemRatings and Sendit.ItemRatings.New()

-- "Undead, Level 62 elite" from the boss info (nil without one)
local function Kind(npc)
    local b = ns.BossFacts.Info(npc)
    if not (b and b.min) then return nil end  -- a boss of Forever's own dungeons: its abilities only
    local kinds = {}
    for k in (L.creatureKinds .. ","):gmatch("([^,]*),") do kinds[#kinds + 1] = k end
    local level = b.min == b.max and tostring(b.min) or (b.min .. "-" .. b.max)
    if b.rank == 3 then level = "??" end
    local parts = {}
    if kinds[b.kind] and kinds[b.kind] ~= "" then parts[#parts + 1] = kinds[b.kind] end
    parts[#parts + 1] = L.bossLevel:format(level) .. (RANK[b.rank] and b.rank ~= 3 and (" " .. L[RANK[b.rank]]) or "")
    return table.concat(parts, ", ")
end

local Methods = {}

function Methods:PaintLoot()
    for _, r in ipairs(self.loot) do
        if r:IsShown() then r:Paint(ratings) end
    end
end

-- the way button and the killed badge follow the goal and the kills
function Methods:PaintState()
    local id, npc = self.mapId, self.npc
    local g = ns.Nav.Goal()
    local leads = g and g.id == id and g.npc == npc
    self.way:SetLabel(leads and L.bossWayStop or L.bossWayGo)
    self.way:SetShown(id ~= nil and ns.maps[id] ~= nil)
    local dead = id and self.info and ns.Kills.Killed(id, self.info.enc, npc)
    self.dead:SetShown(dead == true)
    if self.model then self.model:SetAlpha(dead and 0.45 or 1) end
end

function Methods:PaintBanner()
    local svc = Sendit.Service("dungeons")
    local map = svc and svc.Map and self.mapId and svc.Map(self.mapId)
    local art = self.art
    if map and map.art and map.art ~= 0 then
        art:SetTexture(map.art)
        local band = math.min(1, BANNER / WIDTH * SCREEN_ASPECT)
        local top = math.max(0, 0.6 - band / 2)  -- below the art's logo
        art:SetTexCoord(0, 1, top, math.min(1, top + band))
        art:Show()
    else
        art:Hide()
    end
end

-- the body's parts one under the other; keep: a text came in - where it is scrolled to stays, the ratings run on
function Methods:PaintBody(keep)
    local npc, info = self.npc, self.info
    local inner = WIDTH - 2 * PAD - GUTTER
    local body, y = self.body.content, 0
    body:SetWidth(inner)
    local function Put(part, h)
        part:ClearAllPoints()
        part:SetPoint("TOPLEFT", 0, -y)
        part:Show()
        return h
    end
    local function Note(note, text, icon)
        note:SetShown(text ~= nil)
        if text then y = y + Put(note, note:Set(text, icon, inner)) + 8 end
    end
    local appear = self.mapId and ns.BossAppear.Of(self.mapId, npc, info)
    Note(self.note, appear and appear.text, appear and ns.BossAppear.BADGE[appear.badge])
    local tactic = ns.BossTactics.Of(npc, info and info.enc)
    Note(self.watch, not tactic and ns.BossFacts.Tip(npc) or nil, WATCH)  -- a tactic says it better
    Note(self.reals, ns.Reals.Line(npc, info and info.enc, true), ns.Reals.ICON)
    local function Head(head)
        head:SetWidth(inner)
        head:Paint()
        y = y + 6 + Put(head, 24)
        return ns.BossFold.Open(head.kind)
    end
    if tactic and not self.tactics then self.tactics = ns.BossTactics.Card(body, function() self:PaintBody(true) end) end
    if self.tactics then self.tactics:Hide() end
    self.tacticsHead:Hide()
    local card = 0
    if tactic and self.tactics and Head(self.tacticsHead) then
        card = self.tactics:Set({ npc = npc, enc = info and info.enc }, inner)
    end
    if card > 0 then y = y + 6 + Put(self.tactics, card) + 10 end
    -- abilities: the ones the client has (folded: the caption alone, where it has one)
    local spells = ns.BossFacts.Info(npc) and ns.BossFacts.Info(npc).spells or {}
    local shown = 0
    self.spellHead:Hide()
    if ns.BossFold.Open("abilities") then
        for _, id in ipairs(spells) do
            local r = self.abilities[shown + 1] or ns.BossRows.Ability(body)
            local h = r:Set(id, inner)
            if h then
                if shown == 0 then Head(self.spellHead) end
                shown = shown + 1
                self.abilities[shown] = r
                y = y + Put(r, h) + 10
            end
        end
    else
        for _, id in ipairs(spells) do
            if ns.BossRows.Known(id) then Head(self.spellHead) break end
        end
    end
    for i = shown + 1, #self.abilities do self.abilities[i]:Hide() end
    -- loot
    local ids, loot = {}, info.loot or {}
    local lootOpen = Head(self.lootHead)
    for i, drop in ipairs(lootOpen and loot or {}) do
        local r = self.loot[i] or ns.BossRows.Loot(body)
        self.loot[i] = r
        r:Set(drop[1], drop[2], inner)
        ids[#ids + 1] = drop[1]
        y = y + Put(r, ns.BossRows.LOOT)
    end
    for i = (lootOpen and #loot or 0) + 1, #self.loot do self.loot[i]:Hide() end
    self.empty:SetShown(lootOpen and #loot == 0)
    if lootOpen and #loot == 0 then y = y + Put(self.empty, 20) end
    body:SetHeight(math.max(1, y))
    self.body:SetVerticalScroll(keep and self.body.target or 0)
    if not keep then self.rated = nil end
    if not self.rated and ratings and #ids > 0 and ns.LootCells.Wanted() then  -- once per boss shown, its loot open
        self.rated = true
        ratings.Start(ids, function() self:PaintLoot() end, function() self:PaintLoot() end)
    end
    self:PaintLoot()
end

-- the banner's model from the display, else from the NPC (a boss the data has no display for: the dungeons service
-- learns it once loaded) -> loaded
function Methods:LoadModel(info, npc)
    if (info.display or 0) > 0 then return pcall(self.model.SetDisplayInfo, self.model, info.display) end
    local svc = Sendit.Service("dungeons")
    if not pcall(self.model.SetCreature, self.model, npc) then return false end
    if svc and svc.Watch then svc.Watch(self.model, npc) end
    return true
end

function Methods:ShowBoss(npc)
    local svc = Sendit.Service("dungeons")
    local info = svc and svc.Boss and svc.Boss(npc)
    if not info then return self:Hide() end
    self.info, self.npc, self.mapId = info, npc, ns.Window.Current and ns.Window.Current() or nil
    ns.Perf.Time("boss card banner", self.PaintBanner, self)
    local shown = self.model and ns.Perf.Time("boss card model", self.LoadModel, self, info, npc)
    if self.model then self.model:SetShown(shown == true) end
    self.face:SetShown(not shown)
    if not shown then
        local fn = _G["SetPortraitTextureFromCreatureDisplayID"]
        if not (fn and (info.display or 0) > 0 and pcall(fn, self.face, info.display)) then self.face:SetTexture(SKULL) end
    end
    self.name:SetText(info.name)
    self.kind:SetText(Kind(npc) or L.boss)
    self.wing:SetText(info.dungeon or "")
    self:PaintState()
    ns.Perf.Time("boss card body", self.PaintBody, self)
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

-- the banner: the dungeon's art, darkened toward the card, the whole model turning on it
local function Banner(panel)
    local b = CreateFrame("Frame", nil, panel)
    b:SetPoint("TOPLEFT", 1, -1)
    b:SetPoint("TOPRIGHT", -1, -1)
    b:SetHeight(BANNER)
    panel.art = b:CreateTexture(nil, "BACKGROUND", nil, 1)
    panel.art:SetAllPoints()
    panel.art:SetAlpha(0.55)  -- the art itself (no theme-painted texture)
    local shade = b:CreateTexture(nil, "BACKGROUND", nil, 2)  -- clear at the top, the card's colour at the foot
    shade:SetTexture(T.WHITE)
    shade:SetAllPoints()
    T.Gradient(shade, "bg", "bg", 0.1, 1)
    local ok, model = pcall(CreateFrame, "PlayerModel", nil, b)
    if ok and model then
        model:SetPoint("TOPLEFT", 40, -4)
        model:SetPoint("BOTTOMRIGHT", -40, 2)
        pcall(model.SetScript, model, "OnModelLoaded", function(self)  -- the whole boss in frame, whatever its size
            pcall(self.SetPortraitZoom, self, 0)
            pcall(self.SetCamDistanceScale, self, CAMERA)
            pcall(self.SetPosition, self, 0, 0, 0)
        end)
        panel.model = model
        panel.facing = 0
        b:SetScript("OnUpdate", function(_, elapsed)  -- turning slowly while shown
            panel.facing = (panel.facing + elapsed * TURN) % (2 * math.pi)
            pcall(model.SetFacing, model, panel.facing)
        end)
    end
    panel.face = b:CreateTexture(nil, "ARTWORK")
    panel.face:SetSize(84, 84)
    panel.face:SetPoint("CENTER", 0, 4)
    pcall(panel.face.SetMask, panel.face, MASK)
    panel.dead = T.Text(b, "label", "success", "OVERLAY")
    panel.dead:SetPoint("BOTTOMLEFT", PAD, 8)
    return b
end

function BossPanel.Create(window)
    local panel = CreateFrame("Frame", nil, window)
    for name, fn in pairs(Methods) do panel[name] = fn end
    panel.abilities, panel.loot, panel.window = {}, {}, window
    panel:SetWidth(WIDTH)
    panel:SetFrameLevel(window:GetFrameLevel() + 60)  -- over the run panel and its rows
    panel:EnableMouse(true)
    panel:Hide()
    local base = panel:CreateTexture(nil, "BACKGROUND", nil, -8)  -- solid under the theme's colour: nothing shows through
    base:SetColorTexture(0, 0, 0, 1)
    base:SetAllPoints()
    T.Fill(panel, "bg", "BACKGROUND", 0, 1):SetAllPoints()
    T.Border(panel, "border")
    if T.Decorate then T.Decorate(panel, "panel") end
    local banner = Banner(panel)
    W.Close(panel, function() panel:Close() end):SetPoint("TOPRIGHT", -8, -8)

    panel.name = T.Text(panel, "title", "text")
    panel.name:SetPoint("TOP", banner, "BOTTOM", 0, -2)
    panel.name:SetWidth(WIDTH - 2 * PAD)
    panel.name:SetJustifyH("CENTER")
    panel.kind = T.Text(panel, "small", "textDim")
    panel.kind:SetPoint("TOP", panel.name, "BOTTOM", 0, -4)
    panel.wing = T.Text(panel, "caption", "textMuted")
    panel.wing:SetPoint("TOP", panel.kind, "BOTTOM", 0, -3)
    local rule = ns.BossRows.Caption(panel)
    rule:SetPoint("TOP", panel.wing, "BOTTOM", 0, -8)
    rule:SetWidth(WIDTH - 2 * PAD)
    rule.text:SetText("|TInterface\\TargetingFrame\\UI-RaidTargetingIcon_8:10:10|t")

    panel.way = W.Button(panel, L.bossWayGo, function()
        local g = ns.Nav.Goal()
        if g and g.id == panel.mapId and g.npc == panel.npc then ns.Nav.Clear() else ns.Nav.ToBoss(panel.mapId, panel.npc) end
    end, "primary")
    panel.way:SetPoint("BOTTOMLEFT", PAD, PAD + 34)
    panel.way:SetPoint("BOTTOMRIGHT", -PAD, PAD + 34)
    local open = W.Button(panel, L.inDungeons, function()
        local svc = Sendit.Service("dungeons")
        if svc and svc.Open and panel.info then svc.Open(panel.info.id, panel.info.boss) end
    end)
    panel.open = open
    open:SetPoint("BOTTOMLEFT", PAD, PAD)
    open:SetPoint("BOTTOMRIGHT", -PAD, PAD)

    panel.body = W.ScrollArea(panel)  -- the parts scroll between the title and the buttons (corner anchors only)
    panel.body:SetPoint("TOPLEFT", rule, "BOTTOMLEFT", 0, -10)
    panel.body:SetPoint("BOTTOMRIGHT", panel.way, "TOPRIGHT", GUTTER - 4, 10)
    local content = panel.body.content
    panel.note = ns.BossRows.Note(content, "warning")
    panel.watch = ns.BossRows.Note(content, "danger")
    panel.reals = ns.BossRows.Note(content, "accent")
    local function Refold() panel:PaintBody(true) end
    panel.tacticsHead = ns.BossRows.Caption(content, "tactics", Refold)
    panel.spellHead = ns.BossRows.Caption(content, "abilities", Refold)
    panel.lootHead = ns.BossRows.Caption(content, "loot", Refold)
    panel.empty = T.Text(content, "note", "textMuted")
    local function Texts()
        panel.tacticsHead.text:SetText(L.bossTactics:upper())
        panel.spellHead.text:SetText(L.bossAbilities:upper())
        panel.lootHead.text:SetText(L.loot:upper())
        panel.empty:SetText(L.noLoot)
        panel.dead:SetText(CHECK .. L.bossKilled)
        panel.open:SetLabel(L.inDungeons)  -- a language switch: the buttons speak it too
    end
    Texts()

    local events = CreateFrame("Frame", nil, panel)
    events:RegisterEvent("GET_ITEM_INFO_RECEIVED")
    pcall(events.RegisterEvent, events, "SPELL_DATA_LOAD_RESULT")
    local due
    events:SetScript("OnEvent", function(_, event)
        if not panel:IsShown() then return end
        if event == "GET_ITEM_INFO_RECEIVED" then return panel:PaintLoot() end
        if due then return end  -- a spell's text came: the body again, once a moment
        due = true
        C_Timer.After(0.2, function()
            due = nil
            if panel:IsShown() then panel:PaintBody(true) end
        end)
    end)
    Sendit.OnSettingsChanged(function()  -- the upgrades switch, a language switch (the captions even while hidden)
        Texts()
        if panel:IsShown() and panel.npc then panel:ShowBoss(panel.npc) end
    end)
    ns.Nav.OnChange(function() if panel:IsShown() then panel:PaintState() end end)
    ns.Kills.OnChange(function() if panel:IsShown() then panel:PaintState() end end)
    ns.Reals.OnChange(function() if panel:IsShown() and panel.npc then panel:PaintBody(true) end end)
    panel:Place()  -- anchored once, right away; later only moved
    return panel
end
