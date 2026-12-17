--[[
  Scanner: what the installed addons do in the game, for the System page's addon scanner - from the scout
  (!Sendit_Scout: their hooks and registrations, noted from the start) and a look at the global names (issecurevariable:
  which addon set each one - a game function it overwrote, its slash commands), by rubric.
  Scanner.RUBRICS = { { key, label (Strings), icon, danger }, ... } in their order
  Scanner.HasScout() -> the scout ran this session;  Scanner.ScoutEnabled() / SetScout(on) (takes effect on reload)
  Scanner.Scan(done) the global names looked at a slice a frame (done() once through; again: anew)
  Scanner.Report() -> { entry, ... } one per installed addon: { name, title, notes, author, version, loaded, enabled,
    sendit, rubrics = { [key] = { n, details = { { text, count }, ... } (most first), more } }, count (rubrics found),
    danger (a rubric of danger found) }
  What can be switched off for this addon alone (the scout does it, now and after every login; !Sendit_Scout):
    rubric.toggles[detail] = { kind, key } a detail of its own - an event ("event"), a chat filter ("filter"), a slash
    command ("slash");  rubric.switch = { kind } the whole rubric at once where its parts are not single - the lines it
    writes into tooltips ("tooltip", rubric.lines[detail] = true: a line it wrote), its OnUpdate scripts ("update");
    a rubric with neither (tooltip hooks only, extended or overwritten game functions, timers) goes only with the
    whole addon.  Scanner.IsOff(addon, kind, key) / SetOff(addon, kind, key, off)
  Scanner.SetEnabled(name, on) an addon on / off for the next reload (Sendit's modules through Suite);
  Scanner.Changed() -> an addon was switched this session (a reload is due)
  Scanner.Settings() -> ns.db.scanner { found = only addons with findings, globals = look at the global names }
]]
local _, ns = ...
local Scanner = {}
ns.Scanner = Scanner
local Safe = ns.Safe

local SCOUT = "!Sendit_Scout"
local SLICE = 4000          -- global names looked at a frame
local SHOWN_DETAILS = 400   -- details kept a rubric (the scout keeps fewer)

Scanner.RUBRICS = {
    { key = "replaced", label = "SCAN_REPLACED", icon = "Interface\\DialogFrame\\UI-Dialog-Icon-AlertNew", danger = true },
    { key = "tooltip", label = "SCAN_TOOLTIP", icon = "Interface\\Icons\\INV_Misc_Note_01" },
    { key = "auction", label = "SCAN_AUCTION", icon = "Interface\\Icons\\INV_Misc_Coin_02" },
    { key = "chat", label = "SCAN_CHAT", icon = "Interface\\Icons\\INV_Letter_15" },
    { key = "network", label = "SCAN_NETWORK", icon = "Interface\\Icons\\Spell_Arcane_PortalOrgrimmar" },
    { key = "combat", label = "SCAN_COMBAT", icon = "Interface\\Icons\\Ability_DualWield" },
    { key = "group", label = "SCAN_GROUP", icon = "Interface\\Icons\\INV_Misc_GroupNeedMore" },
    { key = "unitframes", label = "SCAN_UNITFRAMES", icon = "Interface\\Icons\\Spell_Holy_PowerWordShield" },
    { key = "nameplates", label = "SCAN_NAMEPLATES", icon = "Interface\\Icons\\Ability_Hunter_SniperShot" },
    { key = "map", label = "SCAN_MAP", icon = "Interface\\Icons\\INV_Misc_Map_01" },
    { key = "quests", label = "SCAN_QUESTS", icon = "Interface\\GossipFrame\\AvailableQuestIcon" },
    { key = "bags", label = "SCAN_BAGS", icon = "Interface\\Icons\\INV_Misc_Bag_08" },
    { key = "mail", label = "SCAN_MAIL", icon = "Interface\\Icons\\INV_Letter_02" },
    { key = "actionbars", label = "SCAN_ACTIONBARS", icon = "Interface\\Icons\\Ability_Rogue_Sprint" },
    { key = "hooks", label = "SCAN_HOOKS", icon = "Interface\\Icons\\INV_Misc_Gear_01" },
    { key = "updates", label = "SCAN_UPDATES", icon = "Interface\\Icons\\INV_Misc_PocketWatch_01" },
    { key = "slash", label = "SCAN_SLASH", icon = "Interface\\Icons\\INV_Misc_Note_06" },
    { key = "events", label = "SCAN_EVENTS", icon = "Interface\\Icons\\INV_Misc_Bell_01" },
}

-- an event's rubric by its name (the first that fits); every event is listed under "events" too
local EVENT_RUBRIC = {
    { "COMBAT_LOG", "combat" }, { "UNIT_SPELLCAST", "combat" }, { "UNIT_AURA", "combat" }, { "UNIT_COMBAT", "combat" },
    { "PLAYER_REGEN", "combat" }, { "ENCOUNTER_", "combat" }, { "UNIT_HEALTH", "unitframes" }, { "UNIT_POWER", "unitframes" },
    { "UNIT_", "unitframes" }, { "PLAYER_TARGET", "unitframes" }, { "PLAYER_FOCUS", "unitframes" },
    { "GROUP_", "group" }, { "RAID_", "group" }, { "PARTY_", "group" }, { "READY_CHECK", "group" }, { "ROLE_", "group" },
    { "LFG_", "group" }, { "GOSSIP_", "quests" }, { "CHAT_MSG_ADDON", "network" }, { "CHAT_MSG_", "chat" }, { "CHANNEL_", "chat" },
    { "AUCTION_", "auction" }, { "OWNED_AUCTION", "auction" }, { "COMMODITY_", "auction" }, { "ITEM_SEARCH", "auction" },
    { "NAME_PLATE", "nameplates" }, { "ZONE_", "map" }, { "MINIMAP_", "map" }, { "NEW_WMO", "map" },
    { "WORLD_MAP", "map" }, { "QUEST_", "quests" }, { "BAG_", "bags" }, { "ITEM_", "bags" }, { "LOOT_", "bags" },
    { "MERCHANT_", "bags" }, { "BANK", "bags" }, { "PLAYER_MONEY", "bags" }, { "TRADE_", "bags" }, { "MAIL_", "mail" },
    { "ACTIONBAR_", "actionbars" }, { "UPDATE_BINDINGS", "actionbars" }, { "UPDATE_BONUS_ACTIONBAR", "actionbars" },
}

local found = {}            -- from the global names: [addon] = { replaced = { [name] = 1 }, slash = { [cmd] = 1 } }
local scanned, scanning = false, false
local switched = {}

local function Scout() return _G["SenditScout"] end

function Scanner.HasScout() return type(Scout()) == "table" and type(Scout().addons) == "table" end

local function Api() return _G["C_AddOns"] or {} end

function Scanner.ScoutEnabled()
    local state = Safe.Call(Api().GetAddOnEnableState, SCOUT, Safe.Call(_G["UnitName"], "player"))
    if state == nil then return Scanner.HasScout() end
    return state ~= 0
end

function Scanner.SetScout(on) Scanner.SetEnabled(SCOUT, on) end

function Scanner.Settings()
    local db = ns.db or {}
    db.scanner = db.scanner or {}
    local s = db.scanner
    if s.found == nil then s.found = false end
    if s.globals == nil then s.globals = true end
    return s
end

-- the global names: which addon set each (a game function among them: overwritten), its slash commands
function Scanner.Scan(done)
    if scanning then return end
    if not Scanner.Settings().globals then scanned = false return done and done() end
    scanning = true
    local keys = {}
    for k in pairs(_G) do
        if type(k) == "string" then keys[#keys + 1] = k end
    end
    local blizzard = Scanner.HasScout() and Scout().blizzard or {}
    local result, i = {}, 0
    local worker = CreateFrame("Frame")
    worker:SetScript("OnUpdate", function(self)
        local last = math.min(#keys, i + SLICE)
        for n = i + 1, last do
            local k = keys[n]
            local secure, owner = issecurevariable(k)
            owner = not secure and Safe.Plain(owner, "string")
            if owner and owner ~= "" and owner ~= SCOUT then
                local r = result[owner] or { replaced = {}, slash = {} }
                result[owner] = r
                if blizzard[k] then r.replaced[k] = 1 end
                local key = k:match("^SLASH_(.-)%d+$")
                if key then
                    local cmd = Safe.Plain(_G[k], "string")
                    if cmd then r.slash[cmd] = key end
                end
            end
        end
        i = last
        if i >= #keys then
            self:SetScript("OnUpdate", nil)
            found, scanned, scanning = result, true, false
            if done then done() end
        end
    end)
end

function Scanner.Scanned() return scanned end

function Scanner.IsOff(addon, kind, key)
    local scout = Scout()
    return type(scout) == "table" and scout.IsOff ~= nil and scout.IsOff(kind, addon, key) == true
end

function Scanner.SetOff(addon, kind, key, off)
    local scout = Scout()
    if type(scout) == "table" and scout.SetOff then scout.SetOff(kind, addon, key, off) end
end


local function Add(rubrics, key, detail, count, toggle)
    local r = rubrics[key]
    if not r then
        r = { n = 0, map = {}, more = 0, toggles = {}, lines = {} }
        rubrics[key] = r
    end
    if toggle and detail then r.toggles[detail] = toggle end
    r.n = r.n + (count or 1)
    if detail then r.map[detail] = (r.map[detail] or 0) + (count or 1) end
end

local function EventRubric(event)
    for _, e in ipairs(EVENT_RUBRIC) do
        if event:find(e[1], 1, true) == 1 then return e[2] end
    end
end

local function Meta(name, key)
    return Safe.Plain(Safe.Call(Api().GetAddOnMetadata, name, key), "string")
end

local function Clean(text)
    return text and (text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")) or nil
end

function Scanner.Report()
    local api, scout = Api(), Scanner.HasScout() and Scout().addons or {}
    local out, danger = {}, {}
    for _, r in ipairs(Scanner.RUBRICS) do danger[r.key] = r.danger end
    for i = 1, Safe.Plain(Safe.Call(api.GetNumAddOns), "number") or 0 do
        local name, title, notes = Safe.Call(api.GetAddOnInfo, i)
        name = Safe.Plain(name, "string")
        if name and name ~= SCOUT then
            local e = { name = name, title = Clean(Safe.Plain(title, "string")) or name, notes = Clean(Safe.Plain(notes, "string")),
                author = Meta(name, "Author"), version = Meta(name, "Version"), sendit = name:find("^Sendit") ~= nil,
                loaded = Safe.Call(api.IsAddOnLoaded, i) == true, rubrics = {} }
            local state = Safe.Call(api.GetAddOnEnableState, name, Safe.Call(_G["UnitName"], "player"))
            e.enabled = state == nil and e.loaded or (state ~= nil and state ~= 0)
            if switched[name] ~= nil then e.enabled = switched[name] end
            for kind, k in pairs(scout[name] or {}) do
                if type(k) == "table" and k.details then
                    for detail, count in pairs(k.details) do
                        if kind == "events" then
                            local toggle = { kind = "event", key = detail }
                            Add(e.rubrics, "events", detail, count, toggle)
                            local r = EventRubric(detail)
                            if r then Add(e.rubrics, r, detail, count, toggle) end
                        else
                            local event = kind == "chat" and detail:match("^filter (.+)$")
                            Add(e.rubrics, kind, detail, count, event and { kind = "filter", key = event } or nil)
                        end
                    end
                    if (k.more or 0) > 0 then Add(e.rubrics, kind == "events" and "events" or kind, nil, k.more) end
                end
            end
            local g = found[name]
            for cmd, key in pairs(g and g.slash or {}) do Add(e.rubrics, "slash", cmd, 1, { kind = "slash", key = key }) end
            local whole = Scanner.HasScout() and Scout() or {}
            local tips = whole.tips and whole.tips[name]
            for line, count in pairs(tips and tips.lines or {}) do
                Add(e.rubrics, "tooltip", line, count)
                e.rubrics.tooltip.lines[line] = true
            end
            if tips and next(tips.lines) then e.rubrics.tooltip.switch = { kind = "tooltip" } end
            if whole.updates and whole.updates[name] and next(whole.updates[name]) and e.rubrics.updates then
                e.rubrics.updates.switch = { kind = "update" }
            end
            for fn in pairs(g and g.replaced or {}) do Add(e.rubrics, "replaced", fn) end
            e.count = 0
            for key, r in pairs(e.rubrics) do
                local list = {}
                for text, count in pairs(r.map) do list[#list + 1] = { text, count } end
                local lines = r.lines  -- a tooltip's own lines before the hooks behind them
                table.sort(list, function(a, b)
                    local la, lb = lines[a[1]] == true, lines[b[1]] == true
                    if la ~= lb then return la end
                    if a[2] ~= b[2] then return a[2] > b[2] end
                    return a[1] < b[1]
                end)
                for n = SHOWN_DETAILS + 1, #list do list[n] = nil end
                r.details, r.map = list, nil
                if key ~= "events" then e.count = e.count + 1 end
                if danger[key] then e.danger = true end
            end
            out[#out + 1] = e
        end
    end
    table.sort(out, function(a, b) return a.title:lower() < b.title:lower() end)
    return out
end

function Scanner.SetEnabled(name, on)
    if ns.Suite.Get(name) then
        ns.Suite.SetEnabled(name, on)
    else
        local api = Api()
        if on then Safe.Call(api.EnableAddOn, name) else Safe.Call(api.DisableAddOn, name) end
        Safe.Call(api.SaveAddOns)
    end
    switched[name] = on
end

function Scanner.Changed() return next(switched) ~= nil end
