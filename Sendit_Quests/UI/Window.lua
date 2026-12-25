--[[
  Window: the quest journal - list left (search, place and progress filters, virtual rows), the picked
  quest's chain right (progress bar, timeline, chain rewards); no quest picked: the overview (Dashboard) there.
  Faction filter starts on the player's own faction (the other one stays pickable). root = quest picked in the
  list, open = step opened in the timeline. Filters narrow the list, never the chain. Right click: the quest menu
  (follow the chain, mark as favorite, map pins); feedback shows a few seconds by the chain title. A chain shown: "< Overview" before
  its title leads back (Home), as the emblem does.
  Window:Open(text) / OpenQuest(id) / Search(text, keep) / Filter(group, status) / Menu(id) / Follow(id) / Home()
  Window:Notice(text) / Refresh() / UpdateProgress() / BoostChanged() / Hide()
]]
local _, ns = ...
local L, DB, S = ns.L, ns.Database, ns.Style
local T, W = Sendit.Theme, Sendit.Widgets
local Window = {}
ns.Window = Window
local frame, root, open, query
local autoRoot = false  -- the shown chain was picked for the player (first result), not by a click
local home = false  -- the overview was asked for: quest events keep it instead of picking a result
local group, status, reward = "all", "all", "all"
local favorite = false  -- the favorites switch: only marked quests
local faction  -- nil until the window opens: then the player's own faction
local results, chain = {}, {}
local rowPool = {}
local ROW = S.size.row + S.size.rowGap

local function StatusOptions()
    return { { "all", L.allProgress }, { "unfinished", L.unfinished }, { "active", L.active },
        { "done", L.done }, { "unknown", L.unknown } }
end

local function OwnFaction()
    local ok, side = pcall(UnitFactionGroup, "player")
    if not ok or type(side) ~= "string" or (issecretvalue and issecretvalue(side)) then return "all" end
    side = side:lower()
    return (side == "alliance" or side == "horde") and side or "all"
end

local function FactionOptions()
    return { { "alliance", L.alliance }, { "horde", L.horde },
        { "all", L.bothFactions } }
end

