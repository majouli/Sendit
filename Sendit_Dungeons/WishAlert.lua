--[[
  WishAlert: tells when a wished item drops - seen in the open loot window ("dropped") or looted by you
  (CHAT_MSG_LOOT read with the client's own LOOT_ITEM_SELF patterns: "looted"). Secret texts are skipped.
  The same item alerts once per REPEAT seconds (one drop seen in the loot window and then looted: one toast).
  Shows ns.WishToast.
  WishAlert.Parse(message) -> itemID, link | nil;  WishAlert.Check(itemID, link, kind) -> alerted
]]
local _, ns = ...
local Safe = Sendit.Safe
local WishAlert = {}
ns.WishAlert = WishAlert

local REPEAT = 60
local LOOT_ITEM = 1 -- Enum.LootSlotType.Item
local last = {}
local patterns

local function Escape(text)
    return (text:gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0"))
end

-- "You receive loot: %sx%d." -> "^You receive loot: (.+)x(%d+)%.$" (also "%1$s" forms)
local function Pattern(fmt)
    if type(fmt) ~= "string" or fmt == "" then return nil end
    local out, pos = { "^" }, 1
    while true do
        local s, e, spec = fmt:find("%%%d?%$?([sd])", pos)
        if not s then break end
        out[#out + 1] = Escape(fmt:sub(pos, s - 1))
        out[#out + 1] = spec == "s" and "(.+)" or "(%d+)"
        pos = e + 1
    end
    out[#out + 1] = Escape(fmt:sub(pos)) .. "$"
    return table.concat(out)
end

local function Patterns()
    if not patterns then
        patterns = {}
        for _, name in ipairs({ "LOOT_ITEM_SELF_MULTIPLE", "LOOT_ITEM_SELF" }) do
            patterns[#patterns + 1] = Pattern(_G[name])
        end
    end
    return patterns
end

local function ItemOf(link)
    link = Safe.Plain(link, "string")
    local id = link and tonumber(link:match("|Hitem:(%d+)"))
    return id, id and link or nil
end

function WishAlert.Parse(message)
    message = Safe.Plain(message, "string")
    if not message then return nil end
    for _, p in ipairs(Patterns()) do
        local link = message:match(p)
        if link then return ItemOf(link) end
    end
    return nil
end

function WishAlert.Check(itemID, link, kind)
    if ns.disabled or not itemID or not ns.Wishlist.Has(itemID) then return false end
    local now = Safe.Call(GetTime) or 0
    if last[itemID] and now - last[itemID] < REPEAT then return false end
    last[itemID] = now
    if ns.WishToast then ns.WishToast.Show(itemID, link, kind) end
    return true
end

local function LootWindow()
    local count = Safe.Call(GetNumLootItems)
    if not Safe.IsNumber(count) then return end
    for slot = 1, count do
        if Safe.Call(GetLootSlotType, slot) == LOOT_ITEM then
            local itemID, link = ItemOf(Safe.Call(GetLootSlotLink, slot))
            WishAlert.Check(itemID, link, "dropped")
        end
    end
end

local events = CreateFrame("Frame")
events:RegisterEvent("LOOT_READY")
events:RegisterEvent("CHAT_MSG_LOOT")
events:SetScript("OnEvent", function(_, event, message)
    if event == "LOOT_READY" then return LootWindow() end
    local itemID, link = WishAlert.Parse(message)
    WishAlert.Check(itemID, link, "looted")
end)
