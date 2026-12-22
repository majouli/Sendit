--[[
  Ledger: this character's turn-ins with what the game paid (QUEST_TURNED_IN: XP, money), the level and
  the time and the reward item picked (a secure post-hook on GetQuestReward: the picked choice's item) - the
  overview's measured part. Only plain numbers are kept. Listeners (Ledger.OnTurnIn) get each new entry.
  SenditQuestsLedger (per character) = { version = 1, since = time,
    quests = { [id] = { xp, money, level, at, choice = itemID | nil (the last turn-in),
                        times, xpAll, moneyAll (every turn-in counted since times was kept: a repeatable's sum),
                        before = true (turned in before counting began: times and sums leave those out) } } }
  Ledger.Get(id) -> entry | nil;  Ledger.Since() -> time | nil;  Ledger.Recent(n) -> { { id, xp, money, level, at } }
  Ledger.OnTurnIn(fn(id, entry))
]]
local _, ns = ...
local Ledger = {}
ns.Ledger = Ledger
local VERSION = 1

local function Store()
    local db = SenditQuestsLedger
    if type(db) ~= "table" or db.version ~= VERSION then
        db = { version = VERSION, quests = {} }
        SenditQuestsLedger = db
    end
    return db
end

local function Number(v)
    return Sendit.Safe.IsPlain(v) and type(v) == "number" and v or nil
end

local listeners, picked = {}, {}

function Ledger.OnTurnIn(fn) listeners[#listeners + 1] = fn end

function Ledger.Record(id, xp, money)
    id = Number(id)
    if not id then return end
    local db = Store()
    db.since = db.since or time()
    local entry = { xp = Number(xp) or 0, money = Number(money) or 0,
        level = Number(Sendit.Safe.Call(UnitLevel, "player")), at = time(), choice = picked[id] }
    picked[id] = nil
    local old = db.quests[id]
    entry.times = (old and old.times or 0) + 1
    entry.xpAll = (old and old.xpAll or 0) + entry.xp
    entry.moneyAll = (old and old.moneyAll or 0) + entry.money
    entry.before = old and (old.before or old.times == nil) or nil
    db.quests[id] = entry
    for _, fn in ipairs(listeners) do fn(id, entry) end
end

-- the reward picked at turn-in: the quest frame's choice, read before the server answers
function Ledger.Picked(choice)
    local id = Number(Sendit.Safe.Call(GetQuestID))
    if not id or not Number(choice) or choice < 1 then return end
    local link = Sendit.Safe.Call(GetQuestItemLink, "choice", choice)
    local item = Sendit.Safe.IsPlain(link) and type(link) == "string" and tonumber(link:match("item:(%d+)"))
    picked[id] = item or nil
end

function Ledger.Get(id) return Store().quests[id] end

function Ledger.Since() return Store().since end

function Ledger.Recent(n)
    local out = {}
    for id, e in pairs(Store().quests) do
        out[#out + 1] = { id = id, xp = e.xp, money = e.money, level = e.level, at = e.at or 0, choice = e.choice }
    end
    table.sort(out, function(a, b)
        if a.at ~= b.at then return a.at > b.at end
        return a.id < b.id
    end)
    for i = #out, (n or #out) + 1, -1 do out[i] = nil end
    return out
end

if type(GetQuestReward) == "function" then hooksecurefunc("GetQuestReward", Ledger.Picked) end

local events = CreateFrame("Frame")
events:RegisterEvent("QUEST_TURNED_IN")
events:SetScript("OnEvent", function(_, _, id, xp, money) Ledger.Record(id, xp, money) end)
