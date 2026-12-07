--[[
  Best: the window's "Best set" view - the best whole set from the auction data and the bags
  (Optimize.Best) under a budget. Pool: every rated candidate the filters show (Rank.Shown) at its
  buyout and number of auctions, plus every wearable item in the bags (price 0). Worked out when asked
  for and kept until the candidates, the rating, the filters or the budget change; while the background
  rating runs at most every RERUN s.
  Best.Result() -> Optimize result with rows = { { slot, c, pct } } (pct false: counted in the main hand's
    row; c: the Rank candidate, or a bag
    item { link, icon, name, quality, owned, bag, slot, target (its slot in the set) }), or nil without a rated spec
  Best.Budget() -> copper | nil (no limit);  Best.SetBudget(gold | nil);  Best.BUDGETS (gold, nil first)
  Best.Dirty();  Best.Equip(c) -> puts a bag item on in its slot (out of combat)
]]
local _, ns = ...
local Rank = ns.AuctionRank
local Best = {}
ns.AuctionBest = Best

local RERUN = 5
Best.BUDGETS = { false, 10, 50, 250 }  -- false: no limit
local result, dirty, ranAt = nil, true, -math.huge

function Best.Dirty() dirty = true end

function Best.Budget()
    local gold = ns.db and ns.db.auctionBudget
    return type(gold) == "number" and gold * 10000 or nil
end

function Best.SetBudget(gold)
    if ns.db then ns.db.auctionBudget = gold or nil end
    dirty = true
end

local function BagItems(pool)
    local C = C_Container
    if not (C and C.GetContainerNumSlots and C.GetContainerItemLink) then return end
    for bag = 0, _G["NUM_BAG_SLOTS"] or 4 do
        for slot = 1, C.GetContainerNumSlots(bag) or 0 do
            local link = C.GetContainerItemLink(bag, slot)
            if type(link) == "string" then
                local _, _, _, equipLoc, icon = C_Item.GetItemInfoInstant(link)
                if ns.Compare.SLOTS[equipLoc or ""] then
                    local name, _, quality = C_Item.GetItemInfo(link)
                    local c = { link = link, icon = icon, name = name, quality = quality, owned = true,
                                bag = bag, slot = slot, count = 1 }
                    pool[#pool + 1] = { link = link, price = 0, c = c }
                end
            end
        end
    end
end

local function Pool()
    local pool, level = {}, UnitLevel("player") or 0
    for _, c in ipairs(Rank.All()) do
        if c.rated and c.name and (c.reqLevel or 0) <= level and Rank.Shown(c) then
            pool[#pool + 1] = { link = c.link, price = c.buyout, count = c.count, c = c }
        end
    end
    BagItems(pool)
    return pool
end

function Best.Result()
    local _, _, running = Rank.Progress()
    if dirty and not (running and GetTime() - ranAt < RERUN) then
        dirty, ranAt = false, GetTime()
        local ok, r = pcall(ns.Optimize.Best, Pool(), { budget = Best.Budget() })
        result = ok and r and r.status == "ok" and r or nil
        if result then
            result.rows = {}
            for _, ch in ipairs(result.changes or {}) do
                local c = ch.entry.c
                if c then
                    if ch.entry.unrated then c.unrated = true end
                    if c.owned then c.target = ch.slot end
                    result.rows[#result.rows + 1] = { slot = ch.slot, c = c, pct = ch.pct }
                end
            end
        end
    end
    return result
end

function Best.Equip(c)
    if not (c and c.owned and c.target) or InCombatLockdown() then return end
    if C_Item.EquipItemByName then C_Item.EquipItemByName(c.link, c.target) end
end

Rank.OnChange(Best.Dirty)
local events = CreateFrame("Frame")
events:RegisterEvent("BAG_UPDATE_DELAYED")
events:SetScript("OnEvent", Best.Dirty)
