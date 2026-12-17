--[[
  WindowHeader: the map window's header - the dungeon's art as a banner fading into the window, the suite icon, title
  and subtitle, and its buttons right to left: close, the compact map on / off, cave maps on / off, the cog (MapOptions),
  the client's world map, the map style (a gold "!" on "Blizzard" where Blizzard drew no map), a rule below.
  WindowHeader.HEIGHT;  WindowHeader.Build(frame, drag, hide) sets frame.banner / fadeColor / title / sub / compact / caves / options /
    world / style / noArt; drag: the window's drag area (the buttons lie above it); hide(): closes the window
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
    frame.title:SetPoint("TOPLEFT", icon, "TOPRIGHT", 10, 1)
    frame.sub = T.Text(frame, "small", "textMuted")
    frame.sub:SetPoint("BOTTOMLEFT", icon, "BOTTOMRIGHT", 10, 0)
    local close = W.Close(frame, hide)
    close:SetPoint("TOPRIGHT", -10, -12)
    -- the compact map on / off (it shows inside an instance with a map)
    frame.compact = W.Button(frame, Sendit.Locale.Text(L, "compact"), function()
        local p = ns.module.profile
        p.overlay = not p.overlay
        Sendit.SettingsChanged()
        local here = ns.Catalog.Spot()
        -- outside an instance nothing appears yet: say where it will
        if p.overlay and not ns.Catalog.Has(here) then frame.sub:SetText(L.compactLater) end
    end)
    frame.compact:SetPoint("RIGHT", close, "LEFT", -12, 0)
    frame.compact:SetFrameLevel(drag:GetFrameLevel() + 5)  -- above the drag area, or it never gets the click
    -- cave maps on / off
    frame.caves = W.Button(frame, Sendit.Locale.Text(L, "caves"), function()
        local p = ns.module.profile
        p.caves = p.caves == false
        Sendit.SettingsChanged()
    end)
    frame.caves:SetPoint("RIGHT", frame.compact, "LEFT", -8, 0)
    frame.caves:SetFrameLevel(drag:GetFrameLevel() + 5)
    -- the cog: what the map marks (MapOptions)
    frame.options = CreateFrame("Button", nil, frame)
    frame.options:SetSize(22, 22)
    frame.options:SetPoint("RIGHT", frame.caves, "LEFT", -6, 0)
    frame.options:SetFrameLevel(drag:GetFrameLevel() + 5)
    frame.options.icon = frame.options:CreateTexture(nil, "ARTWORK")
    frame.options.icon:SetTexture("Interface\\AddOns\\Sendit_Maps\\Media\\Gear")
    frame.options.icon:SetSize(16, 16)
    frame.options.icon:SetPoint("CENTER")
    T.Paint(frame.options.icon, "textDim")
    frame.options:SetScript("OnEnter", function(self)
        T.Paint(self.icon, "accent")
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:SetText(L.mapOptions, T.Color("text"))
        GameTooltip:Show()
    end)
    frame.options:SetScript("OnLeave", function(self)
        T.Paint(self.icon, "textDim")
        GameTooltip:Hide()
    end)
    frame.options:SetScript("OnClick", function(self) ns.MapOptions.Show(self) end)
    -- the client's own world map (inside an instance the map key opens this window instead)
    frame.world = W.Button(frame, Sendit.Locale.Text(L, "worldMap"), function()
        if InCombatLockdown() then return frame.sub:SetText(L.worldMapCombat) end
        hide()
        local toggle = _G["ToggleWorldMap"]
        if toggle then pcall(toggle) end
    end)
    frame.world:SetPoint("RIGHT", frame.options, "LEFT", -6, 0)
    frame.world:SetFrameLevel(drag:GetFrameLevel() + 5)
    -- the map style, switched right here (the same setting as on the Maps page)
    frame.style = W.Segmented(frame, { { "drawn", Sendit.Locale.Text(L, "styleDrawn") },
        { "blizzard", Sendit.Locale.Text(L, "styleBlizzard") }, { "rooms", Sendit.Locale.Text(L, "styleRooms") } },
        function() return ns.Catalog.Style() end,
        function(v)
            ns.module.profile.mapStyle = v
            Sendit.SettingsChanged()
        end)
    frame.style:SetPoint("RIGHT", frame.world, "LEFT", -12, 0)
    frame.style:SetFrameLevel(drag:GetFrameLevel() + 5)
    -- Blizzard drew no map of this instance: a small gold "!" on its style button says so
    local blizzard = frame.style.buttons[2]
    frame.noArt = CreateFrame("Frame", nil, blizzard)
    frame.noArt:SetSize(14, 14)
    frame.noArt:SetPoint("CENTER", blizzard, "TOPRIGHT", -3, -3)
    frame.noArt:SetFrameLevel(blizzard:GetFrameLevel() + 3)
    T.Circle(frame.noArt, "warning", 14, "ARTWORK"):SetPoint("CENTER")
    local mark = T.Text(frame.noArt, "caption", "onAccent", "OVERLAY")
    T.NoShadow(mark)
    mark:SetPoint("CENTER", 0, 0)
    mark:SetText("!")
    frame.noArt:Hide()
    blizzard:HookScript("OnEnter", function(self)
        if not frame.noArt:IsShown() then return end
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:SetText(L.noBlizzard, T.Color("warning"))
        GameTooltip:AddLine(L.noBlizzardTip, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    blizzard:HookScript("OnLeave", function() GameTooltip:Hide() end)
    close:SetFrameLevel(drag:GetFrameLevel() + 5)
    frame.compact.on = T.Fill(frame.compact, "accent", "ARTWORK")
    frame.compact.on:SetPoint("BOTTOMLEFT", 1, 1)
    frame.compact.on:SetPoint("BOTTOMRIGHT", -1, 1)
    frame.compact.on:SetHeight(2)
    frame.caves.on = T.Fill(frame.caves, "accent", "ARTWORK")
    frame.caves.on:SetPoint("BOTTOMLEFT", 1, 1)
    frame.caves.on:SetPoint("BOTTOMRIGHT", -1, 1)
    frame.caves.on:SetHeight(2)
    local rule = T.Fill(frame, "divider", "ARTWORK")
    rule:SetHeight(1)
    rule:SetPoint("TOPLEFT", 0, -HEADER)
    rule:SetPoint("TOPRIGHT", 0, -HEADER)
end
