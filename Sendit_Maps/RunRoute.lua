--[[
  RunRoute: the run picked (TourBar) as the first part of the run panel - its bosses as cards (RunCard) on a rail in
  the legs' colours (the map's), the way to go read from top to bottom: the next boss (RunGoal.Next), the others still
  to do in the player's order (RunPlan), below a divider the ones killed or skipped.
  A boss still to do is dragged to its place in the order (the others open a gap where it lands, the list scrolls at
  its edges); a click takes it to the top. A boss's number and colour follow its place.
  Above the cards the runs to pick (RunChoices), below them the bosses to add to the player's own run (RunAdd).
  RunRoute.Create(list, onChange) -> part (list: the panel's W.ScrollArea; onChange(): its height changed)
  part:ShowFor(id);  part.match: the run panel's search (RunSearch) - only the runs whose name matches to pick;  part:Has() -> runs exist here;  part:Count() -> header count;  part:Place(y, width) -> height (lays
  out and shows);  part:Hide();  part:Paint() (after kills, skips, picks, a new order);  part:PaintDistance() (after
  the way changed);  part:BeginDrag(card) / part:EndDrag() / part:ToTop(card) (the cards' mouse)
]]
local _, ns = ...
local T, W = Sendit.Theme, Sendit.Widgets
local L = ns.L
local RunRoute = {}
ns.RunRoute = RunRoute

local HEIGHT, GAP = ns.RunCard.HEIGHT, ns.RunCard.GAP
local EDGE, SCROLL = 28, 360  -- pixels from the list's edge where a drag scrolls it; pixels a second

local function Yards(n) return ns.BossLook.Yards(n) end

local function Info(npc)
    local svc = Sendit.Service("dungeons")
    return svc and svc.Boss and svc.Boss(npc) or nil
end

-- a card's line about its leg: its number and yards; no way known there, none from where the player stands
local function Leg(e)
    if e.lost then return L.routeNoWay:format(e.k) end
    if e.off then return L.unreachable end
    return e.yards and L.routeLeg:format(e.k, Yards(e.yards)) or L.routeLegN:format(e.k)
end

local function State(id, npc, nextNpc)
    if ns.Kills.Killed(id, nil, npc) == true then return "done" end
    if ns.RunPlan.Skipped(id, npc) then return "skipped" end
    return npc == nextNpc and "next" or "open"
end

local Part = {}

function Part:Changed() self.onChange() end

function Part:ShowFor(id)
    if self.drag then self:EndDrag(true) end
    self.id = id
    for _, c in ipairs(self.cards) do c.y = nil; c:Hide() end
    self:Paint()
end

function Part:Has()
    return self.id ~= nil and not ns.Caves.Is(self.id) and #(ns.Tours.Of(self.id) or {}) > 0
end

