--[[
  SystemHistory: the System page's history (ProfilerLog) - on top the switch to record (also with the window closed)
  and Clear; below the stutters, newest first (time, addon, how many frames over 50 ms, where, the boss fight), then a
  line a minute (time, frame rate, the addons' share, the three costliest). Follows the log live while shown.
  SystemHistory.Build(parent) -> view;  view:Refresh()
]]
local _, ns = ...
local T, W, L, Log = ns.Theme, ns.Widgets, ns.L, ns.ProfilerLog
local SystemHistory = {}
ns.SystemHistory = SystemHistory

local ROW_H, HEAD_H = 22, 26
local MAX_STUTTERS, MAX_MINUTES = 120, 120

local function Clock(t) return date("%H:%M:%S", t) end

local function Row(parent)
    local r = CreateFrame("Frame", nil, parent)
    r:SetHeight(ROW_H)
    r.zebra = T.Fill(r, "panelAlt", "BACKGROUND")
    r.zebra:SetAllPoints()
    r.when = T.Text(r, "small", "textMuted")
    r.when:SetPoint("LEFT", 8, 0)
    r.what = T.Text(r, "small", "text")
    r.what:SetPoint("LEFT", 72, 0)
    r.what:SetWidth(170)
    r.what:SetJustifyH("LEFT")
    r.what:SetWordWrap(false)
    r.value = T.Text(r, "small", "text")
    r.value:SetPoint("LEFT", 248, 0)
    r.value:SetWidth(70)
    r.value:SetJustifyH("RIGHT")
    r.where = T.Text(r, "small", "textDim")
    r.where:SetPoint("LEFT", 330, 0)
    r.where:SetPoint("RIGHT", -8, 0)
    r.where:SetJustifyH("LEFT")
    r.where:SetWordWrap(false)
    return r
end

local function Head(parent)
    local h = CreateFrame("Frame", nil, parent)
    h:SetHeight(HEAD_H)
    h.text = T.Text(h, "caption", "accent")
    h.text:SetPoint("BOTTOMLEFT", 2, 5)
    local rule = T.Fill(h, "divider", "ARTWORK")
    rule:SetHeight(1)
    rule:SetPoint("BOTTOMLEFT")
    rule:SetPoint("BOTTOMRIGHT")
    return h
end

function SystemHistory.Build(parent)
    local view = CreateFrame("Frame", nil, parent)
    local switch = W.Switch(view, function() return Log.On() end, function(on) Log.SetOn(on) end)
    switch:SetPoint("TOPLEFT", 0, -4)
    local label = T.Text(view, "label", "text")
    label:SetPoint("LEFT", switch, "RIGHT", 10, 0)
    local clear = W.Button(view, "", function() Log.Clear() end)
    clear:SetPoint("TOPRIGHT", 0, 0)
    local note = T.Text(view, "small", "textMuted")
    note:SetPoint("TOPLEFT", switch, "BOTTOMLEFT", 0, -10)
    note:SetPoint("RIGHT", view, "RIGHT", 0, 0)
    note:SetJustifyH("LEFT")
    note:SetWordWrap(true)
    local list = W.ScrollArea(view)
    list:SetPoint("TOPLEFT", 0, -64)
    list:SetPoint("BOTTOMRIGHT", 0, 0)
    local content = list.content
    local stutterHead, minuteHead = Head(content), Head(content)
    local empty1, empty2 = T.Text(content, "note", "textMuted"), T.Text(content, "note", "textMuted")
    local rows, used = {}, 0

    local function Take()
        used = used + 1
        local r = rows[used] or Row(content)
        rows[used] = r
        return r
    end

    local function Place(frame, y, h)
        frame:ClearAllPoints()
        frame:SetPoint("TOPLEFT", 0, -y)
        frame:SetPoint("RIGHT", content, "RIGHT", 0, 0)
        frame:Show()
        return y + h
    end

    function view:Paint()
        used = 0
        local y = Place(stutterHead, 0, HEAD_H + 4)
        local stutters = Log.Stutters()
        empty1:SetShown(#stutters == 0)
        empty1:SetText(Log.On() and L.HIST_NO_STUTTERS or L.HIST_OFF)
        if #stutters == 0 then y = Place(empty1, y, 22) end
        for i = 1, math.min(MAX_STUTTERS, #stutters) do
            local s = stutters[i]
            local r = Take()
            y = Place(r, y, ROW_H)
            r.zebra:SetShown(i % 2 == 0)
            r.when:SetText(Clock(s.t))
            r.what:SetText(s.title or s.addon)
            T.Paint(r.what, (s.addon or ""):find("^Sendit") and "accent" or "text")
            r.value:SetText(L.HIST_FRAMES:format(s.count or 1))
            T.Paint(r.value, (s.count or 1) >= 5 and "danger" or "warning")
            r.where:SetText(s.boss and (s.boss .. ", " .. (s.zone or "")) or s.zone or "")
            T.Paint(r.where, s.boss and "warning" or "textDim")
        end
        y = Place(minuteHead, y + 14, HEAD_H + 4)
        local minutes = Log.Minutes()
        empty2:SetShown(#minutes == 0)
        empty2:SetText(Log.On() and L.HIST_NO_MINUTES or L.HIST_OFF)
        if #minutes == 0 then y = Place(empty2, y, 22) end
        for i = 1, math.min(MAX_MINUTES, #minutes) do
            local m = minutes[i]
            local r = Take()
            y = Place(r, y, ROW_H)
            r.zebra:SetShown(i % 2 == 0)
            r.when:SetText(Clock(m.t))
            r.what:SetText(L.HIST_MINUTE:format(m.fps and math.floor(m.fps + 0.5) or 0, m.share or 0))
            T.Paint(r.what, (m.share or 0) >= 25 and "warning" or "text")
            r.value:SetText("")
            local top = {}
            for k = 1, math.min(3, #(m.top or {})) do
                top[#top + 1] = ("%s %.2f ms"):format(m.top[k].title or m.top[k].addon, m.top[k].cpu or 0)
            end
            r.where:SetText(table.concat(top, ", "))
            T.Paint(r.where, "textDim")
        end
        for i = used + 1, #rows do rows[i]:Hide() end
        content:SetHeight(math.max(1, y))
    end

    function view:Refresh()
        label:SetText(L.HIST_RECORD)
        clear:SetLabel(L.HIST_CLEAR)
        note:SetText(L.HIST_NOTE)
        stutterHead.text:SetText(L.HIST_STUTTERS:upper())
        minuteHead.text:SetText(L.HIST_MINUTES:upper())
        switch:Refresh()
        self:Paint()
    end
    Log.OnChange(function() if view:IsVisible() then view:Refresh() end end)
    return view
end
