--[[
  Toolbar: the browser's header - emblem, name, search, the Filter (list filter + armour types) and Boost chips, the set filter (SetButton), close. Boost opens
  the suite's boost dialog (Sendit.BoostDialog: threshold, preview levels, armour types, slots).
  Toolbar.Create(frame, on)   on = { search(text), refilter(), restart(), picked() -> the dungeon on screen }
  Toolbar.Update(frame);  Toolbar.Filter() -> the list filter key
]]
local _, ns = ...
local L, S = ns.L, ns.Style
local T, W = Sendit.Theme, Sendit.Widgets
local Toolbar = {}
ns.Toolbar = Toolbar
local AHEAD = { { 0, "0" }, { 3, "+3" }, { 5, "+5" }, { 10, "+10" },  -- levels above yours; 60 = every level
    { 60, function() return L.aheadAll end } }

local KEYS = { all = true, fits = true, dungeons = true, raids = true }
function Toolbar.Filter()
    local key = ns.module.db and ns.module.db.filter
    return KEYS[key] and key or "all"
end

-- the list filters, then the armour types (toggles, the boost's own: they narrow the set filter too)
local function FilterOptions()
    local out = { { "all", L.filterAll }, { "fits", L.filterFits }, { "dungeons", L.filterDungeons },
        { "raids", L.filterRaids } }
    for _, sub in ipairs(Sendit.GearSlots.ARMOR) do out[#out + 1] = { sub, Sendit.GearSlots.ArmorLabel(sub) } end
    return out
end

local function FilterLabel()
    local label = L.filterAll
    for _, o in ipairs(FilterOptions()) do if o[1] == Toolbar.Filter() then label = o[2] end end
    local on = {}
    for _, sub in ipairs(Sendit.GearSlots.ARMOR) do
        if ns.Boost.Armor(sub) then on[#on + 1] = Sendit.GearSlots.ArmorLabel(sub) end
    end
    if #on < #Sendit.GearSlots.ARMOR then label = label .. ", " .. table.concat(on, ", ") end
    return label
end

local function Picked(key)
    if type(key) == "number" then return ns.Boost.Armor(key) end
    return key == Toolbar.Filter()
end

local function Armoured()
    for _, sub in ipairs(Sendit.GearSlots.ARMOR) do if not ns.Boost.Armor(sub) then return true end end
    return false
end

local function Tip(chip, title, text)
    chip:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:SetText(title, 1, 0.82, 0)
        GameTooltip:AddLine(text(), 1, 1, 1, true)
        GameTooltip:Show()
    end)
    chip:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

local cfg
local function BoostDialog(anchor, on)
    GameTooltip:Hide()
    cfg = cfg or { L = L, boost = ns.Boost,
        ahead = AHEAD,
        onChange = function() on.refilter() end,
        onStart = function()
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
    emblem:SetTexture("Interface\\Icons\\INV_Misc_Head_Dragon_01")
    emblem:SetSize(26, 26)
    emblem:SetPoint("TOPLEFT", S.space.pad, -13)
    emblem:SetTexCoord(0.08, 0.92, 0.08, 0.92)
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
        W.ShowMenu(self, FilterOptions(), Picked, function(key)
            if type(key) == "number" then
                ns.Boost.SetArmor(key, not ns.Boost.Armor(key))
            elseif ns.module.db then
                ns.module.db.filter = key
            end
            on.refilter()
        end)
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
    frame.filter:SetLabel(FilterLabel(), Toolbar.Filter() ~= "all" or Armoured())
    frame.sets:Update()
    local boosting = ns.Boost.Active()
    local label = boosting and L.boostOn:format(S.Threshold()) or L.boost
    if boosting and ns.Boost.Stale() then label = label .. " (" .. L.stale .. ")" end
    frame.boost:SetLabel(label, boosting)
end
