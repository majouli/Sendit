--[[
  Dashboard: the journal's start page in the chain pane while no quest is picked - tabs (overview, advice,
  reputation, regions, history, nearby; account: dashTab), each tab one page (DashHome, DashAdvice, DashFactions,
  DashRegions, DashHistory, DashNearby) in one scroll area. Figures come from Tally (built in the background): until the
  first pass is done a spinner with its progress stands in, a later pass shows a small one by the tabs.
  Dashboard.Create(parent, actions) -> dash   actions = { faction(id), region(key), quest(id), menu(id),
                                                          refresh() }
  Dashboard.Render(dash, width, height)
  Page kit (a page: its own frame; page.content = itself, page.actions):
  Dashboard.Place(f, x, y, w);  Dashboard.Section(page, key, text, y, width) -> y below;  Dashboard.Gold(copper)
  Dashboard.Blocks(page, key, title, blocks, width, y) -> y below: captioned row lists (two columns when wide),
      empty blocks left out, the whole section when all are empty
      blocks = { { key, caption, entries = { { id, icon, title, reason, right, role, tip, action } } }
                 | { key, frame, height } }  (a frame block: placed full width)
  Dashboard.Show(dash, tab)
]]
local _, ns = ...
local T, S, L, W = Sendit.Theme, ns.Style, ns.L, Sendit.Widgets
local Parts = ns.DashParts
local Dashboard = {}
ns.Dashboard = Dashboard
local GAP, ROW, TOP = 10, 42, 44
local GOLD = " |TInterface\\MoneyFrame\\UI-GoldIcon:14:14:2:0|t"
local TABS = { "home", "advice", "reputation", "regions", "history", "nearby" }
local LABELS = { home = "tabHome", advice = "tabAdvice", reputation = "tabRep", regions = "tabRegions",
    history = "tabHistory", nearby = "tabNearby" }

local function Tab()
    local v = ns.module.db and ns.module.db.dashTab
    return LABELS[v] and v or "home"
end

function Dashboard.Place(f, x, y, w)
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT", S.space.inner + x, -y)
    if w then f:SetWidth(w) end
    f:Show()
end
local Place = Dashboard.Place

function Dashboard.Gold(copper) return S.Number(math.floor((copper or 0) / 10000)) .. GOLD end

function Dashboard.Section(page, key, text, y, width)
    local head = page.heads[key]
    if not head then
        head = CreateFrame("Frame", nil, page.content)
        head:SetHeight(24)
        head.text = T.Text(head, S.font.section, "accent")
        head.text:SetPoint("LEFT")
        local line = T.Fill(head, S.surface.hairline, "BORDER")
        line:SetPoint("BOTTOMLEFT")
        line:SetPoint("BOTTOMRIGHT")
        line:SetHeight(1)
        page.heads[key] = head
    end
    head.text:SetText(text)
    Place(head, 0, y + 14, width)
    return y + 14 + 24 + 8
end

