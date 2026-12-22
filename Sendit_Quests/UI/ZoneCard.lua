--[[
  ZoneCard: the one quiet card of a zone hint (ZoneHints) - top centre, below the zone text: what is worth doing
  here, the step (take / continue / turn in) and the goal at the end of its way. A click opens the journal at the
  step, "Show on map" pins the place, the close button dismisses the goal for this character. Leaves on its own
  after LIFE seconds. No chat line, no sound, no waypoint unasked. Our own named frame.
  ZoneCard.Show(hint)
]]
local _, ns = ...
local ZoneCard = {}
ns.ZoneCard = ZoneCard
local T, L = Sendit.Theme, ns.L
local WIDTH, PAD, LIFE = 360, 14, 30
local ACTIONS = { take = "hintTake", continue = "hintContinue", turnIn = "hintTurnIn" }
local card, shown = nil, 0

local function Build()
    local card = CreateFrame("Button", "SenditQuestsZoneCard", UIParent)
    card:SetSize(WIDTH, 96)
    card:SetPoint("TOP", UIParent, "TOP", 0, -150)
    card:SetFrameStrata("MEDIUM")
    card:SetClampedToScreen(true)
    Sendit.ownFrames[card] = true
    T.Fill(card, "panel"):SetAllPoints()
    T.Border(card, "border")
    card.bar = T.Fill(card, "accent", "ARTWORK")
    card.bar:ClearAllPoints()
    card.bar:SetPoint("TOPLEFT")
    card.bar:SetPoint("BOTTOMLEFT")
    card.bar:SetWidth(3)
    card.caption = T.Text(card, "caption", "accent")
    card.caption:SetPoint("TOPLEFT", PAD, -PAD + 2)
    card.step = T.Text(card, "body", "text")
    card.step:SetPoint("TOPLEFT", card.caption, "BOTTOMLEFT", 0, -6)
    card.step:SetWidth(WIDTH - 2 * PAD - 16)
    card.step:SetWordWrap(true)
    card.goal = T.Text(card, "small", "textDim")
    card.goal:SetPoint("TOPLEFT", card.step, "BOTTOMLEFT", 0, -4)
    card.goal:SetWidth(WIDTH - 2 * PAD - 16)
    card.goal:SetWordWrap(true)
    card.map = Sendit.Widgets.Button(card, L.hintMap, function()
        if card.hint then ns.Track.Pin(card.hint.id, card.hint.kind) end
    end)
    card.map:SetPoint("BOTTOMRIGHT", -PAD, PAD - 4)
    card.close = Sendit.Widgets.Close(card, function()
        if card.hint then ns.ZoneHints.Dismiss(card.hint.goal) end
        card:Hide()
    end)
    card.close:SetPoint("TOPRIGHT", -4, -4)
    card:SetScript("OnClick", function()
        if card.hint then ns.Window:OpenQuest(card.hint.id) end
        card:Hide()
    end)
    return card
end

function ZoneCard.Show(hint)
    local c = card or Build()
    card = c
    c.hint = hint
    c.caption:SetText(L.hintTitle)
    c.step:SetText(L[ACTIONS[hint.action]]:format(ns.Database.Name(hint.id)))
    c.goal:SetText(L.hintGoal:format(ns.Database.Name(hint.goal)))
    c:SetHeight(PAD + c.caption:GetStringHeight() + 6 + c.step:GetStringHeight() + 4
        + c.goal:GetStringHeight() + 12 + c.map:GetHeight() + PAD)
    c:Show()
    T.FadeIn(c, 0.25, 8)
    shown = shown + 1
    local mine = shown
    C_Timer.After(LIFE, function() if mine == shown then c:Hide() end end)
end
