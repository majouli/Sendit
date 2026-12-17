--[[
  Perf: the map's slow frames and periods through the core's Sendit.Perf - a frame whose timed work took long goes into
  SenditMapsDebug.slow ("slow frame", each part's ms and calls, the frame rate); every period with timed work, or a low
  frame rate, one line into SenditMapsDebug.fps (the last MAX_PERIODS) - how often a map redraws shows there.
  Perf.Time(label, fn, ...) -> fn's results
]]
local _, ns = ...
local MAX_PERIODS = 150

ns.Perf = Sendit.Perf.New({
    slow = function(ms, parts, fps) ns.Slow("slow frame", ("%.1f ms:"):format(ms), parts, ("fps %.0f"):format(fps)) end,
    fps = function(fps) ns.Value("fps", fps) end,
    period = function(fps, parts)
        if type(SenditMapsDebug) ~= "table" then SenditMapsDebug = {} end
        local db = SenditMapsDebug
        db.fps = type(db.fps) == "table" and db.fps or {}
        db.fps[#db.fps + 1] = ("%.0f fps %.0f: %s"):format(GetTime(), fps, parts)
        if #db.fps > MAX_PERIODS then table.remove(db.fps, 1) end
    end,
})
