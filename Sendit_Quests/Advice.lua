--[[
  Advice: what this character should do next, for the overview - five lists of at most LIMIT entries over its
  possible quests that are not done, chains taken whole (quests linked by prerequisite / next / parent links):
    class   chains of its own class's quests (spells, pets, mounts, class items), nearest level first
    keys    attunements and keys (KEYS: the chain's goal quest per faction) up to KEY_AHEAD levels ahead
    gear    the boost's best upgrades (only while it runs: Sendit Upgrade rates the items; Advice.Gear() at render)
    chains  the richest chains it can do now: the most XP below the level cap, the most money at it
    reputation  the richest chains for factions it has reputation with and is not exalted at
  An entry: { id = the quest to open (its next step), goal = the end of its way (Plan), steps, level, value, faction }
  Chains rank by the data's XP / money figures (only to order them; no figure is shown) over the stretch doable now:
  from its next step on while the steps are not above the level, at most WORTH steps of it - a long chain does not
  win by length, steps above the level add nothing. Its next step needs a known giver; battleground and repeatable
  quests are no chain to recommend. One entry per goal.
  Only released content (Stats.Mine). Advice.Build(factions) -> lists (Tally runs it);  Advice.Keys(level)
]]
local _, ns = ...
local Advice = {}
ns.Advice = Advice
local Read = ns.Read
local LIMIT, KEY_AHEAD, CLASS_AHEAD, GREY = 5, 15, 10, 6
local WORTH = 5  -- steps of the doable stretch a chain's value counts
local BATTLEGROUNDS = { [2597] = true, [3277] = true, [3358] = true }  -- Alterac Valley, Warsong Gulch, Arathi Basin
local CLASS_BITS = 2  -- more classes allowed: a general quest with a class list, no class quest
local CAP = 60
local WORD = 4294967296
local EXALTED = 8
-- the goal quest of each attunement / key chain, per faction where they differ
local KEYS = {
    { instance = "area:1584", quests = { 3802 } },          -- Blackrock Depths: Shadowforge Key
    { instance = "area:2100", quests = { 7046 } },          -- Maraudon: Scepter of Celebras
    { instance = "area:2057", quests = { 5505, 5511 } },    -- Scholomance: Skeleton Key
    { instance = "area:1583", quests = { 4743 } },          -- Upper Blackrock Spire: Seal of Ascension
    { instance = "area:2717", quests = { 7848 } },          -- Molten Core: Attunement to the Core
    { instance = "area:2159", quests = { 6502, 6602 } },    -- Onyxia's Lair: Drakefire Amulet
    { instance = "area:2677", quests = { 7761 } },          -- Blackwing Lair: Blackhand's Command
    { instance = "area:3456", quests = { 9121, 9122, 9123 } },  -- Naxxramas: one per standing, any opens it
}
local function Level()
    local level = Read(UnitLevel, "player")
    return Sendit.Safe.IsNumber(level) and level or 1
end

local function Done(id) return ns.Progress.State(id) == "done" end

-- chains: union of every link among the quests given
local function Components(ids)
    local parent, member = {}, {}
    for _, id in ipairs(ids) do parent[id], member[id] = id, true end
    local function Find(x)
        while parent[x] ~= x do
            parent[x] = parent[parent[x]]
            x = parent[x]
        end
        return x
    end
    local function Union(a, b)
        if member[a] and member[b] then
            local ra, rb = Find(a), Find(b)
            if ra ~= rb then parent[ra] = rb end
        end
    end
    for _, id in ipairs(ids) do
        local q = ns.quests[id]
        for _, key in ipairs({ "preQuestSingle", "preQuestGroup", "childQuests" }) do
            for _, other in ipairs(q[key] or {}) do Union(id, other) end
        end
        if q.nextQuestInChain then Union(id, q.nextQuestInChain) end
        if q.parentQuest then Union(id, q.parentQuest) end
    end
    local groups = {}
    for _, id in ipairs(ids) do
        local root = Find(id)
        groups[root] = groups[root] or {}
        table.insert(groups[root], id)
    end
    return groups
end

-- a quest for a few classes (a class quest), this one among them
local function ClassQuest(q, class)
    local mask = type(q.requiredClasses) == "number" and q.requiredClasses % WORD or 0
    if mask == 0 or not class or math.floor(mask / 2 ^ (class - 1)) % 2 ~= 1 then return false end
    local bits = 0
    for bit = 0, 11 do bits = bits + math.floor(mask / 2 ^ bit) % 2 end
    return bits <= CLASS_BITS
end

-- a chain's step to take now (lowest level first), its goal (Plan: the end of that step's way) and what is still
-- open on the way there - steps, XP, money, reputation
local function Chain(members, level)
    local c = { steps = 0, xp = 0, money = 0, rep = {} }
    for _, id in ipairs(members) do
        if not Done(id) and ns.Style.Show(id, ns.Database.Prerequisites(id)) == "next" then
            local need = ns.quests[id].requiredLevel or 1
            if not c.id or need < c.level then c.id, c.level = id, need end
        end
    end
    if not c.id then return c end
    c.goal = ns.Plan.Goal(c.id)
    local stretch, open, above = 0, 0, false  -- the doable stretch: open steps from the next one on, none above the level
    for _, row in ipairs(ns.Plan.Path(c.goal)) do
        local q = ns.quests[row.id]
        if not Done(row.id) and not ns.Eligibility.Implied(row.id) then
            open = open + 1
            above = above or (q.requiredLevel or 1) > level
        end
        if not above and not Done(row.id) and not ns.Eligibility.Implied(row.id) then
            stretch = stretch + 1
            if stretch <= WORTH then
                local r = q.rewards or {}
                c.xp, c.money = c.xp + (r.xpAmount or 0), c.money + (r.money and r.money.bonus or 0)
                for _, rep in ipairs(r.reputation or {}) do
                    if rep.amount > 0 then c.rep[rep.factionId] = (c.rep[rep.factionId] or 0) + rep.amount end
                end
            end
        end
    end
    c.steps = stretch > 0 and stretch or open  -- a chain ahead of the level: all its open steps
    c.ready = c.level <= level
    return c
