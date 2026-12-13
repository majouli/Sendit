--[[
  RunCard: one boss of the run picked as a card of the run panel's route (RunRoute) - a badge with its number on its
  leg's colour (the map's), its portrait in a ring of that colour, its name and a line below:
    next     tall, tinted and breathing in its leg's colour, the yards to it on the right
    open     an edge in its leg's colour
    done / skipped   small and dimmed: a check (killed) or a dash (skipped)
  Rails above and below the badge join the cards still to do in the legs' colours.
  Mouse: drag (a boss still to do) = its place in the order (part:BeginDrag / part:EndDrag); click = to the top, the
  next boss (part:ToTop); right click = skip / take back (RunPlan); shift-click, or a click on the next / a done
  card = the boss and its loot (Window.ShowBoss). Its two buttons: killed by hand (Kills.ByHand), skip. Under the
  mouse it lights its pin (Window.Spotlight) and its leg alone (TourBar.Focus); its tooltip leads with card.tip (the
  Sendit Route's word at this boss) when set.
  RunCard.Create(part) -> card;  card:Look(state, colour, number);  card:Face(boss info);  card:Rails(into, onward);
  card:MoveTo(y, width) (slides from where it was, fades in when new);  card:Lift(on) while dragged
]]
local _, ns = ...
local T, W = Sendit.Theme, Sendit.Widgets
local L = ns.L
local RunCard = {}
ns.RunCard = RunCard

RunCard.HEIGHT = { next = 66, open = 46, done = 28, skipped = 28 }
RunCard.GAP = 4  -- between cards; the rail runs on through it
local BADGE, SMALL_BADGE, FACE, RAIL, EDGE = 22, 16, 34, 2, 3
local RAIL_X = 10 + BADGE / 2
local SLIDE, FADE, RISE = 0.25, 0.3, 6  -- seconds a card slides, fades in; pixels it rises
local BREATH = 1.1                      -- seconds of the next card's glow, each way
local LIFT = 0.85                       -- alpha of the card dragged
local CLICK_AFTER_DRAG = 0.2            -- seconds a click after a drag is the drag's own release
local INK = { 0.05, 0.05, 0.08 }        -- the number on a coloured badge
local CHECK = "Interface\\RaidFrame\\ReadyCheck-Ready"
local SKULL = "Interface\\TargetingFrame\\UI-TargetingFrame-Skull"

local function Colored(obj, c, a)
    T.Own(obj)
    if obj:GetObjectType() == "FontString" then obj:SetTextColor(c[1], c[2], c[3], a or 1)
    else obj:SetVertexColor(c[1], c[2], c[3], a or 1) end
end

local function Ahead(state) return state == "next" or state == "open" end

-- a small round button: a check (killed by hand) or a double chevron (skip)
local function IconButton(card, kind)
    local b = CreateFrame("Button", nil, card)
    b:SetSize(20, 20)
    b.disc = T.Circle(b, "hover", 20, "BACKGROUND")
    b.disc:SetPoint("CENTER")
    if kind == "done" then
        b.icon = b:CreateTexture(nil, "ARTWORK")
        b.icon:SetSize(14, 14)
        b.icon:SetPoint("CENTER")
        b.icon:SetTexture(CHECK)
    else
        W.Chevron(b, "textDim", "right"):SetPoint("CENTER", -2, 0)
        W.Chevron(b, "textDim", "right"):SetPoint("CENTER", 2, 0)
    end
    b:SetScript("OnEnter", function(self)
        T.Paint(self.disc, "selected")
        card:Hover(true)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        local s = card.state
        local text = kind == "done" and (s == "done" and L.routeUndone or L.routeMarkDone)
            or (s == "skipped" and L.routeUnskip or L.routeSkip)
        GameTooltip:SetText(text, T.Color("text"))
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function(self)
        T.Paint(self.disc, "hover")
        GameTooltip:Hide()
        card:Hover(card:IsMouseOver())
    end)
    b:SetScript("OnClick", function()
        local id, npc = card.id, card.npc
        if kind == "done" then ns.Kills.ByHand(id, npc, card.state ~= "done")
        else ns.RunPlan.Skip(id, npc, card.state ~= "skipped") end
    end)
    return b
