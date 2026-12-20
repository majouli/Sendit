--[[
  InstanceFacts: what the instance list's search and filters read about an instance.
  InstanceFacts.Bosses(id) -> { { npc, name }, ... }   its bosses (no rares), names in the language now
  InstanceFacts.Items(id) -> { { item, npc }, ... }    the loot of its bosses, each item once (kept: the data is fixed)
  InstanceFacts.Quests(id) -> { { name, log = in the quest log }, ... }   its quests this character may do
  InstanceFacts.Fits(entry) -> boolean   its level range fits the player's (it may start ABOVE levels higher)
  InstanceFacts.Reals(id) -> Reals still to take there today, all its bosses give (Reals.Instance)
]]
local _, ns = ...
local InstanceFacts = {}
ns.InstanceFacts = InstanceFacts

local ABOVE = 2
local Plain, Call = Sendit.Safe.Plain, Sendit.Safe.Call
local items = {}  -- [id] = { { item, npc }, ... }

local function Dungeons() return Sendit.Service("dungeons") end

local function EachBoss(id, fn)
    local svc = Dungeons()
    if not (svc and svc.Boss) then return end
    local seen = {}
    for _, b in ipairs(ns.Spots.Of(id, "boss") or {}) do
        local info = not seen[b.npc] and svc.Boss(b.npc)
        seen[b.npc] = true
        if info and not info.rare then fn(b.npc, info) end
    end
end

function InstanceFacts.Bosses(id)
    local out = {}
    EachBoss(id, function(npc, info)
        if info.name then out[#out + 1] = { npc = npc, name = info.name } end
    end)
    return out
end

function InstanceFacts.Items(id)
    if items[id] then return items[id] end
    local out, seen = {}, {}
    EachBoss(id, function(npc, info)
        for _, l in ipairs(info.loot or {}) do
            local item = l[1]
            if item and not seen[item] then
                seen[item] = true
                out[#out + 1] = { item = item, npc = npc }
            end
        end
    end)
    if Dungeons() then items[id] = out end
    return out
end

function InstanceFacts.Quests(id)
    local svc, out = Sendit.Service("quests"), {}
    for _, q in ipairs(svc and svc.ForInstance and svc.ForInstance(id) or {}) do
        if q.name then out[#out + 1] = { name = q.name, log = q.state == "active" or q.state == "ready" } end
    end
    return out
end

function InstanceFacts.Fits(e)
    local level = Plain(Call(UnitLevel, "player"), "number")
    return level ~= nil and (e.min or 0) > 0 and e.min - ABOVE <= level and level <= math.max(e.max or 0, e.min)
end

function InstanceFacts.Reals(id) return ns.Reals.Instance(id) end
