--[[
  Tally: the overview's figures, built in the background and then kept by deltas.
  First use: one pass over this character's quests (balance and reputation, regions, advice), a slice of at most
  BUDGET ms per frame. Afterwards only changes: a turn-in adds itself to the balance (Stats.Add, no pass), an
  accepted / abandoned / turned-in quest marks regions and advice for one more background pass. Nothing runs
  while nobody looks (Start comes from the dashboard).
  Tally.Get() -> { totals, factions, regions, advice } | nil (not built yet)
  Tally.Busy() -> done, total while a pass runs, else nil;  Tally.Start();  Tally.Step() (builders, per quest)
  Tally.OnChange(fn) (a pass finished or a delta came in);  Tally.Finish() (runs a pass to its end: tests)
  Tally.Reset() (everything built again: other quest data in tests)
]]
local _, ns = ...
local Tally = {}
ns.Tally = Tally
local BUDGET, CHECK = 4, 25  -- ms per frame; quests between clock reads
local data, dirty = nil, { stats = true, rest = true }
local job ---@type thread?
local done, total, steps, began = 0, 0, 0, 0
local listeners = {}
local clock = debugprofilestop or function() return 0 end  -- the test runtime has none: no slicing there
local runner = CreateFrame("Frame")
runner:Hide()

function Tally.OnChange(fn) listeners[#listeners + 1] = fn end

local function Changed()
    for _, fn in ipairs(listeners) do fn() end
end

-- a builder's quest: counts progress and gives the frame back when the slice is used up
function Tally.Step()
    done, steps = done + 1, steps + 1
    if steps >= CHECK and job and coroutine.running() == job then
        steps = 0
        if clock() - began > BUDGET then coroutine.yield() end
    end
end

local function Pass()
    local mine = ns.Stats.Mine()
    local stats, rest = dirty.stats or not data, dirty.rest or not data
    dirty.stats, dirty.rest = false, false
    done, total = 0, #mine * ((stats and 1 or 0) + (rest and 2 or 0))
    local built = data and { totals = data.totals, factions = data.factions, regions = data.regions,
        advice = data.advice } or {}
    if stats then built.totals, built.factions = ns.Stats.Build() end
    if rest then
        built.regions = ns.Regions.List()
        built.advice = ns.Advice.Build(built.factions)
    end
    data = built
end

local function Resume()
    local co = job
    if not co then return end
    began = clock()
    local ok, err = coroutine.resume(co)
    if not ok then
        job = nil
        runner:Hide()
        error(err)
    end
    if coroutine.status(co) == "dead" then
        job = nil
        runner:Hide()
        if dirty.stats or dirty.rest then Tally.Start() else Changed() end
    end
end

runner:SetScript("OnUpdate", Resume)

function Tally.Start()
    if job or (data and not dirty.stats and not dirty.rest) then return end
    job = coroutine.create(Pass)
    runner:Show()
    Changed()
end

function Tally.Finish()
    while job do Resume() end
end

function Tally.Get() return data end

function Tally.Reset()
    data, job = nil, nil
    dirty.stats, dirty.rest = true, true
    runner:Hide()
end

function Tally.Busy()
    if not job then return nil end
    return done, math.max(1, total)
end

ns.Ledger.OnTurnIn(function(id, entry)
    if data and data.totals then ns.Stats.Add(data.totals, id, entry) end
    if job then dirty.stats = true end  -- the pass running may have counted past it: one more counts it
    dirty.rest = true
    Changed()
end)

local events = CreateFrame("Frame")
for _, e in ipairs({ "QUEST_ACCEPTED", "QUEST_REMOVED", "PLAYER_LEVEL_UP" }) do events:RegisterEvent(e) end
events:SetScript("OnEvent", function(_, event)
    dirty.rest = true
    if event == "PLAYER_LEVEL_UP" then dirty.stats = true end
    Changed()
end)
