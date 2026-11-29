--[[
  NewsWindow: the "What's new" window (Sendit.News) - once per news id a few seconds after login, out of
  combat, when at least one item's addon is loaded; closing it (button, X, Escape) marks the id seen
  (SenditDB.newsSeen). /sendit news and the settings window open it again.
  Sendit.NewsWindow.Show(all) / Maybe()
]]
local _, ns = ...
local T, W = ns.Theme, ns.Widgets
local NewsWindow = {}
ns.NewsWindow = NewsWindow

local WIDTH, PAD, HEAD, ICON, GAP = 500, 22, 86, 38, 10
local win ---@type table
local cards = {}

-- the items of loaded addons; asked for by hand with none of them loaded: all
local function Items(all)
    local list = {}
    for _, item in ipairs(ns.News.items) do
        if C_AddOns.IsAddOnLoaded(item.addon) then list[#list + 1] = item end
    end
    if all and #list == 0 then return ns.News.items end
    return list
end

local function Card(parent)
    local c = CreateFrame("Frame", nil, parent)
    T.Fill(c, "panelAlt", "BACKGROUND"):SetAllPoints()
    local stripe = T.Fill(c, "accent", "ARTWORK")
    stripe:SetPoint("TOPLEFT")
    stripe:SetPoint("BOTTOMLEFT")
    stripe:SetWidth(3)
    c.icon = c:CreateTexture(nil, "ARTWORK")
    c.icon:SetSize(ICON, ICON)
    c.icon:SetPoint("TOPLEFT", 16, -14)
    c.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    local x = 16 + ICON + 14
    c.textWidth = WIDTH - 2 * PAD - x - 16
    c.title = T.Text(c, "heading", "text")
    c.title:SetPoint("TOPLEFT", x, -14)
    c.body = T.Text(c, "note", "textDim")
    c.body:SetPoint("TOPLEFT", c.title, "BOTTOMLEFT", 0, -6)
    c.howLabel = T.Text(c, "caption", "accent")
    c.how = T.Text(c, "small", "text")
    for _, fs in ipairs({ c.body, c.how }) do
        fs:SetWidth(c.textWidth)
        fs:SetJustifyH("LEFT")
        fs:SetWordWrap(true)
    end
    c.howLabel:SetPoint("TOPLEFT", c.body, "BOTTOMLEFT", 0, -9)
    c.how:SetPoint("TOPLEFT", c.howLabel, "BOTTOMLEFT", 0, -3)
    return c
end

local function Fill(all)
    local L = ns.NewsL
    win.title:SetText(L.TITLE)
    win.sub:SetText(("Sendit %s  ·  %s"):format(ns.version, ns.L.TAGLINE))
    win.again:SetText(L.AGAIN)
    win.ok:SetLabel(L.OK)
    local y = HEAD + 6
    local items = Items(all)
    for i, item in ipairs(items) do
        local c = cards[i] or Card(win)
        cards[i] = c
        c.icon:SetTexture(item.icon)
        c.title:SetText(L[item.key .. "_T"])
        c.body:SetText(L[item.key])
        c.howLabel:SetText(L.HOW:upper())
        c.how:SetText(L[item.key .. "_HOW"])
        local h = 14 + (c.title:GetStringHeight() or 0) + 6 + (c.body:GetStringHeight() or 0) + 9
            + (c.howLabel:GetStringHeight() or 0) + 3 + (c.how:GetStringHeight() or 0) + 14
        h = math.max(h, ICON + 28)
        c:ClearAllPoints()
        c:SetPoint("TOPLEFT", PAD, -y)
        c:SetPoint("RIGHT", -PAD, 0)
        c:SetHeight(h)
        c:Show()
        y = y + h + GAP
    end
    for i = #items + 1, #cards do cards[i]:Hide() end
    win:SetHeight(y - GAP + 18 + 28 + PAD)
    return #items > 0
end

local function Build()
    win = CreateFrame("Frame", "SenditNews", UIParent)
    ns.ownFrames[win] = true
    tinsert(UISpecialFrames, "SenditNews")  -- Escape closes it
    win:SetWidth(WIDTH)
    win:SetPoint("CENTER", 0, 40)
    win:SetFrameStrata("DIALOG")
    win:SetToplevel(true)
    win:EnableMouse(true)
    win:Hide()
    W.Movable(win, win)

    local shadow = T.Fill(win, "shadow", "BACKGROUND", -8)
    shadow:SetPoint("TOPLEFT", -6, 6)
    shadow:SetPoint("BOTTOMRIGHT", 6, -6)
    T.Fill(win, "bg", "BACKGROUND", -7):SetAllPoints()
    local sky = T.Fill(win, "sky", "BACKGROUND", -6)
    sky:SetPoint("TOPLEFT")
    sky:SetPoint("TOPRIGHT")
    sky:SetHeight(HEAD)
    T.Gradient(sky, "sky", "bg", 1, 0)
    local edges = T.Border(win, "border")
    T.Decorate(win, "window", { level = 20, onApply = function(_, on)
        for _, e in ipairs(edges) do e:SetShown(not on) end
    end })

    local logo = win:CreateTexture(nil, "ARTWORK")
    logo:SetTexture(ns.ICON)
    logo:SetSize(44, 44)
    logo:SetPoint("TOPLEFT", PAD, -PAD)
    win.title = T.Text(win, "hero", "text")
    win.title:SetPoint("TOPLEFT", logo, "TOPRIGHT", 14, -2)
    win.sub = T.Text(win, "small", "textMuted")
    win.sub:SetPoint("TOPLEFT", win.title, "BOTTOMLEFT", 0, -5)
    local close = W.Close(win, function() win:Hide() end)
    close:SetPoint("TOPRIGHT", -8, -8)

    win.ok = W.Button(win, "", function() win:Hide() end, "primary")
    win.ok:SetPoint("BOTTOMRIGHT", -PAD, PAD)
    win.again = T.Text(win, "caption", "textMuted")
    win.again:SetPoint("LEFT", win, "BOTTOMLEFT", PAD, PAD + 14)

    win:SetScript("OnHide", function() if ns.db then ns.db.newsSeen = ns.News.id end end)
end

-- all: by hand (/sendit news, the settings window) - every item when no addon of them is loaded
function NewsWindow.Show(all)
    if not win then Build() end
    if not Fill(all) then return end
    win:Show()
    T.FadeIn(win, 0.35, 12)
end

-- after login: only an unseen id, never in combat
function NewsWindow.Maybe()
    if not ns.db or ns.db.newsSeen == ns.News.id or #Items() == 0 then return end
    if InCombatLockdown() then
        local wait = CreateFrame("Frame")
        wait:RegisterEvent("PLAYER_REGEN_ENABLED")
        wait:SetScript("OnEvent", function(self)
            self:UnregisterAllEvents()
            NewsWindow.Maybe()
        end)
        return
    end
    NewsWindow.Show()
end

function ns.commands.news() NewsWindow.Show(true) end

ns.OnReady(function() C_Timer.After(4, NewsWindow.Maybe) end)
