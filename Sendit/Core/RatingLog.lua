--[[
  RatingLog: what a gear rating scan (ItemRatings) did, recorded always (plain counters, no debug switch) - for
  analysis without asking the player: SenditLogDB.ratings = { record, ... } (the last MAX scans, newest last).
  A record is written while the scan runs (a /reload in the middle keeps what it counted so far):
    module, started (date), state "running" | "done" | "stopped", seconds, total, plus counters, timings and notes.
  RatingLog.Start(module, total) -> record;  RatingLog.Add(record, key[, n]) adds n (1) to a counter
  RatingLog.Time(record, key, value) -> keeps <key>Sum, <key>Max, <key>N (ms or seconds)
  RatingLog.Note(record, key, value) one plain value (secret or non-plain values are written as "?")
  RatingLog.Finish(record, state)
]]
local _, ns = ...
local RatingLog = {}
ns.RatingLog = RatingLog

local MAX = 12

local function List()
    if type(SenditLogDB) ~= "table" then SenditLogDB = {} end
    if type(SenditLogDB.ratings) ~= "table" then SenditLogDB.ratings = {} end
    return SenditLogDB.ratings
end

function RatingLog.Start(module, total)
    local list = List()
    local record = { module = tostring(module or "?"), started = date("%Y-%m-%d %H:%M:%S"), startedAt = GetTime(),
        state = "running", seconds = 0, total = total or 0 }
    list[#list + 1] = record
    while #list > MAX do table.remove(list, 1) end
    return record
end

local function Age(record)
    if type(record.startedAt) == "number" then record.seconds = GetTime() - record.startedAt end
end

function RatingLog.Add(record, key, n)
    if not record then return end
    record[key] = (type(record[key]) == "number" and record[key] or 0) + (n or 1)
end

function RatingLog.Time(record, key, value)
    if not record or type(value) ~= "number" then return end
    local sum, max, n = key .. "Sum", key .. "Max", key .. "N"
    record[sum] = (record[sum] or 0) + value
    record[n] = (record[n] or 0) + 1
    if not record[max] or value > record[max] then record[max] = value end
    Age(record)
end

function RatingLog.Note(record, key, value)
    if not record then return end
    local kind = type(value)
    if ns.Safe.IsSecret(value) or not (kind == "number" or kind == "string" or kind == "boolean" or kind == "nil") then
        value = "?"
    end
    record[key] = value == nil and "nil" or value
end

function RatingLog.Finish(record, state)
    if not record or record.state ~= "running" then return end
    record.state = state or "done"
    Age(record)
end
