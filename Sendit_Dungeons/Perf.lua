--[[
  Perf: the browser's slow frames through the core's Sendit.Perf (SenditLogDB.slow.dungeons: a frame whose timed work
  took long, each part's ms and calls). Timed parts: open (the window opened), list (list laid out), rows (rows in
  view drawn), page (the page built), boost (a throttled repaint while the boost rates).
  Perf.Time(label, fn, ...) -> fn's results;  Perf.Wrap(t, key, label) times t[key] from now on
  Perf.calls[label]: how often each part ran (tests)
]]
local _, ns = ...
local perf = Sendit.Perf.New({ name = "dungeons" })
local Perf = { calls = {} }
ns.Perf = Perf

function Perf.Time(label, fn, ...)
    Perf.calls[label] = (Perf.calls[label] or 0) + 1
    return perf.Time(label, fn, ...)
end

function Perf.Wrap(t, key, label)
    local fn = t[key]
    t[key] = function(...) return Perf.Time(label, fn, ...) end
end
