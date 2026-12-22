--[[ Check: all known uses of a bag item must agree before it can have a mark.
  Check(stock) returns a reason, named quests, total in bags and any verified surplus. ]]
local _, ns = ...
local Safe = Sendit.Safe
local Plain, Call = Safe.Plain, Safe.Call

-- Forever's objective rows can lack an item ID. Never associate them by position or by substring.
local function NamesItem(row, id, name)
    local key = row.itemID
    if Safe.IsSecret(key) then return false end
    if key ~= nil then return key == id end
    if not name or name == "" then return false end
    local text = Plain(row.text, "string")
    if not text then return false end
    text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    text = text:gsub("^%s*%d+%s*/%s*%d+[%s:]*", ""):gsub("[%s:]*%d+%s*/%s*%d+%s*$", "")
    return text == name
end

local function Quantity(qid, stock)
    local rows = Plain(Call(C_QuestLog.GetQuestObjectives, qid), "table")
    if not rows then return end
    local need
    for _, row in ipairs(rows) do
        if not Plain(row, "table") then return end
        if Plain(row.type, "string") == "item" and NamesItem(row, stock.id, stock.name) then
            local required = Plain(row.numRequired, "number")
            local got = Plain(row.numFulfilled, "number")
            if need or not required or required <= 0 or required % 1 ~= 0 or not got then return end
            if got < math.min(stock.total, required) then return end
            need = required
        end
    end
    return need
end

local function Quest(quests, id, stock, collect)
    local api = C_QuestLog or {}
    local state = quests.State(id)
    local active = Safe.Bool(Call(api.IsOnQuest, id))
    local repeats = Safe.Bool(Call(api.IsRepeatableQuest, id))
    local q = { name = quests.Name(id) or ("#" .. id), id = id, state = state }
    if ns.repeatable[id] or repeats then
        q.state = "repeatable"
    elseif state == "active" or active then
        q.state = "active"
        if collect and repeats == false then q.need = Quantity(id, stock) end
    elseif state == "done" and (active ~= false or repeats ~= false) then
        q.state = "unknown"
    end
    return q
end

function ns.Check(stock)
    local quests = Sendit.Service("quests")
    if ns.disabled or not (quests and quests.State and quests.Name and quests.ItemObjectives) then return end
    local refs = ns.links[stock.id]
    local result = { total = stock.total, quests = {}, need = 0, reason = "unknown" }
    if not refs then return result end
    local seen, collect, ids = {}, {}, {}
    local function Include(id)
        if id and not seen[id] then
            seen[id] = true
            ids[#ids + 1] = id
        end
    end
    for _, id in ipairs(quests.ItemObjectives(stock.id) or {}) do
        collect[id] = true
        Include(id)
    end
    for _, id in ipairs(refs) do Include(id) end
    Include(stock.quest)
    local blocked, active
    for _, id in ipairs(ids) do
        local q = Quest(quests, id, stock, collect[id])
        result.quests[#result.quests + 1] = q
        if q.state == "active" then active = true end
        if q.need then
            result.need = result.need + q.need
        elseif q.state ~= "done" then
            blocked = true
        end
    end
    if #ids == 0 or stock.unknown or (stock.active and not active) then return result end
    if not refs[0] or stock.protected then
        result.reason = "protected"
    elseif blocked then
        result.reason = "keep"
    elseif active then
        result.extra = math.max(0, stock.total - result.need)
        result.reason = result.extra > 0 and "extra" or "needed"
    else
        result.reason = "done"
    end
    return result
end
