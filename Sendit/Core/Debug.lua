--[[
  Debug: the suite's debug mode (the Errors page's switch, account design.debug - the same switch as ErrorLog's)
  records, besides the errors, what the modules tell it for analysis, into SenditLogDB (account SavedVariables,
  written on /reload or logout):
    trace[module]  lines "<time> <session> <text>" (the last MAX_LINES each; a session starts at each login)
    values[module][key] = { value, time }  the last value of each measure (counts, timings, states)
  Every call is free while the mode is off (one check).
  Sendit.Debug.On() -> on;  Sendit.Debug.Log(module, ...) one line;  Sendit.Debug.Value(module, key, value)
  Sendit.Debug.Count(module, key[, n]) adds n (1) to a value;  Sendit.Debug.Clear()
]]
local _, ns = ...

local Debug = {}
Sendit.Debug = Debug

local MAX_LINES = 600

local session = 0

function Debug.On() return ns.ErrorLog.Enabled() end

local function Store()
    SenditLogDB = SenditLogDB or {}
    local db = SenditLogDB
    db.trace = type(db.trace) == "table" and db.trace or {}
    db.values = type(db.values) == "table" and db.values or {}
    return db
end

local function Text(...)
    local parts = {}
    for i = 1, select("#", ...) do
        local v = select(i, ...)
        if type(v) == "number" and v ~= math.floor(v) then v = ("%.2f"):format(v) end
        parts[#parts + 1] = tostring(v)
    end
    return table.concat(parts, " ")
end

function Debug.Log(module, ...)
    if not Debug.On() then return end
    local trace = Store().trace
    local lines = type(trace[module]) == "table" and trace[module] or {}
    trace[module] = lines
    lines[#lines + 1] = ("%.2f s%d %s"):format(GetTime(), session, Text(...))
    if #lines > MAX_LINES then table.remove(lines, 1) end
end

function Debug.Value(module, key, value)
    if not Debug.On() then return end
    local values = Store().values
    values[module] = type(values[module]) == "table" and values[module] or {}
    values[module][key] = { value, GetTime() }
end

function Debug.Count(module, key, n)
    if not Debug.On() then return end
    local values = Store().values
    local old = type(values[module]) == "table" and values[module][key]
    Debug.Value(module, key, (type(old) == "table" and type(old[1]) == "number" and old[1] or 0) + (n or 1))
end

function Debug.Clear()
    local db = Store()
    db.trace, db.values = {}, {}
end

-- each login a new session: its number and the client's build in every module's next line
local boot = CreateFrame("Frame")
boot:RegisterEvent("PLAYER_LOGIN")
boot:SetScript("OnEvent", function()
    local db = Store()
    db.session = (type(db.session) == "number" and db.session or 0) + 1
    session = db.session
    if Debug.On() then
        local _, build = GetBuildInfo()
        Debug.Log("core", "session", session, "build", build, "version", ns.version)
    end
end)
