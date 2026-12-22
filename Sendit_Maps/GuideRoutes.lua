--[[
  GuideRoutes: the "Sendit Route" of a wing - the order groups run it in (the published walkthroughs' order, for
  the level 50+ dungeons and the new Forever ones), what it needs in the bags and what to know at a boss to get on
  (an event to start, a door to open, who must die first); hand-kept by the dungeons service's wing ID. Texts: GuideTexts.
  ns.GuideRoutes[wing] = { stops = { npc, ... }, needs = { item, ... } | nil, tips = { [npc] = text key } | nil,
    note = text key | nil (the run as a whole) }
  ns.Guide.Tip(wing, npc) -> text | nil;  ns.Guide.Note(wing) -> text | nil
]]
local _, ns = ...

local SHADOWFORGE_KEY, SEAL_OF_ASCENSION, CRESCENT_KEY = 11000, 12344, 18249
local SKELETON_KEY, KEY_TO_THE_CITY, SCARLET_KEY = 13704, 12382, 7146

ns.GuideRoutes = {
    [230] = {  -- Blackrock Depths
        stops = { 9018, 9025, 9319, 10096, 9016, 9017, 9056, 9024, 9033, 8983, 9537, 9502, 9499, 9156, 9035, 9938, 9019 },
        needs = { SHADOWFORGE_KEY },
        tips = { [9018] = "brdGerstahn", [10096] = "brdRing", [9056] = "brdDarkvire", [9537] = "brdHurley",
            [9502] = "brdPhalanx", [9035] = "brdSeven", [9938] = "brdMagmus", [9019] = "brdEmperor" },
    },
    [100812] = {  -- Lower Blackrock Spire
        stops = { 9196, 9236, 9237, 10596, 9736, 10220, 10268, 9568 },
        tips = { [10220] = "lbrsHalycon", [9568] = "lbrsWyrmthalak" },
    },
    [100837] = {  -- Upper Blackrock Spire
        stops = { 9816, 10264, 10899, 10429, 10430, 10363 },
        needs = { SEAL_OF_ASCENSION },
        tips = { [9816] = "ubrsEmberseer", [10264] = "ubrsSolakar", [10429] = "ubrsRend", [10363] = "ubrsDrakkisath" },
    },
    [100813] = {  -- Dire Maul East
        stops = { 14354, 14327, 11490, 13280, 11492 },
        tips = { [14354] = "dmePusillin", [11490] = "dmeZevrim" },
    },
    [100814] = {  -- Dire Maul West
        stops = { 11489, 11488, 11487, 11496, 11486 },
        needs = { CRESCENT_KEY },
        tips = { [11489] = "dmwTendris", [11496] = "dmwImmolthar" },
    },
    [100815] = {  -- Dire Maul North: the tribute run, only the king dies
        stops = { 11501 },
        needs = { CRESCENT_KEY },
        tips = { [11501] = "dmnGordok" },
        note = "dmnTribute",
    },
    [289] = {  -- Scholomance
        stops = { 10503, 11622, 10508, 10502, 10504, 10507, 10901, 11261, 10505, 1853 },
        needs = { SKELETON_KEY },
        tips = { [10503] = "scholoJandice", [11622] = "scholoRattlegore", [1853] = "scholoGandling" },
    },
    [100816] = {  -- Stratholme, the living side
        stops = { 10516, 10808, 11032, 10997, 10811 },
        needs = { SCARLET_KEY },
        tips = { [10808] = "stratTimmy", [10997] = "stratWilley" },
    },
    [101603] = {  -- Stratholme, the undead side
        stops = { 10437, 10436, 10438, 10435, 10439, 10440 },
        needs = { KEY_TO_THE_CITY },
        tips = { [10437] = "stratZiggurats", [10435] = "stratBarthilas", [10439] = "stratRamstein", [10440] = "stratBaron" },
    },
    [2974] = {  -- Blackmaw Hold
        stops = { 247195, 247206, 247198, 247231, 247207, 247209, 247234 },
        tips = { [247206] = "bmhImpaan", [247198] = "bmhBonesnout", [247231] = "bmhSpirit", [247207] = "bmhBehemoth",
            [247234] = "bmhVarrox" },
    },
    [2994] = {  -- Alcaz Prison: the Questioner last, alive until the last boss is dead
        stops = { 255997, 255391, 257016, 255702, 256236 },
        tips = { [255391] = "alcazWrex", [256236] = "alcazQuestioner" },
    },
    [2970] = {  -- The Drowned City
        stops = { 258905, 258924, 263886, 260042, 260213, 260243 },
        tips = { [258924] = "drownedPearl", [260042] = "drownedPearl", [260213] = "drownedDeathless", [260243] = "drownedMinloth" },
    },
    [2959] = {  -- City of Dalaran: the Shade last
        stops = { 247126, 246008, 245999, 246003, 246016, 246017, 246020 },
        tips = { [247126] = "dalaranSewers", [246003] = "dalaranFelAncient", [246020] = "dalaranShade" },
    },
    [2999] = {  -- Ruins of Lordaeron
        stops = { 250483, 250660, 256035, 250631, 256097, 250657 },
        tips = { [256035] = "lordaeronViktor", [250631] = "lordaeronAbandoned" },
    },
    [3065] = {  -- The Hall of Thanes
        stops = { 261306, 261316, 261311, 261319 },
        tips = { [261316] = "thanesMagmatus", [261319] = "thanesDurgen" },
    },
    [3001] = {  -- The Shaper's Terrace: the order a full group ran it in (the user's run, 2026-12-21)
        stops = { 261974, 253201, 262297, 261813, 262081, 261812, 261811, 272561, 262127, 261809 },
    },
}

local Guide = {}
ns.Guide = Guide

local function Text(key) return key and ns.GL[key] or nil end

function Guide.Tip(wing, npc)
    local g = ns.GuideRoutes[wing]
    return g and g.tips and Text(g.tips[npc])
end

function Guide.Note(wing)
    local g = ns.GuideRoutes[wing]
    return g and Text(g.note)
end
