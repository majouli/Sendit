--[[
  TourView: shows a tour (Core/Tours.lua) - the screen dims around the part shown (four shades leave it clear), a gold
  frame glides there (GLIDE s, eased) and a soft ring pulses round it, a bubble beside it gives the step's title and
  text, dots for the steps, Next / Done and Skip. Escape or Skip ends it. Moves by position and alpha only.
  TourView.Run(tour);  TourView.Stop();  TourView.Running() -> the tour shown | nil;  TourView.Step() -> its step
]]
local _, ns = ...
local T, W = ns.Theme, ns.Widgets
local TourView = {}
ns.TourView = TourView

local GLIDE, PAD, BUBBLE_W, DOT, SHADE = 0.3, 6, 300, 6, 0.55
local FOOT = 62  -- the bubble below its text: a gap, the buttons and dots row, the margin
local view, tour, steps, at

local function Smooth(p) return p * p * (3 - 2 * p) end

-- the steps that have a visible target (their open run first)
local function Target(step)
    if step.open then pcall(step.open) end
    local ok, f = pcall(step.target)
    return ok and f and f.IsVisible and f:IsVisible() and f or nil
end

local function Build()
    view = CreateFrame("Frame", "SenditTour", UIParent)
    ns.ownFrames[view] = true
    view:SetAllPoints(UIParent)
    view:SetFrameStrata("FULLSCREEN_DIALOG")
    view:EnableMouse(true)  -- the tour holds the screen while it runs
    view:EnableKeyboard(true)
    view:SetPropagateKeyboardInput(true)
    view:SetScript("OnKeyDown", function(self, key)
        if key == "ESCAPE" then self:SetPropagateKeyboardInput(false) TourView.Stop() end
    end)
    view:Hide()
    view.shades = {}
    for i = 1, 4 do view.shades[i] = T.Fill(view, "shadow", "BACKGROUND", 0, SHADE) end

    view.hole = CreateFrame("Frame", nil, view)  -- the part shown (gliding)
    view.ring = CreateFrame("Frame", nil, view)
    view.ring:SetPoint("TOPLEFT", view.hole, -5, 5)
    view.ring:SetPoint("BOTTOMRIGHT", view.hole, 5, -5)
    for _, e in ipairs(T.Border(view.ring, "accent")) do T.Paint(e, "accent", 0.45) end
    view.frame = T.Border(view.hole, "accent")
    local pulse = view.ring:CreateAnimationGroup()
    pulse:SetLooping("BOUNCE")
    local a = pulse:CreateAnimation("Alpha")
    a:SetFromAlpha(1)
    a:SetToAlpha(0.15)
    a:SetDuration(0.7)
    a:SetSmoothing("IN_OUT")
    view.pulse = pulse

    local b = CreateFrame("Frame", nil, view)
    b:SetWidth(BUBBLE_W)
    T.Fill(b, "bg", "BACKGROUND"):SetAllPoints()
    T.Border(b, "accent")
    -- fixed widths: the wrapped height is known right after SetText (two anchors resolve only on the next layout)
    b.title = T.Text(b, "heading", "accent")
    b.title:SetPoint("TOPLEFT", 14, -12)
    b.title:SetWidth(BUBBLE_W - 28)
    b.title:SetWordWrap(true)
    b.text = T.Text(b, "body", "text")
    b.text:SetPoint("TOPLEFT", b.title, "BOTTOMLEFT", 0, -6)
    b.text:SetWidth(BUBBLE_W - 28)
    b.text:SetWordWrap(true)
    b.text:SetSpacing(2)
    b.next = W.Button(b, "", function() TourView.Next() end, "primary")
    b.next:SetPoint("BOTTOMRIGHT", -10, 10)
    b.skip = W.Button(b, "", function() TourView.Stop() end)
    b.skip:SetPoint("RIGHT", b.next, "LEFT", -6, 0)
    b.dots = {}
    view.bubble = b
end

