--[[
  Router: where the browser goes. One target shape: { dungeon = id, page = "overview" | boss index | "drops" | a view's
  key, boss = index, item = itemID (the icon to focus), query = text }. Resolve fills the gaps: an item -> its likeliest
  source (Sources: biggest chance first; in the dungeon asked for, if one is; a drop anywhere in the instance -> its
  drops page); a global view's page without a dungeon -> the picked one (else the first); no page -> the boss asked for,
  else the default page of a newly picked dungeon (its first boss with set pieces while sets are on, else its first
  boss the search hits, else its overview); a page it does not have -> its overview.
  Router.Resolve(target) -> resolved copy (dungeon nil: no such dungeon);  Router.Default(d) -> page;
  Router.Valid(d, page) -> page | "overview" (a global view's page while it has something counts);
  Router.Pages(d) -> the dungeon's pages in order (Views)
  Router.Pick(id) picks and opens a dungeon (State dungeon, open; boost and search rate it first; saved)
  Router.Apply(resolved) picks its dungeon and sets its page and focus (State page, pageFor, item; a Pick clears item)
  Router.Parse(text) -> target | nil  "43/drops", "43/4", "43/boss/4/item/16717", "item/16717", "wishlist" (a view's
    key alone); a part it does not know, or no "/" and no view key: nil (the text is a search)
  Router.Here() -> resolved target of the dungeon the player stands in, at its next boss | nil (Current.Here)
  Router.Open(target | dungeonID) -> the window shown there (Signals "show"; an item with no source: nothing)
  Router.Text(target) -> its string form (the inverse of Parse)
]]
local _, ns = ...
local DB, State = ns.Database, ns.State
local Router = {}
ns.Router = Router

function Router.Pages(d) return ns.Views.Pages(d) end

function Router.Valid(d, page)
    local view = type(page) == "string" and ns.Views.Get(page)
    if view and view.scope == "global" and ns.Views.Available(view, d) then return page end
    for _, p in ipairs(Router.Pages(d)) do if p == page then return page end end
    return "overview"
end

function Router.Default(d)
    for _, test in ipairs({ ns.Sets.On() and function(boss) return ns.Facts.SetHits(boss) > 0 end,
            ns.Find.Active() and ns.Find.Boss }) do
        if test then
            for i, boss in ipairs(d.bosses) do if test(boss) then return i end end
        end
    end
    return "overview"
end

function Router.Resolve(target)
    local t = { dungeon = target.dungeon, page = target.page, boss = target.boss, item = target.item,
        query = target.query }
    if t.item and t.boss == nil and t.page == nil then
        for _, s in ipairs(ns.Sources.Of(t.item) or {}) do
            if t.dungeon == nil or s.dungeon.id == t.dungeon then
                t.dungeon, t.boss = s.dungeon.id, s.index
                if not s.index then t.page = "drops" end
                break
            end
        end
    end
    local view = t.page and ns.Views.Get(t.page)
    if t.dungeon == nil and view and view.scope == "global" then
        t.dungeon = State.Get("dungeon") or (DB.All()[1] or {}).id
    end
    local d = t.dungeon and DB.Get(t.dungeon)
    if not d then
        t.dungeon = nil
        return t
    end
    if t.page == nil then t.page = t.boss or Router.Default(d) end
    t.page = Router.Valid(d, t.page)
    t.boss = type(t.page) == "number" and t.page or nil
    return t
end

function Router.Pick(id)
    State.Set({ dungeon = id, open = true })
    State.Set("boss", nil)
    State.Set("item", nil)
    ns.Boost.Prefer(id)
    ns.Find.Prefer(DB.Get(id))
    State.Save()
end

function Router.Apply(t)
    Router.Pick(t.dungeon)
    State.Set({ pageFor = t.dungeon, page = t.page })
    State.Set("item", t.item)
end

function Router.Parse(text)
    if type(text) ~= "string" then return nil end
    local parts = {}
    for p in text:lower():gmatch("[^/%s]+") do parts[#parts + 1] = p end
    local bare = #parts == 1 and ns.Views.Get(parts[1]) ~= nil
    if #parts == 0 or not (text:find("/", 1, true) or bare) then return nil end
    local t, i = {}, 1
    if tonumber(parts[1]) then t.dungeon, i = tonumber(parts[1]), 2 end
    while parts[i] do
        local word, n = parts[i], tonumber(parts[i + 1])
        if (word == "boss" or word == "item") and n then
            t[word], i = n, i + 2
        elseif tonumber(word) and t.dungeon and not t.boss then
            t.boss, i = tonumber(word), i + 1
        elseif ns.Views.Get(word) and not t.page then
            t.page, i = word, i + 1
        else
            return nil
        end
    end
    if not (t.dungeon or t.item or t.page) then return nil end
    return t
end

function Router.Text(t)
    local out = {}
    if t.dungeon then out[#out + 1] = tostring(t.dungeon) end
    if type(t.page) == "string" then out[#out + 1] = t.page end
    local boss = t.boss or (type(t.page) == "number" and t.page or nil)
    if boss then out[#out + 1] = "boss/" .. boss end
    if t.item then out[#out + 1] = "item/" .. t.item end
    return table.concat(out, "/")
end

function Router.Here()
    local id, _, boss = ns.Current.Here()
    if not (id and DB.Get(id)) then return nil end
    return Router.Resolve({ dungeon = id, boss = boss, page = boss == nil and "overview" or nil })
end

function Router.Open(target)
    if ns.disabled then return end
    if type(target) ~= "table" then target = { dungeon = target } end
    if not target.dungeon and (target.item or target.page) then
        target = Router.Resolve(target)
        if not target.dungeon then return end
    end
    ns.Signals.Emit("show", target)
end
