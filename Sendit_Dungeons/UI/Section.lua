--[[
  Section: the head of a page section without a box - its caption (textDim) and a hairline from the caption
  to the section's right edge; space and the hairline set sections apart, a surface is kept for cards (notes, the
  boss table).
  Section.Head(frame[, kind, onToggle]) -> sets frame.caption / line (caption at 12,-12); with a kind the caption folds
  the section (Fold: frame.fold, the hairline starts after its chevron)
]]
local _, ns = ...
local T, S = Sendit.Theme, ns.Style
local Section = {}
ns.Section = Section

function Section.Head(f, kind, onToggle)
    f.caption = T.Text(f, S.font.caption, "textDim")
    f.caption:SetPoint("TOPLEFT", 12, -12)
    f.caption:SetWordWrap(false)
    f.line = T.Fill(f, S.surface.hairline, "ARTWORK")
    f.line:SetHeight(1)
    if kind then f.fold = ns.Fold.Attach(f.caption, kind, onToggle) end
    f.line:SetPoint("LEFT", f.fold and f.fold.chevron or f.caption, "RIGHT", 8, 0)
    f.line:SetPoint("RIGHT", f, "TOPRIGHT", -12, -17)  -- level with the caption's middle
end
