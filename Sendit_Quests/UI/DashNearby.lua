--[[
  DashNearby: the nearby tab - every zone hint of the map the player stands on now (ZoneHints.All: key steps, quests
  worth taking, chains to start, upgrades for you - rated first when this map was not, then drawn again; no limit,
  offered or not) and the hints the zone card showed lately
  (ZoneHints.Recent, with place, time and the quest's state now). Click: the chain at that quest (a chain to start:
  at its start); right click: the quest menu.
  DashNearby.Render(page, width) -> height
]]
local _, ns = ...
local S, L, DB = ns.Style, ns.L, ns.Database
local DashNearby = {}
ns.DashNearby = DashNearby
local ICONS = { key = "Interface\\Icons\\INV_Misc_Key_03", take = "Interface\\GossipFrame\\AvailableQuestIcon",
    chain = "Interface\\Icons\\INV_Misc_Book_09", gear = "Interface\\Icons\\INV_Chest_Plate06",
    none ="Interface\\Icons\\INV_Misc_Map_01" }

local function MapName(map)
    local info = map and ns.Read(C_Map and C_Map.GetMapInfo, map)
    return type(info) == "table" and type(info.name) == "string" and info.name or L.nearUnknown
end

local function Quest(h) return h.what == "chain" and h.start or h.id end

local function Entry(h, right, role, extra)
    local line, sub = ns.ZoneHints.Describe(h)
    local icon = h.item and ns.Read(C_Item and C_Item.GetItemIconByID, h.item) or ICONS[h.what]
    local reason = sub and extra and (sub .. "   " .. extra) or sub or extra or ""  -- a hint may have no second line
    return { id = Quest(h), icon = icon, title = line, reason = reason, right = right or "",
        role = role or (h.elite and "warning" or "success"),
        tip = { title = line, lines = { reason }, hint = L.adviceClick } }
end

local function Level(id)
    local q = ns.quests[id]
    return q and q.questLevel and q.questLevel > 0 and L.levelN:format(q.questLevel) or ""
end

function DashNearby.Render(page, width)
    local map = ns.Read(C_Map and C_Map.GetBestMapForUnit, "player")
    map = type(map) == "number" and map or nil
    local level = ns.Read(UnitLevel, "player")
    ns.ZoneGear.Rate(map, Sendit.Safe.IsNumber(level) and level or nil, page.actions.refresh)
    local groups = { key = {}, take = {}, chain = {}, gear = {} }
    for _, h in ipairs(ns.ZoneHints.All(map)) do
        groups[h.what][#groups[h.what] + 1] = Entry(h, Level(h.id))
    end
    local here = {
        { key = "keys", caption = L.nearKeys, entries = groups.key },
        { key = "take", caption = L.nearTake, entries = groups.take },
        { key = "chains", caption = L.nearChains, entries = groups.chain },
        { key = "gear", caption = L.nearGear, entries = groups.gear },
    }
    if #groups.key + #groups.take + #groups.chain + #groups.gear == 0 then
        here[1].entries = { { icon = ICONS.none, title = L.nearEmpty, reason = "", right = "", role = "textMuted" } }
    end
    local y = ns.Dashboard.Blocks(page, "nearby", L.secNearby:format(MapName(map)), here, width, 0)
    local recent = {}
    for _, h in ipairs(ns.ZoneHints.Recent()) do
        local state = ns.Progress.State(Quest(h))
        local status = (state == "done" or state == "active") and S.Label(state) or nil
        local where = MapName(h.map) .. (status and ("   " .. status) or "")
        recent[#recent + 1] = Entry(h, date("%H:%M", h.time or 0), status and "textMuted" or nil, where)
    end
    return ns.Dashboard.Blocks(page, "recent", L.nearRecent, { { key = "recent", caption = "", entries = recent } },
        width, y)
end
