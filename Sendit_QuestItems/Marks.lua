--[[ Marks: read-only bag overlays. Only actual carried slots can show a mark. Bag addons
  own their buttons and may recycle them for another item or another character. ]]
local _, ns = ...
local Theme, Safe = Sendit.Theme, Sendit.Safe
local Plain, Call = Safe.Plain, Safe.Call
local serial = 0
local overlays = setmetatable({}, { __mode = "k" })
local hooked, registered, refreshButtons, other = {}, false, nil, nil
local watched = {}

local function Make(parent)
    serial = serial + 1
    local f = CreateFrame("Frame", "SenditQuestItemMark" .. serial, parent)
    f:SetSize(16, 16)
    f:SetFrameLevel(parent:GetFrameLevel() + 6)
    f:EnableMouse(false)
    local base = Theme.Circle(f, "shadow", 16, "BACKGROUND")
    base:SetPoint("CENTER")
    Theme.Paint(base, "shadow", 0.96)
    f.sign = Theme.Text(f, "title", "danger")
    f.sign:SetPoint("CENTER", 0, 1)
    f:Hide()
    return f
end

local function Mark(id)
    local result = ns.Result(id)
    local reason = result and result.reason
    if reason == "done" or reason == "extra" then return reason end
    return false
end

local function Paint(f, bag, slot, expected, watch)
    if ns.disabled or not bag or bag < 0 or bag > ns.lastBag or not slot or slot < 1 then return false end
    local id = Plain(Call(C_Container and C_Container.GetContainerItemID, bag, slot), "number")
    if not id or id ~= expected or not ns.links[id] then return false end
    local mark = Mark(id)
    if watch then watched[id] = mark end
    if not mark then return false end
    local done = mark == "done"
    f.sign:SetText(done and "×" or "+")
    Theme.Paint(f.sign, done and "danger" or "warning")
    return true
end

local function Overlay(target, bag, slot, id)
    if not target then return end
    local f = overlays[target]
    if not f then
        if not id or not ns.links[id] then return end
        f = Make(target)
        f:SetPoint("TOPRIGHT", target, "TOPRIGHT", -1, -1)
        overlays[target] = f
    end
    f.bag, f.slot, f.item = bag, slot, id
    f:SetShown(Paint(f, bag, slot, id))
end

local function Blizzard(frame)
    if not frame.EnumerateValidItems then return end
    for _, button in frame:EnumerateValidItems() do
        local bag = Plain(Call(button.GetBagID, button), "number")
        local slot = Plain(Call(button.GetID, button), "number")
        local id = bag and slot and Plain(Call(C_Container.GetContainerItemID, bag, slot), "number")
        Overlay(button, bag, slot, id)
    end
end

local function Hook(frame)
    if frame and not hooked[frame] and type(frame.UpdateItems) == "function" then
        hooked[frame] = true
        hooksecurefunc(frame, "UpdateItems", Blizzard)
    end
end

local function Corner(f, details)
    local loc = details and Plain(details.itemLocation, "table")
    if not loc then return false end
    return Paint(f, Plain(loc.bagID, "number"), Plain(loc.slotIndex, "number"), Plain(details.itemID, "number"), true)
end

local function Register()
    Hook(_G["ContainerFrameCombinedBags"])
    for i = 1, _G["NUM_CONTAINER_FRAMES"] or 13 do Hook(_G["ContainerFrame" .. i]) end
    local bags = _G["Baganator"]
    local api = bags and bags.API
    if not registered and api and api.RegisterCornerWidget then
        registered = true
        refreshButtons = api.RequestItemButtonsRefresh
        api.RegisterCornerWidget("Sendit · " .. ns.L.title, "sendit_quest_items", Corner, Make,
            { corner = "top_right", priority = 1 })
    end
    local eui = _G["EUI_Bags"]
    if not other and eui and eui.RegisterItemOverlayIcon then
        other = eui
        eui.RegisterItemOverlayIcon("Sendit_QuestItems", function(button, data)
            local target = button and button._textOverlay
            local info = data and Plain(data.info, "table")
            local id = info and Plain(info.itemID, "number")
            if not id then
                local link = data and Plain(data.itemLink, "string")
                id = link and tonumber(link:match("item:(%d+)"))
            end
            Overlay(target, data and Plain(data.bag, "number"), data and Plain(data.slot, "number"), id)
        end)
    end
end

function ns.Repaint()
    for _, f in pairs(overlays) do f:SetShown(Paint(f, f.bag, f.slot, f.item)) end
    local changed = false
    for id, previous in pairs(watched) do
        local current = Mark(id)
        if current ~= previous then changed = true end
        if not ns.disabled and not ns.Result(id) then watched[id] = nil else watched[id] = current end
    end
    if changed and refreshButtons then Call(refreshButtons) end
end

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", Register)
Register()
