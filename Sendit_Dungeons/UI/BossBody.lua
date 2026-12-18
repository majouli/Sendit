--[[
  BossBody: what a boss card says between its head and its loot - creature type, level and rank (BossFacts.Info), how
  it comes (a key note) and what to watch out for (an alert note), its story (BossGuide.Lore) and its abilities: the
  guide's parts with their role tags (BossGuide.Rows, client data) where one exists, else its spells with their hints
  (BossFacts.Hints). The rows are built when the card is set and let go on Release (the window closing).
  BossBody.Create(parent) -> b;  b:Set(boss, width) -> height;  b:Release()
  BossBody.Tags(flags) -> "Tanks, Interruptible" | nil   a guide part's icon flags as words
]]
local _, ns = ...
local T, S = Sendit.Theme, ns.Style
local L = ns.L
local Body = {}
ns.BossBody = Body

local KEY, WATCH = "glyph:key", "glyph:watch"
local STAR = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_1"
local RANK = { [1] = "bossElite", [2] = "bossRareElite", [3] = "bossBoss", [4] = "rankRare" }
local FLAGS = { { 1, "roleTank" }, { 4, "roleHealer" }, { 2, "roleDamage" }, { 16, "roleDeadly" }, { 32, "roleImportant" },
    { 64, "hintInterrupt" }, { 128, "hintMagic" }, { 256, "hintCurse" }, { 512, "hintPoison" }, { 1024, "hintDisease" },
    { 2048, "hintEnrage" } }

function Body.Tags(flags)
    local out = {}
    for _, f in ipairs(FLAGS) do
        if flags and flags % (2 * f[1]) >= f[1] then out[#out + 1] = L[f[2]] end
    end
    return #out > 0 and table.concat(out, ", ") or nil
end

-- "Undead, Level 62 elite" (nil without a level: a boss of Forever's own dungeons)
local function Kind(info)
    if not (info and info.min) then return nil end
    local kinds = {}
    for k in (L.creatureKinds .. ","):gmatch("([^,]*),") do kinds[#kinds + 1] = k end
    local level = info.min == info.max and tostring(info.min) or (info.min .. "-" .. info.max)
    local parts = {}
    if kinds[info.kind] and kinds[info.kind] ~= "" then parts[#parts + 1] = kinds[info.kind] end
    if info.rank == 3 then  -- the game shows a boss's level as a skull: "Boss", never "Level ??"
        parts[#parts + 1] = L.bossBossTitle
    else
        parts[#parts + 1] = L.bossLevel:format(level) .. (RANK[info.rank] and (" " .. L[RANK[info.rank]]) or "")
    end
    return table.concat(parts, ", ")
end

-- the abilities to show: the guide's parts, else the boss's spells with their hints
local function Abilities(npc)
    local rows = ns.BossGuide.Rows(npc)
    if rows then
        local out = {}
        for i, r in ipairs(rows) do
            out[i] = { spell = r.spell, title = r.title, tags = Body.Tags(r.flags), text = r.text ~= "" and r.text or nil,
                depth = r.depth }
        end
        return out
    end
    local out = {}
    local info = ns.BossFacts.Info(npc)
    for _, spell in ipairs(info and info.spells or {}) do
        local hints = ns.BossFacts.Hints(spell)
        out[#out + 1] = { spell = spell, tags = hints and table.concat(hints, ", ") or nil, depth = 0 }
    end
    return out
end

local function Set(b, boss, width)
    local y = 0
    local function Put(part, h, gap)
        part:ClearAllPoints()
        part:SetPoint("TOPLEFT", 0, -y)
        y = y + h + (gap or 8)
    end
    local npc = boss.npc
    local kind = not boss.drops and Kind(ns.BossFacts.Info(npc)) or nil
    b.kind:SetShown(kind ~= nil)
    if kind then
        b.kind:SetWidth(width)
        b.kind:SetText(kind)
        Put(b.kind, b.kind:GetStringHeight(), 6)
    end
    local appear = not boss.drops and ns.BossFacts.Appear(npc, { rare = boss.rare }) or nil
    b.appear:SetShown(appear ~= nil)
    if appear then Put(b.appear, b.appear:Set(appear.text, appear.badge == "rare" and STAR or KEY, width)) end
    local tip = not boss.drops and ns.BossFacts.Tip(npc) or nil
    b.tip:SetShown(tip ~= nil)
    if tip then Put(b.tip, b.tip:Set(tip, WATCH, width)) end
    local lore = not boss.drops and ns.BossGuide.Lore(npc) or nil
    b.lore:SetShown(lore ~= nil)
    if lore then
        b.lore:SetWidth(width)
        b.lore:SetText(lore)
        Put(b.lore, b.lore:GetStringHeight(), 10)
    end
    local used = 0
    for _, a in ipairs(boss.drops and {} or Abilities(npc)) do
        local r = b.rows[used + 1] or ns.AbilityRow.Create(b)
        local h = r:Set(a, width)
        if h then
            used = used + 1
            b.rows[used] = r
            if used == 1 then
                b.caption:SetText(L.abilities)
                Put(b.caption, 14, 6)
            end
            Put(r, h, 8)
        end
    end
    b.caption:SetShown(used > 0)
    for i = used + 1, #b.rows do b.rows[i]:Hide() end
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
end

function Body.Create(parent)
    local b = CreateFrame("Frame", nil, parent)
    b.kind = T.Text(b, S.font.meta, "textMuted")
    b.kind:SetJustifyH("LEFT")
    b.appear = ns.Note.Create(b, "accent")
    b.tip = ns.Note.Create(b, "warning")
    b.lore = T.Text(b, S.font.meta, "textDim")
    b.lore:SetJustifyH("LEFT")
    b.lore:SetWordWrap(true)
    b.caption = T.Text(b, S.font.caption, "accent")
    b.rows = {}
    b.Set, b.Release = Set, Release
    return b
end
