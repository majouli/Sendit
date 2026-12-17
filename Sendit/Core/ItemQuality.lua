--[[
  ItemQuality: an item quality's colour - the client's own (ITEM_QUALITY_COLORS), else the classic one.
  Sendit.ItemQuality.Color(q) -> r, g, b  (an unknown quality: white);  ItemQuality.Hex(q) -> "|cffrrggbb"
]]
local _, ns = ...
local ItemQuality = {}
ns.ItemQuality = ItemQuality

local CLASSIC = {
    [0] = { 0.62, 0.62, 0.62 }, { 1, 1, 1 }, { 0.12, 1, 0 }, { 0, 0.44, 0.87 },
    { 0.64, 0.21, 0.93 }, { 1, 0.5, 0 }, { 0.9, 0.8, 0.5 }, { 0, 0.8, 1 },
}

function ItemQuality.Color(q)
    local colors = _G["ITEM_QUALITY_COLORS"]
    local c = q and colors and colors[q]
    if c and c.r then return c.r, c.g, c.b end
    c = CLASSIC[q] or CLASSIC[1]
    return c[1], c[2], c[3]
end

function ItemQuality.Hex(q)
    local r, g, b = ItemQuality.Color(q)
    return ("|cff%02x%02x%02x"):format(math.floor(r * 255 + 0.5), math.floor(g * 255 + 0.5), math.floor(b * 255 + 0.5))
end
