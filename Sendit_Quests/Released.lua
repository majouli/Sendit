--[[
  Released: content the Forever servers have not opened yet - its quests stay out of the overview (counts,
  advice, regions), as they cannot be done. A hand list (the client already carries these instances): every raid
  not released by 2026-12-19 (live raids then: Onyxia's Lair, Hyjal Summit, the Barrow Deeps; release news and
  the official roadmap). Take an instance out when it opens.
  Released.Quest(id) -> false when the quest belongs to (or has objectives in) an unreleased instance
  Released.Group(key) -> false for an unreleased instance's group key
]]
local _, ns = ...
local Released = {}
ns.Released = Released
local CLOSED = {
    ["area:2717"] = true,  -- Molten Core
    ["area:2677"] = true,  -- Blackwing Lair
    ["area:1977"] = true,  -- Zul'Gurub
    ["area:3429"] = true,  -- Ruins of Ahn'Qiraj
    ["area:3428"] = true,  -- Ahn'Qiraj (temple)
    ["area:3456"] = true,  -- Naxxramas
}

function Released.Group(key) return not CLOSED[key] end

function Released.Quest(id)
    if CLOSED[ns.Database.GroupKey(id)] then return false end
    for _, key in ipairs(ns.questInstances and ns.questInstances[id] or {}) do
        if CLOSED[key] then return false end
    end
    return true
end
