--[[
  Sendit_Maps_Walk: the instances' walk data for Sendit Maps (Data/Walk.lua), a load-on-demand part so the game
  holds it only once Maps asks for it (Maps/Walks.lua), and the walks between each instance's bosses measured
  beforehand (Data/Walked.lua; Maps' BossOrder takes them when they are of its bosses).
  Service "mapsWalk": Of(instanceMapID) -> walk | nil;  Walked(instanceMapID) -> walks | nil (BossOrder.Walks' form)
]]
local _, ns = ...

-- a way as written (level, x, y, z, ..., h = { level, x, y, yards down, ... }; ns.walkedPoint numbers a point, 3 in
-- data without heights) -> Route.Way's points { { level, x, y, z }, ..., hints = { { "jump", level, x, y, yards down }, ... } }
local function Points(flat)
    local way, hints, step = {}, {}, ns.walkedPoint or 3
    for i = 1, #flat - step + 1, step do
        way[#way + 1] = { flat[i], flat[i + 1], flat[i + 2], step == 4 and flat[i + 3] or nil }
    end
    local h = flat.h or {}
    for i = 1, #h - 3, 4 do hints[#hints + 1] = { "jump", h[i], h[i + 1], h[i + 2], h[i + 3] } end
    way.hints = hints
    return way
end

local opened = {}
local function Walked(id)
    local w = ns.walked and ns.walked[id]
    if not w or opened[id] then return w end
    opened[id] = true
    for i, flat in pairs(w.entryWays) do w.entryWays[i] = Points(flat) end
    for _, row in pairs(w.ways) do
        for j, flat in pairs(row) do row[j] = Points(flat) end
    end
    return w
end

Sendit.Provide("mapsWalk", {
    Of = function(id) return ns.walk[id] end,
    Walked = Walked,
})
