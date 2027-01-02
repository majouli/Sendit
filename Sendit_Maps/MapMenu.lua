--[[
  MapMenu: the cog's panel of the map window and the compact map - the map's look as three picture cards (drawn,
  Blizzard's, rooms; each card shows the instance open in that look's own tiles, a gold bar glides to the one picked)
  and four switches (bosses, quests, cave maps, compact map), each switching its whole group of marks; ways, entrances
  and doors always show. A link at the bottom opens the Maps page with every single switch.
  Closes on a click elsewhere (the click still reaches what lies there), Escape or its cog again.
  MapMenu.Show(anchor[, id]) (id: the instance whose tiles the cards show; else the window's, the player's, the last);
  MapMenu.Shown();  MapMenu.Hide()
]]
local _, ns = ...
local T, W = Sendit.Theme, Sendit.Widgets
local L = ns.L
local MapMenu = {}
ns.MapMenu = MapMenu

local WIDTH, PAD, GAP = 312, 16, 8
local CARD_H, THUMB_H = 86, 58
local ROW_H = 46
local GLIDE = 0.18  -- s the gold bar glides to the card picked

local menu, anchorBtn

-- the profile switches each row stands for (on when any is on; a click sets them all)
local ROWS = {
    { key = "bosses", glyph = "skull", label = "marksBosses", desc = "menuBossesDesc", keys = { "markBosses", "markBossNames" } },
    { key = "quests", glyph = "quest", label = "marksQuests", desc = "menuQuestsDesc",
      keys = { "markQuestOpen", "markQuestActive", "markQuestReady", "questGoals" } },
    { key = "caves", glyph = "portal", label = "caves", desc = "menuCavesDesc", keys = { "caves", "caveQuests", "caveDoors" } },
    { key = "compact", glyph = "area", label = "compact", desc = "menuCompactDesc", keys = { "overlay" }, offByDefault = true },
}
MapMenu.ROWS = ROWS

local STYLES = { { "drawn", "styleDrawn" }, { "blizzard", "styleBlizzard" }, { "rooms", "styleRooms" } }

local function Profile() return ns.module.profile end

local function IsOn(row)
    local p = Profile()
    for _, k in ipairs(row.keys) do
        if row.offByDefault then
            if p[k] == true then return true end
        elseif p[k] ~= false then
            return true
        end
    end
    return false
end

local function SetOn(row, on)
    local p = Profile()
    for _, k in ipairs(row.keys) do p[k] = on end
    Sendit.SettingsChanged()
    if row.key == "compact" and on and not ns.Catalog.Has(ns.Catalog.Spot()) and ns.Window.Say then
        ns.Window.Say(L.compactLater)  -- outside an instance nothing appears yet: say where it will
    end
end

