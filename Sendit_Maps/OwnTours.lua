--[[
  OwnTours: the runs the player saved under a name, per instance and account-wide (SenditMapsTours[id] =
  { { name, wing, stops = { npc, ... } }, ... }); Tours lists them after its own.
  OwnTours.Of(id) -> the saved runs | {};  OwnTours.Save(id, name, wing, stops) -> the name kept | nil (the same name: replaced; no stops: a new route);
  OwnTours.Rename(id, old, new) -> the new name | nil (empty, or another run's);  OwnTours.Add(id, name, npc, wing) the boss last in that run (its wing the run's when it had none);
  OwnTours.Delete(id, name);  OwnTours.Next(id) -> a free default name;  OwnTours.Version() -> grows with each change;
  OwnTours.MAX_NAME
]]
local _, ns = ...
local L = ns.L
local OwnTours = {}
ns.OwnTours = OwnTours

OwnTours.MAX_NAME = 40  -- letters a name may have (the name box stops there)
local version = 0

local function Store()
    if type(SenditMapsTours) ~= "table" then SenditMapsTours = {} end
    return SenditMapsTours
end

function OwnTours.Version() return version end

function OwnTours.Of(id)
    local list = id and Store()[id]
    return type(list) == "table" and list or {}
end

local function Find(list, name)
    for i, t in ipairs(list) do if t.name == name then return i end end
end

function OwnTours.Save(id, name, wing, stops)
    name = tostring(name or ""):match("^%s*(.-)%s*$")
    if name == "" then return nil end
    local store = Store()
    store[id] = type(store[id]) == "table" and store[id] or {}
    local list = store[id]
    local copy = {}
    for k, npc in ipairs(stops) do copy[k] = npc end
    local entry = { name = name, wing = wing, stops = copy }
    local i = Find(list, name)
    if i then list[i] = entry else list[#list + 1] = entry end
    version = version + 1
    return name
end

function OwnTours.Rename(id, old, new)
    new = tostring(new or ""):match("^%s*(.-)%s*$")
    local list = OwnTours.Of(id)
    local i = Find(list, old)
    if new == "" or not i then return nil end
    if new == old then return new end
    if Find(list, new) then return nil end
    list[i].name = new
    version = version + 1
    return new
end

function OwnTours.Add(id, name, npc, wing)
    local list = OwnTours.Of(id)
    local i = Find(list, name)
    if not i then return end
    local t = list[i]
    t.stops[#t.stops + 1] = npc
    if not t.wing and wing and wing ~= 0 then t.wing = wing end
    version = version + 1
end

function OwnTours.Delete(id, name)
    local list = OwnTours.Of(id)
    local i = Find(list, name)
    if not i then return end
    table.remove(list, i)
    if #list == 0 then Store()[id] = nil end
    version = version + 1
end

function OwnTours.Next(id)
    local list = OwnTours.Of(id)
    for n = #list + 1, #list + 100 do
        local name = L.tourOwn:format(n)
        if not Find(list, name) then return name end
    end
    return L.tourOwn:format(#list + 1)
end
