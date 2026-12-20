--[[
  InstanceList: the map window's list of instances - a search over names, bosses, items and quests
  (InstanceFilter), filter pills below it, then the dungeons and the raids as sections that fold (a click on the
  heading; a search opens the ones it finds in, a click folds one again for that search).
  A row: the dot where the player is, the name, a coin while it still gives Reals today and its level range in
  fixed columns on the right; under the name what the search found there (a boss, the items - the first in its
  quality colour, "+n" more -, a quest). A click opens the instance (and the boss the search found, or the first
  item's boss); a modified click on a row with items links the first; hovering: the item, else the full name, levels
  and Reals. Enter in the search picks the first row found; the search runs DELAY s after the last key.
  InstanceList.Create(parent, store, onPick) -> list (a frame; place it)   onPick(id, npc | nil)
    store (account): store.listClosed = { dungeons | raids = true } folded, store.listFilters = { level | reals | quests = true }
  list:Build() after the instances, the language or what the filters read changed;  list:Paint(current) the row shown
  list.search, list.filterBar (the pills' row), list.heads[1] (the dungeons' heading): what the tour points at
]]
local _, ns = ...
local T, W = Sendit.Theme, Sendit.Widgets
local L = ns.L
local InstanceList = {}
ns.InstanceList = InstanceList

local PAD, SEARCH, PILL, GAP = 10, 26, 22, 6   -- the edge, the search's and the pills' heights, between them
local ROW, ROW_FOUND, HEAD = 26, 40, 28           -- a row, one with what the search found, a section's heading
local LEVELS, COIN, NAME_X = 34, 10, 22           -- the level column, the coin, where the name starts
local DELAY = 0.15
local SECTION = { [false] = "dungeons", [true] = "raids" }

local facts = setmetatable({ Item = function(match, item) return ns.RunSearch.Item(match, item) end },
    { __index = function(_, k) return ns.InstanceFacts[k] end })

local function Levels(e)
    if not e.min or e.min <= 0 then return "" end
    if not e.max or e.max <= e.min then return tostring(e.min) end
    return e.min .. "–" .. e.max
end

local function ItemText(item)
    local ok, name, _, quality = pcall((C_Item or {}).GetItemInfo, item)
    if not (ok and name) then return nil end
    local ok2, _, _, _, hex = pcall((C_Item or {}).GetItemQualityColor, quality or 1)
    return (ok2 and hex) and ("|c" .. hex .. name .. "|r") or name
end

local Methods = {}

local function Pill(list, key)
    local b = CreateFrame("Button", nil, list)
    b:SetHeight(PILL)
    b.bg = T.Fill(b, "panelAlt", "BACKGROUND")
    b.bg:SetAllPoints()
    b.edges = T.Border(b, "border")
    T.Fill(b, "hover", "HIGHLIGHT"):SetAllPoints()
    b.text = T.Text(b, "caption", "textDim")
    b.text:SetPoint("LEFT", 4, 0)
    b.text:SetPoint("RIGHT", -4, 0)
    b.text:SetJustifyH("CENTER")
    b.text:SetWordWrap(false)
    b.key = key
    b:SetScript("OnClick", function()
        list.filters[key] = not list.filters[key] or nil
        list:Build()
    end)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:SetText(L["filter_" .. key .. "Tip"], 1, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return b
end

local function Heading(list, raid)
    local h = CreateFrame("Button", nil, list.scroll.content)
    h:SetHeight(HEAD)
    h.chevron = W.Chevron(h, "textMuted", "down")
    h.chevron:SetPoint("LEFT", PAD + 2, 0)
    h.text = T.Text(h, "small", "textMuted")
    h.text:SetPoint("LEFT", NAME_X, 0)
    h.count = T.Text(h, "caption", "textMuted")
    h.count:SetPoint("RIGHT", -PAD, 0)
    h:SetScript("OnEnter", function(self) T.Paint(self.text, "text") end)
    h:SetScript("OnLeave", function(self) T.Paint(self.text, "textMuted") end)
    h:SetScript("OnClick", function()
        local key = SECTION[raid]
        if list.open[key] then
            list.closed[key], list.quiet[key] = true, true
        else
            list.closed[key], list.quiet[key] = nil, nil
        end
        list:Build()
    end)
    return h
end

-- the row's tooltip: the item found, else the instance (its full name, levels, Reals today)
local function RowTip(row)
    GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
    local found = row.found
    if found.items then
        GameTooltip:SetItemByID(found.items[1].item)
    else
        local e = found.entry
        GameTooltip:SetText(e.name, 1, 1, 1)
        if Levels(e) ~= "" then GameTooltip:AddLine(L.listLevels:format(Levels(e)), T.Color("textDim")) end
        local left, worth = ns.InstanceFacts.Reals(e.id)
        if worth > 0 then GameTooltip:AddLine(L.runRealsTip:format(left, worth), T.Color("accent")) end
    end
    GameTooltip:Show()
end

local function Row(list)
    local row = CreateFrame("Button", nil, list.scroll.content)
    row.sel = T.Fill(row, "selected", "BACKGROUND")
    row.sel:SetAllPoints()
    row.bar = T.Fill(row, "accent", "ARTWORK")
    row.bar:SetPoint("TOPLEFT")
    row.bar:SetPoint("BOTTOMLEFT")
    row.bar:SetWidth(2)
    T.Fill(row, "hover", "HIGHLIGHT"):SetAllPoints()
    row.here = T.Circle(row, "accent", 6, "ARTWORK")
    row.lvl = T.Text(row, "caption", "textMuted")
    row.lvl:SetJustifyH("RIGHT")
    row.lvl:SetWidth(LEVELS)
    row.coin = row:CreateTexture(nil, "ARTWORK")
    row.coin:SetSize(COIN, COIN)
    row.coin:SetTexture(ns.Reals.ICON)
    row.coin:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    row.text = T.Text(row, "label", "text")
    row.text:SetJustifyH("LEFT")
    row.text:SetWordWrap(false)
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(12, 12)
    row.sub = T.Text(row, "caption", "textDim")
    row.sub:SetJustifyH("LEFT")
    row.sub:SetWordWrap(false)
    row:SetScript("OnClick", function(self)
        local items = self.found.items
        if items and IsModifiedClick() then return ns.LootCells.Click(items[1].item) end
        list.search:ClearFocus()
        list.onPick(self.id, self.found.boss and self.found.boss.npc or items and items[1].npc or nil)
    end)
    row:SetScript("OnEnter", RowTip)
    row:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return row
end

-- what the search found, shown under the name: its picture set, its text returned
local function Found(row, found)
    local icon = row.icon
    icon:SetTexCoord(0, 1, 0, 1)
    if found.boss then
        Sendit.Glyphs.Set(icon, "skull", "textMuted")
        return found.boss.name
    elseif found.items then
        local first = found.items[1].item
        local ok, file = pcall((C_Item or {}).GetItemIconByID, first)
        T.Own(icon)
        icon:SetTexture(ok and file or 134400)
        icon:SetVertexColor(1, 1, 1, 1)
        icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        local text = ItemText(first) or ("#" .. first)
        if #found.items > 1 then text = text .. "  " .. L.listMore:format(#found.items - 1) end
        return text
    end
    Sendit.Glyphs.Set(icon, "quest", "textMuted")
    return found.quest
end

-- a row filled and laid out for its instance (and what the search found in it) -> y below it
local function Fill(row, found, y)
    local e = found.entry
    row.found, row.id = found, e.id
    local sub = (found.boss or found.items or found.quest) and Found(row, found) or nil
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", 0, -y)
    row:SetPoint("RIGHT")
    row:SetHeight(sub and ROW_FOUND or ROW)
    local lift = sub and 7 or 0
    row.lvl:ClearAllPoints()
    row.lvl:SetPoint("RIGHT", -PAD, lift)
    row.lvl:SetText(Levels(e))
    row.coin:ClearAllPoints()
    row.coin:SetPoint("RIGHT", -(PAD + LEVELS + 4), lift)
    row.coin:SetShown(ns.InstanceFacts.Reals(e.id) > 0)
    row.here:ClearAllPoints()
    row.here:SetPoint("LEFT", PAD, lift)
    row.text:ClearAllPoints()
    row.text:SetPoint("LEFT", NAME_X, lift)
    row.text:SetPoint("RIGHT", -(PAD + LEVELS + 4 + COIN + 6), lift)
    row.text:SetText(e.name)
    row.icon:SetShown(sub ~= nil)
    row.sub:SetShown(sub ~= nil)
    if sub then
        row.icon:ClearAllPoints()
        row.icon:SetPoint("LEFT", NAME_X, -9)
        row.sub:ClearAllPoints()
        row.sub:SetPoint("LEFT", row.icon, "RIGHT", 5, 0)
        row.sub:SetPoint("RIGHT", -PAD, -9)
        row.sub:SetText(sub)
    end
    row:Show()
    return y + row:GetHeight()
end

function Methods:Build()
    self.pending = nil
    local query = self.search:GetText() or ""
    if query ~= self.lastQuery then
        if query == "" or (self.lastQuery or "") == "" then wipe(self.quiet) end
        self.lastQuery = query
    end
    self.search.hint:SetText(L.listSearch)
    local x, width = PAD, (self:GetWidth() - 2 * PAD - GAP * (#self.pills - 1)) / #self.pills
    for _, p in ipairs(self.pills) do
        local on = self.filters[p.key]
        p:ClearAllPoints()
        p:SetPoint("TOPLEFT", x, -PAD - SEARCH - GAP)
        p:SetWidth(width)
        x = x + width + GAP
        p.text:SetText(L["filter_" .. p.key])
        T.Paint(p.text, on and "accent" or "textDim")
        T.Paint(p.bg, on and "selected" or "panelAlt")
        for _, edge in ipairs(p.edges) do T.Paint(edge, on and "accent" or "border", on and 0.6 or nil) end
    end
    local searching = query:find("%S") ~= nil
    local active = ns.InstanceFilter.Active(query, self.filters)
    local sections = ns.InstanceFilter.Apply(ns.Catalog.List(), query, self.filters, facts)
    local y, r, any = 0, 0, false
    self.first = nil
    for i, s in ipairs(sections) do
        local key = SECTION[s.raid]
        local h = self.heads[i] or Heading(self, s.raid)
        self.heads[i] = h
        local shown = not active or #s.rows > 0
        h:SetShown(shown)
        if shown then
            self.open[key] = not self.closed[key] or (searching and not self.quiet[key])
            h:ClearAllPoints()
            h:SetPoint("TOPLEFT", 0, -y)
            h:SetPoint("RIGHT")
            h.text:SetText((s.raid and L.raids or L.dungeons):upper())
            h.count:SetText(#s.rows)
            h.chevron:Point(self.open[key] and "down" or "right")
            y = y + HEAD
            if self.open[key] then
                for _, found in ipairs(s.rows) do
                    r = r + 1
                    local f = self.rows[r] or Row(self)
                    self.rows[r] = f
                    y = Fill(f, found, y)
                    self.first = self.first or f
                end
                y = y + 6
            end
        end
        any = any or #s.rows > 0
    end
    for i = r + 1, #self.rows do self.rows[i]:Hide() end
    self.empty:SetShown(not any)
    self.empty.text:SetText(L.listEmpty)
    self.reset:SetLabel(L.listReset)
    self.scroll.content:SetHeight(y + PAD)
    self:Paint(self.current)
end

-- the search typed: built once the keys rest
function Methods:Soon()
    local token = {}
    self.pending = token
    C_Timer.After(DELAY, function() if self.pending == token then self:Build() end end)
end

function Methods:Paint(current)
    self.current = current
    local here = ns.Catalog.Here()
    for _, row in ipairs(self.rows) do
        if row:IsShown() then
            local on = row.id == current
            row.sel:SetShown(on)
            row.bar:SetShown(on)
            row.here:SetShown(row.id == here)
            T.Paint(row.text, on and "accent" or "text")
        end
    end
end

function InstanceList.Create(parent, store, onPick)
    local list = CreateFrame("Frame", nil, parent)
    for k, f in pairs(Methods) do list[k] = f end
    store.listClosed = store.listClosed or {}
    store.listFilters = store.listFilters or {}
    list.closed, list.filters, list.quiet, list.open = store.listClosed, store.listFilters, {}, {}
    list.onPick, list.rows, list.heads = onPick, {}, {}

    list.search = W.Search(list, L.listSearch, function() list:Soon() end)
    list.search:SetHeight(SEARCH)
    list.search:SetTextInsets(10, SEARCH, 0, 0)  -- the text stops before the clear button
    list.search:SetPoint("TOPLEFT", PAD, -PAD)
    list.search:SetPoint("TOPRIGHT", -PAD, -PAD)
    list.search:SetScript("OnEnterPressed", function(self)
        self:ClearFocus()
        if list.pending then list:Build() end
        if list.first then list.first:Click() end
    end)
    list.search:SetScript("OnEscapePressed", function(self)
        if self:GetText() ~= "" then self:SetText("") else self:ClearFocus() end
    end)
    list.clear = W.Close(list.search, function() list.search:SetText("") end)
    list.clear:SetSize(SEARCH, SEARCH)
    list.clear:SetPoint("RIGHT")
    list.search:HookScript("OnTextChanged", function(self) list.clear:SetShown(self:GetText() ~= "") end)
    list.clear:Hide()

    list.pills = {}
    for _, key in ipairs(ns.InstanceFilter.FILTERS) do list.pills[#list.pills + 1] = Pill(list, key) end
    list.filterBar = CreateFrame("Frame", nil, list)  -- the pills' row as one (the tour points at it)
    list.filterBar:SetPoint("TOPLEFT", PAD, -PAD - SEARCH - GAP)
    list.filterBar:SetPoint("TOPRIGHT", -PAD, -PAD - SEARCH - GAP)
    list.filterBar:SetHeight(PILL)

    list.scroll = W.ScrollArea(list)
    list.scroll:SetPoint("TOPLEFT", 0, -PAD - SEARCH - GAP - PILL - PAD)
    list.scroll:SetPoint("BOTTOMRIGHT")

    list.empty = CreateFrame("Frame", nil, list)
    list.empty:SetPoint("TOPLEFT", list.scroll, "TOPLEFT", PAD, -24)
    list.empty:SetPoint("TOPRIGHT", list.scroll, "TOPRIGHT", -PAD, -24)
    list.empty:SetHeight(70)
    list.empty.text = T.Text(list.empty, "label", "textMuted")
    list.empty.text:SetPoint("TOP")
    list.reset = W.Button(list.empty, L.listReset, function()
        list.search:SetText("")
        wipe(list.filters)
        list:Build()
    end)
    list.reset:SetPoint("TOP", list.empty.text, "BOTTOM", 0, -12)
    list.empty:Hide()

    ns.Reals.OnChange(function() if list:IsVisible() then list:Build() end end)
    ns.RunSearch.OnItem(function()  -- an item asked for arrived: the search may find it now
        if list:IsVisible() and (list.search:GetText() or ""):find("%S") then list:Soon() end
    end)
    return list
end
