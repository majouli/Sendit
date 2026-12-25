--[[
  BossFacts: what is known about a boss beyond its loot - its level, rank, creature type and abilities (Data/BossInfo.lua,
  generated), how it comes when it does not simply stand there (hand data below: classic dungeon knowledge, the boss's
  spawn from the server's instance scripts; texts in BossTexts) and what to watch out for at it.
  BossFacts.Info(npc) -> { min, max, rank, kind, spells } | nil
  BossFacts.Appear(npc[, opts]) -> { text, badge = "key" | "rare" } | nil   opts.rare: a rare spawn; opts.scripted: only
    a script brings it in (the map knows) - "an event brings it in" when nothing better is written
  BossFacts.AppearIn(d, boss) -> Appear for a boss of dungeon d: its rare flag, scripted from Sendit Maps ("maps" service
    Scripted: only a script or a drawn floor brings it in)
  BossFacts.FoughtWith(d, boss) -> "Fought together with X ..." | nil   a boss without an encounter of its own
    (Database.FoughtWith)
  BossFacts.Tip(npc) -> text | nil
  BossFacts.Hints(spellID) -> { text, ... } | nil   what to know about an ability at a glance (Data/SpellHints.lua:
    interruptible, dispel kind, fear, control, stun, silence, summons, area)
]]
local _, ns = ...
local L = ns.L
local BossFacts = {}
ns.BossFacts = BossFacts

-- npc -> kind (quest: the quest's ID; the kind's text: BossTexts "appear<Kind>")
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


local function Text(key)
    local text = L[key]
    return text ~= key and text or nil
end

local function QuestName(id)
    local svc = Sendit.Service("quests")
    local name = svc and svc.Name and svc.Name(id)
    return type(name) == "string" and name ~= "" and name or nil
end

function BossFacts.Info(npc) return ns.bossInfo[npc] end

function BossFacts.Appear(npc, opts)
    if opts and opts.rare then return { text = L.appearRare, badge = "rare" } end
    local known = KNOWN[npc]
    local exact = Text("appear_" .. tostring(npc))
    if type(known) == "table" then
        local name = QuestName(known[2])
        if exact then return { text = exact:format(name or "?"), badge = "key" } end
        return { text = name and L.appearQuest:format(name) or L.appearQuestAny, badge = "key" }
    end
    if exact then return { text = exact, badge = "key" } end
    if known then return { text = L["appear" .. known], badge = "key" } end
    if opts and opts.scripted then return { text = L.appearEvent, badge = "key" } end
    return nil
end

function BossFacts.AppearIn(d, boss)
    local maps = Sendit.Service("maps")
    local scripted = false
    if maps and maps.Scripted and d and d.map ~= 0 and boss.npc and boss.npc ~= 0 then
        local ok, yes = pcall(maps.Scripted, d.map, boss.npc)
        scripted = ok and yes == true
    end
    return BossFacts.Appear(boss.npc, { rare = boss.rare, scripted = scripted })
end

function BossFacts.FoughtWith(d, boss)
    local other = ns.Database.FoughtWith(d, boss)
    return other and L.foughtWith:format(ns.Database.BossName(other)) or nil
end

function BossFacts.Tip(npc) return Text("tip_" .. tostring(npc)) end

local HINTS = { { 1, "hintInterrupt" }, { 2, "hintMagic" }, { 4, "hintCurse" }, { 8, "hintPoison" },
    { 16, "hintDisease" }, { 32, "hintFear" }, { 64, "hintControl" }, { 128, "hintStun" }, { 256, "hintSilence" },
    { 512, "hintSummon" }, { 1024, "hintArea" } }

function BossFacts.Hints(spellID)
    local bits = ns.spellHints[spellID]
    if not bits then return nil end
    local out = {}
    for _, h in ipairs(HINTS) do
        if bits % (2 * h[1]) >= h[1] then out[#out + 1] = L[h[2]] end
    end
    return out
end
