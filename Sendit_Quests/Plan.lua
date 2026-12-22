--[[
  Plan: a chain read backwards from its goal - what a view counts and sums is the way to that goal, not every
  quest linked to it (alternative starts, other branches, helpers stay out).
  Plan.Goal(id) -> goal: an end of the way this quest is on (no quest of this character's follows it), the nearest
    one not done first, else the nearest.
  Plan.Path(goal) -> rows { { id = }, ... } (first step first), branch: the steps the goal needs - every "all"
    prerequisite, of "any" the one taken (done, in the log, implied), else the first that counts (branch = true when
    that was a choice among several).
]]
local _, ns = ...
local Plan = {}
ns.Plan = Plan

local function Taken(id)
    local s = ns.Progress.State(id)
    return s == "done" or s == "active" or ns.Eligibility.Implied(id)
end

local function Next(id)
    local out = {}
    for _, key in ipairs(ns.Database.Links(id, "after")) do
        if ns.quests[key] and ns.Eligibility.Counts(key) then out[#out + 1] = key end
    end
    return out
end

function Plan.Goal(id)
    local seen, queue, pos, first = { [id] = true }, { id }, 1, nil
    while pos <= #queue do
        local current = queue[pos]
        pos = pos + 1
        local after = Next(current)
        if #after == 0 then
            if not Taken(current) or ns.Progress.State(current) == "active" then return current end
            first = first or current
        end
        for _, key in ipairs(after) do
            if not seen[key] then seen[key], queue[#queue + 1] = true, key end
        end
    end
    return first or id
end

function Plan.Path(goal)
    local seen, rows, branch = {}, {}, false
    local function Visit(id)
        if seen[id] or not ns.quests[id] then return end
        seen[id] = true
        local pre = ns.Database.Prerequisites(id)
        for _, p in ipairs(pre.all) do
            if Taken(p) or ns.Eligibility.Counts(p) then Visit(p) end
        end
        local pick
        for _, p in ipairs(pre.any) do
            if Taken(p) then pick = p break end
        end
        if not pick then
            local choices = 0
            for _, p in ipairs(pre.any) do
                if ns.Eligibility.Counts(p) then
                    pick, choices = pick or p, choices + 1
                end
            end
            branch = branch or choices > 1
        end
        if pick then Visit(pick) end
        rows[#rows + 1] = { id = id }
    end
    Visit(goal)
    return rows, branch
end
