--[[
  BossRows: the parts of the boss card's body (BossPanel), each laying itself out at a given width and saying its height.
  BossRows.Caption(parent[, kind, onToggle]) -> c;  c.text  a caption between two hairlines: ── TEXT ──; with a kind
    a button that folds its section (BossFold), a chevron after the text (down: open, right: folded); c:Paint() turns
    it to the state, onToggle() after a click
  BossRows.Note(parent, role) -> n;  n:Set(text, icon, width) -> height  a framed note, a bar in the role's colour
  BossRows.Ability(parent) -> r;  r:Set(spellID, width) -> height | nil  icon, name, its hints and description (Sendit
    Dungeons' data language, else the client's own)
    (nil: the client lacks the spell; a missing description is asked for once and comes with SPELL_DATA_LOAD_RESULT);
    hover shows the spell's tooltip, Shift-click puts its link into the chat (the dungeons service's InsertSpell)
  BossRows.Loot(parent) -> r;  r:Set(itemID, chance, width);  r:Paint(ratings)  icon, name in its quality's colour,
    slot and type, drop chance, what it gains you
  BossRows.Known(spellID) -> the client has the spell (an ability row shows it);  BossRows.LOOT = a loot row's height
  BossRows.Ask(spellID) the client asked for a spell's description once (it comes with SPELL_DATA_LOAD_RESULT)
  BossRows.Prepare(id) the descriptions of every boss's abilities in an instance asked for, a few a frame (the map
    showing it: by a click on a boss they are there, the card opens whole)
]]
local _, ns = ...
local T = Sendit.Theme
local Safe = Sendit.Safe
local BossRows = {}
ns.BossRows = BossRows

local SPELL = 30        -- an ability's round icon
local ICON = 32         -- a loot row's icon
local NOTE_TEXT = 44    -- a note's bar, icon and margins beside its text
local LOOT_CHANCE = 54  -- a loot row's gap after the icon and its chance column
local MASK = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
BossRows.LOOT = ICON + 10

local ASK_PER_FRAME = 8
local asked = {}  -- spells whose text was asked for: once each (a spell without one answers again and again)

function BossRows.Ask(id)
    local api = C_Spell or {}
    if asked[id] or not api.RequestLoadSpellData then return end
    asked[id] = true
    Safe.Call(api.RequestLoadSpellData, id)
end

local queue, asker = {}, CreateFrame("Frame")
asker:Hide()
asker:SetScript("OnUpdate", function(self)
    for _ = 1, ASK_PER_FRAME do
        local id = table.remove(queue)
        if not id then return self:Hide() end
        BossRows.Ask(id)
    end
end)

