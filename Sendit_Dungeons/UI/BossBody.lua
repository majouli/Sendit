--[[
  BossBody: the left column of a boss page - its tactic card first (TacticsPart: the role tabs in its head), its
  abilities as folding headers and its story (BossGuide.Lore); the tactic and the abilities fold by their captions (Fold). The
  abilities are the guide's parts with their role tags (BossGuide.ForRole, client data; a boss fought with another:
  that one's guide) where one exists, else the boss's spells with their hints (BossFacts.Hints); built once per boss
  and role while the window lives. A header folds its text and the parts under it; top-level headers start open, the
  state is kept per boss and role for the session. The role (all, tank, healer, damage) starts at the player's role
  (Role.Get); it hides the parts meant only for the others and picks the tactic's lines. A boss with a tactic picks it
  by the card's tabs, one with only a guide by a role switch above its abilities.
  BossBody.Create(parent, onChange) -> b   onChange(): a fold, the role or a shown ability's late description changed
    (the page lays out again)
  b:Set(d, boss, width) -> height;  b:Release() (window closed: texts and the built abilities go)
  BossBody.Tags(flags) -> "Tanks, Interruptible" | nil   a guide part's icon flags as words
  BossBody.Abilities(id, boss, role) -> list (cached; list.guide: from a guide);  BossBody.Visible(list, key) ->
    { { a, index, open }, ... };  BossBody.Toggle(key, index, open);  BossBody.Key(id, boss, role) -> the cache and
    fold key (by the boss's place in its dungeon: bosses without an npc share none)
  BossBody.Prefetch(d) asks the client for every boss's spells of a dungeon;  BossBody.Waiting(b) -> a shown row waits
  for its spell's data
  BossBody.Role() -> "all" | "tank" | "healer" | "damage";  BossBody.SetRole(role | nil) (nil: the player's role again)
]]
local _, ns = ...
local T, S, W = Sendit.Theme, ns.Style, Sendit.Widgets
local L = ns.L
local Body = {}
ns.BossBody = Body

local FLAGS = { { 1, "roleTank" }, { 4, "roleHealer" }, { 2, "roleDamage" }, { 16, "roleDeadly" }, { 32, "roleImportant" },
    { 64, "hintInterrupt" }, { 128, "hintMagic" }, { 256, "hintCurse" }, { 512, "hintPoison" }, { 1024, "hintDisease" },
    { 2048, "hintEnrage" } }
local ROLE_TEXT = { all = "roleAll", tank = "roleTankShort", healer = "roleHealerShort", damage = "roleDamageShort" }
local cache, folds = {}, {}

function Body.Tags(flags)
    local out = {}
    for _, f in ipairs(FLAGS) do
        if flags and flags % (2 * f[1]) >= f[1] then out[#out + 1] = L[f[2]] end
    end
    return #out > 0 and table.concat(out, ", ") or nil
end

function Body.Role() return ns.State.Get("role") ~= "all" and ns.Role.Get() or "all" end

function Body.SetRole(r)  -- State role: "all", a role, nil (the player's role)
    if r == "all" then ns.State.Set("role", "all") else ns.Role.Set(r) end
end

function Body.Key(id, boss, role)
    local d = ns.Database.Get(id)
    for i, b in ipairs(d and d.bosses or {}) do
        if b == boss then return id .. ":" .. i .. ":" .. role end
    end
    return id .. ":n" .. tostring(boss.npc) .. ":" .. role
end

-- the abilities to show: the guide's parts for the role, else the boss's spells with their hints
function Body.Abilities(id, boss, role)
    local key = Body.Key(id, boss, role)
    if cache[key] then return cache[key] end
    local out = {}
    local npc = boss.npc
    local rows = ns.BossGuide.ForRole(id, boss, role ~= "all" and role or nil)
    if rows then
        for _, r in ipairs(rows) do
            if r.fit ~= "other" then
                out[#out + 1] = { spell = r.spell, title = r.title, tags = Body.Tags(r.flags),
                    text = r.text ~= "" and r.text or nil, depth = r.depth }
            end
        end
        out.guide = true
    else
        local info = ns.BossFacts.Info(npc)
        for _, spell in ipairs(info and info.spells or {}) do
            local hints = ns.BossFacts.Hints(spell)
            out[#out + 1] = { spell = spell, tags = hints and table.concat(hints, ", ") or nil, depth = 0 }
        end
    end
    cache[key] = out
    return out
end

local function Open(key, index, a)
    local kept = folds[key] and folds[key][index]
    if kept ~= nil then return kept end
    return (a.depth or 0) == 0
end

function Body.Toggle(key, index, open)
    folds[key] = folds[key] or {}
    folds[key][index] = open
end

-- asks the client ahead for the spells of every boss of a dungeon (its pages then lay out once)
function Body.Prefetch(d)
    local ids, role = {}, Body.Role()
    for _, boss in ipairs(d.bosses) do
        for _, a in ipairs(Body.Abilities(d.id, boss, role)) do
            if a.spell and a.spell ~= 0 then ids[#ids + 1] = a.spell end
        end
    end
    ns.AbilityRow.Prefetch(ids)
end

-- whether a shown row still waits for its spell's data
function Body.Waiting(b)
    for _, r in ipairs(b.rows) do
        if r:IsShown() and ns.AbilityRow.Waiting(r.spell) then return true end
    end
    return false
end

-- the rows in view: a row under a folded header is hidden
function Body.Visible(list, key)
    local out, closedAt = {}, nil
    for i, a in ipairs(list) do
        local depth = a.depth or 0
        if not (closedAt and depth > closedAt) then
            closedAt = nil
            local after = list[i + 1]
            a.folds = after ~= nil and (after.depth or 0) > depth
            local open = Open(key, i, a)
            out[#out + 1] = { a = a, index = i, open = open }
            if not open then closedAt = depth end
        end
    end
    return out
end

-- a section's caption: shown with its fold button, laid out by put
local function Caption(caption, text, put)
    caption:SetText(text)
    caption:Show()
    caption.fold:Show()
    caption.fold:Paint()
    put(caption, 14, 6)
end

local function Set(b, d, boss, width)
    local y = 0
    local function Put(part, h, gap)
        part:ClearAllPoints()
        part:SetPoint("TOPLEFT", 0, -y)
        y = y + h + (gap or 8)
    end
    local npc, role = boss.npc, Body.Role()
    local id = d and d.id or 0
    local list = Body.Abilities(id, boss, role)
    local card = b.tactics:Set(boss, width, d and d.id)
    if card > 0 then Put(b.tactics, card, 16) end
    local switch = list.guide == true and card == 0
    b.roles:SetShown(switch)
    if switch then
        b.roles:Refresh()
        Put(b.roles, b.roles:GetHeight(), 10)
    end
    b.caption:Hide()
    b.caption.fold:Hide()
    local open = ns.Fold.Open("abilities")
    if #list > 0 or list.guide then Caption(b.caption, L.abilities, Put) end
    local key = Body.Key(id, boss, role)
    local used = 0
    for _, v in ipairs(open and Body.Visible(list, key) or {}) do
        local r = b.rows[used + 1] or ns.AbilityRow.Create(b, function(row)
            Body.Toggle(row.key, row.index, not row.open)
            b.onChange()
        end)
        b.rows[used + 1] = r
        local h = r:Set(v.a, width, v.open)
        if h then
            used = used + 1
            r.key, r.index = key, v.index
            Put(r, h, 6)
        end
    end
    for i = used + 1, #b.rows do b.rows[i]:Hide() end
    local lore = ns.BossGuide.Lore(npc)
    b.lore:SetShown(lore ~= nil)
    if lore then
        b.lore:SetWidth(width)
        b.lore:SetText(lore)
        Put(b.lore, b.lore:GetStringHeight(), 10)
    end
    b:SetSize(width, math.max(1, y))
    b:SetShown(y > 0)
    return y
end

local function Release(b)
    for _, r in ipairs(b.rows) do
        r.text:SetText("")
        r:Hide()
    end
    b.lore:SetText("")
    b.tactics:Release()
    cache = {}
end

function Body.Create(parent, onChange)
    local b = CreateFrame("Frame", nil, parent)
    b.onChange = onChange or function() end
    b.caption = T.Text(b, S.font.caption, "textDim")
    b.caption.fold = ns.Fold.Attach(b.caption, "abilities", function() b.onChange() end)
    b.tactics = ns.TacticsPart.Create(b, { onChange = function() b.onChange() end })
    local color = ns.TacticsPart.COLOR
    local options = { { "all", function() return L.roleAll end, color.all } }
    for _, r in ipairs(ns.Role.ALL) do options[#options + 1] = { r, function() return L[ROLE_TEXT[r]] end, color[r] } end
    b.roles = W.Segmented(b, options, Body.Role, function(r)
        Body.SetRole(r)
        b.onChange()
    end)
    b.lore = T.Text(b, S.font.meta, "textDim")
    b.lore:SetJustifyH("LEFT")
    b.lore:SetWordWrap(true)
    b.rows = {}
    b.Set, b.Release = Set, Release
    ns.AbilityRow.OnLoaded(function(ids)  -- a shown row's description came: the page lays out again
        if not b:IsShown() then return end
        for _, r in ipairs(b.rows) do
            if r:IsShown() and r.spell and ids[r.spell] then return b.onChange() end
        end
    end)
    return b
end
