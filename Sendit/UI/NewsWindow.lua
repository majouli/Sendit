--[[
  NewsWindow: the "What's new" window - a few seconds after login, out of combat, the entries the player
  has not seen yet (News.Unseen: the loaded addons' own, over every version missed, each version under its
  number when there are several); closing it (button, X, Escape) marks them seen. /sendit news and the
  settings window show the newest version's entries again.
  Sendit.NewsWindow.Show(entries) / Maybe()
]]
local _, ns = ...
local T, W = ns.Theme, ns.Widgets
local NewsWindow = {}
ns.NewsWindow = NewsWindow

local WIDTH, PAD, HEAD, ICON, GAP = 500, 22, 86, 38, 10
local win ---@type table
local cards, heads = {}, {}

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

local function Head(i)
    heads[i] = heads[i] or T.Text(win, "caption", "accent")
    return heads[i]
end

-- the entries as cards, under their version number when they span several; false when there are none
local function Fill(entries)
    local L = ns.NewsL
    win.title:SetText(L.TITLE)
    win.sub:SetText(("Sendit %s  ·  %s"):format(ns.version, ns.L.TAGLINE))
    win.again:SetText(L.AGAIN)
    win.ok:SetLabel(L.OK)
    local several = #entries > 0 and entries[#entries].version ~= entries[1].version
    local y, usedHeads, version = HEAD + 6, 0, nil
    for i, entry in ipairs(entries) do
        if several and entry.version ~= version then
            version = entry.version
            usedHeads = usedHeads + 1
            local h = Head(usedHeads)
            h:ClearAllPoints()
            h:SetPoint("TOPLEFT", PAD + 2, -y)
            h:SetText("SENDIT " .. version)
            h:Show()
            y = y + (h:GetStringHeight() or 12) + 6
        end
        local c = cards[i] or Card(win)
        cards[i] = c
        local title, text, how = ns.News.Text(entry)
        c.icon:SetTexture(entry.icon)
        local own = type(entry.icon) == "string" and entry.icon:find("AddOns", 1, true)
        c.icon:SetTexCoord(own and 0 or 0.08, own and 1 or 0.92, own and 0 or 0.08, own and 1 or 0.92)  -- game icons lose their frame
        c.title:SetText(title or "")
        c.body:SetText(text or "")
        c.howLabel:SetText(L.HOW:upper())
        c.how:SetText(how or "")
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
    for i = #entries + 1, #cards do cards[i]:Hide() end
    for i = usedHeads + 1, #heads do heads[i]:Hide() end
    win:SetHeight(y - GAP + 18 + 28 + PAD)
    return #entries > 0
end

local function Build()
    win = CreateFrame("Frame", "SenditNews", UIParent)
    ns.ownFrames[win] = true
    tinsert(UISpecialFrames, "SenditNews")  -- Escape closes it
    win:SetWidth(WIDTH)
    win:SetPoint("CENTER", 0, 40)
    win:SetFrameStrata("DIALOG")
    win:SetToplevel(true)
    win:SetClampedToScreen(true)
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

    win:SetScript("OnHide", ns.News.MarkSeen)
end

function NewsWindow.Show(entries)
    if not win then Build() end
    if not Fill(entries or ns.News.Newest()) then return end
    win:Show()
    T.FadeIn(win, 0.35, 12)
end

-- after login: only unseen entries, never in combat
function NewsWindow.Maybe()
    if not ns.db then return end
    local unseen = ns.News.Unseen()
    if #unseen == 0 then return end
    if InCombatLockdown() then
        local wait = CreateFrame("Frame")
        wait:RegisterEvent("PLAYER_REGEN_ENABLED")
        wait:SetScript("OnEvent", function(self)
            self:UnregisterAllEvents()
            NewsWindow.Maybe()
        end)
        return
    end
    NewsWindow.Show(unseen)
end

function ns.commands.news() NewsWindow.Show() end

ns.OnReady(function() C_Timer.After(4, NewsWindow.Maybe) end)
