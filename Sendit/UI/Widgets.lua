--[[
  Widgets: the control kit of the window and module pages, painted through the Theme. Value controls
  take a getter and a setter and have :Refresh().
  Switch, Slider, Button ("primary"), Segmented, Chevron, ShowMenu, Dropdown, Movable, Value, Inline,
  Check, Search, ScrollArea
]]
local _, ns = ...

local W = {}
ns.Widgets = W

local T = ns.Theme
local SIZE = T.SIZE

local function Hover(frame, color)
    T.Fill(frame, color or "hover", "HIGHLIGHT"):SetAllPoints()
end

local function ClickSound()
    PlaySound(SOUNDKIT.IG_MAINMENU_OPTION)
end

local function ToggleSound()
    PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
end

-- small: the slim switch of the sidebar's module rows
function W.Switch(parent, get, set, small)
    local w, h, knob = small and 24 or 36, small and 12 or 20, small and 8 or 14
    local inset = (h - knob) / 2 + knob / 2
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(w, h)
    b.track = T.Pill(b, "toggle", w, h, "ARTWORK", 0)
    b.track:SetPoint("LEFT", b, "LEFT", 0, 0)
    b.knob = T.Circle(b, "text", knob, "ARTWORK", 2)

    function b:Refresh()
        local on = get() and true or false
        self.track:Paint(on and "accent" or "toggle")
        T.Paint(self.knob, on and "onAccent" or "textDim")
        self.knob:ClearAllPoints()
        self.knob:SetPoint("CENTER", self, on and "RIGHT" or "LEFT", on and -inset or inset, 0)
    end
    b:SetScript("OnClick", function(self)
        set(not get())
        ToggleSound()
        self:Refresh()
    end)
    b:Refresh()
    return b
end

