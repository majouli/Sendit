--[[
  Signals: the one place where outside changes reach the browser's parts, no frames. A data part emits a kind, the
  parts that care listen (a hidden window returns at once). Kinds: boost (a batch rated, the boost started, stopped
  or went stale), recorder (recorded drops joined the loot), wish (itemID, wished), found (an arrived item hits the
  search), settings (suite settings or language), show (target: { query } | { dungeon, boss }), close.
  Signals.On(kind, fn(...));  Signals.Emit(kind, ...)
  Signals.Schedule(key, seconds, fn[, restart]) -> true when armed: fn once after seconds; while armed another call
    does nothing (a throttle), restart: the wait starts again (fn after the last call);  Signals.Pending(key);
  Signals.Cancel(key)
]]
local _, ns = ...
local Signals = {}
ns.Signals = Signals
local listeners, pending = {}, {}

function Signals.On(kind, fn)
    local list = listeners[kind] or {}
    listeners[kind] = list
    list[#list + 1] = fn
end

function Signals.Emit(kind, ...)
    for _, fn in ipairs(listeners[kind] or {}) do fn(...) end
end

function Signals.Schedule(key, seconds, fn, restart)
    if pending[key] and not restart then return false end
    local mine = {}
    pending[key] = mine
    C_Timer.After(seconds, function()
        if pending[key] ~= mine then return end
        pending[key] = nil
        fn()
    end)
    return true
end

function Signals.Pending(key) return pending[key] ~= nil end
function Signals.Cancel(key) pending[key] = nil end

Sendit.OnSettingsChanged(function() Signals.Emit("settings") end)