-- the instance's own picture for a look's card: file, texcoords { l, r, t, b } | nil
local function Thumb(id, style)
    if style == "blizzard" then
        local drawn = ns.Art.Has(id) and ns.Art.Floor(id, 1)
        if not drawn then return nil end
        if drawn.file then  -- one picture (a hand-drawn map, Blizzard's completed): its middle, in its crop
            local crop = type(drawn.crop) == "table" and drawn.crop or { 1, drawn.crop or 1 }
            return drawn.file, { crop[1] * 0.2, crop[1] * 0.8, crop[2] * 0.25, crop[2] * 0.75 }
        end
        local tiles = drawn.tiles
        if not tiles or #tiles == 0 then return nil end
        return tiles[math.ceil(#tiles / 2)], { 0.18, 0.82, 0.25, 0.75 }
    end
    local map = ns.maps[id]
    if not (map and map.w and map.groups) then return nil end
    local best, bestD  -- the room tile nearest the map's middle (a corner tile is mostly dark)
    for _, g in ipairs(map.groups) do
        for _, t in ipairs(g.tiles or {}) do
            local d = (t[2] + t[4] / 2 - map.w / 2) ^ 2 + (t[3] + t[5] / 2 - map.h / 2) ^ 2
            if not bestD or d < bestD then best, bestD = t[1], d end
        end
    end
    return best, { 0.1, 0.9, 0.2, 0.8 }
end

local function Caption(parent, key)
    local fs = T.Text(parent, "caption", "textMuted")
    fs.key = key
    return fs
end

local function BuildCard(parent, i)
    local c = CreateFrame("Button", nil, parent)
    c.style = STYLES[i][1]
    c.labelKey = STYLES[i][2]
    c:SetSize((WIDTH - 2 * PAD - (#STYLES - 1) * GAP) / #STYLES, CARD_H)
    c.frameBg = T.Fill(c, "panelAlt", "BACKGROUND")
    c.frameBg:SetPoint("TOPLEFT", 0, 0)
    c.frameBg:SetPoint("TOPRIGHT", 0, 0)
    c.frameBg:SetHeight(THUMB_H)
    c.rim = T.Fill(c, "shadow", "BORDER")  -- the drawn look's ink rim, a shade under the picture
    c.rim:SetPoint("TOPLEFT", 3, -3)
    c.rim:SetPoint("BOTTOMRIGHT", c.frameBg, "BOTTOMRIGHT", -1, 1)
    c.thumb = c:CreateTexture(nil, "ARTWORK")
    c.thumb:SetPoint("TOPLEFT", 1, -1)
    c.thumb:SetPoint("BOTTOMRIGHT", c.frameBg, "BOTTOMRIGHT", -1, 1)
    c.edges = T.Border(c, "border")
    for _, e in ipairs(c.edges) do e:ClearAllPoints() end
    c.edges[1]:SetPoint("TOPLEFT", c.frameBg)
    c.edges[1]:SetPoint("TOPRIGHT", c.frameBg)
    c.edges[2]:SetPoint("BOTTOMLEFT", c.frameBg)
    c.edges[2]:SetPoint("BOTTOMRIGHT", c.frameBg)
    c.edges[3]:SetPoint("TOPLEFT", c.frameBg)
    c.edges[3]:SetPoint("BOTTOMLEFT", c.frameBg)
    c.edges[4]:SetPoint("TOPRIGHT", c.frameBg)
    c.edges[4]:SetPoint("BOTTOMRIGHT", c.frameBg)
    c.label = T.Text(c, "label", "textDim")
    c.label:SetPoint("TOP", c.frameBg, "BOTTOM", 0, -7)
    c.none = CreateFrame("Frame", nil, c)  -- Blizzard drew no map of this instance
    c.none:SetSize(16, 16)
    c.none:SetPoint("CENTER", c.frameBg, "CENTER")
    T.Circle(c.none, "warning", 16, "OVERLAY"):SetPoint("CENTER")
    local mark = T.Text(c.none, "caption", "onAccent", "OVERLAY")
    T.NoShadow(mark)
    mark:SetPoint("CENTER")
    mark:SetText("!")
    c:SetScript("OnEnter", function(self)
        if not self.picked then for _, e in ipairs(self.edges) do T.Paint(e, "textMuted") end end
        if self.thumb:IsShown() and not self.disabled then self.thumb:SetAlpha(1) end
        if self.disabled then
            GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
            GameTooltip:SetText(L.noBlizzard, T.Color("warning"))
            GameTooltip:AddLine(L.noBlizzardTip, 1, 1, 1, true)
            GameTooltip:Show()
        end
    end)
    c:SetScript("OnLeave", function(self)
        GameTooltip:Hide()
        menu:PaintCards()
    end)
    c:SetScript("OnClick", function(self)
        if self.disabled or self.picked then return end
        PlaySound(SOUNDKIT.IG_MAINMENU_OPTION)
        Profile().mapStyle = self.style
        Sendit.SettingsChanged()
        menu:PaintCards(true)
    end)
    return c
end

local function BuildRow(parent, row)
    local r = CreateFrame("Button", nil, parent)
    r:SetHeight(ROW_H)
    r.row = row
    T.Fill(r, "hover", "HIGHLIGHT"):SetAllPoints()
    r.icon = r:CreateTexture(nil, "ARTWORK")
    r.icon:SetSize(18, 18)
    r.icon:SetPoint("LEFT", PAD, 0)
    r.label = T.Text(r, "label", "text")
    r.label:SetPoint("TOPLEFT", r.icon, "TOPRIGHT", 12, 6)
    r.desc = T.Text(r, "small", "textMuted")
    r.desc:SetPoint("TOPLEFT", r.label, "BOTTOMLEFT", 0, -3)
    r.desc:SetPoint("RIGHT", -PAD - 48, 0)
    r.desc:SetJustifyH("LEFT")
    r.desc:SetWordWrap(false)
    r.switch = W.Switch(r, function() return IsOn(row) end, function(v) SetOn(row, v) r:Paint() end)
    r.switch:SetPoint("RIGHT", -PAD, 0)
    function r:Paint()
        local on = IsOn(row)
        Sendit.Glyphs.Set(self.icon, row.glyph, on and "accent" or "textMuted")
        T.Paint(self.label, on and "text" or "textDim")
        self.switch:Refresh()
    end
    r:SetScript("OnClick", function(self)
        PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
        SetOn(row, not IsOn(row))
        self:Paint()
    end)
    return r
end

local function Build()
    menu = CreateFrame("Frame", "SenditMapMenu", UIParent)
    Sendit.ownFrames[menu] = true
    menu:SetFrameStrata("FULLSCREEN_DIALOG")
    menu:SetClampedToScreen(true)
    menu:SetWidth(WIDTH)
    menu:EnableMouse(true)
    menu:Hide()
    tinsert(UISpecialFrames, "SenditMapMenu")
    local shade = menu:CreateTexture(nil, "BACKGROUND", nil, -2)  -- a soft drop shadow
    shade:SetTexture(T.WHITE)
    shade:SetPoint("TOPLEFT", 4, -6)
    shade:SetPoint("BOTTOMRIGHT", 6, -8)
    T.Paint(shade, "shadow")
    T.Fill(menu, "panel", "BACKGROUND"):SetAllPoints()
    T.Border(menu, "border")
    local top = T.Fill(menu, "accent", "ARTWORK")  -- a gold hairline on top
    top:SetPoint("TOPLEFT", 1, -1)
    top:SetPoint("TOPRIGHT", -1, -1)
    top:SetHeight(2)

    menu.captions = {}
    local styleCap = Caption(menu, "menuStyle")
    styleCap:SetPoint("TOPLEFT", PAD, -PAD)
    menu.captions[1] = styleCap
    menu.cards = {}
    for i = 1, #STYLES do
        local c = BuildCard(menu, i)
        c:SetPoint("TOPLEFT", PAD + (i - 1) * (c:GetWidth() + GAP), -PAD - 20)
        menu.cards[i] = c
    end
    menu.bar = CreateFrame("Frame", nil, menu)  -- glides under the card picked
    menu.bar:SetSize(menu.cards[1]:GetWidth() - 24, 2)
    T.Fill(menu.bar, "accent", "OVERLAY"):SetAllPoints()
    menu.glide = menu.bar:CreateAnimationGroup()
    menu.glideMove = menu.glide:CreateAnimation("Translation")
    menu.glideMove:SetSmoothing("IN_OUT")
    menu.glideMove:SetDuration(GLIDE)
    menu.glide:SetScript("OnFinished", function() menu:PlaceBar() end)

    local rule = T.Fill(menu, "divider", "ARTWORK")
    rule:SetHeight(1)
    rule:SetPoint("TOPLEFT", PAD, -PAD - 20 - CARD_H - 14)
    rule:SetPoint("TOPRIGHT", -PAD, -PAD - 20 - CARD_H - 14)
    local showCap = Caption(menu, "menuShow")
    showCap:SetPoint("TOPLEFT", rule, "BOTTOMLEFT", 0, -14)
    menu.captions[2] = showCap
    menu.rows = {}
    for i, row in ipairs(ROWS) do
        local r = BuildRow(menu, row)
        r:SetPoint("TOPLEFT", showCap, "BOTTOMLEFT", -PAD, -6 - (i - 1) * ROW_H)
        r:SetPoint("RIGHT", menu, "RIGHT", 0, 0)
        menu.rows[i] = r
    end
    local foot = T.Fill(menu, "divider", "ARTWORK")
    foot:SetHeight(1)
    foot:SetPoint("TOPLEFT", menu.rows[#ROWS], "BOTTOMLEFT", PAD, -6)
    foot:SetPoint("TOPRIGHT", menu.rows[#ROWS], "BOTTOMRIGHT", -PAD, -6)
    menu.all = CreateFrame("Button", nil, menu)
    menu.all:SetHeight(34)
    menu.all:SetPoint("TOPLEFT", foot, "BOTTOMLEFT", 0, 0)
    menu.all:SetPoint("TOPRIGHT", foot, "BOTTOMRIGHT", 0, 0)
    menu.all.text = T.Text(menu.all, "small", "textDim")
    menu.all.text:SetPoint("LEFT", 0, 0)
    menu.all.chevron = W.Chevron(menu.all, "textDim", "right")
    menu.all.chevron:SetPoint("LEFT", menu.all.text, "RIGHT", 8, 0)
    menu.all:SetScript("OnEnter", function(self) T.Paint(self.text, "accent") end)
    menu.all:SetScript("OnLeave", function(self) T.Paint(self.text, "textDim") end)
    menu.all:SetScript("OnClick", function()
        MapMenu.Hide()
        Sendit.Options:Show("maps")
    end)
    menu:SetHeight(PAD + 20 + CARD_H + 14 + 1 + 14 + 14 + 6 + #ROWS * ROW_H + 6 + 1 + 34 + 4)

    menu:RegisterEvent("GLOBAL_MOUSE_DOWN")
    menu:SetScript("OnEvent", function(self)
        if not self:IsShown() or self:IsMouseOver() then return end
        if anchorBtn and anchorBtn:IsMouseOver() then return end  -- its cog toggles it itself
        MapMenu.Hide()
    end)
    menu:SetScript("OnHide", function()
        if anchorBtn and anchorBtn.SetActive then anchorBtn:SetActive(false) end
    end)

    function menu:PlaceBar()
        local picked
        for _, c in ipairs(self.cards) do if c.picked then picked = c end end
        self.bar:ClearAllPoints()
        self.bar:SetShown(picked ~= nil)
        if picked then self.bar:SetPoint("TOP", picked.frameBg, "BOTTOM", 0, -1) end
        self.barAt = picked
    end

    function menu:PaintCards(glide)
        local style, from = ns.Catalog.Style(), self.barAt
        local shown = ns.Catalog.Look(self.id) == "art" and "blizzard" or style  -- no rooms: the drawn map shows
        for _, c in ipairs(self.cards) do
            local file, coords = Thumb(self.id, c.style)
            c.disabled = c.style == "blizzard" and file == nil or (c.style ~= "blizzard" and not ns.Catalog.HasRooms(self.id))
            c.picked = c.style == shown and not c.disabled
            c.label:SetText(L[c.labelKey])
            T.Paint(c.label, c.picked and "accent" or (c.disabled and "textMuted" or "textDim"))
            for _, e in ipairs(c.edges) do T.Paint(e, c.picked and "accent" or "border") end
            c.none:SetShown(c.style == "blizzard" and file == nil)
            c.rim:SetShown(c.style == "drawn" and file ~= nil)
            if file and coords then
                c.thumb:SetTexture(file)
                c.thumb:SetTexCoord(coords[1], coords[2], coords[3], coords[4])
                c.thumb:SetDesaturated(c.style == "drawn")
                c.thumb:SetAlpha(c.disabled and 0.3 or (c.picked and 1 or 0.7))
                c.thumb:Show()
            else
                c.thumb:Hide()
            end
        end
        local to
        for _, c in ipairs(self.cards) do if c.picked then to = c end end
        if glide and from and to and from ~= to and T.Animated() then
            local dx = (to:GetLeft() or 0) - (from:GetLeft() or 0)
            self.glide:Stop()
            self.glideMove:SetOffset(dx, 0)
            self.glide:Play()
        else
            self:PlaceBar()
        end
    end

    function menu:Paint()
        for _, cap in ipairs(self.captions) do cap:SetText(L[cap.key]:upper()) end
        self:PaintCards()
        for _, r in ipairs(self.rows) do
            r.label:SetText(L[r.row.label])
            r.desc:SetText(L[r.row.desc])
            r:Paint()
        end
        self.all.text:SetText(L.menuAll)
    end
end

function MapMenu.Shown() return menu ~= nil and menu:IsShown() end
function MapMenu.Hide() if menu then menu:Hide() end end

function MapMenu.Show(anchor, id)
    if not menu then Build() end
    if menu:IsShown() and anchorBtn == anchor then return MapMenu.Hide() end
    if anchorBtn and anchorBtn ~= anchor and anchorBtn.SetActive then anchorBtn:SetActive(false) end
    anchorBtn = anchor
    menu.id = id or ns.Window.Current() or ns.Catalog.Spot() or (ns.module.db and ns.module.db.last)
    menu:ClearAllPoints()
    menu:SetPoint("TOPRIGHT", anchor, "BOTTOMRIGHT", 6, -6)
    menu:Paint()
    menu:Show()
    if anchor.SetActive then anchor:SetActive(true) end
    T.FadeIn(menu, 0.16, 6)
end
