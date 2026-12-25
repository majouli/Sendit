--[[
  Toolbar: the browser's header - emblem, name, search, the Filter (which dungeons the list holds; "For me" orders them
  by what a run gives this character, ForMe, and starts the boost when it is off) and Boost chips, the
  set filter (SetButton; starting the boost turns it off), close. Boost opens the suite's boost dialog (Sendit.BoostDialog: threshold, preview levels,
  armour types, slots).
  Toolbar.Create(frame, on)   on = { search(text), refilter(), restart(), picked() -> the dungeon on screen }
  Toolbar.Update(frame);  Toolbar.Filter() -> the list filter key (ListModel.Filter);  Toolbar.FilterLabel() -> the chip's text
]]
local _, ns = ...
local L, S = ns.L, ns.Style
local T, W = Sendit.Theme, Sendit.Widgets
local Toolbar = {}
ns.Toolbar = Toolbar
local AHEAD = { { 0, "0" }, { 3, "+3" }, { 5, "+5" }, { 10, "+10" },  -- levels above yours; 60 = every level
    { 60, function() return L.aheadAll end } }

function Toolbar.Filter() return ns.ListModel.Filter() end

-- the list filters only: armour types belong to the boost (its dialog)
local function FilterOptions()
    return { { "all", L.filterAll }, { "fits", L.filterFits }, { "dungeons", L.filterDungeons },
        { "raids", L.filterRaids }, { "forme", L.filterForMe } }
end

function Toolbar.FilterLabel()
    for _, o in ipairs(FilterOptions()) do if o[1] == Toolbar.Filter() then return o[2] end end
    return L.filterAll
end

local function Tip(chip, title, text)
    chip.tip = function(tip)
        tip:SetText(title, T.Color("text"))
        tip:AddLine(text(), T.Color("textDim"))
    end
end

local cfg
local function BoostDialog(anchor, on)
    GameTooltip:Hide()
    cfg = cfg or { L = L, boost = ns.Boost,
        ahead = AHEAD,
        onChange = function() on.refilter() end,
        onStart = function()
            ns.Sets.Pick(nil)  -- the boost rates everything: the set filter goes off
            ns.Boost.Start(on.picked and on.picked())
            on.restart()
        end,
        onEnd = function()
            ns.Boost.Stop()
            on.refilter()
        end }
    Sendit.BoostDialog.Toggle(anchor, cfg)
end

function Toolbar.Create(frame, on)
    local emblem = frame:CreateTexture(nil, "ARTWORK")
    emblem:SetTexture("Interface\\AddOns\\Sendit_Dungeons\\Media\\Icon")
    emblem:SetSize(26, 26)
    emblem:SetPoint("TOPLEFT", S.space.pad, -13)
    local title = T.Text(frame, S.font.window, "accent")
    title:SetPoint("LEFT", emblem, "RIGHT", 10, 0)
    title:SetText("Sendit Dungeons")
    frame.titleWidth = 36 + title:GetStringWidth()
    frame.close = W.Close(frame, function() frame:Hide() end)
    frame.close:SetPoint("TOPRIGHT", -10, -13)
    frame.search = W.Search(frame, L.search, on.search)
    frame.search:SetHeight(26)
    T.SetFont(frame.search, 12)
    frame.filter = W.Chip(frame, function(self)
        W.ShowMenu(self, FilterOptions(), Toolbar.Filter(), function(key)
            ns.State.Set("filter", key)
            if key == "forme" and not ns.Boost.Active() and ns.Boost.Start(on.picked and on.picked()) then
                on.restart()
            else
                on.refilter()
            end
        end)
    end)
    Tip(frame.filter, L.filterTitle, function()
        return Toolbar.Filter() == "forme" and (L.filterTip .. "\n\n" .. L.forMeHelp) or L.filterTip
    end)
    frame.sets = ns.SetButton.Create(frame, on.refilter)
    frame.boost = W.Chip(frame, function(self) BoostDialog(self, on) end)
    frame:HookScript("OnHide", function() Sendit.BoostDialog.Hide() end)
    Tip(frame.boost, L.boost, function()
        local svc = Sendit.Service("upgrade")
        return svc and L.boostHelp:format(svc.Spec() or "?") or L.boostNeedsUpgrade
    end)
    local line = T.Fill(frame, S.surface.hairline, "BORDER")
    line:SetPoint("TOPLEFT", 0, -S.size.header)
    line:SetPoint("TOPRIGHT", 0, -S.size.header)
    line:SetHeight(1)
    -- the drag area must not cover the controls
    for _, control in ipairs({ frame.search, frame.filter, frame.sets, frame.boost, frame.close }) do
        control:SetFrameLevel(frame.drag:GetFrameLevel() + 2)
    end
end

function Toolbar.Update(frame)
    frame.filter:SetLabel(Toolbar.FilterLabel(), Toolbar.Filter() ~= "all")
    frame.sets:Update()
    local boosting = ns.Boost.Active()
    local label = boosting and L.boostOn:format(S.Threshold()) or L.boost
    if boosting and ns.Boost.Stale() then label = label .. " (" .. L.stale .. ")" end
    frame.boost:SetLabel(label, boosting)
end
