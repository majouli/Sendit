--[[
  Reals: which bosses still give Tarnished Undermine Reals today, per character. A boss gives them once a day
  (RealsBosses). Taken once the player got them: the loot window names the corpses a slot of Reals comes from
  (GetLootSourceInfo), the currency growing or the player's own loot line within PENDING s takes those bosses; got
  without such a loot window, they are the boss of the encounter won within WON s. The currency and the chat line
  both tell one gain: a second word within SAME s takes nothing. Taken holds until the daily reset (assumption: the
  daily quest reset; without the client's clock 24 h).
  SavedVariablesPerCharacter SenditMapsReals = { version = 1, taken = { [key] = server time it gives again },
    learned = { [key] = Reals the loot showed from a boss the table lacks } }
  Reals.Of(npc, enc) -> { count, taken = boolean, back = seconds until it gives again | nil } | nil (gives none)
  Reals.Line(npc, enc[, bare]) -> the tooltip line (bare: without the coin) | nil;  Reals.ICON;  Reals.OnChange(fn)
  Reals.Instance(id) -> Reals still to take today, all its bosses give (0, 0: none there)
  The Reals got inside count into the run of Kills (run.reals; the Journal's run keeps them).
]]
local _, ns = ...
local L = ns.L
local Reals = {}
ns.Reals = Reals

local CURRENCY = 3469
local ITEM = 226404
local PENDING = 120   -- seconds a loot window's Reals wait for the gain
local WON = 120       -- seconds after a won encounter a gain without a loot window is its
local SAME = 3        -- seconds within which the currency and the chat line tell one gain
local DAY = 86400
Reals.ICON = 133799

local Plain, Call = Sendit.Safe.Plain, Sendit.Safe.Call
local fns = {}
local won, pending, tookAt  -- the last won encounter { enc, at }; a loot window's Reals { keys, amount, at }
local have  -- the Reals the player holds, last read

local function Store()
    local s = SenditMapsReals
    if type(s) ~= "table" or s.version ~= 1 then
        s = { version = 1, taken = {}, learned = {} }
        SenditMapsReals = s
    end
    return s
end

local function Now() return Plain(Call(GetServerTime), "number") or time() end

local function UntilReset()
    local left = Plain(Call(C_DateAndTime and C_DateAndTime.GetSecondsUntilDailyReset), "number")
        or Plain(Call(GetQuestResetTime), "number")
    return left and left > 0 and left <= DAY and left or DAY
end

local function Changed()
    for _, fn in ipairs(fns) do
        local ok, err = pcall(fn)
        if not ok and geterrorhandler then geterrorhandler()(err) end
    end
end

function Reals.OnChange(fn) fns[#fns + 1] = fn end

local function Key(npc, enc)
    local k = (enc and enc > 0) and ("e" .. enc) or (npc and ("n" .. npc)) or nil
    return k and ns.RealsBosses.GROUP[k] or k
end

function Reals.Of(npc, enc)
    local k = Key(npc, enc)
    if not k then return nil end
    local s = Store()
    local count = ns.RealsBosses.COUNT[k] or s.learned[k]
    if not count then return nil end
    local left = (s.taken[k] or 0) - Now()
    return { count = count, taken = left > 0, back = left > 0 and left or nil }
end

function Reals.Instance(id)
    local svc, left, all = Sendit.Service("dungeons"), 0, 0
    local seen = {}
    for _, b in ipairs(id and ns.Spots.Of(id, "boss") or {}) do
        local info = svc and svc.Boss and svc.Boss(b.npc)
        local k = info and not info.rare and Key(b.npc, info.enc)
        if k and not seen[k] then
            seen[k] = true
            local r = Reals.Of(b.npc, info.enc)
            if r then
                all = all + r.count
                if not r.taken then left = left + r.count end
            end
        end
    end
    return left, all
end

local function Duration(seconds)
    local text = Plain(Call(SecondsToTime, seconds, true), "string")
    return text or ns.Fmt.Clock(seconds)
end

function Reals.Line(npc, enc, bare)
    local r = Reals.Of(npc, enc)
    if not r then return nil end
    local icon = bare and "" or ("|T%d:0|t "):format(Reals.ICON)
    if r.taken then return L.realsTaken:format(icon, Duration(r.back)) end
    return L.realsOpen:format(icon, r.count)
end

local function Take(k, amount)
    local s, now = Store(), Now()
    for key, at in pairs(s.taken) do if at <= now then s.taken[key] = nil end end
    local left = UntilReset()
    s.taken[k] = now + left
    if not ns.RealsBosses.COUNT[k] and amount and amount > 0 then s.learned[k] = amount end
    C_Timer.After(left + 1, Changed)
    Changed()
end

local function Inside()
    local kind = Plain(select(2, Call(GetInstanceInfo)), "string")
    return kind == "party" or kind == "raid"
end

local function IsReal(text)
    return text ~= nil and (text:find("currency:" .. CURRENCY .. ":", 1, true) ~= nil
        or text:find("item:" .. ITEM .. ":", 1, true) ~= nil)
end

-- the Reals a loot slot holds | nil
local function SlotReals(slot)
    local _, _, quantity, currency = Call(GetLootSlotInfo, slot)
    if not (Plain(currency, "number") == CURRENCY or IsReal(Plain(Call(GetLootSlotLink, slot), "string"))) then return nil end
    quantity = Plain(quantity, "number")
    return quantity and quantity > 0 and quantity or 1
end

-- the boss keys a loot slot's corpses belong to
local function SlotBosses(slot, keys)
    local svc = Sendit.Service("dungeons")
    local src = { Call(GetLootSourceInfo, slot) }
    for i = 1, #src, 2 do  -- guid, quantity, guid, quantity, ...
        local e = ns.KillEvidence.Parse(Plain(src[i], "string"))
        local info = e and svc and svc.Boss and svc.Boss(e.npc)
        if info and not info.rare then keys[#keys + 1] = Key(e.npc, info.enc) end
    end
end

-- pending.keys = { [key] = Reals of its slot | false (a slot of several corpses: its share unknown) }
local function Loot()
    if not Inside() then return end
    local keys, total = {}, 0
    for slot = 1, Plain(Call(GetNumLootItems), "number") or 0 do
        local n = SlotReals(slot)
        if n then
            local of = {}
            SlotBosses(slot, of)
            for _, k in ipairs(of) do keys[k] = #of == 1 and n or false end
            if #of > 0 then total = total + n end
        end
    end
    if total > 0 then pending = { keys = keys, total = total, at = GetTime() } end
end

local function Count(k) return ns.RealsBosses.COUNT[k] or Store().learned[k] end

local function Earned(amount)
    local _, run = ns.Kills.Current()
    if run and amount and amount > 0 then run.reals = (run.reals or 0) + amount end
end

-- the player got Reals just now
local function Got(amount)
    if not Inside() then return end
    local now = GetTime()
    if pending and now - pending.at <= PENDING then
        local keys = pending.keys
        Earned(pending.total)
        pending, won, tookAt = nil, nil, now
        for k, n in pairs(keys) do Take(k, n or nil) end
    elseif won and now - won.at <= WON and not (tookAt and now - tookAt < SAME) then
        local k = Key(nil, won.enc)
        local n = Count(k) or amount
        won, tookAt = nil, now
        Earned(n)
        Take(k, n)
    end
end

local function Held()
    local info = Call(C_CurrencyInfo and C_CurrencyInfo.GetCurrencyInfo, CURRENCY)
    return type(info) == "table" and Plain(info.quantity, "number") or nil
end

local function CurrencyChanged(currency, change)
    if Plain(currency, "number") ~= CURRENCY then return end
    local now = Held()
    change = Plain(change, "number") or (now and have and now - have)
    have = now or have
    if change and change > 0 then Got(change) end
end

-- the player's own loot lines ("You receive loot: ...", "You receive currency: ...") as patterns
local own
local function OwnLine(text)
    if not own then
        own = {}
        for _, key in ipairs({ "LOOT_ITEM_SELF", "LOOT_ITEM_SELF_MULTIPLE", "LOOT_ITEM_PUSHED_SELF",
            "LOOT_ITEM_PUSHED_SELF_MULTIPLE", "CURRENCY_GAINED", "CURRENCY_GAINED_MULTIPLE", "CURRENCY_GAINED_MULTIPLE_BONUS" }) do
            local f = Plain(_G[key], "string")
            if f and f ~= "" then
                local p = f:gsub("%%%d%$([sd])", "%%%1"):gsub("%%([sd])", "\001%1")
                p = p:gsub("[%^%$%(%)%.%[%]%*%+%-%?%%]", "%%%0"):gsub("\001s", "(.+)"):gsub("\001d", "(%%d+)")
                own[#own + 1] = "^" .. p
            end
        end
    end
    for _, p in ipairs(own) do if text:find(p) then return true end end
    return false
end

local function Chat(text)
    text = Plain(text, "string")
    if IsReal(text) and OwnLine(text) then Got(1) end
end

local frame = CreateFrame("Frame")
for _, event in ipairs({ "PLAYER_LOGIN", "LOOT_OPENED", "ENCOUNTER_END", "CURRENCY_DISPLAY_UPDATE", "CHAT_MSG_LOOT",
    "CHAT_MSG_CURRENCY" }) do
    pcall(frame.RegisterEvent, frame, event)
end
frame:SetScript("OnEvent", function(_, event, a, b, c, d, e)
    if event == "PLAYER_LOGIN" then have = Held()
    elseif event == "LOOT_OPENED" then Loot()
    elseif event == "ENCOUNTER_END" then
        local enc = Plain(a, "number")
        if enc and enc > 0 and (Plain(e, "number") == 1 or Plain(e, "boolean") == true) then won = { enc = enc, at = GetTime() } end
    elseif event == "CURRENCY_DISPLAY_UPDATE" then CurrencyChanged(a, c)
    else Chat(a) end
end)
