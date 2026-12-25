--[[
  Tooltip: "Drops from: <boss> (<dungeon>)" on every item tooltip of the game (a tooltip post-call, nothing
  hooked on Blizzard frames), the MAX likeliest sources and a count of the rest; a star leads when wished.
  Profile setting dropTip (UI/Page.lua). Tooltip.Lines(itemID) -> { text, ... } | nil
]]
local _, ns = ...
local Safe, DB = Sendit.Safe, ns.Database
local Tooltip = {}
ns.Tooltip = Tooltip

local MAX = 3
local STAR = "|TInterface\\TargetingFrame\\UI-RaidTargetingIcon_1:0|t "

function Tooltip.Lines(itemID)
    local list = ns.Sources.Of(itemID)
    if not list or #list == 0 then return nil end
    local out = {}
    for i = 1, math.min(MAX, #list) do
        local s = list[i]
        out[i] = ns.L.dropsFrom:format(DB.BossName(s.boss), DB.Name(s.dungeon))
    end
    if #list > MAX then out[#out + 1] = ns.L.dropsMore:format(#list - MAX) end
    if ns.Wishlist.Has(itemID) then out[1] = STAR .. out[1] end
    return out
end

local function ItemID(tooltip, data)
    data = Safe.Plain(data, "table")
    local id = data and Safe.Plain(data.id, "number")
    if id then return id end
    if type(tooltip.GetItem) ~= "function" then return nil end
    local _, link = Safe.Call(tooltip.GetItem, tooltip)
    link = Safe.Plain(link, "string")
    return link and tonumber(link:match("|Hitem:(%d+)"))
end

function Tooltip.OnItem(tooltip, data)
    local profile = ns.module.profile
    if ns.disabled or (profile and profile.dropTip == false) then return end
    local lines = Tooltip.Lines(ItemID(tooltip, data))
    if not lines then return end
    for _, text in ipairs(lines) do tooltip:AddLine(text, 1, 0.82, 0) end
end

if TooltipDataProcessor and Enum and Enum.TooltipDataType then
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, Tooltip.OnItem)
end
