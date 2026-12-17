--[[
  ChatLines: the line flow - Blizzard's mirrored line -> loot style, short channels, spell links,
  mentions, links -> its tab(s) -> history -> unread dot. Combat log lines are not kept and follow
  Blizzard's refilter. On login the earlier session comes first.
  ChatLines.OnLine(index, text, r, g, b, whisper, event, infoID) / Copy(index) / Replay()
  ChatLines.CombatReset(kind, text, r, g, b) / Uncensor(marker, text)
]]
local _, ns = ...
local Safe, Links, Mirror, History, Mentions, Tabs = ns.Safe, ns.Links, ns.Mirror, ns.History, ns.Mentions, ns.Tabs
local L = ns.L

local ChatLines = {}
ns.ChatLines = ChatLines

local function SMF(index) return ns.Windows._SMF(index) end

function ChatLines.Replay()
    for index, lines in History.Saved() do
        if #lines > 0 then
            local smf = SMF(index)
            for _, l in ipairs(lines) do smf:AddMessage(l[1], l[2], l[3], l[4]) end
            smf:AddMessage("|cff8a8f9c——  " .. L.EARLIER .. "  ——|r")
        end
    end
end

local function Show(index, text, r, g, b)
    SMF(index):AddMessage(text, r, g, b)
    History.Remember(index, text, r, g, b)
    ns.Windows.Arrived(index)
end

function ChatLines.OnLine(index, text, r, g, b, whisper, event, infoID)
    local trace = ns.Trace.active and function(outcome) ns.Trace.Line(index, infoID, event, text, outcome) end
    if Mirror.IsCombatLog(index) then
        SMF(index):AddMessage(text, r, g, b)
        ns.Windows.Arrived(index, true)
        -- lines Blizzard puts into its combat log (experience ...) reach own tabs too
        local targets = Tabs.Route(index, infoID, event, text, r, g, b)
        for _, i in ipairs(targets or {}) do
            if i ~= index then Show(i, text, r, g, b) end
        end
        if trace then trace("combatlog " .. table.concat(targets or {}, ",")) end
        return
    end
    if whisper and ns.db.splitWhispers and not Safe.IsSecret(text) then
        if trace then trace("messenger") end
        return
    end
    -- blank lines: the client adds empty yellow system lines in bursts - dropped
    local plain = Safe.Str(text)
    if plain and not plain:find("%S") then
        if trace then trace("blank") end
        return
    end
    local shown = ns.Loot.Style(text, event)
    if shown == false then
        if trace then trace("rolls") end
        return
    end  -- summed up elsewhere (loot rolls)
    if ns.db.shortChannels then shown = Links.ShortChannels(shown) end
    shown = Links.Decorate((Mentions.Apply(ns.SpellLinks.Restore(shown))))
    local targets = Tabs.Route(index, infoID, event, text, r, g, b)
    if trace then trace(targets and table.concat(targets, ",") or ("own " .. index)) end
    if not targets then
        Show(index, shown, r, g, b)
        return
    end
    for _, i in ipairs(targets) do Show(i, shown, r, g, b) end
end

-- Blizzard refilters its combat log: Clear, then oldest-first BackFillMessage
function ChatLines.CombatReset(kind, text, r, g, b)
    for _, index in ipairs(Tabs.All()) do
        if Mirror.IsCombatLog(index) then
            local smf = SMF(index)
            if kind == "clear" then
                smf:Clear()
            elseif smf.BackFillMessage then
                smf:BackFillMessage(text, r, g, b)
            end
        end
    end
end

-- the combat log keeps no history (secret lines skipped)
function ChatLines.Copy(index)
    if not Mirror.IsCombatLog(index) then
        ns.CopyBox.Show(History.Lines(index))
        return
    end
    local smf, lines = SMF(index), {}
    local n = Safe.Num(Safe.Call(smf.GetNumMessages, smf)) or 0
    for k = 1, n do
        local text = Safe.Str(Safe.Call(smf.GetMessageInfo, smf, k))
        if text then lines[#lines + 1] = { text } end
    end
    ns.CopyBox.Show(lines)
end

-- a hidden message shown: "<name>: text" in every tab and the history
local function Sender(notice)
    local fmt = _G["CENSORED_MESSAGE_HIDDEN"]
    if type(fmt) ~= "string" then return nil end
    local pattern = fmt:gsub("[%^%$%(%)%.%[%]%*%+%-%?]", "%%%0"):gsub("%%s", "(.-)", 1):gsub("%%d", "%%d+")
    return notice:match(pattern)
end

function ChatLines.Uncensor(marker, text)
    local found = false
    for _, index in ipairs(Tabs.All()) do
        for _, l in ipairs(History.Lines(index)) do
            local notice = l[1]
            if type(notice) == "string" and notice:find(marker, 1, true) then
                local who = Sender(notice)
                local line = Links.Decorate(who and (who .. ": " .. text) or text)
                l[1] = line
                found = true
                local smf = SMF(index)
                if smf.TransformMessages then
                    smf:TransformMessages(function(m) return m == notice end,
                        function(_, ...) return line, ... end)
                end
            end
        end
    end
    return found
end

ns.OnReady(function()
    ns.Perf.Time("replay", ChatLines.Replay)  -- earlier session first (the windows exist already)
    -- every mirrored line timed, the combat log's apart (a raid's log writes hundreds a second)
    Mirror.SetSink(function(index, ...)
        return ns.Perf.Time(Mirror.IsCombatLog(index) and "combat log line" or "chat line", ChatLines.OnLine, index, ...)
    end)
    Mirror.SetCombatReset(ChatLines.CombatReset)
end)
