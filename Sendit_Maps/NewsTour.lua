--[[
  NewsTour: the walk over what is new in the map window (Sendit:AddTour, shown by the suite's TourView) - the journal, the
  list that folds away, the map's own menu, the run panel beside it and the runs. ns.TOUR its id (one per version: a new version's tour runs again);
  the window offers it when it opens, the News card of this version has its "Show me".
]]
local _, ns = ...
ns.TOUR = "maps-1.16.0"

local function Window(key) return function() local f = _G["SenditMaps"] return f and f[key] end end

Sendit:AddTour({ id = ns.TOUR, steps = {
    { target = Window("journal"), open = function() if not ns.Window.Shown() then ns.Window.Open() end end,
      enUS = { "Journal", "Every run you made: when, how long, gold, bosses and who was with you. Filter, search and delete." },
      deDE = { "Journal", "Jeder Lauf, den du gemacht hast: wann, wie lange, Gold, Bosse und wer dabei war. Filtern, suchen und löschen." },
      frFR = { "Journal", "Chaque sortie faite : quand, combien de temps, l'or, les boss et qui était là. Filtrer, chercher et supprimer." },
      esES = { "Diario", "Cada visita que hiciste: cuándo, cuánto tiempo, oro, jefes y quién iba contigo. Filtra, busca y borra." },
      ruRU = { "Журнал", "Каждый ваш поход: когда, сколько длился, золото, боссы и кто был с вами. Фильтры, поиск и удаление." } },
    { target = Window("fold"),
      enUS = { "More room for the map", "Fold the list of dungeons away here; the map takes its place." },
      deDE = { "Mehr Platz für die Karte", "Hier klappst du die Dungeonliste weg, die Karte nimmt ihren Platz ein." },
      frFR = { "Plus de place pour la carte", "Repliez ici la liste des donjons, la carte prend sa place." },
      esES = { "Más sitio para el mapa", "Aquí pliegas la lista de mazmorras y el mapa ocupa su lugar." },
      ruRU = { "Больше места для карты", "Здесь список подземелий сворачивается, карта занимает его место." } },
    { target = Window("options"),
      enUS = { "The map's menu", "Pick the map's look and what it shows: bosses, quests, caves and the small map in the corner." },
      deDE = { "Das Kartenmenü", "Wähle den Kartenstil und was die Karte zeigt: Bosse, Quests, Höhlen und die kleine Karte in der Ecke." },
      frFR = { "Le menu de la carte", "Choisissez le style et ce que la carte montre : boss, quêtes, grottes et la petite carte dans le coin." },
      esES = { "El menú del mapa", "Elige el estilo y lo que muestra el mapa: jefes, misiones, cuevas y el mapa pequeño de la esquina." },
      ruRU = { "Меню карты", "Выберите вид карты и что она показывает: боссов, задания, пещеры и маленькую карту в углу." } },
    { target = Window("runPanel"),
      enUS = { "Your run", "Everything for the dungeon you're in: time, gold and bosses down, a route to pick, a search for items, bosses and quests, the dungeon's quests and every boss's loot with what it gains you." },
      deDE = { "Dein Lauf", "Alles zum Dungeon, in dem du bist: Zeit, Gold und besiegte Bosse, eine Route zum Auswählen, die Suche nach Items, Bossen und Quests, die Quests des Dungeons und die Beute jedes Bosses mit dem, was sie dir bringt." },
      frFR = { "Votre sortie", "Tout pour le donjon où vous êtes : temps, or et boss tombés, un itinéraire à choisir, la recherche d'objets, de boss et de quêtes, les quêtes du donjon et le butin de chaque boss avec ce qu'il vous apporte." },
      esES = { "Tu visita", "Todo de la mazmorra en la que estás: tiempo, oro y jefes caídos, una ruta para elegir, la búsqueda de objetos, jefes y misiones, las misiones de la mazmorra y el botín de cada jefe con lo que te aporta." },
      ruRU = { "Ваш поход", "Всё о подземелье, где вы сейчас: время, золото и побеждённые боссы, маршрут на выбор, поиск предметов, боссов и заданий, задания подземелья и добыча каждого босса с её пользой для вас." } },
    { target = Window("routes"),
      enUS = { "Routes", "Ready-made routes through the dungeon, boss by boss, each leg in its own colour." },
      deDE = { "Routen", "Fertige Routen durch den Dungeon, Boss für Boss, jede Etappe in eigener Farbe." },
      frFR = { "Itinéraires", "Des itinéraires tout prêts dans le donjon, boss après boss, chaque étape de sa couleur." },
      esES = { "Rutas", "Rutas hechas por la mazmorra, jefe a jefe, cada tramo de su color." },
      ruRU = { "Маршруты", "Готовые маршруты по подземелью, от босса к боссу, каждый отрезок своим цветом." } },
} })
