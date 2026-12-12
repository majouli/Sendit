--[[
  RunPlan: the player's changes to the run picked (TourBar), for this run of an instance - kept in the run's record
  (Kills: run.skip = { [npc] = true }, run.order = { tour = run key, npc, ... }), so a new run starts as measured.
    skipped  the run leaves the boss out (no leg, never the goal)
    order    the bosses in the player's order; a move keeps the slots of the bosses killed or skipped and refills the
             others (the bosses still to do) in their new order
  RunPlan.Stops(id, run) -> { npc, ... } the run's stops in the player's order (run.stops when unchanged)
  RunPlan.Skipped(id, npc) -> true | nil;  RunPlan.Skip(id, npc, on)
  RunPlan.Move(id, run, ahead) ahead: the bosses still to do in their new order;  RunPlan.Moved(id, run) -> the order
    is the player's;  RunPlan.Reset(id) the measured order again;  RunPlan.OnChange(fn(id)) after a change
]]
local _, ns = ...
local RunPlan = {}
ns.RunPlan = RunPlan

local listeners = {}

local function Tell(id)
    for _, fn in ipairs(listeners) do
        local ok, err = pcall(fn, id)
        if not ok and geterrorhandler then geterrorhandler()(err) end
    end
end

-- the player's order for this run, when it still holds exactly the run's bosses
local function Saved(id, t)
    local run = ns.Kills.Peek(id)
    local o = run and type(run.order) == "table" and run.order
    if not (o and o.tour == ns.TourBar.Key(t) and #o == #t.stops) then return nil end
    local want = {}
    for _, npc in ipairs(t.stops) do want[npc] = true end
    for _, npc in ipairs(o) do
        if not want[npc] then return nil end
        want[npc] = nil
    end
    return o
end

function RunPlan.Stops(id, t)
    local o = Saved(id, t)
    if not o then return t.stops end
    local out = {}
    for i, npc in ipairs(o) do out[i] = npc end
    return out
end

function RunPlan.Moved(id, t) return Saved(id, t) ~= nil end

function RunPlan.Skipped(id, npc)
    local run = id and npc and ns.Kills.Peek(id)
    return run and type(run.skip) == "table" and run.skip[npc] == true or nil
end

function RunPlan.Skip(id, npc, on)
    if type(id) ~= "number" or not npc or (RunPlan.Skipped(id, npc) or false) == (on == true) then return end
    local run = ns.Kills.Own(id)
    run.skip = type(run.skip) == "table" and run.skip or {}
    run.skip[npc] = on == true or nil
    ns.Trace("run skip", id, npc, on == true)
    Tell(id)
end

-- ahead: the bosses still to do in their new order; they fill the slots the bosses still to do hold now
function RunPlan.Move(id, t, ahead)
    local stops, isAhead = RunPlan.Stops(id, t), {}
    for _, npc in ipairs(ahead) do isAhead[npc] = true end
    local out, n = { tour = ns.TourBar.Key(t) }, 0
    for i, npc in ipairs(stops) do
        if isAhead[npc] then
            n = n + 1
            out[i] = ahead[n]
        else
            out[i] = npc
        end
    end
    if n ~= #ahead then return end  -- not the run's bosses
    local same = true
    for i, npc in ipairs(out) do same = same and npc == stops[i] end
    if same then return end
    ns.Kills.Own(id).order = out
    ns.Trace("run order", id, table.concat(out, " "))
    Tell(id)
end

function RunPlan.Reset(id)
    local run = ns.Kills.Peek(id)
    if not (run and run.order) then return end
    run.order = nil
    ns.Trace("run order reset", id)
    Tell(id)
end

function RunPlan.OnChange(fn) listeners[#listeners + 1] = fn end
