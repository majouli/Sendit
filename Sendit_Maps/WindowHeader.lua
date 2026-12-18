--[[
  WindowHeader: the map window's header, kept quiet - the dungeon's art as a banner fading into the window, the icon
  and title, and round icon buttons right to left: close, the cog (MapMenu: the look and what the map shows), the
  Journal (frame.journalPanel, made by the window), the client's world map; a status line under the title only while there is something to say; a rule below.
  WindowHeader.HEIGHT;  WindowHeader.Build(frame, drag, hide) sets frame.banner / fadeColor / title / sub / Say(text) /
    options / journal / world; drag: the window's drag area (the buttons lie above it); hide(): closes the window
]]
local _, ns = ...
local T, W = Sendit.Theme, Sendit.Widgets
local L = ns.L
local WindowHeader = {}
ns.WindowHeader = WindowHeader

local HEADER, PAD = 64, 16  -- the header's height, the icon's inset
WindowHeader.HEIGHT = HEADER

function WindowHeader.Build(frame, drag, hide)
    frame.banner = frame:CreateTexture(nil, "BACKGROUND", nil, 2)
    frame.banner:SetPoint("TOPLEFT", 1, -1)
    frame.banner:SetPoint("TOPRIGHT", -1, -1)
    frame.banner:SetHeight(HEADER - 1)
    frame.banner:SetAlpha(0.55)
    local fade = frame:CreateTexture(nil, "BACKGROUND", nil, 3)
    fade:SetTexture(T.WHITE)
    fade:SetPoint("TOPLEFT", frame.banner)
    fade:SetPoint("BOTTOMRIGHT", frame.banner)
    local function FadeColor()
        local r, g, b = T.Color("bg")
        pcall(fade.SetGradient, fade, "HORIZONTAL", CreateColor(r, g, b, 0.95), CreateColor(r, g, b, 0.2))
    end
    FadeColor()
    frame.fadeColor = FadeColor
    local icon = frame:CreateTexture(nil, "ARTWORK")
    icon:SetSize(30, 30)
    icon:SetPoint("TOPLEFT", PAD, -17)
    icon:SetTexture(ns.ICON)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    frame.title = T.Text(frame, "title", "text")
    frame.sub = T.Text(frame, "small", "textMuted")
    frame.sub:SetPoint("BOTTOMLEFT", icon, "BOTTOMRIGHT", 10, 0)
    -- the title sits beside the icon's middle; a status line under it moves it up
    function frame.Say(text)
        frame.sub:SetText(text or "")
        frame.title:ClearAllPoints()
        if text and text ~= "" then
            frame.title:SetPoint("TOPLEFT", icon, "TOPRIGHT", 10, 1)
        else
            frame.title:SetPoint("LEFT", icon, "RIGHT", 10, 0)
        end
    end
    frame.Say(nil)
    local close = W.Close(frame, hide)
    close:SetPoint("RIGHT", frame, "TOPRIGHT", -14, -HEADER / 2)
    close:SetFrameLevel(drag:GetFrameLevel() + 5)  -- above the drag area, or it never gets the click
    -- the cog: the map's look and what it shows (MapMenu)
    frame.options = ns.IconButton.Create(frame, "Interface\\AddOns\\Sendit_Maps\\Media\\Gear", function() return L.mapOptions end)
    frame.options:SetPoint("RIGHT", close, "LEFT", -8, 0)
    frame.options:SetFrameLevel(drag:GetFrameLevel() + 5)
    frame.options:SetScript("OnClick", function(self)
        PlaySound(SOUNDKIT.IG_MAINMENU_OPTION)
        ns.MapMenu.Show(self)
    end)
    -- the client's own world map (inside an instance the map key opens this window instead)
    frame.world = ns.IconButton.Create(frame, "map", function() return L.worldMap end)
    -- the Journal: every run, when, how long, what it brought, with whom
    frame.journal = ns.IconButton.Create(frame, "book", function() return L.journal end)
    frame.journal:SetPoint("RIGHT", frame.options, "LEFT", -4, 0)
    frame.journal:SetFrameLevel(drag:GetFrameLevel() + 5)
    frame.journal:SetScript("OnClick", function(self)
        PlaySound(SOUNDKIT.IG_MAINMENU_OPTION)
        frame.journalPanel:Toggle()
        self:SetActive(frame.journalPanel:IsShown())
    end)
    frame.world:SetPoint("RIGHT", frame.journal, "LEFT", -4, 0)
    frame.world:SetFrameLevel(drag:GetFrameLevel() + 5)
    frame.world:SetScript("OnClick", function()
        if InCombatLockdown() then return frame.Say(L.worldMapCombat) end
        PlaySound(SOUNDKIT.IG_MAINMENU_OPTION)
        hide()
        local toggle = _G["ToggleWorldMap"]
        if toggle then pcall(toggle) end
    end)
    local rule = T.Fill(frame, "divider", "ARTWORK")
    rule:SetHeight(1)
    rule:SetPoint("TOPLEFT", 0, -HEADER)
    rule:SetPoint("TOPRIGHT", 0, -HEADER)
end