function BossRows.Prepare(id)
    for _, b in ipairs(ns.Spots.Of(id, "boss")) do
        local info = ns.BossFacts.Info(b.npc)
        for _, spell in ipairs(info and info.spells or {}) do
            if not asked[spell] then queue[#queue + 1] = spell end
        end
    end
    if #queue > 0 then asker:Show() end
end

function BossRows.Caption(parent, kind, onToggle)
    local c = CreateFrame(kind and "Button" or "Frame", nil, parent)
    c:SetHeight(16)
    c.text = T.Text(c, "caption", "accent")
    c.text:SetPoint("CENTER", kind and -6 or 0, 0)
    local after = c.text
    c.kind = kind
    if kind then
        c.chevron = Sendit.Widgets.Chevron(c, "accent", "down")
        c.chevron:SetPoint("LEFT", c.text, "RIGHT", 6, 0)
        after = c.chevron
        function c:Paint() self.chevron:Point(ns.BossFold.Open(kind) and "down" or "right") end
        c:SetScript("OnClick", function(self)
            ns.BossFold.Toggle(kind)
            self:Paint()
            if onToggle then onToggle() end
        end)
        c:Paint()
    end
    local left = T.Fill(c, "divider", "ARTWORK")
    left:SetHeight(1)
    left:SetPoint("LEFT")
    left:SetPoint("RIGHT", c.text, "LEFT", -8, 0)
    local right = T.Fill(c, "divider", "ARTWORK")
    right:SetHeight(1)
    right:SetPoint("LEFT", after, "RIGHT", 8, 0)
    right:SetPoint("RIGHT")
    return c
end

local function SetNote(n, text, icon, width)
    n.icon:SetTexture(icon)
    n:SetWidth(width)
    n.text:SetWidth(width - NOTE_TEXT)  -- the width first: the height is measured at it
    n.text:SetText(text)
    local h = math.max(32, n.text:GetStringHeight() + 14)
    n:SetHeight(h)
    return h
end

function BossRows.Note(parent, role)
    local n = CreateFrame("Frame", nil, parent)
    T.Fill(n, "panelAlt", "BACKGROUND"):SetAllPoints()
    local bar = T.Fill(n, role, "ARTWORK")
    bar:SetWidth(3)
    bar:SetPoint("TOPLEFT")
    bar:SetPoint("BOTTOMLEFT")
    n.icon = n:CreateTexture(nil, "ARTWORK")
    n.icon:SetSize(18, 18)
    n.icon:SetPoint("TOPLEFT", 10, -7)
    n.text = T.Text(n, "small", "text")
    n.text:SetPoint("TOPLEFT", n.icon, "TOPRIGHT", 8, 0)
    n.text:SetJustifyH("LEFT")
    n.text:SetWordWrap(true)
    n.Set = SetNote
    return n
end

-- whether the client has a spell (its icon): an ability row shows it
function BossRows.Known(id)
    return Safe.Call((C_Spell or {}).GetSpellTexture or _G["GetSpellTexture"], id) ~= nil
end

-- a spell's icon (the client's), name and description (Dungeons' data language, else the client's; nil: the client
-- lacks the spell)
local function Spell(id)
    local api = C_Spell or {}
    local icon = Safe.Call(api.GetSpellTexture or _G["GetSpellTexture"], id)
    if not icon then return nil end
    local shippedName, shippedText = ns.BossFacts.Spell(id)
    if shippedName then return icon, shippedName, shippedText end
    local name = Safe.Call(api.GetSpellName, id) or Safe.Call(_G["GetSpellInfo"], id)
    local text = Safe.Call(api.GetSpellDescription or _G["GetSpellDescription"], id)
    if not text or text == "" then BossRows.Ask(id) end
    return icon, name or ("#" .. id), text ~= "" and text or nil
end

local function SetAbility(r, id, width)
    local icon, name, text = Spell(id)
    if not icon then return nil end
    r.spell = id
    r.icon:SetTexture(icon)
    r.name:SetWidth(width - SPELL - 14)
    r.text:SetWidth(width - SPELL - 14)
    r.name:SetText(name)
    local hints = ns.BossFacts.Hints(id)
    r.hints:SetText(hints or "")
    r.hints:SetShown(hints ~= nil)
    r.text:ClearAllPoints()
    r.text:SetPoint("TOPLEFT", hints and r.hints or r.name, "BOTTOMLEFT", 0, -3)
    r.text:SetText(text or "")
    r:SetWidth(width)
    local h = math.max(SPELL + 4, 16 + (hints and 14 or 0) + (text and r.text:GetStringHeight() + 3 or 0))
    r:SetHeight(h)
    return h
end

