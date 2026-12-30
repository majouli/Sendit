--[[
  UndrawnWing: whether the player stands in a wing of the instance that Blizzard's drawn map leaves out (Blackrock
  Spire's upper wing: its floors draw only the lower) - there the map shows the room map instead (Catalog.Look). Where
  the walk data names the layer walked on (Footing) a floor (grid.art) it tells: a room the client puts on no drawn
  floor (Art.LayerFloor false) is such a wing, one on a floor is not; elsewhere (the data names no floor there, the
  retail tables lack the upper wing's rooms) the wing is RunWing's (the boss nearest the player), not one Blizzard
  pinned a boss of (Art.Wings).
  Looked at every EVERY seconds with Blizzard's maps as the style; a change counts once it held HOLD seconds, so a
  border does not flip the map.
  UndrawnWing.In(id) -> true while the player stands in such a wing of that instance (forgotten on a new place)
  UndrawnWing.OnChange(fn(id))  after it changed;  UndrawnWing.Look(s, id) one fix (the Tracker's; tests)
]]
local _, ns = ...
local UndrawnWing = {}
ns.UndrawnWing = UndrawnWing

local HOLD = 2     -- seconds the new state must hold
local EVERY = 0.5  -- seconds between two looks

local inside  -- the instance whose undrawn wing the player stands in
local seen, since  -- the state looked at last (an instance id or false) and since when it holds
local lookedAt = -math.huge
local listeners = {}

-- the instance id when the player's wing is one Blizzard drew none of, else false
local function Raw(s, id)
    if not (s and s.wx and ns.Catalog.Style() == "blizzard" and ns.Catalog.HasRooms(id) and ns.Art.Has(id)) then
        return false
    end
    local layer, grid = ns.Footing.Layer(id)
    grid = grid or ns.Route.Decoded(id)
    if grid and grid.art and layer then
        local f = ns.Art.LayerFloor(id, grid, layer)
        if f ~= nil then return f == false and id or false end
    end
    local drawn = ns.Art.Wings(id)
    if not drawn then return false end
    local wing = ns.RunWing.WingHere(id)
    return wing ~= nil and not drawn[wing] and id or false
end

function UndrawnWing.In(id) return id ~= nil and inside == id end

function UndrawnWing.OnChange(fn) listeners[#listeners + 1] = fn end

function UndrawnWing.Look(s, id)
    local raw = Raw(s, id)
    if raw == (inside or false) then
        seen, since = nil, nil
        return
    end
    local now = GetTime()
    if raw ~= seen then seen, since = raw, now end
    if now - since < HOLD then return end
    local was = inside
    inside, seen, since = raw or nil, nil, nil
    for _, fn in ipairs(listeners) do fn(inside or was) end
end

ns.Tracker.On(function(s, id)
    local now = GetTime()
    if now - lookedAt < EVERY then return end
    lookedAt = now
    UndrawnWing.Look(s, id)
end, "undrawn wing")

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
ns.Arrival.Also(events)
events:SetScript("OnEvent", function()  -- a new place: no wing yet
    local was = inside
    inside, seen, since = nil, nil, nil
    if was then for _, fn in ipairs(listeners) do fn(was) end end
end)
