--[[
  DashAdvice: the advice tab - Advice's lists (keys, gear while the boost runs, reputation) and the quest log's
  grey and too hard quests, each block a caption and its rows; empty blocks stay out. The boost itself starts from
  the header's chip only; instances for the level are on the start page (DashHome).
  Click: the chain at its next step; right click: the quest menu.
  DashAdvice.Blocks(page) -> blocks;  DashAdvice.Render(page, width, data) -> height
]]
local _, ns = ...
local S, L, DB = ns.Style, ns.L, ns.Database
local DashAdvice = {}
ns.DashAdvice = DashAdvice
local ICONS = {
    keys = "Interface\\Icons\\INV_Misc_Key_03", gear = "Interface\\Icons\\INV_Chest_Plate06",
    reputation = "Interface\\Icons\\INV_Misc_Note_02",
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

local KINDS = { "keys", "gear", "reputation" }
local TITLES = { keys = "adviceKeys", gear = "adviceGear", reputation = "adviceRep" }

function DashAdvice.Blocks(page)
    local data = ns.Tally.Get() or {}
    local lists, now = data.advice or {}, Level()
    local log = ns.LogCheck.Get(data.regions)
    local blocks = {}
    for _, kind in ipairs(KINDS) do
        local list = kind == "gear" and ns.Advice.Gear() or lists[kind]
        local entries = Entries(kind, list, now)
        blocks[#blocks + 1] = { key = kind, caption = L[TITLES[kind]], entries = entries }
    end
    blocks[#blocks + 1] = { key = "grey", caption = L.logGrey, entries = Log(log.grey, "grey") }
    blocks[#blocks + 1] = { key = "hard", caption = L.logHard, entries = Log(log.hard, "hard") }
    return blocks
end

function DashAdvice.Render(page, width)
    return ns.Dashboard.Blocks(page, "advice", L.secAdvice, DashAdvice.Blocks(page), width, 0)
end
