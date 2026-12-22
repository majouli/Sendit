--[[
  RunLoot: the run panel's loot part - every boss of the instance (round portrait - its turning 3D model on hover
  - and name) with its drops as a row of small icons (the "dungeons" service's Loot), then what drops anywhere; a
  killed boss greyed; a click on a boss shows its panel, a shift-click the way to it, a right-click marks it killed or
  not by hand (Kills.ByHand). The cells (LootCells) show the
  quality and an upgrade's gain (Sendit Upgrade, rated in the background); drop chance and gain in the tooltip. A
  killed boss: a check on its portrait, its name struck through. A boss that gives Reals: a coin on its portrait, grey
  once taken today (Reals), its line in the tooltip. Hovering a boss spotlights its pin on the map. A
  living boss that drops an upgrade has its best gain and the green upgrade arrow beside its name - muted, with
  the level, for one from a higher level. The boss the way leads to (ns.Nav) has its row lit and its name in gold.
  An instance's loot is rated once (the window opened again, a setting changed: the ratings stay) until another
  instance is filled or Upgrade says the ratings are stale; while rating it repaints at most every PAINT seconds.
  RunLoot.Create(content) -> loot;  loot:Fill(id) (a slice a frame; loot.onGrow() after each);  loot:Only(keep(npc) | nil) the bosses listed (what drops
  anywhere always);  loot:Match(match | nil) the run panel's search (RunSearch): a boss whose name matches keeps all its
  drops, else only the matching ones, a boss without any is left out;  loot:Hits() -> { [npc] = true } found;  loot:Count() -> items listed;  loot:Place(y, width) -> height;  loot:Hide()
]]
local _, ns = ...
local T = Sendit.Theme
local L = ns.L
local RunLoot = {}
ns.RunLoot = RunLoot

local CELL, GAP, CAPTION, FACE, SPACE = 32, 4, 28, 22, 18  -- SPACE: between two bosses, a hairline in it
local STEP = 20  -- the step number's column left of the portrait
local PAINT = 0.25  -- seconds between repaints while the ratings come in
local ARROW, ARROW_ATLAS, ARROW_FILE = 12, "bags-greenarrow", "Interface\\Buttons\\UI-MicroStream-Green"
local MASK = "Interface\\CHARACTERFRAME\\TempPortraitAlphaMask"
local SKULL = "Interface\\TargetingFrame\\UI-TargetingFrame-Skull"
local BAG = "Interface\\Icons\\INV_Misc_Bag_10"
local CHECK, CHECK_SIZE = "Interface\\RaidFrame\\ReadyCheck-Ready", 14

