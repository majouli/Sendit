--[[
  NewsAnim: a flipbook picture on a "What's new" card. entry.animation = { file, cols, rows, frames,
  w, h (one frame in px; the sheet is cols * w by rows * h, both powers of two), seconds (each frame shown),
  name | map (instance map ID: its name as the caption) }; frames run left to right, then down.
  Two textures of its own crossfade (alpha only), stepped by an OnUpdate on its own frame while it is shown;
  with the design's animations off the first frame stands still.
  NewsAnim.New(parent) -> view;  view:Set(animation | nil, width, top) -> height it takes under the text (0: none)
  NewsAnim.Coords(animation, i) -> l, r, t, b of frame i
]]
local _, ns = ...
local T = ns.Theme
local NewsAnim = {}
ns.NewsAnim = NewsAnim

local FADE = 0.5  -- seconds one frame takes to fade over the last

function NewsAnim.Coords(a, i)
    local col, row = (i - 1) % a.cols, math.floor((i - 1) / a.cols)
    return col / a.cols, (col + 1) / a.cols, row / a.rows, (row + 1) / a.rows
end

local function Step(view, elapsed)
    if not T.Animated() then return end
    local a = view.anim
    view.clock = view.clock + elapsed
    if view.clock >= a.seconds then  -- the next frame comes in over the one shown
        view.clock = view.clock - a.seconds
        view.under:SetTexCoord(NewsAnim.Coords(a, view.index))
        view.index = view.index % a.frames + 1
        view.over:SetTexCoord(NewsAnim.Coords(a, view.index))
    end
    view.over:SetAlpha(math.min(1, view.clock / FADE))
end

local View = {}
View.__index = View

function NewsAnim.New(parent)
    local f = CreateFrame("Frame", nil, parent)
    local view = setmetatable({ frame = f }, View)
    view.under = f:CreateTexture(nil, "ARTWORK", nil, 1)
    view.over = f:CreateTexture(nil, "ARTWORK", nil, 2)
    for _, t in ipairs({ view.under, view.over }) do
        t:SetPoint("TOPLEFT", 1, -1)
        t:SetPoint("BOTTOMRIGHT", -1, 1)
    end
    T.Border(f, "border")
    view.label = T.Text(f, "caption", "textDim")
    view.label:SetPoint("TOP", f, "BOTTOM", 0, -4)
    f:SetScript("OnShow", function() if view.moving then f:SetScript("OnUpdate", function(_, e) Step(view, e) end) end end)
    f:SetScript("OnHide", function() f:SetScript("OnUpdate", nil) end)
    f:Hide()
    return view
end

function View:Set(a, width, top)
    local f = self.frame
    f:Hide()
    if not a then return 0 end
    self.anim, self.index, self.clock = a, 1, 0
    self.moving = a.frames > 1 and T.Animated()
    local height = math.floor(width * a.h / a.w + 0.5)
    f:SetSize(width + 2, height + 2)
    f:ClearAllPoints()
    f:SetPoint("TOP", f:GetParent(), "TOP", 0, -top)
    for _, t in ipairs({ self.under, self.over }) do
        t:SetTexture(a[1])
        t:SetTexCoord(NewsAnim.Coords(a, 1))
    end
    self.over:SetAlpha(1)
    self.label:SetText(a.name or (a.map and GetRealZoneText and GetRealZoneText(a.map)) or "")
    f:Show()
    return 10 + height + 2 + 20
end
