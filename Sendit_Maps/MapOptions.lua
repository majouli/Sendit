--[[
  MapOptions: what the map marks, by group (bosses, quests, ways, caves) - the single switches of the Maps page (the cog's
  MapMenu switches a whole group at once).
  MapOptions.GROUPS;  MapOptions.On(key) -> that kind of mark shows
]]
local _, ns = ...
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
