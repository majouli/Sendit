--[[
  Suggest: with no run picked (TourBar) and no goal of the player's own in the instance they are in, the way leads to
  a suggestion - the nearest living boss a walk from the player reaches (BossLine's order: Reach's yards, else the
  kill order; one earlier in the kill order wins when at most SLACK further: the order groups play; never a rare or optional boss, BossTally.Due, nor one out of reach, Reachable; TourRules: no summoned or
  event boss, the bosses one needs dead first, a wing's last boss last). Nav marks it suggested:
  the boss bar names it "Next: <boss>", the way is drawn quieter. It is chosen again after each kill, when its boss
  falls out of reach and once better yards come (the kill order, then Reach's); a click on its card takes it as the
  player's own goal (Nav.Take), its close button drops it until the next kill - as does any end of the goal (reached,
  its ring clicked). A run picked or a goal the player sets replaces it; it never sets a waypoint, and waits for the
  instance's floors (Route.Ready: never a decode at once).
  Suggest.Of(id) -> npc of the boss to suggest there, how sure (0 no order yet, 1 the kill order, 2 Reach's yards) | nil
  Suggest.Dismiss() drops the suggestion until the next kill
]]
local _, ns = ...
local Suggest = {}
ns.Suggest = Suggest

local SLACK, SLACK_YARDS = 0.25, 40  -- a boss earlier in the kill order wins when at most this much further

local quiet   -- the goal ended or the player dropped it: no suggestion until the next kill, pick or visit
local sure    -- how sure the suggestion shown was chosen (Suggest.Of)
local ending  -- Nav.Clear from here: not the player's doing

local function Killed(id, npc, info) return ns.Kills.Killed(id, info and info.enc, npc) == true end

-- the bosses to suggest: still needed (BossTally.Due), in reach, no summoned or event boss, the ones they need dead
-- first dead (TourRules), a wing's last boss only once the rest of its wing is down
local function Candidates(id)
    local out, open = {}, {}
    for _, e in ipairs(ns.BossLine.Of(id).all) do
        local rule = ns.TourRules[e.npc] or {}
        local ready = not e.off and not rule.skip
            and ns.BossTally.Due(id, e.npc, function(npc, info) return Killed(id, npc, info) end)
        for _, need in ipairs(ready and rule.after or {}) do ready = ready and Killed(id, need, ns.BossLine.Info(need)) end
        if ready then
            out[#out + 1] = e
            if not rule.final then open[e.info.id or 0] = true end
        end
    end
    for i = #out, 1, -1 do
        if (ns.TourRules[out[i].npc] or {}).final and open[out[i].info.id or 0] then table.remove(out, i) end
    end
    return out
end

function Suggest.Of(id)
    local list, best = Candidates(id), nil
    for _, e in ipairs(list) do
        if not best or ns.BossLine.Nearer(e, best) then best = e end
    end
    if not best then return nil end
    if best.yards then  -- the first in the kill order about as near as the nearest: groups go there first
        local most = best.yards * (1 + SLACK) + SLACK_YARDS
        for _, e in ipairs(list) do
            if e.yards and e.yards <= most and e.sort < best.sort then best = e end
        end
    end
    return best.npc, best.yards and 2 or (ns.BossOrder.Walks(id) and 1 or 0)
end

local function Still(id, npc)
    for _, e in ipairs(Candidates(id)) do
        if e.npc == npc then return true end
    end
end

local function End()
    ending = true
    ns.Nav.Clear()
    ending = false
end

-- again: choose anew even while the suggestion shown still stands (a kill, better yards)
local function Update(again)
    local id = ns.Catalog.Here()
    local g = ns.Nav.Goal()
    local ours = g and g.suggested  -- only a suggestion is marked so
    local free = id and not ns.Caves.Is(id) and not ns.TourBar.Picked(id) and (ns.Spots.Of(id, "boss") or {})[1] ~= nil
    ns.Reach.Want("suggest", free and not quiet or false)
    if g and not ours and g.id == id then return end  -- the player's own goal or the run's
    if not free or quiet or not ns.Route.Ready(id) then
        if ours then End() end
        return
    end
    if ours and g.id == id and not again and Still(id, g.npc) then return end
    local npc, how = Suggest.Of(id)
    if not npc then
        if ours then End() end
        return
    end
    sure = how
    if ours and g.id == id and g.npc == npc then return end
    ns.Trace("suggest", id, npc, how)
    ns.Nav.ToBoss(id, npc, true)
end

-- better yards than the suggestion shown was chosen by: choose again
local function Better(how)
    local g = ns.Nav.Goal()
    if g and g.suggested and (sure or 0) < how then return Update(true) end
    if not g then Update(false) end
end

function Suggest.Dismiss()
    quiet = true
    local g = ns.Nav.Goal()
    if g and g.suggested then End() end
    Update(false)
end

ns.Kills.OnChange(function() quiet = false; Update(true) end)
ns.TourBar.OnPick(function() quiet = false; Update(true) end)
ns.Tracker.OnRun(function() quiet = false; Update(true) end)
ns.Reachable.OnChange(function() Update(false) end)
ns.Route.OnWarm(function(id) if id == ns.Catalog.Here() then Update(false) end end)
ns.BossOrder.OnChange(function(id) if id == ns.Catalog.Here() then Better(1) end end)
ns.Reach.OnChange(function(id) if id == ns.Catalog.Here() then Better(2) end end)
ns.Nav.OnChange(function()
    if not ending and not ns.Nav.Goal() then quiet = true end  -- the goal ended (reached, dropped): wait for the next kill
end)
