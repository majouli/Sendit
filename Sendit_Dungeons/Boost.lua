--[[
  Boost: gear boost for dungeons, the Quests algorithm - every boss drop of the dungeons in range
  rated once by Sendit Upgrade (Sendit.ItemRatings -> Service "upgrade"; drops one cannot wear are skipped); an
  item counts at Min %
  for the whole character, a dungeon with its best item. Ahead = N levels above: such items are rated
  as if wearable and carry their level (gate). Runs only when started; changes mark it stale. Rated in this order:
  the dungeon on screen, the dungeons for your level, the rest (level order); a dungeon picked while it runs moves up.
  The rewards of each dungeon's quests (BoostQuests) are rated after its boss drops; Boost.Get counts drops only.
  Boost.Available() / Start([firstID]) / Stop() / Active() / Stale() / Prefer(id)
  Boost.Min() / SetMin(pct)      account: boostMin
  Boost.Ahead() / SetAhead(n)    account: boostAhead
  Boost.Slot(key) / SetSlot(key, on)   account: boostSlots (Sendit.GearSlots groups, a filter)
  Boost.Armor(sub) / SetArmor(sub, on) account: boostArmor (Sendit.GearSlots.ARMOR, a filter)
  Boost.Get(id) -> { pct, label, secondaryPct, secondaryLabel, itemID, boss, count, gate } | nil
  Boost.Item(itemID) -> the rating when it counts
  Boost.QuestGains(id) -> the dungeon's rated quest rewards (BoostQuests.lua)
  Boost.Progress() -> rated, total, running, missing;  Boost.Report() -> lines (/sd boost)
  Boost.Note(key, value)   a fact about the running scan into its RatingLog record (SenditLogDB.ratings)
  A rated batch, the end of a scan or a stale scan emits Signals "boost".
]]
local _, ns = ...
local Boost = {}
ns.Boost = Boost
local Ratings = Sendit.ItemRatings.New("dungeons")
ns.ItemRatings = Ratings
local active, stale, subscribed = false, false, false
local first  -- the dungeon on screen when it started: rated first
local candidates = {}
local memo = {}

local function Service() return Sendit.Service("upgrade") end
function Boost.Available() return Service() ~= nil end
function Boost.Active() return active end
function Boost.Stale() return stale end
function Boost.Invalidate()
    memo = {}
    if ns.Sets then ns.Sets.Invalidate() end
    if ns.Facts then ns.Facts.Bump() end
end

function Boost.Min()
    local v = ns.module.db and tonumber(ns.module.db.boostMin)
    return v or 1
end

function Boost.SetMin(pct)
    if ns.module.db then ns.module.db.boostMin = math.max(0, math.min(100, tonumber(pct) or 1)) end
    Boost.Invalidate()
end

function Boost.Ahead()
    local v = ns.module.db and tonumber(ns.module.db.boostAhead)
    return math.max(0, math.floor(v or 0))
end

function Boost.SetAhead(n)
    if ns.module.db then ns.module.db.boostAhead = math.max(0, math.floor(tonumber(n) or 0)) end
    if active then Boost.Start() end
end

local function Reach()
    local level = ns.Database.Level()
    return level and level + Boost.Ahead()
end

local function Changed()
    Boost.Invalidate()
    ns.Signals.Emit("boost")
end

