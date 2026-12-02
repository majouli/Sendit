--[[
  Sendit_Maps_Walk: the instances' walk data for Sendit Maps (Data/Walk.lua), a load-on-demand part so the game
  holds it only once Maps asks for it (Maps/Walks.lua).
  Service "mapsWalk": Of(instanceMapID) -> walk | nil
]]
local _, ns = ...

Sendit.Provide("mapsWalk", { Of = function(id) return ns.walk[id] end })
