--[[
  DashRegions: the regions tab - zones / instances / categories (account: dashRegions) as cards with progress,
  level range and what can be taken or turned in now; open work near the level first. Click: the place filter.
  DashRegions.Render(page, width, data) -> height
]]
local _, ns = ...
local L, W = ns.L, Sendit.Widgets
local DashRegions = {}
ns.DashRegions = DashRegions
local GAP, CARD_W, CARD_H = 10, 176, 66
local KINDS = { zones = { zone = true }, instances = { dungeon = true, raid = true }, categories = { category = true } }

local function Kind()
    local v = ns.module.db and ns.module.db.dashRegions
    return KINDS[v] and v or "zones"
end

function DashRegions.Render(page, width, data)
    if not page.kinds then
        page.kinds = W.Segmented(page, {
            { "zones", function() return L.regionsZones end },
            { "instances", function() return L.regionsInstances end },
            { "categories", function() return L.regionsCategories end },
        }, Kind, function(v)
            if ns.module.db then ns.module.db.dashRegions = v end
            page.actions.refresh()
        end)
    end
    page.kinds:ClearAllPoints()
    page.kinds:SetPoint("TOPLEFT", ns.Style.space.inner, -6)
    page.kinds:Refresh()
    local wanted, list = KINDS[Kind()], {}
    for _, r in ipairs(data.regions) do
        if wanted[r.kind] then list[#list + 1] = r end
    end
    ns.Regions.Sorted(list)
    local y = 44
    local cols = math.max(1, math.floor((width + GAP) / (CARD_W + GAP)))
    local w = math.floor((width - (cols - 1) * GAP) / cols)
    page.cards = page.cards or {}
    for i, r in ipairs(list) do
        local card = page.cards[i] or ns.DashParts.Region(page, page.actions.region)
        page.cards[i] = card
        local col, row = (i - 1) % cols, math.floor((i - 1) / cols)
        ns.Dashboard.Place(card, col * (w + GAP), y + row * (CARD_H + GAP), w)
        card:Set(r)
    end
    for i = #list + 1, #page.cards do page.cards[i]:Hide() end
    return y + math.ceil(#list / cols) * (CARD_H + GAP)
end
