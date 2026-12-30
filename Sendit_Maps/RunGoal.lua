--[[
  RunGoal: with a run picked (TourBar) inside its instance, the goal (Nav) is the run's next boss - the first in the
  player's order (RunPlan) still alive, not skipped and not out of reach from where the player stands (Reachable:
  back once a walk reaches it again); the way from the player there flows on the window and the compact map. A kill,
  a skip, a new order or the reach changing moves it on. A suggested goal (Suggest) gives way to it.
  A goal of the player's own in this instance wins and stays until its boss dies (one in another instance gives way); once the run's goal ends (reached, or dropped by a click on its ring) no
  new one comes until the next kill, pick or change of the run.
  RunGoal.Next(id) -> npc of the run's next boss | nil;  RunGoal.Visit() the tracker started or stopped (tests)
]]
local _, ns = ...
local RunGoal = {}
ns.RunGoal = RunGoal

local mine, quiet  -- the goal set here { id, npc }; true: wait for a kill or pick

local function Open(id, npc)
    return ns.Kills.Killed(id, nil, npc) ~= true and not ns.RunPlan.Skipped(id, npc) and not ns.Reachable.Off(id, npc)
end

function RunGoal.Next(id)
    local t = ns.TourBar.Picked(id)
    if not t then return nil end
    for _, npc in ipairs(ns.RunPlan.Stops(id, t)) do
        if Open(id, npc) then return npc end
    end
end

local function Ours(g) return g and mine and g.id == mine.id and g.npc == mine.npc end

local function Update()
    local id = ns.Catalog.Here()
    local g = ns.Nav.Goal()
    if g and g.suggested then g = nil end  -- nobody's pick: the run's goal replaces it
    if g and not Ours(g) and g.npc and g.id == id and ns.Kills.Killed(id, nil, g.npc) == true then
        ns.Nav.Clear()  -- the player's own boss is dead: the run goes on
        g = nil
    end
    if g and not Ours(g) and g.id == id then mine = nil return end  -- the player's own goal here (one elsewhere: left behind)
    local npc = id and RunGoal.Next(id)
    if not npc then
        if Ours(g) then mine = nil; ns.Nav.Clear() end
        return
    end
    if quiet or (g and g.npc == npc) then return end
    mine = { id = id, npc = npc }
    ns.Trace("run goal", id, npc)
    ns.Nav.ToBoss(id, npc)
    if not Ours(ns.Nav.Goal()) then mine = nil end
end

local function Again() quiet = false; Update() end

ns.Kills.OnChange(Again)
ns.TourBar.OnPick(Again)
ns.RunPlan.OnChange(Again)
ns.Reachable.OnChange(function() Update() end)
-- a start or stop (the tracker restarts on entering): the run's goal goes with it, else it would pass for the player's own
function RunGoal.Visit()
    if Ours(ns.Nav.Goal()) then ns.Nav.Clear() end
    quiet = false; mine = nil; Update()
end
ns.Tracker.OnRun(function() RunGoal.Visit() end)
ns.BossOrder.OnChange(function() Update() end)
ns.Nav.OnChange(function()
    if mine and not ns.Nav.Goal() then mine, quiet = nil, true end  -- the run's goal ended
end)
