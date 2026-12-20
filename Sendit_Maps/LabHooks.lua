--[[
  LabHooks: the position finding's parts for the developers' Lab (Sendit_Lab, never published) - service "mapsLab".
  Sightings: Want(who, place), On(fn(reading)), Nodes(), Place(), Hold(on);  Node(id) -> x, y, z;  Locator: Start(place, center?), Stop(),
  IsRunning(), Get(), OnFix(fn(fix)), Center(id), Yaw();  Motion: Offset(), Turning();  Here() -> instance map ID | nil
  Kills: OnEvidence(fn(kind, evidence, changed)), OnChange(fn), Killed(id, enc, npc);  Goal() -> npc of the way's goal,
  npc of the run's next boss | nil;  OnView(fn(kind, ...)) - the map window's level changes and why, the player's floor,
  the arrow's goal and where it is drawn (ViewLog);  Nav: OnChange(fn), Goal(), Way(id), Here() - the way shown
]]
local _, ns = ...

Sendit.Provide("mapsLab", {
    Sightings = { Want = ns.Sightings.Want, On = ns.Sightings.On, Nodes = ns.Sightings.Nodes, Place = ns.Sightings.Place,
        Hold = ns.Sightings.Hold },
    Node = function(id) local n = ns.anchors.nodes[id] if n then return n[1], n[2], n[3] end end,
    Locator = { Start = ns.Locator.Start, Stop = ns.Locator.Stop, IsRunning = ns.Locator.IsRunning, Get = ns.Locator.Get,
        OnFix = ns.Locator.OnFix, Center = ns.Locator.Center, Yaw = ns.Locator.Yaw },
    Motion = { Offset = ns.Motion.Offset, Turning = ns.Motion.Turning },
    Here = ns.Catalog.Here,
    Kills = {  -- Kills loads after this file
        OnEvidence = function(fn) ns.Kills.OnEvidence(fn) end,
        OnChange = function(fn) ns.Kills.OnChange(fn) end,
        Killed = function(...) return ns.Kills.Killed(...) end,
    },
    OnView = function(fn) ns.ViewLog.On(fn) end,
    Nav = {  -- Nav loads after this file
        OnChange = function(fn) ns.Nav.OnChange(fn) end,
        Goal = function() return ns.Nav.Goal() end,
        Way = function(id) return ns.Nav.Way(id) end,
        Here = function() return ns.Nav.Here() end,
    },
    Goal = function()
        local g, id = ns.Nav.Goal(), ns.Catalog.Here()
        return g and g.npc, id and ns.RunGoal.Next(id)
    end,
})