end

local Card = {}

-- under the mouse: its pin and its leg lit, the buttons shown
function Card:Hover(on)
    on = on and not self.part.drag
    if self.hovered == on then return end
    self.hovered = on
    self.hover:SetShown(on)
    self:Buttons()
    ns.Window.Spotlight(on and self.npc or nil)
    ns.TourBar.Focus(on and self.npc or nil)
end

-- the buttons: always on the next card, on the others under the mouse - on a small card in place of its state line
function Card:Buttons()
    local show = (self.hovered or self.state == "next") and not self.part.drag
    self.doneBtn:SetShown(show)
    self.skipBtn:SetShown(show and self.state ~= "done")
    self.doneBtn.icon:SetDesaturated(self.state ~= "done")
    if not Ahead(self.state) then self.sub:SetShown(not show) else self.sub:Show() end
end

function Card:Look(state, c, k)
    self.state, self.color = state, c
    local big, small = state == "next", not Ahead(state)
    self:SetHeight(RunCard.HEIGHT[state])
    -- badge: the number on the leg's colour; a check (done) or a dash (skipped) on a muted disc
    local bs = small and SMALL_BADGE or BADGE
    self.badge:SetSize(bs, bs)
    self.badge:ClearAllPoints()
    self.badge:SetPoint("CENTER", self, "LEFT", RAIL_X, 0)
    if state == "done" then T.Paint(self.badge, "success", 0.85)
    elseif state == "skipped" then T.Paint(self.badge, "textMuted", 0.5)
    else Colored(self.badge, c) end
    self.num:SetText(state == "skipped" and "–" or k)
    self.num:SetShown(state ~= "done")
    if small then T.Paint(self.num, "onAccent") else Colored(self.num, INK) end
    self.check:SetShown(state == "done")
    -- portrait in a ring of the leg's colour (none on a small card)
    local fs = big and FACE or FACE - 6
    self.ring:SetShown(not small)
    self.face:SetShown(not small)
    self.ring:SetSize(fs + 4, fs + 4)
    self.face:SetSize(fs, fs)
    if not small then Colored(self.ring, c, big and 1 or 0.7) end
    -- tinted and breathing while next, an edge in the leg's colour while still to do
    self.tint:SetShown(big)
    self.glow:SetShown(big)
    if big then
        Colored(self.tint, c, 0.13)
        Colored(self.glow, c, 0.22)
        if T.Animated() and not self.breath:IsPlaying() then self.breath:Play() end
    else
        self.breath:Stop()
    end
    self.edge:SetShown(not small)
    if not small then Colored(self.edge, c, big and 1 or 0.55) end
    T.Paint(self.bg, small and "bg" or "panelAlt")
    -- texts
    local x = small and (10 + BADGE + 8) or (10 + BADGE + 8 + fs + 4 + 8)
    self.kicker:SetShown(big)
    if big then Colored(self.kicker, c) end
    self.kicker:ClearAllPoints()
    self.name:ClearAllPoints()
    self.sub:ClearAllPoints()
    if big then
        self.kicker:SetPoint("TOPLEFT", x, -11)
        self.name:SetPoint("TOPLEFT", self.kicker, "BOTTOMLEFT", 0, -3)
        self.name:SetPoint("RIGHT", -10, 0)  -- the yards stand in the line above
    elseif small then
        self.name:SetPoint("LEFT", x, 0)
        self.name:SetPoint("RIGHT", -96, 0)
        self.sub:SetPoint("RIGHT", -10, 0)
    else
        self.name:SetPoint("TOPLEFT", x, -9)
        self.name:SetPoint("RIGHT", -54, 0)
    end
    if not small then
        self.sub:SetPoint("TOPLEFT", self.name, "BOTTOMLEFT", 0, -3)
        self.sub:SetPoint("RIGHT", -54, 0)
    end
    self.sub:SetJustifyH(small and "RIGHT" or "LEFT")
    T.Paint(self.name, small and "textMuted" or "text")
    T.Paint(self.sub, small and "textMuted" or "textDim")
    self.dist:SetShown(big)
    -- buttons: right, centred (bottom right on the next card; the check alone on a done one)
    self.skipBtn:ClearAllPoints()
    self.skipBtn:SetPoint(big and "BOTTOMRIGHT" or "RIGHT", -8, big and 7 or 0)
    self.doneBtn:ClearAllPoints()
    if state == "done" then self.doneBtn:SetPoint("RIGHT", -8, 0)
    else self.doneBtn:SetPoint("RIGHT", self.skipBtn, "LEFT", -2, 0) end
    self:Buttons()
