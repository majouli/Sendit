--[[
  Section: the head of a page section without a box - its caption (textDim) and a hairline from the caption
  to the section's right edge; space and the hairline set sections apart, a surface is kept for cards (notes, the
  boss table).
  Section.Head(frame) -> sets frame.caption / line (caption at 12,-12)
]]
local _, ns = ...
local T, S = Sendit.Theme, ns.Style
local Section = {}
ns.Section = Section

function Section.Head(f)
    f.caption = T.Text(f, S.font.caption, "textDim")
    f.caption:SetPoint("TOPLEFT", 12, -12)
    f.caption:SetWordWrap(false)
    f.line = T.Fill(f, S.surface.hairline, "ARTWORK")
    f.line:SetHeight(1)
    f.line:SetPoint("LEFT", f.caption, "RIGHT", 8, 0)
    f.line:SetPoint("RIGHT", f, "TOPRIGHT", -12, -17)  -- level with the caption's middle
end
