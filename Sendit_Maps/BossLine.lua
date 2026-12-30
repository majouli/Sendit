--[[
  BossLine: which boss is next and the others after it, for the boss bar under the compact map (BossBar, BossList).
  The next boss: the one the way leads to; else a living one the player stands within NEAR yards of (the group is at
  it); else the run's next (RunGoal) where a run is picked; else the nearest living one; else the first in the kill
  order. Rares left out. A boss no walk from the player's spot reaches (Reachable) has no yards and sorts last.
  BossLine.Of(id) -> { next = entry | nil, after = { entry... } (living, nearest first), done = { entry... }, all = { entry... } }
    entry: npc, info (dungeons service), leg (in the run picked) | nil, yards (Reach) | nil, sort (kill order), wing,
    off (out of reach) | nil
  BossLine.Leads(id, entry) -> the way shown leads to it;  BossLine.Dead(id, entry);  BossLine.Nearer(a, b) the sort;
  BossLine.Info(npc) -> the dungeons service's boss | nil
]]
local _, ns = ...
local BossLine = {}
ns.BossLine = BossLine

local NEAR = 40  -- yards: standing this near a living boss, the group is at it

function BossLine.Info(npc)
    local svc = Sendit.Service("dungeons")
    return svc and svc.Boss and svc.Boss(npc) or nil
end

function BossLine.Dead(id, e) return ns.Kills.Killed(id, e.info.enc, e.npc) == true end

function BossLine.Leads(id, e)
    local g = ns.Nav.Goal()
    return e ~= nil and g ~= nil and g.id == id and g.npc == e.npc
end

-- nearest first; without yards by the kill order, after the measured; the ones out of reach last
function BossLine.Nearer(a, b)
    if (a.off ~= nil) ~= (b.off ~= nil) then return b.off ~= nil end
    if (a.yards ~= nil) ~= (b.yards ~= nil) then return a.yards ~= nil end
    if a.yards and a.yards ~= b.yards then return a.yards < b.yards end
    if a.sort ~= b.sort then return a.sort < b.sort end
    return a.npc < b.npc
end

-- every boss of the instance once
local function All(id)
    local t, run = ns.TourBar.Picked(id), {}
    for k, npc in ipairs(t and ns.RunPlan.Stops(id, t) or {}) do run[npc] = k end
    local kill, reach, list, seen = ns.BossOrder.Of(id) or {}, ns.Reach.Of(id) or {}, {}, {}
    for _, b in ipairs(ns.Spots.Of(id, "boss") or {}) do
        local info = BossLine.Info(b.npc)
        if info and not info.rare and not seen[b.npc] then
            seen[b.npc] = true
            local wing = info.dungeon and (info.dungeon:match("%((.-)%)%s*$") or info.dungeon) or ""
            local off = ns.Reachable.Off(id, b.npc)
            list[#list + 1] = { npc = b.npc, info = info, leg = run[b.npc], yards = not off and reach[b.npc] or nil,
                sort = kill[b.npc] or 999, wing = wing, off = off }
        end
    end
    return list
end

function BossLine.Of(id)
    local out = { after = {}, done = {}, all = All(id) }
    local living = {}
    for _, e in ipairs(out.all) do
        if BossLine.Dead(id, e) then out.done[#out.done + 1] = e else living[#living + 1] = e end
    end
    table.sort(living, BossLine.Nearer)
    local pick
    for _, e in ipairs(living) do if BossLine.Leads(id, e) then pick = e end end
    if not pick and living[1] and living[1].yards and living[1].yards <= NEAR then pick = living[1] end
    if not pick then
        local run = ns.RunGoal.Next(id)
        for _, e in ipairs(living) do if e.npc == run then pick = e end end
    end
    out.next = pick or living[1]
    for _, e in ipairs(living) do if e ~= out.next then out.after[#out.after + 1] = e end end
    return out
end
