--[[
  Glyphs: the suite's own small pictograms (Media/Glyphs.tga, tools-local gen_glyphs.py: one atlas, 8 x 2 cells,
  white on transparent) - tinted through a Theme role.
  Sendit.Glyphs.Set(texture, name, role) -> true | false (unknown name: the texture is left alone)
  Sendit.Glyphs.Has(name);  names: key, group, skull, portal, story, quest, interrupt, dispel, fear, summon, area, watch,
  tank, healer, damage, upgrade
]]
local _, ns = ...
local Glyphs = {}
ns.Glyphs = Glyphs

local FILE = "Interface\\AddOns\\Sendit\\Media\\Glyphs"
local COLS, ROWS = 8, 2
local NAMES = { "key", "group", "skull", "portal", "story", "quest", "interrupt", "dispel",
    "fear", "summon", "area", "watch", "tank", "healer", "damage", "upgrade" }
local cell = {}
for i, name in ipairs(NAMES) do cell[name] = i - 1 end

function Glyphs.Has(name) return cell[name] ~= nil end

function Glyphs.Set(tex, name, role)
    local i = cell[name]
    if not i then return false end
    local col, row = i % COLS, math.floor(i / COLS)
    tex:SetTexture(FILE)
    tex:SetTexCoord(col / COLS, (col + 1) / COLS, row / ROWS, (row + 1) / ROWS)
    ns.Theme.Paint(tex, role or "text")
    return true
end
