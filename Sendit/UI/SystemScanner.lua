--[[
  SystemScanner: the System page's addon scanner (Scanner). On top a search, a rubric to filter by ("who does something
  in the tooltip?") and the cog (what is noted and shown). Left every installed addon - its rubrics as small icons,
  a red mark when it overwrites a game function (taint), one switched off greyed. Right the one picked: who made it,
  what it costs now (Profiler), on / off for the next reload (and "reload" once one was switched), then each rubric it
  touches - icon, name, how often - with what exactly (events, hooks, filters, queries ...), most first; a rubric's
  head unfolds all. A rubric built on events has a switch (all its events of this addon off / on) and each event
  line a click (that one); the others say they go only with the whole addon. Without the scout running: what to do.
  SystemScanner.Build(parent) -> view;  view:Refresh()
]]
local _, ns = ...
local T, W, L, Scanner, Profiler = ns.Theme, ns.Widgets, ns.L, ns.Scanner, ns.Profiler
local SystemScanner = {}
ns.SystemScanner = SystemScanner

local LIST_W, ROW_H, ICON, ICONS = 230, 38, 13, 8
local SHOWN = 8              -- details a folded rubric shows
local GEAR = "Interface\\Buttons\\UI-OptionsButton"

local function Mem(kb)
    if not kb then return "-" end
    if kb >= 1024 then return ("%.1f MB"):format(kb / 1024) end
    return ("%d KB"):format(math.floor(kb + 0.5))
end

local RUBRIC = {}
for _, r in ipairs(Scanner.RUBRICS) do RUBRIC[r.key] = r end

local function ListRow(parent, onClick)
    local r = CreateFrame("Button", nil, parent)
    r:SetHeight(ROW_H)
    r.sel = T.Fill(r, "selected", "BACKGROUND")
    r.sel:SetAllPoints()
    T.Fill(r, "hover", "HIGHLIGHT"):SetAllPoints()
    r.mark = T.Fill(r, "accent", "ARTWORK")
    r.mark:SetWidth(2)
    r.mark:SetPoint("TOPLEFT")
    r.mark:SetPoint("BOTTOMLEFT")
    r.danger = T.Circle(r, "danger", 7, "OVERLAY")
    r.danger:SetPoint("TOPRIGHT", -8, -8)
    r.title = T.Text(r, "label", "text")
    r.title:SetPoint("TOPLEFT", 10, -5)
    r.title:SetPoint("TOPRIGHT", -20, -5)
    r.title:SetJustifyH("LEFT")
    r.title:SetWordWrap(false)
    r.icons = {}
    for i = 1, ICONS do
        local tex = r:CreateTexture(nil, "ARTWORK")
        tex:SetSize(ICON, ICON)
        tex:SetPoint("BOTTOMLEFT", 10 + (i - 1) * (ICON + 3), 5)
        tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        r.icons[i] = tex
    end
    r.more = T.Text(r, "caption", "textMuted")
    r.more:SetPoint("LEFT", r.icons[ICONS], "RIGHT", 4, 0)
    r:SetScript("OnClick", onClick)
    return r
end

-- a rubric in the detail: its head (icon, name, count; a click unfolds) and its details
local function Block(parent)
    local b = CreateFrame("Frame", nil, parent)
    b.head = CreateFrame("Button", nil, b)
    b.head:SetPoint("TOPLEFT")
    b.head:SetPoint("TOPRIGHT")
    b.head:SetHeight(24)
    T.Fill(b.head, "panelAlt", "BACKGROUND"):SetAllPoints()
    T.Fill(b.head, "hover", "HIGHLIGHT"):SetAllPoints()
    b.bar = T.Fill(b.head, "accent", "ARTWORK")
    b.bar:SetWidth(3)
    b.bar:SetPoint("TOPLEFT")
    b.bar:SetPoint("BOTTOMLEFT")
    b.icon = b.head:CreateTexture(nil, "ARTWORK")
    b.icon:SetSize(16, 16)
    b.icon:SetPoint("LEFT", 10, 0)
    b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    b.label = T.Text(b.head, "label", "text")
    b.label:SetPoint("LEFT", b.icon, "RIGHT", 8, 0)
    b.count = T.Text(b.head, "caption", "textMuted")
    b.count:SetPoint("RIGHT", -24, 0)
    b.chevron = W.Chevron(b.head, "textMuted", "down")
    b.chevron:SetPoint("RIGHT", -10, 0)
    -- every event of the rubric for this addon on / off; or why it cannot be
    b.switch = W.Switch(b.head, function() return b.allOn end, function(on) if b.setAll then b.setAll(on) end end, true)
    b.switch:SetPoint("RIGHT", b.count, "LEFT", -12, 0)
    b.fixed = T.Text(b.head, "caption", "textMuted")
    b.fixed:SetPoint("RIGHT", b.count, "LEFT", -12, 0)
    b.rows = {}
    b.more = T.Text(b, "small", "textMuted")
    return b
