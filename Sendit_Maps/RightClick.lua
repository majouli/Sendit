--[[
  RightClick: a right click the player meant - not the release of the right button that steered the camera, which
  the client hands as a click to whatever frame lies under the cursor then (a boss pin marked alive again by it).
  RightClick.Meant() -> false while the camera is steered and SLACK s after
]]
local _, ns = ...
local RightClick = {}
ns.RightClick = RightClick

local SLACK = 0.3
local looked = -math.huge  -- the last start or stop of steering

local watch = CreateFrame("Frame")
watch:RegisterEvent("PLAYER_STARTED_LOOKING")
watch:RegisterEvent("PLAYER_STOPPED_LOOKING")
watch:SetScript("OnEvent", function() looked = GetTime() end)

function RightClick.Meant()
    return not (IsMouselooking and IsMouselooking()) and GetTime() - looked > SLACK
end
