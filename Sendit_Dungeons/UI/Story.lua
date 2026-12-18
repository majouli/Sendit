--[[
  Story: the dungeon's story at the top of its page (BossGuide.MapLore, client data) - a caption, the text folded to
  FOLDED lines with "Read more" / "Less" (the choice kept per dungeon while the window lives). Nothing without a story.
  Story.Create(parent, onToggle) -> s;  s:Set(d, width) -> height (0: none);  s:Release()
]]
local _, ns = ...
local T, S = Sendit.Theme, ns.Style
local L = ns.L
local Story = {}
ns.Story = Story

local FOLDED = 4

local function Set(s, d, width)
    local text = d and d.map ~= 0 and ns.BossGuide.MapLore(d.map) or nil
    s:SetShown(text ~= nil)
    if not text then return 0 end
    s.id = d.id
    local open = s.open[d.id] == true
    s:SetWidth(width)
    s.caption:SetText(L.story)
    s.text:SetWidth(width - 24)
    pcall(s.text.SetMaxLines, s.text, open and 0 or FOLDED)
    s.text:SetText(text)
    s.toggle.text:SetText(open and L.storyLess or L.storyMore)
    s.toggle:SetWidth(s.toggle.text:GetStringWidth() + 8)
    local h = 12 + 14 + 6 + s.text:GetStringHeight() + 6 + 16 + 10
    s:SetHeight(h)
    return h
end

function Story.Create(parent, onToggle)
    local s = CreateFrame("Frame", nil, parent)
    s.open = {}
    T.Fill(s, S.surface.card, "BACKGROUND"):SetAllPoints()
    local bar = T.Fill(s, "accent", "ARTWORK", nil, 0.7)
    bar:SetWidth(3)
    bar:SetPoint("TOPLEFT")
    bar:SetPoint("BOTTOMLEFT")
    s.glyph = s:CreateTexture(nil, "ARTWORK")
    s.glyph:SetSize(14, 14)
    s.glyph:SetPoint("TOPLEFT", 12, -11)
    Sendit.Glyphs.Set(s.glyph, "story", "accent")
    s.caption = T.Text(s, S.font.caption, "accent")
    s.caption:SetPoint("TOPLEFT", 32, -12)
    s.text = T.Text(s, S.font.meta, "textDim")
    s.text:SetPoint("TOPLEFT", 12, -32)
    s.text:SetJustifyH("LEFT")
    s.text:SetWordWrap(true)
    s.toggle = CreateFrame("Button", nil, s)
    s.toggle:SetHeight(16)
    s.toggle:SetPoint("BOTTOMLEFT", 12, 8)
    s.toggle.text = T.Text(s.toggle, S.font.caption, "accent")
    s.toggle.text:SetPoint("LEFT")
    s.toggle:SetScript("OnClick", function()
        s.open[s.id] = not s.open[s.id] or nil
        onToggle()
    end)
    s.Set = Set
    function s:Release() self.text:SetText("") end
    return s
end
