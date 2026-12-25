--[[
  Wishlist: the items a character wants, kept per character in the module's own data. The character's key is read
  at PLAYER_LOGIN (or on the first ask) and kept: a name that turns secret later changes nothing.
  SenditDungeonsWish (account) = { version, chars = { ["Name-Realm"] = { [itemID] = time added } } }
  Wishlist.Toggle(itemID) -> wished now;  Has(itemID);  All([char]) -> itemIDs, oldest first;  Chars() -> keys
  Wishlist.Count(dungeonID) -> wished items dropping there (each once);  CountBoss(dungeonID, boss card)
  Wishlist.OnChange(fn(itemID, wished)) (Signals "wish");  Wishlist.Owned(item) -> in bags, bank or worn (itemID or link)
]]
local _, ns = ...
local Safe = Sendit.Safe
local Wishlist = {}
ns.Wishlist = Wishlist

local counts, countsAt  -- { [dungeonID] = { total, bosses = { [boss card] = n } } } for Sources.generation

local charKey

local function ReadKey()
    local name, realm = Safe.Call(UnitName, "player"), Safe.Call(GetRealmName)
    name, realm = Safe.Plain(name, "string"), Safe.Plain(realm, "string")
    if not name or name == "" then return nil end
    return name .. "-" .. (realm or "")
end

local function CharKey()
    charKey = charKey or ReadKey()
    return charKey
end

local login = CreateFrame("Frame")
login:RegisterEvent("PLAYER_LOGIN")
login:SetScript("OnEvent", function() charKey = ReadKey() end)

local function Store()
    SenditDungeonsWish = type(SenditDungeonsWish) == "table" and SenditDungeonsWish or {}
    SenditDungeonsWish.version = SenditDungeonsWish.version or 1
    SenditDungeonsWish.chars = SenditDungeonsWish.chars or {}
    return SenditDungeonsWish.chars
end

-- the character's list; created only when asked to write
local function List(char, create)
    local chars = Store()
    char = char or CharKey()
    if not char then return nil end
    if not chars[char] and create then chars[char] = {} end
    return chars[char]
end

function Wishlist.Has(itemID)
    local list = List()
    return list ~= nil and list[itemID] ~= nil
end

function Wishlist.Toggle(itemID)
    if type(itemID) ~= "number" then return false end
    local list = List(nil, true)
    if not list then return false end
    local wished = list[itemID] == nil
    list[itemID] = wished and (Safe.Call(time) or 0) or nil
    counts = nil
    ns.Signals.Emit("wish", itemID, wished)
    return wished
end

function Wishlist.All(char)
    local out, list = {}, List(char) or {}
    for itemID in pairs(list) do out[#out + 1] = itemID end
    table.sort(out, function(a, b)
        if list[a] ~= list[b] then return list[a] < list[b] end
        return a < b
    end)
    return out
end

function Wishlist.Chars()
    local out = {}
    for char, list in pairs(Store()) do
        if next(list) then out[#out + 1] = char end
    end
    table.sort(out)
    return out
end

local function Counts()
    if counts and countsAt == ns.Sources.generation then return counts end
    counts, countsAt = {}, ns.Sources.generation
    for itemID in pairs(List() or {}) do
        local seen = {}
        for _, s in ipairs(ns.Sources.Of(itemID) or {}) do
            local c = counts[s.dungeon.id] or { total = 0, bosses = {} }
            counts[s.dungeon.id] = c
            if not seen[s.dungeon] then
                seen[s.dungeon] = true
                c.total = c.total + 1
            end
            c.bosses[s.boss] = (c.bosses[s.boss] or 0) + 1
        end
    end
    return counts
end

function Wishlist.Count(dungeonID)
    local c = Counts()[dungeonID]
    return c and c.total or 0
end

function Wishlist.CountBoss(dungeonID, boss)
    local c = Counts()[dungeonID]
    return c and type(boss) == "table" and c.bosses[boss] or 0
end

function Wishlist.OnChange(fn) ns.Signals.On("wish", fn) end

function Wishlist.Owned(item)
    if item == nil then return false end
    local count = Safe.Call(C_Item and C_Item.GetItemCount, item, true)
    if Safe.IsNumber(count) and count > 0 then return true end
    return Safe.Bool(Safe.Call(C_Item and C_Item.IsEquippedItem, item)) == true
end
