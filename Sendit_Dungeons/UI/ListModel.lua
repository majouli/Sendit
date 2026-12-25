--[[
  ListModel: what the browser's list holds, no frames - the dungeons of the search and filter in their order (level
  order; the filter "forme": what a run gives this character first, ForMe.Order, the rest only while it rates; else
  with the boost the upgrades first, biggest first, then the other dungeons for your level - while it still rates every
  dungeon of the filter stays; else with sets the dungeons with set pieces, most first), the picked dungeon, whether
  its bosses are open under it (one open at a time), the picked boss, the keyboard cursor and the list's entries (every
  dungeon, the open one's bosses right under it; a picked dungeon the filter hides stays on top) with where each starts.
  Model.Search(text, keep) (keep: the picked dungeon stays even when filtered out; a new search opens the picked one)
  Model.Pick(id) (picks and opens);  Model.Toggle(id) -> true when newly picked (a click: the picked one folds/unfolds)
  Model.SetOpen(on);  Model.PickBoss(index);  Model.Picked() -> d;  Model.Restore() -> the saved list scroll
  Model.Entries() -> height (fills Model.entries / Model.tops, entry = { d, h } or { d, boss, index, h })
  Model.RowHeight();  Model.Find(id, boss) -> entry index;  Model.Move(delta) / Cursor() -> entry index (keyboard)
  Model.Pinned(top) -> the picked dungeon's entry index while its bosses are in view below a scrolled-away row
  Model.Title() -> list caption;  Model.Empty() -> text
  Model.Filter() -> the list filter key (State filter, checked)
  Fields: results, boosted, entries, tops; picked, open, boss, cursor = { id, boss }, query are State's keys dungeon,
  open, boss, cursor, query (read and written through, kept for the callers until they use State)
  Account (module db): picked, open (the list's state across sessions, State.Save), listScroll (ListPane writes it)
]]
local _, ns = ...
local L, DB, S, State = ns.L, ns.Database, ns.Style, ns.State
local Model = { results = {}, entries = {}, tops = {}, boosted = 0 }
ns.ListModel = Model
local BOSS_GAP, BLOCK_GAP = 2, 6
local FIELDS = { picked = "dungeon", open = "open", boss = "boss", cursor = "cursor", query = "query" }
setmetatable(Model, {
    __index = function(_, k) if FIELDS[k] then return State.Get(FIELDS[k]) end end,
    __newindex = function(t, k, v) if FIELDS[k] then State.Set(FIELDS[k], v) else rawset(t, k, v) end end,
})

local Save = State.Save
local KEYS = { all = true, fits = true, dungeons = true, raids = true, forme = true }

function Model.Filter()
    local key = State.Get("filter")
    return KEYS[key] and key or "all"
end

function Model.Picked() return Model.picked and DB.Get(Model.picked) end

function Model.Pick(id) ns.Router.Pick(id) end

function Model.Toggle(id)
    if id ~= Model.picked then Model.Pick(id) return true end
    Model.SetOpen(not Model.open)
    return false
end

function Model.SetOpen(on)
    State.Set("open", on and true or false)
    Save()
end

function Model.PickBoss(index) State.Set("boss", index) end

function Model.Restore()
    local db = ns.module.db or {}
    if db.picked and DB.Get(db.picked) then
        State.Set({ dungeon = db.picked, open = db.open ~= false })
        ns.Boost.Prefer(db.picked)
    end
    return tonumber(db.listScroll) or 0
end

-- a row has two lines, the boost or set count in place of its kind line
function Model.RowHeight() return S.size.row end

