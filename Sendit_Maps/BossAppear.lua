--[[
  BossAppear: how a boss comes to be there when it does not simply stand in the instance - for its tooltip and a small
  badge on its pin. Hand data (the kind of each: classic dungeon knowledge, the boss's spawn from the server's
  instance scripts); a boss only the scripts bring in (Spots src "script") or only a drawn floor pins (src "drawn") without an
  entry gets the plain "an event brings it in"; a rare spawn (dungeons service: rare) its own line.
  The text: the boss's own (Locale appear_<npc>: what exactly to do, %s its quest's name), else its kind's.
  BossAppear.Of(id, npc, info) -> { text, badge = "key" | "rare" } | nil
]]
local _, ns = ...
local L = ns.L
local BossAppear = {}
ns.BossAppear = BossAppear

local KEY = "Interface\\Icons\\INV_Misc_Key_03"
local STAR = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_1"
BossAppear.BADGE = { key = KEY, rare = STAR }

-- npc -> kind (quest: the quest's ID; the kind's text in Locale "appear<Kind>")
local KNOWN = {
    [3654] = "After",                                    -- Mutanus: once the four Fanglords fell, Naralex's disciple
    [12876] = "Object",                                  -- Baron Aquanis: the Fathom Stone
    [7361] = "Event",                                    -- Grubbis: Emi Shortfuse's event
    [8580] = "Object",                                   -- Atal'alarion: the statues in their order
    [8443] = { "Quest", 3528 },                          -- Avatar of Hakkar: The God Hakkar
    [7355] = "Object",                                   -- Tuten'kash: the gong
    [7273] = "Object",                                   -- Gahz'rilla: the gong (Mallet of Zul'Farrak)
    [10584] = { "Quest", 4867 },                         -- Urok Doomhowl
    [10268] = "After",                                   -- Gizrul: after Halycon
    [10429] = "Event",                                   -- Rend: the stadium's event with Gyth
    [10339] = "Event",                                   -- Gyth: the stadium's event
    [16042] = "Summon",                                  -- Lord Valthalak: the Brazier of Beckoning
    [10264] = "Object",                                  -- Solakar Flamewreath: Father Flame in the rookery
    [10096] = "Arena", [9031] = "Arena", [9029] = "Arena", [9027] = "Arena", [9028] = "Arena", [9032] = "Arena",
    [9030] = "Arena",                                    -- the Ring of Law and its champions
    [9537] = "Object",                                   -- Hurley Blackbreath: the ale kegs
    [9443] = "Random",                                   -- Dark Keeper Pelver: one of the Dark Keepers
    [16059] = { "Quest", 9015 },                         -- Theldren: The Challenge (Banner of Provocation)
    [9476] = "Object",                                   -- Watchman Doomgrip: the relic coffers
    [10506] = { "Quest", 5384 },                         -- Kirtonos the Herald
    [1853] = "After",                                    -- Gandling: after the six room keepers
    [14516] = { "Quest", 7668 },                         -- Death Knight Darkreaver: The Darkreaver Menace
    [15083] = "Summon",                                  -- Edge of Madness: the brazier with Gurubashi mojo
    [15114] = "Summon",                                  -- Gahz'ranka: the Mudskunk Lure
    [14515] = "Object",                                  -- High Priestess Arlokk: her gong
    [10808] = "Room",                                    -- Timmy: once his square is cleared
    [11120] = "Object",                                  -- Crimson Hammersmith: the blacksmithing plans
    [11121] = "Object",                                  -- Black Guard Swordsmith: the blacksmithing plans
    [11058] = { "Quest", 5214 },                         -- Ezra Grimm: The Great Ezra Grimm
    [10439] = "After",                                   -- Ramstein: after the ziggurats
    [10813] = "Transform",                               -- Balnazzar: out of Grand Crusader Dathrohan
    [11143] = "Object",                                  -- Postmaster Malown: the postboxes
    [12018] = "After",                                   -- Majordomo Executus: after the runes' keepers
    [11502] = "After",                                   -- Ragnaros: Majordomo calls him
    [15989] = "After",                                   -- Sapphiron: after the four wings
    [643] = "Transform",                                 -- Sneed: out of his shredder
}

local function QuestName(id)
    local svc = Sendit.Service("quests")
    local name = svc and svc.Name and svc.Name(id)
    return type(name) == "string" and name ~= "" and name or nil
end

function BossAppear.Of(id, npc, info)
    if info and info.rare then return { text = L.appearRare, badge = "rare" } end
    local known = KNOWN[npc]
    local key = "appear_" .. npc  -- how exactly, where it is written down (Locale)
    local exact = L[key] ~= key and L[key] or nil
    if type(known) == "table" then
        local name = QuestName(known[2])
        if exact then return { text = exact:format(name or "?"), badge = "key" } end
        return { text = name and L.appearQuest:format(name) or L.appearQuestAny, badge = "key" }
    end
    if exact then return { text = exact, badge = "key" } end
    if known then return { text = L["appear" .. known], badge = "key" } end
    for _, b in ipairs(id and ns.Spots.Of(id, "boss") or {}) do
        if b.npc == npc and (b.src == "script" or b.src == "drawn") then return { text = L.appearEvent, badge = "key" } end
    end
    return nil
end
