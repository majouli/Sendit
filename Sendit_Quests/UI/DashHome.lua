--[[
  DashHome: the overview tab - who (race, class, level), four tiles (quests done and how many are in the log, XP,
  gold - each with the level cap's share -, reputation: exalted factions) that lead to their tab, how many done
  quests carry the game's figures, then "right now" from the character's own log: quests ready to turn in (where),
  quests under way (begun, their next objective) and the instances for the level with quests to take or in the log
  (click: the place filter). No share of a total: what counts as possible is not known for sure.
  DashHome.Render(page, width, data) -> height
]]
local _, ns = ...
local T, S, L, DB = Sendit.Theme, ns.Style, ns.L, ns.Database
local DashHome = {}
ns.DashHome = DashHome
local GAP, TILE_H, READY, GOING = 10, 86, 4, 4
local EXALTED = 8
local ICONS = { ready = "Interface\\GossipFrame\\ActiveQuestIcon", going = "Interface\\GossipFrame\\IncompleteQuestIcon",
    dungeons = "Interface\\Icons\\INV_Sword_04" }

local function Who()
    local race, class, level = ns.Read(UnitRace, "player"), ns.Read(UnitClass, "player"), ns.Read(UnitLevel, "player")
    local parts = {}
    if type(race) == "string" then parts[#parts + 1] = race end
    if type(class) == "string" then parts[#parts + 1] = class end
    local text = table.concat(parts, " ")
    if type(level) == "number" then text = text .. ", " .. L.levelN:format(level) end
    return text
end

local function Exalted(factions)
    local exalted, known = 0, 0
    for _, f in ipairs(factions) do
        local st = ns.Stats.Standing(f.id)
        if st then
            known = known + 1
            if st.reaction >= EXALTED then exalted = exalted + 1 end
        end
    end
    return exalted, known
end

local function InLog()
    local n = 0
    for _ in pairs(ns.Progress.Log()) do n = n + 1 end
    return n
end

local function Tiles(page, width, data, y)
    local t = data.totals
    local cols = width >= 520 and 4 or 2
    local w = math.floor((width - (cols - 1) * GAP) / cols)
    local exalted, known = Exalted(data.factions)
    local gold = ns.Dashboard.Gold
    local capturedTip = { L.homeCaptured:format(S.Number(t.captured), S.Number(t.done)), L.homeCapturedHow }
    local specs = {
        { L.statQuests, S.Number(t.done), L.statQuestsSub:format(S.Number(InLog())), nil, nil, "regions" },
        { L.statXP, S.Number(t.xp), L.sinceCap:format(S.Number(t.capXP)), nil,
            { title = L.statXP, lines = capturedTip }, "history" },
        { L.statMoney, gold(t.money), L.sinceCap:format(gold(t.capMoney)), nil,
            { title = L.statMoney, lines = capturedTip }, "history" },
        { L.statRep, exalted .. " / " .. known, L.statRepSub, nil, nil, "reputation" },
    }
    page.tiles = page.tiles or {}
    for i, spec in ipairs(specs) do
        local tile = page.tiles[i] or ns.DashParts.Tile(page)
        page.tiles[i] = tile
        local col, row = (i - 1) % cols, math.floor((i - 1) / cols)
        ns.Dashboard.Place(tile, col * (w + GAP), y + row * (TILE_H + GAP), w)
        tile:SetHeight(TILE_H)
        tile:Set(spec[1], spec[2], spec[3], spec[4], spec[5])
        local tab = spec[6]
        tile.onClick = function() page.show(tab) end
    end
    return y + math.ceil(#specs / cols) * (TILE_H + GAP) - GAP
end

local function Ready(list)
    local out = {}
    for i, e in ipairs(list) do
        if i > READY then break end
        local title = DB.Name(e.id)
        local reason = e.place and L.logTurnInAt:format(e.place) or L.logTurnIn
        out[#out + 1] = { id = e.id, icon = ICONS.ready, title = title, reason = reason, right = L.adviceNow,
            role = "success", tip = { title = title, lines = { reason }, hint = L.adviceClick } }
    end
    return out
end

-- begun quests of the log: carry on with the next objective
local function Going(list)
    local out = {}
    for i, e in ipairs(list) do
        if i > GOING then break end
        local title = DB.Name(e.id)
        local reason = e.next or L.active
        out[#out + 1] = { id = e.id, icon = ICONS.going, title = title, reason = reason,
            right = e.level > 0 and L.levelN:format(e.level) or "", role = "accent",
            tip = { title = title, lines = { reason }, hint = L.adviceClick } }
    end
    return out
end

local function Dungeons(list, region)
    local out = {}
    for _, r in ipairs(list) do
        local parts = {}
        if r.open > 0 then parts[#parts + 1] = L.regionOpen:format(r.open) end
        if r.active > 0 then parts[#parts + 1] = L.regionActive:format(r.active) end
        local reason = table.concat(parts, ", ")
        out[#out + 1] = { icon = ICONS.dungeons, title = r.name, reason = reason,
            right = r.low and (r.low == r.high and L.levelN:format(r.low) or L.levelRange:format(r.low, r.high)),
            action = function() region(r.key) end, tip = { title = r.name, lines = { reason }, hint = L.regionClick } }
    end
    return out
end

function DashHome.Render(page, width, data)
    page.who = page.who or T.Text(page, S.font.meta, "textDim")
    page.who:ClearAllPoints()
    page.who:SetPoint("TOPLEFT", S.space.inner, -4)
    page.who:SetText(Who())
    local y = Tiles(page, width, data, 24)
    page.note = page.note or T.Text(page, "caption", "textMuted")
    page.note:ClearAllPoints()
    page.note:SetPoint("TOPLEFT", S.space.inner, -(y + 8))
    page.note:SetText(L.homeCaptured:format(S.Number(data.totals.captured), S.Number(data.totals.done)))
    y = y + 22
    local log = ns.LogCheck.Get(data.regions)
    y = ns.Dashboard.Blocks(page, "now", L.secLog, {
        { key = "ready", caption = L.logReady, entries = Ready(log.ready) },
        { key = "going", caption = L.logGoing, entries = Going(log.going) },
        { key = "dungeons", caption = L.logDungeons, entries = Dungeons(log.dungeons, page.actions.region) },
    }, width, y)
    return y
end
