--[[
  State: the one owner of what the player is looking at, no frames but its flush driver. Keys: dungeon (picked id),
  open (its bosses open in the list), boss (the list's picked boss index), cursor ({ id, boss } keyboard row), query
  (nil before the first search), page ("overview" | boss index | "drops" | a view's key) and pageFor (the dungeon id
  the page belongs to; another one opens at its default page), role (the boss guide's pick: "all" | a Role | nil),
  filter (list filter key), sets (set filter choice | nil), item (the itemID a target focuses: its icon lit, Focus).
  State.Get(key);  State.Set(key, value) / State.Set(patch) (a patch cannot clear: nil values need the key form)
  State.On(keys, fn(changed)) keys = { "dungeon", ... } | "*"; changed[key] = true. A change arms ONE flush on the
    next frame (only while someone listens);  State.Flush() runs it now (tests, a paint that cannot wait)
  State.Persist = key -> account db name (format unchanged): filter and sets live in the db itself (read and written
    there), dungeon and open are written by State.Save()
]]
local _, ns = ...
local State = {}
ns.State = State
State.Persist = { dungeon = "picked", open = "open", filter = "filter", sets = "sets" }
local LIVE = { filter = true, sets = true }
local values = { open = true, page = "overview" }
local changed, listeners = {}, {}
local driver

local function Db() return ns.module and ns.module.db end

function State.Get(key)
    if LIVE[key] then
        local db = Db()
        return db and db[State.Persist[key]]
    end
    return values[key]
end

local function Arm()
    if #listeners == 0 then return end
    if not driver then
        driver = CreateFrame("Frame")
        driver:SetScript("OnUpdate", function() State.Flush() end)
    end
    driver:Show()
end

local function Put(key, value)
    if State.Get(key) == value then return end
    if LIVE[key] then
        local db = Db()
        if not db then return end
        db[State.Persist[key]] = value
    else
        values[key] = value
    end
    changed[key] = true
    Arm()
end

function State.Set(key, value)
    if type(key) == "table" then
        for k, v in pairs(key) do Put(k, v) end
    else
        Put(key, value)
    end
end

function State.Save()
    local db = Db()
    if not db then return end
    for key, name in pairs(State.Persist) do
        if not LIVE[key] then db[name] = values[key] end
    end
end

function State.On(keys, fn)
    local want
    if type(keys) == "table" then
        want = {}
        for _, k in ipairs(keys) do want[k] = true end
    end
    listeners[#listeners + 1] = { want = want, fn = fn }
end

function State.Flush()
    if driver then driver:Hide() end
    if next(changed) == nil then return end
    local done = changed
    changed = {}
    for _, l in ipairs(listeners) do
        local hit = l.want == nil
        if not hit then
            for k in pairs(done) do if l.want[k] then hit = true break end end
        end
        if hit then l.fn(done) end
    end
end