function BossRows.Ability(parent)
    local r = CreateFrame("Button", nil, parent)
    r.ring = T.Circle(r, "accent", SPELL + 4, "BACKGROUND")
    r.ring:SetPoint("TOPLEFT", 0, 0)
    r.icon = r:CreateTexture(nil, "ARTWORK")
    r.icon:SetSize(SPELL, SPELL)
    r.icon:SetPoint("CENTER", r.ring)
    pcall(r.icon.SetMask, r.icon, MASK)
    r.name = T.Text(r, "label", "text")
    r.name:SetPoint("TOPLEFT", r.ring, "TOPRIGHT", 10, -1)
    r.name:SetJustifyH("LEFT")
    r.hints = T.Text(r, "caption", "warning")  -- what to know at a glance: interruptible, dispel, fear ...
    r.hints:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -2)
    r.hints:SetJustifyH("LEFT")
    r.text = T.Text(r, "small", "textDim")
    r.text:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -3)
    r.text:SetJustifyH("LEFT")
    r.text:SetWordWrap(true)
    T.Fill(r, "hover", "HIGHLIGHT"):SetAllPoints()
    r:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if not pcall(GameTooltip.SetSpellByID, GameTooltip, self.spell) then GameTooltip:SetText(self.name:GetText() or "", T.Color("text")) end
        GameTooltip:Show()
    end)
    r:SetScript("OnLeave", function() GameTooltip:Hide() end)
    r:SetScript("OnClick", function(self)
        local modified = _G["IsModifiedClick"]
        if not (self.spell and modified and Safe.Call(modified, "CHATLINK") == true) then return end
        local svc = Sendit.Service("dungeons")
        if svc and svc.InsertSpell then pcall(svc.InsertSpell, self.spell) end
    end)
    r.Set = SetAbility
    return r
end

-- an item's name in its quality's colour and "slot, type" (nil while the client loads it)
local function Item(id)
    local name, _, quality, _, _, kind, sub, _, slot = Safe.Call((C_Item or {}).GetItemInfo, id)
    if not name then return nil end
    local parts = {}
    local where = slot and slot ~= "" and Sendit.Locale.Global(slot)
    if where then parts[#parts + 1] = where end
    if sub and sub ~= "" and sub ~= where then parts[#parts + 1] = sub elseif kind then parts[#parts + 1] = kind end
    return Sendit.ItemQuality.Hex(quality) .. name .. "|r", table.concat(parts, ", ")
end

local function SetLoot(r, itemID, chance, width)
    r.cell:SetItem(itemID, chance)
    r.chance:SetText((chance or 0) > 0 and (math.floor(chance + 0.5) .. "%") or "")
    r.name:SetWidth(width - ICON - LOOT_CHANCE)
    r.sub:SetWidth(width - ICON - LOOT_CHANCE)
    r:SetWidth(width)
end

local function PaintLoot(r, ratings)
    local state = r.cell:Paint(ratings)
    local name, sub = Item(r.cell.itemID)
    r.name:SetText(name or "...")
    r.sub:SetText(sub or "")
    if state and r.cell.pct then
        r.gain:SetText(("+%.1f%%"):format(r.cell.pct) .. (r.cell.gate and (", " .. r.cell.gate) or ""))
        T.Paint(r.gain, state == "now" and "success" or "textMuted")
    else
        r.gain:SetText("")
    end
end

function BossRows.Loot(parent)
    local r = CreateFrame("Frame", nil, parent)
    r:SetHeight(ICON + 4)
    r.cell = ns.LootCells.Create(r, ICON, true)
    r.cell:SetPoint("LEFT", 0, 0)
    r.chance = T.Text(r, "small", "textMuted")
    r.chance:SetPoint("TOPRIGHT", 0, -3)
    r.name = T.Text(r, "small", "text")
    r.name:SetPoint("TOPLEFT", r.cell, "TOPRIGHT", 10, -1)
    r.name:SetJustifyH("LEFT")
    r.name:SetWordWrap(false)
    r.sub = T.Text(r, "caption", "textMuted")
    r.sub:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -3)
    r.sub:SetJustifyH("LEFT")
    r.sub:SetWordWrap(false)
    r.gain = T.Text(r, "caption", "success")
    r.gain:SetPoint("BOTTOMRIGHT", 0, 4)
    r.Set, r.Paint = SetLoot, PaintLoot
    return r
end
