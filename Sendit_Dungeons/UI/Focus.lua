--[[
  Focus: the item a target asks for (State item) - its icons glow like a search hit (LootIcon asks Is), and once the
  page is laid out (next frame) the page scrolls so its first shown icon is in view (a third from the top).
  Focus.Is(itemID);  Focus.Icon() -> the focused item's shown icon (LootGrid.Find) | nil
  Focus.Reveal(scroll) -> true when armed (an item is focused)
]]
local _, ns = ...
local State = ns.State
local Focus = {}
ns.Focus = Focus

function Focus.Is(itemID) return itemID ~= nil and State.Get("item") == itemID end

function Focus.Icon()
    local item = State.Get("item")
    return item and ns.LootGrid.Find(item) or nil
end

local function Into(scroll)
    local icon = Focus.Icon()
    if not (icon and scroll and scroll:IsVisible()) then return end
    local top, at = scroll.content:GetTop(), icon:GetTop()
    if type(top) ~= "number" or type(at) ~= "number" then return end
    local y, view, cur = top - at, scroll:GetHeight() or 0, scroll:GetVerticalScroll() or 0
    if y >= cur and y + (icon:GetHeight() or 0) <= cur + view then return end
    local most = math.max(0, (scroll.content:GetHeight() or 0) - view)
    scroll:SetVerticalScroll(math.max(0, math.min(most, y - view / 3)))
end

function Focus.Reveal(scroll)
    if not State.Get("item") then return false end
    ns.Signals.Schedule("focus", 0, function() Into(scroll) end, true)
    return true
end
