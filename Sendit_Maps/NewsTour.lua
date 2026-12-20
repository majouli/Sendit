--[[
  NewsTour: the walks over what is new in the map window (Sendit:AddTour, shown by the suite's TourView), one per
  version (a new version's tour runs again): 1.17.0 the instance list's search, filters and sections, the daily Reals
  and linking loot; 1.16.0 the journal, the list that folds away, the map's own menu, the run panel and the runs.
  ns.TOUR the newest one's id: the window offers it when it opens; each version's News card has its "Show me".
]]
local _, ns = ...
ns.TOUR = "maps-1.17.0"

local function Window(key) return function() local f = _G["SenditMaps"] return f and f[key] end end
local function List(key) return function() local f = _G["SenditMaps"] return f and f.list and f.list[key] end end
local function Open() if not ns.Window.Shown() then ns.Window.Open() end end

Sendit:AddTour({ id = ns.TOUR, steps = {
    { target = List("search"), open = Open,
      enUS = { "Find anything", "Type a dungeon, a boss, an item or a quest - even \"spire shoulders cloth\". What it found shows under the dungeon; a click takes you right to that boss. Enter opens the first." },
      deDE = { "Alles finden", "Tippe einen Dungeon, einen Boss, ein Item oder eine Quest - sogar \"spitze schultern stoff\". Was gefunden wurde, steht unter dem Dungeon; ein Klick bringt dich direkt zu dem Boss. Enter öffnet den ersten." },
      frFR = { "Tout trouver", "Tapez un donjon, un boss, un objet ou une quête - même \"pic épaules tissu\". Ce qui est trouvé s'affiche sous le donjon ; un clic vous mène droit au boss. Entrée ouvre le premier." },
      esES = { "Encuéntralo todo", "Escribe una mazmorra, un jefe, un objeto o una misión - incluso \"cumbre hombros tela\". Lo encontrado aparece bajo la mazmorra; un clic te lleva directo a ese jefe. Intro abre el primero." },
      ruRU = { "Найти всё", "Введите подземелье, босса, предмет или задание - даже \"пик плечи ткань\". Найденное видно под подземельем; щелчок ведёт прямо к боссу. Enter открывает первое." } },
    { target = List("filterBar"),
      enUS = { "Filters", "Only what fits your level, what still gives Reals today, or where your quests are. Click again to turn one off." },
      deDE = { "Filter", "Nur was zu deinem Level passt, was heute noch Reales gibt oder wo deine Quests sind. Nochmal klicken schaltet ab." },
      frFR = { "Filtres", "Seulement ce qui va à votre niveau, ce qui donne encore des réaux aujourd'hui ou là où sont vos quêtes. Un autre clic l'enlève." },
      esES = { "Filtros", "Solo lo de tu nivel, lo que hoy aún da reales o donde están tus misiones. Otro clic lo quita." },
      ruRU = { "Фильтры", "Только по вашему уровню, где сегодня ещё есть реалы или где ваши задания. Повторный щелчок отключает." } },
    { target = function() local f = _G["SenditMaps"] return f and f.list and f.list.heads[1] end,
      enUS = { "Dungeons and raids", "Fold each part away with a click. A coin means Reals are still waiting there today; on the right, the levels." },
      deDE = { "Dungeons und Schlachtzüge", "Jeden Teil klappst du per Klick weg. Eine Münze heißt: Dort warten heute noch Reales; rechts die Stufen." },
      frFR = { "Donjons et raids", "Repliez chaque partie d'un clic. Une pièce : des réaux vous y attendent encore aujourd'hui ; à droite, les niveaux." },
      esES = { "Mazmorras y bandas", "Pliega cada parte con un clic. Una moneda: allí aún te esperan reales hoy; a la derecha, los niveles." },
      ruRU = { "Подземелья и рейды", "Каждую часть можно свернуть щелчком. Монета - там сегодня ещё ждут реалы; справа уровни." } },
    { target = function() local f = _G["SenditMaps"] return f and f.runPanel and f.runPanel.bosses end,
      enUS = { "Daily Reals", "Each boss gives its Reals once a day. Here: how many this dungeon still has for you today; on the map, a coin on each boss that still gives them." },
      deDE = { "Tägliche Reales", "Jeder Boss gibt seine Reales einmal am Tag. Hier: wie viele dieser Dungeon heute noch für dich hat; auf der Karte trägt jeder Boss, der noch welche gibt, eine Münze." },
      frFR = { "Réaux du jour", "Chaque boss donne ses réaux une fois par jour. Ici : combien ce donjon en a encore pour vous aujourd'hui ; sur la carte, une pièce sur chaque boss qui en donne encore." },
      esES = { "Reales diarios", "Cada jefe da sus reales una vez al día. Aquí: cuántos le quedan hoy a esta mazmorra para ti; en el mapa, una moneda en cada jefe que aún los da." },
      ruRU = { "Ежедневные реалы", "Каждый босс даёт реалы раз в день. Здесь - сколько их сегодня ещё осталось в этом подземелье; на карте монета у каждого босса, который ещё их даёт." } },
    { target = Window("runPanel"),
      enUS = { "Share loot", "Shift-click any item here to post it in chat." },
      deDE = { "Beute teilen", "Shift-Klick auf ein Item hier postet es in den Chat." },
      frFR = { "Partager le butin", "Maj-clic sur un objet ici pour le mettre dans le chat." },
      esES = { "Comparte botín", "Mayús-clic en un objeto aquí lo pone en el chat." },
      ruRU = { "Поделиться добычей", "Shift-щелчок по предмету здесь вставляет его в чат." } },
} })

Sendit:AddTour({ id = "maps-1.16.0", steps = {
    { target = Window("journal"), open = Open,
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
