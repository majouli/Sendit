--[[
  LabHooks: the position finding's parts for the developers' Lab (Sendit_Lab, never published) - service "mapsLab".
  Sightings: Want(who, place), On(fn(reading)), Nodes(), Place(), Hold(on);  Node(id) -> x, y, z;  Locator: Start(place, center?), Stop(),
  IsRunning(), Get(), OnFix(fn(fix)), Center(id), Yaw();  Motion: Offset(), Turning();  Here() -> instance map ID | nil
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
})
