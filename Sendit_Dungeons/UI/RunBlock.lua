--[[
  RunBlock: "Typical fight" on a boss page (RunStats.Boss) - the median fight, player deaths per kill and the
  abilities that killed most (spell 1 = a melee swing, never looked up as a spell). Nothing without numbers.
  RunBlock.Create(parent[, onToggle]) -> b;  b:Set(boss, width) -> height (0: none; folded by its caption: the caption only)
  RunBlock.Encounter(boss) -> the encounter its numbers are under | nil;  RunBlock.Time(seconds) -> "1:32" | "1:02:15"
  RunBlock.Killers(stats[, max]) -> "Melee swing 40 %, Fireball 25 %" | nil
]]
local _, ns = ...
local T, S = Sendit.Theme, ns.Style
local L = ns.L
local Block = {}
ns.RunBlock = Block
local MELEE, KILLERS = 1, 3
local FOLDED = 28  -- the caption alone

function Block.Encounter(boss)
    if not boss or boss.drops then return nil end
    if boss.enc and boss.enc ~= 0 then return boss.enc end
    return boss.with
end

function Block.Time(seconds)
    seconds = math.floor((seconds or 0) + 0.5)
    local h, m, s = math.floor(seconds / 3600), math.floor(seconds % 3600 / 60), seconds % 60
    if h > 0 then return ("%d:%02d:%02d"):format(h, m, s) end
    return ("%d:%02d"):format(m, s)
end

local function SpellName(id)
    if id == MELEE then return L.meleeSwing end
    return ns.BossSpells.Name(id)
end

function Block.Killers(stats, max)
    local out = {}
    for _, k in ipairs(stats and stats.killers or {}) do
        local name = SpellName(k.spell)
        if name then out[#out + 1] = name .. " " .. math.floor(k.share + 0.5) .. " %" end
        if #out >= (max or KILLERS) then break end
    end
    return #out > 0 and table.concat(out, ", ") or nil
end

local function Set(b, boss, width)
    local enc = Block.Encounter(boss)
    local stats = enc and ns.RunStats.Boss(enc)
    if not stats then
        b:Hide()
        return 0
    end
    local lines = { L.runFight:format(Block.Time(stats.seconds)),
        L.runDeaths:format(S.Pct(stats.deaths)) }
    local killers = Block.Killers(stats)
    if killers then lines[#lines + 1] = L.runKillers:format(killers) end
    b:SetWidth(width)
    b.caption:SetText(L.fromRuns)
    b.fold:Paint()
    local open = ns.Fold.Open("runs")
    b.text:SetShown(open)
    if not open then
        b:SetHeight(FOLDED)
        b:Show()
        return FOLDED
    end
    b.text:SetWidth(width - 24)
    b.text:SetText(table.concat(lines, "\n"))
    local h = 30 + b.text:GetStringHeight() + 10
    b:SetHeight(h)
    b:Show()
    return h
end

function Block.Create(parent, onToggle)
    local b = CreateFrame("Frame", nil, parent)
    ns.Section.Head(b, "runs", onToggle)
    b.text = T.Text(b, S.font.meta, "textDim")
    b.text:SetPoint("TOPLEFT", 12, -30)
    b.text:SetJustifyH("LEFT")
    b.text:SetWordWrap(true)
    b.Set = Set
    function b:Release() self.text:SetText("") end
    return b
end
