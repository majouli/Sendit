--[[
  Safe: reading the client without tripping over it - secret values (no compare, arithmetic, table key or boolean
  test) and functions a build lacks or that throw.
  Sendit.Safe.IsSecret(v) -> boolean
  Safe.IsPlain(v) -> v is there and no secret;  Safe.IsNumber(v) -> a number and no secret
  Safe.Plain(v[, kind]) -> v | nil  (nil: missing, secret, or not of that type);  Safe.Bool(v) -> true | false | nil
  Safe.Call(fn, ...) -> fn's values | nil  (nil: no function or it failed)
  Safe.IsForbidden(frame) -> true: addons may not touch it (IsForbidden is unreliable: a harmless getter is probed too)
]]
local _, ns = ...
local Safe = {}
ns.Safe = Safe

local function secret(v) return issecretvalue ~= nil and issecretvalue(v) == true end

function Safe.IsSecret(v) return secret(v) end
function Safe.IsPlain(v) return v ~= nil and not secret(v) end
function Safe.IsNumber(v) return type(v) == "number" and not secret(v) end

function Safe.Plain(v, kind)
    if v == nil or secret(v) or (kind and type(v) ~= kind) then return nil end
    return v
end

function Safe.Bool(v) return Safe.Plain(v, "boolean") end

local function Passed(ok, ...)
    if ok then return ... end
end

function Safe.Call(fn, ...)
    if type(fn) ~= "function" then return nil end
    return Passed(pcall(fn, ...))
end

function Safe.IsForbidden(frame)
    if type(frame) ~= "table" then return true end
    local ok, forbidden = pcall(frame.IsForbidden, frame)
    if ok and Safe.Bool(forbidden) == true then return true end
    return not pcall(frame.GetParent, frame)
end
