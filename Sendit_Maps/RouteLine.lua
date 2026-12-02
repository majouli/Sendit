--[[
  RouteLine: the way to the goal on a map view - dots that flow towards the goal at a fixed spacing on
  screen (any zoom), and the goal: a pulsing ring (click: the way is dropped, ns.Nav.Clear).
  RouteLine.Create(view) -> line;  line:Show(way, place) / line:Hide()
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

local Methods = {}

function Methods:Layout()
    local view, legs = self.view, self.legs
    local w, h = view:Size()
    local shift = (GetTime() * FLOW) % GAP
    local used = 0
    for _, leg in ipairs(legs) do
        local x1, y1 = view.x + leg[1] * view.zoom, view.y + leg[2] * view.zoom
        local x2, y2 = view.x + leg[3] * view.zoom, view.y + leg[4] * view.zoom
        local len = math.sqrt((x2 - x1) ^ 2 + (y2 - y1) ^ 2)
        local at = (leg.start * view.zoom + GAP - shift) % GAP  -- spacing runs on across the stretches
        while at < len and used < MAX_DOTS do
            local k = at / len
            local x, y = x1 + (x2 - x1) * k, y1 + (y2 - y1) * k
            if x > -DOT and y > -DOT and x < w + DOT and y < h + DOT then
                used = used + 1
                local dot = self.dots[used]
                if not dot then  -- a dark rim: the dots stay visible on the warm floor of the level shown
                    dot = T.Circle(self.layer, "onAccent", DOT + 2, "ARTWORK")
                    local core = T.Circle(self.layer, "accent", DOT, "OVERLAY")
                    core:SetPoint("CENTER", dot)
                    dot.core = core
                    self.dots[used] = dot
                end
                dot:ClearAllPoints()
                dot:SetPoint("CENTER", view.viewport, "TOPLEFT", x, -y)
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
        if ax and bx and (ah or bh) then
            legs[#legs + 1] = { ax, ay, bx, by, start = run }
            run = run + math.sqrt((bx - ax) ^ 2 + (by - ay) ^ 2)
        end
    end
    self.legs = legs
    local last = way and way[#way]
    local gx, gy, here
    if last then gx, gy, here = place(last) end
    if not here then gx, gy = nil, nil end
    self.goal.mapX, self.goal.mapY = gx, gy
    self.goal:SetShown(gx ~= nil)
    if gx then self.view:Place(self.goal) end
    self.layer:SetShown(#legs > 0)
    self:Layout()
end

function Methods:Hide()
    self.legs = {}
    self.layer:Hide()
    self.goal:Hide()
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
        GameTooltip:SetText(L.goal, T.Color("text"))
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

function RouteLine.Create(view)
    local line = { view = view, dots = {}, legs = {} }
    for name, fn in pairs(Methods) do line[name] = fn end
    line.layer = CreateFrame("Frame", nil, view.viewport)
    line.layer:SetAllPoints()
    line.layer:SetFrameLevel(view.viewport:GetFrameLevel() + 590)  -- above the rooms, under the marks
    line.layer:Hide()
    local wait = 0
    line.layer:SetScript("OnUpdate", function(_, elapsed)  -- the flow
        wait = wait + elapsed
        if wait < FRAME then return end
        wait = 0
        line:Layout()
    end)
    line.goal = Goal(view)
    view:AddLayer(line)
    return line
end
