--[[
  News: the entries of the "What's new" window. Every addon of the suite brings its own (its News.lua), so
  only loaded addons register and a player reads only about the modules they have:
    Sendit:AddNews({ { version = "x.y.z", icon, enUS = { title, text, how }, deDE = .., frFR, esES, ruRU,
      tour = id (optional: a Tours id the card's "Show me" starts),
      pictures = { { file, coords = { l, r, t, b }, map = instance map ID (its name under it) | name }, .. } (optional),
      animation = { file, cols, rows, frames, w, h, seconds, map | name } (optional: a flipbook, UI/NewsAnim.lua) }, .. })
  SenditDB.newsSeen = the newest version the player has seen (nil: none yet).
  News.Unseen() -> entries newer than newsSeen, newest version first, at most MAX (none seen yet: the newest
    version only);  News.Newest() -> the newest version's entries;  News.MarkSeen()
  News.Text(entry) -> title, text, how (suite language, else English);  News.Missing(entry) -> { language codes }
  Window texts: Sendit.NewsL (TITLE, OK, AGAIN, HOW).
]]
local _, ns = ...

local News = { entries = {} }
ns.News = News

local MAX = 4  -- cards in one window (it must fit a small screen); older unseen ones are dropped

-- "1.10.2" -> 1, 10, 2
local function Parts(version)
    local a, b, c = tostring(version or ""):match("^(%d+)%.?(%d*)%.?(%d*)")
    return tonumber(a) or 0, tonumber(b) or 0, tonumber(c) or 0
end

local function Newer(a, b)
    if b == nil then return a ~= nil end
    local a1, a2, a3 = Parts(a)
    local b1, b2, b3 = Parts(b)
    if a1 ~= b1 then return a1 > b1 end
    if a2 ~= b2 then return a2 > b2 end
    return a3 > b3
end
News.Newer = Newer

function ns:AddNews(list)
    for _, entry in ipairs(list) do
        if type(entry) == "table" and entry.version then
            local all = News.entries
            entry.order = #all + 1
            all[#all + 1] = entry
        end
    end
    table.sort(News.entries, function(a, b)
        if a.version ~= b.version then return Newer(a.version, b.version) end
        return a.order < b.order
    end)
end

local function NewestVersion()
    local first = News.entries[1]
    return first and first.version
end

function News.Newest()
    local out, newest = {}, NewestVersion()
    for _, e in ipairs(News.entries) do
        if e.version == newest then out[#out + 1] = e end
    end
    return out
end

function News.Unseen()
    local seen = ns.db and ns.db.newsSeen
    if seen == nil then return News.Newest() end
    local out = {}
    for _, e in ipairs(News.entries) do
        if #out >= MAX then break end
        if Newer(e.version, seen) then out[#out + 1] = e end
    end
    return out
end

function News.MarkSeen()
    local newest = NewestVersion()
    if ns.db and newest and Newer(newest, ns.db.newsSeen) then ns.db.newsSeen = newest end
end

function News.Text(entry)
    local t = entry[ns.Locale.Code()] or entry.enUS or {}
    return t[1], t[2], t[3]
end

function News.Missing(entry)
    local out = {}
    for _, lang in ipairs(ns.Locale.LANGUAGES) do
        local t = entry[lang.code]
        if type(t) ~= "table" or not (t[1] and t[2] and t[3]) then out[#out + 1] = lang.code end
    end
    return out
end

ns.NewsL = ns.Locale.New({
    enUS = { TITLE = "What's new", OK = "Got it", AGAIN = "/sendit news shows this again.", HOW = "How" },
    deDE = { TITLE = "Neu in Sendit", OK = "Verstanden", AGAIN = "/sendit news zeigt das wieder.", HOW = "So geht's" },
    frFR = { TITLE = "Nouveautés", OK = "Compris", AGAIN = "/sendit news l'affiche à nouveau.", HOW = "Comment" },
    esES = { TITLE = "Novedades", OK = "Entendido", AGAIN = "/sendit news lo vuelve a mostrar.", HOW = "Cómo" },
    ruRU = { TITLE = "Что нового", OK = "Понятно", AGAIN = "/sendit news покажет это снова.", HOW = "Как" },
})
