--[[
  DataLocale: the one language whose lore and boss guides are loaded (Data/Lore_<locale>.lua, BossGuide_<locale>.lua
  return at once for any other) - the client's (enGB -> enUS, esMX -> esES; a language without texts: enUS). The data
  loads before the saved settings exist, so the suite's language switch does not change it.
  ns.DataLocale = "enUS" | "deDE" | "frFR" | "esES" | "ruRU"
]]
local _, ns = ...
local ALIAS = { enGB = "enUS", esMX = "esES" }
local KEPT = { enUS = true, deDE = true, frFR = true, esES = true, ruRU = true }
local code = GetLocale and GetLocale() or "enUS"
code = ALIAS[code] or code
ns.DataLocale = KEPT[code] and code or "enUS"
