--[[
  BossSpots: learns where a boss lies (Spots.Learn, kind "boss") - from looting its corpse (the player stands at it
  then: the tracked position of at most FRESH seconds before the loot), and from every won fight: the middle (median)
  of the player's tracked positions between ENCOUNTER_START and a won ENCOUNTER_END (the fight's place; the boss by
  the encounter's name, the dungeons service) - a raid boss nobody loots gets its spot from one kill.
  Nothing is learned while neither map tracks the player; a fight with fewer than MIN positions teaches nothing.
  BossSpots.Seen(state, id) a tracked position (Tracker.On)
]]
local _, ns = ...
local BossSpots = {}
ns.BossSpots = BossSpots
local Plain = Sendit.Safe.Plain

local FRESH = 3  -- seconds: an older position is not where the corpse lies
local MIN = 3    -- positions a fight needs to have a middle
local MAX = 900  -- positions kept per fight (the oldest go)

local last, lastId, lastAt
local fight  -- { id, name, xs, ys, zs } while an encounter runs

function BossSpots.Seen(state, id)
    if not (state and state.wx and state.wy) then return end
    last, lastId, lastAt = state, id, GetTime()
    if fight and fight.id == id then
        local n = #fight.xs + 1
        if n > MAX then
            table.remove(fight.xs, 1); table.remove(fight.ys, 1); table.remove(fight.zs, 1)
            n = MAX
        end
        fight.xs[n], fight.ys[n], fight.zs[n] = state.wx, state.wy, state.wz or false
    end
end
ns.Tracker.On(BossSpots.Seen, "bossSpots")

ns.Kills.OnLooted(function(id, npc)
    if last and lastId == id and GetTime() - lastAt <= FRESH then
        ns.Spots.Learn(id, "boss", npc, last.wx, last.wy, last.wz)
    end
end)

local function Median(list)
    local s = {}
    for _, v in ipairs(list) do if v then s[#s + 1] = v end end
    if #s == 0 then return nil end
    table.sort(s)
    return s[math.floor((#s + 1) / 2)]
end

local events = CreateFrame("Frame")
events:RegisterEvent("ENCOUNTER_START")
events:RegisterEvent("ENCOUNTER_END")
events:SetScript("OnEvent", function(_, event, _, name, _, _, success)
    if event == "ENCOUNTER_START" then
        local id = ns.Catalog.Here()
        fight = id and { id = id, name = Plain(name, "string"), xs = {}, ys = {}, zs = {} } or nil
        return
    end
    local f = fight
    fight = nil
    local won = Plain(success, "number") == 1 or Plain(success, "boolean") == true
    if not (f and won and f.name and #f.xs >= MIN) then return end
    local svc = Sendit.Service("dungeons")
    local npc = svc and svc.BossByName and svc.BossByName(f.id, f.name)
    if npc and npc ~= 0 then ns.Spots.Learn(f.id, "boss", npc, Median(f.xs), Median(f.ys), Median(f.zs)) end
end)
