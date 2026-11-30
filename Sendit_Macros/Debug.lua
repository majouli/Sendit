--[[
  Debug (diagnostic, English): /macros dump - a snapshot of the macro list, every filled action slot
  (GetActionInfo / GetActionText) and every catalog macro's state goes into SenditMacrosDebug
  (account SavedVariables; written on /reload or logout) for analysis.
  ns.Dump()
]]
local _, ns = ...
local isSecret = issecretvalue or function() return false end

local function Shown(v) if isSecret(v) then return "<secret>" end return v end

-- the first three results of a client call, secret ones as text
local function Plain(...)
    local ok, a, b, c = pcall(...)
    if not ok then return end
    return Shown(a), Shown(b), Shown(c)
end

local function Macros()
    local list = {}
    local account, char = Plain(GetNumMacros)
    local maxAccount = _G["MAX_ACCOUNT_MACROS"] or 120
    local function Add(i)
        local name, icon, body = Plain(GetMacroInfo, i)
        if name then list[#list + 1] = { index = i, name = name, icon = icon, body = body } end
    end
    for i = 1, account or 0 do Add(i) end
    for i = maxAccount + 1, maxAccount + (char or 0) do Add(i) end
    return list, account, char
end

local function Slots()
    local list = {}
    for slot = 1, 180 do
        local kind, id, sub = Plain(GetActionInfo, slot)
        if kind then
            list[#list + 1] = { slot = slot, kind = kind, id = id, sub = sub, text = (Plain(_G["GetActionText"], slot)) }
        end
    end
    return list
end

local function Catalog()
    local list = {}
    local _, class = Plain(UnitClass, "player")
    for _, m in ipairs(type(class) == "string" and ns.Build.List(class) or {}) do
        list[#list + 1] = { name = m.name, kind = m.entry.kind, tree = m.entry.tree, known = m.known,
            found = ns.Store.Find(m.body), body = m.body }
    end
    return list, class
end

function ns.Dump()
    local macros, account, char = Macros()
    local catalog, class = Catalog()
    local slots = Slots()
    SenditMacrosDebug = {
        time = date("%Y-%m-%d %H:%M:%S"), build = select(2, GetBuildInfo()), class = class,
        numAccount = account, numChar = char, macros = macros, slots = slots, catalog = catalog,
    }
    print(("Sendit Macros dump: %d macros, %d filled slots, %d catalog macros - /reload to save"):format(
        #macros, #slots, #catalog))
end
