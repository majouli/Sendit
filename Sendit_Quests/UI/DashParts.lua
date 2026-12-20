--[[
  DashParts: the overview's building blocks (Theme roles only, sized by the caller).
  DashParts.Tile(parent) -> tile;  tile:Set(label, value, sub, fraction | nil, tip | nil);  tile.onClick
  DashParts.Faction(parent, onClick) -> row;  row:Set(f, standing)   f = a Stats.Build faction, standing live
  DashParts.Spinner(parent, size) -> spinner (turning dots while shown)
  DashParts.Region(parent, onClick) -> card;  card:Set(r)  r = Regions.List() entry
  DashParts.Advice(parent, onClick, onMenu) -> row;  row:Set(id, icon, title, reason, right, rightRole, tip)
      row.action: a click runs it instead (a row without a quest)
  DashParts.Bar(parent, role) -> bar;  bar:SetValue(0..1)
  tip = { title, lines = { text | { left, right } }, hint }
]]
local _, ns = ...
local T, S, L = Sendit.Theme, ns.Style, ns.L
local Parts = {}
ns.DashParts = Parts
local AVAILABLE = "Interface\\GossipFrame\\AvailableQuestIcon"
local READY = "Interface\\GossipFrame\\ActiveQuestIcon"
local CHECK = "Interface\\RaidFrame\\ReadyCheck-Ready"

local function ShowTip(owner, tip)
    if not tip then return end
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    GameTooltip:SetText(tip.title, 1, 0.82, 0)
    for _, line in ipairs(tip.lines or {}) do
        if type(line) == "table" then GameTooltip:AddDoubleLine(line[1], line[2], 1, 1, 1, 1, 1, 1)
        else GameTooltip:AddLine(line, 0.8, 0.8, 0.8, true) end
    end
    if tip.hint then GameTooltip:AddLine(tip.hint, 0.5, 0.8, 1, true) end
    GameTooltip:Show()
end

local function Hover(f)
    f:SetScript("OnEnter", function(self) ShowTip(self, self.tip) end)
    f:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

function Parts.Bar(parent, role)
    local bar = CreateFrame("Frame", nil, parent)
    bar:SetHeight(3)
    T.Fill(bar, "track", "BACKGROUND"):SetAllPoints()
    bar.fill = T.Fill(bar, role or "accent", "ARTWORK")
    bar.fill:SetPoint("TOPLEFT")
    bar.fill:SetPoint("BOTTOMLEFT")
    function bar:SetValue(v)
        v = math.max(0, math.min(1, v or 0))
        self.fill:SetShown(v > 0)
        self.fill:SetWidth(math.max(1, self:GetWidth() * v))
    end
    return bar
end

function Parts.Tile(parent)
    local tile = CreateFrame("Frame", nil, parent)
    tile:EnableMouse(true)
    T.Fill(tile, "panelAlt", "BACKGROUND"):SetAllPoints()
    T.Border(tile, "border")
    tile.label = T.Text(tile, "caption", "textMuted")
    tile.label:SetPoint("TOPLEFT", 12, -10)
    tile.label:SetPoint("RIGHT", -12, 0)
    tile.label:SetJustifyH("LEFT")
    tile.label:SetWordWrap(false)
    tile.value = T.Text(tile, "hero", "text")
    tile.value:SetPoint("TOPLEFT", tile.label, "BOTTOMLEFT", 0, -6)
    tile.value:SetPoint("RIGHT", -12, 0)
    tile.value:SetJustifyH("LEFT")
    tile.value:SetWordWrap(false)
    tile.sub = T.Text(tile, "small", "textDim")
    tile.sub:SetPoint("TOPLEFT", tile.value, "BOTTOMLEFT", 0, -5)
    tile.sub:SetPoint("RIGHT", -12, 0)
    tile.sub:SetJustifyH("LEFT")
    tile.sub:SetWordWrap(false)
    tile.bar = Parts.Bar(tile, "success")
    tile.bar:SetPoint("BOTTOMLEFT", 1, 1)
    tile.bar:SetPoint("BOTTOMRIGHT", -1, 1)
    Hover(tile)
    tile.hover = T.Fill(tile, "hover", "ARTWORK")
    tile.hover:SetAllPoints()
    tile.hover:Hide()
    tile:HookScript("OnEnter", function(self) self.hover:SetShown(self.onClick ~= nil) end)
    tile:HookScript("OnLeave", function(self) self.hover:Hide() end)
    tile:SetScript("OnMouseUp", function(self) if self.onClick then self.onClick() end end)
    function tile:Set(label, value, sub, fraction, tip)
        self.label:SetText(label)
        self.value:SetText(value or "–")
        self.sub:SetText(sub or "")
        self.bar:SetShown(fraction ~= nil)
        if fraction then self.bar:SetValue(fraction) end
        self.tip = tip
    end
    return tile
