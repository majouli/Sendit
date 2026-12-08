--[[
  RunLoot: the run panel's loot part - every boss of the instance (round portrait - its turning 3D model on hover
  - and name) with its drops as a row of small icons (the "dungeons" service's Loot), then what drops anywhere; a
  killed boss greyed; a click on a boss shows its panel, a shift-click the way to it. The cells (LootCells) show the
  quality and an upgrade's gain (Sendit Upgrade, rated in the background); drop chance and gain in the tooltip. A
  living boss that drops an upgrade has its best gain and the green upgrade arrow beside its name - muted, with
  the level, for one from a higher level. The boss the way leads to (ns.Nav) has its row lit and its name in gold.
  An instance's loot is rated once (the window opened again, a setting changed: the ratings stay) until another
  instance is filled or Upgrade says the ratings are stale; while rating it repaints at most every PAINT seconds.
  RunLoot.Create(content) -> loot;  loot:Fill(id);  loot:Only(keep(npc) | nil) the bosses listed (what drops
  anywhere always);  loot:Count() -> items listed;  loot:Place(y, width) -> height;  loot:Hide()
]]
local _, ns = ...
local T = Sendit.Theme
local L = ns.L
local RunLoot = {}
ns.RunLoot = RunLoot

local CELL, GAP, CAPTION, FACE, SPACE = 32, 4, 28, 22, 18  -- SPACE: between two bosses, a hairline in it
local PAINT = 0.25  -- seconds between repaints while the ratings come in
local ARROW, ARROW_ATLAS, ARROW_FILE = 12, "bags-greenarrow", "Interface\\Buttons\\UI-MicroStream-Green"
local MASK = "Interface\\CHARACTERFRAME\\TempPortraitAlphaMask"
local SKULL = "Interface\\TargetingFrame\\UI-TargetingFrame-Skull"
local BAG = "Interface\\Icons\\INV_Misc_Bag_10"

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
    h.ring = T.Circle(h, "accent", FACE + 2, "BACKGROUND")
    h.ring:SetPoint("LEFT", 0, 0)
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
    h:SetScript("OnEnter", function(self)
        if not self.bossNpc then return end
        self.hover:Show()
        local svc = Sendit.Service("dungeons")
        if svc and svc.ShowModel then
            svc.ShowModel(self, self.bossNpc, { small = true, hint = ns.maps[self.mapId] and L.routeTip or nil })
        end
    end)
    h:SetScript("OnLeave", function(self)
        self.hover:Hide()
        local svc = Sendit.Service("dungeons")
        if svc and svc.HideModel then svc.HideModel() end
    end)
    -- a click shows the boss and its loot beside the map, a shift-click the way to it (as its pin on the map)
    h:SetScript("OnClick", function(self)
        if not self.bossNpc then return end
        if IsShiftKeyDown() then return ns.Nav.ToBoss(self.mapId, self.bossNpc) end
        ns.Window.ShowBoss(self.bossNpc)
    end)
    return h
end

local Methods = {}

function Methods:Fill(id)
    local svc = Sendit.Service("dungeons")
    self.id = id
    -- the groups count once every cell stands: a fill broken half way (script too long) leaves nothing to place
    local groups = (svc and svc.Loot and id and svc.Loot(id)) or {}
    self.groups, self.count = {}, 0
    local n, ids = 0, {}
    for g, group in ipairs(groups) do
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
        for _, drop in ipairs(group.loot) do
            n = n + 1
            local cell = self.cells[n] or ns.LootCells.Create(self.content, CELL, true)
            self.cells[n] = cell
            cell:SetItem(drop[1], drop[2])
            cell.group = g
            ids[#ids + 1] = drop[1]
        end
    end
    self.groups, self.count = groups, n
    for g = #self.groups + 1, #self.captions do self.captions[g]:Hide() end
    for g, r in pairs(self.rules) do if g > #self.groups then r:Hide() end end
    for i = n + 1, #self.cells do self.cells[i]:Hide() end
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
    self:Paint()
end

local function Listed(self, group) return group.anywhere or not self.keep or self.keep(group.npc) end

function Methods:Only(keep) self.keep = keep end

function Methods:Count()
    local n = 0
    for _, group in ipairs(self.groups or {}) do if Listed(self, group) then n = n + #group.loot end end
    return n
end

-- the best upgrade among a boss's drops beside its name: { pct, gate } | nil (an upgrade now beats a later one)
local function Best(cap, best)
    cap.up:SetShown(best ~= nil)
    if not best then return cap.gain:SetText("") end
    local text = best.pct >= 10 and ("+%d%%"):format(math.floor(best.pct + 0.5)) or ("+%.1f%%"):format(best.pct)
    cap.gain:SetText(best.gate and (text .. " · " .. best.gate) or text)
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
        T.Paint(cap.ring, dead and "border" or (group.anywhere and "border" or "accent"))
    end
end

function Methods:Place(y, width)
    local perRow = math.max(1, math.floor((width + GAP) / (CELL + GAP)))
    local top, n, listed = y, 0, 0
    for g, group in ipairs(self.groups or {}) do
        local cap, rule = self.captions[g], self.rules[g]
        if not Listed(self, group) then
            cap:Hide()
            if rule then rule:Hide() end
            for _ = 1, #group.loot do
                n = n + 1
                self.cells[n]:Hide()
            end
        else
            if listed > 0 then  -- a hairline from the portrait's edge, fading out to the right
                rule = rule or T.Fill(self.content, "divider", "ARTWORK")
                self.rules[g] = rule
                rule:SetHeight(1)
                rule:SetPoint("TOPLEFT", FACE + 10, -(y + SPACE / 2 - 4))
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
            for k = 1, #group.loot do
                n = n + 1
                local cell = self.cells[n]
                local col, row = (k - 1) % perRow, math.floor((k - 1) / perRow)
                cell:SetPoint("TOPLEFT", col * (CELL + GAP), -(y + row * (CELL + GAP)))
                cell:Show()
            end
            y = y + math.ceil(#group.loot / perRow) * (CELL + GAP) - GAP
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
