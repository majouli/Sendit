--[[
  MapOptions: the small menu behind the cog of the compact map and the window - what the map marks. A line is a
  switch of the profile (lit: on, a click switches it; the same switches as on the Maps page).
  MapOptions.Show(anchor)
]]
local _, ns = ...
local W = Sendit.Widgets
local L = ns.L
local MapOptions = {}
ns.MapOptions = MapOptions

local SWITCHES = { "caveQuests", "caveDoors", "questGoals" }  -- quests and entrances on a cave's map; followed quests' goals

function MapOptions.Show(anchor)
    local profile, options = ns.module.profile, {}
    for _, key in ipairs(SWITCHES) do options[#options + 1] = { key, L[key] } end
    W.ShowMenu(anchor, options, function(key) return profile[key] ~= false end, function(key)
        profile[key] = profile[key] == false
        Sendit.SettingsChanged()
    end)
end
