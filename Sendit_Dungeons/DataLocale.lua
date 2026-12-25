--[[
  DataLocale: the one language whose lore and boss guides are loaded (Data/Lore_<locale>.lua, BossGuide_<locale>.lua
  return at once for any other) - the suite's language (Sendit.Locale.Code: the core's saved settings are loaded before
  this module, it depends on the core), else the client's (enGB -> enUS, esMX -> esES; a language without texts: enUS).
  A switch of the suite language takes effect after a reload.
  ns.DataLocale = "enUS" | "deDE" | "frFR" | "esES" | "ruRU"
  ns.DataForeign = the data language is not the client's (texts the client gives, as spell names, come in another)
]]
local _, ns = ...
local ALIAS = { enGB = "enUS", esMX = "esES" }
local KEPT = { enUS = true, deDE = true, frFR = true, esES = true, ruRU = true }
-- the core's saved settings are loaded right after its files, before this module runs (it depends on the core); its
-- profiles may not be picked yet, so the picked profile's language is read from the saved table itself
local function Saved()
    local db, char = rawget(_G, "SenditDB"), rawget(_G, "SenditCharDB")
    local profiles = type(db) == "table" and type(db.profiles) == "table" and db.profiles
    local name = type(char) == "table" and type(char.profile) == "string" and char.profile or "Default"
    local p = profiles and (profiles[name] or profiles.Default)
    local lang = type(p) == "table" and type(p.design) == "table" and p.design.language
    return type(lang) == "string" and lang ~= "auto" and lang or nil
end
local ok, suite = pcall(function() return Sendit and Sendit.Locale and Sendit.Locale.Code() end)
local client = (GetLocale and GetLocale()) or "enUS"
local code = Saved() or (ok and type(suite) == "string" and suite) or client
code = ALIAS[code] or code
ns.DataLocale = KEPT[code] and code or "enUS"
ns.DataForeign = ns.DataLocale ~= (ALIAS[client] or client)
