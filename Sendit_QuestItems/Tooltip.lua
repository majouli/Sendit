-- Item tooltip lines for carried quest items. The count is across bags, never per stack.
local _, ns = ...
local L, Safe = ns.L, Sendit.Safe
local status = { active = "questActive", done = "questDone", pending = "questOpen", repeatable = "questRepeat" }

local function Add(tip, text, tone)
    local r, g, b = Sendit.Theme.Color(tone)
    tip:AddLine(text, r, g, b, true)
end

function ns.Describe(tip, result)
    local reason = result.reason
    local cross = reason == "done"
    local title = cross and "×  " or reason == "extra" and "+  " or ""
    tip:AddLine(" ")
    Add(tip, title .. "Sendit · " .. L[reason], cross and "danger" or "warning")
    if result.extra then
        Add(tip, L.counts:format(result.total, result.need, result.extra), "star")
    elseif result.total > 0 then
        Add(tip, L.total:format(result.total), "star")
    end
    local shown = 0
    for _, done in ipairs({ false, true }) do
        for _, q in ipairs(result.quests) do
            if (q.state == "done") == done and shown < 6 then
                local text = q.need and L.questNeeded:format(q.name, q.need)
                    or L[status[q.state] or "questUnknown"]:format(q.name)
                Add(tip, text, done and "success" or "star")
                shown = shown + 1
            end
        end
    end
    if #result.quests > shown then Add(tip, L.more:format(#result.quests - shown), "star") end
end

local function OnItem(tip, data)
    if ns.disabled or not tip or not tip.AddLine then return end
    data = Safe.Plain(data, "table")
    local id = data and Safe.Plain(data.id, "number")
    if not id then
        local _, link = Safe.Call(tip.GetItem, tip)
        link = Safe.Plain(link, "string")
        id = link and tonumber(link:match("item:(%d+)"))
    end
    local result = ns.Result(id)
    if result then ns.Describe(tip, result) end
end

if TooltipDataProcessor and Enum and Enum.TooltipDataType then
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, OnItem)
end
