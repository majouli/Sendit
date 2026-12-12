--[[
  BossSpots: learns where a boss lies from looting its corpse - the player stands at it then. The tracked
  position (Tracker) of at most FRESH seconds before the loot counts as one visit of the boss's spot
  (Spots.Learn, kind "boss"). Nothing is learned while neither map tracks the player.
]]
local _, ns = ...

local FRESH = 3  -- seconds: an older position is not where the corpse lies

local last, lastId, lastAt

ns.Tracker.On(function(state, id)
    if state and state.wx and state.wy then last, lastId, lastAt = state, id, GetTime() end
end, "bossSpots")

ns.Kills.OnLooted(function(id, npc)
    if last and lastId == id and GetTime() - lastAt <= FRESH then
        ns.Spots.Learn(id, "boss", npc, last.wx, last.wy, last.wz)
    end
end)
