--[[
  RunChoices: the run to pick at the top of the run panel's route part (RunRoute): one row - the run picked with its
  wing over its name (none: "no route"); a click opens a menu of the runs grouped under their wing, the player's own
  under their heading, "new route" (an empty run of the player's own under a free name, picked at once, its name box
  in place to rename it; RunAdd fills it), "no route" last; the player's own run picked: a delete button on the row. "reset" while the
  order is the player's, "save as a run" (pulsing PULSES times when it comes up) while the order is the player's or a
  boss is skipped: a name typed in place, the run saved (OwnTours: the order, the skipped left out) and picked. A
  run saved or named says so on the row for SAVED seconds.
  RunChoices.Attach(part) its widgets on the part;  part:PlaceChoices(y, width) -> y below them;  part:HideChoices();  part:ChoiceTexts()
]]
local _, ns = ...
local T, W = Sendit.Theme, Sendit.Widgets
local L = ns.L
local RunChoices = {}
ns.RunChoices = RunChoices

local ROW = 44     -- the one row: the run picked (or none) with its wing over its name
local SAVED = 2    -- seconds the row says a run was saved
local PULSES = 3  -- "save as a run" pulses this often when it comes up
local ICON_X, TEXT_X, RIGHT = 12, 40, 30    -- the kind's picture, the name, the stats' right edge (the chevron beside)
-- a run's kind: its picture (a glyph, or the suite's icon for the Sendit Route)
local KIND = { all = "skull", ["end"] = "damage" }
local GUIDE = { full = "skull", fast = "damage", common = "group" }
local function Yards(n) return ns.BossLook.Yards(n) end
local Part = {}