-- a boss's head line: portrait in a gold ring, name; hovering the portrait shows the boss's 3D model
local function Head(parent)
    local h = CreateFrame("Button", nil, parent)
    h:SetHeight(CAPTION - 4)
    h.goal = T.Fill(h, "selected", "BACKGROUND")
    h.goal:SetAllPoints()
    h.goal:Hide()
    h.hover = T.Fill(h, "hover", "BACKGROUND")
    h.hover:SetAllPoints()
    h.hover:Hide()
    -- the step: the boss's number in the kill order (the run shown: on its leg's colour), left of the portrait
    h.step = T.Circle(h, "onAccent", STEP - 4, "ARTWORK")
    h.step:SetPoint("LEFT", 0, 0)
    h.number = T.Text(h, "caption", "text", "OVERLAY")
    h.number:SetPoint("CENTER", h.step, "CENTER", 0, 0)
    h.ring = T.Circle(h, "accent", FACE + 2, "BACKGROUND")
    h.ring:SetPoint("LEFT", STEP, 0)
    h.face = h:CreateTexture(nil, "ARTWORK")
    h.face:SetSize(FACE, FACE)
    h.face:SetPoint("CENTER", h.ring)
    pcall(h.face.SetMask, h.face, MASK)
    -- the best upgrade among its drops: the client's green upgrade arrow and the gain, right
    h.gain = T.Text(h, "small", "success")
    h.gain:SetPoint("RIGHT", -2, 0)
    h.up = h:CreateTexture(nil, "OVERLAY")
    h.up:SetSize(ARROW, ARROW)
    h.up:SetPoint("RIGHT", h.gain, "LEFT", -2, 0)
    local info = C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(ARROW_ATLAS)
    if info then
        h.up:SetAtlas(ARROW_ATLAS)
    else
        h.up:SetTexture(ARROW_FILE)
        h.up:SetTexCoord(0, 1, 1, 0)  -- the stream arrow points down
    end
    h.up:Hide()
    h.name = T.Text(h, "small", "text")
    h.name:SetPoint("LEFT", h.ring, "RIGHT", 7, 0)
    h.name:SetPoint("RIGHT", h.up, "LEFT", -4, 0)
    h.name:SetJustifyH("LEFT")
    h.check = h:CreateTexture(nil, "OVERLAY")
    h.check:SetSize(CHECK_SIZE, CHECK_SIZE)
    h.check:SetPoint("CENTER", h.ring, "BOTTOMRIGHT", -3, 3)
    h.check:SetTexture(CHECK)
    h.check:Hide()
    h.reals = h:CreateTexture(nil, "OVERLAY")  -- Reals it gives today, grey once taken (Reals)
    h.reals:SetSize(CHECK_SIZE, CHECK_SIZE)
    h.reals:SetPoint("CENTER", h.ring, "TOPLEFT", 3, -3)
    h.reals:SetTexture(ns.Reals.ICON)
    pcall(h.reals.SetMask, h.reals, MASK)
    h.reals:Hide()
    h.strike = T.Fill(h, "textMuted", "OVERLAY")
    h.strike:SetHeight(1)
    h.strike:SetPoint("LEFT", h.name, "LEFT", -1, 0)
    h.strike:Hide()
    h:SetScript("OnEnter", function(self)
        if not self.bossNpc then return end
        self.hover:Show()
        ns.Window.Spotlight(self.bossNpc)
        local svc = Sendit.Service("dungeons")
        if svc and svc.ShowModel then
            local dead = ns.Kills.Killed(self.mapId, nil, self.bossNpc) == true
            local hint = (ns.maps[self.mapId] and (L.routeTip .. "\n") or "") .. (dead and L.killUndoTip or L.killTip)
            local boss = svc.Boss and svc.Boss(self.bossNpc)
            local reals = ns.Reals.Line(self.bossNpc, boss and boss.enc)
            if reals then hint = reals .. "\n" .. hint end
            svc.ShowModel(self, self.bossNpc, { small = true, hint = hint })
        end
    end)
    h:SetScript("OnLeave", function(self)
        self.hover:Hide()
        ns.Window.Spotlight(nil)
        local svc = Sendit.Service("dungeons")
        if svc and svc.HideModel then svc.HideModel() end
    end)
    -- a click shows the boss and its loot beside the map, a shift-click the way to it (as its pin on the map)
    h:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    h:SetScript("OnClick", function(self, button)
        if not self.bossNpc then return end
        if button == "RightButton" then
            if not ns.RightClick.Meant() then return end
            return ns.Kills.ByHand(self.mapId, self.bossNpc, ns.Kills.Killed(self.mapId, nil, self.bossNpc) ~= true)
        end
        if IsShiftKeyDown() then return ns.Nav.ToBoss(self.mapId, self.bossNpc) end
        ns.Window.ShowBoss(self.bossNpc)
    end)
    return h
end

local Methods = {}

-- the groups a slice a frame (FILL_MS: a first fill makes many frames): self.groups / count are the groups whose
-- cells stand so far; each slice calls onGrow; the ratings start once every cell stands
local FILL_MS = 6

local function Rate(self, id, ids)
    local wanted = self.ratings and #ids > 0 and ns.LootCells.Wanted()
    if self.ratings and (not wanted or self.rated ~= id) then
        self.ratings.Stop()
        self.rated = nil
        if wanted then
            local last = 0
            self.rated = id
            self.ratings.Start(ids, function()
                if GetTime() - last < PAINT then return end
                last = GetTime()
                self:Paint()
            end, function() self:Paint() end)
        end
    end
