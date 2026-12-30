--[[
  TourBar: the ready-made runs (Tours) of the instance shown, behind one small button at the map's bottom right
  ("Routes", or the run shown with its colours): a click opens the list above it - each run with a strip of its
  colours, its name (the wing's too where the instance has wings) and its yards, and "none". Picking one shows the run
  on the map (picking it again or "none" hides it; account: db.tour[id] = "<key>:<wing>", dropped whenever the player is
  back outside an instance: each visit starts with none): each leg from the entrance
  or the boss before to the next boss in its own colour (COLORS, by its place); the leg lit on every level / floor
  (its stretches off the one shown dimmed), the others only on the one shown. The legs follow the player's order (RunPlan); a skipped boss has no leg,
  the next leg starts at the boss before it. The leg to the next boss (RunGoal) is bright and flows, one to a killed
  boss fades; a boss in focus (TourBar.Focus: the run panel's card under the mouse) lights its leg alone.
  The legs' ways: those BossOrder measured beforehand as they are, the others searched a slice a frame (Route); then
  onChange() redraws.
  TourBar.Create(parent, view, onChange) -> bar;  bar:ShowFor(id);  bar:Draw(place) (place as RouteLine's, placing
    every point: here or not);  bar:At(cx, cy) -> the leg drawn at a point of the viewport: number, { npc, way, yards }
  TourBar.Picked(id) -> the run picked there | nil;  TourBar.Pick(id, run) picks it (the one picked: none); TourBar.Refresh(id) after its runs changed;
    TourBar.OnPick(fn(id)) after a pick;  TourBar.Key(run) -> "<key>:<wing>"
  TourBar.Order(id) -> { [npc] = place in the run shown } | nil;  TourBar.Plan(id, run) -> the legs (see there)
  TourBar.Color(n) -> r, g, b of place n;  TourBar.GoalColor(id) -> { r, g, b } of the leg to the goal when it is a
    boss of the run picked | nil;  TourBar.Name(id, run) -> text (with its wing), TourBar.Short(run) (without), TourBar.Wing(id, run) -> short wing name | nil;  TourBar.Spectrum(owner, segs, n, w[, h]) a run's colours as one bar;  TourBar.Strip(owner, swatches, n, x) -> width: the
    run's colours in a row;  TourBar.Focus(npc | nil)
]]
local _, ns = ...
local T = Sendit.Theme
local L = ns.L
local TourBar = {}
ns.TourBar = TourBar

local COLORS = {  -- distinct on parchment and on the dark plain map, none the gold of the way to a goal
    { 0.30, 0.75, 1.00 }, { 0.45, 0.90, 0.45 }, { 1.00, 0.45, 0.70 }, { 0.72, 0.56, 1.00 },
    { 1.00, 0.58, 0.22 }, { 0.25, 0.90, 0.85 }, { 0.95, 0.92, 0.40 }, { 1.00, 0.38, 0.38 },
}
local HEIGHT, PAD, SWATCH, BUDGET = 26, 10, 6, 4000
local DONE, LATER, AWAY = 0.3, 0.65, 0.18  -- alpha of a leg to a killed boss, of one after the next, of one out of focus
local NEAR = 7                 -- screen pixels from a leg's dots that count as on it

local shown = {}  -- [id] = { [npc] = number } of the run picked
local bars, focused = {}, nil

function TourBar.Color(n)
    local c = COLORS[(n - 1) % #COLORS + 1]
    return c[1], c[2], c[3]
end

function TourBar.Order(id) return shown[id] end

local picks = {}
function TourBar.OnPick(fn) picks[#picks + 1] = fn end

local function Key(t) return t.key .. ":" .. tostring(t.wing or 0) end
TourBar.Key = Key

local function Store() local db = ns.module.db; db.tour = db.tour or {}; return db.tour end

-- the player picks a run on each visit: back in the world outside an instance, no run stays picked (a reload or a
-- reconnect inside keeps the one picked)
local visit = CreateFrame("Frame")
visit:RegisterEvent("PLAYER_ENTERING_WORLD")
ns.Arrival.Also(visit)
visit:SetScript("OnEvent", function()
    local _, kind = GetInstanceInfo()
    if (kind ~= nil and kind ~= "none") or not ns.module.db then return end
    local was = Store()
    ns.module.db.tour = {}
    for id in pairs(was) do TourBar.Refresh(id) end
end)

-- the run picked for an instance (whether or not a window shows it) | nil
function TourBar.Picked(id)
    local key = id and Store()[id]
    for _, t in ipairs(key and ns.Tours.Of(id) or {}) do if Key(t) == key then return t end end
end

-- the colour of the leg to the goal when the goal is a boss of the run picked: { r, g, b } (the same table each
-- time) | nil
function TourBar.GoalColor(id)
    local g = ns.Nav.Goal()
    local t = g and g.id == id and g.npc and TourBar.Picked(id)
    for k, stop in ipairs(t and ns.RunPlan.Stops(id, t) or {}) do
        if stop == g.npc then return COLORS[(k - 1) % #COLORS + 1] end
    end
end

function TourBar.Pick(id, t)
    local store = Store()
    store[id] = t and store[id] ~= Key(t) and Key(t) or nil
    TourBar.Refresh(id)
end

-- the runs of an instance changed (one saved or deleted): the bars and the pick's listeners again
function TourBar.Refresh(id)
    for _, bar in ipairs(bars) do if bar.id == id then bar:ShowFor(id) end end
    for _, fn in ipairs(picks) do fn(id) end
end

function TourBar.Focus(npc)
    if npc == focused then return end
    focused = npc
    for _, bar in ipairs(bars) do if bar.tour and bar.place then bar:Draw(bar.place) end end  -- the legs only
end

local function Wings(tours)
    local n, seen = 0, {}
    for _, t in ipairs(tours) do if not seen[t.wing or 0] then seen[t.wing or 0], n = true, n + 1 end end
    return n
end

local function Label(t, wings)
    local text = t.name or t.guide and L["guide_" .. t.guide.kind]:format(t.guide.minutes)
        or t.key == "end" and L.tourEnd or L.tourAll
    if wings > 1 and t.wing then
        local svc = Sendit.Service("dungeons")
        local info = svc and svc.Boss and svc.Boss(t.stops[1])
        if info and info.dungeon then text = info.dungeon .. ": " .. text end
    end
    return text
end

-- a run's name (its wing's too where the instance has wings)
function TourBar.Name(id, t) return Label(t, Wings(ns.Tours.Of(id) or {})) end

-- a run's own name, without its wing
function TourBar.Short(t) return Label(t, 1) end

-- the wing a run goes through, short ("Stratholme (Main Gate)" -> "Main Gate"), where the instance has wings | nil
function TourBar.Wing(id, t)
    if not (t and t.wing) or Wings(ns.Tours.Of(id) or {}) < 2 then return nil end
    local svc = Sendit.Service("dungeons")
    local info = svc and svc.Boss and svc.Boss(t.stops[1])
    local name = info and info.dungeon
    return name and (name:match("%((.-)%)%s*$") or name) or nil
end

local ROW, LIST_W = 26, 300  -- the list's rows; its width at least

-- a strip of the first colours of a run (n legs) at the left of a frame -> its width
local function Strip(owner, list, n, x)
    for k = 1, math.min(n, #COLORS) do
        local sw = list[k] or T.Circle(owner, "text", SWATCH, "ARTWORK")
        list[k] = sw
        T.Own(sw)
        sw:SetVertexColor(TourBar.Color(k))
        sw:ClearAllPoints()
        sw:SetPoint("LEFT", x + (k - 1) * (SWATCH - 1), 0)
        sw:Show()
    end
    for k = math.min(n, #COLORS) + 1, #list do list[k]:Hide() end
    return n > 0 and math.min(n, #COLORS) * (SWATCH - 1) + 1 or 0
end

TourBar.Strip = Strip

-- a run's colours as one thin rounded bar: a segment per leg in its colour (owner's segs pool), w wide, from x
function TourBar.Spectrum(owner, segs, n, w, h)
    h = h or 4
    local count = math.max(1, n)
    local each = w / count
    for k = 1, count do
        local sg = segs[k] or owner:CreateTexture(nil, "ARTWORK")
        segs[k] = sg
        sg:SetTexture(T.WHITE)
        T.Own(sg)
        sg:SetVertexColor(TourBar.Color(k))
        sg:SetSize(math.max(1, each - (count > 1 and 1 or 0)), h)
        sg:ClearAllPoints()
        sg:SetPoint("BOTTOMLEFT", owner, "BOTTOMLEFT", (k - 1) * each, 0)
        sg:SetShown(n > 0)
    end
    for k = count + 1, #segs do segs[k]:Hide() end
end

local function Row(bar, i)
    local r = CreateFrame("Button", nil, bar.list)
    r:SetHeight(ROW)
    r:SetPoint("TOPLEFT", 1, -4 - (i - 1) * ROW)
    r:SetPoint("RIGHT", -1, 0)
    T.Fill(r, "hover", "HIGHLIGHT"):SetAllPoints()
    r.swatches = {}
    r.text = T.Text(r, "label", "text")
    r.yards = T.Text(r, "caption", "textDim")
    r.yards:SetPoint("RIGHT", -10, 0)
    r:SetScript("OnEnter", function(self)
        if not self.tour then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(self.text:GetText(), T.Color("text"))
        local cr, cg, cb = T.Color("textDim")
        GameTooltip:AddLine(L.tourTip:format(#self.tour.stops, math.floor(self.tour.yards + 0.5)), cr, cg, cb, true)
        local g = self.tour.guide
        if g then GameTooltip:AddLine(L.guideTip:format(g.runs, g.of), cr, cg, cb, true) end
        GameTooltip:Show()
    end)
    r:SetScript("OnLeave", function() GameTooltip:Hide() end)
    r:SetScript("OnClick", function(self)
        bar.list:Hide()
        if self.tour then bar:Pick(self.tour) elseif bar.tour then bar:Pick(bar.tour) end
    end)
    return r
end

local Methods = {}

-- the list above the button: "none", then each run
function Methods:Fill()
    local tours, rows = self.tours or {}, self.rows
    local width = LIST_W
    for i = 1, #tours + 1 do
        local r = rows[i] or Row(self, i)
        rows[i] = r
        local t = tours[i - 1]
        r.tour = t
        local strip = Strip(r, r.swatches, t and #t.stops or 0, 10)
        r.text:ClearAllPoints()
        r.text:SetPoint("LEFT", 10 + strip + (strip > 0 and 8 or 0), 0)
        r.text:SetText(t and Label(t, self.wings) or L.tourNone)
        r.yards:SetText(t and ns.BossLook.Yards(t.yards) or "")
        local on = (t == nil and self.tour == nil) or (t ~= nil and t == self.tour)
        T.Paint(r.text, on and "accent" or "text")
        width = math.max(width, 10 + strip + 8 + (r.text:GetStringWidth() or 0) + 16 + (r.yards:GetStringWidth() or 0) + 10)
        r:Show()
    end
    for i = #tours + 2, #rows do rows[i]:Hide() end
    self.list:SetSize(width, (#tours + 1) * ROW + 8)
end

-- the button: "Routes" with a chevron, or the run shown (its colours, its name)
function Methods:Label()
    local t = self.tour
    local strip = Strip(self, self.swatches, t and #t.stops or 0, PAD)
    self.text:ClearAllPoints()
    self.text:SetPoint("LEFT", PAD + strip + (strip > 0 and 6 or 0), 0)
    self.text:SetText(t and Label(t, self.wings) or L.tours)
    T.Paint(self.text, t and "accent" or "text")
    local w = PAD + strip + (strip > 0 and 6 or 0) + (self.text:GetStringWidth() or 0) + 8 + 10 + PAD
    self:SetSize(math.max(60, w), HEIGHT)
end

-- the runs of the instance (none yet: they come when the walks are measured)
function Methods:ShowFor(id)
    self.id = id
    local tours = id and not ns.Caves.Is(id) and ns.Tours.Of(id) or {}
    local picked = Store()[id]
    self.tours, self.wings, self.tour = tours, Wings(tours), nil
    for _, t in ipairs(tours) do if picked == Key(t) then self.tour = t end end
    self:Label()
    if self.list:IsShown() then self:Fill() end
    self:SetShown(#tours > 0)
    if #tours == 0 then self.list:Hide() end
    self:Search()
end

function Methods:Pick(t) TourBar.Pick(self.id, t) end

-- the legs of a run in the player's order (RunPlan): { [k] = { npc, from, to (level, x, y, z), way, yards } } - way
-- and yards those BossOrder measured beforehand where it did; lost = true: the walks know no way there (a gap in the
-- walk data; a leg to or from a boss BossOrder never measured is searched instead); a skipped boss: { npc, skipped = true }
function TourBar.Plan(id, t)
    local spots = {}
    for _, b in ipairs(ns.Spots.Of(id, "boss")) do spots[b.npc] = b end
    local entrance = ns.Entrances.Of(id)[t.door or 1]
    local from = entrance and { entrance[1], entrance[2], entrance[3], entrance[4] }
    local w = ns.BossOrder.Walks(id)
    local index = {}
    for i, b in ipairs(w and w.bosses or {}) do index[b.npc] = i end
    local list, last, first = {}, nil, true
    for k, npc in ipairs(ns.RunPlan.Stops(id, t)) do
        if ns.RunPlan.Skipped(id, npc) then
            list[k] = { npc = npc, skipped = true }
        else
            local b, i = spots[npc], index[npc]
            local to = b and { b.levels and b.levels[1] or 0, b.x, b.y, b.z }
            local way, yards, lost
            local fresh = i and (w.bosses[i].unmeasured or last and w.bosses[last].unmeasured)
            if w and i and last then
                way, yards = w.ways and w.ways[last][i], w.pair[last][i]
                lost = yards == nil and not fresh
            elseif w and i and first then
                if w.door[i] == (t.door or 1) then way, yards = w.entryWays and w.entryWays[i], w.entry[i] end
                lost = w.entry[i] == nil and not fresh
            end
            list[k] = { npc = npc, from = from, to = to, way = way, yards = yards, lost = lost }
            from, last, first = to, i, false
        end
    end
    return list
end

-- the legs' ways: those measured beforehand as they are, the others searched a slice a frame
function Methods:Search()
    local t, id = self.tour, self.id
    local had = next(self.legs) ~= nil or shown[id or 0] ~= nil
    self.legs, self.job = {}, nil
    shown[id or 0] = nil
    if t then
        local order = {}
        for k, npc in ipairs(ns.RunPlan.Stops(id, t)) do order[npc] = k end
        shown[id] = order
        local list, open = TourBar.Plan(id, t), false
        for k, leg in ipairs(list) do
            leg.done = leg.skipped or leg.lost or leg.way ~= nil
            if leg.way then self.legs[k] = { npc = leg.npc, way = leg.way, yards = leg.yards } end
            open = open or not leg.done
        end
        if open then
            self.job = { id = id, list = list, at = 1, grid = ns.Route.Grid(id) }
            self.runner:Show()
        end
    end
    if t or had then self.onChange() end
end

function Methods:Step()
    local job = self.job
    if not (job and job.grid) then self.runner:Hide(); return end
    local leg = job.list[job.at]
    if not leg then
        self.job = nil
        self.runner:Hide()
        return self.onChange()
    end
    if leg.done then job.at = job.at + 1; return self:Step() end
    if not leg.search then
        local to = leg.to
        leg.search = to and leg.from and ns.Route.Search(job.grid, to[4] and 0 or to[1], to[2], to[3], to[4])
        if not leg.search then job.at = job.at + 1; return end
    end
    if leg.search:Run(BUDGET) then
        local f = leg.from
        local way, yards = ns.Route.Way(leg.search, f[1], f[2], f[3], f[4])
        self.legs[job.at] = { npc = leg.npc, way = way, yards = yards }
        leg.search = nil
        job.at = job.at + 1
    end
end

-- each leg in its colour: a leg to a killed boss faded, the next one bright and flowing, the others softer; a boss in
-- focus: its leg alone bright
function Methods:Draw(place)
    self.place = place
    local order = shown[self.id or 0]
    local n = self.tour and #self.tour.stops or 0
    local nextNpc = self.tour and ns.RunGoal.Next(self.id)
    local inRun = focused ~= nil and order ~= nil and order[focused] ~= nil and self.legs[order[focused]] ~= nil
    for k = 1, n do
        local leg, line = self.legs[k], self.lines[k]
        if leg and leg.way then
            if not line then
                line = ns.RouteLine.Create(self.view, { color = { TourBar.Color(k) }, goal = false, all = true })
                self.lines[k] = line
            end
            local dead = ns.Kills.Killed(self.id, nil, leg.npc) == true
            local lit = inRun and leg.npc == focused or (not inRun and leg.npc == nextNpc)
            local alpha = lit and 1 or inRun and AWAY or dead and DONE or LATER
            line:SetFlow(lit)  -- only the leg lit flows: the others cost nothing a frame
            line.all = lit      -- only the leg lit crosses the other levels: no faint lines through the rooms
            line.layer:SetAlpha(alpha)
            line:Show(leg.way, place)
        elseif line then
            line:Hide()
        end
    end
    for k = n + 1, #self.lines do self.lines[k]:Hide() end
end

-- the leg drawn nearest a point of the viewport (within NEAR screen pixels) -> its number, { npc, way, yards } | nil
function Methods:At(cx, cy)
    local best, bestD
    for k, leg in pairs(self.legs or {}) do
        local d = self.lines[k] and self.lines[k]:Distance(cx, cy)
        if d and d <= NEAR and (not bestD or d < bestD) then best, bestD = k, d end
    end
    return best, best and self.legs[best]
end

function TourBar.Create(parent, view, onChange)
    local bar = CreateFrame("Button", nil, parent)
    for name, fn in pairs(Methods) do bar[name] = fn end
    bar.view, bar.onChange, bar.rows, bar.swatches, bar.lines, bar.legs = view, onChange, {}, {}, {}, {}
    bar:SetHeight(HEIGHT)
    T.Fill(bar, "panel", "BACKGROUND"):SetAllPoints()
    T.Border(bar, "border")
    T.Fill(bar, "hover", "HIGHLIGHT"):SetAllPoints()
    bar.text = T.Text(bar, "label", "text")
    Sendit.Widgets.Chevron(bar, "textDim", "up"):SetPoint("RIGHT", -PAD, 0)
    bar:Hide()
    -- the list: above the button, closed by a click elsewhere (the click still reaches what lies there)
    bar.list = CreateFrame("Frame", nil, bar)
    bar.list:SetPoint("BOTTOMRIGHT", bar, "TOPRIGHT", 0, 4)
    bar.list:SetFrameLevel(bar:GetFrameLevel() + 20)
    bar.list:EnableMouse(true)
    T.Fill(bar.list, "panel", "BACKGROUND"):SetAllPoints()
    T.Border(bar.list, "border")
    bar.list:Hide()
    bar.list:RegisterEvent("GLOBAL_MOUSE_DOWN")
    bar.list:SetScript("OnEvent", function(self)
        if self:IsShown() and not self:IsMouseOver() and not bar:IsMouseOver() then self:Hide() end
    end)
    bar:SetScript("OnClick", function(self)
        if self.list:IsShown() then return self.list:Hide() end
        self:Fill()
        self.list:Show()
    end)
    bar.runner = CreateFrame("Frame", nil, bar)
    bar.runner:Hide()
    bar.runner:SetScript("OnUpdate", function() ns.Perf.Time("run legs", bar.Step, bar) end)
    ns.BossOrder.OnChange(function(id) if id == bar.id then bar:ShowFor(id) end end)
    ns.RunPlan.OnChange(function(id) if id == bar.id and bar.tour then bar:Search() end end)
    bars[#bars + 1] = bar
    Sendit.OnSettingsChanged(function() bar:Label() end)  -- a language switch: "Routes" in it
    return bar
end
