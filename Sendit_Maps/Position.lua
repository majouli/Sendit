--[[
  Position: where the player is on an instance map - map pixels, facing, the room (WMO group) and level.
  The client's own position when it gives one (UnitPosition), else the Locator's as shown (ns.Locator.Shown() -> x, y
  (world), height, heading, age (s), speed, doubt (position standard deviation, yards) | nil).
  Position.New(id, map) -> pos;  pos:Read() -> state | nil (nothing known yet)
    state = { x, y (map pixels), wx, wy, wz (world), facing, outside (beyond the plan), room (group index), level,
      walkLevel (the level of the floor walked on, when known: Footing, inside an instance held as level is; wz is then that floor's height,
      fixZ the located one) };
    without a room map (a raid with drawn art only) just the world position and facing
  Facing: the client's (GetPlayerFacing); else the located heading turned back by the movement keys (ns.Motion);
  nil while no movement key is held (the arrow keeps its own and turns with the turn keys).
  Room and level come from Rooms (a filter over the rooms): steady in doorways, a doubtful fix changes neither.
  Where Footing knows the floor walked on, its height is the one the rooms are told and its level the level where the
  room is drawn on it (a room over several levels: the boxes alone pick by the located height, off by yards; a room
  on other levels only, or none known: the room's, the walk data's levels are not every map's). A new level
  shows once it held Steady's time (where two levels meet on a stair the walk crosses back and forth); walkLevel is
  that level too, so the way starts on the level shown.
  A cave's room map (map.cave) has no room and takes its level from the floor Caves picked; the layer walked on
  (Footing, caves and instances) gives walkLevel and wz.
  The client's height of 0 means it keeps the height to itself (assumption): rooms are then told on the ground.
]]
local _, ns = ...
local Position = {}
ns.Position = Position

local CLIENT_DOUBT = 0.5  -- yards: the client's own position (exact but for rounding)
local FIX_HEIGHT = 3      -- yards: a located height is this much less sure than the ground position (anchors lie nearly in one plane)
local WALKED_DOUBT = 1    -- yards: the height of the floor walked on (Footing; a layer's height is its cell's mean)

local Plain = Sendit.Safe.IsNumber

local function ClientFacing()
    if type(GetPlayerFacing) ~= "function" then return nil end
    local f = GetPlayerFacing()
    return Plain(f) and f or nil
end

-- the world position: x, y, z (or nil), ground doubt, height doubt, located heading
local function Where()
    if type(UnitPosition) == "function" then
        local x, y, z = UnitPosition("player")
        if Plain(x) and Plain(y) then
            return x, y, Plain(z) and z or nil, CLIENT_DOUBT, CLIENT_DOUBT
        end
    end
    local locator = ns.Locator
    if not (locator and locator.Get) then return nil end
    local x, y, z, heading, age, speed, doubt = (locator.Shown or locator.Get)()
    if not (Plain(x) and Plain(y)) then return nil end
    doubt = Plain(doubt) and doubt or 0
    local drift = (Plain(speed) and speed or 0) * (Plain(age) and age or 0)  -- walked since the fix was taken
    doubt = math.sqrt(doubt * doubt + drift * drift)
    return x, y, Plain(z) and z or nil, doubt, math.sqrt(doubt * doubt + FIX_HEIGHT * FIX_HEIGHT),
        Plain(heading) and heading or nil, true
end

local Pos = {}
Pos.__index = Pos

-- the walked level is one the room is drawn on (no room known: the walk alone names no level)
local function OnLevel(index, room, level)
    local g = room and index.rooms[room]
    for _, l in ipairs(g and g.levels or {}) do if l == level then return true end end
    return false
end

function Position.New(id, map)
    local index = ns.Rooms.Index(map)
    return setmetatable({ id = id, index = index, filter = index and ns.Rooms.Filter(index), cave = map and map.cave,
        steady = ns.Steady.New() }, Pos)
end

function Pos:Read()
    local wx, wy, wz, doubt, zDoubt, heading, located = Where()
    if not wx then return nil end
    local facing = ClientFacing()
    if not facing and heading then
        local offset = ns.Motion.Offset()
        if offset then facing = heading - offset end
    end
    local state = { wx = wx, wy = wy, wz = wz, facing = facing }
    local index = self.index
    if not index then return state end
    state.x, state.y = index:Pixels(wx, wy)
    state.outside = index:Outside(state.x, state.y, doubt)
    if self.cave then  -- no height outside instances: the floor picked tells the level
        state.level = ns.Caves.Picked(self.id) or 1
        state.walkLevel, state.wz = ns.Footing.Get(self.id)
        return state
    end
    local height = wz
    if not located and wz == 0 then height = nil end
    local walked, floor = ns.Footing.Get(self.id)
    if walked then height, zDoubt = floor, WALKED_DOUBT end  -- the floor walked on: steadier than the located height
    local now = GetTime()
    local room, taken = self.filter:Step(state.x, state.y, height, doubt, zDoubt, self.at and now - self.at)
    if taken then
        self.at = now
        if room then self.level = ns.Rooms.Level(index, room, height, self.level) end
        if room ~= self.room and ns.Debug then ns.Debug("room", tostring(room), "level", tostring(self.level)) end
        self.room = room
    end
    if walked then
        state.wz, state.fixZ = floor, wz  -- fixZ: the located height (Route.Way checks the walked layer by it)
        if OnLevel(index, self.room, walked) then self.level = walked end
    end
    state.room, state.level = self.room, self.level and self.steady:Take(self.level)
    if walked then state.walkLevel = state.level end  -- the way starts on the level shown
    return state
end
