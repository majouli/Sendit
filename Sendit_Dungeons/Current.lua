--[[
  Current: the dungeon the player stands in and its next living boss, so the window can open there.
  The instance from the client (GetInstanceInfo's instance map ID), the next boss from Sendit Maps ("maps" service
  NextBoss: the run picked, else the first living one by its number); an instance of wings: the wing holding that boss.
  Current.Here() -> id (Database.Get), npc | nil, boss index in that dungeon | nil   nil outside a known instance; no npc
    without Maps or with every boss down
]]
local _, ns = ...
local Safe = Sendit.Safe
local Current = {}
ns.Current = Current

local function InstanceMap()
    local _, kind, _, _, _, _, _, map = Safe.Call(GetInstanceInfo)
    kind, map = Safe.Plain(kind, "string"), Safe.Plain(map, "number")
    if not kind or kind == "none" or not map or map == 0 then return nil end
    return map
end

local function NextBoss(map)
    local svc = Sendit.Service("maps")
    if not (svc and svc.NextBoss) then return nil end
    local ok, npc = pcall(svc.NextBoss, map)
    return ok and Safe.Plain(npc, "number") or nil
end

function Current.Here()
    local map = InstanceMap()
    if not map then return nil end
    local first
    local npc = NextBoss(map)
    for _, d in ipairs(ns.Database.All()) do
        if d.map == map then
            first = first or d
            for b, boss in ipairs(d.bosses) do
                if npc and boss.npc == npc then return d.id, npc, b end
            end
        end
    end
    if not first then return nil end
    return first.id, nil, nil
end
