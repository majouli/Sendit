--[[
  ViewLog: what the map window shows, as events for whoever listens (the developers' Lab records them; nothing is
  kept here): the level shown changing and why, the player's floor changing, the arrow's goal and where it is drawn.
    ViewLog.Level(old, new, why, look)   why: "fix" (the player's floor), "click", "quest", "search", "open", "back",
                                         "show" (a new map), "repaint"
    ViewLog.Floor(floor, x, y)           the floor the player was located on changed
    ViewLog.Arrow(view, toX, toY, atX, atY, facing)   at most every GAP s and only after a move of MOVE map pixels
  ViewLog.On(fn(kind, ...))
]]
local _, ns = ...
local ViewLog = {}
ns.ViewLog = ViewLog

local GAP, MOVE = 0.25, 2

local listeners = {}
local lastArrow = {}    -- view -> { t, x, y }

local function Emit(...)
    for _, fn in ipairs(listeners) do pcall(fn, ...) end
end

function ViewLog.On(fn) listeners[#listeners + 1] = fn end

function ViewLog.Level(old, new, why, look)
    if #listeners > 0 and old ~= new then Emit("level", old, new, why or "?", look) end
end

function ViewLog.Floor(floor, x, y)
    if #listeners > 0 then Emit("floor", floor, x, y) end
end

function ViewLog.Arrow(view, toX, toY, atX, atY, facing)
    if #listeners == 0 or not toX then return end
    local now, last = GetTime(), lastArrow[view]
    if last and (now - last.t < GAP or (math.abs(toX - last.x) + math.abs(toY - last.y) < MOVE)) then return end
    lastArrow[view] = { t = now, x = toX, y = toY }
    Emit("arrow", view, toX, toY, atX, atY, facing)
end
