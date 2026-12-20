--[[
  Find: what the browser's search hits (Sendit.TextMatch: every word, any case) - a dungeon by its name, one of its
  bosses or its own drops; a boss by its name or one of its drops; an item by its name, type, subtype and slot in
  the client's language. Items the client has not loaded yet are asked for in turn (Sendit.ItemLoader, a slice a
  frame) while a search runs - the dungeon on screen first (Find.Prefer: its own queue); Find.OnItem(fn(itemID))
  hears each that arrives and hits.
  Find.Set(query) (the same query keeps what was found);  Find.Active();  Find.Prefer(d);
  Find.Dungeon(d) / Boss(boss) / Item(itemID) -> bool (false without a search)
]]
local _, ns = ...
local Find = {}
ns.Find = Find

local BUDGET_MS = 2  -- per frame for the items asked for

local query, match
local hits = {}      -- itemID -> bool for the query (items not loaded yet: absent)
local texts = {}     -- itemID -> { name, type, subtype, slot } in the client's language
local listeners = {}
local front, back = Sendit.ItemLoader.New(), Sendit.ItemLoader.New()  -- the dungeon on screen, every other
local preferred

local function Text(itemID)
    local t = texts[itemID]
    if t then return t end
    local ok, name, _, _, _, _, kind, sub, _, slot = pcall((C_Item or {}).GetItemInfo, itemID)
    if not (ok and Sendit.Safe.IsPlain(name) and type(name) == "string") then return nil end
    t = { name, kind, sub, type(slot) == "string" and slot ~= "" and _G[slot] or nil }
    texts[itemID] = t
    return t
end

local driver = CreateFrame("Frame")
driver:Hide()
local function Try(itemID)
    local t = Text(itemID)
    if not t then return false end
    if hits[itemID] ~= nil then return true end  -- the other queue had it
    local hit = match(t[1], t[2], t[3], t[4]) == true
    hits[itemID] = hit
    if hit then for _, fn in ipairs(listeners) do pcall(fn, itemID) end end
    return true
end

local function Lost(itemID) if hits[itemID] == nil then hits[itemID] = false end end

driver:SetScript("OnUpdate", function(self)
    if not match or front.Count() + back.Count() == 0 then return self:Hide() end
    local start, now = debugprofilestop(), GetTime()
    local function Spent() return debugprofilestop() - start > BUDGET_MS end
    front.Step(now, Spent, Try, Lost)
    back.Step(now, Spent, Try, Lost)
end)

local function Ask(queue, itemID)
    if ns.Missing.Is(itemID) then return end
    queue.Wait(itemID, GetTime())
    driver:Show()
end

function Find.Set(text)
    text = text or ""
    if text == query then return match ~= nil end
    query, match, hits = text, Sendit.TextMatch.Matcher(text), {}
    if not match then front.Clear() back.Clear() end
    if preferred then Find.Prefer(preferred) end
    return match ~= nil
end

function Find.Prefer(d)
    if d ~= preferred then front.Clear() end
    preferred = d
    if not (match and d) then return end
    local function Each(boss)
        for i = 1, #boss.loot, 2 do
            local id = boss.loot[i]
            if hits[id] == nil and not Text(id) then Ask(front, id) end
        end
    end
    for _, boss in ipairs(d.bosses) do Each(boss) end
    local drops = ns.Database.Drops(d)
    if drops then Each(drops) end
end

function Find.Active() return match ~= nil end

function Find.Item(itemID)
    if not match then return false end
    local hit = hits[itemID]
    if hit ~= nil then return hit end
    local t = Text(itemID)
    if not t then
        Ask(back, itemID)
        return false
    end
    hit = match(t[1], t[2], t[3], t[4]) == true
    hits[itemID] = hit
    return hit
end

function Find.Boss(boss)
    if not match then return false end
    if not boss.drops and match(ns.Database.BossName(boss)) then return true end
    for i = 1, #boss.loot, 2 do
        if Find.Item(boss.loot[i]) then return true end
    end
    return false
end

function Find.Dungeon(d)
    if not match then return true end
    if match(ns.Database.Name(d)) then return true end
    local found = false
    for _, boss in ipairs(d.bosses) do
        if Find.Boss(boss) then found = true break end
    end
    local drops = not found and ns.Database.Drops(d)
    return found or (drops and Find.Boss(drops)) or false
end

function Find.OnItem(fn) listeners[#listeners + 1] = fn end
