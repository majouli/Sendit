--[[
  Tracking: the player's own super-tracking (quest, waypoint, content, map pin, vignette) is kept aside while the
  Locator borrows the navigation target, and given back afterwards; the client's on-screen navigation marker is
  hidden meanwhile (its target alpha per navigation state, never the frame's own alpha). Where the client puts the
  player on a continent map (an instance laid out in the open world, e.g. The Shaper's Terrace) the minimap points
  its guide arrow at every borrowed target in turn: that arrow's texture is emptied meanwhile and set back after.
  Tracking.Hold(isOurs(kind, id));  Tracking.Release()  (clears our pin, sets the kept targets again, the one the
  client showed last)
]]
local _, ns = ...
local Tracking = {}
ns.Tracking = Tracking

local MARKER_STATES = { InRange = 1, Occluded = 0.6 }  -- the client's alphas for its marker states
local GUIDE_ARROW = "Interface\\Minimap\\ROTATING-MINIMAPGUIDEARROW"  -- the client's own minimap guide arrow
local NO_ARROW = "Interface\\Common\\spacer"                            -- a fully transparent texture
local CONTINENT = Enum and Enum.UIMapType and Enum.UIMapType.Continent or 2
local arrowHidden = false

local kept, ours

local function Call(name, ...)
    local api = C_SuperTrack
    local fn = api and api[name]
    if not fn then return nil end
    local ok, a, b = pcall(fn, ...)
    if ok then return a, b end
end

local function Marker(shown)
    local marker, states = _G["SuperTrackedFrame"], Enum and Enum.NavigationState
    if type(marker) ~= "table" or not marker.SetTargetAlphaForState or not states then return end
    for state, alpha in pairs(MARKER_STATES) do
        if states[state] ~= nil then pcall(marker.SetTargetAlphaForState, marker, states[state], shown and alpha or 0) end
    end
end

local function OnContinent()
    local api = C_Map
    if not (api and api.GetBestMapForUnit and api.GetMapInfo) then return false end
    local ok, raw = pcall(api.GetBestMapForUnit, "player")
    local id = ok and Sendit.Safe.Plain(raw, "number") or nil
    local info = id and api.GetMapInfo(id)
    return info ~= nil and Sendit.Safe.Plain(info.mapType, "number") == CONTINENT
end

-- the minimap's guide arrow: emptied only where it would point at our borrowed targets
local function GuideArrow(shown)
    local mm = _G["Minimap"]
    if type(mm) ~= "table" or not mm.SetPOIArrowTexture then return end
    if shown then
        if not arrowHidden then return end
        arrowHidden = false
        pcall(mm.SetPOIArrowTexture, mm, GUIDE_ARROW)
    elseif not arrowHidden and OnContinent() then
        arrowHidden = true
        pcall(mm.SetPOIArrowTexture, mm, NO_ARROW)
    end
end

-- each kept target: how to tell it is set, how to set it again
local function Keep()
    local list, track = {}, Enum and Enum.SuperTrackingType or {}
    local quest = Call("GetSuperTrackedQuestID")
    if quest and quest ~= 0 then
        list[#list + 1] = { kind = track.Quest, set = function() Call("SetSuperTrackedQuestID", quest) end,
            on = function() return Call("GetSuperTrackedQuestID") == quest end }
    end
    if Call("IsSuperTrackingUserWaypoint") then
        list[#list + 1] = { kind = track.UserWaypoint, set = function() Call("SetSuperTrackedUserWaypoint", true) end,
            on = function() return Call("IsSuperTrackingUserWaypoint") end }
    end
    local contentKind, content = Call("GetSuperTrackedContent")
    if contentKind and content then
        list[#list + 1] = { kind = track.Content, set = function() Call("SetSuperTrackedContent", contentKind, content) end,
            on = function() local k, c = Call("GetSuperTrackedContent") return k == contentKind and c == content end }
    end
    local vignette = Call("GetSuperTrackedVignette")
    if vignette then
        list[#list + 1] = { kind = track.Vignette, set = function() Call("SetSuperTrackedVignette", vignette) end,
            on = function() return Call("GetSuperTrackedVignette") == vignette end }
    end
    local pinKind, pin = Call("GetSuperTrackedMapPin")
    if pinKind and pin and not ours(pinKind, pin) then
        list[#list + 1] = { kind = track.MapPin, set = function() Call("SetSuperTrackedMapPin", pinKind, pin) end,
            on = function() local k, p = Call("GetSuperTrackedMapPin") return k == pinKind and p == pin end }
    end
    list.shown = Call("GetHighestPrioritySuperTrackingType")
    return list
end

function Tracking.Hold(isOurs)
    ours = isOurs
    kept = Keep()
    Marker(false)
    GuideArrow(false)
end

function Tracking.Release()
    local pinKind, pin = Call("GetSuperTrackedMapPin")
    if pinKind and ours and ours(pinKind, pin) then Call("ClearSuperTrackedMapPin") end
    Marker(true)
    GuideArrow(true)
    if not kept then return end
    local last
    for _, k in ipairs(kept) do
        if k.kind ~= nil and k.kind == kept.shown then last = k elseif not k.on() then k.set() end
    end
    if last and not last.on() then last.set() end
    kept = nil
end
