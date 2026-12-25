--[[
  Layout: the journal's geometry from the window size - header (search and filter chips beside the title while
  a search of MIN_SEARCH still fits there, else toolbar lines below it: the search, the chips beside it or wrapped
  onto further lines), list (35 %) and chain (65 %), resize grip.
  Layout.Measure(width, height[, frame]) -> m (without the frame: header line from WIDE on);  Layout.Apply(frame)
  Layout.Enable(frame)
]]
local _, ns = ...
local S = ns.Style
local Layout = {}
ns.Layout = Layout
local WIDE = 1320  -- Measure without a frame
local GAP, MIN_SEARCH = 8, 160
local CHIPS = { "group", "status", "faction", "reward", "favorite", "boost" }

local function ChipWidth(f)
    local sum = 0
    for _, k in ipairs(CHIPS) do sum = sum + f[k]:GetWidth() + GAP end
    return sum - GAP
end

local function Wide(f, w)
    return w - 2 * S.space.pad - f.titleWidth - f.close:GetWidth() - 8 - ChipWidth(f) - GAP >= MIN_SEARCH
end

-- toolbar: the search, then the chips left to right, a chip that does not fit starts the next line
-- -> { search = { x, line, width }, [chip] = { x, line } }, lines
local function Flow(f, w)
    local avail = w - 2 * S.space.pad
    local out, line, x = {}, 0, 0
    local beside = avail - ChipWidth(f) - GAP
    if beside >= MIN_SEARCH then
        out.search, x = { 0, 0, beside }, beside + GAP
    else
        out.search, line = { 0, 0, avail }, 1
    end
    for _, k in ipairs(CHIPS) do
        local cw = f[k]:GetWidth()
        if x > 0 and x + cw > avail then line, x = line + 1, 0 end
        out[k] = { x, line }
        x = x + cw + GAP
    end
    return out, line + 1
end

function Layout.Measure(width, height, f)
    local pad, size = S.space.pad, S.size
    local toolbar, lines = width < WIDE, 1
    if f then
        toolbar = not Wide(f, width)
        lines = toolbar and select(2, Flow(f, width)) or 1
    end
    local top = size.header + (toolbar and lines * size.toolbar or 0)
    local inner = width - 2 * pad - S.space.gap
    local left = math.max(size.minLeft, math.floor(inner * 0.35))
    return { left = left, right = inner - left, x = pad + left + S.space.gap, top = top,
        height = math.max(160, height - top - pad), toolbar = toolbar }
end

local function Controls(f, m, w)
    local pad = S.space.pad
    f.search:ClearAllPoints()
    for _, k in ipairs(CHIPS) do f[k]:ClearAllPoints() end
    if m.toolbar then
        local spots = Flow(f, w)
        local function Y(line) return -(S.size.header + 4 + line * S.size.toolbar) end
        f.search:SetWidth(spots.search[3])
        f.search:SetPoint("TOPLEFT", pad, Y(0))
        for _, k in ipairs(CHIPS) do f[k]:SetPoint("TOPLEFT", pad + spots[k][1], Y(spots[k][2])) end
        return
    end
    local room = w - 2 * pad - f.titleWidth - f.close:GetWidth() - 8 - ChipWidth(f) - GAP
    f.search:SetWidth(math.min(S.size.search, room))
    f.boost:SetPoint("RIGHT", f.close, "LEFT", -8, 0)
    for i = #CHIPS - 1, 1, -1 do f[CHIPS[i]]:SetPoint("RIGHT", f[CHIPS[i + 1]], "LEFT", -GAP, 0) end
    f.search:SetPoint("RIGHT", f.group, "LEFT", -GAP, 0)
end

function Layout.Apply(f)
    local w, h = f:GetWidth(), f:GetHeight()
    local m = Layout.Measure(w, h, f)
    f.metrics = m
    local pad = S.space.pad
    Controls(f, m, w)
    f.list:ClearAllPoints()
    f.list:SetPoint("TOPLEFT", pad, -m.top)
    f.list:SetSize(m.left, m.height)
    f.resultScroll:SetSize(m.left, m.height - S.size.paneHead)
    f.resultScroll.content:SetWidth(m.left)
    f.chain:ClearAllPoints()
    f.chain:SetPoint("TOPLEFT", m.x, -m.top)
    f.chain:SetSize(m.right, m.height)
    f.chainScroll:SetSize(m.right, m.height - S.size.chainHead)
    f.chainScroll.content:SetWidth(m.right)
    f.progress:SetWidth(m.right - 2 * S.space.inner)
end

function Layout.Enable(f)
    f:SetResizable(true)
    local screenW, screenH = UIParent:GetWidth(), UIParent:GetHeight()
    screenW, screenH = screenW > 0 and screenW or 1920, screenH > 0 and screenH or 1080
    f:SetResizeBounds(math.min(680, screenW), math.min(480, screenH), screenW, screenH)
    local db = ns.module.db or {}
    f:SetSize(math.min(screenW, math.max(680, tonumber(db.width) or 960)),
        math.min(screenH, math.max(480, tonumber(db.height) or 720)))
    local grip = CreateFrame("Button", nil, f)
    f.resizeGrip = grip
    grip:SetFrameLevel(f:GetFrameLevel() + 50)
    grip:SetSize(18, 18)
    grip:SetPoint("BOTTOMRIGHT", -2, 2)
    local paintGrip = ns.Icons.Resize(grip)
    grip:SetScript("OnMouseDown", function(_, button) if button == "LeftButton" then f:StartSizing("BOTTOMRIGHT") end end)
    grip:SetScript("OnMouseUp", function()
        f:StopMovingOrSizing()
        if ns.module.db then ns.module.db.width, ns.module.db.height = f:GetWidth(), f:GetHeight() end
    end)
    grip:SetScript("OnEnter", function(self)
        paintGrip(true)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT") GameTooltip:SetText(ns.L.resize, 1, 1, 1, 1, true) GameTooltip:Show()
    end)
    grip:SetScript("OnLeave", function() paintGrip(false) GameTooltip:Hide() end)
    f:SetScript("OnSizeChanged", function() ns.Window:Refresh() end)
end
