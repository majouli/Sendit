--[[
  Steady: a reading that changes only once a new value has held HOLD seconds - a floor read at a boundary flips back
  and forth, and each flip redraws a whole map. The first value (or one after Reset) is taken at once.
  Steady.New([hold]) -> s;  s:Take(value) -> the value kept;  s:Reset()
]]
local _, ns = ...
local Steady = {}
ns.Steady = Steady

local HOLD = 0.6  -- seconds

local Methods = {}

function Methods:Take(value)
    if self.kept == nil then self.kept = value end
    if value == self.kept then
        self.next = nil
        return value
    end
    local now = GetTime()
    if value ~= self.next then self.next, self.since = value, now end
    if now - self.since >= self.hold then self.kept, self.next = value, nil end
    return self.kept
end

function Methods:Reset() self.kept, self.next = nil, nil end

function Steady.New(hold)
    local s = { hold = hold or HOLD }
    for name, fn in pairs(Methods) do s[name] = fn end
    return s
end
