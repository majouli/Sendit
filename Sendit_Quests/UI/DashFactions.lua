--[[
  DashFactions: the reputation tab - every faction this character's quests reward, its live standing (the
  client's) and what the possible quests not done still give; highest standing first. Click: those quests.
  DashFactions.Render(page, width, data) -> height
]]
local _, ns = ...
local L = ns.L
local DashFactions = {}
ns.DashFactions = DashFactions
local GAP, ROW = 10, 46

function DashFactions.Render(page, width, data)
    local list = {}
    for _, f in ipairs(data.factions) do list[#list + 1] = { f = f, st = ns.Stats.Standing(f.id) } end
    table.sort(list, function(a, b)
        local ra, rb = a.st and a.st.reaction or 0, b.st and b.st.reaction or 0
        if ra ~= rb then return ra > rb end
        local va, vb = a.st and a.st.value or 0, b.st and b.st.value or 0
        if va ~= vb then return va > vb end
        return a.f.name < b.f.name
    end)
    local y = ns.Dashboard.Section(page, "factions", L.secReputation, 0, width)
    local cols = width >= 520 and 2 or 1
    local w = math.floor((width - (cols - 1) * GAP) / cols)
    page.factions = page.factions or {}
    for i, e in ipairs(list) do
        local row = page.factions[i] or ns.DashParts.Faction(page, page.actions.faction)
        page.factions[i] = row
        local col, r = (i - 1) % cols, math.floor((i - 1) / cols)
        ns.Dashboard.Place(row, col * (w + GAP), y + r * ROW, w)
        row:Set(e.f, e.st)
    end
    for i = #list + 1, #page.factions do page.factions[i]:Hide() end
    return y + math.ceil(#list / cols) * ROW
end
