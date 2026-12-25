--[[
  BossGuide: the lore of a dungeon and its bosses and a boss's guide (Data/Lore_<locale>.lua, BossGuide_<locale>.lua,
  client data, only the client's language). A guide stays in its compact generated form; Rows builds the display rows
  only when asked (a page being opened) and keeps nothing - the page drops them when it closes.
  BossGuide.MapLore(mapID) -> text | nil;  BossGuide.Lore(npc) -> text | nil;  BossGuide.Has(npc) -> a guide exists
  BossGuide.Rows(npc) -> { { depth, flags, spell (0: none), title ("" : the client's spell name), text }, ... } | nil
    flags: 1 tank, 2 damage, 4 healer, 16 deadly, 32 important, 64 interruptible, 128 magic, 256 curse, 512 poison,
    1024 disease, 2048 enrage
  BossGuide.ForRole(id, boss, role) -> rows as Rows (boss: its card, or an npc: the first boss with it), each with fit = "role" (tagged for that role, or under a part that
    is) | "other" (tagged for other roles only) | "all" (no role tag; every row without a role), in the guide's order;
    rows.from = the NPC whose guide it is (a boss without one of its own: the guide of the boss of dungeon id it is
    fought with, Database.FoughtWith), rows.mine / rows.other = counts | nil (no guide)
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

local ROLE_BITS = 8  -- flags below it: 1 tank, 2 damage, 4 healer

local function Source(id, boss)
    local npc = type(boss) == "table" and boss.npc or boss
    if BossGuide.Has(npc) then return npc end
    local d = ns.Database.Get(id)
    local card = type(boss) == "table" and boss or nil
    for _, b in ipairs(not card and d and d.bosses or {}) do
        if b.npc == npc then card = b break end
    end
    local with = d and card and ns.Database.FoughtWith(d, card)
    return with and BossGuide.Has(with.npc) and with.npc or nil
end

function BossGuide.ForRole(id, boss, role)
    local from = Source(id, boss)
    local rows = from and BossGuide.Rows(from)
    if not rows then return nil end
    local want = ns.Role.Flag(role)
    local tagged = {}  -- [depth] = the role bits of the nearest part above with any
    rows.from, rows.mine, rows.other = from, 0, 0
    for _, r in ipairs(rows) do
        local bits = r.flags % ROLE_BITS
        if bits == 0 then bits = r.depth > 0 and tagged[r.depth - 1] or 0 end
        tagged[r.depth] = bits
        if not want or bits == 0 then r.fit = "all"
        elseif bits % (2 * want) >= want then r.fit = "role"
        else r.fit = "other" end
        if r.fit == "role" then rows.mine = rows.mine + 1 elseif r.fit == "other" then rows.other = rows.other + 1 end
    end
    return rows
end
