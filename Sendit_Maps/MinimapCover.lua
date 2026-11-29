--[[
  MinimapCover: while the Locator measures inside an instance, the client's minimap arrow to its navigation
  target jumps between the measured flight masters (no API hides only that arrow). Then the instance map around
  the player (LiveMap) lies opaque over the minimap - same place and size, round unless the minimap's shape
  is square, one frame level above it so the buttons on the minimap stay on top. Blizzard's minimap is not
  touched (no hide, no texture change); it fades with it. An unprotected minimap only (our frame is its child).
]]
local _, ns = ...
local T = Sendit.Theme
local MinimapCover = {}
ns.MinimapCover = MinimapCover

local CIRCLE = "Interface\\CHARACTERFRAME\\TempPortraitAlphaMask"
local ZOOM = 1.6

local frame, live, mask
local masked = setmetatable({}, { __mode = "k" })

local function Round()
    local shape = _G["GetMinimapShape"]
    local ok, value = pcall(function() return shape and shape() end)
    return not ok or value == nil or value == "ROUND"
end

-- every texture and line under the cover gets the round mask (once); called after the map rebuilt its textures
local function MaskAll(f)
    for _, region in ipairs({ f:GetRegions() }) do
        if not masked[region] and region ~= mask and (region:IsObjectType("Texture") or region:IsObjectType("Line")) then
            masked[region] = true
            pcall(region.AddMaskTexture, region, mask)
        end
    end
    for _, child in ipairs({ f:GetChildren() }) do MaskAll(child) end
end

local function Create()
    local map = _G.Minimap
    if type(map) ~= "table" then return end
    local ok, protected = pcall(map.IsProtected, map)
    if not ok or protected ~= false then return end
    frame = CreateFrame("Frame", "SenditMapsMinimapCover", map)
    Sendit.ownFrames[frame] = true
    frame:SetAllPoints()
    local okLevel, levelNow = pcall(map.GetFrameLevel, map)
    if okLevel and type(levelNow) == "number" then frame:SetFrameLevel(levelNow + 1) end
    frame:Hide()
    mask = frame:CreateMaskTexture()
    mask:SetTexture(CIRCLE, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetAllPoints()
    T.Fill(frame, "bg", "BACKGROUND", 0, 1):SetAllPoints()
    frame.viewport = CreateFrame("Frame", nil, frame)
    frame.viewport:SetAllPoints()
    live = ns.LiveMap.Create(frame.viewport, ZOOM)
    live.onDrawn = function() if frame.round then MaskAll(frame) end end
end

-- the Tracker started (instance map ID) or stopped (nil)
function MinimapCover.Update(id)
    local want = id ~= nil and ns.Locator.IsRunning() and ns.Catalog.Has(id)
    if want and not frame then Create() end
    if not frame then return end
    ns.Debug("minimap cover", tostring(want))
    if not want then return frame:Hide() end
    frame.round = Round()
    frame:Show()
    live:Build(id)
    if frame.round then MaskAll(frame) end
end

function MinimapCover.Shown() return frame ~= nil and frame:IsShown() end

ns.Tracker.OnRun(MinimapCover.Update)
