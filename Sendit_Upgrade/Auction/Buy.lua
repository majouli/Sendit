--[[
  Buy: buying a ranked candidate in two clicks. Buy.Find(c) looks for the cheapest buyout auction of the
  same variant (Scan.Key) under the item's search keys in turn: its exact key (item level, suffix), then
  the keys the server lists for the item's name (a browse search: variants with bonus ids have keys the
  item id alone does not reach), then the bare id; results that come in pages are read further first.
  Buy.Confirm(c) buys it at that price (PlaceBid needs the click). Buy.Of(c) -> state, auctionID, price: the state
  belongs to the variant (c.key), never to a candidate object or a list row - a re-sort, a filter change or rebuilt
  candidates show each variant its own state; state nil | "searching" | "ready" (auctionID, price) | "buying" |
  "bought" | "gone" | "unknown" (the server never said). Buy.OnChange(fn).
  One bid at a time: Confirm refuses while a bid is out. Only AUCTION_HOUSE_PURCHASE_COMPLETED of that auction
  makes it "bought"; an AUCTION_HOUSE_SHOW_ERROR (it names no auction) only marks the bid, which ends after BID_WAIT
  s as "gone" (an error came) or "unknown" (no word at all, also when the auction house closed) - never buyable
  again without the server's word. A late completion still makes it "bought".
  Buy.Release() (the view closed) and closing the auction house drop the search and every found auction (late
  answers find nothing to settle). Buy.Reset(scanned) on new auction data: "bought" and "gone" may be bought or
  searched again (another auction of the variant), "unknown" only after a finished scan (scanned true); the auction
  house opening again resets "bought" and "gone" too. A bought variant with more auctions can be searched again.
  Buy.AtHouse() -> whether the auction house is open (buying and scanning need it).
]]
local _, ns = ...
local Scan = ns.AuctionScan
local Buy = {}
ns.AuctionBuy = Buy

local AH = C_AuctionHouse
local SETTLE, TIMEOUT, MORE, BID_WAIT = 0.3, 5, 4, 10  -- MORE: result pages read further per key
local Plain = Sendit.Safe.IsPlain
local listeners, pending, buying, offers = {}, nil, nil, {}  -- offers: variant key -> { state, auctionID, price }
local bids = {}  -- auctionID -> variant key of every bid sent (a completion after the wait still counts)
local boughtIDs = {}  -- auctions bought this session: never offered again (the client may still list them)
local atHouse = false

