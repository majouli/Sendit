--[[
  PinHead: a boss pin's face from the boss's 3D model, zoomed to the head and standing still, where the client has
  no portrait for it (MarkPins: pin.faceOk false, Forever's own bosses). Only on the big map: the compact map keeps the
  skull (its live models cost slow frames). At most CAP models on one map; beyond it the skull stays.
  A pin builds its model once, the first time it shows such a boss, and keeps it over repaints, pans and zooms (only
  shown or hidden with the pin); another map lets every model go. The skull stays until the model has loaded, and
  when it never does.
  PinHead.Show(marks, id) after the pins of map id are placed;  PinHead.CAP
]]
local _, ns = ...
local T = Sendit.Theme
local PinHead = {}
ns.PinHead = PinHead

local CAP = 16       -- live models on one map
local INSET = 0.86   -- the model's share of the pin: the head stays inside the ring
PinHead.CAP = CAP

-- the model's key: the boss's display, else its NPC (a boss the client lists without a display)
local function Key(pin)
    local display = pin.display or 0
    if display > 0 then return "d" .. display end
    if (pin.npc or 0) > 0 then return "n" .. pin.npc end
end

local function Loaded(model)
    pcall(model.SetPortraitZoom, model, 1)
    pcall(model.FreezeAnimation, model, 0, 0, 0)
    local pin = model.pin
    if not model.key then return end
    pin.face:Hide()
    pin.headDisc:Show()
end

local function Build(pin)
    local ok, model = pcall(CreateFrame, "PlayerModel", nil, pin)
    if not ok or not model then return nil end
    model.pin = pin
    model:SetPoint("CENTER")
    pcall(model.SetScript, model, "OnModelLoaded", Loaded)
    pin.headDisc = T.Circle(pin, "bg", pin.size or ns.MarkPins.PIN, "ARTWORK")  -- a dark disc behind the head
    pin.headDisc:SetPoint("CENTER")
    pin.headDisc:Hide()
    pin.head = model
    return model
end

-- the model let go: the skull back
local function Release(pin)
    local model = pin.head
    if not model or not model.key then return end
    model.key = nil
    pcall(model.ClearModel, model)
    model:Hide()
    pin.headDisc:Hide()
    pin.face:Show()
end

local function Load(pin, model, key)
    model.key = nil
    pin.face:Show()
    pin.headDisc:Hide()
    local ok
    if key:sub(1, 1) == "d" then ok = pcall(model.SetDisplayInfo, model, pin.display)
    else
        ok = pcall(model.SetCreature, model, pin.npc)
        local svc = ok and Sendit.Service("dungeons")
        if svc and svc.Watch then svc.Watch(model, pin.npc) end  -- its display learned once loaded: portraits elsewhere
    end
    if not ok then  -- not tried again for this boss
        model.failed = key
        model:Hide()
        return false
    end
    model.key = key
    model:Show()
    return true
end

local function Size(pin)
    local size = pin.size or ns.MarkPins.PIN
    pin.head:SetSize(size * INSET, size * INSET)
    pin.headDisc:SetSize(size, size)
end

-- the head for one pin; -> the pin holds a live model afterwards
local function Head(pin, live)
    local key = Key(pin)
    local model = pin.head
    if model and model.key == key then
        Size(pin)
        return true
    end
    if not key or (model and model.failed == key) or (live >= CAP and not (model and model.key)) then
        Release(pin)
        return false
    end
    model = model or Build(pin)
    if not model then return false end
    Size(pin)
    ns.MarkPins.Stack(pin)
    return Load(pin, model, key)
end

function PinHead.Show(marks, id)
    local pins = marks.pins
    if marks.headMap ~= id then
        for _, p in ipairs(pins) do Release(p) end
        marks.headMap = id
    end
    -- first let go what no pin wants (a pin hidden on this map keeps its model), then count, then load
    local wanted, live = {}, 0
    for i, p in ipairs(pins) do
        wanted[i] = not marks.compact and p:IsShown() and p.faceOk == false
        if not wanted[i] and (marks.compact or p:IsShown()) then Release(p) end
        if p.head and p.head.key then live = live + 1 end
    end
    for i, p in ipairs(pins) do
        if wanted[i] then
            local had = p.head and p.head.key
            local has = ns.Perf.Time("pin head", Head, p, live)
            if has and not had then live = live + 1 elseif had and not has then live = live - 1 end
        end
    end
end
