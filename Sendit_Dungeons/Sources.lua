--[[
  Sources: where an item drops - an index item -> sources built once from the bundled data on the first ask.
  Sources.Of(itemID) -> { { dungeon = d, boss = boss card, index = boss index | nil (anywhere in the instance),
                            chance = percent | 0 }, ... } biggest chance first | nil
  Sources.Reset()  the data changed (Recorder.Apply): built anew on the next ask;  Sources.generation counts resets
]]
local _, ns = ...
local DB = ns.Database
local Sources = { generation = 0 }
ns.Sources = Sources

local index

local function Add(item, entry)
    local list = index[item]
    if not list then
        list = {}
        index[item] = list
    end
    for _, e in ipairs(list) do
        if e.dungeon == entry.dungeon and e.boss == entry.boss then return end
    end
    list[#list + 1] = entry
end

local function ByChance(a, b)
    if a.chance ~= b.chance then return a.chance > b.chance end
    return (a.index or math.huge) < (b.index or math.huge)
end

local function Build()
    index = {}
    for _, d in ipairs(DB.All()) do
        for i, boss in ipairs(d.bosses) do
            for k = 1, #boss.loot, 2 do
                Add(boss.loot[k], { dungeon = d, boss = boss, index = i, chance = boss.loot[k + 1] or 0 })
            end
        end
        local card = DB.Drops(d)
        if card then
            for k = 1, #card.loot, 2 do Add(card.loot[k], { dungeon = d, boss = card, chance = 0 }) end
        end
    end
    for _, list in pairs(index) do table.sort(list, ByChance) end
end

function Sources.Of(itemID)
    if type(itemID) ~= "number" then return nil end
    if not index then Build() end
    return index[itemID]
end

function Sources.Reset()
    index = nil
    Sources.generation = Sources.generation + 1
end
