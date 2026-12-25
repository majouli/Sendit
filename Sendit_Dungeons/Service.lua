--[[
  Service "dungeons": where an item drops, for other modules (the wardrobe's sources).
  Drops(itemID) -> { { id, boss = index, chance, dungeon = name, bossName, raid, min, max }, ... }
                   biggest chance first; nil when no boss drops it (Sources: recorded drops included)
  Open(id, bossIndex) | Open(target)   the browser at that dungeon, scrolled to the boss; a Router target
                   ({ dungeon, page, boss, item }: an item alone opens its likeliest source, its icon focused)
  Boss(npcID) -> { id, boss = index, enc (encounter ID, 0: none), with (the encounter it is fought in | nil), name,
    display (0: none known; a display learned in game counts: Faces), rare, dungeon = its dungeon's (wing's) name,
    loot = { { itemID, chance % }, ... } } | nil  (the map's boss pins and their loot panel)
  Watch(model, npcID)   a model just loaded by SetCreature(npcID): its display is learned once it has loaded
  Prefetch(instanceMapID, owner[, done(npcs)])   the displays its bosses lack learned in a hidden model while owner is
    shown (Faces.Prefetch); done when any were learned
  Map(instanceMapID) -> { name (suite language; an instance of wings only: the words its wings share), raid, min, max,
    art (loading screen file ID) } | nil
  BossByName(instanceMapID, name) -> npc | nil   a boss of that instance by its name in any language
  BossInfo(npc) -> { min, max, rank, kind, spells } | nil;  Appear(npc[, opts]) -> { text, badge } | nil;
  Tip(npc) -> text | nil;  Hints(spellID) -> { text, ... } | nil   what is known about a boss (BossFacts: the map's boss card reads it here)
  Spell(spellID) -> name, text | nil   a boss ability in the data language (BossSpells; nil: the client's own texts)
  InsertSpell(spellID) -> inserted   the client's spell link into the chat edit box (SpellLink: a Shift-click on a row)
  Tactics(who[, role]) -> Tactics.For's { sum, role, lines, groups } | nil   who: an npc ID or { npc, enc } (a boss
    without an npc: by its encounter); role nil: the boss page's (the pick, else the player's role, else "all")
  TacticsCard(parent, opts) -> card (TacticsPart: the tactic card with its role tabs, the boss page's role);
    card:Set(who, width) -> height (0: none)   the map's boss card shows it
  ShowModel(owner, npcID[, opts]) / HideModel()   the boss's turning 3D model beside the owner (as the browser's
                       cards); opts = { small = a compact card, hint = a line under the name }
  Loot(instanceMapID) -> { { npc, name, rare, loot = { { itemID, chance % }, ... } }, ...,
                           { anywhere = true, name, loot } } | nil   every boss with loot in the game's order
                           (wings of one instance after each other), then what drops anywhere in it
]]
local _, ns = ...
local DB = ns.Database

local function Drops(itemID)
    local out = {}
    for _, s in ipairs(ns.Sources.Of(itemID) or {}) do
        local d = s.dungeon
        if s.index then
            out[#out + 1] = { id = d.id, boss = s.index, chance = s.chance, dungeon = DB.Name(d),
                bossName = DB.BossName(s.boss), raid = d.raid, min = d.min, max = d.max }
        end
    end
    return #out > 0 and out or nil
end

local byNpc
local function Find(npc)
    if not byNpc then
        byNpc = {}
        for _, d in ipairs(DB.All()) do
            for b, boss in ipairs(d.bosses) do
                if boss.npc and not byNpc[boss.npc] then byNpc[boss.npc] = { d = d, b = b } end
            end
        end
    end
    return byNpc[npc]
end

local function Boss(npc)
    local e = Find(npc)
    if not e then return nil end
    local boss = e.d.bosses[e.b]  -- the name now: it follows a language switch
    return { id = e.d.id, boss = e.b, enc = boss.enc, with = boss.with, name = DB.BossName(boss), display = boss.display, rare = boss.rare,
        dungeon = DB.Name(e.d), loot = DB.Loot(boss) }
end

local function Fold(s) return type(s) == "string" and s:lower():gsub("[%s%p]", "") or nil end

local function BossByName(map, name)
    local want = Fold(name)
    if not want or want == "" then return nil end
    for _, d in ipairs(DB.All()) do
        if d.map == map then
            for _, boss in ipairs(d.bosses) do
                for _, names in pairs(ns.dungeonNames) do
                    local n = boss.name or (boss.enc ~= 0 and names.bosses[boss.enc]) or names.npcs[boss.npc]
                    if Fold(n) == want then return boss.npc end
                end
            end
        end
    end
    return nil
end

-- the words all names share at their start or at their end, the longer run | nil
local function Shared(names)
    local words = {}
    for i, n in ipairs(names) do
        words[i] = {}
        for w in n:gmatch("%S+") do words[i][#words[i] + 1] = w end
    end
    local function Run(fromEnd)
        local out = {}
        for k = 1, #words[1] do
            local function At(t) return t[fromEnd and #t - k + 1 or k] end
            for i = 2, #words do
                if At(words[i]) ~= At(words[1]) then return out end
            end
            table.insert(out, fromEnd and 1 or #out + 1, At(words[1]))
        end
        return out
    end
    local a, b = Run(false), Run(true)
    local best = #a >= #b and a or b
    while best[1] and not best[1]:find("%w") do table.remove(best, 1) end  -- "Scarlet Monastery - Library": no dash
    while best[#best] and not best[#best]:find("%w") do table.remove(best) end
    return #best > 0 and table.concat(best, " ") or nil
end

local function Map(map)
    local first, names = nil, {}
    for _, d in ipairs(DB.All()) do
        if d.map == map then
            if not d.wing then return { name = DB.Name(d), raid = d.raid, min = d.min, max = d.max, art = d.art } end
            first = first or d
            names[#names + 1] = DB.Name(d)
        end
    end
    -- wings only (one instance, several group finder entries): the name the wings share, the level span
    if first then return { name = Shared(names), raid = first.raid, min = first.min, max = first.max, art = first.art } end
    return nil
end

local function Loot(map)
    local out, seen, anywhere = {}, {}, {}
    for _, d in ipairs(DB.All()) do
        if d.map == map then
            for _, boss in ipairs(d.bosses) do
                if #boss.loot > 0 and not seen[boss.npc or boss] then
                    seen[boss.npc or boss] = true
                    out[#out + 1] = { npc = boss.npc, name = DB.BossName(boss), rare = boss.rare, loot = DB.Loot(boss) }
                end
            end
            local card = DB.Drops(d)
            for _, drop in ipairs(card and DB.Loot(card) or {}) do
                if not seen["item" .. drop[1]] then
                    seen["item" .. drop[1]] = true
                    anywhere[#anywhere + 1] = drop
                end
            end
        end
    end
    if #anywhere > 0 then out[#out + 1] = { anywhere = true, name = ns.L.dungeonDrops, loot = anywhere } end
    return #out > 0 and out or nil
end

Sendit.Provide("dungeons", {
    Loot = Loot,
    ShowModel = function(owner, npc, opts)
        local e = Find(npc)
        if e then ns.Art.ShowModel(owner, e.d.bosses[e.b], opts) end
    end,
    HideModel = function() ns.Art.HideModel() end,
    Drops = Drops,
    Boss = Boss,
    Watch = ns.Faces.Watch,
    Prefetch = function(map, owner, done) ns.Faces.Prefetch(ns.Faces.Of(map), owner, done) end,
    Map = Map,
    BossByName = BossByName,
    Open = function(id, bossIndex)
        ns.Router.Open(type(id) == "table" and id or { dungeon = id, boss = bossIndex })
    end,
    BossInfo = ns.BossFacts.Info,
    Appear = ns.BossFacts.Appear,
    Tip = ns.BossFacts.Tip,
    Hints = ns.BossFacts.Hints,
    Spell = ns.BossSpells.Get,
    InsertSpell = ns.SpellLink.Insert,
    Tactics = function(who, role) return ns.Tactics.For(who, role or ns.BossBody.Role()) end,
    TacticsCard = function(parent, opts) return ns.TacticsPart.Create(parent, opts) end,
})