end

-- a detail line; an event a click switches off / on for this addon
local function Line(parent)
    local l = CreateFrame("Button", nil, parent)
    l:SetHeight(15)
    l.hover = T.Fill(l, "hover", "HIGHLIGHT")
    l.hover:SetAllPoints()
    l.text = T.Text(l, "small", "textDim")
    l.text:SetPoint("LEFT", 0, 0)
    l.text:SetPoint("RIGHT", 0, 0)
    l.text:SetJustifyH("LEFT")
    l.text:SetWordWrap(false)
    l:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return l
end

function SystemScanner.Build(parent)
    local view = CreateFrame("Frame", nil, parent)
    local query, rubric, picked = nil, nil, nil
    local unfolded = {}
    local report = {}

    local search = W.Search(view, "", function(text)
        query = text ~= "" and text:lower() or nil
        view:PaintList()
    end)
    search:SetPoint("TOPLEFT", 0, 0)
    search:SetWidth(LIST_W)
    local filter = W.Dropdown(view, 200, function()
        local options = { { "", L.SCAN_ALL } }
        for _, r in ipairs(Scanner.RUBRICS) do options[#options + 1] = { r.key, L[r.label] } end
        return options
    end, function() return rubric or "" end, function(v)
        rubric = v ~= "" and v or nil
        view:PaintList()
        view:PaintDetail()
    end)
    filter:SetPoint("LEFT", search, "RIGHT", 10, 0)
    local gear = CreateFrame("Button", nil, view)
    gear:SetSize(28, 28)
    gear:SetPoint("LEFT", filter, "RIGHT", 8, 0)
    T.Fill(gear, "panelAlt", "BACKGROUND"):SetAllPoints()
    T.Border(gear, "border")
    T.Fill(gear, "hover", "HIGHLIGHT"):SetAllPoints()
    gear.icon = gear:CreateTexture(nil, "ARTWORK")
    gear.icon:SetTexture(GEAR)
    gear.icon:SetSize(18, 18)
    gear.icon:SetPoint("CENTER")
    local status = T.Text(view, "caption", "textMuted")
    status:SetPoint("TOPRIGHT", view, "TOPRIGHT", 0, -9)
    status:SetJustifyH("RIGHT")

    -- the cog: what the scout notes, what the list shows
    local SWITCHES = { "runtime", "globals", "found", "scout" }
    local function On(key)
        if key == "runtime" then
            local db = _G["SenditScoutDB"]
            return not (type(db) == "table" and db.runtime == false)
        end
        if key == "scout" then return Scanner.ScoutEnabled() end
        return Scanner.Settings()[key] == true
    end
    gear:SetScript("OnClick", function(self)
        local options = {}
        for _, key in ipairs(SWITCHES) do options[#options + 1] = { key, L["SCAN_OPT_" .. key:upper()] } end
        W.ShowMenu(self, options, On, function(key)
            if key == "runtime" then
                local db = _G["SenditScoutDB"]
                if type(db) ~= "table" then
                    db = {}
                    _G["SenditScoutDB"] = db
                end
                db.runtime = not On("runtime")
            elseif key == "scout" then
                Scanner.SetScout(not On("scout"))
            else
                Scanner.Settings()[key] = not On(key)
                if key == "globals" then Scanner.Scan(function() view:Load() end) end
            end
            view:Load()
        end)
    end)
    gear:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:SetText(L.SCAN_SETTINGS, T.Color("text"))
        GameTooltip:Show()
    end)
    gear:SetScript("OnLeave", function() GameTooltip:Hide() end)

    local list = W.ScrollArea(view)
    list:SetPoint("TOPLEFT", search, "BOTTOMLEFT", 0, -10)
    list:SetPoint("BOTTOMLEFT", view, "BOTTOMLEFT", 0, 0)
    list:SetWidth(LIST_W)
    T.Fill(list, "panel", "BACKGROUND"):SetAllPoints()
    local split = T.Fill(view, "divider", "ARTWORK")
    split:SetWidth(1)
    split:SetPoint("TOPLEFT", list, "TOPRIGHT", 8, 0)
    split:SetPoint("BOTTOMLEFT", list, "BOTTOMRIGHT", 8, 0)
    local detail = W.ScrollArea(view)
    detail:SetPoint("TOPLEFT", list, "TOPRIGHT", 18, 0)
    detail:SetPoint("BOTTOMRIGHT", view, "BOTTOMRIGHT", 0, 0)
    local rows = {}

    -- the detail's parts
    local d = detail.content
    local title = T.Text(d, "heading", "text")
    title:SetPoint("TOPLEFT", 0, 0)
    title:SetJustifyH("LEFT")
    local who = T.Text(d, "caption", "textMuted")
    who:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -4)
    who:SetJustifyH("LEFT")
    local notes = T.Text(d, "small", "textDim")
    notes:SetPoint("TOPLEFT", who, "BOTTOMLEFT", 0, -6)
    notes:SetJustifyH("LEFT")
    notes:SetWordWrap(true)
    local cost = T.Text(d, "small", "text")
    cost:SetJustifyH("LEFT")
    local toggle = W.Button(d, "", function()
        local e = view.entry
        if not e then return end
        Scanner.SetEnabled(e.name, not e.enabled)
        e.enabled = not e.enabled
        view:PaintList()
        view:PaintDetail()
    end)
    local reload = W.Button(d, "", function() ReloadUI() end, "primary")
    local switchNote = T.Text(d, "caption", "warning")
    local empty = T.Text(d, "note", "textMuted")
    empty:SetJustifyH("LEFT")
    empty:SetWordWrap(true)
    local blocks = {}
    local scoutOn = W.Button(view, "", function()
        Scanner.SetScout(true)
        view:Load()
    end, "primary")

    function view:PaintList()
        local shown = {}
        local only = Scanner.Settings().found
        for _, e in ipairs(report) do
            local hit = not rubric or e.rubrics[rubric] ~= nil
            local text = not query or e.title:lower():find(query, 1, true) or e.name:lower():find(query, 1, true)
            if hit and text and (not only or e.count > 0 or rubric) then shown[#shown + 1] = e end
        end
        if picked and not rubric then
            local still = false
            for _, e in ipairs(shown) do still = still or e.name == picked end
            if not still then picked = nil end
        end
        picked = picked or (shown[1] and shown[1].name)
        local content = list.content
        for i, e in ipairs(shown) do
            local r = rows[i] or ListRow(content, function(self)
                picked = self.entry.name
                view:PaintList()
                view:PaintDetail()
            end)
            rows[i] = r
            r.entry = e
            r:ClearAllPoints()
            r:SetPoint("TOPLEFT", 0, -(i - 1) * ROW_H)
            r:SetPoint("RIGHT", content, "RIGHT", 0, 0)
            r.sel:SetShown(e.name == picked)
            r.mark:SetShown(e.sendit)
            r.danger:SetShown(e.danger == true)
            r.title:SetText(e.title)
            T.Paint(r.title, not e.enabled and "textMuted" or e.sendit and "accent" or "text")
            local n = 0
            for _, rb in ipairs(Scanner.RUBRICS) do
                if rb.key ~= "events" and e.rubrics[rb.key] then
                    n = n + 1
                    if n <= ICONS then
                        r.icons[n]:SetTexture(rb.icon)
                        r.icons[n]:Show()
                    end
                end
            end
            for k = n + 1, ICONS do r.icons[k]:Hide() end
            r.more:SetText(n > ICONS and ("+" .. (n - ICONS)) or (not e.enabled and L.SCAN_OFF) or "")
            r:Show()
        end
        for i = #shown + 1, #rows do rows[i]:Hide() end
        content:SetHeight(math.max(1, #shown * ROW_H))
        status:SetText(not Scanner.HasScout() and "" or Scanner.Settings().globals and not Scanner.Scanned()
            and L.SCAN_SCANNING or L.SCAN_COUNT:format(#shown))
        for _, e in ipairs(report) do if e.name == picked then view.entry = e end end
        if not picked then view.entry = nil end
    end

    function view:PaintDetail()
        local e = view.entry
        local width = math.max(100, (detail:GetWidth() or 300) - 14)
        d:SetWidth(width)
        title:SetWidth(width)
        notes:SetWidth(width)
        empty:SetWidth(width)
        for _, b in ipairs(blocks) do b:Hide() end
        local noScout = not Scanner.HasScout()
        scoutOn:SetShown(noScout and not Scanner.ScoutEnabled())
        if not e then
            title:SetText(noScout and L.SCAN_NO_SCOUT_TITLE or L.SCAN_PICK)
            who:SetText("")
            notes:SetText(noScout and (Scanner.ScoutEnabled() and L.SCAN_NO_SCOUT_RELOAD or L.SCAN_NO_SCOUT) or "")
            cost:SetText("")
            toggle:Hide()
            reload:SetShown(noScout and Scanner.ScoutEnabled())
            reload:ClearAllPoints()
            reload:SetPoint("TOPLEFT", notes, "BOTTOMLEFT", 0, -12)
            switchNote:SetText("")
            empty:SetText("")
            return
        end
        title:SetText(e.title)
        local parts = { L.SCAN_FOLDER:format(e.name) }
        if e.version then parts[#parts + 1] = L.SCAN_VERSION:format(e.version) end
        if e.author then parts[#parts + 1] = L.SCAN_AUTHOR:format(e.author) end
        who:SetText(table.concat(parts, ", "))
        notes:SetText(e.notes or "")
        local y = -(title:GetStringHeight() + 4 + who:GetStringHeight() + 6 + (e.notes and notes:GetStringHeight() or 0) + 10)
        cost:ClearAllPoints()
        cost:SetPoint("TOPLEFT", 0, y)
        local c = e.loaded and Profiler.Of(e.name) or {}
        cost:SetText(e.loaded and L.SCAN_COST:format(c.cpu and ("%.2f ms"):format(c.cpu) or "-", Mem(c.mem)) or L.SCAN_NOT_LOADED)
        T.Paint(cost, (Profiler.Level("cpu", c.cpu) == 2 or Profiler.Level("mem", c.mem) == 2) and "danger" or "text")
        y = y - 22
        toggle:ClearAllPoints()
        toggle:SetPoint("TOPLEFT", 0, y)
        toggle:SetLabel(e.enabled and L.SCAN_DISABLE or L.SCAN_ENABLE)
        toggle:SetShown(e.name ~= "Sendit")  -- the core stays: it is this window
        reload:ClearAllPoints()
        reload:SetPoint("LEFT", toggle, "RIGHT", 8, 0)
        reload:SetLabel(L.SCAN_RELOAD)
        reload:SetShown(Scanner.Changed())
        switchNote:ClearAllPoints()
        switchNote:SetPoint("LEFT", Scanner.Changed() and reload or toggle, "RIGHT", 10, 0)
        switchNote:SetText(e.enabled ~= e.loaded and (e.enabled and L.SCAN_ON_NEXT or L.SCAN_OFF_NEXT) or "")
        y = y - 40
        local n = 0
        for _, rb in ipairs(Scanner.RUBRICS) do
            local r = e.rubrics[rb.key]
            if r and (not rubric or rb.key == rubric or rb.key ~= "events") then
                n = n + 1
                local b = blocks[n] or Block(d)
                blocks[n] = b
                b:ClearAllPoints()
                b:SetPoint("TOPLEFT", 0, y)
                b:SetWidth(width)
                b.icon:SetTexture(rb.icon)
                b.label:SetText(L[rb.label])
                b.count:SetText(r.n)
                T.Paint(b.bar, rb.danger and "danger" or rb.key == rubric and "accent" or "divider")
                T.Paint(b.label, rb.danger and "danger" or "text")
                local open = unfolded[rb.key] or rb.key == rubric
                b.chevron:Point(open and "up" or "down")
                b.head:SetScript("OnClick", function()
                    unfolded[rb.key] = not open
                    view:PaintDetail()
                end)
                b.head:SetScript("OnEnter", rb.danger and function(self)
                    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                    GameTooltip:SetText(L.SCAN_REPLACED, T.Color("danger"))
                    GameTooltip:AddLine(L.SCAN_REPLACED_TIP, 1, 1, 1, true)
                    GameTooltip:Show()
                end or nil)
                b.head:SetScript("OnLeave", function() GameTooltip:Hide() end)
                -- the rubric's switch: its own (tooltip lines, OnUpdates) or all its single parts at once
                local scout = Scanner.HasScout()
                local parts = {}
                for text, t in pairs(r.toggles) do parts[#parts + 1] = { text, t } end
                local switchable = scout and (r.switch ~= nil or #parts > 0)
                local anyOff = false
                if r.switch then
                    anyOff = Scanner.IsOff(e.name, r.switch.kind)
                else
                    for _, p in ipairs(parts) do anyOff = anyOff or Scanner.IsOff(e.name, p[2].kind, p[2].key) end
                end
                b.allOn = not anyOff
                b.setAll = function(on)
                    if r.switch then
                        Scanner.SetOff(e.name, r.switch.kind, nil, not on)
                    else
                        for _, p in ipairs(parts) do Scanner.SetOff(e.name, p[2].kind, p[2].key, not on) end
                    end
                    view:PaintDetail()
                end
                b.switch:SetShown(switchable == true)
                if switchable then b.switch:Refresh() end
                b.fixed:SetShown(not switchable)
                b.fixed:SetText(scout and L.SCAN_WHOLE_ONLY or "")
                local lines = open and #r.details or math.min(SHOWN, #r.details)
                local h = 28
                for i = 1, lines do
                    local l = b.rows[i] or Line(b)
                    b.rows[i] = l
                    l:ClearAllPoints()
                    l:SetPoint("TOPLEFT", 14, -h)
                    l:SetWidth(width - 24)
                    local text, count = r.details[i][1], r.details[i][2]
                    local toggle = scout and r.toggles[text]
                    local own = r.lines[text]  -- a line it wrote into a tooltip: shown as written
                    local off = toggle and Scanner.IsOff(e.name, toggle.kind, toggle.key)
                        or (own and r.switch and Scanner.IsOff(e.name, r.switch.kind))
                    l.text:SetText((own and ("\226\128\156" .. text .. "\226\128\157") or text)
                        .. (count > 1 and ("  |cff808080x" .. count .. "|r") or "") .. (off and ("  " .. L.SCAN_OFF) or ""))
                    T.Paint(l.text, off and "textMuted" or (toggle or own) and "text" or "textDim")
                    l:EnableMouse(toggle ~= nil and toggle ~= false)
                    l:SetScript("OnClick", toggle and function()
                        Scanner.SetOff(e.name, toggle.kind, toggle.key, not off)
                        view:PaintDetail()
                    end or nil)
                    l:SetScript("OnEnter", toggle and function(self)
                        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                        GameTooltip:SetText(text, T.Color("text"))
                        GameTooltip:AddLine(off and L.SCAN_EVENT_ON or L["SCAN_" .. toggle.kind:upper() .. "_OFF"], 1, 1, 1, true)
                        GameTooltip:Show()
                    end or nil)
                    l:Show()
                    h = h + 15
                end
                for i = lines + 1, #b.rows do b.rows[i]:Hide() end
                local hidden = #r.details - lines + (r.more or 0)
                b.more:ClearAllPoints()
                b.more:SetPoint("TOPLEFT", 14, -h)
                b.more:SetText(hidden > 0 and L.SCAN_MORE:format(hidden) or "")
                b.more:SetShown(hidden > 0)
                if hidden > 0 then h = h + 15 end
                b:SetHeight(h + 6)
                b:Show()
                y = y - h - 12
            end
        end
        empty:ClearAllPoints()
        empty:SetPoint("TOPLEFT", 0, y)
        empty:SetText(n == 0 and (e.loaded and L.SCAN_NONE or L.SCAN_NOT_LOADED) or "")
        if n == 0 then y = y - 40 end
        d:SetHeight(math.max(1, -y))
    end

    -- the report anew (the scout's notes, the global names)
    function view:Load()
        report = Scanner.Report()
        self:PaintList()
        self:PaintDetail()
    end

    function view:Refresh()
        search.hint:SetText(L.SCAN_SEARCH)
        filter:Refresh()
        scoutOn:SetLabel(L.SCAN_SCOUT_ON)
        scoutOn:ClearAllPoints()
        scoutOn:SetPoint("TOPLEFT", detail, "TOPLEFT", 0, -90)
        self:Load()
        if Scanner.Settings().globals and not Scanner.Scanned() then Scanner.Scan(function() view:Load() end) end
    end
    return view
end
