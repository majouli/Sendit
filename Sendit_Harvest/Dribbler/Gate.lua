local _, ns = ...

local G = {}
ns.DribblerGate = G

local frames, hooks, listeners = {}, {}, {}
local on = false

function G.On()
    local db = ns.module and ns.module.db
    return db ~= nil and db.dribbler ~= false
end

function G.Active() return on end

function G.Set(value)
    ns.module.db.dribbler = value and true or false
    ns.SettingsChanged()
end

local function Register(entry, want)
    for _, e in ipairs(entry.list) do
        if want then
            pcall(entry.frame.RegisterEvent, entry.frame, e)
        else
            pcall(entry.frame.UnregisterEvent, entry.frame, e)
        end
    end
end

function G.Events(frame, list)
    local entry = { frame = frame, list = list }
    frames[#frames + 1] = entry
    if on then Register(entry, true) end
end

function G.Hook(install)
    local entry = { install = install }
    hooks[#hooks + 1] = entry
    if on then
        entry.done = true
        install()
    end
end

function G.OnSwitch(fn) listeners[#listeners + 1] = fn end

local function Apply()
    local want = G.On()
    if want == on then return end
    on = want
    for _, entry in ipairs(frames) do Register(entry, want) end
    if want then
        for _, entry in ipairs(hooks) do
            if not entry.done then
                entry.done = true
                entry.install()
            end
        end
    end
    for _, fn in ipairs(listeners) do fn(want) end
    Sendit.AuctionDock.Layout()
    if Sendit.Options._Nav and Sendit.Options._Nav() then Sendit.Options:Rebuild() end
end
G.Apply = Apply

Sendit.OnReady(Apply)
Sendit.OnSettingsChanged(Apply)
