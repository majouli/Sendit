--[[ Bags: one snapshot of the current character's carried items per change. A partial surplus
  always refers to the combined bag count. Only an entirely redundant item gets a cross. ]]
local _, ns = ...
local Safe = Sendit.Safe
local Plain, Call = Safe.Plain, Safe.Call
ns.lastBag = _G["NUM_BAG_SLOTS"] or 4
ns.module = Sendit:RegisterModule({
    key = "questItems", title = "Quest Items", addon = "Sendit_QuestItems",
    icon = "Interface\\Icons\\INV_Misc_Bag_10",
})

local cache, pending
local function Inspect(stock)
    local api = C_Item or {}
    local id = stock.id
    stock.name = Plain(Call(api.GetItemNameByID, id), "string")
    local cached = Safe.Bool(Call(api.IsItemDataCachedByID, id))
    if not stock.name or cached ~= true then
        stock.unknown = true
        if cached == false then Call(api.RequestLoadItemDataByID, id) end
        return
    end
    if not api.GetItemSpell then stock.unknown = true return end
    local ok, spell, spellID = pcall(api.GetItemSpell, id)
    if not ok or Safe.IsSecret(spell) or Safe.IsSecret(spellID) then
        stock.unknown = true
    elseif spell or spellID then
        stock.protected = true
    end
end

local function Add(items, bag, slot, info)
    local id = Plain(info.itemID, "number")
    if not id then return end
    if not ns.links[id] then
        local _, _, _, _, _, class = Call(C_Item and C_Item.GetItemInfoInstant, id)
        if Plain(class, "number") ~= 12 then return end
    end
    local stock = items[id]
    if not stock then
        stock = { id = id, total = 0 }
        items[id] = stock
    end
    local n = Plain(info.stackCount, "number")
    if not n or n < 1 or n % 1 ~= 0 or Safe.Bool(info.isLocked) ~= false then stock.unknown = true end
    stock.total = stock.total + (n or 0)
    if Safe.IsSecret(info.hasLoot) or info.hasLoot then stock.protected = true end
    local q = Plain(Call(C_Container.GetContainerItemQuestInfo, bag, slot), "table")
    if not q or Safe.IsSecret(q.questID) or Safe.Bool(q.isActive) == nil then
        stock.unknown = true
        return
    end
    local qid = Plain(q.questID, "number")
    if qid and qid > 0 then
        if stock.quest and stock.quest ~= qid then stock.unknown = true end
        stock.quest = qid
    end
    if q.isActive then stock.active = true end
end

local function Inventory()
    local items = {}
    local api = C_Container or {}
    for bag = 0, ns.lastBag do
        local n = Plain(Call(api.GetContainerNumSlots, bag), "number") or 0
        for slot = 1, n do
            local info = Plain(Call(api.GetContainerItemInfo, bag, slot), "table")
            if info then Add(items, bag, slot, info) end
        end
    end
    return items
end

function ns.Result(id)
    id = Plain(id, "number")
    if ns.disabled or not id then return end
    if not cache and not ns.links[id] then
        local _, _, _, _, _, class = Call(C_Item and C_Item.GetItemInfoInstant, id)
        if Plain(class, "number") ~= 12 then return end
    end
    if not cache then cache = Inventory() end
    local stock = cache[id]
    if not stock then return end
    if not stock.result then
        Inspect(stock)
        stock.result = ns.Check(stock)
    end
    return stock.result
end

function ns.Refresh()
    cache = nil
    if pending then return end
    pending = true
    C_Timer.After(0, function()
        pending = nil
        cache = nil
        if ns.Repaint then ns.Repaint() end
    end)
end

local events = CreateFrame("Frame")
for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "BAG_UPDATE_DELAYED", "QUEST_LOG_UPDATE",
                          "QUEST_TURNED_IN", "QUEST_ACCEPTED", "QUEST_REMOVED", "ITEM_DATA_LOAD_RESULT" }) do
    pcall(events.RegisterEvent, events, event)
end
events:SetScript("OnEvent", function(_, event, id, success)
    if event == "ITEM_DATA_LOAD_RESULT" then
        id = Plain(id, "number")
        if not (Safe.Bool(success) and id and cache and cache[id] and cache[id].unknown) then return end
    end
    ns.Refresh()
end)

local off = {}
Sendit.OnModuleSwitch(function(addon, on)
    if addon == "Sendit_QuestItems" or addon == "Sendit_Quests" then
        off[addon] = not on
        ns.disabled = off.Sendit_QuestItems or off.Sendit_Quests
        ns.Refresh()
    end
end)
