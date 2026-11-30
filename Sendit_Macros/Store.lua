--[[
  Store: puts a built macro into the client's macro list and on the cursor. A macro with the same text
  is used again (never a second copy, never someone else's macro changed); a new one goes into the
  character's macros, else the account's. A macro Pickup created that leaves the cursor without landing
  on an action bar is deleted again (no orphans in the macro list).
  Store.Find(body) -> index | nil;  Store.Placed() -> { [macro index] = true } (on an action bar);
    Store.Pickup(macro) -> true | nil, "combat" | "full"
]]
local _, ns = ...
local Store = {}
ns.Store = Store

local SLOTS = 180  -- action slots of every bar page, the bonus bars and the extra bars

local function Limits()
    return _G["MAX_ACCOUNT_MACROS"] or 120, _G["MAX_CHARACTER_MACROS"] or 18
end

local function Trim(s) return (s or ""):gsub("%s+$", "") end

local function Body(index) return Trim(select(3, GetMacroInfo(index))) end

function Store.Find(body)
    local account, char = GetNumMacros()
    local maxAccount = Limits()
    local want = Trim(body)
    for i = 1, account or 0 do
        if Body(i) == want then return i end
    end
    for i = maxAccount + 1, maxAccount + (char or 0) do
        if Body(i) == want then return i end
    end
end

function Store.Placed()
    local set = {}
    for slot = 1, SLOTS do
        local ok, kind, id = pcall(GetActionInfo, slot)
        if ok and kind == "macro" and type(id) == "number" then set[id] = true end
    end
    return set
end

local function Create(m)
    local account, char = GetNumMacros()
    local maxAccount, maxChar = Limits()
    local perCharacter
    if (char or 0) < maxChar then
        perCharacter = true
    elseif (account or 0) >= maxAccount then
        return nil
    end
    local ok, index = pcall(CreateMacro, m.name, m.macroIcon, m.body, perCharacter)
    if ok and index then return index end
end

local fresh  -- { index, body } of the macro Pickup just created, while it is on the cursor

function Store.Pickup(m)
    if InCombatLockdown() then return nil, "combat" end
    local index = Store.Find(m.body)
    local created = not index
    index = index or Create(m)
    if not index then return nil, "full" end
    PickupMacro(index)
    fresh = created and { index = index, body = Trim(m.body) } or nil
    return true
end

-- the cursor is empty again: a fresh macro that did not land on a bar goes
local function Settle(f)
    if InCombatLockdown() or Store.Placed()[f.index] then return end
    if Body(f.index) == f.body then DeleteMacro(f.index) end
end

local events = CreateFrame("Frame")
events:RegisterEvent("CURSOR_CHANGED")
events:SetScript("OnEvent", function()
    if not fresh or GetCursorInfo() then return end
    local f = fresh
    fresh = nil
    C_Timer.After(0.2, function() Settle(f) end)
end)
