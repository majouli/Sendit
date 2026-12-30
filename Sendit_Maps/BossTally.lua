--[[
  BossTally: how many of an instance's bosses a run needs and how many of them are down. Rares never count; OPTIONAL
  bosses (summoned by a quest item, met only in an event or for a quest, a random one of several, spared or
  locked away) count neither; a ONE_OF group
  (only one of them comes per run) counts as one boss, down when any of it is.
  OPTIONAL = { [instance map ID] = { [npcID] = true } };  ONE_OF = { [instance map ID] = { { npcID, ... }, ... } }
  BossTally.Count(id, killed[, wings]) -> down, all   killed(npc, info) -> boolean; wings = { [dungeon id] = true }:
    only the bosses of those wings
  BossTally.OneWing(id) -> true when every boss of the instance belongs to one dungeon (no wings to tell apart)
  BossTally.Optional(id, npc) -> true for an OPTIONAL boss (ready-made runs leave it out too)
  BossTally.Due(id, npc, killed) -> a boss the run still needs: counted, and neither it nor its ONE_OF group down
]]
local _, ns = ...
local BossTally = {}
ns.BossTally = BossTally

local OPTIONAL = {
    [36] = { [3586] = true },                                        -- Miner Johnson: a rare spawn
    [48] = { [12876] = true },                                       -- Baron Aquanis: a Horde quest summons him
    [90] = { [7361] = true },                                        -- Grubbis: only in the escort event
    [109] = { [8580] = true },                                       -- Atal'alarion: only after the statue puzzle
    [129] = { [7354] = true, [7355] = true },                        -- Ragglesnout (a rare spawn), Tuten'kash (the gong)
    [209] = { [7273] = true },                                       -- Gahz'rilla: the mallet summons her
    [229] = { [10584] = true, [16042] = true, [10264] = true, [16080] = true, [10899] = true },  -- Urok Doomhowl
        -- (the pike), Lord Valthalak and Mor Grayhoof (summoned), Solakar Flamewreath (the Father Flame's event),
        -- Goraluk Anvilcrack (a quest's boss off the way)
    [230] = { [8929] = true, [9443] = true, [16059] = true, [9476] = true, [9543] = true, [9499] = true,
        [9537] = true },  -- Moira (spared), a random dark keeper, Theldren (the banner), Doomgrip (the vault's
        -- lockers), Ribbly (a quest's), Plugger (only when the ale is taken), Hurley (only when his ale is drunk)
    [289] = { [10506] = true, [14516] = true, [16118] = true },      -- Kirtonos, Darkreaver, Kormok: summoned
    [329] = { [10393] = true, [10809] = true, [11120] = true, [11121] = true, [16101] = true, [11143] = true, [11082] = true,
        [10558] = true },
        -- Skul, Stonespine, Hearthsinger Forresten (rare spawns), the two smiths (the plans), Jarien (summoned), Malown (the mailboxes),
        -- the Stratholme Courier (a walking key carrier)
    [429] = { [11467] = true, [16097] = true, [14506] = true, [14324] = true },  -- Tsu'zee (a rare spawn), Isalien,
        -- Lord Hel'nurath (summoned), Cho'Rush the Observer (gives up when King Gordok dies)
    [2974] = { [269104] = true, [269151] = true },                   -- Moontouched Wanderer (fought in 11 logged runs, the
        -- other bosses in 26-30), Sabella No-Eyes (in none): no encounter of their own, groups do not plan them
    [3001] = { [261993] = true },                                    -- King Op: a rare that does not come every run
}

local ONE_OF = {
    [230] = { { 9027, 9028, 9029, 9030, 9031, 9032 } },              -- the Ring of Law's challenger
}

local function Group(id, npc)
    for _, g in ipairs(ONE_OF[id] or {}) do
        for _, n in ipairs(g) do if n == npc then return g end end
    end
end

local function Info(npc)
    local svc = Sendit.Service("dungeons")
    return svc and svc.Boss and svc.Boss(npc)
end

function BossTally.Optional(id, npc)
    return OPTIONAL[id] ~= nil and OPTIONAL[id][npc] == true
end

function BossTally.Due(id, npc, killed)
    local info = Info(npc)
    if not info or info.rare or BossTally.Optional(id, npc) then return false end
    for _, n in ipairs(Group(id, npc) or { npc }) do
        local i = n == npc and info or Info(n)
        if i and killed(n, i) then return false end
    end
    return true
end

function BossTally.OneWing(id)
    local wing
    for _, b in ipairs(id and ns.Spots.Of(id, "boss") or {}) do
        local info = Info(b.npc)
        if info then
            if wing and info.id ~= wing then return false end
            wing = info.id
        end
    end
    return wing ~= nil
end

function BossTally.Count(id, killed, wings)
    local down, all, seen = 0, 0, {}
    for _, b in ipairs(id and ns.Spots.Of(id, "boss") or {}) do
        local info = Info(b.npc)
        local group = Group(id, b.npc)
        local key = group or b.npc
        if info and not info.rare and not (OPTIONAL[id] and OPTIONAL[id][b.npc]) and not seen[key]
            and (not wings or wings[info.id]) then
            seen[key] = true
            all = all + 1
            local hit = false
            for _, npc in ipairs(group or { b.npc }) do
                local i = npc == b.npc and info or Info(npc)
                if i and killed(npc, i) then hit = true end
            end
            if hit then down = down + 1 end
        end
    end
    return down, all
end