end

-- the rail above the badge (the leg into this boss) and below it (into the next card's); nil: none
function Card:Rails(into, onward)
    self.railIn:SetShown(into ~= nil)
    if into then Colored(self.railIn, into, 0.8) end
    self.railOut:SetShown(onward ~= nil)
    if onward then Colored(self.railOut, onward, 0.8) end
end

function Card:MoveTo(y, width)
    local was, shown = self.y, self:IsShown()
    self:ClearAllPoints()
    self:SetPoint("TOPLEFT", 0, -y)
    self:SetWidth(width)
    self.y = y
    self:Show()
    if not T.Animated() then return end
    if not shown then
        T.FadeIn(self, FADE, RISE)
    elseif was and was ~= y then
        local dy = y - was
        self.jump:SetOffset(0, dy)
        self.glide:SetOffset(0, -dy)
        self.slide:Stop()
        self.slide:Play()
    end
end

-- dragged: above the others, see-through, without rails
function Card:Lift(on)
    self.slide:Stop()
    self:SetFrameLevel(self.part.content:GetFrameLevel() + (on and 20 or 1))
    self:SetAlpha(on and LIFT or 1)
    if on then self:Rails(nil, nil) end
    self:Buttons()
end

-- the portrait of a boss (its creature display), else a skull
function Card:Face(info)
    local fn = _G["SetPortraitTextureFromCreatureDisplayID"]
    if not (fn and info and (info.display or 0) > 0 and pcall(fn, self.face, info.display)) then
        self.face:SetTexture(SKULL)
    end
end

local function Tooltip(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:SetText(self.name:GetText() or "", self.color[1], self.color[2], self.color[3])
    if self.tip then GameTooltip:AddLine(self.tip, 1, 1, 1, true) end
    local r, g, b = T.Color("textDim")
    GameTooltip:AddLine(L["route_" .. self.state], r, g, b)
    if self.state == "open" then GameTooltip:AddLine(L.routeClick, r, g, b) end
    if Ahead(self.state) then GameTooltip:AddLine(L.routeDrag, r, g, b) end
    if self.state ~= "done" then
        GameTooltip:AddLine(self.state == "skipped" and L.routeRightBack or L.routeRight, r, g, b)
    end
    GameTooltip:AddLine(L.routeShift, r, g, b)
    GameTooltip:Show()
end

function RunCard.Create(part)
    local c = CreateFrame("Button", nil, part.content)
    for name, fn in pairs(Card) do c[name] = fn end
    c.part = part
    c:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    c:RegisterForDrag("LeftButton")
    c.bg = T.Fill(c, "panelAlt", "BACKGROUND")
    c.bg:SetAllPoints()
    c.tint = T.Fill(c, "panelAlt", "BACKGROUND", 1)
    c.tint:SetAllPoints()
    c.glow = T.Fill(c, "panelAlt", "BACKGROUND", 2)
    c.glow:SetAllPoints()
    c.breath = c:CreateAnimationGroup()
    c.breath:SetLooping("BOUNCE")
    local a = c.breath:CreateAnimation("Alpha")
    a:SetTarget(c.glow)
    a:SetFromAlpha(1)
    a:SetToAlpha(0)
    a:SetDuration(BREATH)
    a:SetSmoothing("IN_OUT")
    c.hover = T.Fill(c, "hover", "BORDER")
    c.hover:SetAllPoints()
    c.hover:Hide()
    c.edge = T.Fill(c, "panelAlt", "ARTWORK")
    c.edge:SetWidth(EDGE)
    c.edge:SetPoint("TOPLEFT")
    c.edge:SetPoint("BOTTOMLEFT")
    c.badge = T.Circle(c, "accent", BADGE, "ARTWORK", 2)
    c.num = T.Text(c, "small", "onAccent", "OVERLAY")
    c.num:SetPoint("CENTER", c.badge, "CENTER", 0, 0)
    T.NoShadow(c.num)
    c.check = c:CreateTexture(nil, "OVERLAY")
    c.check:SetSize(12, 12)
    c.check:SetPoint("CENTER", c.badge)
    c.check:SetTexture(CHECK)
    c.railIn = T.Fill(c, "panelAlt", "ARTWORK", 1)
    c.railIn:SetWidth(RAIL)
    c.railIn:SetPoint("TOP", c, "TOPLEFT", RAIL_X, 0)
    c.railIn:SetPoint("BOTTOM", c.badge, "TOP", 0, 0)
    c.railOut = T.Fill(c, "panelAlt", "ARTWORK", 1)
    c.railOut:SetWidth(RAIL)
    c.railOut:SetPoint("TOP", c.badge, "BOTTOM", 0, 0)
    c.railOut:SetPoint("BOTTOM", c, "BOTTOMLEFT", RAIL_X, -RunCard.GAP)
    c.ring = T.Circle(c, "accent", FACE + 4, "ARTWORK")
    c.ring:SetPoint("LEFT", 10 + BADGE + 8, 0)
    c.face = c:CreateTexture(nil, "ARTWORK", nil, 1)
    c.face:SetPoint("CENTER", c.ring)
    c.kicker = T.Text(c, "caption", "accent")
    c.name = T.Text(c, "label", "text")
    c.sub = T.Text(c, "small", "textDim")
    c.dist = T.Text(c, "heading", "text")
    c.dist:SetPoint("BOTTOMRIGHT", c, "TOPRIGHT", -10, -24)  -- in the kicker's line, clear of the name below
    c.doneBtn = IconButton(c, "done")
    c.skipBtn = IconButton(c, "skip")
    c.slide = c:CreateAnimationGroup()
    c.jump = c.slide:CreateAnimation("Translation")
    c.jump:SetDuration(0)
    c.jump:SetOrder(1)
    c.glide = c.slide:CreateAnimation("Translation")
    c.glide:SetDuration(SLIDE)
    c.glide:SetSmoothing("OUT")
    c.glide:SetOrder(2)
    c:SetScript("OnEnter", function(self)
        self:Hover(true)
        if not part.drag then Tooltip(self) end
    end)
    c:SetScript("OnLeave", function(self)
        GameTooltip:Hide()
        self:Hover(self:IsMouseOver())
    end)
    c:SetScript("OnDragStart", function(self)
        if not Ahead(self.state) then return end
        GameTooltip:Hide()
        self:Hover(false)
        part:BeginDrag(self)
    end)
    c:SetScript("OnDragStop", function(self)
        if part.drag and part.drag.card == self then
            self.dropped = GetTime()
            part:EndDrag()
        end
    end)
    c:SetScript("OnClick", function(self, button)
        if self.dropped and GetTime() - self.dropped < CLICK_AFTER_DRAG then return end
        if IsShiftKeyDown() then return ns.Window.ShowBoss(self.npc) end
        if button == "RightButton" then
            if self.state ~= "done" then ns.RunPlan.Skip(self.id, self.npc, self.state ~= "skipped") end
        elseif self.state == "open" then
            part:ToTop(self)
        else
            ns.Window.ShowBoss(self.npc)
        end
    end)
    c:Hide()
    return c
end
