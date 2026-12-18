--[[
  Tours: short guided walks over what is new - each module brings its own (beside its News entries), the core shows
  them (UI/TourView.lua: the screen dims around the part, a gold frame glides there and pulses, a bubble says what
  it is). A tour runs once by itself (Offer, when its module's window opens), and again from its News card.
    Sendit:AddTour({ id, steps = { { target = fn() -> frame | nil, open = fn() (optional, run before the step),
      enUS = { title, text }, deDE = .., frFR, esES, ruRU }, .. } })  (as News entries: title, text by place)
  A step whose target is missing or hidden is left out.
  Tours.Offer(id) the tour unless seen (after a short wait, never in combat);  Tours.Start(id) it now;
  Tours.Has(id);  Tours.Text(step) -> title, text (suite language, else English);  Tours.Seen(id) / MarkSeen(id)
  Seen: SenditDB.toursSeen[id] = true.  Texts: Sendit.TourL (NEXT, DONE, SKIP, SHOW).
]]
local _, ns = ...
local Tours = { list = {} }
ns.Tours = Tours

local WAIT = 0.6  -- seconds after the window opened before its tour starts (it lays itself out first)

function ns:AddTour(tour)
    if type(tour) == "table" and tour.id and type(tour.steps) == "table" then Tours.list[tour.id] = tour end
end

function Tours.Has(id) return Tours.list[id] ~= nil end

local function Seen() SenditDB.toursSeen = type(SenditDB.toursSeen) == "table" and SenditDB.toursSeen or {} return SenditDB.toursSeen end
function Tours.Seen(id) return Seen()[id] == true end
function Tours.MarkSeen(id) Seen()[id] = true end

function Tours.Text(step)
    local own, en = step[ns.Locale.Code()] or step.enUS or {}, step.enUS or {}
    return own[1] or en[1] or "", own[2] or en[2] or ""
end

function Tours.Start(id)
    local tour = Tours.list[id]
    if not tour or InCombatLockdown() then return end
    Tours.MarkSeen(id)
    ns.TourView.Run(tour)
end

function Tours.Offer(id)
    if not Tours.Has(id) or Tours.Seen(id) then return end
    C_Timer.After(WAIT, function() if not Tours.Seen(id) then Tours.Start(id) end end)
end

ns.TourL = ns.Locale.New({
    enUS = { NEXT = "Next", DONE = "Done", SKIP = "Skip", SHOW = "Show me" },
    deDE = { NEXT = "Weiter", DONE = "Fertig", SKIP = "Überspringen", SHOW = "Zeig's mir" },
    frFR = { NEXT = "Suivant", DONE = "Terminé", SKIP = "Passer", SHOW = "Montre-moi" },
    esES = { NEXT = "Siguiente", DONE = "Hecho", SKIP = "Saltar", SHOW = "Muéstramelo" },
    ruRU = { NEXT = "Далее", DONE = "Готово", SKIP = "Пропустить", SHOW = "Показать" },
})
