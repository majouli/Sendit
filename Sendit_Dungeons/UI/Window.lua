--[[
  Window: the dungeon browser - list left (level order; with the boost the upgrades first, biggest first, then the
  other dungeons for your level, dimmed - while it still rates every dungeon of the filter stays listed), the picked
  dungeon right (loading-screen banner; its story, one card per boss, then the Stage's foot). Under the picked
  dungeon in the list its bosses as a table of contents (BossNav): a click glides to the card, the one being read lit.
  The search (Find) hits dungeons, bosses and items: hit bosses glow in the list, hit items on the cards, a new
  search glides to the first hit boss; items that arrive later and hit bring the list again. While the boost rates, the list repaints at most every
  THROTTLE s and the cards every DETAIL s; an arriving item repaints only its own icons.
  Window:Open(text) / OpenAt(id, bossIndex) / Search(text, keep[, listOnly]) / Pick(id) / Refresh([listOnly]) /
  BoostChanged() / Hide()
]]
local _, ns = ...
local L, DB, S = ns.L, ns.Database, ns.Style
local T, W = Sendit.Theme, Sendit.Widgets
local Window = {}
ns.Window = Window
local frame, picked, query
local results, rowPool, cards, cardTop, cardAt = {}, {}, {}, {}, {}
local entries, tops, navPool, reading = {}, {}, {}, nil  -- the list: dungeons, the picked one's bosses under it
local stage
local boosted = 0
local ROW = S.size.row + S.size.rowGap
local BANNER = 150
local THROTTLE = 1  -- seconds between list repaints while the boost rates items
local DETAIL = 4    -- seconds between card repaints while the boost rates items
function Window:Pick(id)
    picked, reading = id, nil
    ns.Boost.Prefer(id)
    ns.Find.Prefer(DB.Get(id))
    if frame then frame.detailScroll:SetVerticalScroll(0) end
    self:Refresh()
end

-- the list's entries and where each starts: every dungeon, the picked one's bosses right under it
local function Entries()
    entries, tops = {}, {}
    local y = 0
    for _, d in ipairs(results) do
        entries[#entries + 1], tops[#entries + 1] = { d = d }, y
        y = y + ROW
        if d.id == picked then
            for i, boss in ipairs(d.bosses) do
                entries[#entries + 1], tops[#entries + 1] = { boss = boss, index = i }, y
                y = y + ns.BossNav.HEIGHT + 2
            end
            y = y + 6
        end
    end
    return y
end

local function Jump(index)
    local y = cardTop[index]
    if not y then return end
    local max = math.max(0, frame.detailScroll.content:GetHeight() - frame.detailScroll:GetHeight())
    frame.detailScroll:ScrollTo(math.min(y, max))
end

function Window:RenderResults()
    local scroll = frame.resultScroll
    local top = scroll:GetVerticalScroll() or 0
    local bottom = top + scroll:GetHeight()
    local rows, navs = 0, 0
    for i, e in ipairs(entries) do
        local h = e.d and ROW or ns.BossNav.HEIGHT
        if tops[i] + h >= top and tops[i] <= bottom then
            local row
            if e.d then
                rows = rows + 1
                row = rowPool[rows] or ns.DungeonRow.Create(scroll.content, function(id) Window:Pick(id) end)
                rowPool[rows] = row
                ns.DungeonRow.Paint(row, e.d, frame.metrics.left, picked == e.d.id)
            else
                navs = navs + 1
                row = navPool[navs] or ns.BossNav.Create(scroll.content, Jump)
                navPool[navs] = row
                ns.BossNav.Paint(row, e, frame.metrics.left, reading == e.index)
            end
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 0, -tops[i])
        end
    end
    for i = rows + 1, #rowPool do rowPool[i]:Hide() end
    for i = navs + 1, #navPool do navPool[i]:Hide() end
end

-- the boss being read: the last card whose top has passed the view's upper part
local function Reading()
    local y = (frame.detailScroll:GetVerticalScroll() or 0) + 60
    local best
    for index, top in pairs(cardTop) do
        if top <= y and (not best or top > cardTop[best]) then best = index end
    end
    return best
end

local function ResultTitle()
    if not ns.Boost.Active() then return "" end
    local done, total, running, missing = ns.Boost.Progress()
    if running then return L.boostRating:format(done + (missing or 0), total) end
    if ns.Sets.On() then return "" end
    return (boosted == 1 and L.boostCountOne or L.boostCount):format(boosted, S.Threshold())
end

local function Detail()
    local d = picked and DB.Get(picked)
    frame.detailEmpty:SetShown(d == nil)
    frame.detailEmpty:SetText(#results == 0 and "" or L.pick)
    frame.detailTitle:SetText(d and DB.Name(d) or "")
    -- only cards beyond this dungeon's bosses hide: hiding a shown one reloads its model
    local list = {}
    for i, boss in ipairs(d and d.bosses or {}) do list[i] = { boss = boss, index = i } end
    if d and DB.Drops(d) then list[#list + 1] = { boss = DB.Drops(d), index = #list + 1 } end  -- the instance's own drops close the list
    if ns.Sets.On() then  -- bosses with set pieces first, each keeps its number
        local function Hits(e)
            local n = 0
            for _, drop in ipairs(DB.Loot(e.boss)) do if ns.Sets.Hit(drop[1]) then n = n + 1 end end
            return n
        end
        local hits = {}
        for _, e in ipairs(list) do hits[e] = Hits(e) end
        table.sort(list, function(a, b)
            if (hits[a] > 0) ~= (hits[b] > 0) then return hits[a] > 0 end
            return a.index < b.index
        end)
    end
    for i, c in ipairs(cards) do if i > #list then c:Hide() end end
    local art = ns.Art.Screen(frame.banner, d, frame.metrics.right, BANNER)
    frame.bannerFade:SetShown(art)
    if art then
        local r, g, b = T.Color(S.surface.window)
        pcall(frame.bannerFade.SetGradient, frame.bannerFade, "VERTICAL", CreateColor(r, g, b, 1), CreateColor(r, g, b, 0))
    end
    local head = art and (BANNER + 6) or S.size.detailHead
    frame.detailTitle:ClearAllPoints()
    frame.detailTitle:SetPoint("TOPLEFT", S.space.inner, art and -(BANNER - 52) or -6)
    frame.detailTitle:SetPoint("RIGHT", -S.space.inner, 0)
    frame.detailScroll:ClearAllPoints()
    frame.detailScroll:SetPoint("TOPLEFT", 0, -head)
    frame.detailScroll:SetSize(frame.metrics.right, frame.metrics.height - head)
    local maps = Sendit.Service("maps")
    frame.mapButton:SetShown(d ~= nil and maps ~= nil and maps.Has(d.map))
    if not d then frame.detailMeta:SetText("") return end
    local fit = DB.Fit(d, DB.Level())
    local _, _, _, hex = S.Hex(S.FitRole(fit))
    local level = d.min > 0 and L.levels:format(d.min, d.max) or L.levelUnknown
    local fitWord = ({ fits = L.fitsYou, above = L.aboveYou, below = L.belowYou })[fit]
    local parts = { hex .. level .. (fitWord and (" (" .. fitWord .. ")") or "") .. "|r",
        (d.raid and d.map ~= 0) and (L.raid .. ", " .. L.players:format(d.players)) or DB.Kind(d),
        L.bosses:format(#d.bosses) }
    frame.detailMeta:SetText(table.concat(parts, ", "))
    local width = frame.metrics.right - 2 * S.space.inner
    local y = ns.Stage.Head(stage, d, list, width)
    cardAt = {}
    for i, e in ipairs(list) do
        local card = cards[i] or ns.BossCard.Create(frame.detailScroll.content)
        cards[i] = card
        card:ClearAllPoints()
        card:SetPoint("TOPLEFT", S.space.inner, -y)
        cardTop[e.index], cardAt[e.index] = y, card
        y = y + card:Set(e.index, e.boss, width) + 8
    end
    y = y + ns.Stage.Foot(stage, d, width, y)
    frame.detailScroll.content:SetHeight(math.max(1, y))
end

function Window:Refresh(listOnly)
    if not frame or not frame:IsShown() then return end
    local boosting = ns.Boost.Active()
    ns.Toolbar.Update(frame)
    ns.Layout.Apply(frame)  -- after the labels: chips size to their text
    frame.resultTitle:SetText(ResultTitle())
    frame.resultScroll.content:SetHeight(math.max(1, Entries()))
    frame.listEmpty:SetShown(#results == 0)
    frame.listEmpty:SetText(boosting and not ns.Sets.On() and not select(3, ns.Boost.Progress()) and L.boostEmpty:format(S.Threshold())
        or (boosting and "" or L.empty))
    self:RenderResults()
    if not listOnly then Detail() end
end

function Window:Search(text, keep, listOnly)
    query = text or ""
    local level = DB.Level()
    results, boosted = DB.Search(query, ns.Toolbar.Filter(), level), 0
    if ns.Sets.On() then
        local out = {}
        for _, d in ipairs(results) do if ns.Sets.Count(d) > 0 then out[#out + 1] = d end end
        table.sort(out, function(a, b)
            local x, y = ns.Sets.Count(a), ns.Sets.Count(b)
            if x ~= y then return x > y end
            return a.min < b.min
        end)
        results = out
    elseif ns.Boost.Active() then
        local out, rest = {}, {}
        local rating = select(3, ns.Boost.Progress())
        for _, d in ipairs(results) do
            if ns.Boost.Get(d.id) then
                out[#out + 1] = d
            elseif rating or DB.Fit(d, level) == "fits" then
                rest[#rest + 1] = d
            end
        end
        table.sort(out, function(a, b)
            local x, y = ns.Boost.Get(a.id), ns.Boost.Get(b.id)
            if x.pct ~= y.pct then return x.pct > y.pct end
            return a.min < b.min
        end)
        boosted = #out
        for _, d in ipairs(rest) do out[#out + 1] = d end
        results = out
    end
    if ns.Boost.Active() and select(3, ns.Boost.Progress()) then
        ns.Boost.Note("listRows", #results)
        if #results == 0 then ns.Boost.Note("listEmpty", ("filter %s, level %s, sets %s"):format(ns.Toolbar.Filter(),
            tostring(level), tostring(ns.Sets.On()))) end
    end
    local still = false
    for _, d in ipairs(results) do if d.id == picked then still = true break end end
    if not still and not keep then picked = results[1] and results[1].id or nil end
    ns.Find.Prefer(picked and DB.Get(picked))
    if keep then
        local max = math.max(0, Entries() - frame.resultScroll:GetHeight())
        frame.resultScroll:SetVerticalScroll(math.min(frame.resultScroll:GetVerticalScroll() or 0, max))
    else
        frame.resultScroll:SetVerticalScroll(0)
    end
    self:Refresh(listOnly)
    if not keep and ns.Find.Active() then  -- a new search: the picked dungeon's page at its first boss hit
        local d = picked and DB.Get(picked)
        for i, boss in ipairs(d and d.bosses or {}) do
            if ns.Find.Boss(boss) then Jump(i) break end
        end
    end
end

-- an item that arrived and hits the search: the list again (at most every FOUND s), the place kept
local FOUND, finding = 0.5, false
ns.Find.OnItem(function()
    if finding or not frame or not frame:IsShown() then return end
    finding = true
    C_Timer.After(FOUND, function()
        finding = false
        if frame:IsShown() and ns.Find.Active() then Window:Search(query, true) end
    end)
end)

-- while items are rated, at most one list repaint per THROTTLE seconds and one card repaint per DETAIL
local waiting, detailAt = false, 0
function Window:BoostChanged()
    if not frame or not frame:IsShown() then return end
    if not select(3, ns.Boost.Progress()) then self:Search(query, true) return end
    if waiting then return end
    waiting = true
    C_Timer.After(THROTTLE, function()
        waiting = false
        if not frame:IsShown() then return end
        local cards = GetTime() - detailAt >= DETAIL
        if cards then detailAt = GetTime() end
        Window:Search(query, true, not cards)
    end)
end

local function ListPane()
    frame.list = CreateFrame("Frame", nil, frame)
    T.Fill(frame.list, S.surface.list, "BACKGROUND"):SetAllPoints()
    frame.resultTitle = T.Text(frame.list, S.font.caption, "textMuted")
    frame.resultTitle:SetPoint("TOPLEFT", S.space.inner + 2, -10)
    frame.resultScroll = W.ScrollArea(frame.list)
    frame.resultScroll:SetPoint("TOPLEFT", 0, -S.size.paneHead)
    frame.resultScroll:SetScript("OnVerticalScroll", function() Window:RenderResults() end)
    frame.listEmpty = T.Text(frame.list, S.font.meta, "textMuted")
    frame.listEmpty:SetPoint("TOPLEFT", S.space.inner, -S.size.paneHead - 30)
    frame.listEmpty:SetPoint("RIGHT", -S.space.inner, 0)
    frame.listEmpty:SetWordWrap(true)
end

local function DetailPane()
    frame.detail = CreateFrame("Frame", nil, frame)
    pcall(frame.detail.SetClipsChildren, frame.detail, true)
    local i = S.space.inner
    frame.banner = frame.detail:CreateTexture(nil, "BACKGROUND", nil, 1)
    frame.banner:SetPoint("TOPLEFT")
    frame.banner:SetPoint("TOPRIGHT")
    frame.banner:SetHeight(BANNER)
    frame.bannerFade = frame.detail:CreateTexture(nil, "BACKGROUND", nil, 2)
    frame.bannerFade:SetColorTexture(1, 1, 1, 1)
    frame.bannerFade:SetPoint("BOTTOMLEFT", frame.banner, "BOTTOMLEFT")
    frame.bannerFade:SetPoint("BOTTOMRIGHT", frame.banner, "BOTTOMRIGHT")
    frame.bannerFade:SetHeight(BANNER * 0.7)
    frame.detailTitle = T.Text(frame.detail, S.font.heading, "text")
    frame.detailTitle:SetPoint("TOPLEFT", i, -6)
    frame.detailTitle:SetPoint("RIGHT", -i, 0)
    frame.detailTitle:SetJustifyH("LEFT")
    frame.detailMeta = T.Text(frame.detail, S.font.meta, "textDim")
    frame.detailMeta:SetPoint("TOPLEFT", frame.detailTitle, "BOTTOMLEFT", 0, -6)
    -- the instance's map in Sendit Maps (when that module is on and has one)
    frame.mapButton = W.Button(frame.detail, Sendit.Locale.Text(L, "map"), function()
        local svc, d = Sendit.Service("maps"), picked and DB.Get(picked)
        if svc and d then svc.Open(d.map) end
    end)
    frame.mapButton:SetPoint("TOPRIGHT", frame.detailTitle, "TOPRIGHT", 0, 2)  -- the title spans the pane
    frame.mapButton:Hide()
    frame.detailScroll = W.ScrollArea(frame.detail)
    frame.detailScroll:SetPoint("TOPLEFT", 0, -S.size.detailHead)
    stage = ns.Stage.Create(frame.detailScroll.content, { refresh = function() Window:Refresh() end })
    frame.detailScroll:HookScript("OnVerticalScroll", function()  -- the table of contents follows the reading
        local now = Reading()
        if now ~= reading then
            reading = now
            Window:RenderResults()
        end
    end)
    frame.detailEmpty = T.Text(frame.detail, S.font.meta, "textMuted")
    frame.detailEmpty:SetPoint("CENTER")
end

-- an item's data came: its icons on the cards repaint (collected for 0.3 s), nothing else
local arrived = nil
local function ItemArrived(_, _, itemID)
    if not frame or not frame:IsShown() or not Sendit.Safe.IsNumber(itemID) then return end
    if arrived then arrived[itemID] = true return end
    arrived = { [itemID] = true }
    C_Timer.After(0.3, function()
        local ids = arrived
        arrived = nil
        if not frame:IsShown() then return end
        for _, card in ipairs(cards) do
            if card:IsShown() then
                for _, icon in ipairs(card.icons) do
                    if icon:IsShown() and ids[icon.itemID] then icon:Set(icon.itemID, icon.dropChance) end
                end
            end
        end
    end)
end

local function Create()
    frame = CreateFrame("Frame", "SenditDungeonsWindow", UIParent)
    Sendit.ownFrames[frame] = true
    Sendit.Widgets.Stacked(frame)
    frame:Hide()
    frame:SetPoint("CENTER")
    frame:SetFrameStrata("DIALOG")
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    local background = T.Fill(frame, S.surface.window, "BACKGROUND")
    background:SetAllPoints()
    local _, _, _, alpha = T.Color(S.surface.window)
    T.Paint(background, S.surface.window, 1 / math.max(0.01, alpha))  -- opaque: the game must not show through
    local borders = T.Border(frame, "border")
    T.Decorate(frame, "window", { level = 10, onApply = function(_, on)
        for _, edge in ipairs(borders) do edge:SetShown(not on) end
    end })
    tinsert(UISpecialFrames, "SenditDungeonsWindow")
    local drag = CreateFrame("Frame", nil, frame)
    drag:SetPoint("TOPLEFT")
    drag:SetPoint("TOPRIGHT", -40, 0)
    drag:SetHeight(S.size.header)
    drag:SetFrameLevel(frame:GetFrameLevel() + 1)
    W.Movable(frame, drag)
    frame.drag = drag
    ns.Toolbar.Create(frame, {
        search = function(text) if text ~= query then Window:Search(text) end end,
        refilter = function() Window:Search(query) end,
        restart = function()
            frame.search:SetText("")
            Window:Search("")
        end,
        picked = function() return picked end,
    })
    ListPane()
    DetailPane()
    frame:SetScript("OnShow", function() Window:Refresh() end)
    frame:HookScript("OnHide", function()  -- the page's texts and guide rows go with it
        for _, card in ipairs(cards) do card:Release() end
        ns.Stage.Release(stage)
    end)
    frame:RegisterEvent("GET_ITEM_INFO_RECEIVED")
    frame:SetScript("OnEvent", ItemArrived)
    ns.Layout.Enable(frame)
end

function Window:Open(text)
    if ns.disabled then return end
    if not frame then Create() end
    frame:Front()
    if text and text ~= "" then
        frame.search:SetText(text)
        self:Search(text)
    elseif query == nil then
        self:Search("")
    else
        self:Search(query, true)
    end
end

-- opens at a dungeon (any filter) scrolled to one of its bosses
function Window:OpenAt(id, bossIndex)
    self:Open()
    if not frame or ns.disabled or not DB.Get(id) then return end
    self:Pick(id)
    local y = bossIndex and cardTop[bossIndex]
    if not y then return end
    local max = math.max(0, frame.detailScroll.content:GetHeight() - frame.detailScroll:GetHeight())
    frame.detailScroll:SetVerticalScroll(math.min(y, max))
    if cardAt[bossIndex] then T.FadeIn(cardAt[bossIndex], 0.4, 6) end
end

function Window:Hide() if frame then frame:Hide() end end

function Window:IsShown() return frame ~= nil and frame:IsShown() end

Sendit.OnSettingsChanged(function() if frame then Window:Refresh() end end)

Sendit:AddLauncher({
    module = ns.module,
    key = "dungeons", order = 40, icon = "Interface\\AddOns\\Sendit_Dungeons\\Media\\Icon", title = "Dungeons",
    toggle = function() if Window:IsShown() then Window:Hide() else Window:Open() end end,
    shown = function() return Window:IsShown() end,
})
