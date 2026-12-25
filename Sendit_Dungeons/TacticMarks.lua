--[[
  TacticMarks: the words of a tactic text the eye should catch - the boss's ability names (the guide's part titles and
  its spells' names in the data language: BossSpells) in the ability colour, what to do (L.tacticWords: interrupt,
  dispel, avoid ...) and phase markers (L.tacticPhase, "Phase 2" with its number) in the warning colour.
  TacticMarks.Names(who[, id]) -> { name, ... } longest first, { [name] = spellID }   who: a boss card or { npc, enc };
    id: its dungeon (the guide of a boss fought with another; nil: looked up by the npc)
  TacticMarks.Words(list) -> { stem, ... }   a comma list as stems (an ASCII first letter in both cases)
  TacticMarks.Mark(text, marks) -> text with colour codes   marks = { names, ids, words, phase, name = "|cff..", word =
    "|cff.." }: names as whole words (longest first; inside «» too; a name with a spell in ids becomes its link:
    SpellLink), a word starting with a stem, a word holding a phase stem (a number after it joins); the rest stays
]]
local _, ns = ...
local Marks = {}
ns.TacticMarks = Marks

local MIN = 3  -- shorter names are left plain

-- a letter of a word: ASCII %w, or a character of a multibyte letter block (Latin-1 letters on, Cyrillic); the
-- punctuation blocks (lead 194: « » no-break space; lead 226 and up: dashes, quotes, ellipsis) end a word
local function Letter(lead)
    if not lead then return false end
    if lead < 128 then return string.char(lead):match("%w") ~= nil end
    return lead >= 195 and lead < 226
end

local function Before(text, i)  -- the lead byte of the character before byte i
    local j = i - 1
    while j >= 1 do
        local b = text:byte(j)
        if b < 128 or b >= 192 then return b end
        j = j - 1
    end
    return nil
end

local function WordEnd(text, i)  -- the byte after the word starting at i
    local n = #text
    while i <= n do
        local b = text:byte(i)
        if b >= 128 and b < 192 then i = i + 1
        elseif Letter(b) then i = i + 1
        else break end
    end
    return i
end

function Marks.Words(list)
    local out = {}
    for part in tostring(list or ""):gmatch("[^,]+") do
        local stem = part:match("^%s*(.-)%s*$")
        if stem ~= "" then
            out[#out + 1] = stem
            local first = stem:sub(1, 1)
            if first:match("%a") then
                local other = (first == first:lower() and first:upper() or first:lower()) .. stem:sub(2)
                out[#out + 1] = other
            end
        end
    end
    return out
end

local function Starts(word, stems)
    for _, s in ipairs(stems or {}) do
        if word:sub(1, #s) == s then return true end
    end
    return false
end

local function Holds(word, stems)
    for _, s in ipairs(stems or {}) do
        if word:find(s, 1, true) then return true end
    end
    return false
end

function Marks.Mark(text, marks)
    if type(text) ~= "string" or text == "" then return text end
    local out, i, plain, n = {}, 1, 1, #text
    local names, ids = marks.names or {}, marks.ids or {}
    while i <= n do
        local hit, color, spell
        if not Letter(Before(text, i)) and Letter(text:byte(i)) then
            for _, name in ipairs(names) do
                if text:sub(i, i + #name - 1) == name and not Letter(text:byte(i + #name)) then
                    hit, color, spell = name, marks.name, ids[name]
                    break
                end
            end
            if not hit then
                local stop = WordEnd(text, i)
                local word = text:sub(i, stop - 1)
                if Starts(word, marks.words) then
                    hit, color = word, marks.word
                elseif Holds(word, marks.phase) then
                    hit, color = word .. (text:match("^ %d+", stop) or ""), marks.word
                end
                if not hit then
                    i = stop
                end
            end
        else
            i = i + 1
        end
        if hit then
            out[#out + 1] = text:sub(plain, i - 1)
            out[#out + 1] = (color or "") .. (spell and ns.SpellLink.Markup(spell, hit) or hit) .. "|r"
            i = i + #hit
            plain = i
        end
    end
    out[#out + 1] = text:sub(plain)
    return table.concat(out)
end

local function SpellName(id) return ns.BossSpells.Name(id) end

local function DungeonOf(npc)
    if not npc or npc == 0 then return nil end
    for _, d in ipairs(ns.Database.All()) do
        for _, b in ipairs(d.bosses) do
            if b.npc == npc then return d.id, b end
        end
    end
    return nil
end

function Marks.Names(who, id)
    local boss = type(who) == "table" and who or { npc = who }
    if not id then
        local found, card = DungeonOf(boss.npc)
        id, boss = found, card or boss
    end
    local seen, out, ids = {}, {}, {}
    local function Add(name, spell)
        if type(name) ~= "string" or #name < MIN then return end
        if not seen[name] then
            seen[name] = true
            out[#out + 1] = name
        end
        if type(spell) == "number" and spell > 0 and not ids[name] then ids[name] = spell end
    end
    for _, r in ipairs(boss.npc and boss.npc ~= 0 and ns.BossGuide.ForRole(id, boss, nil) or {}) do
        Add(r.title ~= "" and r.title or SpellName(r.spell), r.spell)
    end
    local info = boss.npc and ns.BossFacts.Info(boss.npc)
    for _, spell in ipairs(info and info.spells or {}) do Add(SpellName(spell), spell) end
    table.sort(out, function(a, b) return #a > #b end)
    return out, ids
end
