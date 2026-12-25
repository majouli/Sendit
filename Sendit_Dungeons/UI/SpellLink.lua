--[[
  SpellLink: boss ability names as links of our own in our frames' texts and rows - hover shows the spell's tooltip,
  the chat link modifier (Shift) puts the client's spell link into the chat edit box. Our link type is handled only by
  the frame's own scripts, never by SetItemRef (it would run tainted link handlers).
  SpellLink.Markup(id, text) -> "|Hsenditspell:<id>|h<text>|h" (text as it was without an id)
  SpellLink.Attach(frame)   frame's hyperlink scripts for senditspell links (hover: the tooltip only; the client's link
                            box does not match the text's place, so nothing is drawn behind the name)
  SpellLink.Tooltip(owner, id[, anchor]) -> shown;  SpellLink.Insert(id) -> inserted (the client's chat insert)
  SpellLink.Modified() -> the chat link modifier is down
]]
local _, ns = ...
local T, Safe = Sendit.Theme, Sendit.Safe
local SpellLink = {}
ns.SpellLink = SpellLink

local KIND = "senditspell"

function SpellLink.Markup(id, text)
    if type(id) ~= "number" or id <= 0 then return text end
    return ("|H%s:%d|h%s|h"):format(KIND, id, text)
end

local function IdOf(link)
    local plain = Safe.Plain(link, "string")
    return plain and tonumber(plain:match("^" .. KIND .. ":(%d+)"))
end

function SpellLink.Modified()
    local modified = _G["IsModifiedClick"]
    if modified then return Safe.Bool(Safe.Call(modified, "CHATLINK")) == true end
    return Safe.Bool(Safe.Call(_G["IsShiftKeyDown"])) == true
end

local function ClientLink(id)
    local api = C_Spell or {}
    return Safe.Plain(Safe.Call(api.GetSpellLink or _G["GetSpellLink"], id), "string")
end

function SpellLink.Insert(id)
    if type(id) ~= "number" or id <= 0 then return false end
    local link = ClientLink(id)
    if not link then return false end
    local util = _G["ChatFrameUtil"]
    local insert = (type(util) == "table" and util.InsertLink) or _G["ChatEdit_InsertLink"]
    if not insert then return false end
    return pcall(insert, link) == true
end

function SpellLink.Tooltip(owner, id, anchor)
    if type(id) ~= "number" or id <= 0 then return false end
    GameTooltip:SetOwner(owner, anchor or "ANCHOR_CURSOR")
    if pcall(GameTooltip.SetSpellByID, GameTooltip, id) then
        GameTooltip:Show()
        return true
    end
    GameTooltip:Hide()
    return false
end

local function Enter(frame, link)
    local id = IdOf(link)
    if not id then return end
    SpellLink.Tooltip(frame, id)
end

local function Leave()
    GameTooltip:Hide()
end

local function Click(_, link)
    local id = IdOf(link)
    if id and SpellLink.Modified() then SpellLink.Insert(id) end
end

function SpellLink.Attach(frame)
    frame:EnableMouse(true)
    frame:SetHyperlinksEnabled(true)
    frame:SetScript("OnHyperlinkEnter", Enter)
    frame:SetScript("OnHyperlinkLeave", Leave)
    frame:SetScript("OnHyperlinkClick", Click)
end
