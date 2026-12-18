--[[
  Store: the known players in Sendit_GearScoreDB.players, one short text each:
  "time~score~ilvl~level~CLASS~a/b/c~spec~name" (spec = the name of the tree with most points). Tree names
  and icons are no player data: an entry read back names its other trees from L.trees. Entries of this
  session stay as read (cached tables). Kept: KEEP_SECONDS, at most MAX players (the newest).
  Store.Load(db) prunes and turns entries kept as tables into texts;  Store.Get(guid) -> entry | nil
  Store.Put(guid, entry) (entry.t set by the caller);  Store.Clear()
  entry = { t, score, ilvl, level, class, trees = { { name, points } x3 } | nil, name }
]]
local _, ns = ...
local L = ns.L

local Store = {}
ns.Store = Store

local KEEP_SECONDS = 30 * 24 * 3600
local MAX = 3000
local SEP = "~"

local players = {}  -- guid -> text (the saved table)
local cache = {}    -- guid -> entry

local function Field(v)
    if v == nil then return "" end
    return (tostring(v):gsub(SEP, ""))
end

-- the tree Talents.Summary names: the first with the most points
local function Top(trees)
    local best
    for i, t in ipairs(trees or {}) do
        if t.points > 0 and (not best or t.points > trees[best].points) then best = i end
    end
    return best
end

local function Encode(e)
    local points = {}
    for i, t in ipairs(e.trees or {}) do points[i] = t.points end
    local top = Top(e.trees)
    return table.concat({ Field(e.t), Field(e.score), Field(e.ilvl), Field(e.level), Field(e.class),
        table.concat(points, "/"), Field(top and e.trees[top].name), Field(e.name) }, SEP)
end

local function Decode(text)
    local f = {}
    for v in (text .. SEP):gmatch("([^" .. SEP .. "]*)" .. SEP) do f[#f + 1] = v end
    local e = { t = tonumber(f[1]), score = tonumber(f[2]), ilvl = tonumber(f[3]), level = tonumber(f[4]),
                class = f[5] ~= "" and f[5] or nil, name = f[8] ~= "" and f[8] or nil }
    if f[6] and f[6] ~= "" then
        local names = e.class and L.trees[e.class] or {}
        e.trees = {}
        for p in f[6]:gmatch("%d+") do
            local i = #e.trees + 1
            e.trees[i] = { name = names[i] or ("#" .. i), points = tonumber(p) }
        end
        local top = Top(e.trees)
        if top and f[7] ~= "" then e.trees[top].name = f[7] end
    end
    return e
end

local function Time(v)
    if type(v) == "table" then return tonumber(v.t) end
    if type(v) == "string" then return tonumber(v:match("^(%d+)")) end
end

function Store.Load(db)
    db.players = db.players or {}
    players = db.players
    wipe(cache)
    local now, kept = time(), {}
    for guid, v in pairs(players) do
        local t = Time(v)
        if not t or now - t > KEEP_SECONDS then
            players[guid] = nil
        else
            if type(v) == "table" then players[guid] = Encode(v) end
            kept[#kept + 1] = { guid, t }
        end
    end
    if #kept > MAX then
        table.sort(kept, function(a, b) return a[2] > b[2] end)
        for i = MAX + 1, #kept do players[kept[i][1]] = nil end
    end
end

function Store.Get(guid)
    if not guid then return nil end
    local e = cache[guid]
    if e then return e end
    local text = players[guid]
    if type(text) ~= "string" then return nil end
    e = Decode(text)
    cache[guid] = e
    return e
end

function Store.Put(guid, entry)
    players[guid] = Encode(entry)
    cache[guid] = entry
end

function Store.Clear()
    wipe(players)
    wipe(cache)
end
