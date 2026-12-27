--[[
  Guide: follow a chain - the player's own way to its goal (Plan), every known step in order: pick up (kind "g";
  a quest begun by an item: "i", no place), objective, turn in; one place that ends a quest and starts the next is
  one step. Left out: quests behind the player (done,
  implied, or needed by a quest done or in the log), other race / class, quests locked by a done alternative,
  objectives without a known place.
  With Shortest Path Forever: the steps go to ShortestPathForever.API.NavigateRoute as one itinerary
  (questID / handins), re-sent when quest events change them. Without it: our map pin, moved on.
  Guide.Steps(id) -> { { place, title, actions = { { kind, quest } } } }
  Guide.Start(id) -> notice text;  Guide.Stop();  Guide.Following();  Guide.UsesSPF()
]]
local _, ns = ...
local Guide = {}
ns.Guide = Guide

local OWNER = "Sendit Quests"
local MAX_STOPS = 64  -- Shortest Path Forever's limit per itinerary
local following, viaSPF, sent

local Read = ns.Read

local function Complete(id)
    local api = C_QuestLog
    return api ~= nil and Read(api.IsComplete, id) == true
end

local function Same(a, b)
    return a ~= nil and b ~= nil and a[1] == b[1] and a[2] == b[2] and a[3] == b[3]
end

local VERB = { g = "stepPickUp", t = "stepObjective", f = "stepTurnIn" }

local function ItemName(item)
    local name = C_Item and Read(C_Item.GetItemNameByID, item)
    return type(name) == "string" and name ~= "" and name or ns.L.stepItemUnknown
end

local function Title(step)
    local parts = {}
    for _, a in ipairs(step.actions) do
        local q = ns.quests[a.quest]
        parts[#parts + 1] = a.kind == "i" and ns.L.stepItem:format(ns.Database.Name(a.quest), ItemName(q.startItem))
            or ns.L[VERB[a.kind]]:format(ns.Database.Name(a.quest))
    end
    return table.concat(parts, ", ")
end

function Guide.Steps(id)
    local steps = {}
    local function Add(kind, quest)
        local spot = ns.Track.Places(quest)[kind]
        if kind == "t" and not spot then return end
        local last = steps[#steps]
        if last and spot and Same(last.place, spot) then
            last.actions[#last.actions + 1] = { kind = kind, quest = quest }
        else
            steps[#steps + 1] = { place = spot, actions = { { kind = kind, quest = quest } } }
        end
    end
    local rows = ns.Plan.Path(ns.Plan.Goal(id))
    local behind = {}
    for i = #rows, 1, -1 do  -- from the goal back: what a taken or passed quest needs lies behind
        local sid = rows[i].id
        local state = ns.Progress.State(sid)
        behind[sid] = behind[sid] or state == "done" or ns.Eligibility.Implied(sid)
        if behind[sid] or state == "active" then
            local pre = ns.Database.Prerequisites(sid)
            for _, list in ipairs({ pre.all, pre.any }) do
                for _, p in ipairs(list) do behind[p] = true end
            end
        end
    end
    for _, row in ipairs(rows) do
        local sid = row.id
        if not behind[sid] and ns.Eligibility.Counts(sid) then
            if ns.Progress.State(sid) ~= "active" then Add(ns.quests[sid].startItem and "i" or "g", sid) end
            if not Complete(sid) then Add("t", sid) end
            Add("f", sid)
        end
    end
    for _, step in ipairs(steps) do step.title = Title(step) end
    return steps
end

local function SPF()
    local spf = _G["ShortestPathForever"]
    local api = type(spf) == "table" and spf.API
    return type(api) == "table" and type(api.NavigateRoute) == "function" and api or nil
end

local function Signature(stops)
    local parts = {}
    for _, s in ipairs(stops) do
        parts[#parts + 1] = table.concat({ s.map, s.x, s.y, s.questID or 0, table.concat(s.handins or {}, "+") }, ":")
    end
    return table.concat(parts, "|")
end

local function Stops(steps)
    local stops = {}
    for _, step in ipairs(steps) do
        if step.place and #stops < MAX_STOPS then
            local stop = { map = step.place[1], x = step.place[2], y = step.place[3], title = step.title }
            for _, a in ipairs(step.actions) do
                if a.kind == "g" and not stop.questID then stop.questID = a.quest end
                if a.kind == "f" then
                    stop.handins = stop.handins or {}
                    stop.handins[#stop.handins + 1] = a.quest
                end
            end
            stops[#stops + 1] = stop
        end
    end
    return stops
end

-- our pin on the first step with a place; the map opens only on Start
local function PinFirst(steps, open)
    for _, step in ipairs(steps) do
        if step.place then
            local a = step.actions[1]
            ns.MapPin.Set(step.place[1], step.place[2], step.place[3], a.quest, a.kind)
            if open then ns.MapPin.Show() end
            return true
        end
    end
    return false
end

function Guide.Start(id)
    local L = ns.L
    local steps = Guide.Steps(id)
    following, viaSPF = nil, false
    if #steps == 0 then return L.trackDone end
    following = id
    local api = SPF()
    if api then
        local stops = Stops(steps)
        if #stops > 0 then
            local ok, started = pcall(api.NavigateRoute, OWNER, stops)
            if ok and started then
                viaSPF, sent = true, Signature(stops)
                return L.guideSPF:format(#stops)
            end
        end
    end
    if PinFirst(steps, true) then return L.guideOwn:format(#steps) end
    return L.guideNoPlace
end

function Guide.Stop()
    if viaSPF then
        local api = SPF()
        if api and type(api.Cancel) == "function" then pcall(api.Cancel, OWNER) end
    end
    following, viaSPF, sent = nil, false, nil
    ns.MapPin.Clear()
end

function Guide.Following() return following end
function Guide.UsesSPF() return viaSPF == true end

local events = CreateFrame("Frame")
for _, e in ipairs({ "QUEST_ACCEPTED", "QUEST_TURNED_IN", "QUEST_LOG_UPDATE" }) do events:RegisterEvent(e) end
events:SetScript("OnEvent", function()
    if not following then return end
    ns.Progress.Invalidate()
    local steps = Guide.Steps(following)
    if viaSPF then
        local api, stops = SPF(), Stops(steps)
        if #stops == 0 then
            Guide.Stop()
        elseif api and Signature(stops) ~= sent then
            local ok, started = pcall(api.NavigateRoute, OWNER, stops)
            if ok and started then sent = Signature(stops) end
        end
        if ns.LogRoute then ns.LogRoute.Refresh() end
        return
    end
    if #steps == 0 then
        following = nil
        ns.MapPin.Clear()
        return
    end
    local first = steps[1]
    local target = ns.MapPin.Get()
    if first.place and not (target and target.map == first.place[1] and target.x == first.place[2]
        and target.y == first.place[3]) then
        PinFirst(steps)
    end
end)
