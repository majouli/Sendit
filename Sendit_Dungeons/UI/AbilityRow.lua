--[[
  AbilityRow: one ability on a boss page, a folding header - a chevron (when it folds: it has a text or parts under
  it), the spell's round icon (the client's; none for a guide heading), its name (the guide's title, else the spell's
  name in the data language: BossSpells), a line of tags (roles, hints: interruptible, dispel, fear ...) and, while
  open, the text (the guide's, else the spell's description: BossSpells, else the client's own). Nested guide parts step in by their depth. A click on a folding row calls
  onToggle(row); the owner keeps the open state. Hover shows the spell's tooltip, Shift-click puts its link into the
  chat (SpellLink) and folds nothing.
  AbilityRow.Create(parent, onToggle) -> r;  r:Set(a, width, open) -> height | nil (nothing to show)
    a = { spell (0: none), title, tags (text | nil), text (nil: the client's description), depth, folds }
    open: true | false (shown folded) | nil (a row that does not fold)
  AbilityRow.OnLoaded(fn(ids)): descriptions the client loaded later (asked once per spell; SPELL_DATA_LOAD_RESULT,
    collected for WAIT s) - ids = { [spellID] = true }
  AbilityRow.Waiting(spellID) -> asked and not come yet;  AbilityRow.Prefetch(ids) asks ahead of the page. A spell row
  keeps its icon place (a question mark until the icon comes), so a late icon moves nothing.
]]
local _, ns = ...
local T, Safe, W = Sendit.Theme, Sendit.Safe, Sendit.Widgets
local Row = {}
ns.AbilityRow = Row

local ICON, STEP, FOLD = 26, 16, 14
local MASK = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
local WAIT = 0.2
local QUESTION = 134400  -- the client's question mark icon: a spell whose icon has not come yet keeps its place
local asked, waiting, loaded, listeners = {}, {}, nil, {}

function Row.OnLoaded(fn) listeners[#listeners + 1] = fn end

local events = CreateFrame("Frame")
pcall(events.RegisterEvent, events, "SPELL_DATA_LOAD_RESULT")
events:SetScript("OnEvent", function(_, _, spellID, success)
    local id = Safe.Plain(spellID, "number")
    if not id or not asked[id] then return end
    waiting[id] = nil
    if Safe.Bool(success) ~= true then return end
    if loaded then loaded[id] = true return end
    loaded = { [id] = true }
    C_Timer.After(WAIT, function()
        local ids = loaded
        loaded = nil
        for _, fn in ipairs(listeners) do fn(ids) end
    end)
end)

local function Spell(id)
    if not id or id == 0 then return nil end
    local api = C_Spell or {}
    local icon = Safe.Call(api.GetSpellTexture or _G["GetSpellTexture"], id)
    local name, text = ns.BossSpells.Get(id)
    local shipped = name ~= nil
    if shipped then
        text = text or ""
    else
        name = Safe.Call(api.GetSpellName, id) or Safe.Call(_G["GetSpellInfo"], id)
        text = Safe.Plain(Safe.Call(api.GetSpellDescription or _G["GetSpellDescription"], id), "string")
    end
    if (not icon or not shipped and (not text or text == "")) and api.RequestLoadSpellData and not asked[id] then
        asked[id], waiting[id] = true, true
        pcall(api.RequestLoadSpellData, id)
    end
    return Safe.Plain(icon), Safe.Plain(name, "string"), text
end
Row.Spell = Spell

-- whether a spell's data was asked for and has not come yet
function Row.Waiting(id) return id ~= nil and waiting[id] == true end

-- asks the client for the data of these spells ahead of their page (a page built later lays out once)
function Row.Prefetch(ids)
    for _, id in ipairs(ids) do Spell(id) end
end

local function Set(r, a, width, open)
    local icon, name, description = Spell(a.spell)
    local title = (a.title ~= nil and a.title ~= "") and a.title or name
    if not title then return nil end
    local text = a.text or description
    if text == "" then text = nil end
    local folds = open ~= nil and (text ~= nil or a.folds)
    local shown = text ~= nil and open ~= false
    local indent = (a.depth or 0) * STEP
    r:SetWidth(width)
    r.folds, r.open = folds, open
    r.chevron:SetShown(folds)
    r.chevron:Point(open and "down" or "right")
    r.chevron:ClearAllPoints()
    r.chevron:SetPoint("TOPLEFT", indent + 2, -7)
    local left = indent + (folds and FOLD or 0)
    r.ring:ClearAllPoints()
    r.ring:SetPoint("TOPLEFT", left, 0)
    local slot = icon ~= nil or (a.spell ~= nil and a.spell ~= 0)
    r.ring:SetShown(slot)
    r.icon:SetTexture(icon or (slot and QUESTION) or nil)
    left = left + (slot and ICON + 10 or 0)
    r.name:ClearAllPoints()
    r.name:SetPoint("TOPLEFT", left, -2)
    r.name:SetWidth(width - left)
    r.name:SetText(title)
    r.tags:SetText(a.tags or "")
    r.tags:SetShown(a.tags ~= nil)
    r.tags:SetWidth(width - left)
    r.text:ClearAllPoints()
    r.text:SetPoint("TOPLEFT", a.tags and r.tags or r.name, "BOTTOMLEFT", 0, -3)
    r.text:SetWidth(width - left)
    r.text:SetText(shown and text or "")
    r.text:SetShown(shown)
    r.spell = a.spell
    -- measured: a long name or tag line in a long language wraps instead of running into the text
    local nameH = math.max(14, r.name:GetStringHeight() or 14) + 4
    local tagsH = a.tags and math.max(12, r.tags:GetStringHeight() or 12) + 2 or 0
    local h = nameH + tagsH + (shown and r.text:GetStringHeight() + 3 or 0)
    h = math.max(icon and ICON + 4 or 0, h)
    r:SetHeight(h)
    r:Show()
    return h
end

function Row.Create(parent, onToggle)
    local r = CreateFrame("Button", nil, parent)
    T.Fill(r, "hover", "HIGHLIGHT"):SetAllPoints()
    r.chevron = W.Chevron(r, "textMuted", "right")
    r.ring = T.Circle(r, "textMuted", ICON + 2, "BACKGROUND")
    r.icon = r:CreateTexture(nil, "ARTWORK")
    r.icon:SetSize(ICON, ICON)
    r.icon:SetPoint("CENTER", r.ring)
    pcall(r.icon.SetMask, r.icon, MASK)
    r.name = T.Text(r, "label", "text")
    r.name:SetJustifyH("LEFT")
    r.tags = T.Text(r, "caption", "warning")
    r.tags:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -2)
    r.tags:SetJustifyH("LEFT")
    r.tags:SetWordWrap(true)
    r.text = T.Text(r, "small", "textDim")
    r.text:SetJustifyH("LEFT")
    r.text:SetWordWrap(true)
    r:SetScript("OnClick", function(self)
        if self.spell and self.spell ~= 0 and ns.SpellLink.Modified() then
            ns.SpellLink.Insert(self.spell)
            return
        end
        if self.folds and onToggle then onToggle(self) end
    end)
    r:SetScript("OnEnter", function(self) ns.SpellLink.Tooltip(self, self.spell, "ANCHOR_RIGHT") end)
    r:SetScript("OnLeave", function() GameTooltip:Hide() end)
    r.Set = Set
    return r
end
