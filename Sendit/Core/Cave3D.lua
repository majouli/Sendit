--[[
  Cave3D (Sendit.Cave3D): the 3D models of raid fight rooms for Replay's films (packed meshes, drawn by
  Sendit.Mesh3D), from the load-on-demand part Sendit_Caves - loaded the first time a model is asked for.
  Cave3D.Get(key) -> the raw model (Data/Cave_*.lua format; key: the boss NPC its film is of) | nil
  Cave3D.Attach(t) - Sendit_Caves hands its table before its data files fill it
]]
local Cave3D = {}
Sendit.Cave3D = Cave3D

local caves, tried

function Cave3D.Attach(t) caves = t end

function Cave3D.Get(key)
    if not caves and not tried then
        tried = true
        local load = C_AddOns and C_AddOns.LoadAddOn or _G["LoadAddOn"]
        if load then pcall(load, "Sendit_Caves") end
    end
    return caves and key and caves[key] or nil
end
