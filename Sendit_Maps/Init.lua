--[[
  Init: registers the Maps module (dungeon and raid maps), its launcher and /maps.
  Profile: mapKey (inside an instance the world map key opens this map), others (other levels shown faint),
    overlay (the compact map inside instances), caves (cave maps on), caveQuests (quests on them), caveDoors (dungeon
    entrances in them), questGoals (the goals of followed quests on instance maps), mark<Kind> (each kind of mark on the
    maps: bosses, their names, quests to take / in the log / to turn in, level changes, entrance and exits, closed doors), worldDoors (entrance pins on the world map), mapStyle ("drawn": the rooms in the drawn look |
    "blizzard": the client's drawn maps where they exist | "rooms": the room pictures).
  Account: window = { point }, overlay = { point, zoom, size }.
  Service "maps": Has(instanceMapID), Open(instanceMapID).
]]
local _, ns = ...

ns.ICON = "Interface\\AddOns\\Sendit_Maps\\Media\\Icon"

ns.module = Sendit:RegisterModule({
    key = "maps", title = "Maps", addon = "Sendit_Maps", icon = ns.ICON,
    defaults = { mapKey = true, others = true, overlay = false, caves = true, caveQuests = true, caveDoors = true, questGoals = true,
        markBosses = true, markBossNames = true, markQuestOpen = true, markQuestActive = true, markQuestReady = true,
        markLinks = true, markEntrances = true, markLocks = true,
        worldDoors = true, mapStyle = "drawn", upgrades = true },
    accountDefaults = { window = {} },
    version = 3,
    migrate = function(section, from)
        -- 2: the compact map starts in the top right corner (its old spot sat under the minimap)
        if from < 2 and type(section.overlay) == "table" then section.overlay.point = nil end
        -- 3: no run stays picked from an earlier visit (the player picks one each time)
        if from < 3 then section.tour = nil end
    end,
})

Sendit:AddLauncher({
    module = ns.module,
    key = "maps", order = 35, icon = ns.ICON, title = function() return ns.L.title end,
    toggle = function() ns.Window.Toggle() end,
    shown = function() return ns.Window.Shown() end,
})

-- for the dungeon browser's map button
Sendit.Provide("maps", {
    Has = function(id) return ns.Catalog.Has(id) end,
    Open = function(id) ns.Window.Open(id) end,
})

SLASH_SENDITMAPS1 = "/maps"
SlashCmdList.SENDITMAPS = function(msg)
    local what = (msg or ""):lower():match("^%s*probe%s*(%a*)")
    if what then return ns.Probe(what) end
    local debug = (msg or ""):lower():match("^%s*debug%s*(%a*)")
    if debug then return ns.DebugCommand(debug) end
    ns.Window.Toggle()
end
