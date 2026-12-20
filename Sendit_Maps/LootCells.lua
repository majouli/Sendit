--[[
  LootCells: an item as an icon cell - quality edge, its tooltip, shift-click links it into chat. An upgrade (Sendit
  Upgrade's rating, profile "upgrades" on) shows its gain on a dark strip across the icon's foot ("+4.3%") and a
  green edge; one that needs a higher level its gain muted and that level in the top corner. The boss panel's
  cells have the drop chance under them, the run panel's small ones in the tooltip.
  LootCells.Create(parent, size, compact) -> cell;  cell:SetItem(itemID, chance)
  cell:Paint(ratings) -> "now" (an upgrade) | "later" (one from a higher level) | nil
  LootCells.Wanted() -> upgrades shown (worth rating them);  LootCells.Click(itemID) a modified click on an item
  (shift: its chat link - into the chat typed, else a chat opened with it; others: the client's handler)
]]
local _, ns = ...
local T = Sendit.Theme
local L = ns.L
local LootCells = {}
ns.LootCells = LootCells

local function Quality(itemID)
    local api = C_Item or {}
    local ok, _, _, q = pcall(api.GetItemInfo, itemID)
    if not ok or type(q) ~= "number" then return nil end
    local ok2, r, g, b = pcall(api.GetItemQualityColor, q)
    if ok2 and type(r) == "number" then return r, g, b end
    return nil
end

function LootCells.Wanted() return ns.module.profile.upgrades ~= false end

local function Gain(pct)
    if pct >= 10 then return ("+%d%%"):format(math.floor(pct + 0.5)) end
    return ("+%.1f%%"):format(pct)
end

local Methods = {}

function Methods:SetItem(itemID, chance)
    self.itemID, self.dropChance = itemID, chance
    local api = C_Item or {}
    local icon = api.GetItemIconByID and api.GetItemIconByID(itemID)
    self.icon:SetTexture(icon or 134400)
    if self.chance then self.chance:SetText((chance or 0) > 0 and (math.floor(chance + 0.5) .. "%") or "") end
end

-- quality edge and the gain (ratings: Sendit.ItemRatings.New() | nil)
function Methods:Paint(ratings)
    local r, g, b = Quality(self.itemID)
    for _, edge in ipairs(self.edge) do
        if r then
            T.Own(edge)
            edge:SetVertexColor(r, g, b, 1)
        else
            T.Paint(edge, "border")
        end
    end
    local wanted = LootCells.Wanted() and ratings
    local rating = wanted and ratings.Get(self.itemID)
    local gated = wanted and not rating and ratings.Gated and ratings.Gated(self.itemID)
    local r = rating or gated
    local pct = type(r) == "table" and r.pct
    self.pct = type(pct) == "number" and pct >= 0.05 and pct or nil
    self.gate = self.pct and gated and gated.gate or nil
    self.gain:SetText(self.pct and Gain(self.pct) or "")
    T.Paint(self.gain, self.gate and "textMuted" or "success")
    self.strip:SetShown(self.pct ~= nil)
    self.level:SetText(self.gate and tostring(self.gate) or "")
    if not self.pct then return nil end
    if self.gate then return "later" end
    for _, edge in ipairs(self.edge) do T.Paint(edge, "success") end  -- an upgrade now: the edge turns green
    return "now"
end

-- a modified click on an item: the chat link (into the chat being typed, else a chat opened with it), the dressing
-- room and the like through the client's own handler; an item the client has not loaded links once it is there
function LootCells.Click(itemID)
    if not itemID then return end
    local ok, _, link = pcall((C_Item or {}).GetItemInfo, itemID)
    if not (ok and link) then
        local item = Item and Item.CreateFromItemID and Item:CreateFromItemID(itemID)
        if item and not item:IsItemEmpty() then
            local chat = IsModifiedClick("CHATLINK")
            item:ContinueOnItemLoad(function() if chat then LootCells.Link(itemID, item:GetItemLink()) end end)
        end
        return
    end
    if IsModifiedClick("CHATLINK") then return LootCells.Link(itemID, link) end
    local handle = _G["HandleModifiedItemClick"]
    if handle then pcall(handle, link) end
end

function LootCells.Link(itemID, link)
    local util = _G["ChatFrameUtil"]
    if type(util) == "table" and util.LinkItem then return pcall(util.LinkItem, itemID, link) end
    local insert = _G["ChatEdit_InsertLink"]  -- clients before the chat util
    if insert then pcall(insert, link) end
end

function LootCells.Create(parent, size, compact)
    local cell = CreateFrame("Button", nil, parent)
    for name, fn in pairs(Methods) do cell[name] = fn end
    cell:SetSize(size, size)
    cell.icon = cell:CreateTexture(nil, "ARTWORK")
    cell.icon:SetPoint("TOPLEFT", 1, -1)
    cell.icon:SetPoint("BOTTOMRIGHT", -1, 1)
    cell.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    cell.edge = T.Border(cell, "border")
    cell.strip = T.Fill(cell, "bg", "OVERLAY", 1, 0.82)  -- the gain's ground across the icon's foot
    cell.strip:SetPoint("BOTTOMLEFT", 1, 1)
    cell.strip:SetPoint("BOTTOMRIGHT", -1, 1)
    cell.strip:SetHeight(compact and 11 or 14)
    cell.strip:Hide()
    cell.gain = T.Text(cell, compact and "caption" or "small", "success", "OVERLAY")
    cell.gain:SetPoint("CENTER", cell.strip, "CENTER", 0, 0)
    cell.level = T.Text(cell, "caption", "warning", "OVERLAY")  -- the level a later upgrade waits for
    cell.level:SetPoint("TOPRIGHT", -2, -2)
    if not compact then
        cell.chance = T.Text(cell, "small", "textMuted")
        cell.chance:SetPoint("TOP", cell, "BOTTOM", 0, -2)
    end
    cell:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        pcall(GameTooltip.SetItemByID, GameTooltip, self.itemID)
        if compact then
            if (self.dropChance or 0) > 0 then
                GameTooltip:AddLine(L.dropChance:format(math.floor(self.dropChance + 0.5)), T.Color("textDim"))
            end
            if self.gate then
                GameTooltip:AddLine(L.upgradeLater:format(self.gate, self.pct), T.Color("textDim"))
            elseif self.pct then
                GameTooltip:AddLine(L.upgradeGain:format(self.pct), T.Color("success"))
            end
        end
        GameTooltip:Show()
    end)
    cell:SetScript("OnLeave", function() GameTooltip:Hide() end)
    cell:SetScript("OnClick", function(self) LootCells.Click(self.itemID) end)
    return cell
end
