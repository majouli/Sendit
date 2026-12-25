--[[
  BoostQuests: the gear boost for a dungeon's quest rewards - the reward items of the quests the "quests" service lists
  for its instance (ForInstance: per chain the step to do now; none turned in), rated in the boss loot's scan (Boost
  takes their items into it). A reward counts like a drop: Boost.Item (threshold, slot and armour filters, range).
  Collected when the scan starts: a quest taken or turned in since shows after the next start.
  BoostQuests.Collect(reach)   the quests of every dungeon enterable at that level (Boost.Start)
  BoostQuests.Ids(id) -> { itemID, ... } of dungeon id's quest rewards (the scan's order)
  Boost.QuestGains(id) -> { { quest = { id, name, state, ... } (the ForInstance entry), item = itemID, gain = pct,
    rating = Boost.Item's answer, choice = one to pick of several }, ... } biggest gain first | nil (none counts)
]]
local _, ns = ...
local BoostQuests = {}
ns.BoostQuests = BoostQuests
local byDungeon = {}  -- id -> { { quest, item, choice }, ... }

local function Rewards(svc, d)
    local list = d.map ~= 0 and svc.ForInstance and svc.ForInstance(d.map)
    local out = {}
    for _, quest in ipairs(list or {}) do
        if quest.state ~= "done" then
            for _, r in ipairs(svc.Rewards(quest.id) or {}) do
                out[#out + 1] = { quest = quest, item = r.itemID, choice = r.choice }
            end
        end
    end
    return out
end

function BoostQuests.Collect(reach)
    byDungeon = {}
    local svc = Sendit.Service("quests")
    if not (svc and svc.Rewards) then return end
    for _, d in ipairs(ns.Database.All()) do
        if ns.Database.Enterable(d, reach) then
            local ok, list = pcall(Rewards, svc, d)
            if ok and #list > 0 then byDungeon[d.id] = list end
        end
    end
end

function BoostQuests.Ids(id)
    local out = {}
    for i, e in ipairs(byDungeon[id] or {}) do out[i] = e.item end
    return out
end

function ns.Boost.QuestGains(id)
    local out = {}
    for _, e in ipairs(byDungeon[id] or {}) do
        local r = ns.Boost.Item(e.item)
        if r then out[#out + 1] = { quest = e.quest, item = e.item, gain = r.pct, rating = r, choice = e.choice } end
    end
    table.sort(out, function(a, b)
        if a.gain ~= b.gain then return a.gain > b.gain end
        return a.item < b.item
    end)
    return #out > 0 and out or nil
end
