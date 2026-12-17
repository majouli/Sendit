--[[
  SystemPerf: the System page's performance view, a task manager of the loaded addons (Profiler). On top four tiles -
  frame rate, latency, the addons' share of each frame, their memory - each with its last minute as bars. Below a
  search and "only Sendit", then one row per addon: name (Sendit's marked), CPU now (ms a frame and its share), peak,
  stutters (frames over 50 ms since start) and memory, a column header click sorts (again: the other way). Each value
  cell warms with its value, high values yellow, too high red (Profiler.LIMITS); the tooltip has every measure.
  It measures only while shown and not paused: a pass every second, PER_FRAME addons a frame, the memory counted
  every MEMORY seconds in a frame of its own (with 150 addons all at once ran too long).
  SystemPerf.Build(parent) -> view;  view:Refresh() (texts)
]]
local _, ns = ...
local T, W, L, Profiler = ns.Theme, ns.Widgets, ns.L, ns.Profiler
local SystemPerf = {}
ns.SystemPerf = SystemPerf

local TICK, MEMORY = 1, 15              -- seconds between passes, between memory counts
local PER_FRAME = 25                    -- addons measured a frame (all at once ran too long with 150 addons)
local TILE_H, BARS, ROW_H, HEAD_H = 66, 30, 22, 24
local COLUMNS = {                       -- key, header, width, sort value, the cell's text, heat kind
    { key = "cpu", head = "SYS_COL_CPU", w = 70, kind = "cpu" },
    { key = "share", head = "SYS_COL_SHARE", w = 60, kind = "cpu" },
    { key = "peak", head = "SYS_COL_PEAK", w = 72 },
    { key = "spikes", head = "SYS_COL_SPIKES", w = 62, kind = "spikes" },
    { key = "mem", head = "SYS_COL_MEM", w = 78, kind = "mem" },
}

-- as many decimals as fit the column: 0.42 ms, 26.1 ms, 270 ms
local function Ms(v)
    if not v then return "-" end
    if v >= 100 then return ("%d ms"):format(math.floor(v + 0.5)) end
    if v >= 10 then return ("%.1f ms"):format(v) end
    return ("%.2f ms"):format(v)
end
local function Pct(v) return v and ("%.1f %%"):format(v) or "-" end
local function Mem(kb)
    if not kb then return "-" end
    if kb >= 1024 then return ("%.1f MB"):format(kb / 1024) end
    return ("%d KB"):format(math.floor(kb + 0.5))
end

local function Value(r, key)
    if key == "spikes" then return r.over[50] end
    if key == "name" then return r.title:lower() end
    return r[key]
end

local CELL = {
    cpu = function(r) return Ms(r.cpu) end,
    share = function(r) return Pct(r.share) end,
    peak = function(r) return Ms(r.peak) end,
    spikes = function(r) return r.over[50] and tostring(math.floor(r.over[50])) or "-" end,
    mem = function(r) return Mem(r.mem) end,
}

-- a value cell's warmth: faint yellow rising with the value, yellow when high, red when too high
local function Warm(cell, kind, value)
    local level, heat = Profiler.Level(kind, value), Profiler.Heat(kind, value)
    if heat <= 0 then
        cell.heat:Hide()
        T.Paint(cell.text, "textDim")
        return
    end
    cell.heat:Show()
    T.Paint(cell.heat, level == 2 and "danger" or "warning", level == 2 and 0.42 or level == 1 and 0.26 or 0.05 + heat * 0.14)
    T.Paint(cell.text, level == 2 and "danger" or level == 1 and "warning" or "text")
end

local function Tile(parent)
    local t = CreateFrame("Frame", nil, parent)
    t:SetHeight(TILE_H)
    T.Fill(t, "panelAlt", "BACKGROUND"):SetAllPoints()
    T.Border(t, "border")
    t.label = T.Text(t, "caption", "textMuted")
    t.label:SetPoint("TOPLEFT", 10, -8)
    t.value = T.Text(t, "title", "text")
    t.value:SetPoint("TOPLEFT", t.label, "BOTTOMLEFT", 0, -3)
    t.sub = T.Text(t, "caption", "textDim")
    t.sub:SetPoint("LEFT", t.value, "RIGHT", 6, -1)
    t.bars = {}
    for i = 1, BARS do
        local b = T.Fill(t, "accent", "ARTWORK", 0, 0.5)
        b:SetWidth(3)
        b:SetPoint("BOTTOMLEFT", 10 + (i - 1) * 4, 6)
        b:SetHeight(1)
        t.bars[i] = b
    end
    -- the last minute: one bar a sample, the newest right; role by its level
    function t:Plot(values, kind, top)
        local n = #values
        for i = 1, BARS do
            local v = values[n - BARS + i]
            local bar = self.bars[i]
            bar:SetShown(v ~= nil and v > 0)
            if v and v > 0 then
                bar:SetHeight(math.max(1, math.min(16, v / top * 16)))
                local level = kind and Profiler.Level(kind, v) or 0
                T.Paint(bar, level == 2 and "danger" or level == 1 and "warning" or "accent", 0.55)
            end
        end
    end
    return t
end

local function Cell(row, x, w)
    local c = CreateFrame("Frame", nil, row)
    c:SetPoint("TOPRIGHT", -x, 0)
    c:SetSize(w, ROW_H)
    c.heat = T.Fill(c, "warning", "BACKGROUND", 1)
    c.heat:SetPoint("TOPLEFT", 1, -1)
    c.heat:SetPoint("BOTTOMRIGHT", -1, 1)
    c.text = T.Text(c, "small", "textDim")
    c.text:SetPoint("RIGHT", -6, 0)
    c.text:SetJustifyH("RIGHT")
    return c
end

local function Tip(row)
    local r = row.data
    if not r then return end
    GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
    GameTooltip:SetText(r.title, T.Color("text"))
    local dr, dg, db = T.Color("textDim")
    if r.title ~= r.name then GameTooltip:AddLine(r.name, dr, dg, db) end
    if r.cpu then
        local more = Profiler.Details(r.name)  -- only for this addon, now
        GameTooltip:AddDoubleLine(L.SYS_TIP_NOW, Ms(r.cpu) .. "  (" .. Pct(r.share) .. ")", dr, dg, db, T.Color("text"))
        GameTooltip:AddDoubleLine(L.SYS_TIP_SESSION, Ms(more.session), dr, dg, db, T.Color("text"))
        GameTooltip:AddDoubleLine(L.SYS_TIP_BOSS, Ms(more.boss), dr, dg, db, T.Color("text"))
        GameTooltip:AddDoubleLine(L.SYS_TIP_PEAK, Ms(r.peak), dr, dg, db, T.Color("text"))
        for _, ms in ipairs({ 5, 50, 100, 500 }) do
            local n = more.over[ms]
            GameTooltip:AddDoubleLine(L.SYS_TIP_OVER:format(ms), n and tostring(math.floor(n)) or "-",
                dr, dg, db, T.Color(ms >= 50 and (n or 0) > 0 and "warning" or "text"))
        end
    end
    if r.mem then GameTooltip:AddDoubleLine(L.SYS_TIP_MEM, Mem(r.mem), dr, dg, db, T.Color("text")) end
    GameTooltip:Show()
end

local function Row(parent)
    local row = CreateFrame("Button", nil, parent)
    row:SetHeight(ROW_H)
    T.Fill(row, "hover", "HIGHLIGHT"):SetAllPoints()
    row.zebra = T.Fill(row, "panelAlt", "BACKGROUND")
    row.zebra:SetAllPoints()
    row.mark = T.Fill(row, "accent", "ARTWORK")  -- one of Sendit's
    row.mark:SetWidth(2)
    row.mark:SetPoint("TOPLEFT")
    row.mark:SetPoint("BOTTOMLEFT")
    row.cells = {}
    local x = 0
    for i = #COLUMNS, 1, -1 do
        row.cells[COLUMNS[i].key] = Cell(row, x, COLUMNS[i].w)
        x = x + COLUMNS[i].w
    end
    row.name = T.Text(row, "label", "text")
    row.name:SetPoint("LEFT", 10, 0)
    row.name:SetPoint("RIGHT", row, "RIGHT", -x - 8, 0)
    row.name:SetJustifyH("LEFT")
    row.name:SetWordWrap(false)
    row:SetScript("OnEnter", function(self)
        parent.hovered = self
        Tip(self)
    end)
    row:SetScript("OnLeave", function(self)
        if parent.hovered == self then parent.hovered = nil end
        GameTooltip:Hide()
    end)
    return row
end

function SystemPerf.Build(parent)
    local view = CreateFrame("Frame", nil, parent)
    local tiles = {}
    for i = 1, 4 do
        local t = Tile(view)
        t:SetPoint("TOPLEFT", (i - 1) * 0.25, 0)  -- placed in Layout (width known)
        tiles[i] = t
    end
    local onlySendit, query, sortKey, desc = false, nil, "cpu", true
    local sample, rows = nil, {}

    local search = W.Search(view, "", function(text)
        query = text ~= "" and text:lower() or nil
        view:Paint()
    end)
    search:SetPoint("TOPLEFT", 0, -(TILE_H + 12))
    search:SetWidth(200)
    local only = W.Check(view, function(self, on)
        onlySendit = on
        self:Set(on)
        view:Paint()
    end)
    only:SetPoint("LEFT", search, "RIGHT", 14, 0)
    only:Set(false)
    local onlyText = T.Text(view, "label", "text")
    onlyText:SetPoint("LEFT", only, "RIGHT", 8, 0)
    local paused = false
    local pause = W.Check(view, function(self, on)  -- the values stand still to be read
        paused = on
        self:Set(on)
        view:Refresh()
    end)
    pause:SetPoint("LEFT", onlyText, "RIGHT", 18, 0)
    pause:Set(false)
    local pauseText = T.Text(view, "label", "text")
    pauseText:SetPoint("LEFT", pause, "RIGHT", 8, 0)
    local note = T.Text(view, "caption", "textMuted")
    note:SetPoint("TOPRIGHT", view, "TOPRIGHT", 0, -(TILE_H + 12 + 9))
    note:SetJustifyH("RIGHT")

    local head = CreateFrame("Frame", nil, view)
    head:SetPoint("TOPLEFT", search, "BOTTOMLEFT", 0, -10)
    head:SetPoint("RIGHT", view, "RIGHT", 0, 0)
    head:SetHeight(HEAD_H)
    T.Fill(head, "panelAlt", "BACKGROUND"):SetAllPoints()
    local rule = T.Fill(head, "divider", "ARTWORK")
    rule:SetHeight(1)
    rule:SetPoint("BOTTOMLEFT")
    rule:SetPoint("BOTTOMRIGHT")
    local heads = {}
    local function Head(key, x, w, justify)
        local b = CreateFrame("Button", nil, head)
        b:SetHeight(HEAD_H)
        if w then
            b:SetPoint("TOPRIGHT", -x, 0)
            b:SetWidth(w)
        else
            b:SetPoint("TOPLEFT", 0, 0)
            b:SetPoint("TOPRIGHT", head, "TOPRIGHT", -x, 0)
        end
        T.Fill(b, "hover", "HIGHLIGHT"):SetAllPoints()
        b.text = T.Text(b, "caption", "textMuted")
        if justify == "LEFT" then b.text:SetPoint("LEFT", 10, 0) else b.text:SetPoint("RIGHT", -6, 0) end
        b.arrow = W.Chevron(b, "accent", "down")
        b.arrow:SetPoint("RIGHT", b.text, "LEFT", -4, 0)
        b:SetScript("OnClick", function()
            if sortKey == key then desc = not desc else sortKey, desc = key, key ~= "name" end
            view:Paint()
        end)
        heads[key] = b
        return b
    end
    local x = 0
    for i = #COLUMNS, 1, -1 do
        Head(COLUMNS[i].key, x, COLUMNS[i].w)
        x = x + COLUMNS[i].w
    end
    Head("name", x, nil, "LEFT")

    local list = W.ScrollArea(view)
    list:SetPoint("TOPLEFT", head, "BOTTOMLEFT", 0, 0)
    list:SetPoint("BOTTOMRIGHT", view, "BOTTOMRIGHT", 0, 0)

    function view:Layout()
        local w = self:GetWidth() or 0
        if w <= 0 then return end
        local tw = (w - 3 * 8) / 4
        for i, t in ipairs(tiles) do
            t:ClearAllPoints()
            t:SetPoint("TOPLEFT", (i - 1) * (tw + 8), 0)
            t:SetWidth(tw)
        end
    end
    view:SetScript("OnSizeChanged", function() view:Layout() end)

    -- the tiles: the totals and their last minute
    function view:PaintTiles()
        local t = sample and sample.total or {}
        tiles[1].value:SetText(t.fps and ("%d"):format(t.fps) or "-")
        tiles[1].sub:SetText("FPS")
        tiles[1]:Plot(Profiler.History("fps"), nil, 144)
        tiles[2].value:SetText(t.world and ("%d"):format(t.world) or "-")
        tiles[2].sub:SetText(t.home and L.SYS_HOME:format(t.home) or "")
        for _, b in ipairs(tiles[2].bars) do b:Hide() end
        tiles[3].value:SetText(Pct(t.share))
        tiles[3].sub:SetText(t.cpu and Ms(t.cpu) or "")
        tiles[3]:Plot(Profiler.History("share"), nil, 100)
        T.Paint(tiles[3].value, (t.share or 0) >= 50 and "danger" or (t.share or 0) >= 25 and "warning" or "text")
        tiles[4].value:SetText(Mem(t.mem))
        tiles[4].sub:SetText("")
        local top = 0
        for _, v in ipairs(Profiler.History("mem")) do top = math.max(top, v or 0) end
        tiles[4]:Plot(Profiler.History("mem"), nil, math.max(1, top))
    end

    -- the rows: filtered, sorted, each cell warmed by its value
    function view:Paint()
        self:PaintTiles()
        local shown = {}
        for _, r in ipairs(sample and sample.rows or {}) do
            if (not onlySendit or r.sendit) and (not query or r.title:lower():find(query, 1, true) or r.name:lower():find(query, 1, true)) then
                shown[#shown + 1] = r
            end
        end
        table.sort(shown, function(a, b)
            local va, vb = Value(a, sortKey) or -1, Value(b, sortKey) or -1
            if va == vb then return a.title:lower() < b.title:lower() end
            if desc then return va > vb end
            return va < vb
        end)
        local content = list.content
        for i, r in ipairs(shown) do
            local row = rows[i] or Row(content)
            rows[i] = row
            row.data = r
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 0, -(i - 1) * ROW_H)
            row:SetPoint("RIGHT", content, "RIGHT", 0, 0)
            row.zebra:SetShown(i % 2 == 0)
            row.mark:SetShown(r.sendit)
            row.name:SetText(r.title)
            T.Paint(row.name, r.sendit and "accent" or "text")
            for _, col in ipairs(COLUMNS) do
                local cell = row.cells[col.key]
                cell.text:SetText(CELL[col.key](r))
                Warm(cell, col.kind, Value(r, col.key))
            end
            row:Show()
        end
        for i = #shown + 1, #rows do rows[i]:Hide() end
        content:SetHeight(math.max(1, #shown * ROW_H))
        for key, b in pairs(heads) do
            b.arrow:SetShown(key == sortKey)
            b.arrow:Point(desc and "down" or "up")
            T.Paint(b.text, key == sortKey and "accent" or "textMuted")
        end
        local hovered = content.hovered  -- its tooltip follows the new values
        if hovered and hovered:IsShown() and hovered.data then Tip(hovered) end
    end

    function view:Refresh()
        tiles[1].label:SetText(L.SYS_FPS:upper())
        tiles[2].label:SetText(L.SYS_LATENCY:upper())
        tiles[3].label:SetText(L.SYS_ADDON_CPU:upper())
        tiles[4].label:SetText(L.SYS_ADDON_MEM:upper())
        search.hint:SetText(L.SYS_SEARCH)
        onlyText:SetText(L.SYS_ONLY_SENDIT)
        pauseText:SetText(L.SYS_PAUSE)
        heads.name.text:SetText(L.SYS_COL_ADDON:upper())
        for _, col in ipairs(COLUMNS) do heads[col.key].text:SetText(L[col.head]:upper()) end
        local has = Profiler.Has()
        note:SetText(not has.cpu and L.SYS_NO_CPU or "")  -- only when it matters (it shares the line)
        T.Paint(note, "warning")
        T.Paint(pauseText, paused and "warning" or "text")
        self:Paint()
    end

    -- measures only while shown and not paused: a pass a few addons a frame, the memory in a frame of its own
    local sinceTick, sinceMem, pass = TICK, MEMORY, nil
    view:SetScript("OnShow", function() sinceTick, sinceMem, pass = TICK, MEMORY, nil end)
    view:SetScript("OnUpdate", function(_, elapsed)
        if paused then return end
        sinceTick, sinceMem = sinceTick + elapsed, sinceMem + elapsed
        if pass then
            if pass:Step(PER_FRAME) then
                sample, pass = pass.result, nil
                view:Paint()
            end
            return
        end
        if sinceMem >= MEMORY then
            sinceMem = 0
            Profiler.CountMemory()
            return
        end
        if sinceTick >= TICK then
            sinceTick = 0
            pass = Profiler.Pass()
        end
    end)
    return view
end
