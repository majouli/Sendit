--[[
  Camera: the direction the arrow shows inside an instance, where the client gives no facing - where the camera
  looks, as the Locator shows it (eased, turned on every frame): it turns with the mouse and the turn keys alike.
  Camera.Yaw() -> radians | nil
]]
local _, ns = ...
local Camera = {}
ns.Camera = Camera

function Camera.Yaw() return (select(8, ns.Locator.Shown())) end
