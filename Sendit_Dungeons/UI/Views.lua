--[[
  Views: the pages a host can show, registered by the files that build them (Overview, BossCard, DropsPage,
  WishPage). A host (the window's detail pane) loops the registry: it builds a view on its first show, sets the
  shown one, hides the rest and releases the built ones when it closes. The strip's tabs come from it too.
  Views.Register(view)  view = {
    key, order (strip order),  scope = "dungeon" (default) | "global" (needs no dungeon of its own: any picked one
    hosts it, its tab after the others on every strip while available(d) holds; never in Pages(d): the arrows skip it),
    numbers = true: its pages are the boss numbers 1..#d.bosses (the strip's number window), else one page = key,
    available = fn(d) -> bool (default: always),  label = fn() -> tab text,  tip = fn(d) -> tab tooltip | nil,
    head = true: the host's fixed head (ctx.head) shows above the scroll on its pages,
    create = fn(parent, ctx) -> v (v:SetShown(on), v:Release() optional),
    set = fn(v, d, page, width, ctx) -> height,  waiting = fn(v) -> true: the host holds the page hidden a moment }
  ctx (the host's): { refresh() (the page again), show(page) (another page of the dungeon), head (the head frame) }
  Views.Get(key);  Views.For(page) -> the view showing that page;  Views.List() -> views in order
  Views.Available(view, d) -> a dungeon view that has something for d, or a global view that has something
  Views.Pages(d) -> every page of d in order (the dungeon views available for it);  Views.Unregister(key)
]]
local _, ns = ...
local Views = {}
ns.Views = Views
local list, byKey = {}, {}

function Views.Register(view)
    if byKey[view.key] then Views.Unregister(view.key) end
    view.scope = view.scope or "dungeon"
    byKey[view.key] = view
    list[#list + 1] = view
    table.sort(list, function(a, b) return a.order < b.order end)
end

function Views.Unregister(key)
    byKey[key] = nil
    for i, v in ipairs(list) do if v.key == key then table.remove(list, i) break end end
end

function Views.Get(key) return byKey[key] end
function Views.List() return list end

function Views.For(page)
    if type(page) == "number" then
        for _, v in ipairs(list) do if v.numbers then return v end end
        return nil
    end
    return byKey[page]
end

function Views.Available(view, d)
    if view.scope == "global" then return view.available == nil or view.available(d) == true end
    return view.scope == "dungeon" and d ~= nil and (view.available == nil or view.available(d) == true)
end

function Views.Pages(d)
    local out = {} ---@type (string|integer)[]
    for _, v in ipairs(list) do
        if v.scope == "dungeon" and Views.Available(v, d) then
            if v.numbers then
                for i = 1, #d.bosses do out[#out + 1] = i end
            else
                out[#out + 1] = v.key
            end
        end
    end
    return out
end
