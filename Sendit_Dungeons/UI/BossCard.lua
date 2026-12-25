--[[
  BossCard: the scrolling body of a boss page, two columns that scroll together (narrow: stacked, the tactic on top) -
  left its tactic, abilities and story (BossBody), right its loot (LootGrid: upgrades first, then by chance; "Loot unknown" /
  "world drops only" instead of an empty grid, a hint when the list may be incomplete), how it comes (a key note),
  what to watch out for (an alert note; none for a boss with a tactic: BossBody shows that) and its numbers from
  recorded runs last (RunBlock, "Typical fight": starts folded). Loot and the runs fold by their captions (Fold).
  BossCard.Create(parent, onChange) -> card   onChange(): a fold or the role changed
  card:Set(d, boss, width) -> height, best (boost result), hits (set pieces);  card:Release() (the window closing)
  Registered as the view "boss" (Views: the boss numbers' pages, under the host's BossHead); a page whose spells'
  data has not come waits (BossBody.Waiting).
]]
local _, ns = ...
local T, S = Sendit.Theme, ns.Style
local L = ns.L
local Card = {}
ns.BossCard = Card
local WIDE, SHARE, GAP = 560, 0.58, 16
local KEY, WATCH = "glyph:key", "glyph:watch"
local STAR = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_1"

-- the right column: loot, notes, recorded runs
local function Side(c, d, boss, width)
    local y = 0
    local function Put(part, h, gap)
        part:ClearAllPoints()
        part:SetPoint("TOPLEFT", c.side, "TOPLEFT", 0, -y)
        y = y + h + (gap or 8)
    end
    c.lootCaption:SetText(L.loot)
    c.lootCaption.fold:Paint()
    Put(c.lootCaption, 14, 6)
    local open = ns.Fold.Open("loot")
    local h, best, hits = c.grid:Set(boss, width)  -- set while folded too: the head's boost result comes from it
    c.grid:SetShown(open and h > 0)
    if open and h > 0 then Put(c.grid, h, 10) end
    local none = open and c.grid.count == 0
    c.none:SetShown(none)
    if none then
        c.none:SetWidth(width)
        c.none:SetText(boss.known and L.worldOnly or L.lootUnknown)
        Put(c.none, c.none:GetStringHeight(), 10)
    end
    local partial = open and not none and not boss.known
    c.partial:SetShown(partial)
    if partial then
        c.partial:SetWidth(width)
        c.partial:SetText(L.lootPartial)
        Put(c.partial, c.partial:GetStringHeight(), 10)
    end
    local appear = ns.BossFacts.AppearIn(d, boss)
    c.appear:SetShown(appear ~= nil)
    if appear then Put(c.appear, c.appear:Set(appear.text, appear.badge == "rare" and STAR or KEY, width)) end
    local tip = not ns.Tactics.Has(boss) and ns.BossFacts.Tip(boss.npc) or nil  -- a tactic says it better
    c.tip:SetShown(tip ~= nil)
    if tip then Put(c.tip, c.tip:Set(tip, WATCH, width)) end
    local runs = c.runs:Set(boss, width)
    if runs > 0 then Put(c.runs, runs) end
    c.side:SetSize(width, math.max(1, y))
    return y, best, hits
end

local function Set(c, d, boss, width)
    c:SetWidth(width)
    local wide = width >= WIDE
    local left = wide and math.floor((width - GAP) * SHARE) or width
    local right = wide and (width - GAP - left) or width
    local sideH, best, hits = Side(c, d, boss, right)
    local bodyH = c.body:Set(d, boss, left)
    c.side:ClearAllPoints()
    c.body:ClearAllPoints()
    local h
    if wide then
        c.body:SetPoint("TOPLEFT", 0, 0)
        c.side:SetPoint("TOPLEFT", left + GAP, 0)
        h = math.max(bodyH, sideH)
    else
        c.body:SetPoint("TOPLEFT", 0, 0)
        c.side:SetPoint("TOPLEFT", 0, -(bodyH > 0 and bodyH + 8 or 0))
        h = sideH + (bodyH > 0 and bodyH + 8 or 0)
    end
    c:SetHeight(math.max(1, h))
    c:Show()
    return h, best, hits
end

function Card.Create(parent, onChange)
    local c = CreateFrame("Frame", nil, parent)
    c.body = ns.BossBody.Create(c, onChange)
    c.side = CreateFrame("Frame", nil, c)
    c.lootCaption = T.Text(c.side, S.font.caption, "textDim")
    c.lootCaption.fold = ns.Fold.Attach(c.lootCaption, "loot", onChange)
    c.grid = ns.LootGrid.Create(c.side)
    c.icons = c.grid.icons
    c.none = T.Text(c.side, S.font.meta, "textMuted")
    c.none:SetJustifyH("LEFT")
    c.none:SetWordWrap(true)
    c.partial = T.Text(c.side, "small", "textMuted")
    c.partial:SetJustifyH("LEFT")
    c.partial:SetWordWrap(true)
    c.appear = ns.Note.Create(c.side, "accent")
    c.tip = ns.Note.Create(c.side, "warning")
    c.runs = ns.RunBlock.Create(c.side, onChange)
    c.Set = Set
    function c:Release()
        self.body:Release()
        self.runs:Release()
    end
    return c
end

ns.Views.Register({ key = "boss", order = 20, numbers = true, head = true,
    create = function(parent, ctx)
        local c = Card.Create(parent, ctx.refresh)
        c:Hide()
        return c
    end,
    set = function(c, d, page, width, ctx)
        local inner, boss = width - 2 * S.space.inner, d.bosses[page]
        c:ClearAllPoints()
        c:SetPoint("TOPLEFT", S.space.inner, 0)
        local h, best, hits = c:Set(d, boss, inner)
        ctx.head:Set(d, page, boss, best, hits, inner)
        return h + 10
    end,
    waiting = function(c) return ns.BossBody.Waiting(c.body) end })
