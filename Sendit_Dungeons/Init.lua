--[[
  Init: registers Dungeons. Profile: dropTip (sources in item tooltips). Account: window size and place, filter,
  boost threshold and range, the list's state.
  /sd [name] opens the browser, /sd 43/drops (a Router target string) opens there, /sd boost prints the boost
  diagnostics.
]]
local _, ns = ...
ns.module = Sendit:RegisterModule({
    key = "dungeons", title = "Dungeons", addon = "Sendit_Dungeons",
    icon = "Interface\\AddOns\\Sendit_Dungeons\\Media\\Icon",
    defaults = { dropTip = true },
    accountDefaults = { width = 980, height = 700, filter = "all", boostMin = 1, boostAhead = 0 },
})
SLASH_SENDITDUNGEONS1 = "/sd"
SlashCmdList.SENDITDUNGEONS = function(query)
    if query and query:lower():match("^%s*boost%s*$") then
        for _, line in ipairs(ns.Boost.Report()) do print("|cff66c2ffSendit Dungeons|r: " .. line) end
        return
    end
    ns.Router.Open(ns.Router.Parse(query) or { query = query })
end
Sendit.OnModuleSwitch(function(addon, on)
    if addon ~= "Sendit_Dungeons" then return end
    ns.disabled = not on
    if not on then ns.Signals.Emit("close") end
end)