function Part:Count()
    if #self.order == 0 then return "" end
    return ("%d / %d"):format(#self.order - self.ahead, #self.order)
end

-- the cards' order and states: the bosses still to do in the player's order (the next first), then the others
function Part:Paint()
    local id = self.id
    local t = id and self:Has() and ns.TourBar.Picked(id)
    self.order, self.ahead = {}, 0
    if not t then return end
    local plan = ns.TourBar.Plan(id, t)
    local nextNpc = ns.RunGoal.Next(id)
    local behind = {}
    for k, npc in ipairs(ns.RunPlan.Stops(id, t)) do
        local e = { npc = npc, k = k, state = State(id, npc, nextNpc), yards = plan[k].yards, lost = plan[k].lost,
            color = { ns.TourBar.Color(k) }, off = ns.Reachable.Off(id, npc) }
        if e.state == "next" then table.insert(self.order, 1, e)
        elseif e.state == "open" then self.order[#self.order + 1] = e
        else behind[#behind + 1] = e end
    end
    self.ahead = #self.order
    for _, e in ipairs(behind) do self.order[#self.order + 1] = e end
    for i, e in ipairs(self.order) do
        local c = self.byNpc[e.npc]
        if not c then
            c = ns.RunCard.Create(self)
            self.byNpc[e.npc] = c
            self.cards[#self.cards + 1] = c
        end
        c.id, c.npc, c.entry = id, e.npc, e
        local info = Info(e.npc)
        c.name:SetText(info and info.name or ("#" .. e.npc))
        c:Face(info)
        c:Look(e.state, e.color, e.k)
        c.kicker:SetText(L.routeNext)
        c.sub:SetText(e.state == "done" and L.route_done or e.state == "skipped" and L.route_skipped or Leg(e))
        local onward = i < self.ahead and self.order[i + 1].color or nil
        c:Rails(i > 1 and i <= self.ahead and e.color or nil, onward)
    end
    self:PaintDistance()
end

-- the yards left to the next boss while it is the goal, else its leg's
function Part:PaintDistance()
    local e = self.order[1]
    if not (e and e.state == "next") then return end
    local c = self.byNpc[e.npc]
    local g, left = ns.Nav.Goal(), nil
    if g and g.id == self.id and g.npc == e.npc then left = select(2, ns.Nav.Way(self.id)) end
    c.dist:SetText(left and Yards(left) or e.yards and Yards(e.yards) or "")
    T.Paint(c.dist, left and "text" or "textMuted")
    c.sub:SetText(left and L.routeGoal:format(e.k) or Leg(e))
end

-- the bosses still to do; while dragging the dragged one at its drop place
function Part:AheadOrder()
    local d, out = self.drag, {}
    for i = 1, self.ahead do
        local npc = self.order[i].npc
        if not (d and npc == d.card.npc) then out[#out + 1] = npc end
    end
    if d then table.insert(out, math.min(d.at, #out + 1), d.card.npc) end
    return out
end

-- a new order of the bosses still to do; the run's goal follows it, over a goal of the player's own
function Part:Reorder(ahead)
    local t = ns.TourBar.Picked(self.id)
    if not t then return end
    local g = ns.Nav.Goal()
    if g and g.id == self.id and g.npc ~= ahead[1] then ns.Nav.Clear() end
    ns.RunPlan.Move(self.id, t, ahead)
end

function Part:ToTop(card)
    local ahead = { card.npc }
    for i = 1, self.ahead do
        if self.order[i].npc ~= card.npc then ahead[#ahead + 1] = self.order[i].npc end
    end
    self:Reorder(ahead)
end

-- the cursor's height in the list's content, pixels from its top
local function CursorY(content)
    local _, y = GetCursorPosition()
    return (content:GetTop() or 0) - y / content:GetEffectiveScale()
end

function Part:BeginDrag(card)
    local at = 1
    for i = 1, self.ahead do if self.order[i].npc == card.npc then at = i end end
    self.drag = { card = card, grab = CursorY(self.content) - (card.y or 0), at = at }
    card:Lift(true)
    for _, c in ipairs(self.cards) do c:Rails(nil, nil) end
    self.driver:Show()
end

-- each frame of a drag: the card under the cursor, kept among the cards still to do; the gap where it lands; the
-- list scrolled at its edges
function Part:Follow(elapsed)
    local d = self.drag
    local card, h = d.card, d.card:GetHeight()
    local cy = CursorY(self.content)
    local y = math.max(self.aheadTop, math.min(self.aheadBottom - h, cy - d.grab))
    card:ClearAllPoints()
    card:SetPoint("TOPLEFT", 0, -y)
    local mid, acc, at = y + h / 2, self.aheadTop, 1
    for i = 1, self.ahead do
        local e = self.order[i]
        if e.npc ~= card.npc then
            local eh = HEIGHT[e.state]
            if acc + eh / 2 < mid then at = at + 1 end
            acc = acc + eh + GAP
        end
    end
    if at ~= d.at then
        d.at = at
        self:Changed()
    end
    local list = self.list
    local inList = cy - list.offset
    local step = inList < EDGE and -1 or inList > list:GetHeight() - EDGE and 1 or 0
    if step ~= 0 then list:SetVerticalScroll(list.offset + step * SCROLL * elapsed) end
end

-- the drag ends: the order with the card at its drop place (cancel: as it was)
function Part:EndDrag(cancel)
    local d = self.drag
    if not d then return end
    local ahead = self:AheadOrder()
    self.drag = nil
    self.driver:Hide()
    d.card:Lift(false)
    d.card.y = nil  -- placed afresh, no slide from where it was dragged
    if not cancel then self:Reorder(ahead) end
    self:Paint()
    self:Changed()
end

function Part:Hide()
    if self.drag then self:EndDrag(true) end
    for _, c in ipairs(self.cards) do c:Hide(); c.y = nil end
    self:HideChoices()
    self:HideAdd()
    self.finished:Hide()
    self.divider:Hide()
    self.dividerText:Hide()
end

-- the cards: the ones still to do (a gap where a dragged one lands), a divider, the ones behind -> y below them
function Part:PlaceCards(y, width)
    local d, seen = self.drag, {}
    self.aheadTop = y
    for _, npc in ipairs(self:AheadOrder()) do
        local c = self.byNpc[npc]
        seen[c] = true
        if not (d and c == d.card) then c:MoveTo(y, width) end  -- the dragged card follows the cursor (Follow)
        y = y + c:GetHeight() + GAP
    end
    self.aheadBottom = y - GAP
    local behind = #self.order - self.ahead
    self.finished:SetShown(self.ahead == 0 and behind > 0)
    if self.finished:IsShown() then
        self.finished:SetPoint("TOPLEFT", 4, -y)
        y = y + 22
    end
    self.divider:SetShown(behind > 0)
    self.dividerText:SetShown(behind > 0)
    if behind > 0 then
        self.divider:SetPoint("TOPLEFT", 0, -(y + 8))
        self.divider:SetWidth(width)
        self.dividerText:SetText(L.routeBehind:format(behind))
        self.dividerText:SetPoint("TOPLEFT", 0, -(y + 14))
        y = y + 30
        for i = self.ahead + 1, #self.order do
            local c = self.byNpc[self.order[i].npc]
            seen[c] = true
            c:MoveTo(y, width)
            y = y + c:GetHeight() + GAP
        end
    end
    for _, c in ipairs(self.cards) do if not seen[c] then c:Hide(); c.y = nil end end
    return y
end

function Part:Place(y, width)
    local top = y
    y = self:PlaceChoices(y, width)
    y = self:PlaceCards(y, width)
    y = self:PlaceAdd(y, width)
    return y - top + 6
end

function RunRoute.Create(list, onChange)
    local content = list.content
    local part = { list = list, content = content, cards = {}, byNpc = {}, order = {}, ahead = 0, onChange = onChange }
    for name, fn in pairs(Part) do part[name] = fn end
    ns.RunChoices.Attach(part)
    ns.RunAdd.Attach(part)
    part.finished = T.Text(content, "label", "success")
    part.divider = T.Fill(content, "border", "ARTWORK")
    part.divider:SetHeight(1)
    part.dividerText = T.Text(content, "caption", "textMuted")
    part.driver = CreateFrame("Frame", nil, content)
    part.driver:Hide()
    part.driver:SetScript("OnUpdate", function(_, elapsed) if part.drag then part:Follow(elapsed) end end)
    function part:Texts()
        self:ChoiceTexts()
        ns.RunAdd.Texts(self)
        self.finished:SetText(L.routeFinished)
    end
    part:Texts()
    part:Hide()
    return part
end
