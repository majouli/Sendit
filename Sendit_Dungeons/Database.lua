--[[
  Database: the bundled dungeons (Data/Dungeons.lua) - names, level fit, search and filter.
  Database.All() -> dungeons in level order;  Database.Get(id)   id = map, a wing 100000 + activity
  Database.Name(d) / BossName(boss)   client names, English fallback; map 0 = world bosses; a wing by
                                      its group finder activity; a rare
                                      (enc 0) by its NPC ID
  Database.Kind(d) -> "Dungeon" | "Raid" | "Open world"
  Database.Loot(boss) -> { { itemID, chance, kind, n }, ... } biggest chance first (kind: LootKind); items the
                                      server said it does not have (Missing) are left out
  Database.LootKind(row) -> kind, n   what a chance rests on: "server" (a value the classic server data
                                      states), "split" (its group of n items shares equally, one always drops:
                                      no measured value), "recorded" (kills seen in game), "listed"
                                      (hand-collected data), "unknown" (chance 0)
  Database.Drops(d) -> a boss-like card of what drops anywhere in the instance (d.drops) | nil
  Database.Trash(d | id) -> rows like Loot: what its other creatures drop (best chance per kill) | nil
  Database.Reputation(d | id) -> { { faction, name, value = best per kill, standing = highest it raises
                                 (0 hated .. 7 exalted) }, ... } | nil
  Database.Entry(d | id) -> { level, key = itemID, quests = { questID, ... } } the way in asks | nil
  (Trash, Reputation, Entry: classic server data; a wing has its own trash and reputation)
  Database.Fit(d, level) -> "fits" (min .. max + 2) | "above" | "below" | "unknown"
  Database.Enterable(d, level);  Database.Search(text, filter, level) (what a text hits: Find)
  Database.SetItem(itemID) -> its client item set ID | nil
  Database.Wearable(itemID) -> false for a drop one cannot wear (quest item, token, recipe: ns.notWorn)
  Database.FoughtWith(d, boss) -> the boss of d whose encounter this one is fought in (boss.with) | nil
]]
local _, ns = ...
local DB = {}
ns.Database = DB
local byId = {}
for _, d in ipairs(ns.dungeons) do byId[d.id] = d end
local PAST_RANGE = 2

local function Names()
    return ns.dungeonNames[Sendit.Locale.Code()] or ns.dungeonNames.enUS
end

function DB.All() return ns.dungeons end
function DB.Get(id) return byId[id] end

function DB.Name(d)
    if d.map == 0 then return ns.L.worldBosses end
    if d.wing then return Names().wings[d.wing] or ns.dungeonNames.enUS.wings[d.wing] or ("#" .. d.wing) end
    return Names().maps[d.map] or ns.dungeonNames.enUS.maps[d.map] or ("#" .. d.map)
end

function DB.BossName(boss)
    if boss.drops then return ns.L.dungeonDrops end
    if boss.name then return boss.name end
    if boss.enc == 0 then
        return Names().npcs[boss.npc] or ns.dungeonNames.enUS.npcs[boss.npc] or ("#" .. boss.npc)
    end
    return Names().bosses[boss.enc] or ns.dungeonNames.enUS.bosses[boss.enc] or ("#" .. boss.enc)
end

function DB.Kind(d)
    if d.map == 0 then return ns.L.openWorld end
    return d.raid and ns.L.raid or ns.L.dungeon
end

-- what drops anywhere in the instance, as a card like a boss's (no portrait, no number) | nil
local dropCards = {}
function DB.Drops(d)
    if not d.drops then return nil end
    local card = dropCards[d]
    if not card then
        card = { drops = true, display = 0, known = true, loot = {} }
        for _, item in ipairs(d.drops) do
            card.loot[#card.loot + 1] = item
            card.loot[#card.loot + 1] = 0
        end
        dropCards[d] = card
    end
    return card
end

-- kinds (Data/Dungeons.lua): one character per loot row; a base-36 digit = a split group of that size,
-- v..z = one of the larger groups in split[1..5]
local KINDS = { c = "server", r = "recorded", l = "listed", u = "unknown" }
local BIG = { v = 1, w = 2, x = 3, y = 4, z = 5 }

local function Kind(boss, row, item, chance)
    if (boss.recorded and boss.recorded[item]) or not chance or chance <= 0 then
        return chance and chance > 0 and "recorded" or "unknown"
    end
    local ch = boss.kinds and boss.kinds:sub(row, row) or ""
    if KINDS[ch] then return KINDS[ch] end
    local n = BIG[ch] and boss.split and boss.split[BIG[ch]] or tonumber(ch, 36)
    if n then return "split", n end
    return "unknown"
end

function DB.Loot(boss)
    local out = {}
    for i = 1, #boss.loot, 2 do
        local item, chance = boss.loot[i], boss.loot[i + 1]
        if not (ns.Missing and ns.Missing.Is(item)) then  -- the server does not have it: it cannot drop
            local kind, n = Kind(boss, (i + 1) / 2, item, chance)
            out[#out + 1] = { item, chance, kind, n }
        end
    end
    return out
end

function DB.LootKind(row) return row[3], row[4] end

local function Of(d) return type(d) == "number" and byId[d] or d end

function DB.Trash(d)
    d = Of(d)
    local trash = d and d.trash
    return trash and #trash.loot > 0 and DB.Loot(trash) or nil
end

function DB.Reputation(d)
    d = Of(d)
    local rep = d and d.rep
    if not rep then return nil end
    local out = {}
    for i = 1, #rep, 3 do
        local id = rep[i]
        out[#out + 1] = { faction = id, name = Names().factions[id] or ns.dungeonNames.enUS.factions[id] or ("#" .. id),
                          value = rep[i + 1], standing = rep[i + 2] }
    end
    return out
end

function DB.Entry(d)
    d = Of(d)
    return d and d.entry or nil
end

function DB.Enterable(d, level)
    return not level or d.min == 0 or d.min <= level
end

function DB.Fit(d, level)
    if not level or d.min == 0 then return "unknown" end
    if level < d.min then return "above" end
    if level > d.max + PAST_RANGE then return "below" end
    return "fits"
end

function DB.SetItem(itemID) return ns.setItems[itemID] end
function DB.Wearable(itemID) return not (ns.notWorn and ns.notWorn[itemID]) end

function DB.FoughtWith(d, boss)
    if not (d and boss and boss.with) then return nil end
    for _, other in ipairs(d.bosses) do
        if other ~= boss and other.enc == boss.with then return other end
    end
    return nil
end

local FILTERS = {
    all = function() return true end,
    fits = function(d, level) return DB.Fit(d, level) == "fits" end,
    dungeons = function(d) return not d.raid end,
    raids = function(d) return d.raid end,
}

function DB.Search(text, filter, level)
    ns.Find.Set(text)
    local keep = FILTERS[filter] or FILTERS.all
    local out = {}
    for _, d in ipairs(ns.dungeons) do
        if keep(d, level) and ns.Find.Dungeon(d) then out[#out + 1] = d end
    end
    return out
end

function DB.Level()
    local ok, level = pcall(UnitLevel, "player")
    if not ok or (issecretvalue and issecretvalue(level)) or type(level) ~= "number" then return nil end
    return level
end