function Dashboard.Blocks(page, key, title, blocks, width, y)
    page.rows[key], page.captions[key] = page.rows[key] or {}, page.captions[key] or {}
    local rows, captions = page.rows[key], page.captions[key]
    local cols = width >= 560 and 2 or 1
    local w = math.floor((width - (cols - 1) * GAP) / cols)
    local start, used, any = y, 0, false
    y = Dashboard.Section(page, key, title, y, width)
    for _, c in pairs(captions) do c:Hide() end
    for _, block in ipairs(blocks) do
        if block.frame then
            Place(block.frame, 0, y, width)
            block.frame:SetHeight(block.height)
            y, any = y + block.height + 6, true
        elseif #block.entries > 0 then
            local caption = captions[block.key] or T.Text(page.content, "caption", "textMuted")
            captions[block.key] = caption
            caption:SetText(block.caption)
            caption:ClearAllPoints()
            caption:SetPoint("TOPLEFT", S.space.inner + 2, -y)
            caption:Show()
            y = y + 16
            for i, e in ipairs(block.entries) do
                used = used + 1
                local row = rows[used] or Parts.Advice(page.content, page.actions.quest, page.actions.menu)
                rows[used] = row
                local col, r = (i - 1) % cols, math.floor((i - 1) / cols)
                Place(row, col * (w + GAP), y + r * ROW, w)
                row:Set(e.id, e.icon, e.title, e.reason, e.right, e.role, e.tip)
                row.action = e.action
            end
            y, any = y + math.ceil(#block.entries / cols) * ROW + 6, true
        end
    end
    for i = used + 1, #rows do rows[i]:Hide() end
    if not any then
        page.heads[key]:Hide()
        return start
    end
    return y
end

local function Page(dash, tab)
    local page = dash.pages[tab]
    if page then return page end
    page = CreateFrame("Frame", nil, dash.scroll.content)
    page:SetPoint("TOPLEFT")
    page.content, page.actions = page, dash.actions
    page.heads, page.rows, page.captions = {}, {}, {}
    page.show = function(t) Dashboard.Show(dash, t) end
    dash.pages[tab] = page
    return page
end

local RENDER = {
    home = function(...) return ns.DashHome.Render(...) end,
    advice = function(...) return ns.DashAdvice.Render(...) end,
    reputation = function(...) return ns.DashFactions.Render(...) end,
    regions = function(...) return ns.DashRegions.Render(...) end,
    history = function(...) return ns.DashHistory.Render(...) end,
    nearby = function(...) return ns.DashNearby.Render(...) end,
}

local function Loading(dash)
    local done, total = ns.Tally.Busy()
    dash.loading.text:SetText(done and L.tallyRunning:format(S.Number(done), S.Number(total)) or L.tallyRunning:format("0", "?"))
end

function Dashboard.Render(dash, width, height)
    dash:SetSize(width, height)
    dash.scroll:SetSize(width, height - TOP)
    dash.scroll.content:SetWidth(width)
    dash.tabs:Refresh()
    ns.Tally.Start()
    local data = ns.Tally.Get()
    dash.busy:SetShown(data ~= nil and ns.Tally.Busy() ~= nil)
    dash.loading:SetShown(data == nil)
    dash.scroll:SetShown(data ~= nil)
    if not data then
        Loading(dash)
        return
    end
    local tab = Tab()
    for key, page in pairs(dash.pages) do page:SetShown(key == tab) end
    local page = Page(dash, tab)
    page:Show()
    local inner = width - 2 * S.space.inner - 8  -- room for the scroll bar
    local y = RENDER[tab](page, inner, data)
    page:SetSize(width, y)
    dash.scroll.content:SetHeight(y + S.space.pad)
end

function Dashboard.Show(dash, tab)
    if ns.module.db then ns.module.db.dashTab = tab end
    dash.scroll:SetVerticalScroll(0)
    dash.actions.refresh()
end

function Dashboard.Create(parent, actions)
    local dash = CreateFrame("Frame", nil, parent)
    dash.actions, dash.pages = actions, {}
    local options = {}
    for _, key in ipairs(TABS) do
        options[#options + 1] = { key, function() return L[LABELS[key]] end }
    end
    dash.tabs = W.Segmented(dash, options, Tab, function(v) Dashboard.Show(dash, v) end)
    dash.tabs:SetPoint("TOPLEFT", S.space.inner, -8)
    dash.busy = Parts.Spinner(dash, 16)
    dash.busy:SetPoint("LEFT", dash.tabs, "RIGHT", 10, 0)
    dash.busy:Hide()
    dash.scroll = W.ScrollArea(dash)
    dash.scroll:SetPoint("TOPLEFT", 0, -TOP)
    local loading = CreateFrame("Frame", nil, dash)
    loading:SetSize(260, 90)
    loading:SetPoint("CENTER", 0, 20)
    loading.spinner = Parts.Spinner(loading, 36)
    loading.spinner:SetPoint("TOP")
    loading.text = T.Text(loading, S.font.meta, "textDim")
    loading.text:SetPoint("TOP", loading.spinner, "BOTTOM", 0, -12)
    loading:SetScript("OnUpdate", function(self, elapsed)
        self.wait = (self.wait or 0) - elapsed
        if self.wait > 0 then return end
        self.wait = 0.2
        Loading(dash)
    end)
    loading:Hide()
    dash.loading = loading
    ns.Tally.OnChange(function() if dash:IsVisible() then actions.refresh() end end)
    return dash
end