function W.Slider(parent, lo, hi, step, get, set, fmt, width)
    local s = CreateFrame("Slider", nil, parent)
    s:SetOrientation("HORIZONTAL")
    s:SetSize(width or 180, 16)
    s:SetMinMaxValues(lo, hi)
    s:SetValueStep(step)
    s:SetObeyStepOnDrag(true)
    s:EnableMouseWheel(true)

    local track = T.Fill(s, "track", "ARTWORK", 0)
    track:SetHeight(4)
    track:SetPoint("LEFT", 0, 0)
    track:SetPoint("RIGHT", 0, 0)

    local thumb = T.Circle(s, "text", 14, "OVERLAY", 1)
    s:SetThumbTexture(thumb)

    local fill = T.Fill(s, "accent", "ARTWORK", 1)
    fill:SetHeight(4)
    fill:SetPoint("LEFT", track, "LEFT")
    fill:SetPoint("RIGHT", thumb, "CENTER")

    s.value = T.Text(s, "label", "textDim")
    s.value:SetPoint("RIGHT", s, "LEFT", -12, 0)
    s.value:SetJustifyH("RIGHT")
    s.lead = 70  -- room the value needs left of the slider (Layout keeps a row's text out of it)

    local refreshing = false
    local function Show(v) s.value:SetText(fmt and fmt(v) or tostring(v)) end

    s:SetScript("OnValueChanged", function(_, v)
        v = math.floor(v / step + 0.5) * step
        Show(v)
        if not refreshing then set(v) end
    end)
    s:SetScript("OnMouseWheel", function(self, delta)
        self:SetValue(math.min(hi, math.max(lo, self:GetValue() + delta * step)))
    end)

    function s:Refresh()
        refreshing = true
        self:SetValue(get())
        refreshing = false
        Show(get())
    end
    s:Refresh()
    return s
end

function W.Button(parent, text, onClick, style)
    local primary = style == "primary"
    local b = CreateFrame("Button", nil, parent)
    b:SetHeight(28)
    T.Fill(b, primary and "accent" or "panelAlt", "BACKGROUND"):SetAllPoints()
    if not primary then T.Border(b, "border") end
    Hover(b, primary and "selected" or "hover")
    b.text = T.Text(b, "label", primary and "onAccent" or "text")
    if primary then T.NoShadow(b.text) end
    b.text:SetPoint("CENTER")
    function b:SetLabel(t)
        self.label = t
        self.text:SetText(ns.Locale.Resolve(t))
        self:SetWidth(math.max(80, self.text:GetStringWidth() + 28))
    end
    b:SetLabel(text)
    function b:Refresh() self:SetLabel(self.label) end  -- a function label follows a language switch
    b:SetScript("OnShow", b.Refresh)
    b:SetScript("OnClick", function(self, ...)
        ClickSound()
        onClick(self, ...)
    end)
    return b
end

-- Segmented: options = { { value, text[, color] } } (text may be a function; color: the picked button's fill role,
-- else accent); f.pad = room beside each button's text (default 28)
function W.Segmented(parent, options, get, set)
    local f = CreateFrame("Frame", nil, parent)
    f:SetHeight(28)
    T.Fill(f, "panelAlt", "BACKGROUND"):SetAllPoints()
    T.Border(f, "border")
    f.buttons = {}
    for i, opt in ipairs(options) do
        local b = CreateFrame("Button", nil, f)
        b.value = opt[1]
        b.sel = T.Fill(b, opt[3] or "accent", "ARTWORK")
        b.sel:SetAllPoints()
        T.Fill(b, "hover", "HIGHLIGHT"):SetAllPoints()
        b.text = T.Text(b, "label", "textDim")
        T.NoShadow(b.text)
        b.text:SetPoint("CENTER")
        b.label = opt[2]
        b:SetScript("OnClick", function(self)
            ClickSound()
            set(self.value)
            f:Refresh()
        end)
        f.buttons[i] = b
    end
    function f:Refresh()
        local v = get()
        local x = 1
        for _, b in ipairs(self.buttons) do
            b.text:SetText(ns.Locale.Resolve(b.label))
            b:SetSize(b.text:GetStringWidth() + (self.pad or 28), 26)
            b:SetPoint("LEFT", x, 0)
            x = x + b:GetWidth()
            local on = b.value == v
            b.sel:SetShown(on)
            T.Paint(b.text, on and "onAccent" or "textDim")
        end
        self:SetWidth(x + 1)
    end
    f:Refresh()
    return f
end

-- Chevron: two rotated hairlines; dir "down" | "up" | "left" | "right"
local CHEVRON = {  -- per direction: { x, y, angle } of both lines
    down = { { -2, 0, -45 }, { 2, 0, 45 } }, up = { { -2, 0, 45 }, { 2, 0, -45 } },
    right = { { 0, 2, -45 }, { 0, -2, 45 } }, left = { { 0, 2, 45 }, { 0, -2, -45 } },
}
function W.Chevron(parent, color, dir)
    local f = CreateFrame("Frame", nil, parent)
    local lines = CHEVRON[dir] or CHEVRON.down
    if lines[1][1] == 0 then f:SetSize(5, 8) else f:SetSize(8, 5) end
    f.lines = {}
    for i = 1, #lines do
        local line = T.Fill(f, color, "ARTWORK")
        line:SetSize(6, 1.5)
        f.lines[i] = line
    end
    function f:Point(d)
        for i, l in ipairs(CHEVRON[d] or CHEVRON.down) do
            self.lines[i]:ClearAllPoints()
            self.lines[i]:SetPoint("CENTER", l[1], l[2])
            self.lines[i]:SetRotation(math.rad(l[3]))
        end
    end
    f:Point(dir)
    return f
end

-- W.ShowMenu(anchor, { { value, text } }, current, onSelect); current may be a function(value) -> lit (switches:
-- several lit at once); { value, text, heading = true } is a group's caption (a line above it after the first);
-- detail = a dimmed text on the right; action = an entry that makes something (accent, a line above it). At least
-- as wide as its anchor, opaque, with a shadow. A click elsewhere, Escape or the anchor again closes it; the click elsewhere still
-- reaches what lies there (GLOBAL_MOUSE_DOWN, no screen-wide catcher: the game world stays usable).
local menu, menuAnchor

local function HideMenu()
    if menu then menu:Hide() end
end

local function BuildMenu()
    menu = CreateFrame("Frame", "SenditMenu", UIParent)
    ns.ownFrames[menu] = true
    menu:SetFrameStrata("FULLSCREEN_DIALOG")
    menu:SetClampedToScreen(true)
    menu:Hide()
    tinsert(UISpecialFrames, "SenditMenu")
    menu:RegisterEvent("GLOBAL_MOUSE_DOWN")
    menu:SetScript("OnEvent", function(self)
        if not self:IsShown() or self:IsMouseOver() then return end
        if menuAnchor and menuAnchor:IsMouseOver() then return end  -- its anchor toggles it itself
        HideMenu()
    end)
    menu:EnableMouse(true)
    menu:SetToplevel(true)
    T.Fill(menu, "panelAlt", "BACKGROUND"):SetAllPoints()
    T.Border(menu, "border")
    menu.items = {}
end

local ITEM, HEAD, PAD = 26, 24, 4  -- an entry's height, a caption's, the menu's inner edge

function W.ShowMenu(anchor, options, current, onSelect)
    if not menu then BuildMenu() end
    if menu:IsShown() and menuAnchor == anchor then return HideMenu() end
    menuAnchor = anchor
    local width, y = math.max(150, anchor:GetWidth() or 0), PAD
    for i, opt in ipairs(options) do
        local b = menu.items[i]
        if not b then
            b = CreateFrame("Button", nil, menu)
            b:SetPoint("RIGHT", -1, 0)
            T.Fill(b, "hover", "HIGHLIGHT"):SetAllPoints()
            b.dot = T.Fill(b, "accent", "ARTWORK")
            b.dot:SetSize(4, 4)
            b.dot:SetPoint("LEFT", 10, 0)
            b.text = T.Text(b, "label", "text")
            b.detail = T.Text(b, "caption", "textMuted")
            b.detail:SetPoint("RIGHT", -12, 0)
            b.line = T.Fill(b, "border", "ARTWORK")
            b.line:SetHeight(1)
            b.line:SetPoint("TOPLEFT", 8, 0)
            b.line:SetPoint("TOPRIGHT", -8, 0)
            menu.items[i] = b
        end
        local h = opt.heading and HEAD or ITEM
        b:SetHeight(h)
        b:SetPoint("TOPLEFT", 1, -y)
        y = y + h
        b.text:SetText(opt[2])
        b.detail:SetText(opt.detail or "")
        b.detail:SetShown(opt.detail ~= nil)
        b.line:SetShown((opt.heading or opt.action) and i > 1 or false)
        width = math.max(width, b.text:GetStringWidth() + (opt.detail and b.detail:GetStringWidth() + 24 or 0) + 44)
        b:EnableMouse(not opt.heading)  -- a heading: a group's caption, not to click
        b.text:ClearAllPoints()
        b.text:SetPoint("LEFT", opt.heading and 10 or 22, opt.heading and -3 or 0)
        if opt.heading then
            b.dot:Hide()
            T.SetFont(b.text, 10)
            T.Paint(b.text, "textMuted")
            b:SetScript("OnClick", nil)
        else
            local on
            if type(current) == "function" then on = current(opt[1]) == true else on = opt[1] == current end
            b.dot:SetShown(on)
            T.SetFont(b.text, 12)
            T.Paint(b.text, (on or opt.action) and "accent" or "text")
            b:SetScript("OnClick", function()
                ClickSound()
                HideMenu()
                onSelect(opt[1])
            end)
        end
        b:Show()
    end
    for i = #options + 1, #menu.items do menu.items[i]:Hide() end
    menu:SetSize(width, y + PAD)
    menu:ClearAllPoints()
    menu:SetPoint("TOPRIGHT", anchor, "BOTTOMRIGHT", 0, -2)
    menu:Show()
    T.FadeIn(menu, 0.12, 4)
end

-- Dropdown: options() -> { { value, text } } each time it opens
function W.Dropdown(parent, width, options, get, set)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(width, 28)
    T.Fill(b, "panelAlt", "BACKGROUND"):SetAllPoints()
    T.Border(b, "border")
    Hover(b)
    b.text = T.Text(b, "label", "text")
    b.text:SetPoint("LEFT", 10, 0)
    b.text:SetPoint("RIGHT", -24, 0)
    W.Chevron(b, "textDim"):SetPoint("RIGHT", -10, 0)
    function b:Refresh()
        local current = get()
        local label = current or ""
        for _, opt in ipairs(options()) do
            if opt[1] == current then label = opt[2] end
        end
        self.text:SetText(label)
    end
    b:SetScript("OnClick", function(self)
        ClickSound()
        W.ShowMenu(self, options(), get(), function(value)
            set(value)
            self:Refresh()
        end)
    end)
    b:Refresh()
    return b
end

-- Movable(frame, handle, { store, key, default, canMove(), onDrop() }) -> Restore()
function W.Movable(frame, handle, opts)
    opts = opts or {}
    frame:SetMovable(true)
    frame:SetClampedToScreen(true)
    handle:EnableMouse(true)
    handle:RegisterForDrag("LeftButton")
    local function Restore()
        local p = opts.store and opts.store[opts.key] or opts.default
        if not p then return end
        frame:ClearAllPoints()
        frame:SetPoint(p[1], frame:GetParent(), p[2], p[3], p[4])
    end
    handle:SetScript("OnDragStart", function()
        if opts.canMove and not opts.canMove() then return end
        frame:StartMoving()
    end)
    handle:SetScript("OnDragStop", function()
        frame:StopMovingOrSizing()
        if opts.store then
            local point, _, relPoint, x, y = frame:GetPoint(1)
            opts.store[opts.key] = { point, relPoint, x, y }
            Restore()  -- StartMoving may re-anchor to UIParent: keep the parent
        end
        if opts.onDrop then opts.onDrop() end
    end)
    Restore()
    return Restore
end

function W.Value(parent, width, text)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(width, 28)
    f.text = T.Text(f, "label", "accent")
    f.text:SetAllPoints()
    f.text:SetJustifyH("RIGHT")
    function f:Refresh() self.text:SetText(text() or "") end
    f:Refresh()
    return f
end

function W.Inline(parent, widgets, gap)
    local f = CreateFrame("Frame", nil, parent)
    local x, h = 0, 0
    for i, w in ipairs(widgets) do
        w:SetParent(f)
        w:ClearAllPoints()
        w:SetPoint("LEFT", x, 0)
        x = x + w:GetWidth() + (i < #widgets and (gap or 8) or 0)
        h = math.max(h, w:GetHeight())
    end
    f:SetSize(x, h)
    function f:Refresh()
        for _, w in ipairs(widgets) do
            if w.Refresh then w:Refresh() end
        end
    end
    return f
end

function W.Check(parent, onClick)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(16, 16)
    T.Border(b, "box")
    b.fill = T.Fill(b, "accent", "ARTWORK")
    b.fill:SetAllPoints()
    b.mark = b:CreateTexture(nil, "OVERLAY")
    b.mark:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
    b.mark:SetPoint("CENTER")
    b.mark:SetSize(18, 18)
    T.Paint(b.mark, "onAccent")
    Hover(b)
    function b:Set(checked, locked)
        self.checked = checked
        self.fill:SetShown(checked)
        self.mark:SetShown(checked)
        self:SetEnabled(not locked)
        self:SetAlpha(locked and 0.35 or 1)
    end
    b:SetScript("OnClick", function(self)
        ToggleSound()
        onClick(self, not self.checked)
    end)
    return b
end

function W.Search(parent, placeholder, onChange)
    local e = CreateFrame("EditBox", nil, parent)
    e:SetHeight(28)
    e:SetAutoFocus(false)
    e:SetFontObject(ChatFontNormal)
    e:SetTextInsets(10, 10, 0, 0)
    T.Paint(e, "text")
    T.Fill(e, "panelAlt", "BACKGROUND"):SetAllPoints()
    T.Border(e, "border")
    e.hint = T.Text(e, "label", "textMuted")
    e.hint:SetPoint("LEFT", 10, 0)
    e.hint:SetPoint("RIGHT", -10, 0)
    e.hint:SetJustifyH("LEFT")
    e.hint:SetWordWrap(false)
    e.hint:SetText(placeholder)
    e:SetScript("OnTextChanged", function(self)
        self.hint:SetShown(self:GetText() == "")
        onChange(self:GetText())
    end)
    e:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    e:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    return e
end

-- ScrollArea: a scrolling list like the sidebar's - the wheel eases the offset (at once without animations),
-- a thin bar shows where the view is (drag it), a chevron at the foot that there is more. sf.content is the
-- parent of the rows; sf:SetVerticalScroll(y) jumps, sf:ScrollTo(y[, now]) glides. The bar (sf.cover) shows, hides
-- and fades with the area.
local WHEEL, EASE, BAR_W, THUMB_MIN = 48, 14, 2, 24
function W.ScrollArea(parent)
    local sf = CreateFrame("ScrollFrame", nil, parent)
    local content = CreateFrame("Frame", nil, sf)
    content:SetSize(1, 1)
    sf:SetScrollChild(content)
    sf.content = content
    sf.offset, sf.target = 0, 0
    local native = sf.SetVerticalScroll

    local cover = CreateFrame("Frame", nil, parent)  -- above the rows: bar and chevron
    cover:SetAllPoints(sf)
    cover:SetFrameLevel(sf:GetFrameLevel() + 20)
    local track = T.Fill(cover, "track", "OVERLAY")
    track:SetWidth(BAR_W)
    track:SetPoint("TOPRIGHT", sf, "TOPRIGHT", -1, -2)
    track:SetPoint("BOTTOMRIGHT", sf, "BOTTOMRIGHT", -1, 2)
    local thumb = CreateFrame("Button", nil, cover)
    thumb:SetWidth(10)
    thumb.fill = T.Fill(thumb, "accent", "OVERLAY", 0, 0.5)
    thumb.fill:SetWidth(BAR_W)
    thumb.fill:SetPoint("TOPRIGHT", -1, 0)
    thumb.fill:SetPoint("BOTTOMRIGHT", -1, 0)
    local more = CreateFrame("Frame", nil, cover)
    more:SetSize(16, 10)
    more:SetPoint("BOTTOM", sf, "BOTTOM", 0, 1)
    W.Chevron(more, "textMuted", "down"):SetPoint("CENTER")
    sf.thumb, sf.track, sf.more, sf.cover = thumb, track, more, cover
    -- the bar lies on a sibling: it hides and fades with the area
    -- (the calls, not OnShow / OnHide: those do not fire while the window itself is hidden)
    local function Follow() cover:SetShown(sf:IsShown()) end
    for _, m in ipairs({ "Show", "Hide", "SetShown" }) do hooksecurefunc(sf, m, Follow) end
    hooksecurefunc(sf, "SetAlpha", function(_, a) cover:SetAlpha(a) end)

    local function Max() return math.max(0, content:GetHeight() - (sf:GetHeight() or 0)) end

    local function Paint()
        local view, max = sf:GetHeight() or 0, Max()
        local scrolls = max > 0.5
        track:SetShown(scrolls)
        thumb:SetShown(scrolls)
        more:SetShown(scrolls and sf.offset < max - 1)
        if not scrolls then return end
        local trackH = view - 4
        local h = math.max(THUMB_MIN, trackH * view / content:GetHeight())
        thumb:SetHeight(h)
        thumb:SetPoint("TOPRIGHT", sf, "TOPRIGHT", 0, -2 - (trackH - h) * math.min(1, sf.offset / max))
    end
    sf.PaintBar = Paint

    -- a jump (from code): no glide left over
    function sf:SetVerticalScroll(y)
        y = math.max(0, math.min(Max(), y or 0))
        self.offset, self.target = y, y
        self:SetScript("OnUpdate", nil)
        native(self, y)
        Paint()
    end

    local function Step(self, elapsed)
        local d = self.target - self.offset
        if math.abs(d) < 0.5 then
            self.offset = self.target
            self:SetScript("OnUpdate", nil)
        else
            self.offset = self.offset + d * math.min(1, elapsed * EASE)
        end
        native(self, self.offset)
        Paint()
    end

    function sf:ScrollTo(y, now)
        local target = math.max(0, math.min(Max(), y or 0))
        if now or not T.Animated() then return self:SetVerticalScroll(target) end
        self.target = target
        self:SetScript("OnUpdate", Step)
    end

    sf:EnableMouseWheel(true)
    sf:SetScript("OnMouseWheel", function(self, delta) self:ScrollTo(self.target - delta * WHEEL) end)
    -- size changes come in while the client lays frames out: the offset and bar follow a frame later
    -- (anchoring during its layout pass is refused - "SetPoint would result in anchor family connection")
    local due
    local function Later()
        if due then return end
        due = true
        C_Timer.After(0, function()
            due = nil
            sf:SetVerticalScroll(sf.target)
        end)
    end
    sf:SetScript("OnSizeChanged", function(_, w)
        content:SetWidth(w)
        Later()
    end)
    content:SetScript("OnSizeChanged", Later)
    sf:SetScript("OnEnter", function() T.Paint(thumb.fill, "accent", 0.9) end)
    sf:SetScript("OnLeave", function() T.Paint(thumb.fill, "accent", 0.5) end)

    thumb:RegisterForDrag("LeftButton")
    thumb:SetScript("OnEnter", function(self) T.Paint(self.fill, "accent", 1) end)
    thumb:SetScript("OnLeave", function(self) T.Paint(self.fill, "accent", 0.5) end)
    thumb:SetScript("OnDragStart", function(self)
        local _, y = GetCursorPosition()
        self.from, self.start = y / self:GetEffectiveScale(), sf.offset
        self:SetScript("OnUpdate", function()
            local _, now = GetCursorPosition()
            local view = sf:GetHeight() or 1
            local range = math.max(1, view - 4 - self:GetHeight())
            sf:SetVerticalScroll(self.start + (self.from - now / self:GetEffectiveScale()) * Max() / range)
        end)
    end)
    thumb:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
    Paint()
    return sf
end
