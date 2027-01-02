local _, ns = ...

local Loot = {}
ns.Loot = Loot

function Loot.Expand(flat, first)
    local out = {}
    for i = first or 1, #flat, 4 do
        local item = flat[i]
        out[#out + 1] = {
            item = item, chance = flat[i + 1] / 100, min = flat[i + 2], max = flat[i + 3],
            quality = ns.ItemQuality[item],
        }
    end
    return out
end

function Loot.Items()
    local list = {}
    for item in pairs(ns.ItemQuality) do list[#list + 1] = item end
    return list
end

local SOURCES = {
    skinning = function() return { { ns.SkinLoot, 1 }, { ns.SkinLevel, 1 } } end,
    mining = function() return { { ns.MineNodes, 4 } } end,
    herbalism = function() return { { ns.HerbNodes, 4 } } end,
}
local byProfession = {}

local function Collect(prof)
    local seen, out = {}, {}
    local function add(id)
        if id and not seen[id] then
            seen[id] = true
            out[#out + 1] = id
        end
    end
    if prof == "disenchant" then
        for _, id in pairs(ns.Mats) do add(id) end
    else
        for _, source in ipairs(SOURCES[prof] and SOURCES[prof]() or {}) do
            for _, flat in pairs(source[1] or {}) do
                for i = source[2], #flat, 4 do add(flat[i]) end
            end
        end
    end
    table.sort(out)
    return out
end

function Loot.ItemsOf(prof)
    byProfession[prof] = byProfession[prof] or Collect(prof)
    return byProfession[prof]
end
