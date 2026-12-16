--[[
  BossList: the list that drops out of the boss bar (BossBar) to pick a boss - every living boss as a card (portrait,
  name, yards, the leg's number) grouped by wing (the next boss's wing first, headings where there are several),
  nearest first, the ones done folded into a row that unfolds them. A click on a card makes it the goal and closes
  the list; on the goal's card it turns the way off. Opens and closes as one piece (fades and glides out of the bar);
  Escape or a click outside the bar and the list closes it. Longer than the room down to the screen's edge, it
  scrolls (it opens at its top).
  BossList.Create(bar) -> list (bar: id, frame, Paint);  list:Paint(line) (BossLine.Of);  list:Open(on) (nil: toggle);
  list:IsShown();  list.frame;  list.closing (while it closes)
]]
local _, ns = ...
local T, W = Sendit.Theme, Sendit.Widgets
local L = ns.L
local Look, Line = ns.BossLook, ns.BossLine
local BossList = {}
ns.BossList = BossList

local PAD = 6
local ROW, FACE, HEAD = 26, 20, 18     -- a card's height, its portrait, a wing heading
local DROP, DROP_TIME = 8, 0.15        -- the list glides this many pixels out of the bar in this many seconds
local EDGE, MIN_LIST = 12, 120         -- the list ends this far above the screen's bottom edge; it keeps this height at least
local TWO_COLUMNS = 300                -- pixels wide: cards in two columns

local function Card(list)
    local bar = list.bar
    local r = CreateFrame("Button", nil, list.scroll.content)
    r:SetHeight(ROW)
    r.bg = T.Fill(r, "panelAlt", "BACKGROUND")
    r.bg:SetAllPoints()
    T.Fill(r, "hover", "HIGHLIGHT"):SetAllPoints()
    r.ring = T.Circle(r, "accent", FACE + 3, "BORDER")
    r.ring:SetPoint("LEFT", 5, 0)
    r.face = r:CreateTexture(nil, "ARTWORK")
    r.face:SetSize(FACE, FACE)
    r.face:SetPoint("CENTER", r.ring, "CENTER")
    r.yards = T.Text(r, "caption", "textDim")
    r.yards:SetPoint("RIGHT", -6, 0)
    r.name = T.Text(r, "small", "text")
    r.name:SetPoint("LEFT", r.ring, "RIGHT", 6, 0)
    r.name:SetPoint("RIGHT", r.yards, "LEFT", -4, 0)
    r.name:SetJustifyH("LEFT")
    r.name:SetWordWrap(false)
    r:SetScript("OnEnter", function(self)
        Look.Tip(self, self.e.info.name, Look.About(bar.id, self.e), Line.Leads(bar.id, self.e) and L.bossBarOff or L.bossBarGo)
    end)
    r:SetScript("OnLeave", function() GameTooltip:Hide() end)
    r:SetScript("OnClick", function(self)
        Look.Toggle(bar.id, self.e)
        list:Open(false)
    end)
    return r
end

local function Heading(list)
    local h = CreateFrame("Button", nil, list.scroll.content)
    h:SetHeight(HEAD)
    h.text = T.Text(h, "caption", "accent")
    h.text:SetPoint("LEFT", 2, 0)
    h:SetScript("OnClick", function(self)
        if not self.toggles then return end
        list.showDone = not list.showDone
        list.bar:Paint()
    end)
    return h
end

