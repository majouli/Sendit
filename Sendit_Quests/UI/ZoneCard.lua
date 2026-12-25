--[[
  ZoneCard: the one quiet card of the zone hints (ZoneHints) - top centre, below the zone text: what is worth doing
  here, one row per hint (at most three): a key step (take / continue / turn in, the goal at the end of its way), a
  quest worth having to take here, a chain worth starting whose step is here (its start named), or a quest to take or
  turn in here whose reward makes the character stronger (its gain). Rows with a
  reward show it. A click on a row (its icon too; elsewhere on the card: the first row) pins its place on the map (a
  chain: its start) and closes the card, Shift-click opens the journal at the quest; a place the map cannot show is
  said on the card. The close button dismisses the key goals shown for this character. Leaves on its own after LIFE
  seconds. Clicks go to the debug log (Sendit debug mode).
  No chat line, no sound, no waypoint unasked. Our own named frame.
  ZoneCard.Show(hints)
]]
local _, ns = ...
local ZoneCard = {}
ns.ZoneCard = ZoneCard
local T, L = Sendit.Theme, ns.L
local WIDTH, PAD, ICON, GAP, LIFE = 380, 14, 30, 10, 30
local card, shown = nil, 0

local function Pin(h)
    if h.what == "chain" then return h.start, "g" end
    return h.id, h.what == "take" and "g" or h.kind
end

local function Act(c, hint)
    if not hint then return end
    local id, kind = Pin(hint)
    if IsShiftKeyDown() then
        Sendit.Debug.Log("quests", "zone card: journal", id)
        ns.Window:OpenQuest(id)
        c:Hide()
        return
    end
    local text = ns.Track.Pin(id, kind)
    local pinned = ns.MapPin.Get() ~= nil and ns.MapPin.Get().quest == id
    Sendit.Debug.Log("quests", "zone card: pin", hint.what, id, kind, pinned and "shown" or "not shown", text)
    if pinned then
        c:Hide()
    else
        c.notice:SetText(text)
        c.notice:Show()
    end
end

local function Row(c, i)
    local r = CreateFrame("Button", nil, c)
    r:RegisterForClicks("LeftButtonUp")
    T.Fill(r, "hover", "HIGHLIGHT"):SetAllPoints()
    r.icon = ns.RewardIcon.Create(r, ICON)
    r.icon:SetPoint("TOPLEFT", 0, -2)
    r.icon:SetScript("OnClick", function() Act(c, r.hint) end)
    r.step = T.Text(r, "body", "text")
    r.step:SetWordWrap(true)
    r.goal = T.Text(r, "small", "textDim")
    r.goal:SetWordWrap(true)
    r:SetScript("OnClick", function(self) Act(c, self.hint) end)
    r:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:SetText(L.hintClick, 1, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    r:SetScript("OnLeave", function() GameTooltip:Hide() end)
    c.rows[i] = r
    return r
end

local function Build()
    local c = CreateFrame("Button", "SenditQuestsZoneCard", UIParent)
    c:SetSize(WIDTH, 96)
    c:SetPoint("TOP", UIParent, "TOP", 0, -150)
    c:SetFrameStrata("MEDIUM")
    c:SetClampedToScreen(true)
    c:RegisterForClicks("LeftButtonUp")
    c:SetScript("OnClick", function(self) Act(self, self.hints and self.hints[1]) end)
    Sendit.ownFrames[c] = true
    T.Fill(c, "panel"):SetAllPoints()
    T.Border(c, "border")
    c.bar = T.Fill(c, "accent", "ARTWORK")
    c.bar:ClearAllPoints()
    c.bar:SetPoint("TOPLEFT")
    c.bar:SetPoint("BOTTOMLEFT")
    c.bar:SetWidth(3)
    c.caption = T.Text(c, "caption", "accent")
    c.caption:SetPoint("TOPLEFT", PAD, -PAD + 2)
    c.rows = {}
    c.notice = T.Text(c, "small", "warning")
    c.notice:SetWidth(WIDTH - 2 * PAD - 16)
    c.notice:SetWordWrap(true)
    c.close = Sendit.Widgets.Close(c, function()
        for _, h in ipairs(c.hints or {}) do
            if h.what == "key" then ns.ZoneHints.Dismiss(h.goal) end
        end
        c:Hide()
    end)
    c.close:SetPoint("TOPRIGHT", -4, -4)
    return c
end

function ZoneCard.Show(hints)
    local c = card or Build()
    card = c
    c.hints = hints
    c.caption:SetText(L.hintTitle)
    local y = PAD + c.caption:GetStringHeight() + 8
    local inner = WIDTH - 2 * PAD - 16
    for i, h in ipairs(hints) do
        local r = c.rows[i] or Row(c, i)
        r.hint = h
        local item = h.item or nil
        r.icon:SetShown(item ~= nil)
        if item then r.icon:Set(item, 1) end
        local left = item and (ICON + 8) or 0
        r.step:ClearAllPoints()
        r.step:SetPoint("TOPLEFT", left, 0)
        r.step:SetWidth(inner - left)
        r.goal:ClearAllPoints()
        r.goal:SetPoint("TOPLEFT", r.step, "BOTTOMLEFT", 0, -3)
        r.goal:SetWidth(inner - left)
        local step, goal = ns.ZoneHints.Describe(h)
        r.step:SetText(step)
        r.goal:SetText(goal)
        T.Paint(r.step, (h.elite and "warning") or "text")
        local height = math.max(item and ICON + 4 or 0, r.step:GetStringHeight() + 3 + r.goal:GetStringHeight())
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", PAD, -y)
        r:SetSize(inner, height)
        r:Show()
        y = y + height + GAP
    end
    for i = #hints + 1, #c.rows do c.rows[i]:Hide() end
    c.notice:ClearAllPoints()
    c.notice:SetPoint("TOPLEFT", PAD, -(y - GAP + 4))
    c.notice:SetText("")
    c.notice:Hide()
    c:SetHeight(y - GAP + PAD + 14)
    c:Show()
    T.FadeIn(c, 0.25, 8)
    shown = shown + 1
    local mine = shown
    C_Timer.After(LIFE, function() if mine == shown then c:Hide() end end)
end
