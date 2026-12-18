--[[
  SideToggle: folds the map window's instance list away - a drawer tab on the divider (chevron, gold on hover); folding
  fades the list out and slides the divider to the edge, the map takes the room; unfolding slides back, then fades
  the list in.  SideToggle.Create(frame, list, split, mapArea, side, store) -> tab;  store.listFolded keeps the state;
  tab:Fold(on, instant)
]]
local _, ns = ...
local T, W = Sendit.Theme, Sendit.Widgets
local L = ns.L
local SideToggle = {}
ns.SideToggle = SideToggle

local TAB_W, TAB_H, SLIDE, FADE = 14, 52, 0.22, 0.12

local function Smooth(p) return p * p * (3 - 2 * p) end

function SideToggle.Create(frame, list, split, mapArea, side, store)
    local header = ns.WindowHeader.HEIGHT
    local function Place(w)
        split:SetPoint("TOPLEFT", w, -header)
        split:SetPoint("BOTTOMLEFT", w, 0)
        mapArea:SetPoint("TOPLEFT", w + 1, -header - 1)
    end

    local tab = CreateFrame("Button", nil, frame)
    tab:SetSize(TAB_W, TAB_H)
    tab:SetPoint("LEFT", split, "RIGHT", 0, 0)
    tab:SetPoint("TOP", mapArea, "CENTER", 0, TAB_H / 2)
    tab:SetFrameLevel(mapArea:GetFrameLevel() + 30)
    tab.bg = T.Fill(tab, "panel", "BACKGROUND")
    tab.bg:SetAllPoints()
    tab.edges = T.Border(tab, "border")
    tab.edges[3]:Hide()  -- the divider is its left edge
    tab.chevron = W.Chevron(tab, "textDim", "left")
    tab.chevron:SetPoint("CENTER")

    local function Look(self)
        local lit = self:IsMouseOver()
        for _, line in ipairs(self.chevron.lines) do T.Paint(line, lit and "accent" or "textDim") end
        for _, e in ipairs(self.edges) do T.Paint(e, lit and "accent" or "border") end
    end
    local width = store.listFolded and 0 or side
    local from, to, at, fading
    local function Done()
        tab:SetScript("OnUpdate", nil)
        Place(to)
        list:SetShown(to > 0)
        list:SetAlpha(1)
    end
    local function Step(self, dt)
        at = at + dt
        if to == 0 and at < FADE then  -- folding: the list fades first, then the divider moves
            list:SetAlpha(1 - at / FADE)
            return
        end
        local t0 = to == 0 and FADE or 0
        local p = math.min(1, (at - t0) / SLIDE)
        width = from + (to - from) * Smooth(p)
        Place(width)
        if to == 0 then list:Hide() end
        if p >= 1 then
            if to > 0 and not fading then  -- unfolding: the list fades in once the room is there
                fading, at = true, 0
                list:SetAlpha(0)
                list:Show()
                self:SetScript("OnUpdate", function(_, d)
                    at = at + d
                    list:SetAlpha(math.min(1, at / FADE))
                    if at >= FADE then Done() end
                end)
                return
            end
            Done()
        end
    end

    function tab:Fold(on, instant)
        store.listFolded = on or nil
        self.chevron:Point(on and "right" or "left")
        from, to, at, fading = width, on and 0 or side, 0, nil
        if instant or not T.Animated() then
            width = to
            return Done()
        end
        self:SetScript("OnUpdate", Step)
    end
    tab:SetScript("OnClick", function(self) self:Fold(not store.listFolded) end)
    tab:SetScript("OnEnter", function(self)
        Look(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(store.listFolded and L.listShow or L.listHide, T.Color("text"))
        GameTooltip:Show()
    end)
    tab:SetScript("OnLeave", function(self)
        Look(self)
        GameTooltip:Hide()
    end)
    Look(tab)
    tab:Fold(store.listFolded, true)
    return tab
end