-- the rows in their order: wing headings, cards, the row of the ones done (and them, unfolded)
local function Items(list, line)
    local id, living, wings = list.bar.id, {}, {}
    for _, e in ipairs(line.all) do
        if not Line.Dead(id, e) then
            living[#living + 1] = e
            wings[e.wing] = true
        end
    end
    local several = next(wings) ~= nil and next(wings, next(wings)) ~= nil
    local first = line.next and line.next.wing
    table.sort(living, function(a, b)
        if several and a.wing ~= b.wing then
            if (a.wing == first) ~= (b.wing == first) then return a.wing == first end
            return a.wing < b.wing
        end
        return Line.Nearer(a, b)
    end)
    local items, lastWing = {}, nil
    for _, e in ipairs(living) do
        if several and e.wing ~= lastWing then items[#items + 1] = { head = e.wing } end
        lastWing = e.wing
        items[#items + 1] = { e = e }
    end
    if #line.done > 0 then
        items[#items + 1] = { doneRow = true }
        if list.showDone then for _, e in ipairs(line.done) do items[#items + 1] = { e = e, dim = true } end end
    end
    return items
end

local Methods = {}

function Methods:IsShown() return self.frame:IsShown() end

function Methods:Paint(line)
    local id, width = self.bar.id, self.bar.frame:GetWidth() or 0
    local cols = width >= TWO_COLUMNS and 2 or 1
    local colW = (width - 2 * PAD - (cols - 1) * 4) / cols
    local y, col, heads, cards = PAD, 0, 0, 0
    for _, it in ipairs(Items(self, line)) do
        if it.head or it.doneRow then
            if col > 0 then y, col = y + ROW + 4, 0 end
            heads = heads + 1
            local h = self.heads[heads] or Heading(self)
            self.heads[heads] = h
            h.toggles = it.doneRow
            h.text:SetText(it.head and it.head:upper() or L.bossBarDone:format(#line.done) .. (self.showDone and "  -" or "  +"))
            T.Paint(h.text, it.head and "accent" or "textDim")
            h:ClearAllPoints()
            h:SetPoint("TOPLEFT", PAD, -y)
            h:SetWidth(width - 2 * PAD)
            h:Show()
            y = y + HEAD
        else
            cards = cards + 1
            local r = self.cards[cards] or Card(self)
            self.cards[cards] = r
            r.e = it.e
            Look.Face(r.face, it.e.info)
            r.face:SetDesaturated(it.dim == true)
            Look.Ring(r.ring, it.e)
            r.name:SetText(Look.Leg(it.e) .. it.e.info.name)
            r.yards:SetText(it.e.yards and not it.dim and Look.Yards(it.e.yards) or "")
            T.Paint(r.bg, Line.Leads(id, it.e) and "selected" or "panelAlt")
            r:ClearAllPoints()
            r:SetPoint("TOPLEFT", PAD + col * (colW + 4), -y)
            r:SetWidth(colW)
            r:SetAlpha(it.dim and 0.55 or 1)
            r:Show()
            col = col + 1
            if col >= cols then y, col = y + ROW + 4, 0 end
        end
    end
    if col > 0 then y = y + ROW + 4 end
    for i = heads + 1, #self.heads do self.heads[i]:Hide() end
    for i = cards + 1, #self.cards do self.cards[i]:Hide() end
    local total = y + PAD - 4
    local bottom = self.bar.frame:GetBottom()
    local room = bottom and math.max(MIN_LIST, bottom - 2 - DROP - EDGE) or total
    self.scroll.content:SetSize(width, total)
    self.frame:SetHeight(math.min(total, room))
    self.scroll:SetVerticalScroll(self.scroll.target)
end

function Methods:Open(on)
    local f = self.frame
    if on == nil then on = not f:IsShown() or self.closing end
    if on and self.bar.id then
        self.opening:Stop()
        self.shutting:Stop()
        self.closing = nil
        self.showDone = false
        self.scroll.target = 0
        f:Show()
        self.bar:Paint()
        self.opening:Play()
    elseif f:IsShown() and not self.closing then
        self.closing = true
        self.opening:Stop()
        self.shutting:Play()
    end
    self.bar.chev.chevron:Point(on and "up" or "down")
end

-- a click outside the bar and its list closes the list
local closer = CreateFrame("Frame")
closer:SetScript("OnEvent", function(self)
    local list = self.list
    if list and list:IsShown() and not (list.frame:IsMouseOver() or list.bar.frame:IsMouseOver()) then list:Open(false) end
end)

function BossList.Create(bar)
    local list = { bar = bar, cards = {}, heads = {} }
    for name, fn in pairs(Methods) do list[name] = fn end
    local anchor = bar.frame
    local f = CreateFrame("Frame", "SenditMapsBossList", anchor)  -- named: Escape closes it (UISpecialFrames)
    f:SetFrameLevel(anchor:GetFrameLevel() + 20)
    T.Fill(f, "bg", "BACKGROUND", 0, 0.96):SetAllPoints()
    T.Border(f, "accent")
    f:EnableMouse(true)
    f:Hide()
    tinsert(UISpecialFrames, "SenditMapsBossList")
    list.frame = f
    list.scroll = W.ScrollArea(f)
    list.scroll:SetPoint("TOPLEFT")
    list.scroll:SetPoint("BOTTOMRIGHT")
    f:SetScript("OnHide", function()
        list.closing = nil
        closer:UnregisterEvent("GLOBAL_MOUSE_DOWN")
        bar.chev.chevron:Point("down")
    end)
    f:SetScript("OnShow", function()
        closer.list = list
        pcall(closer.RegisterEvent, closer, "GLOBAL_MOUSE_DOWN")
    end)
    -- opening: out of the bar, fading in; closing: back up, fading out, then hidden (translation + alpha only; a
    -- translation springs back when it ends, so the list is anchored where it ends)
    local function Place(dy)
        f:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -2 + dy)
        f:SetPoint("TOPRIGHT", anchor, "BOTTOMRIGHT", 0, -2 + dy)
    end
    Place(0)
    local function Group(dy, from, to, done)
        local g = f:CreateAnimationGroup()
        local move = g:CreateAnimation("Translation")
        move:SetOffset(0, dy)
        move:SetDuration(DROP_TIME)
        move:SetSmoothing(dy < 0 and "OUT" or "IN")
        local fade = g:CreateAnimation("Alpha")
        fade:SetFromAlpha(from)
        fade:SetToAlpha(to)
        fade:SetDuration(DROP_TIME)
        g:SetScript("OnFinished", done)
        return g
    end
    list.opening = Group(-DROP, 0, 1, function() Place(0) end)
    list.opening:SetScript("OnPlay", function() Place(DROP) end)
    list.opening:SetScript("OnStop", function() Place(0) end)
    list.shutting = Group(DROP, 1, 0, function()
        list.closing = nil
        f:Hide()
    end)
    return list
end
