--[[
  RunChoices: the runs to pick at the top of the run panel's route part (RunRoute). No run picked: the runs to pick
  from, grouped under their wing, with a hint; one picked: it on top with its wing over its name (a click unfolds the
  others), "reset" while the order is the player's, "save as a run" (pulsing PULSES times when it comes up) while the
  order is the player's or a boss is skipped: a name typed in place, the run saved (OwnTours: the order, the skipped left out) and picked; a saved run's
  row has a delete button; the Sendit Route's needs (green in the bags, red not) and its note below.
  RunChoices.Attach(part) its widgets on the part;  part:PlaceChoices(y, width) -> y below them;  part:HideChoices();  part:ChoiceTexts()
]]
local _, ns = ...
local T, W = Sendit.Theme, Sendit.Widgets
local L = ns.L
local RunChoices = {}
ns.RunChoices = RunChoices

local CHOICE, PICKED, WING = 46, 56, 18  -- a run's row, the picked one with its wing, a wing heading
local PULSES = 3  -- "save as a run" pulses this often when it comes up
local ICON_X, TEXT_X, RIGHT = 12, 40, 26    -- the kind's picture, the name, the stats' right edge
local SENDIT_ICON = "Interface\\AddOns\\Sendit\\Media\\Icon"
-- a run's kind: its picture (a glyph, or the suite's icon for the Sendit Route)
local KIND = { all = "skull", ["end"] = "damage" }
local function Yards(n) return ns.BossLook.Yards(n) end
local Part = {}

-- a run to pick: its kind's picture, its name, its yards over its bosses, its colours as a bar at the bottom
local function Choice(part)
    local r = CreateFrame("Button", nil, part.content)
    r:SetHeight(CHOICE)
    r.bg = T.Fill(r, "panelAlt", "BACKGROUND")
    r.bg:SetAllPoints()
    T.Fill(r, "hover", "HIGHLIGHT"):SetAllPoints()
    r.edges = T.Border(r, "border")
    r.icon = r:CreateTexture(nil, "ARTWORK")
    r.icon:SetSize(18, 18)
    r.bar = CreateFrame("Frame", nil, r)
    r.bar:SetHeight(3)
    r.bar:SetPoint("BOTTOMLEFT", TEXT_X, 8)
    r.bar:SetPoint("BOTTOMRIGHT", -RIGHT, 8)
    r.segs = {}
    r.text = T.Text(r, "label", "text")
    r.text:SetWordWrap(false)
    r.wing = T.Text(r, "caption", "accent")  -- the picked run's wing, over its name
    r.wing:SetWordWrap(false)
    r.yards = T.Text(r, "label", "textDim")
    r.count = T.Text(r, "caption", "textMuted")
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
        for _, t in ipairs(ns.Tours.Of(id) or {}) do
            if not self.match or self.match(ns.TourBar.Name(id, t)) then rows[#rows + 1] = { tour = t } end
        end
    else
        rows[1] = { tour = picked, fold = true }
        if self.unfolded then
            for _, t in ipairs(ns.Tours.Of(id) or {}) do
                if t ~= picked and (not self.match or self.match(ns.TourBar.Name(id, t))) then rows[#rows + 1] = { tour = t } end
            end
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
        local t = row.tour
        local two = row.fold and wing ~= nil  -- the picked run: its wing over its name
        local h = two and PICKED or CHOICE
        r:SetHeight(h)
        -- its kind's picture: the suite's icon for the Sendit Route, a glyph for the others (none: no picture)
        r.icon:ClearAllPoints()
        r.icon:SetPoint("LEFT", ICON_X, 3)
        if t and t.key == "sendit" then
            r.icon:SetTexture(SENDIT_ICON)
            r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            T.Own(r.icon)
            r.icon:SetVertexColor(1, 1, 1)
            r.icon:Show()
        elseif t then
            r.icon:Show()
            Sendit.Glyphs.Set(r.icon, t.name and "upgrade" or KIND[t.key] or "skull", row.fold and "accent" or "textDim")
        else
            r.icon:Hide()
        end
        r.wing:SetShown(two)
        r.wing:ClearAllPoints()
        r.text:ClearAllPoints()
        local own = t ~= nil and t.name ~= nil and not row.fold
        local right = own and -(RIGHT + 4) or -RIGHT
        r.yards:ClearAllPoints()
        r.yards:SetPoint("TOPRIGHT", right, two and -12 or -8)
        r.count:ClearAllPoints()
        r.count:SetPoint("TOPRIGHT", r.yards, "BOTTOMRIGHT", 0, -2)
        if two then
            r.wing:SetText(wing)
            r.wing:SetPoint("TOPLEFT", TEXT_X, -7)
            r.wing:SetPoint("RIGHT", r.yards, "LEFT", -8, 0)
            r.wing:SetJustifyH("LEFT")
            r.text:SetPoint("TOPLEFT", r.wing, "BOTTOMLEFT", 0, -3)
        else
            r.text:SetPoint("TOPLEFT", TEXT_X, -9)
        end
        r.text:SetPoint("RIGHT", r.yards, "LEFT", -8, 0)
        r.text:SetJustifyH("LEFT")
        r.text:SetText(t and ns.TourBar.Short(t) or L.tourNone)
        T.Paint(r.text, row.fold and "accent" or "text")
        r.yards:SetText(t and Yards(t.yards) or "")
        r.count:SetText(t and L.tourBossCount:format(#t.stops) or "")
        r.bar:SetShown(t ~= nil)
        r.bar:ClearAllPoints()
        r.bar:SetPoint("BOTTOMLEFT", TEXT_X, 8)
        r.bar:SetPoint("BOTTOMRIGHT", right, 8)
        if t then ns.TourBar.Spectrum(r.bar, r.segs, #t.stops, width - TEXT_X + right, 3) end
        r.chevron:SetShown(row.fold == true)
        r.delete:SetShown(own)
        r.chevron:Point(self.unfolded and "up" or "down")
        T.Paint(r.bg, row.fold and "panelAlt" or "bg")
        for _, e in ipairs(r.edges) do T.Paint(e, row.fold and "accent" or "border", row.fold and 0.6 or nil) end
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", 0, -y)
        r:SetWidth(width)
        r:Show()
        y = y + h + 6
    end
    for i = heads + 1, #self.wingHeads do self.wingHeads[i]:Hide() end
    for i = #rows + 1, #self.choices do self.choices[i]:Hide() end
    local moved = picked ~= nil and ns.RunPlan.Moved(id, picked)
    local skipped = false
    for _, npc in ipairs(picked and picked.stops or {}) do skipped = skipped or ns.RunPlan.Skipped(id, npc) == true end
    if not (moved or skipped) then self.naming = false end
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

function Part:ChoiceTexts()
    self.hint:SetText(L.routePick)
    self.reset.text:SetText(L.routeReset)
    self.save.text:SetText(L.tourSave)
end

function Part:HideChoices()
    for _, r in ipairs(self.choices) do r:Hide() end
    for _, h in ipairs(self.wingHeads) do h:Hide() end
    self.hint:Hide()
    self.reset:Hide()
    self.save:Hide()
    self.name:Hide()
    self.nameOk:Hide()
    self.naming = false
    self.guide:Hide()
end

function RunChoices.Attach(part)
    local content = part.content
    part.choices, part.wingHeads = {}, {}
    for name, fn in pairs(Part) do part[name] = fn end
    part.hint = T.Text(content, "note", "textMuted")
    part.hint:SetWordWrap(true)
    part.hint:SetJustifyH("LEFT")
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
end
