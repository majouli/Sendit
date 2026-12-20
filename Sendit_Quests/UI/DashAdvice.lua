--[[
  DashAdvice: the advice tab - instances near the level with quests (click: the place filter), Advice's lists
  (keys, class, gear, chains, reputation) and the quest log's grey and too hard quests, each block a caption and
  its rows; empty blocks stay out. The gear block offers to start the boost while it is off (Sendit Upgrade on).
  Click: the chain at its next step; right click: the quest menu.
  DashAdvice.Blocks(page) -> blocks (DashHome takes the first of each);  DashAdvice.Render(page, width, data) -> height
]]
local _, ns = ...
local S, L, DB = ns.Style, ns.L, ns.Database
local DashAdvice = {}
ns.DashAdvice = DashAdvice
local ICONS = {
    keys = "Interface\\Icons\\INV_Misc_Key_03", class = "Interface\\Icons\\INV_Misc_Book_11",
    gear = "Interface\\Icons\\INV_Chest_Plate06", chains = "Interface\\Icons\\INV_Misc_Book_09",
    reputation = "Interface\\Icons\\INV_Misc_Note_02", dungeons = "Interface\\Icons\\INV_Sword_04",
    grey = "Interface\\Buttons\\UI-GroupLoot-Pass-Up", hard = "Interface\\Icons\\INV_Misc_Bone_HumanSkull_01",
}

local function Level()
    local level = ns.Read(UnitLevel, "player")
    return Sendit.Safe.IsNumber(level) and level or 1
end

-- the goal's first reward item, else the block's own
local function Icon(goal, kind)
    local r = ns.quests[goal] and ns.quests[goal].rewards
    local item = r and ((r.items and r.items[1]) or (r.choice and r.choice[1]))
    local icon = item and ns.Read(C_Item and C_Item.GetItemIconByID, item.itemId)
    return icon or ICONS[kind]
end

local function Steps(n) return n == 1 and L.adviceStep or L.adviceSteps:format(n) end

local function When(level, now)
    if level and level > now then return L.adviceFrom:format(level), "warning" end
    return L.adviceNow, "success"
end

local function Range(e)
    local q = ns.quests[e.goal]
    local first = e.id and ns.quests[e.id]
    local low, high = first and first.questLevel, q and q.questLevel
    if not (low and high) then return nil end
    return low == high and L.levelN:format(low) or L.levelRange:format(math.min(low, high), math.max(low, high))
end

local function Entries(kind, list, now)
    local out = {}
    for _, e in ipairs(list or {}) do
        local right, role = When(e.level, now)
        local title, reason = DB.Name(e.goal), Steps(e.steps or 1)
        if kind == "keys" then
            title, reason = DB.GroupName(e.instance), DB.Name(e.goal) .. ", " .. Steps(e.steps)
            if e.locked then right, role = L.adviceLocked, "textMuted" end
        elseif kind == "gear" then
            reason, right = S.Upgrade(e.boost), ""
        elseif kind == "chains" then
            local range = Range(e)
            reason = Steps(e.steps) .. (range and ("   " .. range) or "")
        elseif kind == "reputation" then
            reason = L.repUpTo:format(S.Number(e.value), e.faction.name) .. "   " .. Steps(e.steps)
        end
        local tip = { title = title, lines = { reason }, hint = L.adviceClick }
        if e.id ~= e.goal then table.insert(tip.lines, 1, L.adviceNext:format(DB.Name(e.id))) end
        out[#out + 1] = { id = e.id, icon = Icon(e.goal, kind), title = title, reason = reason, right = right,
            role = role, tip = tip }
    end
    return out
end

local function Log(list, kind)
    local out = {}
    for _, e in ipairs(list) do
        local title = DB.Name(e.id)
        local reason = kind == "grey" and L.logGreyHint or L.logHardHint
        out[#out + 1] = { id = e.id, icon = ICONS[kind], title = title, reason = reason,
            right = L.levelN:format(e.level), role = kind == "grey" and "textMuted" or "danger",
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

local KINDS = { "keys", "class", "gear", "chains", "reputation" }
local TITLES = { keys = "adviceKeys", class = "adviceClass", gear = "adviceGear", chains = "adviceChains",
    reputation = "adviceRep" }

function DashAdvice.Blocks(page)
    local data = ns.Tally.Get() or {}
    local lists, now = data.advice or {}, Level()
    local log = ns.LogCheck.Get(data.regions)
    local blocks = { { key = "dungeons", caption = L.logDungeons, entries = Dungeons(log.dungeons, page.actions.region) } }
    for _, kind in ipairs(KINDS) do
        local list = kind == "gear" and ns.Advice.Gear() or lists[kind]
        local entries = Entries(kind, list, now)
        if kind == "gear" and not list and ns.Boost.Available() then
            entries = { { icon = ICONS.gear, title = L.adviceBoostStart, reason = L.adviceBoostHint,
                action = page.actions.boost, tip = { title = L.adviceBoostStart, lines = { L.adviceBoostHint } } } }
        end
        blocks[#blocks + 1] = { key = kind, caption = L[TITLES[kind]], entries = entries }
    end
    blocks[#blocks + 1] = { key = "grey", caption = L.logGrey, entries = Log(log.grey, "grey") }
    blocks[#blocks + 1] = { key = "hard", caption = L.logHard, entries = Log(log.hard, "hard") }
    return blocks
end

function DashAdvice.Render(page, width)
    return ns.Dashboard.Blocks(page, "advice", L.secAdvice, DashAdvice.Blocks(page), width, 0)
end
