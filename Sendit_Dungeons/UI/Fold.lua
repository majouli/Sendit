--[[
  Fold: a boss page section folded by a click on its caption, a chevron beside it (down: open, right: folded). The state
  is kept per section kind ("tactics", "abilities", "loot", "runs") in the account db (folded[kind] = true); a folded
  section shows its caption only. "Typical fight" ("runs") starts folded: once opened it is kept open (folded[kind] = false).
  Fold.Open(kind) -> bool;  Fold.Toggle(kind)
  Fold.Attach(caption, kind, onToggle[, store]) -> button over the caption text (a font string) and its chevron;
    button:Paint() turns the chevron to the state;  onToggle() after a click (the page lays out again);  store: another
    { Open(kind), Toggle(kind) } (default Fold)
]]
local _, ns = ...
local W = Sendit.Widgets
local Fold = {}
ns.Fold = Fold
local FOLDED = { runs = true }  -- kinds that start folded

local function Db()
    local db = ns.module and ns.module.db
    if db and type(db.folded) ~= "table" then db.folded = {} end
    return db and db.folded
end

function Fold.Open(kind)
    local folded = Db()
    local kept = folded and folded[kind]
    if kept == nil then return not FOLDED[kind] end
    return not kept
end

function Fold.Toggle(kind)
    local folded = Db()
    if not folded then return end
    local fold = Fold.Open(kind)
    if fold == (FOLDED[kind] == true) then folded[kind] = nil else folded[kind] = fold end
end

function Fold.Attach(caption, kind, onToggle, store)
    store = store or Fold
    local b = CreateFrame("Button", nil, caption:GetParent())
    b:SetPoint("TOPLEFT", caption, "TOPLEFT", -2, 3)
    b:SetPoint("BOTTOMRIGHT", caption, "BOTTOMRIGHT", 16, -3)
    b.chevron = W.Chevron(b, "textDim", "down")
    b.chevron:SetPoint("LEFT", caption, "RIGHT", 6, 0)
    b.kind = kind
    function b:Paint() self.chevron:Point(store.Open(kind) and "down" or "right") end
    b:SetScript("OnClick", function(self)
        store.Toggle(kind)
        self:Paint()
        if onToggle then onToggle() end
    end)
    b:Paint()
    return b
end