end

local function FillSlice(self, job)
    if self.job ~= job then return end
    local svc, id, groups = Sendit.Service("dungeons"), job.id, job.groups
    local clock = debugprofilestop
    local began = clock and clock()
    while job.g < #groups do  -- at least one group a slice
        job.g = job.g + 1
        local g, group = job.g, groups[job.g]
        local cap = self.captions[g] or Head(self.content)
        self.captions[g] = cap
        cap.name:SetText(group.name or "")
        cap.bossNpc, cap.mapId = not group.anywhere and group.npc or nil, id
        local info = cap.bossNpc and svc and svc.Boss and svc.Boss(cap.bossNpc)
        local fn = _G["SetPortraitTextureFromCreatureDisplayID"]
        if group.anywhere then
            cap.face:SetTexture(BAG)
        elseif not (fn and info and (info.display or 0) > 0 and pcall(fn, cap.face, info.display)) then
            cap.face:SetTexture(SKULL)
        end
        local n = self.count
        for _, drop in ipairs(group.loot) do
            n = n + 1
            local cell = self.cells[n] or ns.LootCells.Create(self.content, CELL, true)
            self.cells[n] = cell
            cell:SetItem(drop[1], drop[2])
            cell.group = g
            job.ids[#job.ids + 1] = drop[1]
        end
        self.groups[g], self.count = group, n  -- counted once its cells stand: a slice broken half way places none
        if began and clock() - began >= FILL_MS then break end
    end
    local done = job.g >= #groups
    if done then
        self.job = nil
        Rate(self, id, job.ids)
    else
        C_Timer.After(0, function() FillSlice(self, job) end)
    end
    self:Paint()
    if self.onGrow then self.onGrow() end
end

function Methods:Fill(id)
    local svc = Sendit.Service("dungeons")
    self.id = id
    local job = { id = id, groups = (svc and svc.Loot and id and svc.Loot(id)) or {}, g = 0, ids = {} }
    self.job, self.groups, self.count = job, {}, 0
    for _, r in pairs(self.rules) do r:Hide() end  -- the last fill's (shown again by Place as the slices come)
    for _, c in ipairs(self.captions) do c:Hide() end
    for _, c in ipairs(self.cells) do c:Hide() end
    FillSlice(self, job)
end

-- a search looks at every level's bosses; else only the level's
local function Listed(self, group) return group.anywhere or self.match ~= nil or not self.keep or self.keep(group.npc) end

function Methods:Only(keep) self.keep = keep end

function Methods:Match(match) self.match = match end

-- the cells of a group the search leaves: all (no search, or the boss's name matches), else the matching items
local function Cells(self, group, first)
    local out, match = {}, self.match
    local all = not match or (not group.anywhere and match(group.name))
    for k = 1, #group.loot do
        local cell = self.cells[first + k]
        if cell and (all or ns.RunSearch.Item(match, cell.itemID)) then out[#out + 1] = cell end
    end
    return out
end

-- each group's first cell index (its cells: first + 1 ...)
local function Firsts(self)
    local first, at = {}, 0
    for g, group in ipairs(self.groups or {}) do first[g], at = at, at + #group.loot end
    return first
end

function Methods:Count()
    local n, first = 0, Firsts(self)
    for g, group in ipairs(self.groups or {}) do
        if Listed(self, group) then n = n + #Cells(self, group, first[g]) end
    end
    return n
end

-- the bosses the search finds (their name or one of their items): { [npc] = true }
function Methods:Hits()
    local hits, first = {}, Firsts(self)
    for g, group in ipairs(self.groups or {}) do
        if not group.anywhere and #Cells(self, group, first[g]) > 0 then hits[group.npc] = true end
    end
    return hits
end

-- the best upgrade among a boss's drops beside its name: { pct, gate } | nil (an upgrade now beats a later one)
local function Best(cap, best)
    cap.up:SetShown(best ~= nil)
    if not best then return cap.gain:SetText("") end
    local text = best.pct >= 10 and ("+%d%%"):format(math.floor(best.pct + 0.5)) or ("+%.1f%%"):format(best.pct)
    cap.gain:SetText(best.gate and (text .. ", " .. best.gate) or text)
    T.Paint(cap.gain, best.gate and "textMuted" or "success")
    cap.up:SetDesaturated(best.gate ~= nil)
    cap.up:SetAlpha(best.gate and 0.6 or 1)
end

function Methods:Paint()
    local best = {}  -- per group: an upgrade now beats a later one, then the bigger gain
    for i = 1, self.count or 0 do
        local cell = self.cells[i]
        if cell:Paint(self.ratings) then
            local b = best[cell.group]
            if not b or (b.gate and not cell.gate) or (not b.gate == not cell.gate and cell.pct > b.pct) then
                best[cell.group] = { pct = cell.pct, gate = cell.gate }
            end
        end
    end
    local goal = ns.Nav.Goal()
    for g, group in ipairs(self.groups or {}) do
        local cap = self.captions[g]
        local dead = group.npc and not group.anywhere and self.id and ns.Kills.Killed(self.id, nil, group.npc) or false
        local target = goal ~= nil and not group.anywhere and goal.id == self.id and goal.npc == group.npc
        Best(cap, not dead and not group.anywhere and best[g] or nil)
        cap.goal:SetShown(target)
        T.Paint(cap.name, target and "accent" or dead and "textMuted" or "text")
        cap.face:SetDesaturated(dead)
        cap.check:SetShown(dead)
        cap.strike:SetWidth(math.min(cap.name:GetStringWidth() or 0, cap.name:GetWidth() or 0) + 2)
        cap.strike:SetShown(dead)
        T.Paint(cap.ring, dead and "border" or (group.anywhere and "border" or "accent"))
        local boss = group.npc and not group.anywhere and ns.BossLine.Info(group.npc)
        local reals = boss and ns.Reals.Of(group.npc, boss.enc)
        cap.reals:SetShown(reals ~= nil)
        if reals then
            cap.reals:SetDesaturated(reals.taken)
            cap.reals:SetVertexColor(1, 1, 1, reals.taken and 0.5 or 1)
        end
    end
    self:PaintSteps()
end

function Methods:PaintSteps()
    for g, group in ipairs(self.groups or {}) do
        local cap = self.captions[g]
        local step = self.steps and self.steps[g]
        local dead = step and ns.Kills.Killed(self.id, nil, group.npc) == true
        cap.step:SetShown(step ~= nil)
        cap.number:SetText(step and step.n or "")
        if step then
            if step.color and not dead then
                T.Own(cap.step)
                cap.step:SetVertexColor(step.color[1], step.color[2], step.color[3], 1)
                T.Paint(cap.number, "onAccent")
            else
                T.Paint(cap.step, dead and "border" or (step.next and "accent" or "onAccent"))
                T.Paint(cap.number, dead and "textMuted" or (step.next and "onAccent" or "text"))
            end
        end
    end
end

-- the bosses in the kill order: the run shown (TourBar) by its steps, the bosses it leaves out after it; else by
-- the pins' numbers (BossOrder, each wing counted on its own, the wings in the data's order); what drops anywhere last.
-- self.steps[g] = { n, color | nil, next = the first living boss of its wing } (no run shown: the pins' gold one)
function Methods:Order()
    local id, groups = self.id, self.groups or {}
    local tour = id and ns.TourBar.Order(id)
    local numbers = id and (tour or ns.BossOrder.Of(id)) or {}
    local svc = Sendit.Service("dungeons")
    local wingAt, key = {}, {}
    for g, group in ipairs(groups) do
        local info = not group.anywhere and group.npc and svc and svc.Boss and svc.Boss(group.npc)
        local wing = tour and 0 or (info and info.id or 0)
        wingAt[wing] = wingAt[wing] or g
        local n = not group.anywhere and numbers[group.npc] or nil
        key[g] = { group.anywhere and 3 or (n and 1 or 2), wingAt[wing], n or 0, g, wing }
    end
    local order = {}
    for g in ipairs(groups) do order[g] = g end
    table.sort(order, function(a, b)
        local x, y = key[a], key[b]
        for i = 1, 4 do if x[i] ~= y[i] then return x[i] < y[i] end end
        return false
    end)
    self.order, self.steps = order, {}
    local seen = {}
    for _, g in ipairs(order) do
        local group, k = groups[g], key[g]
        local n = k[1] == 1 and k[3] or nil
        if n then
            local dead = ns.Kills.Killed(id, nil, group.npc) == true
            local next = not dead and not seen[k[5]]
            if next then seen[k[5]] = true end
            self.steps[g] = { n = n, color = tour and { ns.TourBar.Color(n) } or nil, next = next }
        end
    end
    return order
end

function Methods:Place(y, width)
    local perRow = math.max(1, math.floor((width + GAP) / (CELL + GAP)))
    local top, listed = y, 0
    local first = Firsts(self)
    local order = self:Order()
    self:PaintSteps()
    for _, g in ipairs(order) do
        local group = self.groups[g]
        local cap, rule = self.captions[g], self.rules[g]
        local shown = Listed(self, group) and Cells(self, group, first[g]) or {}
        for k = 1, #group.loot do self.cells[first[g] + k]:Hide() end
        if #shown == 0 then
            cap:Hide()
            if rule then rule:Hide() end
        else
            if listed > 0 then  -- a hairline from the portrait's edge, fading out to the right
                rule = rule or T.Fill(self.content, "divider", "ARTWORK")
                self.rules[g] = rule
                rule:SetHeight(1)
                rule:SetPoint("TOPLEFT", STEP + FACE + 10, -(y + SPACE / 2 - 4))
                rule:SetPoint("RIGHT")
                rule:Show()
                y = y + SPACE
            elseif rule then
                rule:Hide()
            end
            listed = listed + 1
            cap:SetPoint("TOPLEFT", 0, -y)
            cap:SetPoint("RIGHT")
            cap:Show()
            y = y + CAPTION
            for k, cell in ipairs(shown) do
                local col, row = (k - 1) % perRow, math.floor((k - 1) / perRow)
                cell:SetPoint("TOPLEFT", col * (CELL + GAP), -(y + row * (CELL + GAP)))
                cell:Show()
            end
            y = y + math.ceil(#shown / perRow) * (CELL + GAP) - GAP
        end
    end
    return y - top
end

function Methods:Hide()
    for _, r in pairs(self.rules) do r:Hide() end
    for _, c in ipairs(self.captions) do c:Hide() end
    for _, c in ipairs(self.cells) do c:Hide() end
    if self.ratings then
        local _, _, running = self.ratings.Progress()
        self.ratings.Stop()
        if running then self.rated = nil end  -- stopped half way: rated again when shown
    end
end

function RunLoot.Create(content)
    local loot = { content = content, captions = {}, cells = {}, rules = {}, groups = {}, count = 0,
        ratings = Sendit.ItemRatings and Sendit.ItemRatings.New() }
    for name, fn in pairs(Methods) do loot[name] = fn end
    local events = CreateFrame("Frame", nil, content)
    events:RegisterEvent("GET_ITEM_INFO_RECEIVED")
    events:SetScript("OnEvent", function() if content:IsVisible() then loot:Paint() end end)
    ns.Kills.OnChange(function() if content:IsVisible() then loot:Paint() end end)
    ns.Reals.OnChange(function() if content:IsVisible() then loot:Paint() end end)
    local upgrade = Sendit.Service("upgrade")
    if upgrade and upgrade.OnChange then  -- gear, level or spec changed: rate the loot again
        upgrade.OnChange(function()
            loot.rated = nil
            if content:IsVisible() and loot.id then loot:Fill(loot.id) end
        end)
    end
    local target  -- the boss the way leads to: painted again only when that changes, not as the player walks
    ns.Nav.OnChange(function()
        local goal = ns.Nav.Goal()
        local now = goal and (goal.id .. ":" .. tostring(goal.npc)) or nil
        if now == target then return end
        target = now
        if content:IsVisible() then loot:Paint() end
    end)
    return loot
end
