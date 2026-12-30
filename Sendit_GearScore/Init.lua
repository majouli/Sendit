--[[
  Init: namespace, settings binding (ns.db = the profile section: auto, scan, itemTip, playerTip, charRow,
  inspectPos), saved data, event dispatch, secret-safe helpers, slash.
  Sendit_GearScoreDB (account): players by GUID (Store.lua), talentPos, probes.
  ns.On(event, fn) adds a listener; files add slash sub commands to ns.commands.
]]
local ADDON, ns = ...
local L = ns.L

ns.DB_VERSION = 1
ns.defaults = { auto = true, scan = true, itemTip = true, playerTip = true, charRow = true, inspectPos = "top" }
ns.commands = {}

local PREFIX = "|cffe6b84d" .. L.title .. "|r: "
function ns.Print(...)
    print(PREFIX .. strjoin(" ", tostringall(...)))
end

ns.Safe = Sendit.Safe.Plain
function ns.Call(fn, ...) return ns.Safe((Sendit.Safe.Call(fn, ...))) end  -- one plain value

function ns.GUID(unit)
    return ns.Call(UnitGUID, unit)
end

function ns.ClassOf(unit)
    local ok, _, class = pcall(UnitClass, unit)
    return ok and ns.Safe(class) or nil
end

local listeners = {}
local events = CreateFrame("Frame")
function ns.On(event, fn)
    if not listeners[event] then
        listeners[event] = {}
        pcall(events.RegisterEvent, events, event)
    end
    table.insert(listeners[event], fn)
end
events:SetScript("OnEvent", function(_, event, ...)
    for _, fn in ipairs(listeners[event]) do fn(...) end
end)

ns.module = Sendit:RegisterModule({
    addon = "Sendit_GearScore",
    key = "gearscore",
    title = "GearScore",
    icon = "Interface\\AddOns\\Sendit_GearScore\\Media\\Icon",
    defaults = ns.defaults,
    status = function()
        if not ns.Score then return nil end
        local ok, r = pcall(ns.Score.Unit, "player")
        return ok and r and tostring(r.score) or nil
    end,
})
local function Bind() ns.db = ns.module.profile end
Sendit.OnReady(Bind)
Sendit.OnProfile(Bind)

local function Migrate(db)
    db.version = ns.DB_VERSION
end

ns.On("ADDON_LOADED", function(name)
    if name ~= ADDON then return end
    Sendit_GearScoreDB = Sendit_GearScoreDB or {}
    local db = Sendit_GearScoreDB
    Migrate(db)
    ns.Store.Load(db)
    ns.data = db
end)

function ns.commands.auto()
    ns.db.auto = not ns.db.auto
    ns.Print(ns.db.auto and L.autoOn or L.autoOff)
    Sendit.SettingsChanged()
end

function ns.commands.reset()
    ns.Store.Clear()
    if ns.Inspect then ns.Inspect.Forget() end
    ns.Print(L.cacheCleared)
end

SLASH_SENDITGEARSCORE1 = "/gs"
SLASH_SENDITGEARSCORE2 = "/gearscore"
SlashCmdList.SENDITGEARSCORE = function(msg)
    if not ns.data then return end
    local cmd, rest = strtrim(msg or ""):match("^(%S*)%s*(.-)$")
    cmd = (cmd or ""):lower()
    if cmd == "" then
        ns.OpenSettings()
    elseif cmd == "score" then
        local r = ns.Score.Unit("player")
        ns.Print(L.yourScore:format(ns.Score.Colored(r.score), r.ilvl))
    elseif ns.commands[cmd] then
        ns.commands[cmd](rest)
    else
        ns.Print(L.help)
    end
end
