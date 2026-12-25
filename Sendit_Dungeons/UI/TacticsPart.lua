--[[
  TacticsPart: a boss's tactic as a card (Tactics.For for the page's role, BossBody.Role) - the head holds the caption,
  which folds the card, and the role tabs (all, tank, healer, damage; on a line of their own when the card is narrow or
  compact); open: the summary set apart by a bar (the picked role's colour, neutral for all), then the role's lines as a
  numbered list (round badges in the role's colour, a hanging indent); "all": every role's lines under its role's
  name, numbered per role. Ability names and the words saying what to do are coloured (TacticMarks); a name of a known
  spell is its link (SpellLink: the tooltip on hover, Shift-click puts it into the chat). The Dungeons boss page
  shows it, the map's boss card too (service TacticsCard).
  TacticsPart.Create(parent[, opts]) -> c   opts = { compact, caption = fn() -> text, open = fn() -> bool, toggle =
    fn(), onChange = fn() (a fold or the role changed: lay out again), headless = true (the host draws the caption and
    folds the card: the head is the role tabs alone) }; default: the page's caption and Fold "tactics"
  c:Set(who, width[, id]) -> height (0: no tactic, hidden)   who: a boss card or { npc, enc }; id: its dungeon
  c:Release() (texts go)
]]
local _, ns = ...
local T, S, W = Sendit.Theme, ns.Style, Sendit.Widgets
local L = ns.L
local Part = {}
ns.TacticsPart = Part

local PAD, HEAD, ROW = 12, 40, 36  -- inner margin; the head with the tabs beside / the caption row above them
local BAR, BADGE, HANG = 3, 18, 28  -- the summary's bar; a line's number badge and the text's hanging indent
local GAP_SUM, GAP_LINE, GAP_GROUP = 14, 8, 14
local ROLE_TEXT = { all = "roleAll", tank = "roleTankShort", healer = "roleHealerShort", damage = "roleDamageShort" }
Part.COLOR = { all = "textMuted", tank = "roleTank", healer = "roleHealer", damage = "roleDamage" }

local function Pooled(c, list, make)
    c.used[list] = (c.used[list] or 0) + 1
    local pool = c[list]
    pool[c.used[list]] = pool[c.used[list]] or make()
    return pool[c.used[list]]
end

local function Line(c)
    local f = CreateFrame("Frame", nil, c)
    f.badge = T.Circle(f, "roleTank", BADGE, "ARTWORK")
    f.badge:SetPoint("TOPLEFT", PAD, 2)
    f.num = T.Text(f, "caption", "onAccent")
    T.NoShadow(f.num)
    f.num:SetPoint("CENTER", f.badge, "CENTER", 0, 0)
    f.text = T.Text(f, "note", "textDim")
    f.text:SetPoint("TOPLEFT", PAD + HANG, 0)
    f.text:SetJustifyH("LEFT")
    f.text:SetWordWrap(true)
    ns.SpellLink.Attach(f)
    return f
end

local function Head(c)
    local h = T.Text(c, "label", "textDim")
    h:SetJustifyH("LEFT")
    return h
end

local function Marks(who, id)
    local _, _, _, name = S.Hex("ability")
    local _, _, _, word = S.Hex("warning")
    local names, ids = ns.TacticMarks.Names(who, id)
    return { names = names, ids = ids, words = ns.TacticMarks.Words(L.tacticWords),
        phase = ns.TacticMarks.Words(L.tacticPhase), name = name, word = word }
end

-- the head: caption and chevron, the tabs beside them or (no room) under them; the hairline fills the gap
local function PlaceHead(c, width, open)
    if c.opts.headless then  -- the host draws the caption and folds the card: the head is the tabs alone
        c.tabs:Refresh()
        c.tabs:ClearAllPoints()
        c.tabs:SetPoint("TOPLEFT", PAD - 1, -PAD)
        c.tabs:Show()
        return PAD + c.tabs:GetHeight() + 6
    end
    c.caption:SetText(c.opts.caption and c.opts.caption() or L.tactics)
    c.fold:Paint()
    c.tabs:SetShown(open)
    c.line:ClearAllPoints()
    c.line:SetPoint("LEFT", c.fold.chevron, "RIGHT", 8, 0)
    if not open then
        c.line:SetPoint("RIGHT", c, "TOPRIGHT", -PAD, -HEAD / 2)
        return HEAD
    end
    c.tabs:Refresh()
    c.tabs:ClearAllPoints()
    local room = width - 2 * PAD - c.caption:GetStringWidth() - 40
    if not c.opts.compact and c.tabs:GetWidth() <= room then
        c.tabs:SetPoint("RIGHT", c, "TOPRIGHT", -PAD + 4, -HEAD / 2)
        c.line:SetPoint("RIGHT", c.tabs, "LEFT", -10, 0)
        return HEAD
    end
    c.tabs:SetPoint("TOPLEFT", PAD - 1, -ROW)
    c.line:SetPoint("RIGHT", c, "TOPRIGHT", -PAD, -HEAD / 2)
    return ROW + c.tabs:GetHeight() + 6
end

local function Set(c, who, width, id)
    local role = ns.BossBody.Role()
    local tactic = ns.Tactics.For(who, role)
    if not tactic then
        c:Hide()
        return 0
    end
    c.used = {}
    c:SetWidth(width)
    local open = c.opts.headless or c.opts.open()
    local y = PlaceHead(c, width, open) + (open and 4 or 0)
    local function Put(part, x, h, gap)
        part:ClearAllPoints()
        part:SetPoint("TOPLEFT", x, -y)
        part:Show()
        y = y + h + gap
    end
    local marks = open and Marks(who, id)
    local summary = open and tactic.sum ~= nil
    c.sum:SetShown(summary)
    c.bar:SetShown(summary)
    if summary then
        c.sum:SetWidth(width - 2 * PAD - BAR - 10)
        c.sum:SetText(ns.TacticMarks.Mark(tactic.sum, marks))
        local h = c.sum:GetStringHeight()
        T.Paint(c.bar, Part.COLOR[tactic.role] or Part.COLOR.all)
        c.bar:ClearAllPoints()
        c.bar:SetPoint("TOPLEFT", PAD, -y + 2)
        c.bar:SetSize(BAR, h + 4)
        Put(c.sum, PAD + BAR + 10, h, GAP_SUM)
    end
    local named = #tactic.groups > 1
    for g, group in ipairs(open and tactic.groups or {}) do
        local color = Part.COLOR[group.role]
        if named then
            local h = Pooled(c, "heads", function() return Head(c) end)
            h:SetText(L[ROLE_TEXT[group.role]])
            T.Paint(h, color)
            Put(h, PAD, 14, 8)
        end
        for n, text in ipairs(group.lines) do
            local f = Pooled(c, "lines", function() return Line(c) end)
            T.Paint(f.badge, color)
            f.num:SetText(tostring(n))
            f.text:SetWidth(width - 2 * PAD - HANG)
            f.text:SetText(ns.TacticMarks.Mark(text, marks))
            local h = math.max(BADGE - 2, f.text:GetStringHeight())
            f:SetSize(width, h)
            Put(f, 0, h, GAP_LINE)
        end
        if g < #tactic.groups then y = y + GAP_GROUP - GAP_LINE end
    end
    for i = (c.used.heads or 0) + 1, #c.heads do c.heads[i]:Hide() end
    for i = (c.used.lines or 0) + 1, #c.lines do c.lines[i]:Hide() end
    if open then y = y + PAD - GAP_LINE + 4 end
    c:SetHeight(y)
    c:Show()
    return y
end

local function Release(c)
    c.sum:SetText("")
    for _, f in ipairs(c.lines) do f.text:SetText("") end
end

function Part.Create(parent, opts)
    opts = opts or {}
    opts.open = opts.open or function() return ns.Fold.Open("tactics") end
    opts.toggle = opts.toggle or function() ns.Fold.Toggle("tactics") end
    local c = CreateFrame("Frame", nil, parent)
    c.opts = opts
    local function Changed() if opts.onChange then opts.onChange() end end
    T.Fill(c, S.surface.card, "BACKGROUND"):SetAllPoints()
    c.caption = T.Text(c, S.font.caption, "textDim")
    c.caption:SetPoint("LEFT", c, "TOPLEFT", PAD, -HEAD / 2)
    c.caption:SetWordWrap(false)
    c.fold = ns.Fold.Attach(c.caption, "tactics", Changed,
        { Open = function() return opts.open() end, Toggle = function() opts.toggle() end })
    c.line = T.Fill(c, S.surface.hairline, "ARTWORK")
    c.line:SetHeight(1)
    local options = {}
    for _, r in ipairs({ "all", "tank", "healer", "damage" }) do
        options[#options + 1] = { r, function() return L[ROLE_TEXT[r]] end, Part.COLOR[r] }
    end
    c.tabs = W.Segmented(c, options, ns.BossBody.Role, function(r)
        ns.BossBody.SetRole(r)
        Changed()
    end)
    if opts.compact then c.tabs.pad = 16 end
    if opts.headless then
        c.caption:Hide()
        c.fold.chevron:Hide()
        c.line:Hide()
    end
    c.bar = T.Fill(c, "textMuted", "ARTWORK")
    c.sum = T.Text(c, S.font.name, "text")
    c.sum:SetJustifyH("LEFT")
    c.sum:SetWordWrap(true)
    ns.SpellLink.Attach(c)
    c.heads, c.lines, c.used = {}, {}, {}
    c.Set, c.Release = Set, Release
    return c
end
