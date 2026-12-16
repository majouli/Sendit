--[[
  ThanksPage: the people whose work is part of Sendit, each with what they gave and, if they have one, a link to
  copy (click it: selected, Ctrl+C). The last page of the sidebar's suite part (/sendit thanks).
]]
local _, ns = ...

local Options, T, W, L = ns.Options, ns.Theme, ns.Widgets, ns.L
local function Tx(key) return ns.Locale.Text(L, key) end

local PEOPLE = {
    { name = "Santiago Reyes", what = "THANKS_REYES", link = "https://sreyesmaps.com" },
    { name = "Aimee Smith", what = "THANKS_AIMEE", link = "https://www.aimeesmithva.com" },
    { name = "Qvantor, Chequered Ink", what = "THANKS_GAME_SFX" },
    { key = "THANKS_ADAM", what = "THANKS_ADAM_DESC" },
    { key = "THANKS_COMMUNITY", what = "THANKS_COMMUNITY_DESC" },
}

-- a link to copy: shows the text, keeps it, selects it all on a click
local function LinkField(parent, link)
    local e = W.Search(parent, "", function() end)
    e:SetWidth(240)
    e:SetText(link)
    e:SetScript("OnTextChanged", function(self)
        self.hint:Hide()
        if self:GetText() ~= link then self:SetText(link) end
    end)
    e:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
    e:SetScript("OnMouseUp", function(self) self:HighlightText() end)
    function e:Refresh() end  -- a layout control (nothing follows a setting)
    return e
end

-- a row without a link: an empty control (every row has one)
local function Nothing(parent)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(1, 1)
    function f:Refresh() end
    return f
end

Options:Register({
    key = "thanks",
    core = true,
    title = Tx("THANKS"),
    subtitle = Tx("THANKS_SUB"),
    build = Options.SettingsPage(function(Lay, c)
        Lay:Section(Tx("THANKS"))
        for _, p in ipairs(PEOPLE) do
            Lay:Row(p.name or Tx(p.key), Tx(p.what), p.link and LinkField(c, p.link) or Nothing(c))
        end
        Lay:EndSection()
    end),
})
