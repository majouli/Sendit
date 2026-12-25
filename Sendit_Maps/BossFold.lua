--[[
  BossFold: which sections of the boss card (BossPanel: "tactics", "abilities", "loot") are folded - by a click on
  their caption (BossRows.Caption; the tactic card's own), kept per section kind in the account db (folded[kind] = true).
  BossFold.Open(kind) -> bool;  BossFold.Toggle(kind)
]]
local _, ns = ...
local BossFold = {}
ns.BossFold = BossFold

local function Db()
    local db = ns.module and ns.module.db
    if db and type(db.folded) ~= "table" then db.folded = {} end
    return db and db.folded
end

function BossFold.Open(kind)
    local folded = Db()
    return not (folded and folded[kind])
end

function BossFold.Toggle(kind)
    local folded = Db()
    if folded then folded[kind] = not folded[kind] or nil end
end
