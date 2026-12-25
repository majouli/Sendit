--[[
  Overview: a dungeon's first page - its story (Story), its median clear time from recorded runs (RunStats.Clear),
  the reputation its creatures give (Database.Reputation: up to which standing),
  its bosses as a compact table (BossTable: a click opens the boss's page), its quests (QuestBox), the way in
  (AccessBox) and the quest rewards that are upgrades (QuestGains). Parts without content take no room (no recorded
  runs: no clear time line); a page with nothing at all says why.
  Overview.Create(content, on) -> o   on = { refresh() (the page again), boss(index) (open a boss's page) }
  o:Set(d, width) -> height;  o:SetShown(on);  o:Release() (window closed);  Overview.Clear(d) -> text | nil
  Overview.Reputation(d) -> "Reputation: Faction (up to Honored)" | nil
  Registered as the view "overview" (Views), the strip's first tab.
]]
local _, ns = ...
local T, S = Sendit.Theme, ns.Style
local L = ns.L
local Overview = {}
ns.Overview = Overview

local GAP = 10

function Overview.Clear(d)
    local c = d and ns.RunStats.Clear(d.id)
    if not c then return nil end
    return (c.whole and L.runClearWhole or L.runClear):format(ns.RunBlock.Time(c.seconds))
end

function Overview.Reputation(d)
    local parts = {}
    for _, r in ipairs(d and ns.Database.Reputation(d) or {}) do
        local standing = Sendit.Safe.Plain(_G["FACTION_STANDING_LABEL" .. ((r.standing or 0) + 1)], "string")
        parts[#parts + 1] = r.name .. (standing and (" (" .. L.repUpTo:format(standing) .. ")") or "")
    end
    return #parts > 0 and L.reputation:format(table.concat(parts, ", ")) or nil
end

local function Set(o, d, width)
    local y = 0
    local inner = width - 2 * S.space.inner
    local function Put(part, h)
        if h <= 0 then return end
        part:ClearAllPoints()
        part:SetPoint("TOPLEFT", S.space.inner, -y)
        y = y + h + GAP
    end
    Put(o.story, o.story:Set(d, inner))
    local clear = Overview.Clear(d)
    o.clear:SetShown(clear ~= nil)
    if clear then
        o.clear:SetWidth(inner)
        o.clear:SetText(clear)
        Put(o.clear, o.clear:GetStringHeight())
    end
    local rep = Overview.Reputation(d)
    o.rep:SetShown(rep ~= nil)
    if rep then
        o.rep:SetWidth(inner)
        o.rep:SetText(rep)
        Put(o.rep, o.rep:GetStringHeight())
    end
    local before = y
    for _, part in ipairs(o.parts) do Put(part, part:Set(d, inner)) end
    local empty = y == before and not o.story:IsShown()
    o.none:SetShown(empty)
    if empty then
        o.none:SetWidth(inner)
        o.none:SetText(L.overviewEmpty)
        Put(o.none, o.none:GetStringHeight())
    end
    return y
end

function Overview.Create(content, on)
    local o = { story = ns.Story.Create(content, on.refresh) }
    o.clear = T.Text(content, S.font.meta, "textDim")
    o.clear:SetJustifyH("LEFT")
    o.rep = T.Text(content, S.font.meta, "textDim")
    o.rep:SetJustifyH("LEFT")
    o.rep:SetWordWrap(true)
    o.none = T.Text(content, S.font.meta, "textMuted")
    o.none:SetJustifyH("LEFT")
    o.parts = { ns.BossTable.Create(content, on.boss), ns.QuestBox.Create(content), ns.AccessBox.Create(content),
        ns.QuestGains.Create(content) }
    o.Set = Set
    function o:SetShown(shown)
        if not shown then
            self.story:Hide()
            self.clear:Hide()
            self.rep:Hide()
            self.none:Hide()
            for _, part in ipairs(self.parts) do part:Hide() end
        end
    end
    function o:Release()
        self.story:Release()
        for _, part in ipairs(self.parts) do if part.Release then part:Release() end end
    end
    return o
end

ns.Views.Register({ key = "overview", order = 10, label = function() return L.overview end,
    create = function(parent, ctx) return Overview.Create(parent, { refresh = ctx.refresh, boss = ctx.show }) end,
    set = function(o, d, _, width) return o:Set(d, width) end })
