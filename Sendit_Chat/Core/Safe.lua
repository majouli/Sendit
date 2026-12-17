--[[
  Safe: in chat lockdown texts and senders are secret - they may be stored and passed to widgets, but
  not compared, measured, concatenated or gsub'd. Every transform asks Safe first. Built on the core's Sendit.Safe;
  Call here gives one value and lets a secret through (a secret text may still be shown) - a flag read from the
  client is tested through Bool.
]]
local _, ns = ...

local Safe = {}
ns.Safe = Safe

local Core = Sendit.Safe
Safe.IsSecret, Safe.Bool = Core.IsSecret, Core.Bool
function Safe.Str(v) return Core.Plain(v, "string") end
function Safe.Num(v) return Core.Plain(v, "number") end
function Safe.Call(fn, ...) return (Core.Call(fn, ...)) end

-- true while sending chat from addon code would be refused
function Safe.InLockdown()
    local info = _G["C_ChatInfo"]
    local fn = info and info.InChatMessagingLockdown
    if not fn then return false end
    local ok, r = pcall(fn)
    if not ok or Safe.IsSecret(r) then return true end
    return r == true
end