local function Changed() for _, fn in ipairs(listeners) do fn() end end
function Buy.OnChange(fn) listeners[#listeners + 1] = fn end
function Buy.AtHouse() return atHouse end

function Buy.Of(c)
    local o = c and c.key and offers[c.key]
    if o then return o.state, o.auctionID, o.price end
end

local function Set(key, state, auctionID, price)
    offers[key] = state and { state = state, auctionID = auctionID, price = price } or nil
end

local function Sorts()
    return { { sortOrder = Enum.AuctionHouseSortOrder and Enum.AuctionHouseSortOrder.Price or 0, reverseSort = false } }
end

local function AddKey(p, key)
    if type(key) ~= "table" then return end
    local id = tostring(key.itemID) .. ":" .. tostring(key.itemLevel) .. ":" .. tostring(key.itemSuffix)
    if p.seen[id] then return end
    p.seen[id] = true
    p.keys[#p.keys + 1] = key
end

local function Cheapest(p, key)
    local found
    for i = 1, AH.GetNumItemSearchResults(key) or 0 do
        local r = AH.GetItemSearchResultInfo(key, i)
        if r and Plain(r.buyoutAmount) and r.buyoutAmount > 0 and Plain(r.auctionID) and Plain(r.itemLink)
            and not boughtIDs[r.auctionID] and Scan.Key(r.itemLink) == p.variant and not (Plain(r.containsOwnerItem) and r.containsOwnerItem)
            and (not found or r.buyoutAmount < found.buyoutAmount) then
            found = r
        end
    end
    return found
end

local Next

local function Wait(p, step)
    p.answeredAt, p.sentAt, p.step = nil, GetTime(), step
    C_Timer.After(TIMEOUT, function()
        if pending == p and p.step == step and not p.answeredAt and p.sentAt + TIMEOUT <= GetTime() then
            p.answeredAt = GetTime() - SETTLE
            if step == "browse" then Buy.Browsed() else Buy.Settle() end
        end
    end)
end

local function Send(p)
    p.key, p.more = p.keys[p.try], 0
    AH.SendSearchQuery(p.key, Sorts(), true)
    Wait(p, "search")
end

local function Browse(p)
    p.browsed = true
    local name = C_Item.GetItemNameByID and C_Item.GetItemNameByID(p.itemID) or C_Item.GetItemInfo(p.itemID)
    if not AH.SendBrowseQuery or not Plain(name) or type(name) ~= "string" then return Next(p) end
    AH.SendBrowseQuery({ searchString = name, sorts = Sorts(), filters = {}, itemClassFilters = {} })
    Wait(p, "browse")
end

function Next(p)
    if p.try < #p.keys then
        p.try = p.try + 1
        return Send(p)
    end
    if not p.browsed then return Browse(p) end
    if not p.plain then
        p.plain = true
        AddKey(p, AH.MakeItemKey(p.itemID))
        return Next(p)
    end
    pending = nil
    Set(p.variant, "gone")
    Changed()
end

function Buy.Browsed()
    local p = pending
    if not p or p.step ~= "browse" then return end
    p.step = nil
    for _, r in ipairs(AH.GetBrowseResults and AH.GetBrowseResults() or {}) do
        local key = r.itemKey
        if type(key) == "table" and Plain(key.itemID) and key.itemID == p.itemID then AddKey(p, key) end
    end
    Next(p)
end

function Buy.Settle()
    local p = pending
    if not p or p.step ~= "search" or not p.answeredAt then return end
    local r = Cheapest(p, p.key)
    if r then
        pending = nil
        Set(p.variant, "ready", r.auctionID, r.buyoutAmount)
        return Changed()
    end
    if p.more < MORE and AH.HasFullItemSearchResults and not AH.HasFullItemSearchResults(p.key)
        and AH.RequestMoreItemSearchResults then
        p.more = p.more + 1
        AH.RequestMoreItemSearchResults(p.key)
        return Wait(p, "search")
    end
    Next(p)
end

function Buy.Find(c)
    if pending or not atHouse or not AH or not AH.SendSearchQuery or not c.key then return end
    local state = Buy.Of(c)
    if state == "buying" or state == "unknown" or (state == "bought" and (c.count or 1) < 2) then return end
    Set(c.key, "searching")
    pending = { variant = c.key, itemID = c.itemID, keys = {}, seen = {}, try = 0 }
    local _, suffix = Scan.Parts(c.key)
    local level = C_Item.GetDetailedItemLevelInfo and C_Item.GetDetailedItemLevelInfo(c.link)
    if (Plain(level) and level > 0) or suffix ~= 0 then
        AddKey(pending, AH.MakeItemKey(c.itemID, Plain(level) and level or 0, suffix))
    end
    Next(pending)
    Changed()
end

-- auctionID / price (optional): the offer the caller showed; another one is never bought
function Buy.Confirm(c, auctionID, price)
    if buying then return end
    local o = c and c.key and offers[c.key]
    if not o or o.state ~= "ready" or not atHouse or GetMoney() < o.price then return end
    if (auctionID and auctionID ~= o.auctionID) or (price and price ~= o.price) then return end
    local bid = { offer = o, auctionID = o.auctionID }
    o.state, buying, bids[o.auctionID] = "buying", bid, c.key
    AH.PlaceBid(o.auctionID, o.price)
    C_Timer.After(BID_WAIT, function()
        if buying ~= bid then return end
        buying = nil
        o.state = bid.error and "gone" or "unknown"
        Changed()
    end)
    Changed()
end

local function Completed(auctionID)
    local key = bids[auctionID]
    if not key then return end
    bids[auctionID], boughtIDs[auctionID] = nil, true
    if buying and buying.auctionID == auctionID then buying = nil end
    local o = offers[key]
    if o and o.auctionID == auctionID then o.state = "bought" else offers[key] = { state = "bought", auctionID = auctionID } end
    Changed()
end

function Buy.Reset(scanned)
    for key, o in pairs(offers) do
        if o.state == "bought" or o.state == "gone" or (scanned and o.state == "unknown") then offers[key] = nil end
    end
    Changed()
end

-- drops the search and every found auction; what is being bought, bought or gone stays
function Buy.Release()
    pending = nil
    for key, o in pairs(offers) do
        if o.state == "searching" or o.state == "ready" then offers[key] = nil end
    end
    Changed()
end

local events = CreateFrame("Frame")
for _, e in ipairs({ "ITEM_SEARCH_RESULTS_UPDATED", "ITEM_SEARCH_RESULTS_ADDED", "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED",
                     "AUCTION_HOUSE_PURCHASE_COMPLETED", "AUCTION_HOUSE_SHOW_ERROR", "AUCTION_HOUSE_CLOSED",
                     "AUCTION_HOUSE_SHOW" }) do
    pcall(events.RegisterEvent, events, e)
end
events:SetScript("OnEvent", function(_, event, arg)
    if event == "ITEM_SEARCH_RESULTS_UPDATED" or event == "ITEM_SEARCH_RESULTS_ADDED" then
        local p = pending
        if p and p.step == "search" and type(arg) == "table" and Plain(arg.itemID) and arg.itemID == p.itemID then
            p.answeredAt = GetTime()
            C_Timer.After(SETTLE, Buy.Settle)
        end
    elseif event == "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED" then
        local p = pending
        if p and p.step == "browse" and not p.answeredAt then
            p.answeredAt = GetTime()
            C_Timer.After(SETTLE, Buy.Browsed)
        end
    elseif event == "AUCTION_HOUSE_PURCHASE_COMPLETED" then
        if Plain(arg) then Completed(arg) end
    elseif event == "AUCTION_HOUSE_SHOW_ERROR" then
        if buying then buying.error = true end
    elseif event == "AUCTION_HOUSE_SHOW" then
        atHouse = true
        Buy.Reset(false)
    else
        atHouse = false
        Buy.Release()
    end
end)
