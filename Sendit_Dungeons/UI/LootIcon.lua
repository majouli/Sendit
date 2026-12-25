--[[
  LootIcon: one drop - icon in a quality frame, its chance label below, item tooltip. An upgrade while the boost
  runs glows gold with a gold label (only the grid's best one breathes, and only with animations on); an item the
  search hits (Find) or a target focuses (Focus) glows gold too and breathes. The label shows the chance
  (Database.LootKind): a known one as its % (below 0.1 %: "<0.1%"), nothing known as "?", an equal split of a group
  no label (the tooltip says the boss drops one of N). A wish star sits in its corner (WishStar); a right click puts
  the item on the wishlist or takes it off (the tooltip says so). Uncached items show a placeholder and are
  requested; items the server does not have (ns.Missing) stay a grey placeholder.
  LootIcon.Create(parent) -> button;  button:Set(row, label, tip)   row = a Database.Loot row { itemID, chance, kind, n }
    (row.owned: no star, the label in the success colour; row.open(itemID): what a left click does);
    label / tip (optional): a text instead of the chance and a tooltip line;  button.best = true: it breathes
  button:Relevel() (after SetParent: its layers in order again);  button:Clear() (back to the pool: no glow, no row)
  LootIcon.Marks(itemID) -> { upgrade, hit, focus };  LootIcon.Label(row) -> label, tooltip line | nil
  LootIcon.WIDTH / HEIGHT
]]
local _, ns = ...
local T, S = Sendit.Theme, ns.Style
local Icon = {}
ns.LootIcon = Icon
Icon.WIDTH, Icon.HEIGHT = S.size.icon, S.size.icon + S.size.chance + 2
local PULSE = 0.9  -- seconds per half breath of an upgrade's glow
local requested = {}

local function Read(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, a, b, c = pcall(fn, ...)
    if not ok then return nil end
    if issecretvalue and (issecretvalue(a) or issecretvalue(b) or issecretvalue(c)) then return nil end
    return a, b, c
end

local function Info(itemID)
    local api = C_Item or {}
    local name, _, quality = Read(api.GetItemInfo, itemID)
    local icon = Read(api.GetItemIconByID, itemID)
    if not name and not requested[itemID] and api.RequestLoadItemDataByID then
        requested[itemID] = true
        pcall(api.RequestLoadItemDataByID, itemID)
    end
    return name, icon, quality
end
Icon.Info = Info

local TINY = 0.1  -- below this a chance is a world drop table's leftover: "<0.1%"

local function Chance(v)
    if v <= 0 then return "?" end
    if v < TINY then return "<" .. S.Pct(TINY) .. "%" end
    if v >= 10 then return tostring(math.floor(v + 0.5)) .. "%" end
    return S.Pct(v) .. "%"
end

function Icon.Label(row)
    local L = ns.L
    local chance = row[2] or 0
    local kind, n = ns.Database.LootKind(row)
    if kind == "split" and tonumber(n) then return "", L.oneOfTip:format(n) end  -- no figure to show: words in the tip
    if kind == "unknown" or chance <= 0 then return "?", L.chanceUnknown end
    local tip = chance < TINY and ("<" .. S.Pct(TINY)) or S.Pct(chance)
    tip = L.chance:format(tip)
    return Chance(chance), tip
end

local function Tip(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    if ns.Missing.Is(self.itemID) then
        GameTooltip:SetText(ns.L.notOnServer, T.Color("textMuted"))
        GameTooltip:AddLine("ID " .. self.itemID, T.Color("textMuted"))
        GameTooltip:Show()
        return
    end
    GameTooltip:SetHyperlink("item:" .. self.itemID)
    if self.tip then GameTooltip:AddLine(self.tip, T.Color("textDim")) end
    local r = ns.Boost.Item(self.itemID)
    if r then
        if r.gate then GameTooltip:AddLine(ns.L.fromLevel:format(r.gate), T.Color("textDim")) end
        GameTooltip:AddLine(S.Upgrade(r), T.Color("accent"))
        GameTooltip:AddLine(ns.L.detailVs:format(r.label or "?"), 1, 1, 1, true)
    end
    if self.row and self.row.open then GameTooltip:AddLine(ns.L.wishOpenItem, T.Color("textMuted")) end
    if ns.Wishlist then GameTooltip:AddLine(ns.L.wishClick, T.Color("textMuted")) end
    GameTooltip:Show()
end

-- what the icon is for you: upgrade, search hit, focus (each glows gold)
function Icon.Marks(itemID)
    return { upgrade = ns.Boost.Item(itemID) ~= nil, hit = ns.Find.Item(itemID) == true, focus = ns.Focus.Is(itemID) }
end

function Icon.Create(parent)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(Icon.WIDTH, Icon.HEIGHT)
    -- the glow sits on its own frame: its frame alpha pulses (a painted texture keeps its alpha)
    b.glow = CreateFrame("Frame", nil, b)
    b.glow:SetSize(S.size.icon + 6, S.size.icon + 6)
    b.glow:SetPoint("TOP", 0, 3)
    T.Fill(b.glow, "accent", "BACKGROUND", nil, 0.55):SetAllPoints()
    b.pulse = b.glow:CreateAnimationGroup()
    b.pulse:SetLooping("BOUNCE")
    local fade = b.pulse:CreateAnimation("Alpha")
    fade:SetFromAlpha(1)
    fade:SetToAlpha(0.25)
    fade:SetDuration(PULSE)
    fade:SetSmoothing("IN_OUT")
    local box = CreateFrame("Frame", nil, b)
    b.box = box
    box:SetSize(S.size.icon, S.size.icon)
    box:SetPoint("TOP")
    b.icon = box:CreateTexture(nil, "ARTWORK")
    b.icon:SetPoint("TOPLEFT", 1, -1)
    b.icon:SetPoint("BOTTOMRIGHT", -1, 1)
    b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    b.edges = T.Border(box, "border")
    T.Fill(box, "hover", "HIGHLIGHT"):SetAllPoints()
    b.chance = T.Text(b, S.font.caption, "textMuted")
    b.chance:SetPoint("TOP", box, "BOTTOM", 0, -2)
    b.chance:SetWidth(Icon.WIDTH + S.size.iconGap - 2)
    b.chance:SetWordWrap(false)
    function b:Relevel()
        local level = self:GetFrameLevel()
        self.glow:SetFrameLevel(level + 1)
        self.box:SetFrameLevel(level + 2)
        if self.wishStar then self.wishStar:SetFrameLevel(level + 3) end
    end
    b:Relevel()
    function b:Clear()
        self.best, self.row, self.marks = nil, nil, nil
        self.pulse:Stop()
        self.glow:Hide()
    end
    b:SetScript("OnEnter", Tip)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:SetScript("OnClick", function(self, button)
        if button == "RightButton" and self.itemID and ns.Wishlist then ns.Wishlist.Toggle(self.itemID)
        elseif button == "LeftButton" and self.itemID and self.row and self.row.open then self.row.open(self.itemID) end
    end)
    function b:Set(row, label, tip)
        local itemID = row[1]
        self.row, self.itemID, self.label, self.extra = row, itemID, label, tip
        local _, icon, quality = Info(itemID)
        self.icon:SetTexture(icon or "Interface\\Icons\\INV_Misc_QuestionMark")
        self.icon:SetVertexColor(1, 1, 1, icon and 1 or 0.35)
        self.icon:SetDesaturated(ns.Missing.Is(itemID))
        for _, edge in ipairs(self.edges) do
            if quality then
                local r, g, b = Sendit.ItemQuality.Color(quality)
                T.Own(edge)
                edge:SetVertexColor(r, g, b, 0.9)
            else
                T.Paint(edge, "border")
            end
        end
        local marks = Icon.Marks(itemID)
        self.marks = marks
        local found = marks.hit or marks.focus
        self.glow:SetShown(marks.upgrade or found)
        local breathe = (found or marks.upgrade and self.best == true) and T.Animated()
        if breathe and not self.pulse:IsPlaying() then self.pulse:Play()
        elseif not breathe then self.pulse:Stop() end
        local text, what = Icon.Label(row)
        if label then text, what = label, tip end
        self.tip = what
        self.chance:SetText(text)
        if ns.WishStar then ns.WishStar.Attach(self, not row.owned and itemID or nil) end
        T.Paint(self.chance, row.owned and "success" or marks.upgrade and "accent" or "textMuted")
        self:Show()
    end
    return b
end
