--[[
  PixelArt: the season strips at the top of the "What's new" window (XmasBanner, NewYearBanner) - a panel with
  title and line on the left and a small pixel scene on the right. A sprite is a grid of solid textures (a colour
  run of a row = one texture); the scenes' colours are art, not Theme roles. A strip ticks its scene only while
  it is shown (OnUpdate set on show, cleared on hide), and not at all when the design turns animations off.
  PixelArt.Sprite(parent, rows, colors, px[, only]) -> hidden frame of the rows, anchored BOTTOMLEFT
  PixelArt.Strip(parent, spec) -> hidden strip; spec = { sceneW, sceneH, sky = {r,g,b,a}, step,
      build(strip, box), tick(strip, dt) }; strip.box is the clipped scene
  PixelArt.Place(strip, title, line, inset, y) -> height the shown strip takes below y
]]
local _, ns = ...
local T = ns.Theme
local PixelArt = {}
ns.PixelArt = PixelArt

local HEIGHT, GAP = 84, 10

function PixelArt.Sprite(parent, rows, colors, px, only)
    local f = CreateFrame("Frame", nil, parent)
    local w = 0
    for r, row in ipairs(rows) do
        w = math.max(w, #row)
        local x = 1
        while x <= #row do
            local ch = row:sub(x, x)
            local n = 1
            while row:sub(x + n, x + n) == ch do n = n + 1 end
            if ch ~= "." then
                local col = only or colors[ch]
                local t = f:CreateTexture(nil, "ARTWORK")
                t:SetColorTexture(col[1], col[2], col[3], 1)
                t:SetSize(n * px, px)
                t:SetPoint("TOPLEFT", (x - 1) * px, -(r - 1) * px)
            end
            x = x + n
        end
    end
    f:SetSize(w * px, #rows * px)
    f:SetPoint("BOTTOMLEFT")
    f:Hide()
    return f
end

local function Tick(b, elapsed)
    b.wait = b.wait + elapsed
    if b.wait < b.spec.step then return end
    local dt = b.wait
    b.wait = 0
    b.spec.tick(b, dt)
end

function PixelArt.Strip(parent, spec)
    local b = CreateFrame("Frame", nil, parent)
    b.spec = spec
    b:SetHeight(HEIGHT)
    T.Fill(b, "panelAlt", "BACKGROUND"):SetAllPoints()
    local stripe = T.Fill(b, "accent", "ARTWORK")
    stripe:SetPoint("TOPLEFT")
    stripe:SetPoint("BOTTOMLEFT")
    stripe:SetWidth(3)
    b.title = T.Text(b, "heading", "accent")
    b.title:SetPoint("TOPLEFT", 18, -24)
    b.line = T.Text(b, "note", "textDim")
    b.line:SetPoint("TOPLEFT", b.title, "BOTTOMLEFT", 0, -6)
    b.line:SetPoint("RIGHT", b, "RIGHT", -(spec.sceneW + 18), 0)
    b.line:SetWordWrap(true)

    local box = CreateFrame("Frame", nil, b)
    box:SetSize(spec.sceneW, spec.sceneH)
    box:SetPoint("RIGHT", -6, 0)
    if box.SetClipsChildren then box:SetClipsChildren(true) end
    local sky = box:CreateTexture(nil, "BACKGROUND")
    sky:SetColorTexture(spec.sky[1], spec.sky[2], spec.sky[3], spec.sky[4])
    sky:SetAllPoints()
    T.Border(box, "border")
    b.box = box

    b.clock, b.wait = 0, 0
    spec.build(b, box)
    spec.tick(b, 0)
    b:SetScript("OnShow", function(self)
        if T.Animated() then self:SetScript("OnUpdate", Tick) end
    end)
    b:SetScript("OnHide", function(self) self:SetScript("OnUpdate", nil) end)
    b:Hide()
    return b
end

function PixelArt.Place(b, title, line, inset, y)
    b.title:SetText(title)
    b.line:SetText(line)
    b:ClearAllPoints()
    b:SetPoint("TOPLEFT", inset, -y)
    b:SetPoint("RIGHT", -inset, 0)
    b:Show()
    return HEIGHT + GAP
end