-- the menu of the runs: grouped under their wing, the player's own under their own heading, "new route", "no route"
-- last while one is picked -> options, the picked one's value
local function Options(part)
    local id, picked = part.id, ns.TourBar.Picked(part.id)
    local options, current, lastHead = {}, nil, nil
    for i, t in ipairs(ns.Tours.Of(id) or {}) do
        if not part.match or part.match(ns.TourBar.Name(id, t)) then
            local head = t.name and L.tourMine or ns.TourBar.Wing(id, t)
            if head and head ~= lastHead then options[#options + 1] = { "head" .. i, head:upper(), heading = true } end
            lastHead = head
            options[#options + 1] = { i, ns.TourBar.Short(t),
                detail = Yards(t.yards) .. "  " .. L.tourBossCount:format(#t.stops) }
            if t == picked then current = i end
        end
    end
    options[#options + 1] = { -1, "+ " .. L.tourNew, action = true }
    if picked then options[#options + 1] = { 0, L.tourNone } end
    return options, current
end

local function Open(part, row)
    local options, current = Options(part)
    W.ShowMenu(row, options, current, function(i)
        local tours = ns.Tours.Of(part.id) or {}
        if i == 0 then ns.TourBar.Pick(part.id, ns.TourBar.Picked(part.id))  -- the one picked again: none
        elseif i == -1 then part:NewRoute()
        elseif tours[i] then ns.TourBar.Pick(part.id, tours[i]) end
    end)
end

-- the one row: the kind's picture, the wing over the name, the yards over the bosses, a chevron; a click opens the menu
local function Row(part)
    local r = CreateFrame("Button", nil, part.content)
    r:SetHeight(ROW)
    r.bg = T.Fill(r, "panelAlt", "BACKGROUND")
    r.bg:SetAllPoints()
    T.Fill(r, "hover", "HIGHLIGHT"):SetAllPoints()
    r.edges = T.Border(r, "border")
    r.icon = r:CreateTexture(nil, "ARTWORK")
    r.icon:SetSize(18, 18)
    r.icon:SetPoint("LEFT", ICON_X, 0)
    r.text = T.Text(r, "label", "text")
    r.text:SetWordWrap(false)
    r.text:SetJustifyH("LEFT")
    r.wing = T.Text(r, "caption", "accent")
    r.wing:SetWordWrap(false)
    r.wing:SetJustifyH("LEFT")
    r.yards = T.Text(r, "label", "textDim")
    r.count = T.Text(r, "caption", "textMuted")
    r.chevron = W.Chevron(r, "textDim", "down")
    r.chevron:SetPoint("RIGHT", -10, 0)
    r.delete = W.Close(r, function()  -- the picked run is the player's own: gone, none picked
        local id, t = part.id, ns.TourBar.Picked(part.id)
        if not (t and t.name) then return end
        ns.OwnTours.Delete(id, t.name)
        ns.TourBar.Pick(id, t)
    end)
    r.delete:SetSize(20, 20)
    r:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        local t = ns.TourBar.Picked(part.id)
        if t then
            GameTooltip:SetText(ns.TourBar.Name(part.id, t), T.Color("text"))
            local cr, cg, cb = T.Color("textDim")
            GameTooltip:AddLine(L.tourTip:format(#t.stops, math.floor((t.yards or 0) + 0.5)), cr, cg, cb, true)
            if t.guide then GameTooltip:AddLine(L.guideTip:format(t.guide.runs, t.guide.of), cr, cg, cb, true) end
        else
            GameTooltip:SetText(L.routePick, T.Color("text"))
        end
        GameTooltip:Show()
    end)
    r:SetScript("OnLeave", function() GameTooltip:Hide() end)
    r:SetScript("OnClick", function(self) Open(part, self) end)
    return r
end

-- the player's own run of that name picked (its key follows its name)
local function PickOwn(id, name, was)
    for _, own in ipairs(ns.Tours.Of(id) or {}) do
        if own.name == name then
            if was and ns.TourBar.Key(own) == ns.TourBar.Key(was) then ns.TourBar.Refresh(id) else ns.TourBar.Pick(id, own) end
            return
        end
    end
end

-- the row says "saved" for a moment
local function Saved(part)
    part.savedAt = GetTime()
    C_Timer.After(SAVED, function() part:Changed() end)
    part:Changed()
end

-- the name typed: a new route renamed (a name another run has keeps the box open), else the run picked in the
-- player's order, the skipped bosses left out, saved under it; picked
local function SaveAs(part)
    local id = part.id
    if part.naming == "new" then
        local was = ns.TourBar.Picked(id)
        local name = ns.OwnTours.Rename(id, part.made, part.name:GetText())
        if not name then return end
        part.naming = false
        part.name:ClearFocus()
        PickOwn(id, name, name == part.made and was or nil)
        return Saved(part)
    end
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
    PickOwn(id, name, t)
    Saved(part)
end

-- the run picked (or none) in one row, the others in its menu -> y below it
function Part:PlaceChoices(y, width)
    local id = self.id
    local picked = ns.TourBar.Picked(id)
    local r, t = self.row, picked
    local wing = t and ns.TourBar.Wing(id, t)
    if t then
        r.icon:Show()
        Sendit.Glyphs.Set(r.icon, t.name and "upgrade" or t.guide and GUIDE[t.guide.kind] or KIND[t.key] or "skull", "accent")
    else
        r.icon:Hide()
    end
    local own = t ~= nil and t.name ~= nil
    local right = own and -(RIGHT + 22) or -RIGHT
    r.delete:ClearAllPoints()
    r.delete:SetPoint("RIGHT", -RIGHT + 4, 0)
    r.delete:SetShown(own)
    r.yards:ClearAllPoints()
    r.count:ClearAllPoints()
    r.wing:ClearAllPoints()
    r.text:ClearAllPoints()
    r.yards:SetPoint("TOPRIGHT", right, -9)
    r.count:SetPoint("TOPRIGHT", r.yards, "BOTTOMRIGHT", 0, -2)
    r.wing:SetShown(wing ~= nil)
    if wing then
        r.wing:SetText(wing)
        r.wing:SetPoint("TOPLEFT", TEXT_X, -8)
        r.wing:SetPoint("RIGHT", r.yards, "LEFT", -8, 0)
        r.text:SetPoint("TOPLEFT", r.wing, "BOTTOMLEFT", 0, -3)
    else
        r.text:SetPoint("LEFT", t and TEXT_X or ICON_X, 0)
    end
    r.text:SetPoint("RIGHT", r.yards, "LEFT", -8, 0)
    r.text:SetText(t and ns.TourBar.Short(t) or L.tourNone)
    T.Paint(r.text, t and "accent" or "textDim")
    r.yards:SetText(t and Yards(t.yards) or "")
    local saved = self.savedAt and GetTime() - self.savedAt < SAVED
    r.count:SetText(saved and L.tourSaved or t and L.tourBossCount:format(#t.stops) or "")
    T.Paint(r.count, saved and "success" or "textMuted")
    for _, e in ipairs(r.edges) do T.Paint(e, t and "accent" or "border", t and 0.6 or nil) end
    r:ClearAllPoints()
    r:SetPoint("TOPLEFT", 0, -y)
    r:SetWidth(width)
    r:Show()
    y = y + ROW + 6
    local moved = picked ~= nil and ns.RunPlan.Moved(id, picked)
    local skipped = false
    for _, npc in ipairs(picked and picked.stops or {}) do skipped = skipped or ns.RunPlan.Skipped(id, npc) == true end
    if not (moved or skipped) and self.naming ~= "new" then self.naming = false end
    self.reset:SetShown(moved)
    local wasSave = self.save:IsShown()
    self.save:SetShown((moved or skipped) and not self.naming)
    if self.save:IsShown() and not wasSave then self.save:Pulse() end  -- just changed: it calls for a moment
    if moved then
        self.reset:ClearAllPoints()
        self.reset:SetPoint("TOPRIGHT", self.content, "TOPLEFT", width, -y - 2)
    end
    if self.save:IsShown() then
        self.save:ClearAllPoints()
        self.save:SetPoint("TOPLEFT", 4, -y - 2)
    end
    if moved or self.save:IsShown() then y = y + 18 end
    self.name:SetShown(self.naming and true or false)
    self.nameOk:SetShown(self.naming and true or false)
    if self.naming then
        self.nameOk:ClearAllPoints()
        self.nameOk:SetPoint("TOPRIGHT", self.content, "TOPLEFT", width, -y - 2)
        self.name:ClearAllPoints()
        self.name:SetPoint("TOPLEFT", 0, -y - 2)
        self.name:SetPoint("RIGHT", self.nameOk, "LEFT", -6, 0)
        y = y + 34
    end
    return y + 8
end

function Part:ChoiceTexts()
    self.reset.text:SetText(L.routeReset)
    self.save.text:SetText(L.tourSave)
end

-- a new route: saved empty under a free name and picked at once, its name box in place to rename it
function Part:NewRoute()
    local id = self.id
    self.made = ns.OwnTours.Save(id, ns.OwnTours.Next(id), nil, {})
    if not self.made then return end
    PickOwn(id, self.made)
    self:StartNaming("new")
end

-- the name box in place: true = the order changed (an own run keeps its name), "new" = the new route's name
function Part:StartNaming(how)
    local t = how ~= "new" and ns.TourBar.Picked(self.id)
    self.naming = how
    self.name:SetText(how == "new" and self.made or t and t.name or ns.OwnTours.Next(self.id))
    self:Changed()
    self.name:SetFocus()
    self.name:HighlightText()
end

function Part:HideChoices()
    self.row:Hide()
    self.reset:Hide()
    self.save:Hide()
    self.name:Hide()
    self.nameOk:Hide()
    self.naming = false
end

function RunChoices.Attach(part)
    local content = part.content
    for name, fn in pairs(Part) do part[name] = fn end
    part.row = Row(part)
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
    -- a few soft pulses when it comes up (PULSES times)
    local pulse = part.save:CreateAnimationGroup()
    local down = pulse:CreateAnimation("Alpha")
    down:SetFromAlpha(1)
    down:SetToAlpha(0.25)
    down:SetDuration(0.4)
    down:SetSmoothing("IN_OUT")
    local up = pulse:CreateAnimation("Alpha")
    up:SetFromAlpha(0.25)
    up:SetToAlpha(1)
    up:SetDuration(0.4)
    up:SetSmoothing("IN_OUT")
    up:SetOrder(2)
    local left = 0
    pulse:SetScript("OnFinished", function(g)
        left = left - 1
        if left > 0 then g:Play() end
    end)
    function part.save:Pulse()
        if not T.Animated() then return end
        pulse:Stop()
        left = PULSES
        pulse:Play()
    end
    function part.save:PulsesLeft() return left end
    part.save:SetScript("OnEnter", function(self) T.Paint(self.text, "text") end)
    part.save:SetScript("OnLeave", function(self) T.Paint(self.text, "accent") end)
    part.save:SetScript("OnClick", function() part:StartNaming(true) end)
    part.name = W.Search(content, "", function() end)
    part.name:SetMaxLetters(ns.OwnTours.MAX_NAME)
    part.name:SetScript("OnEnterPressed", function() SaveAs(part) end)
    part.name:SetScript("OnEscapePressed", function(self)
        self:ClearFocus()
        local made = part.naming == "new"  -- the new route stays under its free name
        part.naming = false
        if made then Saved(part) else part:Changed() end
    end)
    part.nameOk = W.Button(content, function() return L.tourSaveOk end, function() SaveAs(part) end, "primary")
end
