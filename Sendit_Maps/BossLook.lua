--[[
  BossLook: how a boss entry of BossLine looks and acts in the boss bar and its list - portrait, ring in its leg's
  colour, tooltip lines, the click that shows the way there or turns it off.
  BossLook.Face(tex, info);  BossLook.Ring(tex, entry);  BossLook.Tip(owner, title, lines...);  BossLook.Yards(n) -> text;
  BossLook.About(id, entry) -> the tooltip's lines under the name | nil;  BossLook.Toggle(id, entry) (a suggested way:
  taken as the player's own);  BossLook.Distance(entry) -> its yards, or that no walk from here reaches it | nil;
  BossLook.Leg(entry) -> its leg's number in the leg's colour ("" without a leg)
]]
local _, ns = ...
local T = Sendit.Theme
local L = ns.L
local BossLook = {}
ns.BossLook = BossLook

local SKULL = "Interface\\TargetingFrame\\UI-TargetingFrame-Skull"

function BossLook.Face(tex, info)
    local fn = _G["SetPortraitTextureFromCreatureDisplayID"]
    if not (fn and info and (info.display or 0) > 0 and pcall(fn, tex, info.display)) then tex:SetTexture(SKULL) end
end

function BossLook.Ring(tex, e)
    if e and e.leg then
        T.Own(tex)
        tex:SetVertexColor(ns.TourBar.Color(e.leg))
    else
        T.Paint(tex, "accent")
    end
end

function BossLook.Tip(owner, title, ...)
    GameTooltip:SetOwner(owner, "ANCHOR_BOTTOM")
    GameTooltip:SetText(title, T.Color("text"))
    local r, g, b = T.Color("textDim")
    for i = 1, select("#", ...) do
        local line = select(i, ...)
        if line then GameTooltip:AddLine(line, r, g, b, true) end
    end
    GameTooltip:Show()
end

function BossLook.Yards(n) return L.tourYards:format(math.floor(n + 0.5)) end

function BossLook.Distance(e)
    if e.off then return L.unreachable end
    return e.yards and BossLook.Yards(e.yards) or nil
end

-- yards and leg, then how it comes if it is not simply there (BossAppear)
function BossLook.About(id, e)
    local parts = {}
    parts[#parts + 1] = BossLook.Distance(e)
    if e.leg then parts[#parts + 1] = L.bossBarLeg:format(e.leg) end
    local lines = {}
    if #parts > 0 then lines[1] = table.concat(parts, ", ") end
    local appear = ns.BossAppear.Of(id, e.npc, e.info)
    if appear then lines[#lines + 1] = appear.text end
    lines[#lines + 1] = ns.Reals.Line(e.npc, e.info.enc)
    return #lines > 0 and table.concat(lines, "\n") or nil
end

-- the way to a boss, or off when it is the one the way leads to (a suggested way: taken)
function BossLook.Toggle(id, e)
    if not ns.BossLine.Leads(id, e) then return ns.Nav.ToBoss(id, e.npc) end
    if ns.Nav.Goal().suggested then return ns.Nav.Take() end
    ns.Nav.Clear()
end

function BossLook.Leg(e)
    if not e.leg then return "" end
    local r, g, b = ns.TourBar.Color(e.leg)
    return ("|cff%02x%02x%02x%d|r  "):format(math.floor(r * 255), math.floor(g * 255), math.floor(b * 255), e.leg)
end
