--[[
  LockMarks: the instance's closed doors (Doors) on a map view, beside the other marks - a round mark with the key's
  icon (a door a key opens), a padlock (a boss opens it) or a rune (an event opens it). The tooltip names what opens
  it: the key, and whether the bags hold it; the bosses; the event. A shut door the way to the goal walks through
  (Nav.Locked) has its ring in the danger colour and pulses.
  LockMarks.Show(marks, id, place(door) -> x, y | nil)  (marks.locks: the pool; Marks calls it with its other marks)
]]
local _, ns = ...
local T = Sendit.Theme
local L = ns.L
local LockMarks = {}
ns.LockMarks = LockMarks

local SIZE = 20
local MASK = "Interface\\CHARACTERFRAME\\TempPortraitAlphaMask"
local PADLOCK = "Interface\\Icons\\INV_Misc_Key_13"
local RUNE = "Interface\\Icons\\INV_Misc_Rune_01"

local function KeyName(item)
    local name = C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(item)
    return name or ("#" .. item)
end

local function BossNames(after)
    local svc, names = Sendit.Service("dungeons"), {}
    for _, npc in ipairs(after or {}) do
        local info = svc and svc.Boss and svc.Boss(npc)
        names[#names + 1] = info and info.name or tostring(npc)
    end
    return table.concat(names, ", ")
end

local function Tip(self)
    local d = self.door
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(L.lockedDoor, T.Color("text"))
    local r, g, b = T.Color("textDim")
    if d.key then
        local have = ns.Doors.Have(d.key)
        GameTooltip:AddLine(L.doorKey:format(KeyName(d.key)), r, g, b, true)
        local cr, cg, cb = T.Color(have and "success" or "warning")
        GameTooltip:AddLine(have and L.doorKeyHave or L.doorKeyMissing, cr, cg, cb, true)
    end
    if d.after then GameTooltip:AddLine(L.doorAfter:format(BossNames(d.after)), r, g, b, true) end
    if d.event then GameTooltip:AddLine(L.doorEvent, r, g, b, true) end
    if self.onWay then
        local cr, cg, cb = T.Color("danger")
        GameTooltip:AddLine(L.doorOnWay, cr, cg, cb, true)
    end
    GameTooltip:Show()
end

local function Mark(parent)
    local m = CreateFrame("Button", nil, parent)
    m:SetSize(SIZE, SIZE)
    m.ring = T.Circle(m, "textDim", SIZE + 3, "BACKGROUND")
    m.ring:SetPoint("CENTER")
    m.icon = m:CreateTexture(nil, "ARTWORK")
    m.icon:SetSize(SIZE - 2, SIZE - 2)
    m.icon:SetPoint("CENTER")
    pcall(m.icon.SetMask, m.icon, MASK)
    local pulse = m:CreateAnimationGroup()
    pulse:SetLooping("BOUNCE")
    local a = pulse:CreateAnimation("Alpha")
    a:SetFromAlpha(1)
    a:SetToAlpha(0.45)
    a:SetDuration(0.6)
    m.pulse = pulse
    m:SetScript("OnEnter", Tip)
    m:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return m
end

function LockMarks.Show(marks, id, place)
    local shown = 0
    local onWay = {}
    for _, d in ipairs(ns.Nav.Locked and ns.Nav.Locked(id) or {}) do onWay[d] = true end
    for _, d in ipairs(ns.Doors.Of(id)) do
        local x, y = place(d)
        if x then
            shown = shown + 1
            local m = marks:Pool("locks", Mark, shown, 611)
            m.mapX, m.mapY, m.door, m.onWay = x, y, d, onWay[d] or false
            if d.key then
                m.icon:SetTexture((C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(d.key)) or PADLOCK)
            else
                m.icon:SetTexture(d.event and RUNE or PADLOCK)
            end
            local shut = ns.Doors.Shut(id, d)
            m.icon:SetDesaturated(not shut and not d.event)
            T.Paint(m.ring, m.onWay and "danger" or (shut and "warning" or "textDim"))
            if m.onWay and T.Animated() then m.pulse:Play() else m.pulse:Stop() end
            m:Show()
        end
    end
    for i = shown + 1, #marks.locks do marks.locks[i]:Hide() end
end