end

local function Reaction(reaction)
    if reaction <= 3 then return "danger" end
    if reaction == 4 then return "textDim" end
    return "success"
end

function Parts.Faction(parent, onClick)
    local row = CreateFrame("Button", nil, parent)
    row:SetHeight(44)
    T.Fill(row, "hover", "HIGHLIGHT"):SetAllPoints()
    row.name = T.Text(row, "body", "text")
    row.name:SetPoint("TOPLEFT", 8, -6)
    row.standing = T.Text(row, "small", "textDim")
    row.standing:SetPoint("TOPRIGHT", -8, -7)
    row.name:SetPoint("RIGHT", row.standing, "LEFT", -8, 0)
    row.name:SetJustifyH("LEFT")
    row.name:SetWordWrap(false)
    row.bar = Parts.Bar(row, "accent")
    row.bar:SetPoint("TOPLEFT", 8, -24)
    row.bar:SetPoint("TOPRIGHT", -8, -24)
    row.progress = T.Text(row, "small", "textDim")
    row.progress:SetPoint("TOPLEFT", row.bar, "BOTTOMLEFT", 0, -4)
    row.open = T.Text(row, "small", "textMuted")
    row.open:SetPoint("TOPRIGHT", row.bar, "BOTTOMRIGHT", 0, -4)
    row:SetScript("OnClick", function(self) onClick(self.faction) end)
    Hover(row)
    function row:Set(f, st)
        self.faction = f.id
        self.name:SetText(f.name)
        self.standing:SetText(st and st.label or L.repUnknown)
        T.Paint(self.standing, st and Reaction(st.reaction) or "textMuted")
        self.bar:SetValue(st and st.max > st.min and (st.value - st.min) / (st.max - st.min) or 0)
        self.progress:SetText(st and st.max > st.min and (S.Number(st.value - st.min) .. " / " .. S.Number(st.max - st.min)) or "")
        self.open:SetText(f.open > 0 and L.repOpen:format(S.Number(f.open), f.quests) or "")
        local lines = {}
        if st then lines[#lines + 1] = { st.label, S.Number(st.value - st.min) .. " / " .. S.Number(st.max - st.min) } end
        if f.open > 0 then lines[#lines + 1] = L.repOpen:format(S.Number(f.open), f.quests) end
        self.tip = { title = f.name, lines = lines, hint = f.quests > 0 and L.repClick or nil }
    end
    return row
end

local function Count(parent, texture)
    local icon = parent:CreateTexture(nil, "ARTWORK")
    icon:SetTexture(texture)
    icon:SetSize(14, 14)
    local text = T.Text(parent, "small", "text")
    text:SetPoint("LEFT", icon, "RIGHT", 2, 0)
    return icon, text
end

function Parts.Region(parent, onClick)
    local card = CreateFrame("Button", nil, parent)
    card:SetHeight(66)
    T.Fill(card, "panelAlt", "BACKGROUND"):SetAllPoints()
    T.Fill(card, "hover", "HIGHLIGHT"):SetAllPoints()
    T.Border(card, "border")
    card.level = T.Text(card, "caption", "textMuted")
    card.level:SetPoint("TOPRIGHT", -10, -9)
    card.name = T.Text(card, "body", "text")
    card.name:SetPoint("TOPLEFT", 10, -8)
    card.name:SetPoint("RIGHT", card.level, "LEFT", -6, 0)
    card.name:SetJustifyH("LEFT")
    card.name:SetWordWrap(false)
    card.bar = Parts.Bar(card, "success")
    card.bar:SetPoint("TOPLEFT", 10, -30)
    card.bar:SetPoint("TOPRIGHT", -10, -30)
    card.openIcon, card.openText = Count(card, AVAILABLE)
    card.openIcon:SetPoint("BOTTOMLEFT", 8, 9)
    card.readyIcon, card.readyText = Count(card, READY)
    card.count = T.Text(card, "small", "textDim")
    card.count:SetPoint("BOTTOMRIGHT", -10, 10)
    card.check = card:CreateTexture(nil, "OVERLAY")
    card.check:SetTexture(CHECK)
    card.check:SetSize(14, 14)
    card.check:SetPoint("RIGHT", card.count, "LEFT", -4, 0)
    card:SetScript("OnClick", function(self) onClick(self.key) end)
    Hover(card)
    function card:Set(r)
        self.key = r.key
        local finished = r.done >= r.total
        self.name:SetText(r.name)
        T.Paint(self.name, finished and "textMuted" or "text")
        self.level:SetText(r.low and (r.low == r.high and L.levelN:format(r.low) or L.levelRange:format(r.low, r.high)) or "")
        self.bar:SetValue(r.total > 0 and r.done / r.total or 0)
        self.openIcon:SetShown(r.open > 0)
        self.openText:SetShown(r.open > 0)
        self.openText:SetText(r.open)
        self.readyIcon:ClearAllPoints()
        if r.open > 0 then self.readyIcon:SetPoint("LEFT", self.openText, "RIGHT", 10, 0)
        else self.readyIcon:SetPoint("BOTTOMLEFT", 8, 9) end
        self.readyIcon:SetShown(r.ready > 0)
        self.readyText:SetShown(r.ready > 0)
        self.readyText:SetText(r.ready)
        self.count:SetText(r.done .. " / " .. r.total)
        self.check:SetShown(finished)
        local lines = { L.regionDone:format(r.done, r.total) }
        if r.open > 0 then lines[#lines + 1] = L.regionOpen:format(r.open) end
        if r.ready > 0 then lines[#lines + 1] = L.regionReady:format(r.ready) end
        if r.active > 0 then lines[#lines + 1] = L.regionActive:format(r.active) end
        self.tip = { title = r.name, lines = lines, hint = L.regionClick }
    end
    return card
end

function Parts.Advice(parent, onClick, onMenu)
    local row = CreateFrame("Button", nil, parent)
    row:SetHeight(40)
    row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    T.Fill(row, "hover", "HIGHLIGHT"):SetAllPoints()
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(28, 28)
    row.icon:SetPoint("LEFT", 6, 0)
    row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    row.right = T.Text(row, "small", "textDim")
    row.right:SetPoint("TOPRIGHT", -8, -7)
    row.title = T.Text(row, "body", "text")
    row.title:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", 8, 1)
    row.title:SetPoint("RIGHT", row.right, "LEFT", -6, 0)
    row.title:SetJustifyH("LEFT")
    row.title:SetWordWrap(false)
    row.reason = T.Text(row, "small", "textDim")
    row.reason:SetPoint("BOTTOMLEFT", row.icon, "BOTTOMRIGHT", 8, 1)
    row.reason:SetPoint("RIGHT", -8, 0)
    row.reason:SetJustifyH("LEFT")
    row.reason:SetWordWrap(false)
    row:SetScript("OnClick", function(self, button)
        if self.action then self.action() return end
        if not self.quest then return end
        if button == "RightButton" then onMenu(self.quest) else onClick(self.quest) end
    end)
    Hover(row)
    function row:Set(id, icon, title, reason, right, rightRole, tip)
        self.quest = id
        self.icon:SetTexture(icon)
        self.title:SetText(title)
        self.reason:SetText(reason or "")
        self.right:SetText(right or "")
        T.Paint(self.right, rightRole or "textDim")
        self.tip = tip
    end
    return row
end

function Parts.Spinner(parent, size)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(size, size)
    local dots, n = {}, 8
    for i = 1, n do
        local a = (i - 1) / n * 2 * math.pi
        local dot = T.Circle(f, "accent", math.max(3, math.floor(size / 7)), "ARTWORK")
        dot:SetPoint("CENTER", math.cos(a) * size * 0.4, math.sin(a) * size * 0.4)
        dots[i] = dot
    end
    local t = 0
    f:SetScript("OnUpdate", function(_, elapsed)
        t = (t + elapsed * 10) % n
        for i, dot in ipairs(dots) do
            local behind = (math.floor(t) - i) % n
            T.Paint(dot, "accent", 1 - behind / n * 0.85)
        end
    end)
    return f
end
