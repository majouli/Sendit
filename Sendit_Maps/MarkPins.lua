--[[
  MarkPins: the marks Marks places on a map, each a button at screen size with its tooltip and clicks - a level
  change (Link), the entrance (Portal), a cave's exit (Exit) and dungeon entrance (Door), a boss's pin (Pin: portrait,
  number badge, name, a key or star when it is not simply there, a spotlight glow and hop) and a quest (Quest: the
  game's sign on a dark disc, a followed goal's item icon, a count, a flash glow and hop).
  MarkPins.Link/Portal/Exit/Door/Pin/Quest(parent) -> mark
  MarkPins.Fill(pin, id, npc, info, x, y) a boss's pin for the boss (portrait, size, killed, number, badge);
    pin.faceOk false: the client has no portrait for it (the skull shows; PinHead may put its model's head there)
  MarkPins.Stack(pin) the pin's head model and the marks over it (pin.top) above the pin, after a level change
  MarkPins.Number(pins, shown) each wing's next living boss's number in gold, a run's numbers on their legs' colours
  MarkPins.LINK / PORTAL / PIN (sizes) / SKULL
]]
local _, ns = ...
local T = Sendit.Theme
local L = ns.L
local MarkPins = {}
ns.MarkPins = MarkPins

local LINK, PORTAL, PIN, QUEST = 22, 26, 30, 22
local SPOT_INNER, SPOT_OUTER, SPOT_TIME, HOP = 6, 22, 0.55, 6  -- the spotlight: glow discs past the pin, seconds a breath; hop pixels
local RARE = 20  -- a rare's pin: smaller, its name in the tooltip only
local EXIT, DOOR = 18, 24  -- a cave's exits, its dungeon entrances
local QUEST_LABEL = { ready = "questReady", active = "questActive", open = "questOpen" }  -- a quest mark's state
local BADGE = 15
local APPEAR = 13        -- the badge of a boss not simply there (BossAppear)
local SKULL = "Interface\\TargetingFrame\\UI-TargetingFrame-Skull"
local PORTAL_ICON = "Interface\\Icons\\Spell_Arcane_PortalDarnassus"
local DOOR_ICON = "Interface\\Icons\\Spell_Arcane_PortalIronForge"
local MASK = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
MarkPins.LINK, MarkPins.PORTAL, MarkPins.PIN, MarkPins.SKULL = LINK, PORTAL, PIN, SKULL

local function Tip(owner, title, ...)
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    GameTooltip:SetText(title, T.Color("text"))
    local r, g, b = T.Color("textDim")
    for i = 1, select("#", ...) do
        local line = select(i, ...)
        if line then GameTooltip:AddLine(line, r, g, b, true) end
    end
    GameTooltip:Show()
end

local function Round(parent, size, ringRole)
    local f = CreateFrame("Button", nil, parent)
    f:SetSize(size, size)
    f.ring = T.Circle(f, ringRole, size + 3, "BACKGROUND")
    f.ring:SetPoint("CENTER")
    f:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return f
end

local function LinkMark(parent)
    local m = Round(parent, LINK, "accent")
    m.disc = T.Circle(m, "text", LINK - 3, "ARTWORK")
    m.disc:SetPoint("CENTER")
    T.Own(m.disc)
    m.text = T.Text(m, "small", "text", "OVERLAY")
    m.text:SetPoint("CENTER", 0, 0)
    m:SetScript("OnEnter", function(self) Tip(self, self.title, L.goTip) end)
    return m
end

local function PortalMark(parent, size, icon)
    size = size or PORTAL
    local m = Round(parent, size, "accent")
    m.icon = m:CreateTexture(nil, "ARTWORK")
    m.icon:SetSize(size - 2, size - 2)
    m.icon:SetPoint("CENTER")
    m.icon:SetTexture(icon or PORTAL_ICON)
    pcall(m.icon.SetMask, m.icon, MASK)
    m:SetScript("OnEnter", function(self) Tip(self, L.portal, L.portalTip) end)
    m.label = T.Text(m, "label", "text", "OVERLAY")
    T.Own(m.label)
    m.label:SetTextColor(1, 0.85, 0.3)
    m.label:SetPoint("LEFT", m, "RIGHT", 6, 0)
    m.label:SetText(L.entrance)
    return m
end

local function ExitMark(parent)
    local m = PortalMark(parent, EXIT)
    m:SetScript("OnEnter", function(self) Tip(self, L.exit, L.wayTip) end)
    m:SetScript("OnClick", function(self)
        local s = self.spot
        if s then ns.Nav.Set(s[1], s[2], s[3], s[4], nil, s[5]) end
    end)
    return m
end

local function DoorMark(parent)
    local m = PortalMark(parent, DOOR, DOOR_ICON)
    m:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    m:SetScript("OnEnter", function(self) Tip(self, self.title, L.doorTip) end)
    m:SetScript("OnClick", function(self, button)
        if button ~= "RightButton" then return ns.CaveTargets.Door(self.cave, self.level, self.x, self.y) end
        if ns.Catalog.Has(self.target) then ns.Window.Open(self.target) end
    end)
    return m
end

local function Pin(parent)
    local pin = Round(parent, PIN, "accent")
    pin.face = pin:CreateTexture(nil, "ARTWORK")
    pin.face:SetSize(PIN, PIN)
    pin.face:SetPoint("CENTER")
    pin.top = CreateFrame("Frame", nil, pin)  -- the marks over the face: above a head model (PinHead)
    pin.top:SetAllPoints()
    pin.dead = pin.top:CreateTexture(nil, "OVERLAY")
    pin.dead:SetSize(PIN - 6, PIN - 6)
    pin.dead:SetPoint("CENTER")
    pin.dead:SetTexture("Interface\\RaidFrame\\ReadyCheck-NotReady")
    pin.dead:Hide()
    -- the spotlight: a glow behind the pin, its inner and outer disc breathing in turn (alpha only: a scaled masked
    -- texture may lose its mask); the pin hops once
    pin.spot = CreateFrame("Frame", nil, pin)
    pin.spot:SetSize(PIN + SPOT_OUTER, PIN + SPOT_OUTER)
    pin.spot:SetPoint("CENTER")
    pin.spot:SetFrameLevel(math.max(0, pin:GetFrameLevel() - 1))
    pin.spot.outer = T.Circle(pin.spot, "accent", PIN + SPOT_OUTER, "BACKGROUND")
    pin.spot.outer:SetPoint("CENTER")
    pin.spot.inner = T.Circle(pin.spot, "accent", PIN + SPOT_INNER, "BORDER")
    pin.spot.inner:SetPoint("CENTER")
    T.Paint(pin.spot.outer, "accent", 0.35)
    pin.spot:Hide()
    local pulse = pin.spot:CreateAnimationGroup()
    pulse:SetLooping("BOUNCE")
    local breathe = pulse:CreateAnimation("Alpha")
    breathe:SetFromAlpha(1)
    breathe:SetToAlpha(0.35)
    breathe:SetDuration(SPOT_TIME)
    breathe:SetSmoothing("IN_OUT")
    pin.spot.pulse = pulse
    local hop = pin:CreateAnimationGroup()
    local up = hop:CreateAnimation("Translation")
    up:SetOffset(0, HOP)
    up:SetDuration(0.14)
    up:SetSmoothing("OUT")
    up:SetOrder(1)
    local down = hop:CreateAnimation("Translation")
    down:SetOffset(0, -HOP)
    down:SetDuration(0.22)
    down:SetSmoothing("IN")
    down:SetOrder(2)
    pin.hop = hop
    pin.badge = T.Circle(pin.top, "onAccent", BADGE, "OVERLAY")
    pin.badge:SetPoint("CENTER", pin, "BOTTOMRIGHT", -2, 2)
    pin.number = T.Text(pin.top, "caption", "text", "OVERLAY")
    pin.number:SetDrawLayer("OVERLAY", 7)
    pin.number:SetPoint("CENTER", pin.badge, "CENTER", 0, 0)
    pin.name = T.Text(pin, "small", "text", "OVERLAY")
    pin.name:SetPoint("TOP", pin, "BOTTOM", 0, -3)
    pin.appear = pin.top:CreateTexture(nil, "OVERLAY")  -- not simply there (BossAppear): a key, a star for a rare one
    pin.appear:SetSize(APPEAR, APPEAR)
    pin.appear:SetPoint("CENTER", pin, "TOPRIGHT", -2, -2)
    pcall(pin.appear.SetMask, pin.appear, MASK)
    pin.reals = pin.top:CreateTexture(nil, "OVERLAY")  -- Reals it still gives today (Reals)
    pin.reals:SetSize(APPEAR, APPEAR)
    pin.reals:SetPoint("CENTER", pin, "BOTTOMLEFT", 2, 2)
    pin.reals:SetTexture(ns.Reals.ICON)
    pcall(pin.reals.SetMask, pin.reals, MASK)
    pin:SetScript("OnEnter", function(self)
        Tip(self, self.title, self.killed and L.killed or (self.rare and L.rare or L.boss), self.appearText, self.realsText, L.bossTip,
            ns.maps[self.mapId] and L.routeTip or nil, self.killed and L.killUndoTip or L.killTip)
    end)
    pin:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    pin:SetScript("OnClick", function(self, button)
        if button == "RightButton" then
            if ns.RightClick.Meant() then ns.Kills.ByHand(self.mapId, self.npc, not self.killed) end
            return
        end
        if IsShiftKeyDown() then return ns.Nav.ToBoss(self.mapId, self.npc) end
        ns.Window.ShowBoss(self.npc)
    end)
    return pin
end

local function QuestMark(parent)
    local m = Round(parent, QUEST, "accent")
    m.disc = T.Circle(m, "bg", QUEST, "BORDER")  -- a dark disc: the sign stands out on any floor
    m.disc:SetPoint("CENTER")
    m.icon = m:CreateTexture(nil, "ARTWORK")  -- the game's quest sign (Sendit.QuestSign)
    m.icon:SetSize(QUEST, QUEST)
    m.icon:SetPoint("CENTER")
    m.goalIcon = m:CreateTexture(nil, "ARTWORK")  -- a followed quest's goal: the item's icon, a skull to kill
    m.goalIcon:SetSize(QUEST - 2, QUEST - 2)
    m.goalIcon:SetPoint("CENTER")
    pcall(m.goalIcon.SetMask, m.goalIcon, MASK)
    m.sign = T.Text(m, "caption", "text", "OVERLAY")  -- how many quests share the mark (compact map)
    -- a flash (a quest just followed): a glow behind it breathing, the mark hopping (translation + alpha only)
    m.glow = CreateFrame("Frame", nil, m)
    m.glow:SetSize(QUEST + SPOT_OUTER, QUEST + SPOT_OUTER)
    m.glow:SetPoint("CENTER")
    m.glow:SetFrameLevel(math.max(0, m:GetFrameLevel() - 1))
    T.Circle(m.glow, "accent", QUEST + SPOT_OUTER, "BACKGROUND"):SetPoint("CENTER")
    m.glow:Hide()
    local breathe = m.glow:CreateAnimationGroup()
    breathe:SetLooping("BOUNCE")
    local a = breathe:CreateAnimation("Alpha")
    a:SetFromAlpha(1)
    a:SetToAlpha(0.2)
    a:SetDuration(0.35)
    m.glow.breathe = breathe
    local hop = m:CreateAnimationGroup()
    local up = hop:CreateAnimation("Translation")
    up:SetOffset(0, HOP)
    up:SetDuration(0.14)
    up:SetSmoothing("OUT")
    up:SetOrder(1)
    local down = hop:CreateAnimation("Translation")
    down:SetOffset(0, -HOP)
    down:SetDuration(0.22)
    down:SetSmoothing("IN")
    down:SetOrder(2)
    m.hop = hop
    m.sign:SetPoint("CENTER", m, "BOTTOMRIGHT", -2, 3)
    m:SetScript("OnEnter", function(self)
        Tip(self, self.title, L[QUEST_LABEL[self.state]], self.goal and self.text or nil,
            self.goal and self.chance and L.questChance:format(self.chance) or nil,
            self.goal and (self.count or 0) > 1 and L.questSpawns:format(self.count) or nil, L.questTip,
            self.px and ns.maps[self.mapId] and L.routeTip or nil)
        local r, g, b = T.Color("text")
        for _, name in ipairs(self.more or {}) do GameTooltip:AddLine(name, r, g, b, true) end
        if self.more and #self.more > 0 then GameTooltip:Show() end
    end)
    m:SetScript("OnClick", function(self)
        if IsShiftKeyDown() and self.px and ns.maps[self.mapId] then
            return ns.Nav.Set(self.mapId, self.level or ns.Nav.LevelAt(self.mapId, self.px, self.py), self.px, self.py, nil, self.z)
        end
        local svc = Sendit.Service("quests")
        if svc and svc.Open then svc.Open(self.quest) end
    end)
    return m
end

-- the client renders a portrait at a cost (milliseconds): a face already showing that display stays.
-- -> true with a portrait, false with the skull
local function Face(tex, display)
    if tex.display == display and tex.faceOk ~= nil then return tex.faceOk end
    tex.display = display
    local fn = _G["SetPortraitTextureFromCreatureDisplayID"]
    tex.faceOk = (fn and display and display > 0 and pcall(fn, tex, display)) and true or false
    if not tex.faceOk then tex:SetTexture(SKULL) end
    return tex.faceOk
end

local function Stack(pin)
    local level = pin:GetFrameLevel()
    if pin.head then pin.head:SetFrameLevel(level + 1) end
    pin.top:SetFrameLevel(level + 2)
end

-- a boss killed in this run: the portrait greyed, a red cross over it
local function Dead(pin, id, info)
    pin.killed = ns.Kills.Killed(id, info.enc, pin.npc)
    pin.face:SetDesaturated(pin.killed == true)
    pin.dead:SetShown(pin.killed == true)
    pin.baseAlpha = pin.killed and 0.75 or 1
    pin:SetAlpha(pin.baseAlpha)
end

local function Fill(pin, id, npc, info, x, y)
    pin.mapX, pin.mapY = x, y
    pin.title, pin.npc, pin.rare, pin.mapId, pin.wing = info.name, npc, info.rare, id, info.id
    local tour = ns.TourBar.Order(id)
    pin.order = not info.rare and (tour or ns.BossOrder.Of(id))[npc] or nil
    pin.leg = tour and pin.order
    local size = info.rare and RARE or PIN
    pin.size = size
    pin:SetSize(size, size)
    pin.ring:SetSize(size + 3, size + 3)
    pin.face:SetSize(size, size)
    pin.dead:SetSize(size - 6, size - 6)
    pin.display = info.display
    pin.faceOk = Face(pin.face, info.display)
    Stack(pin)
    Dead(pin, id, info)
    T.Paint(pin.ring, info.rare and "textDim" or "accent")
    pin.name:SetText(info.name)
    T.Paint(pin.name, pin.killed and "textMuted" or "text")
    pin.badge:SetShown(pin.order ~= nil)
    pin.number:SetText(pin.order or "")
    local appear = ns.BossAppear.Of(id, npc, info)
    pin.appearText = appear and appear.text
    pin.appear:SetShown(appear ~= nil)
    if appear then pin.appear:SetTexture(ns.BossAppear.BADGE[appear.badge]) end
    local reals = ns.Reals.Of(npc, info.enc)
    pin.realsText = ns.Reals.Line(npc, info.enc)
    pin.reals:SetShown(reals ~= nil and not reals.taken)
    pin:Show()
end

-- each wing's next living boss in the kill order: its number in gold
local function Next(pins, shown)
    local first = {}
    for i = 1, shown do
        local p = pins[i]
        local w = p.wing or 0
        if p.order and not p.killed and (not first[w] or p.order < first[w]) then first[w] = p.order end
    end
    for i = 1, shown do
        local p = pins[i]
        local next = p.order ~= nil and p.order == first[p.wing or 0]
        T.Paint(p.badge, next and "accent" or "onAccent")
        if p.leg and not next then  -- a run shown: the number on its leg's colour
            T.Own(p.badge)
            local r, g, b = ns.TourBar.Color(p.leg)
            p.badge:SetVertexColor(r, g, b, 1)
        end
        T.Paint(p.number, next and "onAccent" or "text")
    end
end

MarkPins.Link, MarkPins.Portal, MarkPins.Exit, MarkPins.Door = LinkMark, PortalMark, ExitMark, DoorMark
MarkPins.Pin, MarkPins.Quest, MarkPins.Fill, MarkPins.Number, MarkPins.Stack = Pin, QuestMark, Fill, Next, Stack
