--[[
  RunStats: what recorded runs of Forever's dungeons and raids show (Data/RunStats.lua, generated; only numbers that
  rest on enough runs - an entry or boss without them returns nil).
  RunStats.Clear(id) -> { seconds, runs, whole } | nil   id = a dungeon entry (map, a wing 100000 + activity);
    seconds = median clear time, whole = the runs cleared the whole instance (several wings), the time is theirs
  RunStats.Boss(enc) -> { kills, seconds, deaths, killers = { { spell, share }, ... }, casts = { { spell, share }, ... } } | nil
    enc = the boss's encounter (a boss fought "with" another: that one); seconds = median fight, deaths = player deaths
    per kill, killers = abilities that killed players (share = % of the deaths; spell 1 = a melee swing), casts = what
    the boss cast (share = % of the kills it was seen in); both lists biggest share first
  RunStats.Days() -> first, last   the days (since 1970) the runs come from
]]
local _, ns = ...
local RunStats = {}
ns.RunStats = RunStats
local data = ns.runStats or { clear = {}, boss = {}, days = {} }

local function Pairs(list)
    local out = {}
    for i = 1, #list, 2 do out[#out + 1] = { spell = list[i], share = list[i + 1] } end
    return out
end

function RunStats.Clear(id)
    local row = data.clear[id]
    if not row then return nil end
    return { seconds = row[1], runs = row[2], whole = row[3] == 1 }
end

function RunStats.Boss(enc)
    local row = data.boss[enc]
    if not row then return nil end
    return { kills = row[1], seconds = row[2], deaths = row[3], killers = Pairs(row[4]), casts = Pairs(row[5]) }
end

function RunStats.Days() return data.days[1], data.days[2] end
