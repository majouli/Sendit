--[[
  DashHistory: the history tab - XP and gold the game reported for done quests, split before / at the level cap,
  how many done quests carry those figures; turn-ins per day over the last DAYS days (Ledger) as bars (tooltip:
  the day's quests, XP and money) and the latest turn-ins with what they paid and the item picked. Before the
  first turn-in: a note that recording runs.
  DashHistory.Render(page, width, data) -> height
]]
local _, ns = ...
local T, S, L, DB = Sendit.Theme, ns.Style, ns.L, ns.Database
local DashHistory = {}
ns.DashHistory = DashHistory
local DAYS, LATEST, CHART_H, DAY = 14, 8, 64, 86400
local ICON = "Interface\\GossipFrame\\ActiveQuestIcon"

local function Ago(at)
    local s = math.max(0, time() - at)
    if s < 3600 then return L.agoMinutes:format(math.max(1, math.floor(s / 60))) end
    if s < DAY then return L.agoHours:format(math.floor(s / 3600)) end
    return L.agoDays:format(math.floor(s / DAY))
end

local function Paid(e)
    local parts = {}
    parts[#parts + 1] = S.XP(e.xp)
    parts[#parts + 1] = S.Money(e.money)
    return table.concat(parts, "   ")
end

-- per day (oldest first): { day = time at midnight, quests, xp, money }
local function Days(entries)
    local now = date("*t")
    local today = type(now) == "table" and time({ year = now.year, month = now.month, day = now.day, hour = 0 }) or time()
    local days = {}
    for i = DAYS, 1, -1 do days[#days + 1] = { day = today - (i - 1) * DAY, quests = 0, xp = 0, money = 0 } end
    for _, e in ipairs(entries) do
        local back = math.floor((today + DAY - 1 - e.at) / DAY)
        local d = days[DAYS - back]
        if d then d.quests, d.xp, d.money = d.quests + 1, d.xp + e.xp, d.money + e.money end
    end
    return days
end

local function Chart(page)
    if page.historyChart then return page.historyChart end
    local chart = CreateFrame("Frame", nil, page.content)
    chart.bars = {}
    for i = 1, DAYS do
        local b = CreateFrame("Button", nil, chart)
        b.fill = T.Fill(b, "accent", "ARTWORK")
        b.fill:SetPoint("BOTTOMLEFT")
        b.fill:SetPoint("BOTTOMRIGHT")
        b.base = T.Fill(b, "track", "BACKGROUND")
        b.base:SetPoint("BOTTOMLEFT")
        b.base:SetPoint("BOTTOMRIGHT")
        b.base:SetHeight(2)
        T.Fill(b, "hover", "HIGHLIGHT"):SetAllPoints()
        b:SetScript("OnEnter", function(self)
            local d = self.data
            if not d then return end
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText(tostring(date(L.dateFormat, d.day)), 1, 0.82, 0)
            GameTooltip:AddLine(L.historyQuests:format(d.quests), 1, 1, 1)
            if d.xp > 0 then GameTooltip:AddLine(S.XP(d.xp), 0.8, 0.8, 0.8) end
            if d.money > 0 then GameTooltip:AddLine(S.Money(d.money), 0.8, 0.8, 0.8) end
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        chart.bars[i] = b
    end
    chart.first = T.Text(chart, "caption", "textMuted")
    chart.first:SetPoint("BOTTOMLEFT", 0, 0)
    chart.last = T.Text(chart, "caption", "textMuted")
    chart.last:SetPoint("BOTTOMRIGHT", 0, 0)
    page.historyChart = chart
    return chart
end

local function Paint(chart, days, width)
    local most = 1
    for _, d in ipairs(days) do most = math.max(most, d.quests) end
    local gap = 4
    local w = math.floor((width - (DAYS - 1) * gap) / DAYS)
    local area = CHART_H - 16
    for i, d in ipairs(days) do
        local b = chart.bars[i]
        b.data = d
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", (i - 1) * (w + gap), 0)
        b:SetSize(w, area)
        b.fill:SetShown(d.quests > 0)
        b.fill:SetHeight(math.max(1, area * d.quests / most))
    end
    chart.first:SetText(tostring(date(L.dateFormat, days[1].day)))
    chart.last:SetText(L.historyToday)
end

local function Tiles(page, width, t, y)
    local gold, n = ns.Dashboard.Gold, S.Number
    local cols = width >= 520 and 3 or 1
    local w = math.floor((width - (cols - 1) * 10) / cols)
    local specs = {
        { L.statXP, n(t.xp), L.splitCap:format(n(t.xp - t.capXP), n(t.capXP)) },
        { L.statMoney, gold(t.money), L.splitCap:format(gold(t.money - t.capMoney), gold(t.capMoney)) },
        { L.historyCaptured, n(t.captured) .. " / " .. n(t.done),
            t.since and L.historySince:format(tostring(date(L.dateFormat, t.since))) or L.homeCapturedHow },
    }
    page.tiles = page.tiles or {}
    for i, spec in ipairs(specs) do
        local tile = page.tiles[i] or ns.DashParts.Tile(page)
        page.tiles[i] = tile
        local col, row = (i - 1) % cols, math.floor((i - 1) / cols)
        ns.Dashboard.Place(tile, col * (w + 10), y + row * 96, w)
        tile:SetHeight(86)
        tile:Set(spec[1], spec[2], spec[3], nil, { title = spec[1], lines = { spec[3], L.homeCapturedHow } })
    end
    return y + math.ceil(#specs / cols) * 96 - 10
end

-- the turn-in's picked item, else its first fixed reward item, else the quest mark
local function Icon(e)
    local q = ns.quests[e.id]
    local fixed = q and q.rewards and q.rewards.items and q.rewards.items[1]
    local item = e.choice or (fixed and fixed.itemId)
    return item and ns.Read(C_Item and C_Item.GetItemIconByID, item) or ICON
end

function DashHistory.Render(page, width, data)
    local y = Tiles(page, width, data.totals, 6)
    local all = ns.Ledger.Recent()
    local chart = Chart(page)
    local latest = {}
    for i = 1, math.min(LATEST, #all) do
        local e = all[i]
        local title = DB.Name(e.id)
        latest[#latest + 1] = { id = e.id, icon = Icon(e), title = title, reason = Paid(e), right = Ago(e.at),
            tip = { title = title, lines = { Paid(e), e.level and L.levelN:format(e.level) or nil }, hint = L.adviceClick } }
    end
    if #all == 0 then
        chart:Hide()
        latest[1] = { icon = ICON, title = L.historyEmpty, reason = L.historyEmptyHint }
        return ns.Dashboard.Blocks(page, "history", L.secHistory,
            { { key = "latest", caption = L.historyLatest, entries = latest } }, width, y)
    end
    Paint(chart, Days(all), width)
    return ns.Dashboard.Blocks(page, "history", L.secHistory, {
        { key = "chart", frame = chart, height = CHART_H },
        { key = "latest", caption = L.historyLatest, entries = latest },
    }, width, y)
end
