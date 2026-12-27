--[[
  Eligibility: whether this character may still take a quest it has neither done nor in its log - one answer
  for every view (Style.Show, Advice, Guide, chains).
  E.Implied(id) -> bool: a named prerequisite (preQuest lists) of its next step, which is done, in the log or
    implied itself (a turned-in goal closes the whole way behind it) - the client lacks its flag, the game had it
    done.
  E.Gone(id) -> reason | nil: the way past it is closed for good -
    "next" its next step (nextQuestInChain) is done or in the log; "breadcrumb" the quest it leads to is;
    "exclusive" an alternative is; "parent" the quest it helps (parentQuest) is done; "maxLevel" above its level.
  E.Blocked(id) -> reason | nil: a requirement known to fail now - "race" / "class", "parent" (helps a quest not
    in the log), "skill" (profession rank below, or not learned), "rep" (standing below / above the bound),
    "spell" (known / not known), "item" (begun by an item - startItem - not in the bags or bank).
  E.Unclear(id) -> reason | nil: a requirement the client cannot confirm here - "skill" / "rep" / "spell" / "item" when
    the client does not answer (a collapsed skill list hides a profession: unclear, not missing).
  E.SkillRank(skill) -> rank (0 = not learned) | nil: the client's skill list, by the skill's client names
    (Data/Skills.lua).
  Never guesses in the player's favour: an unread requirement is unclear, not met.
]]
local _, ns = ...
local E = {}
ns.Eligibility = E
local Read = ns.Read

local function State(id) return ns.Progress.State(id) end
local function Taken(id)
    local s = State(id)
    return s == "done" or s == "active"
end

local function Level()
    local level = Read(UnitLevel, "player")
    return Sendit.Safe.IsNumber(level) and level or nil
end

local function Named(list, id)
    for _, v in ipairs(list or {}) do if v == id then return true end end
    return false
end

local DEPTH = 64  -- steps followed forward at most (a cycle in the links ends there)
function E.Implied(id)
    local current = id
    if Taken(current) then return false end
    for _ = 1, DEPTH do
        local q = ns.quests[current]
        local after = q and q.nextQuestInChain
        local nq = after and ns.quests[after]
        if not (nq and (Named(nq.preQuestSingle, current) or Named(nq.preQuestGroup, current))) then return false end
        if Taken(after) then return true end
        current = after
    end
    return false
end

function E.Gone(id)
    local q = ns.quests[id]
    if not q or Taken(id) or E.Implied(id) then return nil end
    if q.nextQuestInChain and Taken(q.nextQuestInChain) then return "next" end
    if q.breadcrumbFor and Taken(q.breadcrumbFor) then return "breadcrumb" end
    for _, other in ipairs(q.exclusiveTo or {}) do
        if Taken(other) then return "exclusive" end
    end
    if q.parentQuest and State(q.parentQuest) == "done" then return "parent" end
    local level = Level()
    if q.requiredMaxLevel and level and level > q.requiredMaxLevel then return "maxLevel" end
    return nil
end

local legacySpell = "IsPlayerSpell"
local function KnowsSpell(spell)
    local fn = (C_SpellBook and C_SpellBook.IsSpellKnown) or _G[legacySpell]
    if not fn then return nil end
    local known = Read(fn, spell)
    if type(known) ~= "boolean" then return nil end
    return known
end

local legacySkills, legacySkill = "GetNumSkillLines", "GetSkillLineInfo"
function E.SkillRank(skill)
    local names, info = ns.skillNames and ns.skillNames[skill], _G[legacySkill]
    local count = Read(_G[legacySkills])
    if not names or not info or type(count) ~= "number" then return nil end
    local want, hidden = {}, false
    for _, name in pairs(names) do want[name] = true end
    for i = 1, count do
        local name, header, expanded, rank = Read(info, i)
        if header and expanded == false then hidden = true end
        if type(name) == "string" and not header and want[name] then
            return type(rank) == "number" and rank or nil
        end
    end
    return not hidden and 0 or nil
end

local function Skill(q)
    local rank = q.requiredSkill and E.SkillRank(q.requiredSkill[1])
    if rank == nil then return nil end
    return rank >= q.requiredSkill[2]
end

-- the client's standing with the pair's faction; nil when it does not answer
local function Standing(pair)
    local st = ns.Stats.Standing(pair[1])
    return st and st.value or nil
end

-- the start item in the bags or bank: true / false, nil when the client does not answer
local function Owns(item)
    local api = C_Item and C_Item.GetItemCount
    local n = api and Read(api, item, true)
    if type(n) ~= "number" then return nil end
    return n > 0
end

function E.Blocked(id)
    local q = ns.quests[id]
    if not q or Taken(id) or E.Implied(id) then return nil end
    if not ns.Track.Allowed(id) then return "race" end
    if q.parentQuest and State(q.parentQuest) ~= "active" then return "parent" end
    local min, max = q.requiredMinRep and Standing(q.requiredMinRep), q.requiredMaxRep and Standing(q.requiredMaxRep)
    if q.requiredSkill and Skill(q) == false then return "skill" end
    if (min and min < q.requiredMinRep[2]) or (max and max >= q.requiredMaxRep[2]) then return "rep" end
    if q.requiredSpell then
        local known = KnowsSpell(math.abs(q.requiredSpell))
        if known ~= nil and known ~= (q.requiredSpell > 0) then return "spell" end
    end
    if q.startItem and Owns(q.startItem) == false then return "item" end
    return nil
end

function E.Unclear(id)
    local q = ns.quests[id]
    if not q or Taken(id) or E.Implied(id) then return nil end
    if q.requiredSkill and Skill(q) == nil then return "skill" end
    if (q.requiredMinRep and not Standing(q.requiredMinRep)) or (q.requiredMaxRep and not Standing(q.requiredMaxRep)) then
        return "rep"
    end
    if q.requiredSpell and KnowsSpell(math.abs(q.requiredSpell)) == nil then return "spell" end
    if q.startItem and Owns(q.startItem) == nil then return "item" end
    return nil
end

-- a quest that counts for this character: not gone, not blocked (done and active ones always count)
function E.Counts(id) return not E.Gone(id) and not E.Blocked(id) end
