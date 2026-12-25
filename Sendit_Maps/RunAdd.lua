--[[
  RunAdd: the bosses to add to the player's own run picked (OwnTours), under the run panel's cards - each boss of the
  instance not in it yet (only its wing's once it has a boss) as a dimmed row with a "+"; a click puts it last.
  RunAdd.Attach(part) its rows on the part;  part:PlaceAdd(y, width) -> y below them;  part:HideAdd()
]]
local _, ns = ...
local T = Sendit.Theme
local L = ns.L
local RunAdd = {}
ns.RunAdd = RunAdd

local ROW = 24

local function Info(npc)
    local svc = Sendit.Service("dungeons")
    return svc and svc.Boss and svc.Boss(npc) or nil
end

-- the own run picked and the bosses it can still take -> own run, { walk boss, ... } | nil
local function Candidates(id)
    local t = id and ns.TourBar.Picked(id)
    if not (t and t.name) then return nil end
    local own
    for _, o in ipairs(ns.OwnTours.Of(id)) do if o.name == t.name then own = o end end
    local w = own and ns.BossOrder.Walks(id)
    if not w then return nil end
    local have, out = {}, {}
    for _, npc in ipairs(own.stops) do have[npc] = true end
    for _, b in ipairs(w.bosses) do
        if not have[b.npc] and (not own.wing or b.wing == own.wing or (b.wing or 0) == 0) then
            have[b.npc] = true
            out[#out + 1] = b
        end
    end
    return own, out
end

local function Row(part)
    local r = CreateFrame("Button", nil, part.content)
    r:SetHeight(ROW)
    T.Fill(r, "hover", "HIGHLIGHT"):SetAllPoints()
    r.plus = T.Text(r, "label", "accent")
    r.plus:SetPoint("LEFT", 8, 0)
    r.plus:SetText("+")
    r.text = T.Text(r, "label", "textDim")
    r.text:SetPoint("LEFT", 26, 0)
    r.text:SetPoint("RIGHT", -6, 0)
    r.text:SetJustifyH("LEFT")
    r.text:SetWordWrap(false)
    r:SetScript("OnEnter", function(self) T.Paint(self.text, "text") end)
    r:SetScript("OnLeave", function(self) T.Paint(self.text, "textDim") end)
    r:SetScript("OnClick", function(self)
        local id = part.id
        local own = Candidates(id)
        if not own then return end
        ns.OwnTours.Add(id, own.name, self.boss.npc, self.boss.wing)
        if ns.TourBar.Picked(id) then ns.TourBar.Refresh(id) return end
        for _, t in ipairs(ns.Tours.Of(id) or {}) do  -- the first boss gave the run its wing: picked again by it
            if t.name == own.name then ns.TourBar.Pick(id, t) end
        end
    end)
    return r
end

local Part = {}

function Part:PlaceAdd(y, width)
    local own, list = Candidates(self.id)
    local shown = own ~= nil and #list > 0
    self.addHead:SetShown(shown)
    for _, r in ipairs(self.addRows) do r:Hide() end
    if not shown then return y end
    self.addHead:ClearAllPoints()
    self.addHead:SetPoint("TOPLEFT", 4, -(y + 6))
    y = y + 22
    for k, b in ipairs(list or {}) do
        local r = self.addRows[k] or Row(self)
        self.addRows[k] = r
        r.boss = b
        local info = Info(b.npc)
        r.text:SetText(info and info.name or ("#" .. b.npc))
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", 0, -y)
        r:SetWidth(width)
        r:Show()
        y = y + ROW
    end
    return y
end

function Part:HideAdd()
    self.addHead:Hide()
    for _, r in ipairs(self.addRows) do r:Hide() end
end

function RunAdd.Attach(part)
    for name, fn in pairs(Part) do part[name] = fn end
    part.addRows = {}
    part.addHead = T.Text(part.content, "caption", "textMuted")
    part.addHead:Hide()
end

function RunAdd.Texts(part) part.addHead:SetText(L.routeAdd:upper()) end
