--[[
  RatingStore: the service's answers kept across sessions, per character (Sendit_UpgradeCharDB.rated = { key, count,
  list = { [itemID] = packed } }) - a scan after /reload or the next login is ready at once while nothing that changes a
  rating changed. The key holds everything an answer depends on: class, level, spec, enemy level, the worn items'
  links, the crit calibration, the language (labels) and Upgrade's version (the model). Another key: the list starts
  empty. An answer is kept as one short text (FIELDS joined by tabs, numbers to 4 digits: about 60 bytes, a "no" about
  10), at most MAX of them (a whole dungeon scan is about 1600).
  RatingStore.Get(ctx, itemID) -> answer | nil;  RatingStore.Put(ctx, itemID, answer);  RatingStore.Reset() (the
  character changed: the key is taken again on the next call)
  RatingStore.Pack(answer) -> text;  RatingStore.Unpack(text) -> answer
]]
local _, ns = ...
local RatingStore = {}
ns.RatingStore = RatingStore

local MAX = 3000
local FORMAT = "2"  -- the packed form; another one starts the list anew
local VERSION = C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata("Sendit_Upgrade", "Version") or "dev"
local FIELDS = { "status", "pct", "slotPct", "empty", "label", "secondaryPct", "secondaryLabel", "unit", "gate", "equipLoc" }
local NUMBER = { pct = true, slotPct = true, secondaryPct = true, gate = true }
local list  -- the answers of the current key; nil: take the key again

function RatingStore.Pack(answer)
    local parts = {}
    for i, f in ipairs(FIELDS) do
        local v = answer[f]
        if type(v) == "number" then v = ("%.4g"):format(v)
        elseif type(v) == "boolean" then v = v and "1" or "0"
        elseif type(v) ~= "string" then v = "" end
        parts[i] = (v:gsub("\t", " "))
    end
    local text = table.concat(parts, "\t")
    return (text:gsub("\t+$", ""))
end

function RatingStore.Unpack(text)
    local answer, i = {}, 0
    for v in (text .. "\t"):gmatch("([^\t]*)\t") do
        i = i + 1
        local f = FIELDS[i]
        if f and v ~= "" then
            if NUMBER[f] then answer[f] = tonumber(v)
            elseif f == "empty" then answer[f] = v == "1"
            else answer[f] = v end
        end
    end
    return answer
end

local function Key(ctx)
    local s = ctx.s
    local parts = { FORMAT, VERSION, Sendit.Locale.Code(), tostring(s and s.class), tostring(s and s.level),
        tostring(ctx.specKey), tostring(ns.Settings.TargetDelta()) }
    local ratios = ns.Calibrate.Ratios(s and s.level)
    parts[#parts + 1] = ("%.1f/%.1f"):format(ratios.agi or 0, ratios.int or 0)
    for slot = 1, 18 do
        local item = ctx.gear and ctx.gear[slot]
        parts[#parts + 1] = item and tostring(item.link) or "-"
    end
    return table.concat(parts, "|")
end

local function List(ctx)
    if list then return list end
    local db = ns.charDB
    if not db or not ctx then return nil end
    local key = Key(ctx)
    if type(db.rated) ~= "table" or db.rated.key ~= key or type(db.rated.list) ~= "table" then
        db.rated = { key = key, list = {}, count = 0 }
    end
    list = db.rated
    return list
end

function RatingStore.Get(ctx, itemID)
    if type(itemID) ~= "number" then return nil end
    local l = List(ctx)
    local text = l and l.list[itemID]
    return type(text) == "string" and RatingStore.Unpack(text) or nil
end

function RatingStore.Put(ctx, itemID, answer)
    if type(itemID) ~= "number" then return end
    local l = List(ctx)
    if not l or l.list[itemID] or (l.count or 0) >= MAX then return end
    l.list[itemID] = RatingStore.Pack(answer)
    l.count = (l.count or 0) + 1
end

function RatingStore.Reset() list = nil end
