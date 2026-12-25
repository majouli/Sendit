--[[
  BossAppear: how a boss comes to be there when it does not simply stand in the instance - for its tooltip and a small
  badge on its pin. The knowledge and its texts are Sendit Dungeons' ("dungeons" service: Appear); the map adds what
  only it knows: a boss only the scripts bring in (Spots src "script") or only a drawn floor pins (src "drawn").
  BossAppear.Of(id, npc, info) -> { text, badge = "key" | "rare" } | nil   (nil without the Dungeons module)
  BossAppear.Scripted(id, npc) -> true | false   only a script or a drawn floor pins it (the "maps" service's Scripted)
]]
local _, ns = ...
local BossAppear = {}
ns.BossAppear = BossAppear

local KEY = "Interface\\Icons\\INV_Misc_Key_03"
local STAR = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_1"
BossAppear.BADGE = { key = KEY, rare = STAR }

function BossAppear.Scripted(id, npc)
    for _, b in ipairs(id and ns.Spots.Of(id, "boss") or {}) do
        if b.npc == npc and (b.src == "script" or b.src == "drawn") then return true end
    end
    return false
end

function BossAppear.Of(id, npc, info)
    local svc = Sendit.Service("dungeons")
    if not (svc and svc.Appear) then return nil end
    return svc.Appear(npc, { rare = info and info.rare, scripted = BossAppear.Scripted(id, npc) })
end
