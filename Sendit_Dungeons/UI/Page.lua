--[[
  Page: the settings / search entry that opens the dungeon browser, and the item tooltip switch (profile dropTip).
]]
local _, ns = ...
local O, W = Sendit.Options, Sendit.Widgets
local function Tx(key) return Sendit.Locale.Text(ns.L, key) end
O:Register({
    key = "dungeons", module = ns.module, title = "Dungeons", subtitle = Tx("subtitle"), resetKeys = { "dropTip" },
    build = O.SettingsPage(function(Lay, content)
        Lay:Section("Dungeons")
        Lay:Row(Tx("page"), Tx("pageDesc"), W.Button(content, Sendit.Locale.Text(ns.L, "open"), function()
            O:Hide()
            ns.Window:Open()
        end))
        Lay:Row(Tx("optDropTip"), Tx("optDropTipHint"), W.Switch(content,
            function() return ns.module.profile.dropTip end,
            function(on) ns.module.profile.dropTip = on; Sendit.SettingsChanged() end))
        Lay:EndSection()
    end),
})