local function Shade(l, r, t, btm)
    local s, w, h = view.shades, UIParent:GetWidth(), UIParent:GetHeight()
    for _, x in ipairs(s) do x:ClearAllPoints() end
    s[1]:SetPoint("TOPLEFT") s[1]:SetPoint("BOTTOMLEFT") s[1]:SetWidth(math.max(0.01, l))
    s[2]:SetPoint("TOPRIGHT") s[2]:SetPoint("BOTTOMRIGHT") s[2]:SetWidth(math.max(0.01, w - r))
    s[3]:SetPoint("TOPLEFT", l, 0) s[3]:SetPoint("TOPRIGHT", -(w - r), 0) s[3]:SetHeight(math.max(0.01, h - t))
    s[4]:SetPoint("BOTTOMLEFT", l, 0) s[4]:SetPoint("BOTTOMRIGHT", -(w - r), 0) s[4]:SetHeight(math.max(0.01, btm))
end

-- the hole at a box (UIParent units: left, right, top, bottom)
local function Place(box)
    view.hole:ClearAllPoints()
    view.hole:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", box[1], box[4])
    view.hole:SetSize(math.max(1, box[2] - box[1]), math.max(1, box[3] - box[4]))
    Shade(box[1], box[2], box[3], box[4])
end

local function BoxOf(f)
    local s = f:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local l, b, w, h = f:GetRect()
    if not l then return nil end
    return { l * s - PAD, (l + w) * s + PAD, (b + h) * s + PAD, b * s - PAD }
end

-- the bubble beside the part: right of it when it fits, else left, else under it
local function Bubble(box, step, i, n)
    local b = view.bubble
    local title, text = ns.Tours.Text(step)
    b.title:SetText(title)
    b.text:SetText(text)
    local L = ns.TourL
    b.next:SetLabel(i == n and L.DONE or L.NEXT)
    b.skip:SetLabel(L.SKIP)
    b.skip:SetShown(i < n)
    for d = 1, math.max(n, #b.dots) do
        local dot = b.dots[d] or T.Circle(b, "textDim", DOT, "ARTWORK")
        b.dots[d] = dot
        dot:ClearAllPoints()
        dot:SetPoint("BOTTOMLEFT", 14 + (d - 1) * (DOT + 5), 20)
        dot:SetShown(d <= n)
        T.Paint(dot, d == i and "accent" or "textDim")
    end
    b:SetHeight(12 + (b.title:GetStringHeight() or 14) + 6 + (b.text:GetStringHeight() or 14) + FOOT)
    b:ClearAllPoints()
    local w = UIParent:GetWidth()
    local mid = (box[3] + box[4]) / 2
    if box[2] + 16 + BUBBLE_W < w then b:SetPoint("LEFT", UIParent, "BOTTOMLEFT", box[2] + 16, mid)
    elseif box[1] - 16 - BUBBLE_W > 0 then b:SetPoint("RIGHT", UIParent, "BOTTOMLEFT", box[1] - 16, mid)
    else b:SetPoint("TOP", UIParent, "BOTTOMLEFT", (box[1] + box[2]) / 2, box[4] - 16) end
    b:SetClampedToScreen(true)
    T.FadeIn(b, 0.2, 6)
end

local function Show(i)
    local step = steps[i]
    local f = step and Target(step)
    if not f then  -- gone meanwhile: the next one
        if i < #steps then return Show(i + 1) end
        return TourView.Stop()
    end
    at = i
    local to = BoxOf(f)
    if not to then return TourView.Stop() end
    local from = view.box
    view.box = to
    if from and T.Animated() then
        local t = 0
        view:SetScript("OnUpdate", function(self, dt)
            t = math.min(1, t + dt / GLIDE)
            local p = Smooth(t)
            local box = {}
            for k = 1, 4 do box[k] = from[k] + (to[k] - from[k]) * p end
            Place(box)
            if t >= 1 then self:SetScript("OnUpdate", nil) end
        end)
    else
        Place(to)
    end
    Bubble(to, step, i, #steps)
end

function TourView.Run(t)
    if not view then Build() end
    tour, steps, view.box = t, {}, nil
    for _, s in ipairs(t.steps) do steps[#steps + 1] = s end
    view:SetPropagateKeyboardInput(true)
    view:Show()
    if T.Animated() then view.pulse:Play() end
    Show(1)
end

function TourView.Next()
    if not at then return end
    if at >= #steps then return TourView.Stop() end
    Show(at + 1)
end

function TourView.Stop()
    if not view then return end
    view:SetScript("OnUpdate", nil)
    view.pulse:Stop()
    view:Hide()
    tour, steps, at = nil, nil, nil
end

function TourView.Running() return view and view:IsShown() and tour or nil end
function TourView.Step() return at end
