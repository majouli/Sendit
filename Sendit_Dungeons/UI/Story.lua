--[[
  Story: the dungeon's story on its overview (BossGuide.MapLore, client data) - a section head (Section), the text folded
  to FOLDED lines; "Read more" / "Less" only when the folded text is clipped (the choice kept per dungeon while the
  window lives). Nothing without a story.
  Story.Create(parent, onToggle) -> s;  s:Set(d, width) -> height (0: none);  s:Release()
  Story.Clipped(fontString, lines) -> the text does not fit in that many lines
]]
local _, ns = ...
local T, S = Sendit.Theme, ns.Style
local L = ns.L
local Story = {}
ns.Story = Story

local FOLDED = 4

function Story.Clipped(fs, lines)
    local ok, cut = pcall(fs.IsTruncated, fs)
    if ok and type(cut) == "boolean" then return cut end
    local _, size = fs:GetFont()
    return fs:GetStringHeight() > lines * ((size or 12) + 2) + 1
end

local function Set(s, d, width)
    local text = d and d.map ~= 0 and ns.BossGuide.MapLore(d.map) or nil
    s:SetShown(text ~= nil)
    if not text then return 0 end
    s.id = d.id
    local open = s.open[d.id] == true
    s:SetWidth(width)
    s.caption:SetText(L.story)
    s.text:SetWidth(width - 24)
    pcall(s.text.SetMaxLines, s.text, FOLDED)
    s.text:SetText(text)
    local clipped = Story.Clipped(s.text, FOLDED)
    if open then
        pcall(s.text.SetMaxLines, s.text, 0)
        s.text:SetText(text)
    end
    local toggle = clipped or open
    s.toggle:SetShown(toggle)
    s.toggle.text:SetText(open and L.storyLess or L.storyMore)
    s.toggle:SetWidth(s.toggle.text:GetStringWidth() + 8)
    local h = 12 + 14 + 6 + s.text:GetStringHeight() + 10 + (toggle and 22 or 0)
    s:SetHeight(h)
    return h
end

function Story.Create(parent, onToggle)
    local s = CreateFrame("Frame", nil, parent)
    s.open = {}
    ns.Section.Head(s)
    s.text = T.Text(s, S.font.meta, "textDim")
    s.text:SetPoint("TOPLEFT", 12, -32)
    s.text:SetJustifyH("LEFT")
    s.text:SetWordWrap(true)
    s.toggle = CreateFrame("Button", nil, s)
    s.toggle:SetHeight(16)
    s.toggle:SetPoint("BOTTOMLEFT", 12, 8)
    s.toggle.text = T.Text(s.toggle, S.font.caption, "textDim")
    s.toggle.text:SetPoint("LEFT")
    s.toggle:SetScript("OnClick", function()
        s.open[s.id] = not s.open[s.id] or nil
        onToggle()
    end)
    s.Set = Set
    function s:Release() self.text:SetText("") end
    return s
end
