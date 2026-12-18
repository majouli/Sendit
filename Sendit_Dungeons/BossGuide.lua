--[[
  BossGuide: the lore of a dungeon and its bosses and a boss's guide (Data/Lore_<locale>.lua, BossGuide_<locale>.lua,
  client data, only the client's language). A guide stays in its compact generated form; Rows builds the display rows
  only when asked (a page being opened) and keeps nothing - the page drops them when it closes.
  BossGuide.MapLore(mapID) -> text | nil;  BossGuide.Lore(npc) -> text | nil;  BossGuide.Has(npc) -> a guide exists
  BossGuide.Rows(npc) -> { { depth, flags, spell (0: none), title ("" : the client's spell name), text }, ... } | nil
    flags: 1 tank, 2 damage, 4 healer, 16 deadly, 32 important, 64 interruptible, 128 magic, 256 curse, 512 poison,
    1024 disease, 2048 enrage
]]
local _, ns = ...
local BossGuide = {}
ns.BossGuide = BossGuide

local function Lore() return ns.lore or {} end

function BossGuide.MapLore(mapID) return Lore().maps and Lore().maps[mapID] or nil end
function BossGuide.Lore(npc) return Lore().bosses and Lore().bosses[npc] or nil end
function BossGuide.Has(npc) return ns.bossGuide ~= nil and ns.bossGuide[npc] ~= nil end

function BossGuide.Rows(npc)
    local compact = ns.bossGuide and ns.bossGuide[npc]
    if not compact then return nil end
    local rows = {}
    for line in compact:gmatch("[^\n]+") do
        local depth, flags, spell, title, text = line:match("^(%d+)\t(%d+)\t(%d+)\t([^\t]*)\t(.*)$")
        if depth then
            rows[#rows + 1] = { depth = tonumber(depth), flags = tonumber(flags), spell = tonumber(spell), title = title,
                text = (text:gsub("\r", "\n")) }
        end
    end
    return rows
end
