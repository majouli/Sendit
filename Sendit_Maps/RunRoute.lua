--[[
  RunRoute: the run picked (TourBar) as the first part of the run panel - its bosses as cards (RunCard) on a rail in
  the legs' colours (the map's), the way to go read from top to bottom: the next boss (RunGoal.Next), the others still
  to do in the player's order (RunPlan), below a divider the ones killed or skipped.
  A boss still to do is dragged to its place in the order (the others open a gap where it lands, the list scrolls at
  its edges); a click takes it to the top. A boss's number and colour follow its place.
  No run picked: the runs to pick from, grouped under their wing; one picked: it on top with its wing over its name
  (a click unfolds the others), "reset" while the order is
  the player's, "save as a run" while the order is the player's or a boss is skipped: a name typed in place, the run
  saved (OwnTours: the order, the skipped left out) and picked; a saved run's row has a delete button.
  RunRoute.Create(list, onChange) -> part (list: the panel's W.ScrollArea; onChange(): its height changed)
  part:ShowFor(id);  part:Has() -> runs exist here;  part:Count() -> header count;  part:Place(y, width) -> height (lays
  out and shows);  part:Hide();  part:Paint() (after kills, skips, picks, a new order);  part:PaintDistance() (after
  the way changed);  part:BeginDrag(card) / part:EndDrag() / part:ToTop(card) (the cards' mouse)
]]
local _, ns = ...
local T, W = Sendit.Theme, Sendit.Widgets
local L = ns.L
local RunRoute = {}
ns.RunRoute = RunRoute

local HEIGHT, GAP = ns.RunCard.HEIGHT, ns.RunCard.GAP
local CHOICE, PICKED, WING, SWATCH_X = 26, 36, 18, 10  -- a run's row, the picked one with its wing, a wing heading
local EDGE, SCROLL = 28, 360  -- pixels from the list's edge where a drag scrolls it; pixels a second

local function Yards(n) return L.tourYards:format(math.floor(n + 0.5)) end

local function Info(npc)
    local svc = Sendit.Service("dungeons")
    return svc and svc.Boss and svc.Boss(npc) or nil
end

-- a card's line about its leg: its number and yards; no way known there
local function Leg(e)
    if e.lost then return L.routeNoWay:format(e.k) end
    return e.yards and L.routeLeg:format(e.k, Yards(e.yards)) or L.routeLegN:format(e.k)
end

local function State(id, npc, nextNpc)
    if ns.Kills.Killed(id, nil, npc) == true then return "done" end
    if ns.RunPlan.Skipped(id, npc) then return "skipped" end
    return npc == nextNpc and "next" or "open"
end

-- a run to pick: its colours, its name, its yards
local function Choice(part)
    local r = CreateFrame("Button", nil, part.content)
    r:SetHeight(CHOICE)
    r.bg = T.Fill(r, "panelAlt", "BACKGROUND")
    r.bg:SetAllPoints()
    T.Fill(r, "hover", "HIGHLIGHT"):SetAllPoints()
    r.swatches = {}
    r.text = T.Text(r, "label", "text")
    r.text:SetWordWrap(false)
    r.wing = T.Text(r, "caption", "accent")  -- the picked run's wing, over its name
    r.wing:SetWordWrap(false)
    r.yards = T.Text(r, "caption", "textDim")
    r.yards:SetPoint("RIGHT", -24, 0)
    r.chevron = W.Chevron(r, "textDim", "down")
    r.chevron:SetPoint("RIGHT", -10, 0)
    r.delete = W.Close(r, function()  -- a run the player saved: gone (picked, none is)
        local id, t = part.id, r.tour
        ns.OwnTours.Delete(id, t.name)
        if ns.module.db.tour and ns.module.db.tour[id] == ns.TourBar.Key(t) then ns.TourBar.Pick(id, t)
        else ns.TourBar.Refresh(id) end
    end)
    r.delete:SetSize(22, 22)
    r.delete:SetPoint("RIGHT", -2, 0)
    r:SetScript("OnEnter", function(self)
        local t = self.tour
        if not t then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(ns.TourBar.Name(part.id, t), T.Color("text"))
        local cr, cg, cb = T.Color("textDim")
        GameTooltip:AddLine(L.tourTip:format(#t.stops, math.floor((t.yards or 0) + 0.5)), cr, cg, cb, true)
        GameTooltip:Show()
    end)
    r:SetScript("OnLeave", function() GameTooltip:Hide() end)
    r:SetScript("OnClick", function(self)
        if self.fold then
            part.unfolded = not part.unfolded
            return part:Changed()
        end
        part.unfolded = false
        ns.TourBar.Pick(part.id, self.tour or ns.TourBar.Picked(part.id))  -- "none": the one picked again
    end)
    return r
end

local Part = {}

-- the run picked in the player's order, the skipped bosses left out, saved under the name typed and picked
local function SaveAs(part)
    local id = part.id
    local t = ns.TourBar.Picked(id)
    if not t then return end
    local stops = {}
    for _, npc in ipairs(ns.RunPlan.Stops(id, t)) do
        if not ns.RunPlan.Skipped(id, npc) then stops[#stops + 1] = npc end
    end
    local name = ns.OwnTours.Save(id, part.name:GetText(), t.wing, stops)
    if not name then return end
    part.naming = false
    part.name:ClearFocus()
    ns.RunPlan.Reset(id)
    for _, own in ipairs(ns.Tours.Of(id) or {}) do
        if own.name == name then
            if ns.TourBar.Key(own) == ns.TourBar.Key(t) then ns.TourBar.Refresh(id) else ns.TourBar.Pick(id, own) end
            return
        end
    end
end

function Part:Changed() self.onChange() end

function Part:ShowFor(id)
    if id ~= self.id then self.unfolded = false end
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
            color = { ns.TourBar.Color(k) } }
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
        c.tip = t.key == "sendit" and ns.Guide.Tip(t.wing, e.npc) or nil
        e.tip = c.tip
        c.sub:SetText(e.state == "done" and L.route_done or e.state == "skipped" and L.route_skipped or e.tip or Leg(e))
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
    c.sub:SetText(e.tip or (left and L.routeGoal:format(e.k)) or Leg(e))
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
    for _, r in ipairs(self.choices) do r:Hide() end
    for _, h in ipairs(self.wingHeads) do h:Hide() end
    self.hint:Hide()
    self.finished:Hide()
    self.divider:Hide()
    self.dividerText:Hide()
    self.reset:Hide()
    self.save:Hide()
    self.name:Hide()
    self.nameOk:Hide()
    self.naming = false
    self.guide:Hide()
end

-- the Sendit Route's needs (each item green in the bags, red not) and its note | nil
local function GuideText(wing)
    local g = ns.GuideRoutes[wing]
    if not g then return nil end
    local parts, api = {}, C_Item or {}
    for _, item in ipairs(g.needs or {}) do
        local name = api.GetItemNameByID and api.GetItemNameByID(item) or ("#" .. item)
        local r, gr, b = T.Color(ns.Doors.Have(item) and "success" or "danger")
        parts[#parts + 1] = ("|cff%02x%02x%02x%s|r"):format(math.floor(r * 255 + 0.5), math.floor(gr * 255 + 0.5), math.floor(b * 255 + 0.5), name)
    end
    local needs = #parts > 0 and L.guideNeeds:format(table.concat(parts, ", ")) or nil
    local note = ns.Guide.Note(wing)
    if needs and note then return needs .. "\n" .. note end
    return needs or note
end

-- the runs to pick: none picked - all with a hint; one picked - it, the others when unfolded -> y below them
function Part:PlaceChoices(y, width)
    local id = self.id
    local picked = ns.TourBar.Picked(id)
    local rows = {}
    self.hint:SetShown(not picked)
    if not picked then
        self.hint:SetPoint("TOPLEFT", 4, -y)
        self.hint:SetWidth(width - 8)
        y = y + self.hint:GetStringHeight() + 8
        for _, t in ipairs(ns.Tours.Of(id) or {}) do rows[#rows + 1] = { tour = t } end
    else
        rows[1] = { tour = picked, fold = true }
        if self.unfolded then
            for _, t in ipairs(ns.Tours.Of(id) or {}) do if t ~= picked then rows[#rows + 1] = { tour = t } end end
            rows[#rows + 1] = {}  -- none
        end
    end
    -- the runs to pick grouped by wing: a heading where the wing changes
    local wingOf, heads = {}, 0
    for _, row in ipairs(rows) do wingOf[row] = row.tour and ns.TourBar.Wing(id, row.tour) or nil end
    local lastWing
    for i, row in ipairs(rows) do
        local wing = wingOf[row]
        if wing and not row.fold and wing ~= lastWing then
            heads = heads + 1
            local h = self.wingHeads[heads] or T.Text(self.content, "caption", "accent")
            self.wingHeads[heads] = h
            h:SetText(wing:upper())
            h:ClearAllPoints()
            h:SetPoint("TOPLEFT", 4, -(y + 4))
            h:SetPoint("RIGHT", self.content, "LEFT", width - 4, 0)
            h:SetJustifyH("LEFT")
            h:SetWordWrap(false)
            h:Show()
            y = y + WING
        end
        if not row.fold then lastWing = wing end
        local r = self.choices[i] or Choice(self)
        self.choices[i] = r
        r.tour, r.fold = row.tour, row.fold
        local strip = ns.TourBar.Strip(r, r.swatches, row.tour and #row.tour.stops or 0, SWATCH_X)
        local two = row.fold and wing ~= nil  -- the picked run: its wing over its name
        local left = SWATCH_X + strip + (strip > 0 and 8 or 0)
        r.wing:SetShown(two)
        r.wing:ClearAllPoints()
        r.text:ClearAllPoints()
        if two then
            r.wing:SetText(wing)
            r.wing:SetPoint("TOPLEFT", left, -5)
            r.wing:SetPoint("RIGHT", r.yards, "LEFT", -6, 0)
            r.wing:SetJustifyH("LEFT")
            r.text:SetPoint("BOTTOMLEFT", left, 5)
        else
            r.text:SetPoint("LEFT", left, 0)
        end
        r.text:SetPoint("RIGHT", r.yards, "LEFT", -6, 0)
        r.text:SetJustifyH("LEFT")
        r.text:SetText(row.tour and ns.TourBar.Short(row.tour) or L.tourNone)
        T.Paint(r.text, row.fold and "accent" or "text")
        r.yards:SetText(row.tour and (#row.tour.stops .. " · " .. Yards(row.tour.yards)) or "")
        r.chevron:SetShown(row.fold == true)
        local own = row.tour ~= nil and row.tour.name ~= nil and not row.fold
        r.delete:SetShown(own)
        r.yards:SetPoint("RIGHT", own and -28 or -24, 0)
        r.chevron:Point(self.unfolded and "up" or "down")
        T.Paint(r.bg, row.fold and "panelAlt" or "bg")
        local h = two and PICKED or CHOICE
        r:SetHeight(h)
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", 0, -y)
        r:SetWidth(width)
        r:Show()
        y = y + h + 2
    end
    for i = heads + 1, #self.wingHeads do self.wingHeads[i]:Hide() end
    for i = #rows + 1, #self.choices do self.choices[i]:Hide() end
    local moved = picked ~= nil and ns.RunPlan.Moved(id, picked)
    local skipped = false
    for _, npc in ipairs(picked and picked.stops or {}) do skipped = skipped or ns.RunPlan.Skipped(id, npc) == true end
    if not (moved or skipped) then self.naming = false end
    self.reset:SetShown(moved)
    self.save:SetShown((moved or skipped) and not self.naming)
    if moved then
        self.reset:ClearAllPoints()
        self.reset:SetPoint("TOPRIGHT", self.content, "TOPLEFT", width, -y - 2)
    end
    if self.save:IsShown() then
        self.save:ClearAllPoints()
        self.save:SetPoint("TOPLEFT", 4, -y - 2)
    end
    if moved or self.save:IsShown() then y = y + 18 end
    self.name:SetShown(self.naming == true)
    self.nameOk:SetShown(self.naming == true)
    if self.naming then
        self.nameOk:ClearAllPoints()
        self.nameOk:SetPoint("TOPRIGHT", self.content, "TOPLEFT", width, -y - 2)
        self.name:ClearAllPoints()
        self.name:SetPoint("TOPLEFT", 0, -y - 2)
        self.name:SetPoint("RIGHT", self.nameOk, "LEFT", -6, 0)
        y = y + 34
    end
    local text = picked and picked.key == "sendit" and GuideText(picked.wing) or nil
    self.guide:SetShown(text ~= nil)
    if text then
        self.guide:SetText(text)
        self.guide:ClearAllPoints()
        self.guide:SetPoint("TOPLEFT", 4, -y - 2)
        self.guide:SetWidth(width - 8)
        y = y + self.guide:GetStringHeight() + 6
    end
    return y + 8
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
    return y - top + 6
end

function RunRoute.Create(list, onChange)
    local content = list.content
    local part = { list = list, content = content, cards = {}, byNpc = {}, choices = {}, wingHeads = {}, order = {}, ahead = 0,
        onChange = onChange }
    for name, fn in pairs(Part) do part[name] = fn end
    part.hint = T.Text(content, "note", "textMuted")
    part.hint:SetWordWrap(true)
    part.hint:SetJustifyH("LEFT")
    part.finished = T.Text(content, "label", "success")
    part.divider = T.Fill(content, "border", "ARTWORK")
    part.divider:SetHeight(1)
    part.dividerText = T.Text(content, "caption", "textMuted")
    part.reset = CreateFrame("Button", nil, content)
    part.reset:SetSize(160, 16)
    part.reset.text = T.Text(part.reset, "caption", "accent")
    part.reset.text:SetPoint("RIGHT")
    part.reset:SetScript("OnEnter", function(self) T.Paint(self.text, "text") end)
    part.reset:SetScript("OnLeave", function(self) T.Paint(self.text, "accent") end)
    part.reset:SetScript("OnClick", function() ns.RunPlan.Reset(part.id) end)
    part.save = CreateFrame("Button", nil, content)  -- the order as a run of the player's own
    part.save:SetSize(160, 16)
    part.save.text = T.Text(part.save, "caption", "accent")
    part.save.text:SetPoint("LEFT")
    part.save:SetScript("OnEnter", function(self) T.Paint(self.text, "text") end)
    part.save:SetScript("OnLeave", function(self) T.Paint(self.text, "accent") end)
    part.save:SetScript("OnClick", function()
        local t = ns.TourBar.Picked(part.id)
        part.naming = true
        part.name:SetText(t and t.name or ns.OwnTours.Next(part.id))
        part:Changed()
        part.name:SetFocus()
        part.name:HighlightText()
    end)
    part.name = W.Search(content, "", function() end)
    part.name:SetMaxLetters(ns.OwnTours.MAX_NAME)
    part.name:SetScript("OnEnterPressed", function() SaveAs(part) end)
    part.name:SetScript("OnEscapePressed", function(self)
        self:ClearFocus()
        part.naming = false
        part:Changed()
    end)
    part.nameOk = W.Button(content, function() return L.tourSaveOk end, function() SaveAs(part) end, "primary")
    part.guide = T.Text(content, "note", "textDim")  -- the Sendit Route's needs and note
    part.guide:SetWordWrap(true)
    part.guide:SetJustifyH("LEFT")
    part.driver = CreateFrame("Frame", nil, content)
    part.driver:Hide()
    part.driver:SetScript("OnUpdate", function(_, elapsed) if part.drag then part:Follow(elapsed) end end)
    function part:Texts()
        self.hint:SetText(L.routePick)
        self.finished:SetText(L.routeFinished)
        self.reset.text:SetText(L.routeReset)
        self.save.text:SetText(L.tourSave)
    end
    part:Texts()
    part:Hide()
    return part
end