local function RewardOptions()
    local out = { { "all", L.allRewards } }
    for _, kind in ipairs(ns.RewardKinds.KINDS) do out[#out + 1] = { kind, L["reward_" .. kind] } end
    return out
end

local function Pick(id)
    root, open, autoRoot, home = id, id, false, false
    if id then chain, Window.cycle = DB.Chain(id) else chain, Window.cycle = {}, false end
    Window.scrollToRoot = true
    Window:Refresh()
end

local function Toggle(id)
    open = open ~= id and id or nil
    Window:Refresh()
end

function Window:RenderResults()
    local scroll = frame.resultScroll
    local first = math.floor((scroll:GetVerticalScroll() or 0) / ROW) + 1
    local last = math.min(#results, first + math.ceil(scroll:GetHeight() / ROW))
    local used = 0
    for i = first, last do
        used = used + 1
        local row = rowPool[used] or ns.QuestRow.Create(scroll.content, Pick)
        rowPool[used] = row
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", 0, -(i - 1) * ROW)
        ns.QuestRow.Paint(row, results[i], frame.metrics.left, root == results[i], DB.Hit(results[i], query))
    end
    for i = used + 1, #rowPool do rowPool[i]:Hide() end
end

-- the way to the picked quest's goal (Plan): what the head counts and the total sums
local function Way() return root and ns.Plan.Path(ns.Plan.Goal(root)) or {} end

local function ChainHead()
    local counts = ns.Progress.Summary(Way())
    frame.chainTitle:SetText(root and DB.Name(root) or "")
    frame.back:SetShown(#chain > 0)
    frame.back.text:SetText(L.tabHome)
    frame.back:SetWidth(frame.back.text:GetStringWidth() + 30)
    local note = Window.cycle and L.cycle or (#chain == 1 and L.isolated or nil)
    frame.summary:SetText(root and (L.summary:format(counts.done, counts.total) .. (note and ("   " .. note) or "")) or "")
    T.Paint(frame.summary, Window.cycle and "warning" or "textDim")
    frame.progress:SetShown(#chain > 1)
    frame.progressFill:SetWidth(math.max(1, frame.progress:GetWidth() * counts.done / math.max(1, counts.total)))
    frame.progressFill:SetShown(counts.done > 0)
end

local function ChainTotal(y)
    local f = frame.total
    f:SetShown(#chain > 1)
    if #chain <= 1 then return y end
    local data = ns.Rewards.Chain(Way())
    local width = frame.metrics.right - 2 * S.space.inner
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT", S.space.inner, -(y + S.space.section))
    f:SetWidth(width)
    f.head:SetText(L.chainRewards)
    local has = ns.MiniRewards.Render(f.bar, width, data)
    local notes = {}
    if data.branches then notes[#notes + 1] = L.branchRewards end
    if (data.missing or 0) > 0 or (data.missingXP or 0) > 0 then notes[#notes + 1] = L.partial end
    f.note:SetWidth(width)
    f.note:SetText(table.concat(notes, ", "))
    f.note:ClearAllPoints()
    f.note:SetPoint("TOPLEFT", 0, -(18 + (has and S.size.icon + 6 or 0)))
    local h = 18 + (has and S.size.icon + 6 or 0) + (#notes > 0 and f.note:GetStringHeight() or 0)
    f:SetHeight(h)
    return y + S.space.section + h + S.space.pad
end

local fitted  -- the language and boost threshold the chips were fitted to

-- every chip as wide as its widest choice: a pick never moves the header row
local function FitChips()
    local key = L.search .. "|" .. tostring(S.Threshold())
    if fitted == key then return end
    fitted = key
    local function Labels(options)
        local out = {}
        for _, o in ipairs(options) do out[#out + 1] = o[2] end
        return out
    end
    local groups = Labels(DB.Groups())
    groups[#groups + 1] = DB.GroupName("all")
    frame.group:Fit(groups)
    frame.status:Fit(Labels(StatusOptions()))
    frame.faction:Fit(Labels(FactionOptions()))
    frame.reward:Fit(Labels(RewardOptions()))
    frame.favorite:Fit({ ns.Favorites.STAR .. L.favorites .. " (999)" })
    frame.boost:Fit({ L.boost, L.boostOn:format(S.Threshold()) })
end

function Window:Refresh()
    if not frame or not frame:IsShown() then return end
    FitChips()
    frame.search.hint:SetText(L.search)
    frame.group:Refresh()
    for _, o in ipairs(StatusOptions()) do
        if o[1] == status then frame.status:SetLabel(o[2], status ~= "all") end
    end
    for _, o in ipairs(FactionOptions()) do
        if o[1] == faction then frame.faction:SetLabel(o[2], faction ~= OwnFaction()) end
    end
    for _, o in ipairs(RewardOptions()) do
        if o[1] == reward then frame.reward:SetLabel(o[2], reward ~= "all") end
    end
    frame.favorite:SetLabel(ns.Favorites.STAR .. L.favorites .. " (" .. ns.Favorites.Count() .. ")", favorite)
    Window:BoostHeader()
    ns.Layout.Apply(frame)
    frame.resultTitle:SetText(Window:ResultTitle())
    frame.resultScroll.content:SetHeight(math.max(1, #results * ROW))
    self:RenderResults()
    frame.listEmpty:SetShown(#results == 0)
    frame.listEmpty:SetText(ns.Boost.Active() and L.boostEmpty:format(S.Threshold()) or L.empty)
    ChainHead()
    local width = frame.metrics.right
    local overview = #chain == 0
    frame.dash:SetShown(overview)
    frame.chainScroll:SetShown(not overview)
    if overview then ns.Dashboard.Render(frame.dash, width, frame.metrics.height) end
    local y, positions = 0, {}
    frame.timeline:SetShown(#chain > 0)
    if #chain > 0 then
        y, positions = ns.Timeline.Render(frame.timeline, chain, width - S.space.inner, open, root, Toggle)
    end
    y = ChainTotal(y)
    frame.chainScroll.content:SetHeight(math.max(1, y))
    frame.questPositions = positions
    local maxScroll = math.max(0, y - frame.chainScroll:GetHeight())
    local target = frame.chainScroll:GetVerticalScroll() or 0
    if self.scrollToRoot then
        self.scrollToRoot = false
        target = positions[root] and math.max(0, positions[root] - S.space.gap) or 0
    end
    frame.chainScroll:SetVerticalScroll(math.min(target, maxScroll))
end

local function Boosted(list)
    local out, value = {}, {}
    for _, id in ipairs(list) do
        local r = ns.Boost.Get(id)
        if r then out[#out + 1], value[id] = id, r.pct end
    end
    table.sort(out, function(a, b)
        if value[a] ~= value[b] then return value[a] > value[b] end
        return a < b
    end)
    return out
end

function Window:ResultTitle()
    if not ns.Boost.Active() then return L.count:format(#results) end
    local done, total, running, missing = ns.Boost.Progress()
    local tail = running and ("   " .. L.boostRating:format(done + (missing or 0), total))
        or ((missing or 0) > 0 and (", " .. L.boostMissing:format(missing)) or "")
    return (#results == 1 and L.boostCountOne or L.boostCount):format(#results, S.Threshold()) .. tail
end

function Window:BoostHeader()
    local on, available = ns.Boost.Active(), ns.Boost.Available()
    local label = on and L.boostOn:format(S.Threshold()) or L.boost
    if on and ns.Boost.Stale() then label = label .. ", " .. L.boostStale end
    frame.boost:SetLabel(label, on)
    T.Paint(frame.boost.text, available and (on and (ns.Boost.Stale() and "warning" or "accent") or "text") or "textMuted")
end

function Window:BoostChanged()
    if not frame or not frame:IsShown() then return end
    local _, _, running = ns.Boost.Progress()
    local now = GetTime()
    if running and self.boostAt and now - self.boostAt < 0.5 then return end
    self.boostAt = now
    self:Search(query, true)
end

-- started from the dialog: an old search text is cleared
local function StartBoost()
    if not ns.Boost.Start() then return end
    query = ""
    if frame.search:GetText() ~= "" then frame.search:SetText("") end
    Window:Search(query)
end

local function EndBoost()
    ns.Boost.Stop()
    Window:Search(query)
end

function Window:Search(text, keep)
    query = text or ""
    faction = faction or OwnFaction()
    results = DB.Search(query, group, status, faction, reward, favorite)
    if ns.Boost.Active() then results = Boosted(results) end
    if not keep then home = false end
    if home then
        root, open, chain = nil, nil, {}
    elseif not (keep and root and #chain > 0) or (autoRoot and results[1] ~= root) then
        local id = (query ~= "" or group ~= "all" or ns.Boost.Active()) and results[1] or nil
        root, open, autoRoot = id, id, id ~= nil
        if id then chain, self.cycle = DB.Chain(id) else chain, self.cycle = {}, false end
        self.scrollToRoot = true
    end
    -- events re-run the search: the list keeps its scroll
    if keep then
        local max = math.max(0, #results * ROW - frame.resultScroll:GetHeight())
        frame.resultScroll:SetVerticalScroll(math.min(frame.resultScroll:GetVerticalScroll() or 0, max))
    else
        frame.resultScroll:SetVerticalScroll(0)
    end
    self:Refresh()
end

function Window:Home()
    root, open, autoRoot, home, chain, self.cycle = nil, nil, false, true, {}, false
    self:Refresh()
end

function Window:Filter(newGroup, newStatus)
    group, status = newGroup or group, newStatus or status
    self:Search(query)
end

function Window:UpdateProgress()
    ns.Boost.Invalidate()  -- a quest may be done now
    if not frame or not frame:IsShown() then return end
    self:Search(query, true)
end

local function Pane(parent, role)
    local p = CreateFrame("Frame", nil, parent)
    T.Fill(p, role, "BACKGROUND"):SetAllPoints()
    return p
end

local function Header()
    local emblem = frame:CreateTexture(nil, "ARTWORK")
    emblem:SetTexture("Interface\\Icons\\INV_Misc_Book_09")
    emblem:SetSize(26, 26)
    emblem:SetPoint("TOPLEFT", S.space.pad, -13)
    emblem:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    local title = T.Text(frame, S.font.window, "accent")
    title:SetPoint("LEFT", emblem, "RIGHT", 10, 0)
    title:SetText("Sendit Quests")
    frame.titleWidth = 36 + title:GetStringWidth()
    local homeButton = CreateFrame("Button", nil, frame)  -- emblem and title: back to the overview
    homeButton:SetPoint("TOPLEFT", emblem, "TOPLEFT", -4, 4)
    homeButton:SetPoint("BOTTOMRIGHT", title, "BOTTOMRIGHT", 4, -6)
    T.Fill(homeButton, "hover", "HIGHLIGHT"):SetAllPoints()
    homeButton:SetScript("OnClick", function() Window:Home() end)
    homeButton:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:SetText(L.overviewTip, 1, 1, 1)
        GameTooltip:Show()
    end)
    homeButton:SetScript("OnLeave", function() GameTooltip:Hide() end)
    frame.homeButton = homeButton
    frame.close = Sendit.Widgets.Close(frame, function() frame:Hide() end)
    frame.close:SetPoint("TOPRIGHT", -10, -13)
    frame.search = W.Search(frame, L.search, function(text)
        -- layout can repeat OnTextChanged: an unchanged search keeps the pick
        if text ~= query then Window:Search(text) end
    end)
    frame.search:SetHeight(26)
    frame.search:SetTextInsets(26, 8, 0, 0)
    frame.search.hint:ClearAllPoints()
    frame.search.hint:SetPoint("LEFT", 26, 0)
    frame.search.hint:SetPoint("RIGHT", -8, 0)
    T.SetFont(frame.search, 12)
    local lens = T.Circle(frame.search, "textMuted", 9, "OVERLAY", 1)
    lens:SetPoint("LEFT", 9, 1)
    T.Circle(frame.search, "panelAlt", 6, "OVERLAY", 2):SetPoint("CENTER", lens, "CENTER")
    local handle = T.Fill(frame.search, "textMuted", "OVERLAY", 1)
    handle:SetSize(4, 1.5)
    handle:SetPoint("CENTER", lens, "CENTER", 4, -4)
    handle:SetRotation(math.rad(-45))
    frame.group = ns.GroupPicker.Create(frame, function() return group end, function(key) Window:Filter(key) end)
    frame.status = Sendit.Widgets.Chip(frame, function(self)
        W.ShowMenu(self, StatusOptions(), status, function(key) Window:Filter(nil, key) end)
    end)
    frame.faction = Sendit.Widgets.Chip(frame, function(self)
        W.ShowMenu(self, FactionOptions(), faction, function(key)
            faction = key
            Window:Search(query)
        end)
    end)
    frame.reward = Sendit.Widgets.Chip(frame, function(self)
        W.ShowMenu(self, RewardOptions(), reward, function(key)
            reward = key
            Window:Search(query)
        end)
    end)
    frame.favorite = Sendit.Widgets.Chip(frame, function()
        favorite = not favorite
        Window:Search(query)
    end)
    frame.favorite.chevron:Hide()  -- a switch, no menu
    frame.boost = Sendit.Widgets.Chip(frame, function(self)
        GameTooltip:Hide()
        ns.BoostDialog.Toggle(self, StartBoost, EndBoost)
    end)
    frame.boost.tip = function(tip)
        tip:SetText(L.boost, 1, 0.82, 0)
        local svc = Sendit.Service("upgrade")
        tip:AddLine(svc and L.boostHelp:format(svc.Spec() or "?") or L.boostNeedsUpgrade, 1, 1, 1, true)
    end
    local line = T.Fill(frame, S.surface.hairline, "BORDER")
    line:SetPoint("TOPLEFT", 0, -S.size.header)
    line:SetPoint("TOPRIGHT", 0, -S.size.header)
    line:SetHeight(1)
    -- the drag area must not cover the header controls
    for _, control in ipairs({ frame.homeButton, frame.search, frame.group, frame.status, frame.faction, frame.reward,
        frame.favorite, frame.boost, frame.close }) do
        control:SetFrameLevel(frame.drag:GetFrameLevel() + 2)
    end
end

local function ListPane()
    frame.list = Pane(frame, S.surface.list)
    frame.resultTitle = T.Text(frame.list, S.font.caption, "textMuted")
    frame.resultTitle:SetPoint("TOPLEFT", S.space.inner + 2, -10)
    frame.resultTitle:SetPoint("RIGHT", frame.list, "RIGHT", -S.space.inner, 0)  -- never into the chain pane
    frame.resultTitle:SetJustifyH("LEFT")
    frame.resultTitle:SetWordWrap(false)
    frame.resultScroll = W.ScrollArea(frame.list)
    frame.resultScroll:SetPoint("TOPLEFT", 0, -S.size.paneHead)
    frame.resultScroll:SetScript("OnVerticalScroll", function() Window:RenderResults() end)
    frame.listEmpty = T.Text(frame.list, S.font.meta, "textMuted")
    frame.listEmpty:SetPoint("TOP", 0, -S.size.paneHead - 40)
end

local function ChainPane()
    frame.chain = CreateFrame("Frame", nil, frame)
    local i = S.space.inner
    local back = CreateFrame("Button", nil, frame.chain)  -- a chain shown: the way back to the overview
    back:SetHeight(22)
    back:SetPoint("TOPLEFT", i, -3)
    T.Fill(back, "panelAlt", "BACKGROUND"):SetAllPoints()
    T.Fill(back, "hover", "HIGHLIGHT"):SetAllPoints()
    T.Border(back, "border")
    W.Chevron(back, "accent", "left"):SetPoint("LEFT", 10, 0)
    back.text = T.Text(back, "label", "accent")
    back.text:SetPoint("LEFT", 20, 0)
    back:SetScript("OnClick", function() Window:Home() end)
    back:Hide()
    frame.back = back
    frame.chainTitle = T.Text(frame.chain, "heading", "text")
    frame.chainTitle:SetPoint("LEFT", back, "RIGHT", 10, 0)
    frame.chainTitle:SetPoint("RIGHT", -i, 0)
    frame.chainTitle:SetJustifyH("LEFT")
    frame.chainTitle:SetWordWrap(false)
    frame.summary = T.Text(frame.chain, S.font.meta, "textDim")
    frame.summary:SetPoint("TOPLEFT", i, -32)
    local notice = CreateFrame("Frame", nil, frame.chain)
    notice:SetPoint("TOPLEFT", i, -4)
    notice:SetPoint("TOPRIGHT", -i, -4)
    notice:SetHeight(40)
    notice:SetFrameLevel(frame.chain:GetFrameLevel() + 20)
    T.Fill(notice, "panelAlt", "BACKGROUND"):SetAllPoints()
    local edge = T.Fill(notice, "accent", "ARTWORK")
    edge:SetPoint("TOPLEFT")
    edge:SetPoint("BOTTOMLEFT")
    edge:SetWidth(3)
    T.Border(notice, "accent")
    notice.text = T.Text(notice, "body", "text")
    notice.text:SetPoint("LEFT", 14, 0)
    notice.text:SetPoint("RIGHT", -14, 0)
    notice:Hide()
    function notice:SetText(text) self.text:SetText(text) end
    function notice:GetText() return self.text:GetText() end
    frame.notice = notice
    frame.progress = CreateFrame("Frame", nil, frame.chain)
    frame.progress:SetPoint("TOPLEFT", i, -50)
    frame.progress:SetHeight(3)
    T.Fill(frame.progress, "track", "BACKGROUND"):SetAllPoints()
    frame.progressFill = T.Fill(frame.progress, "success", "ARTWORK")
    frame.progressFill:SetPoint("TOPLEFT")
    frame.progressFill:SetHeight(3)
    frame.chainScroll = W.ScrollArea(frame.chain)
    frame.chainScroll:SetPoint("TOPLEFT", 0, -S.size.chainHead)
    frame.timeline = ns.Timeline.Create(frame.chainScroll.content)
    frame.timeline:SetPoint("TOPLEFT", S.space.inner, 0)
    local total = CreateFrame("Frame", nil, frame.chainScroll.content)
    total.head = T.Text(total, S.font.section, "accent")
    total.head:SetPoint("TOPLEFT")
    total.bar = ns.MiniRewards.Create(total, S.size.icon)
    total.bar:SetPoint("TOPLEFT", 0, -18)
    total.note = T.Text(total, S.font.meta, "textMuted")
    total.note:SetWordWrap(true)
    frame.total = total
    frame.dash = ns.Dashboard.Create(frame.chain, {
        faction = function(id) Window:Filter("rep:" .. id, "unfinished") end,
        region = function(key) Window:Filter(key) end,
        quest = function(id) Pick(id) end,
        menu = function(id) Window:Menu(id) end,
        refresh = function() Window:Refresh() end,
    })
    frame.dash:SetPoint("TOPLEFT")
end

local function Create()
    frame = CreateFrame("Frame", "SenditQuestsWindow", UIParent)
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
    tinsert(UISpecialFrames, "SenditQuestsWindow")
    local drag = CreateFrame("Frame", nil, frame)
    drag:SetPoint("TOPLEFT")
    drag:SetPoint("TOPRIGHT", -40, 0)
    drag:SetHeight(S.size.header)
    drag:SetFrameLevel(frame:GetFrameLevel() + 1)
    W.Movable(frame, drag)
    frame.drag = drag
    Header()
    ListPane()
    ChainPane()
    frame:SetScript("OnShow", function() Window:Refresh() end)
    frame:SetScript("OnHide", function() ns.GroupPicker.Hide() ns.BoostDialog.Hide() end)
    ns.Layout.Enable(frame)
end

function Window:OpenQuest(id)
    if not id then self:Open("") return end
    self:Open(tostring(id))
    if not frame or ns.disabled then return end
    Pick(id)
end

function Window:Open(text)
    if ns.disabled then return end
    if not frame then Create() end
    ns.Progress.Invalidate()
    frame:Front()
    if text ~= nil and ns.Boost.Active() then
        self:Search("", true)
    elseif text ~= nil then
        group, status, reward, favorite = "all", "all", "all", false
        frame.search:SetText(tostring(text))
        self:Search(tostring(text))
    elseif query == nil then self:Search("") else self:UpdateProgress() end
end

function Window:Hide() if frame then frame:Hide() end end

function Window:IsShown() return frame ~= nil and frame:IsShown() end

local cursor
local function AtCursor()
    cursor = cursor or CreateFrame("Frame", nil, UIParent)
    cursor:SetSize(1, 1)
    local x, y = GetCursorPosition()
    local scale = UIParent:GetEffectiveScale()
    cursor:ClearAllPoints()
    cursor:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", (x or 0) / scale, (y or 0) / scale)
    return cursor
end

function Window:Menu(id)
    local spots, options = ns.Track.Places(id), { { "chain", L.menuChain },
        { "favorite", ns.Favorites.Is(id) and L.favoriteRemove or L.favoriteAdd } }
    local g, f = spots.g, spots.f
    local same = g and f and g[1] == f[1] and g[2] == f[2] and g[3] == f[3]
    for _, entry in ipairs({ { "g", same and L.menuGiverTurnIn or L.menuGiver }, { "t", L.menuTarget },
                             { "f", L.menuTurnIn } }) do
        if spots[entry[1]] and not (same and entry[1] == "f") then options[#options + 1] = entry end
    end
    if ns.Guide.Following() then options[#options + 1] = { "stop", L.guideStop } end
    W.ShowMenu(AtCursor(), options, nil, function(key)
        if key == "chain" then self:Follow(id)
        elseif key == "favorite" then
            ns.Favorites.Toggle(id)
            if favorite then self:Search(query, true) else self:Refresh() end
        elseif key == "stop" then ns.Guide.Stop() if ns.LogRoute then ns.LogRoute.Refresh() end
        else self:Notice(ns.Track.Pin(id, key)) end
    end)
end

function Window:Follow(id)
    local text = self:Notice(ns.Guide.Start(id))
    if ns.LogRoute then ns.LogRoute.Refresh() end
    return text
end

function Window:Notice(text)
    if not frame then return text end
    frame.notice:SetText(text)
    frame.notice:Show()
    T.FadeIn(frame.notice, 0.2, 6)
    frame.noticeUntil = GetTime() + 6
    C_Timer.After(6.1, function()
        if frame.noticeUntil and GetTime() >= frame.noticeUntil then frame.notice:Hide() end
    end)
    return text
end

-- settings change often: repaint texts, never search again (a search sorts every quest)
Sendit.OnSettingsChanged(function()
    ns.GroupPicker.Hide()
    if frame then Window:Refresh() end
end)

Sendit:AddLauncher({
    module = ns.module,
    key = "quests", order = 30, icon = "Interface\\AddOns\\Sendit_Quests\\Media\\Icon", title = "Quests",
    toggle = function() if Window:IsShown() then Window:Hide() else Window:Open() end end,
    shown = function() return Window:IsShown() end,
})