function Model.Entries()
    local entries, tops = {}, {}
    Model.entries, Model.tops = entries, tops
    local y, rowH = 0, Model.RowHeight()
    local list, listed = Model.results, false
    for _, d in ipairs(list) do listed = listed or d.id == Model.picked end
    local picked = Model.Picked()
    if picked and not listed then
        list = { picked }
        for _, d in ipairs(Model.results) do list[#list + 1] = d end
    end
    for _, d in ipairs(list) do
        entries[#entries + 1], tops[#entries + 1] = { d = d, h = rowH }, y
        y = y + rowH + S.size.rowGap
        if d.id == Model.picked and Model.open and #d.bosses > 0 then
            for i, boss in ipairs(d.bosses) do
                entries[#entries + 1], tops[#entries + 1] = { d = d, boss = boss, index = i, h = ns.BossNav.HEIGHT }, y
                y = y + ns.BossNav.HEIGHT + BOSS_GAP
            end
            y = y + BLOCK_GAP
        end
    end
    return y
end

function Model.Find(id, boss)
    for i, e in ipairs(Model.entries) do
        if e.d.id == id and e.index == boss then return i end
    end
end

function Model.Cursor()
    local c = Model.cursor
    return c and Model.Find(c.id, c.boss)
end

-- the cursor one visible row on (without one it starts at the picked boss or dungeon)
function Model.Move(delta)
    local n = #Model.entries
    if n == 0 then Model.cursor = nil return nil end
    local at = Model.Cursor() or (Model.picked and (Model.Find(Model.picked, Model.boss) or Model.Find(Model.picked)))
    local i = at and math.max(1, math.min(n, at + delta)) or 1
    local e = Model.entries[i]
    Model.cursor = { id = e.d.id, boss = e.index }
    return i
end

function Model.Pinned(top)
    local at = Model.picked and Model.open and Model.Find(Model.picked)
    if not at or Model.tops[at] >= top then return nil end
    local last = at
    while Model.entries[last + 1] and Model.entries[last + 1].boss do last = last + 1 end
    if last == at then return nil end
    local bottom = Model.tops[last] + Model.entries[last].h
    return bottom > top + Model.entries[at].h and at or nil
end

local function SetOrder(results)
    local out = {}
    for _, d in ipairs(results) do if ns.Sets.Count(d) > 0 then out[#out + 1] = d end end
    table.sort(out, function(a, b)
        local x, y = ns.Sets.Count(a), ns.Sets.Count(b)
        if x ~= y then return x > y end
        return a.min < b.min
    end)
    return out
end

local function BoostOrder(results, level)
    local out, rest = {}, {}
    local rating = select(3, ns.Boost.Progress())
    for _, d in ipairs(results) do
        if ns.Boost.Get(d.id) then
            out[#out + 1] = d
        elseif rating or DB.Fit(d, level) == "fits" then
            rest[#rest + 1] = d
        end
    end
    table.sort(out, function(a, b)
        local x, y = ns.Boost.Get(a.id), ns.Boost.Get(b.id)
        if x.pct ~= y.pct then return x.pct > y.pct end
        return a.min < b.min
    end)
    local boosted = #out
    for _, d in ipairs(rest) do out[#out + 1] = d end
    return out, boosted
end

function Model.Search(text, keep)
    State.Set("query", text or "")
    local level = DB.Level()
    local results, boosted = DB.Search(Model.query, Model.Filter(), level), 0
    if Model.Filter() == "forme" then
        results, boosted = ns.ForMe.Order(results, select(3, ns.Boost.Progress()))
    elseif ns.Boost.Active() then
        results, boosted = BoostOrder(results, level)
    elseif ns.Sets.On() then
        results = SetOrder(results)
    end
    Model.results, Model.boosted = results, boosted
    if ns.Boost.Active() and select(3, ns.Boost.Progress()) then
        ns.Boost.Note("listRows", #results)
        if #results == 0 then ns.Boost.Note("listEmpty", ("filter %s, level %s, sets %s"):format(Model.Filter(),
            tostring(level), tostring(ns.Sets.On()))) end
    end
    if not keep then
        local still = false
        for _, d in ipairs(results) do if d.id == Model.picked then still = true break end end
        if not still then State.Set("dungeon", results[1] and results[1].id or nil) end
        State.Set("open", true)
        State.Set("boss", nil)
        State.Set("cursor", nil)
        Save()
    end
    ns.Find.Prefer(Model.Picked())
end

function Model.Title()
    local forMe = Model.Filter() == "forme"
    if not ns.Boost.Active() and not forMe then return "" end
    local done, total, running, missing = ns.Boost.Progress()
    if running and ns.Boost.Active() then return L.boostRating:format(done + (missing or 0), total) end
    if forMe then return Model.boosted == 1 and L.forMeCountOne or L.forMeCount:format(Model.boosted) end
    return (Model.boosted == 1 and L.boostCountOne or L.boostCount):format(Model.boosted, S.Threshold())
end

-- why the list is empty, never a blank: still rating, no set pieces, no upgrade, nothing found
function Model.Empty()
    if Model.Filter() == "forme" then return L.forMeEmpty end
    local boosting = ns.Boost.Active()
    if boosting and select(3, ns.Boost.Progress()) then return Model.Title() end
    if boosting then return L.boostEmpty:format(S.Threshold()) end
    if ns.Sets.On() then return L.setsEmpty end
    return L.empty
end
