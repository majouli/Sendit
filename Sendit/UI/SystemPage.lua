--[[
  SystemPage: the System group of the Sendit window's sidebar - a click unfolds its pages: Performance (/sendit system:
  a task manager of the loaded addons, SystemPerf), Addon scanner (/sendit scanner: what each addon does in the game,
  SystemScanner), History (/sendit history: stutters and the costliest addons, recorded in the background, SystemHistory)
  and Errors (/sendit errors: the error log with the debug switch, ErrorPage).
  SystemPage.Show(key) the window on one of them ("system", "scanner", "history", "errors")
]]
local _, ns = ...
local Options, T, L = ns.Options, ns.Theme, ns.L
local SIZE = T.SIZE
local function Tx(key) return ns.Locale.Text(L, key) end
local SystemPage = {}
ns.SystemPage = SystemPage

-- a page of the group that is a view of its own (filling the page below the header)
local function ViewPage(build)
    return function(frame)
        local holder = CreateFrame("Frame", nil, frame)
        holder:SetPoint("TOPLEFT", SIZE.pad, -24)
        holder:SetPoint("BOTTOMRIGHT", -SIZE.pad, 14)
        local view = build(holder)
        view:SetAllPoints()
        return { view = view, Refresh = function() view:Refresh() end }
    end
end

local function Page(def)
    def.core, def.group, def.groupTitle = true, "system", Tx("SYSTEM")
    Options:Register(def)
end

Page({ key = "system", title = Tx("SYS_PERF"), subtitle = Tx("SYSTEM_SUB"),
    build = ViewPage(function(holder) return ns.SystemPerf.Build(holder) end) })
Page({ key = "scanner", title = Tx("SCAN_TAB"), subtitle = Tx("SCAN_SUB"),
    build = ViewPage(function(holder) return ns.SystemScanner.Build(holder) end) })
Page({ key = "history", title = Tx("HIST_TAB"), subtitle = Tx("HIST_SUB"),
    build = ViewPage(function(holder) return ns.SystemHistory.Build(holder) end) })
Page({ key = "errors", title = Tx("ERRORS"), subtitle = Tx("ERRORS_SUB"),
    build = Options.SettingsPage(function(Lay, c) Lay.log = ns.ErrorPage.Build(Lay, c) end) })

function SystemPage.Show(key)
    Options:Show(key or "system")
end

ns.commands.scan = function() SystemPage.Show("scanner") end
