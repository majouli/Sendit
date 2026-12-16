--[[
  QuestTrack: the quests whose goals the instance maps show - the ones this character follows. A choice made here
  (the run panel's spyglass) wins; else a quest the game's own quest tracker watches; where the client tells no
  watch at all, every quest in the log. Per character (SavedVariablesPerCharacter SenditMapsTracked =
  { [quest] = true | false }).
  QuestTrack.Is(quest) -> followed;  QuestTrack.Toggle(quest) (the maps repaint: InstanceQuests.Changed + settings)
]]
local _, ns = ...
local QuestTrack = {}
ns.QuestTrack = QuestTrack

local function Store()
    if type(SenditMapsTracked) ~= "table" then SenditMapsTracked = {} end
    return SenditMapsTracked
end

-- the game's watch: true / false, or nil when the client tells none
local function Watched(quest)
    local api = C_QuestLog
    if api and api.GetQuestWatchType then
        local ok, kind = pcall(api.GetQuestWatchType, quest)
        if ok then return kind ~= nil end
    end
    local index
    if api and api.GetLogIndexForQuestID then
        local ok, i = pcall(api.GetLogIndexForQuestID, quest)
        index = ok and i or nil
    end
    local fn = _G["IsQuestWatched"]
    if type(index) == "number" and fn then
        local ok, on = pcall(fn, index)
        if ok then return on == true or on == 1 end
    end
    return nil
end

function QuestTrack.Is(quest)
    local own = Store()[quest]
    if own ~= nil then return own end
    local watched = Watched(quest)
    if watched == nil then return true end
    return watched
end

local function Changed()
    ns.InstanceQuests.Changed()
    Sendit.SettingsChanged()
end

function QuestTrack.Toggle(quest)
    Store()[quest] = not QuestTrack.Is(quest)
    Changed()
end

local events = CreateFrame("Frame")
pcall(events.RegisterEvent, events, "QUEST_WATCH_LIST_CHANGED")
events:RegisterEvent("QUEST_REMOVED")
events:SetScript("OnEvent", function(_, event, quest)
    if event == "QUEST_REMOVED" then  -- abandoned or turned in: its choice goes with it
        if type(quest) == "number" then Store()[quest] = nil end
        return
    end
    Changed()
end)