local function Candidates()
    local reach, out = Reach(), {}
    for _, d in ipairs(ns.Database.All()) do
        if ns.Database.Enterable(d, reach) then
            local items = {}
            for _, boss in ipairs(d.bosses) do
                for _, drop in ipairs(ns.Database.Loot(boss)) do
                    if ns.Database.Wearable(drop[1]) then items[#items + 1] = { drop[1], boss } end
                end
            end
            if #items > 0 then out[d.id] = items end
        end
    end
    return out
end

-- the dungeon on screen first, then those for your level, then the rest - each in level order
local function Ordered()
    local level, ids, seen = ns.Database.Level(), {}, {}
    local function Add(id)
        for _, drop in ipairs(candidates[id] or {}) do
            if not seen[drop[1]] then seen[drop[1]] = true ids[#ids + 1] = drop[1] end
        end
        for _, item in ipairs(ns.BoostQuests.Ids(id)) do
            if not seen[item] then seen[item] = true ids[#ids + 1] = item end
        end
    end
    if first then Add(first) end
    for _, d in ipairs(ns.Database.All()) do
        if ns.Database.Fit(d, level) == "fits" then Add(d.id) end
    end
    for _, d in ipairs(ns.Database.All()) do Add(d.id) end
    return ids
end

function Boost.Start(firstID)
    if firstID ~= nil then first = firstID end
    local svc = Service()
    if not svc then return false end
    if not subscribed and svc.OnChange then
        subscribed = true
        svc.OnChange(function() if active then stale = true Changed() end end)
    end
    active, stale = true, false
    candidates = Candidates()
    ns.BoostQuests.Collect(Reach())
    Boost.Invalidate()
    Ratings.Start(Ordered(), Changed, Changed, { skip = ns.Missing.Is })  -- the server said it lacks them: never asked
    local ok, raw = pcall(UnitLevel, "player")
    Ratings.Note("level", ns.Database.Level())
    Ratings.Note("levelSecret", ok and Sendit.Safe.IsSecret(raw))
    Ratings.Note("ahead", Boost.Ahead())
    local dungeons = 0
    for _ in pairs(candidates) do dungeons = dungeons + 1 end
    Ratings.Note("dungeons", dungeons)
    return true
end

-- a dungeon picked while the boost rates: its items next
function Boost.Prefer(id)
    if not active then return end
    first = id
    local items = {}
    for _, drop in ipairs(candidates[id] or {}) do items[#items + 1] = drop[1] end
    for _, item in ipairs(ns.BoostQuests.Ids(id)) do items[#items + 1] = item end
    Ratings.Prefer(items)
end

function Boost.Stop()
    active, stale = false, false
    Ratings.Stop()
    Boost.Invalidate()
end

local function InRange(itemID)
    local r = Ratings.Get(itemID)
    if not r and Boost.Ahead() > 0 then
        local g, reach = Ratings.Gated(itemID), Reach()
        if g and reach and g.gate <= reach then r = g end
    end
    return r
end

function Boost.Slot(key) return Sendit.GearSlots.On(ns.module.db, key) end

function Boost.SetSlot(key, on)
    Sendit.GearSlots.Set(ns.module.db, key, on)
    Boost.Invalidate()
end

function Boost.Armor(sub) return Sendit.GearSlots.ArmorOn(ns.module.db, sub) end

function Boost.SetArmor(sub, on)
    Sendit.GearSlots.SetArmor(ns.module.db, sub, on)
    Boost.Invalidate()
end

local function Wanted(equipLoc, itemID) return Sendit.GearSlots.Wanted(ns.module.db, equipLoc, itemID) end

function Boost.Item(itemID)
    if not active then return nil end
    local r = InRange(itemID)
    if r and r.pct >= Boost.Min() and Wanted(r.equipLoc, itemID) then return r end
    return nil
end

local function Compute(id)
    local items = active and candidates[id]
    if not items then return false end
    local best, count, counted = nil, 0, {}
    for _, drop in ipairs(items) do
        local r = Boost.Item(drop[1])
        if r and not counted[drop[1]] then
            counted[drop[1]] = true
            count = count + 1
            if not best or r.pct > best.pct then
                best = { pct = r.pct, label = r.label, secondaryPct = r.secondaryPct,
                    secondaryLabel = r.secondaryLabel, itemID = drop[1], boss = drop[2], gate = r.gate }
            end
        end
    end
    if best then best.count = count end
    return best or false
end

function Boost.Get(id)
    local r = memo[id]
    if r == nil then
        r = Compute(id)
        memo[id] = r
    end
    return r or nil
end

function Boost.Progress() return Ratings.Progress() end
function Boost.Note(key, value) Ratings.Note(key, value) end

function Boost.Report()
    local out = {}
    local function Add(fmt, ...) out[#out + 1] = fmt:format(...) end
    if not active then
        Add("boost is not running - start it in the window (Gear boost)")
        return out
    end
    local svc, level = Service(), ns.Database.Level()
    local rated, total, running, missing = Ratings.Progress()
    local entered, shown, skipped = 0, 0, 0
    for _, d in ipairs(ns.Database.All()) do
        if candidates[d.id] then entered = entered + 1 if Boost.Get(d.id) then shown = shown + 1 end
        elseif not ns.Database.Enterable(d, Reach()) then skipped = skipped + 1 end
    end
    Add("level %s, range +%d, rated for %s, threshold %s %%, stale: %s", tostring(level or "?"), Boost.Ahead(),
        tostring(svc and svc.Spec and svc.Spec() or "?"), tostring(Boost.Min()), tostring(stale))
    Add("dungeons: %d in the data - %d in range with known loot, %d above the range, %d listed",
        #ns.Database.All(), entered, skipped, shown)
    Add("%d different items: %d answered, %d never sent by the server%s", total, rated, missing,
        running and " - still rating" or "")
    local why, counts = { worse = "weaker than what you wear", nogain = "changes nothing for your spec",
        noCompare = "not wearable here / no slot to compare", gate = "needs a higher level",
        unusable = "you cannot use it", missing = "never sent by the server", error = "rating failed" }, {}
    local over, under = 0, 0
    local seen = {}
    for _, list in pairs(candidates) do
        for _, drop in ipairs(list) do
            local id = drop[1]
            if not seen[id] then
                seen[id] = true
                local r = InRange(id)
                if r then
                    if r.pct >= Boost.Min() then over = over + 1 else under = under + 1 end
                else
                    local key = Ratings.Why(id) or "pending"
                    counts[key] = (counts[key] or 0) + 1
                end
            end
        end
    end
    Add("%d items at least %s %%, %d with a smaller gain", over, tostring(Boost.Min()), under)
    for key, n in pairs(counts) do Add("%d items: %s", n, why[key] or key) end
    return out
end
