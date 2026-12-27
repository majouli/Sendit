--[[
  Faces: creature display IDs the data lacks (display 0: mostly Forever's own bosses), learned from the client. A model
  loaded by NPC knows its display once it has loaded (GetDisplayInfo after OnModelLoaded). A learned display is kept
  in SenditDungeonsSeen.displays[npc] (account; the data generator reads it for the next update) and written into the
  boss records, so every reader (Service.Boss, Art.Portrait) has it.
  Faces.Unknown(npc) -> a boss of the data with no display in it and none learned
  Faces.Learn(npc, display) -> true when new (never a display another boss has: a stale load read for the wrong one);  Faces.Watch(model, npc) the model's next load teaches npc's display
  Faces.Of(map) -> the unknown bosses' npcs of that instance
  Faces.Prefetch(npcs, owner[, done]) the unknown ones loaded in one hidden model, one at a time STEP s apart, only
    while owner is shown (a new call replaces the queue; each npc is tried once a session, a load gives up after WAIT
    s). At the queue's end, when it learned any: done(npcs) of the last call and Signals "faces" (npcs).
  Faces.Busy() -> a queue runs;  Faces.Reset() the queue, the session's tries and the hidden model let go (tests)
]]
local _, ns = ...
local Safe = Sendit.Safe
local Faces = {}
ns.Faces = Faces

local STEP = 0.25  -- seconds between two loads
local WAIT = 3     -- seconds a load may take

local byNpc  -- npc -> its boss records
local function Records(npc)
    if not byNpc then
        byNpc = {}
        for _, d in ipairs(ns.dungeons) do
            for _, boss in ipairs(d.bosses) do
                if (boss.npc or 0) > 0 then
                    local list = byNpc[boss.npc] or {}
                    byNpc[boss.npc] = list
                    list[#list + 1] = boss
                end
            end
        end
    end
    return byNpc[npc]
end

local function Store()
    SenditDungeonsSeen = type(SenditDungeonsSeen) == "table" and SenditDungeonsSeen or {}
    if type(SenditDungeonsSeen.displays) ~= "table" then SenditDungeonsSeen.displays = {} end
    return SenditDungeonsSeen.displays
end

local function Valid(v) return Safe.IsNumber(v) and v > 0 and v % 1 == 0 end

local function Fill(npc, display)
    for _, boss in ipairs(Records(npc) or {}) do
        if (boss.display or 0) == 0 then boss.display = display end
    end
end

function Faces.Unknown(npc)
    local list = Valid(npc) and Records(npc)
    if not list then return false end
    for _, boss in ipairs(list) do
        if (boss.display or 0) > 0 then return false end
    end
    return true
end

-- a display another boss already has (its data, learned or saved): a stale load read for the wrong boss, never kept
local function Taken(display, npc)
    for other, list in pairs(Records(npc) and byNpc or {}) do
        if other ~= npc then
            for _, boss in ipairs(list) do if boss.display == display then return true end end
        end
    end
    for other, d in pairs(Store()) do
        if other ~= npc and d == display then return true end
    end
    return false
end

function Faces.Learn(npc, display)
    if not (Valid(display) and Faces.Unknown(npc)) or Taken(display, npc) then return false end
    Store()[npc] = display
    Fill(npc, display)
    return true
end

-- the learned ones into the records (the saved data has come); a display saved for two bosses is a stale load's and
-- goes (both learn again)
local function Apply()
    local store, count = Store(), {}
    for _, display in pairs(store) do count[display] = (count[display] or 0) + 1 end
    for npc, display in pairs(store) do
        if count[display] > 1 then store[npc] = nil
        elseif Valid(npc) and Valid(display) then Fill(npc, display) end
    end
end

local function Read(model, npc)
    local display = Safe.Call(model.GetDisplayInfo, model)
    return Valid(display) and Faces.Learn(npc, display)
end

local function Loaded(model)
    local npc = model.senditLearn
    model.senditLearn = nil
    if npc then Read(model, npc) end
end

function Faces.Watch(model, npc)
    if not model then return end
    model.senditLearn = Faces.Unknown(npc) and npc or nil
    if model.senditLearn and not model.senditWatched then
        model.senditWatched = true
        pcall(model.HookScript, model, "OnModelLoaded", Loaded)
    end
end

function Faces.Of(map)
    local out, seen = {}, {}
    for _, d in ipairs(ns.dungeons) do
        if d.map == map then
            for _, boss in ipairs(d.bosses) do
                local npc = boss.npc
                if npc and not seen[npc] and Faces.Unknown(npc) then
                    seen[npc] = true
                    out[#out + 1] = npc
                end
            end
        end
    end
    return out
end

local queue, owner, done, model = {}, nil, nil, nil
local tried, learned = {}, {}
local token = 0  -- the load under way; any other is stale

local Next

local function Finish()
    token = token + 1
    queue, owner = {}, nil
    if model then
        pcall(model.ClearModel, model)
        model:Hide()
    end
    local list, fn = learned, done
    learned, done = {}, nil
    if #list == 0 then return end
    if fn then fn(list) end
    ns.Signals.Emit("faces", list)
end

-- a load ended (loaded or given up): the next one STEP s later
local function Done(mine)
    if mine ~= token then return end
    token = token + 1
    local after = token
    C_Timer.After(STEP, function() if after == token then Next() end end)
end

-- the hidden model let go for good (a load given up may still finish on it); the next load takes a new one
local function Retire()
    if not model then return end
    pcall(model.SetScript, model, "OnModelLoaded", nil)
    pcall(model.ClearModel, model)
    model:Hide()
    model = nil
end

local function Model()
    if model then return model end
    local ok, m = pcall(CreateFrame, "PlayerModel", nil, UIParent)
    if not ok or not m then return nil end
    Sendit.ownFrames[m] = true
    m:SetSize(64, 64)
    m:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 0, 0)
    m:SetAlpha(0)
    pcall(m.EnableMouse, m, false)
    pcall(m.SetScript, m, "OnModelLoaded", function(self)
        if self.token ~= token then return end
        if Read(self, self.npc) then learned[#learned + 1] = self.npc end
        Done(self.token)
    end)
    m:Hide()
    model = m
    return m
end

function Next()
    if not (owner and owner:IsShown()) then return Finish() end
    local npc
    repeat npc = table.remove(queue, 1) until not npc or (not tried[npc] and Faces.Unknown(npc))
    if not npc then return Finish() end
    local m = Model()
    if not m then return Finish() end
    tried[npc] = true
    token = token + 1
    local mine = token
    m.npc, m.token = npc, mine
    m:Show()
    if not pcall(m.SetCreature, m, npc) then return Done(mine) end
    C_Timer.After(WAIT, function()
        if mine == token then Retire() end  -- given up: its late load must not land on the next boss
        Done(mine)
    end)
end

function Faces.Prefetch(npcs, who, fn)
    local want = {}
    for _, npc in ipairs(npcs or {}) do
        if not tried[npc] and Faces.Unknown(npc) then want[#want + 1] = npc end
    end
    if #want == 0 or not who then return end
    local running = owner ~= nil
    queue, owner, done = want, who, fn
    if not running then Next() end
end

function Faces.Busy() return owner ~= nil end

function Faces.Reset()
    learned, done = {}, nil
    Finish()
    tried, model = {}, nil
end

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:SetScript("OnEvent", function(self, _, addon)
    if addon ~= "Sendit_Dungeons" then return end
    self:UnregisterEvent("ADDON_LOADED")
    Apply()
end)
