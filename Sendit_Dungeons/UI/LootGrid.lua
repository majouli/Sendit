--[[
  LootGrid: drops as a grid of LootIcons, in their order - with sets on its set pieces first, with the boost rated
  (not while it still rates: icons would jump with every batch) the upgrades first, the biggest gain leading; then
  the biggest chance, the data's order last. An item's arriving data repaints only its own icons (Repaint).
  LootGrid.Create(parent) -> g;  g:Set(boss, width, keep, loot) -> height, best (boost result), hits (set pieces)
    keep (optional): keep(itemID) -> false leaves the drop out
    loot (optional): rows instead of the boss's (Database.Loot rows; row.label / row.tip: a text instead of the chance)
  LootGrid.Order(loot) -> loot sorted (the rows are not written), best, hits;  LootGrid.PerRow(width);  LootGrid.Repaint(ids) (ids[itemID] = true)
  LootGrid.Find(itemID) -> the item's first shown icon in a visible grid | nil
  Every grid takes its icons from one shared pool and gives back what it no longer shows (g:Release() all of them:
  a hidden grid holds none; a given back icon keeps no marks, focus or row), so the icons alive are those of the
  grids in view. LootGrid.Free() -> icons in the pool
]]
local _, ns = ...
local S, DB = ns.Style, ns.Database
local Grid = {}
ns.LootGrid = Grid
local grids = {}
local pool = {}

function Grid.Free() return #pool end

local function Acquire(g)
    local icon = table.remove(pool)
    if not icon then return ns.LootIcon.Create(g) end
    icon:SetParent(g)
    icon:Relevel()
    return icon
end

-- the grid's icons from n + 1 on back to the pool
local function Keep(g, n)
    for i = #g.icons, n + 1, -1 do
        local icon = g.icons[i]
        icon:Hide()
        icon:ClearAllPoints()
        icon:Clear()
        pool[#pool + 1] = icon
        g.icons[i] = nil
    end
end

function Grid.PerRow(width)
    return math.max(1, math.floor((width + S.size.iconGap) / (ns.LootIcon.WIDTH + S.size.iconGap)))
end

function Grid.Order(loot)
    local sets = ns.Sets.On()
    local boost = ns.Boost.Active() and not select(3, ns.Boost.Progress())
    local gain, order, best, hits = {}, {}, nil, 0
    for i, drop in ipairs(loot) do
        local r = ns.Facts.Gain(drop[1])
        if r and (not best or r.pct > best.pct) then best = r end
        local g = -1
        if sets then
            local hit = ns.Sets.Hit(drop[1])
            if hit then hits = hits + 1 end
            g = hit and 1000 + (r and r.pct or 0) or -1
        elseif boost and r then
            g = r.pct
        end
        gain[drop], order[drop] = g, i
    end
    table.sort(loot, function(a, b)
        if gain[a] ~= gain[b] then return gain[a] > gain[b] end
        if (a[2] or 0) ~= (b[2] or 0) then return (a[2] or 0) > (b[2] or 0) end
        return order[a] < order[b]
    end)
    return loot, best, hits
end

local function Set(g, boss, width, keep, given)
    local loot = {}
    for _, drop in ipairs(given or DB.Loot(boss)) do
        if not keep or keep(drop[1]) then loot[#loot + 1] = drop end
    end
    local best, hits
    loot, best, hits = Grid.Order(loot)
    local perRow = Grid.PerRow(width)
    Keep(g, #loot)
    local breathe = best  -- the one best upgrade breathes, the others glow still
    for i, drop in ipairs(loot) do
        local icon = g.icons[i] or Acquire(g)
        g.icons[i] = icon
        local col, line = (i - 1) % perRow, math.floor((i - 1) / perRow)
        icon:ClearAllPoints()
        icon:SetPoint("TOPLEFT", col * (ns.LootIcon.WIDTH + S.size.iconGap), -line * (ns.LootIcon.HEIGHT + 6))
        icon.best = breathe ~= nil and ns.Facts.Gain(drop[1]) == breathe
        if icon.best then breathe = nil end
        icon:Set(drop, drop.label, drop.tip)
    end
    local lines = math.ceil(#loot / perRow)
    local h = lines > 0 and lines * (ns.LootIcon.HEIGHT + 6) - 6 or 0
    g.count = #loot
    g:SetSize(width, math.max(1, h))
    g:SetShown(h > 0)
    return h, best, hits
end

function Grid.Repaint(ids)
    for _, g in ipairs(grids) do
        if g:IsVisible() then
            for _, icon in ipairs(g.icons) do
                if icon:IsShown() and ids[icon.itemID] then icon:Set(icon.row, icon.label, icon.extra) end
            end
        end
    end
end

function Grid.Find(itemID)
    for _, g in ipairs(grids) do
        if g:IsVisible() then
            for _, icon in ipairs(g.icons) do
                if icon:IsShown() and icon.itemID == itemID then return icon end
            end
        end
    end
    return nil
end

function Grid.Create(parent)
    local g = CreateFrame("Frame", nil, parent)
    g.icons, g.count = {}, 0
    g.Set = Set
    function g:Release()
        Keep(self, 0)
        self.count = 0
    end
    grids[#grids + 1] = g
    return g
end
