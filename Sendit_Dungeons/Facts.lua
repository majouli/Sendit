--[[
  Facts: the read-only questions the browser's parts ask about bosses, in one place, no frames. Gains and set-piece
  counts are cached per generation: Facts.Bump() (the boost or the set filter changed, Signals "recorder") starts a
  new one. Kills and
  wishes are read live (they change without a signal here); the "maps" service is asked only here.
  Facts.Gain(itemID) -> Boost.Item rating | nil (one Boost.Item per item per generation)
  Facts.Best(rows) -> the best rating over Database.Loot rows | nil;  Facts.BossGain(boss) -> rating | nil
  Facts.SetHits(boss) -> set pieces the set filter hits among its drops (0 with sets off)
  Facts.Killed(d, boss) -> true | false (maps.Killed);  Facts.Wished(d, boss) -> count > 0 | nil (Wishlist.CountBoss)
  Facts.HasMap(d) -> the maps service has its map;  Facts.OpenMap(d);  Facts.generation, Facts.Bump()
]]
local _, ns = ...
local Facts = { generation = 0 }
ns.Facts = Facts
local gains, bossGains, hits = {}, {}, {}

function Facts.Bump()
    Facts.generation = Facts.generation + 1
    gains, bossGains, hits = {}, {}, {}
end

ns.Signals.On("recorder", Facts.Bump)  -- recorded drops joined a boss's loot

function Facts.Gain(itemID)
    local r = gains[itemID]
    if r == nil then
        r = ns.Boost.Item(itemID) or false
        gains[itemID] = r
    end
    return r or nil
end

function Facts.Best(rows)
    local best
    for _, drop in ipairs(rows) do
        local r = Facts.Gain(drop[1])
        if r and r.pct and (not best or r.pct > best.pct) then best = r end
    end
    return best
end

function Facts.BossGain(boss)
    local r = bossGains[boss]
    if r == nil then
        r = Facts.Best(ns.Database.Loot(boss)) or false
        bossGains[boss] = r
    end
    return r or nil
end

function Facts.SetHits(boss)
    if not ns.Sets.On() then return 0 end
    local n = hits[boss]
    if n == nil then
        n = 0
        for i = 1, #boss.loot, 2 do if ns.Sets.Hit(boss.loot[i]) then n = n + 1 end end
        hits[boss] = n
    end
    return n
end

local function Maps() return Sendit.Service("maps") end

function Facts.Killed(d, boss)
    local maps = Maps()
    if not (maps and type(maps.Killed) == "function" and d and boss and boss.npc ~= nil) then return false end
    local ok, dead = pcall(maps.Killed, d.map, boss.npc)
    return ok and dead == true
end

function Facts.Wished(d, boss)
    local list = ns.Wishlist
    local n = list and type(list.CountBoss) == "function" and d and list.CountBoss(d.id, boss)
    return type(n) == "number" and n > 0 and n or nil
end

function Facts.HasMap(d)
    local maps = Maps()
    return d ~= nil and maps ~= nil and type(maps.Has) == "function" and maps.Has(d.map) and true or false
end

function Facts.OpenMap(d)
    local maps = Maps()
    if maps and d then maps.Open(d.map) end
end
