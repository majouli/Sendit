--[[
  RouteLine: the way to the goal on a map view - dots that flow towards the goal at a fixed spacing on
  screen (any zoom), the places it jumps down (way.hints: a small mark, the drop in its tooltip), and the goal: a
  pulsing ring (click: the way is dropped, ns.Nav.Clear).
  RouteLine.Create(view[, opts]) -> line;  line:Show(way, place) / line:Hide();  line:SetFlow(false): the dots stand
    still (laid out only when shown or the view moves - no work a frame);  line:SetQuiet(on): a suggested way (Suggest) -
    the dots faint and still, the goal ring dim;  line:Distance(cx, cy) -> screen pixels
    from a point of the viewport to the way shown | nil
    opts.color = { r, g, b }: the dots in that colour (else the theme's accent; line:SetColor(c | nil) later);
    opts.goal = false: no goal ring;  opts.all = true: every stretch both of whose ends are placed is drawn, one off
    the level shown dimmed (DIM); line.all may change before a Show
  place(point) -> x, y on the canvas shown, here (the point lies on the level shown) | nil; a stretch is
  drawn where both its ends are placed and one of them is here (stairs between levels show on both).
]]
local _, ns = ...
local T = Sendit.Theme
local L = ns.L
local RouteLine = {}
ns.RouteLine = RouteLine

local GAP, DOT, MAX_DOTS = 11, 5, 500  -- screen pixels between dots, dot size, dots at most
local FLOW = 14                         -- screen pixels per second the dots move
local FRAME = 0.05                      -- seconds between the flow's steps
local GOAL = 18
local DIM = 0.35                        -- alpha of the dots of a stretch off the level shown (opts.all)
local HINT = 16                         -- a jump mark's size
local QUIET = 0.55                      -- alpha of a suggested way's dots

local Methods = {}

function Methods:Layout()
    if not self.layer:IsShown() then return end
    local view, legs = self.view, self.legs
    local w, h = view:Size()
    local shift = self.flow and (GetTime() * FLOW) % GAP or 0
    local used = 0
    for _, leg in ipairs(legs) do
        local x1, y1 = view.x + leg[1] * view.zoom, view.y + leg[2] * view.zoom
        local x2, y2 = view.x + leg[3] * view.zoom, view.y + leg[4] * view.zoom
        local len = math.sqrt((x2 - x1) ^ 2 + (y2 - y1) ^ 2)
        local at = (shift - leg.start * view.zoom) % GAP  -- spacing runs on across the stretches, towards the goal
        while at < len and used < MAX_DOTS do
            local k = at / len
            local x, y = x1 + (x2 - x1) * k, y1 + (y2 - y1) * k
            if x > -DOT and y > -DOT and x < w + DOT and y < h + DOT then
                used = used + 1
                local dot = self.dots[used]
                if not dot then  -- a dark rim: the dots stay visible on the warm floor of the level shown
                    dot = T.Circle(self.layer, "onAccent", DOT + 2, "ARTWORK")
                    local core = T.Circle(self.layer, "accent", DOT, "OVERLAY")
                    if self.color then
                        T.Own(core)
                        core:SetVertexColor(self.color[1], self.color[2], self.color[3], 1)
                    end
                    core:SetPoint("CENTER", dot)
                    dot.core = core
                    self.dots[used] = dot
                end
                dot:ClearAllPoints()
                dot:SetPoint("CENTER", view.viewport, "TOPLEFT", x, -y)
                if self.dims then
                    local a = leg.dim and DIM or 1
                    T.Alpha(dot, a)
                    if self.color then
                        dot.core:SetVertexColor(self.color[1], self.color[2], self.color[3], a)
                    else
                        T.Alpha(dot.core, a)
                    end
                end
                dot:Show()
                dot.core:Show()
            end
            at = at + GAP
        end
    end
    for i = used + 1, #self.dots do
        self.dots[i]:Hide()
        self.dots[i].core:Hide()
    end
end

function Methods:Show(way, place)
    local legs, run = {}, 0
    for i = 1, #(way or {}) - 1 do
        local ax, ay, ah = place(way[i])
        local bx, by, bh = place(way[i + 1])
        if ax and bx and (ah or bh or self.all) then
            legs[#legs + 1] = { ax, ay, bx, by, start = run, dim = not (ah or bh) }
            run = run + math.sqrt((bx - ax) ^ 2 + (by - ay) ^ 2)
        end
    end
    self.legs = legs
    local last = way and way[#way]
    local gx, gy, here
    if last then gx, gy, here = place(last) end
    if not here then gx, gy = nil, nil end
    if self.goal then
        self.goal.mapX, self.goal.mapY = gx, gy
        self.goal:SetShown(gx ~= nil)
        if gx then self.view:Place(self.goal) end
    end
    self.layer:SetShown(#legs > 0)
    self:Layout()
    self:ShowHints(way and way.hints, place)
end

-- where the way jumps down: a small mark with a down chevron, the drop in the tooltip
local function HintMark(view)
    local m = CreateFrame("Button", nil, view.viewport)
    m:SetSize(HINT, HINT)
    m:SetFrameLevel(view.viewport:GetFrameLevel() + 625)
    m.ring = T.Circle(m, "accent", HINT, "BACKGROUND")
    m.ring:SetPoint("CENTER")
    m.disc = T.Circle(m, "onAccent", HINT - 3, "ARTWORK")
    m.disc:SetPoint("CENTER")
    Sendit.Widgets.Chevron(m, "accent", "down"):SetPoint("CENTER", 0, -1)
    m:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(L.jumpHint, T.Color("text"))
        local r, g, b = T.Color("textDim")
        GameTooltip:AddLine(L.jumpDrop:format(math.floor(self.drop + 0.5)), r, g, b)
        GameTooltip:Show()
    end)
    m:SetScript("OnLeave", function() GameTooltip:Hide() end)
    view:Add(m)
    return m
end

function Methods:ShowHints(hints, place)
    local n = 0
    for _, h in ipairs(hints or {}) do
        local x, y, here = place({ h[2], h[3], h[4] })
        if x and (here or self.all) then
            n = n + 1
            local m = self.hints[n] or HintMark(self.view)
            self.hints[n] = m
            m.mapX, m.mapY, m.drop = x, y, h[5]
            m:SetAlpha(here and 1 or DIM)
            m:Show()
            self.view:Place(m)
        end
    end
    for i = n + 1, #self.hints do self.hints[i]:Hide() end
end

-- the screen distance from a point (viewport pixels from its top left) to the dots shown, nil when none show
function Methods:Distance(cx, cy)
    if not self.layer:IsShown() then return nil end
    local view, best = self.view, nil
    for _, leg in ipairs(self.legs) do
        local x1, y1 = view.x + leg[1] * view.zoom, view.y + leg[2] * view.zoom
        local x2, y2 = view.x + leg[3] * view.zoom, view.y + leg[4] * view.zoom
        local vx, vy = x2 - x1, y2 - y1
        local t = ((cx - x1) * vx + (cy - y1) * vy) / math.max(1e-6, vx * vx + vy * vy)
        t = math.max(0, math.min(1, t))
        local d = math.sqrt((cx - x1 - t * vx) ^ 2 + (cy - y1 - t * vy) ^ 2)
        if not best or d < best then best = d end
    end
    return best
end

-- the dots' colour from now: { r, g, b }, or nil for the theme's accent
function Methods:SetColor(c)
    local was = self.color
    if c == was or (c and was and c[1] == was[1] and c[2] == was[2] and c[3] == was[3]) then return end
    self.color = c
    for _, dot in ipairs(self.dots) do
        if c then
            T.Own(dot.core)
            dot.core:SetVertexColor(c[1], c[2], c[3], 1)
        else
            T.Paint(dot.core, "accent", 1)
        end
    end
    if self.goal and self.goal.ring and not self.quiet then
        if c then T.Own(self.goal.ring); self.goal.ring:SetVertexColor(c[1], c[2], c[3], 1)
        else T.Paint(self.goal.ring, "accent") end
    end
end

function Methods:SetQuiet(on)
    on = on == true
    if self.quiet == on then return end
    self.quiet = on
    self.layer:SetAlpha(on and QUIET or 1)
    self:SetFlow(not on)
    local ring = self.goal and self.goal.ring
    if not ring then return end
    if on then T.Paint(ring, "textDim")
    elseif self.color then T.Own(ring); ring:SetVertexColor(self.color[1], self.color[2], self.color[3], 1)
    else T.Paint(ring, "accent") end
end

function Methods:SetFlow(on)
    on = on ~= false
    if self.flow == on then return end
    self.flow = on
    self.layer:SetScript("OnUpdate", on and self.tick or nil)
end

function Methods:Hide()
    self.legs = {}
    self.layer:Hide()
    self:ShowHints(nil)
    if self.goal then self.goal:Hide() end
end

local function Goal(view)
    local g = CreateFrame("Button", nil, view.viewport)
    g:SetSize(GOAL, GOAL)
    g:SetFrameLevel(view.viewport:GetFrameLevel() + 630)
    g.ring = T.Circle(g, "accent", GOAL, "ARTWORK")
    g.ring:SetPoint("CENTER")
    g.core = T.Circle(g, "text", GOAL - 8, "OVERLAY")
    g.core:SetPoint("CENTER")
    local pulse = g:CreateAnimationGroup()
    pulse:SetLooping("BOUNCE")
    local a = pulse:CreateAnimation("Alpha")
    a:SetFromAlpha(1)
    a:SetToAlpha(0.45)
    a:SetDuration(0.8)
    pulse:Play()
    g:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(self.line and self.line.quiet and L.goalSuggested or L.goal, T.Color("text"))
        local _, len = ns.Nav.Way(ns.Nav.Goal() and ns.Nav.Goal().id)
        local r, gr, b = T.Color("textDim")
        if len then GameTooltip:AddLine(L.goalLeft:format(math.floor(len + 0.5)), r, gr, b) end
        GameTooltip:AddLine(L.goalTip, r, gr, b, true)
        GameTooltip:Show()
    end)
    g:SetScript("OnLeave", function() GameTooltip:Hide() end)
    g:SetScript("OnClick", function() ns.Nav.Clear() end)
    g:Hide()
    view:Add(g)
    return g
end

function RouteLine.Create(view, opts)
    local line = { view = view, dots = {}, legs = {}, hints = {}, color = opts and opts.color, all = opts and opts.all }
    line.dims = line.all  -- its dots' alpha set by each stretch
    for name, fn in pairs(Methods) do line[name] = fn end
    line.layer = CreateFrame("Frame", nil, view.viewport)
    line.layer:SetAllPoints()
    line.layer:SetFrameLevel(view.viewport:GetFrameLevel() + 590)  -- above the rooms, under the marks
    line.layer:Hide()
    local wait = 0
    line.tick = function(_, elapsed)  -- the flow
        wait = wait + elapsed
        if wait < FRAME then return end
        wait = 0
        ns.Perf.Time("route flow", line.Layout, line)
    end
    line:SetFlow(true)
    if not (opts and opts.goal == false) then
        line.goal = Goal(view)
        line.goal.line = line
    end
    view:AddLayer(line)
    return line
end