end

-- a chain worth recommending: its next step has a known giver, is no battleground or repeatable quest
local function Recommendable(id)
    local q, spot = ns.quests[id], ns.Track.Places(id).g
    return spot ~= nil and not q.repeatable and not BATTLEGROUNDS[q.areaId]
end

-- one entry per goal (two starts of one way are one recommendation): the first kept
local function OnePerGoal(list)
    local seen, out = {}, {}
    for _, e in ipairs(list) do
        if not seen[e.goal] then seen[e.goal], out[#out + 1] = true, e end
    end
    return out
end

local function Top(list, value)
    table.sort(list, function(a, b)
        local va, vb = value(a), value(b)
        if va ~= vb then return va > vb end
        return a.id < b.id
    end)
    for i = #list, LIMIT + 1, -1 do list[i] = nil end
    return list
end

local function Keys(level)
    local out = {}
    for _, key in ipairs(KEYS) do
        local done, goal = false, nil
        for _, id in ipairs(key.quests) do
            if Done(id) then done = true end
            if not goal and ns.quests[id] and ns.Track.Allowed(id) then goal = id end
        end
        local q = goal and ns.quests[goal]
        if not done and q and ns.Released.Group(key.instance) and (q.questLevel or CAP) <= level + KEY_AHEAD then
            out[#out + 1] = { goal = goal, instance = key.instance, level = q.requiredLevel or q.questLevel }
        end
    end
    return out
end

Advice.Keys = Keys  -- the access goals in reach: { { goal, instance, level } } (ZoneHints)

-- the boost's best upgrades: read at render (the boost runs and stops on its own)
function Advice.Gear()
    if not ns.Boost.Active() then return nil end
    local out = {}
    for _, id in ipairs(ns.Stats.Mine()) do
        local boost = not Done(id) and ns.Boost.Get(id)
        if boost then out[#out + 1] = { id = id, goal = id, boost = boost, value = boost.pct } end
    end
    return Top(out, function(e) return e.value end)
end

-- factions in progress: some standing earned (above the reaction's floor or past neutral), not exalted yet
local function Wanted(factions)
    local out = {}
    for _, f in ipairs(factions or {}) do
        local st = ns.Stats.Standing(f.id)
        if st and st.reaction < EXALTED and (st.reaction > 4 or st.value > st.min) then out[f.id] = f end
    end
    return out
end

function Advice.Build(factions)
    local level = Level()
    local _, _, class = Read(UnitClass, "player")
    local open, classOpen = {}, {}
    for _, id in ipairs(ns.Stats.Mine()) do
        if not Done(id) and ns.Stats.Possible(id) and ns.Eligibility.Counts(id) then
            open[#open + 1] = id
            if ClassQuest(ns.quests[id], class) then classOpen[#classOpen + 1] = id end
        end
    end
    local lists = { class = {}, chains = {}, reputation = {}, keys = Keys(level) }
    local wanted = Wanted(factions)
    local keyGoals = {}
    for _, key in ipairs(lists.keys) do keyGoals[key.goal] = key end
    -- class chains among the class quests only: a class step must not pull in the zone's whole story
    for _ = 1, #ns.Stats.Mine() - #open do ns.Tally.Step() end  -- progress: one step per quest of the pass
    for _, members in pairs(Components(classOpen)) do
        local c = Chain(members, level)
        if c.id and c.level <= level + CLASS_AHEAD then
            lists.class[#lists.class + 1] = { id = c.id, goal = c.goal, steps = c.steps, level = c.level }
        end
    end
    for _, members in pairs(Components(open)) do
        for _ = 1, #members do ns.Tally.Step() end
        local c = Chain(members, level)
        local key
        for _, id in ipairs(members) do key = key or keyGoals[id] end
        if key then  -- a key chain opens at its next step when one can be taken
            key.id, key.steps, key.level = c.id, c.steps, c.level or key.level
        end
        if c.id and not key and Recommendable(c.id) then
            local goal = ns.quests[c.goal]
            if c.ready and (goal.questLevel or level) > level - GREY then
                local value = level >= CAP and c.money or c.xp
                if value > 0 then
                    lists.chains[#lists.chains + 1] = { id = c.id, goal = c.goal, steps = c.steps, level = c.level,
                        value = value, money = level >= CAP }
                end
            end
            if c.ready then
                local best, amount = nil, 0
                for fid, rep in pairs(c.rep) do
                    if wanted[fid] and rep > amount then best, amount = fid, rep end
                end
                if best then
                    lists.reputation[#lists.reputation + 1] = { id = c.id, goal = c.goal, steps = c.steps,
                        level = c.level, value = amount, faction = wanted[best] }
                end
            end
        end
    end
    table.sort(lists.class, function(a, b)
        if a.level ~= b.level then return a.level < b.level end
        return a.id < b.id
    end)
    lists.class = OnePerGoal(lists.class)
    for i = #lists.class, LIMIT + 1, -1 do lists.class[i] = nil end
    lists.chains = OnePerGoal(lists.chains)
    lists.reputation = OnePerGoal(lists.reputation)
    Top(lists.chains, function(e) return e.value end)
    Top(lists.reputation, function(e) return e.value end)
    for _, key in ipairs(lists.keys) do
        key.locked = key.id == nil
        key.id, key.steps = key.id or key.goal, key.steps or 1
    end
    return lists
end
