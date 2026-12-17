--[[
  MapOptions: the small menu behind the cog of the compact map and the window - what the map marks, by group (bosses,
  quests, ways, caves). A line is a switch of the profile (lit: on, a click switches it; the same switches as on the
  Maps page).
  MapOptions.Show(anchor)
]]
local _, ns = ...
local W = Sendit.Widgets
local L = ns.L
local MapOptions = {}
ns.MapOptions = MapOptions

-- a group's caption, then its switches
MapOptions.GROUPS = {
    { "marksBosses", "markBosses", "markBossNames" },
    { "marksQuests", "markQuestOpen", "markQuestActive", "markQuestReady", "questGoals" },
    { "marksWays", "markLinks", "markEntrances", "markLocks" },
    { "marksCaves", "caveQuests", "caveDoors" },
}

-- a kind of mark is shown (the profile's switch; on without a profile)
function MapOptions.On(key)
    local profile = ns.module.profile
    return profile == nil or profile[key] ~= false
end

function MapOptions.Show(anchor)
    local profile, options = ns.module.profile, {}
    for _, group in ipairs(MapOptions.GROUPS) do
        options[#options + 1] = { group[1], L[group[1]], heading = true }
        for i = 2, #group do options[#options + 1] = { group[i], L[group[i]] } end
    end
    W.ShowMenu(anchor, options, function(key) return profile[key] ~= false end, function(key)
        profile[key] = profile[key] == false
        Sendit.SettingsChanged()
    end)
end
