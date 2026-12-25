--[[
  Service "quests": which quests reward an item, for other modules (the wardrobe's sources).
  Rewarding(itemID) -> { { id, name, level, faction = "alliance" | "horde" | nil, choice, done }, ... }
                       lowest level first; nil when no quest rewards it. done = already turned in.
  ForInstance(mapID) -> { { id, name, level, minLevel, state, why, progress, step, steps }, ... } | nil (none known):
                       the quests of an instance (its area or objectives inside it) this character may do (Eligibility:
                       no quest whose way is closed or whose requirement fails); a chain
                       of them (an earlier / next quest among them) is one entry, its step to do now (step / steps).
                       state "ready" (in the log, done: turn it in), "active" (in the log), "open" (can be taken),
                       "later" (why = "level" | "quest": an earlier quest is missing | "unclear": a requirement the
                       client cannot confirm, or progress unknown), "done" (turned in; a chain:
                       all of it); in that order, then by level. progress = the log's objective texts ("3/8 ...").
                       goal = what to do in short (open / later). A quest only an item from inside makes part of
                       (a turn-in, a craft) only while in the log, extra = true, after the others; one name once.
  Points() -> { { id, name, state, ui, x, y (0..1) }, ... }: this character's quests with a place - one it can take
             ("open") at its giver, one in the log ("active") at its first objective (else its turn-in), one done
             ("ready") at its turn-in
  Name(id) -> the quest's name in the suite's language | nil (unknown quest)
  Rewards(id) -> { { itemID, choice = one to pick of several }, ... } | nil (no item reward, unknown quest)
  ItemObjectives(itemID) -> read-only quest IDs collecting this item, or nil
  State(id) -> active | done | pending | unknown for this character
  Open(id)   the browser at that quest
  PinGiver(id) -> notice text: our map pin on the quest giver (or that it has no known place)
]]
local _, ns = ...
local DB = ns.Database
local index
local objectives

local function ItemObjectives(itemID)
    if not objectives then
        objectives = {}
        for id, q in pairs(ns.quests) do
            for _, item in ipairs(q.objectives and q.objectives.items or {}) do
                local key = item[1]
                if type(key) == "number" then
                    objectives[key] = objectives[key] or {}
                    table.insert(objectives[key], id)
                end
            end
        end
    end
    return objectives[itemID]
end

local function Index()
    if index then return index end
    index = {}
    for id, q in pairs(ns.quests) do
        local r = q.rewards
        for _, kind in ipairs({ "items", "choice" }) do
            for _, e in ipairs(r and r[kind] or {}) do
                if e.itemId then
                    index[e.itemId] = index[e.itemId] or {}
                    table.insert(index[e.itemId], { id = id, choice = kind == "choice" })
                end
            end
        end
    end
    return index
end

local function Rewards(id)
    local r = ns.quests[id] and ns.quests[id].rewards
    local out = {}
    for _, kind in ipairs({ "items", "choice" }) do
        for _, e in ipairs(r and r[kind] or {}) do
            if e.itemId then out[#out + 1] = { itemID = e.itemId, choice = kind == "choice" } end
        end
    end
    return #out > 0 and out or nil
end

local function Done(id)
    local api = C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted
    return ns.Read(api, id) == true
end

local function Rewarding(itemID)
    local list = Index()[itemID]
    if not list then return nil end
    local out = {}
    for _, e in ipairs(list) do
        local q = ns.quests[e.id]
        out[#out + 1] = { id = e.id, name = DB.Name(e.id), level = q.questLevel or q.requiredLevel or 0,
            faction = DB.Faction(e.id), choice = e.choice, done = Done(e.id) }
    end
    table.sort(out, function(a, b) return a.level < b.level end)
    return out
end

local function Faction()
    local side = ns.Read(UnitFactionGroup, "player")
    return type(side) == "string" and side:lower() or nil
end

local function Objectives(id)
    local api = C_QuestLog
    local list = api and ns.Read(api.GetQuestObjectives, id)
    local out = {}
    for _, o in ipairs(type(list) == "table" and list or {}) do
        if type(o) == "table" and type(o.text) == "string" and o.text ~= "" and not (issecretvalue and issecretvalue(o.text)) then
            out[#out + 1] = o.text
        end
    end
    return #out > 0 and out or nil
end

local ORDER = { ready = 1, active = 2, open = 3, later = 4, done = 5 }
local inInstance, source = {}, nil  -- area key -> quest IDs there, built once per quest data

local function QuestsIn(key)
    if source ~= ns.quests then inInstance, source = {}, ns.quests end
    local ids = inInstance[key]
    if ids then return ids end
    ids = {}
    for id in pairs(ns.quests) do
        if DB.GroupKey(id) == key or DB.InInstance(id, key) then ids[#ids + 1] = id end
    end
    inInstance[key] = ids
    return ids
end

-- what to do, in short: the first sentence of the objective text's last paragraph (its summary)
local GOAL_MAX = 140
local function Goal(id)
    local texts, q = ns.objectives[Sendit.Locale.Code()], ns.quests[id]
    local text = texts and texts[id] or (q and table.concat(q.objectivesText or {}, "\n")) or ""
    local last
    for part in (text:gsub("%$[Bb]", "\n")):gmatch("[^\n]+") do
        if part:find("%S") then last = part end
    end
    if not last then return nil end
    last = last:match("^%s*(.-)%s*$")
    local sentence = last:match("^(.-[%.!%?])%s") or last
    if #sentence > GOAL_MAX then  -- cut before the word the limit falls in (never inside a letter)
        sentence = (sentence:sub(1, GOAL_MAX):gsub("%s+%S*$", "")) .. " ..."
    end
    return sentence
end

local function Entry(id, q, level)
    local state, minLevel, why = ns.Progress.State(id), q.requiredLevel or 1, nil
    if state == "active" then
        local api = C_QuestLog
        state = api and ns.Read(api.IsComplete, id) == true and "ready" or "active"
    elseif state ~= "done" then  -- the journal's answer (Style.Show): only "next" can be taken
        local show = ns.Style.Show(id, DB.Prerequisites(id))
        if show == "done" then
            state = "done"
        else
            why = minLevel > level and "level" or show == "locked" and "quest" or show ~= "next" and "unclear" or nil
            state = why and "later" or "open"
        end
    end
    return { id = id, name = DB.Name(id), level = q.questLevel or minLevel, minLevel = minLevel, state = state,
        why = why, progress = (state == "active" or state == "ready") and Objectives(id) or nil }
end

-- the instance's quests joined into chains (an earlier / next quest among them), each chain in its order
local function Chains(ids)
    local inSet, prev = {}, {}
    for _, id in ipairs(ids) do inSet[id] = true end
    for _, id in ipairs(ids) do
        local q = ns.quests[id]
        local nxt = q.nextQuestInChain
        if nxt and inSet[nxt] and not prev[nxt] then prev[nxt] = id end
        for _, pre in ipairs(q.preQuestSingle or {}) do
            if inSet[pre] and not prev[id] and ns.quests[pre].nextQuestInChain ~= id then prev[id] = pre end
        end
    end
    local nextOf = {}
    for id, before in pairs(prev) do nextOf[before] = nextOf[before] or id end
    local chains, seen = {}, {}
    for _, id in ipairs(ids) do
        if not prev[id] and not seen[id] then
            local chain, cur = {}, id
            while cur and not seen[cur] do
                seen[cur] = true
                chain[#chain + 1] = cur
                cur = nextOf[cur]
            end
            chains[#chains + 1] = chain
        end
    end
    for _, id in ipairs(ids) do  -- a loop without a start
        if not seen[id] then
            seen[id] = true
            chains[#chains + 1] = { id }
        end
    end
    return chains
end

-- an instance's own areas: its own, and an outside area most of whose quests have their goals mostly in it (the
-- Sunken Temple's, Zul'Farrak's in Tanaris) - small and no instance itself: not a capital with many such quests,
-- not another raid
local ownAreas = {}
local OWN_SHARE = 0.3  -- the Sunken Temple area: 3 of its 9 quests; the Plaguelands: a few of over a hundred
local MAX_AREA = 40     -- quests: an area before a dungeon's door is small (a capital has over a hundred)
local function OwnAreas(key)
    if ownAreas[key] then return ownAreas[key] end
    local own, linked, total = { [key] = true }, {}, {}
    for id in pairs(ns.quests) do
        local area = DB.GroupKey(id)
        total[area] = (total[area] or 0) + 1
        local links = ns.questInstances and ns.questInstances[id]
        if links and links[1] == key then linked[area] = (linked[area] or 0) + 1 end
    end
    local instances = {}
    for _, a in pairs(ns.instanceAreas or {}) do instances["area:" .. a] = true end
    for area, n in pairs(linked) do  -- a small area before the door, itself no instance (not a capital, not another raid)
        if area:find("^area:") and not instances[area] and total[area] <= MAX_AREA and n / total[area] >= OWN_SHARE then
            own[area] = true
        end
    end
    ownAreas[key] = own
    return own
end

local function ForInstance(mapID)
    local area = ns.instanceAreas and ns.instanceAreas[mapID]
    if not area then return nil end
    local key, side = "area:" .. area, Faction()
    local own = OwnAreas(key)
    local level = ns.Read(UnitLevel, "player")
    level = type(level) == "number" and level or 0
    local ids = {}
    for _, id in ipairs(QuestsIn(key)) do
        local other = DB.Faction(id)
        if (not other or not side or other == side) and ns.Eligibility.Counts(id) then ids[#ids + 1] = id end
    end
    table.sort(ids)
    local out = {}
    for _, chain in ipairs(Chains(ids)) do
        local shown, step, here = nil, nil, false
        for _, id in ipairs(chain) do  -- the instance's own: given there, or in its own area outside (OwnAreas)
            here = here or own[DB.GroupKey(id)] == true
        end
        for k, id in ipairs(chain) do  -- the step to do now: the first not turned in, else the last
            shown, step = Entry(id, ns.quests[id], level), k
            if shown.state ~= "done" then break end
        end
        if #chain > 1 then shown.step, shown.steps = step, #chain end
        local inLog = shown.state == "active" or shown.state == "ready"
        -- one only an item from inside makes part of (a turn-in, a craft): only while it is in the log
        if here or inLog then
            shown.extra = not here or nil
            if not inLog and shown.state ~= "done" then shown.goal = Goal(shown.id) end
            out[#out + 1] = shown
        end
    end
    table.sort(out, function(a, b)
        if (a.extra or false) ~= (b.extra or false) then return not a.extra end
        if a.state ~= b.state then return ORDER[a.state] < ORDER[b.state] end
        if a.level ~= b.level then return a.level < b.level end
        return a.id < b.id
    end)
    local kept, names = {}, {}
    for _, e in ipairs(out) do  -- one quest given by several (same name, same task): once, its best state
        if not names[e.name] then
            names[e.name] = true
            kept[#kept + 1] = e
        end
    end
    return kept
end

local function Points()
    local side, level = Faction(), ns.Read(UnitLevel, "player")
    level = type(level) == "number" and level or 0
    local out = {}
    for id, p in pairs(ns.places or {}) do
        local q = ns.quests[id]
        local other = q and DB.Faction(id)
        if q and (not other or not side or other == side) and ns.Progress.State(id) ~= "done"
            and ns.Eligibility.Counts(id) then
            local e = Entry(id, q, level)
            local at = (e.state == "open" and p.g) or (e.state == "ready" and p.f) or (e.state == "active" and (p.t or p.f))
            if at then out[#out + 1] = { id = id, name = e.name, state = e.state, ui = at[1], x = at[2], y = at[3] } end
        end
    end
    return out
end

Sendit.Provide("quests", {
    ItemObjectives = ItemObjectives,
    State = function(id)
        if ns.disabled or not ns.quests[id] then return "unknown" end
        return ns.Progress.State(id)
    end,
    Rewarding = Rewarding,
    Rewards = Rewards,
    ForInstance = ForInstance,
    Name = function(id) return ns.quests[id] and DB.Name(id) or nil end,
    Points = Points,
    Open = function(id) ns.Window:OpenQuest(id) end,
    PinGiver = function(id) return ns.Track.Pin(id, "g") end,
})
