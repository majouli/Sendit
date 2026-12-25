--[[
  Row: one ranked auction in the upgrade scan window - icon, name in its quality colour, gain, required
  level, auctions, price and the two-click buy button (Sendit_Upgrade/Auction/Buy.lua). Modified clicks
  act like on any item (shift: link in chat, ctrl: try on) with the full link from the client.
  A bag item of the best set (c.owned) shows "in your bags" and an equip button (Auction/Best.lua).
  Row.Create(parent) / Row.Paint(row, candidate, width, pct) - pct: the gain shown instead of c.pct (the
  item's share of the best set; false: with the main hand); Row.HEIGHT; Row.Money(copper) -> coin text
  The confirm click buys only the offer the row painted, and only once the row has shown that variant for STEADY s
  (the list grows and re-sorts while it is rated: a click aimed at another row never buys).
]]
local _, ns = ...
local L, AL = ns.L, ns.AL
local T, W = Sendit.Theme, Sendit.Widgets
local Buy = ns.AuctionBuy
local Row = {}
ns.AuctionRow = Row

Row.HEIGHT = 50
local ICON, BUY_W, PRICE_W, STEADY = 34, 96, 110, 0.5

local COIN = "|TInterface\\MoneyFrame\\UI-%sIcon:0:0:2:0|t"
function Row.Money(copper)
    local g, s, c = math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100
    local parts = {}
    if g > 0 then parts[#parts + 1] = g .. COIN:format("Gold") end
    if s > 0 then parts[#parts + 1] = s .. COIN:format("Silver") end
    if c > 0 or #parts == 0 then parts[#parts + 1] = c .. COIN:format("Copper") end
    return table.concat(parts, " ")
end
local Money = Row.Money

local function QualityHex(q)
    local ok, _, _, _, hex = pcall(C_Item.GetItemQualityColor, q or 1)
    return ok and type(hex) == "string" and ("|c" .. hex) or ""
end

-- web links are bare item strings: the client gives the full link once it knows the item
local function FullLink(c)
    if c.link:find("|H", 1, true) then return c.link end
    local _, link = C_Item.GetItemInfo(c.link)
    return link
end

local function Gain(c, pct)
    local s = ("%+.1f"):format(pct or c.pct or 0):gsub("%.", L.decimal)
    return s .. " % " .. (c.unit and L[c.unit] or "")
end

local LABELS = { searching = "searching", ready = "confirm", buying = "searching", bought = "bought", gone = "gone",
    unknown = "unknown" }

function Row.Create(parent)
    local r = CreateFrame("Button", nil, parent)
    r:SetHeight(Row.HEIGHT)
    T.Fill(r, "panel", "BACKGROUND"):SetAllPoints()
    T.Fill(r, "hover", "HIGHLIGHT"):SetAllPoints()
    r.icon = r:CreateTexture(nil, "ARTWORK")
    r.icon:SetSize(ICON, ICON)
    r.icon:SetPoint("LEFT", 10, 0)
    r.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    r.name = T.Text(r, "body", "text")
    r.name:SetPoint("TOPLEFT", r.icon, "TOPRIGHT", 10, -1)
    r.meta = T.Text(r, "small", "textMuted")
    r.meta:SetPoint("BOTTOMLEFT", r.icon, "BOTTOMRIGHT", 10, 1)
    r.buy = W.Button(r, Sendit.Locale.Text(AL, "buy"), function(self)
        local c = self.c
        if not c then return end
        if c.owned then return ns.AuctionBest.Equip(c) end
        local state, auctionID, price = Buy.Of(c)
        if state == "ready" then
            if GetTime() - (self.since or 0) >= STEADY and auctionID == self.auctionID and price == self.price then
                Buy.Confirm(c, auctionID, price)
            end
        elseif not state or (state == "bought" and (c.count or 1) > 1) then
            Buy.Find(c)  -- bought: another auction of the variant (a second ring, a second trinket)
        end
    end, "primary")
    r.buy:SetPoint("RIGHT", -10, 0)
    r.price = T.Text(r, "label", "text")
    r.price:SetPoint("RIGHT", r.buy, "LEFT", -10, 0)
    r.price:SetJustifyH("RIGHT")
    r.price:SetWidth(PRICE_W)
    r:SetScript("OnEnter", function(self)
        if not self.c then return end
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetHyperlink(self.c.link)
        if not self.c.owned then GameTooltip:AddLine(AL.buyHint, 0.7, 0.7, 0.7, true) end
        GameTooltip:AddLine(AL.clickHint, 0.7, 0.7, 0.7, true)
        GameTooltip:Show()
    end)
    r:SetScript("OnClick", function(self)
        local link = self.c and FullLink(self.c)
        local handle = _G["HandleModifiedItemClick"]
        if link and handle and IsModifiedClick() then handle(link) end
    end)
    r:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return r
end

function Row.Paint(r, c, width, pct)
    if r.buy.key ~= c.key or r.buy.c ~= c then r.buy.since = GetTime() end
    r.c, r.buy.c, r.buy.key = c, c, c.key
    r:SetWidth(width)
    r.icon:SetTexture(c.icon or 134400)
    local textW = width - ICON - BUY_W - PRICE_W - 52
    r.name:SetWidth(textW)
    r.meta:SetWidth(textW)
    local name = c.name or c.link:match("|h%[(.-)%]|h") or "?"
    r.name:SetText(QualityHex(c.quality) .. name .. "|r")
    local parts = { pct == false and AL.paired or ("|cff40ff40" .. Gain(c, pct) .. "|r") }
    if c.gate then
        parts[#parts + 1] = AL.gate:format(c.gate)
    elseif c.reqLevel and c.reqLevel > 1 then
        parts[#parts + 1] = AL.req:format(c.reqLevel)
    end
    if (c.count or 1) > 1 then parts[#parts + 1] = AL.auctions:format(c.count) end
    if c.unrated then parts[#parts + 1] = AL.unrated end
    r.meta:SetText(table.concat(parts, ", "))
    r.buy:SetWidth(BUY_W)
    if c.owned then
        r.price:SetText(AL.inBags)
        r.buy:SetLabel(AL.equip)
        local can = not InCombatLockdown()
        r.buy:SetEnabled(can)
        r.buy:SetAlpha(can and 1 or 0.45)
        r:Show()
        return
    end
    local state, auctionID, price = Buy.Of(c)
    if r.buy.auctionID ~= auctionID or r.buy.price ~= price then r.buy.since = GetTime() end
    r.buy.auctionID, r.buy.price = auctionID, price
    r.price:SetText(Money(price or c.buyout))
    local another = state == "bought" and (c.count or 1) > 1  -- more auctions of it: buy another copy
    r.buy:SetLabel(AL[(not another and LABELS[state]) or "buy"])
    local can = Buy.AtHouse() and (state == nil or (state == "ready" and GetMoney() >= price)
        or another)
    r.buy:SetEnabled(can)
    r.buy:SetAlpha(can and 1 or 0.45)
    r:Show()
end
