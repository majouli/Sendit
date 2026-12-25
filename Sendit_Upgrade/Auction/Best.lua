--[[
  Best: the window's "Best set" view - the best whole set from the auction data and the bags
  (Optimize.Best) under a budget. Pool: every rated candidate the filters show (Rank.Shown) at its
  buyout and number of auctions, plus every wearable item in the bags (price 0). Worked out when asked
  for and kept until the candidates, the rating, the filters or the budget change; while the view's rating
  runs at most every RERUN s and only after more was rated. The work goes STEP_MS ms a step (a coroutine: a wider
  filter brings thousands of items nobody read yet): the pool's items read into the rating pass's own table
  (Rank.Reads, freed with it), then Optimize.Best; the result before stays shown until Best.OnChange(fn) tells
  the new one; an error in that work goes to the error log.
  Best.Result() -> Optimize result with rows = { { slot, c, pct } } (pct false: counted in the main hand's
    row; c: the Rank candidate, or a bag
    item { link, icon, name, quality, owned, bag, slot, target (its slot in the set) }), or nil without a rated spec
  Best.Budget() -> copper | nil (no limit);  Best.SetBudget(gold | nil);  Best.BUDGETS (gold, nil first)
  Best.Dirty();  Best.Release() (the view closed: the result goes);  Best.Equip(c) -> puts a bag item on in its
  slot (out of combat)
]]
local _, ns = ...
local Rank = ns.AuctionRank
local Best = {}
ns.AuctionBest = Best

local RERUN, STEP_MS, STEP = 5, 6, 0.03
Best.BUDGETS = { false, 10, 50, 250 }  -- false: no limit
local result, dirty, ranAt, ranSettled = nil, true, -math.huge, -1
local working  -- { co }: the set being worked out
local listeners = {}
local function Clock() return debugprofilestop and debugprofilestop() or 0 end

function Best.OnChange(fn) listeners[#listeners + 1] = fn end
function Best.Dirty() dirty = true end

function Best.Release() result, dirty, ranAt, ranSettled, working = nil, true, -math.huge, -1, nil end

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

local function Pool(pause)
    local pool, level = {}, UnitLevel("player") or 0
    for _, c in ipairs(Rank.All()) do
        if c.rated and c.name and (c.reqLevel or 0) <= level and Rank.Shown(c) then
            pool[#pool + 1] = { link = c.link, price = c.buyout, count = c.count, c = c }
        end
        pause()
    end
    BagItems(pool)
    return pool
end

local function Rows(r)
    result = r and r.status == "ok" and r or nil
    if not result then return end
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

-- one step of the work: the pool's items read, then the set worked out, until STEP_MS is spent (a coroutine
-- yields between items; no pcall inside it); true when it is done
local stepStart = 0
local function Pause() if Clock() - stepStart >= STEP_MS then coroutine.yield() end end

local function Step(job)
    if job ~= working then return false end
    stepStart = Clock()
    local before = ns.Stats.Scope(Rank.Reads())
    local ok, r = coroutine.resume(job.co)
    ns.Stats.Scope(before)
    if ok and coroutine.status(job.co) ~= "dead" then
        C_Timer.After(STEP, function()
            if Step(job) then for _, fn in ipairs(listeners) do fn() end end
        end)
        return false
    end
    working = nil
    if ok then
        Rows(r)
    elseif geterrorhandler then  -- to the error log; the set before stays
        local fn = _G["debugstack"]
        local got, stack = pcall(fn or error, job.co)
        geterrorhandler()(tostring(r) .. (got and type(stack) == "string" and ("\n" .. stack) or ""))
    end
    return true
end

function Best.Result()
    local settled, _, running = Rank.Progress()
    if dirty and not (running and (GetTime() - ranAt < RERUN or settled == ranSettled)) then
        dirty, ranAt, ranSettled = false, GetTime(), settled
        local budget = Best.Budget()
        working = { co = coroutine.create(function()
            local pool = Pool(Pause)
            for _, e in ipairs(pool) do
                ns.Stats.Read(e.link)
                Pause()
            end
            return ns.Optimize.Best(pool, { budget = budget, pause = Pause })
        end) }
        Step(working)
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
