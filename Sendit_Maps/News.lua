--[[
  News: what is new in Maps, for the suite's "What's new" window (Sendit:AddNews, newest first).
]]
Sendit:AddNews({
    {
        version = "1.22.0", icon = "Interface\\AddOns\\Sendit_Maps\\Media\\Icon",
        enUS = { "The map knows where to go next", "With no route picked, the map suggests the nearest boss you can reach - one click makes it your goal. A boss you cannot walk back to says so, and the next way is there right after every kill.", "Map (M) in a dungeon." },
        deDE = { "Die Karte weiß, wohin es weitergeht", "Ohne gewählte Route schlägt die Karte den nächsten Boss vor, den du erreichst - ein Klick macht ihn zu deinem Ziel. Ein Boss, zu dem du nicht mehr zurückkommst, sagt es dir, und nach jedem Kill steht sofort der nächste Weg.", "Karte (M) im Dungeon." },
        frFR = { "La carte sait où aller ensuite", "Sans itinéraire choisi, la carte propose le boss le plus proche que tu peux atteindre - un clic en fait ton objectif. Un boss où tu ne peux plus revenir le dit, et le chemin suivant est là juste après chaque victoire.", "Carte (M) en donjon." },
        esES = { "El mapa sabe adónde ir después", "Sin ruta elegida, el mapa propone el jefe más cercano al que puedes llegar: un clic lo convierte en tu objetivo. Un jefe al que ya no puedes volver te lo dice, y el siguiente camino aparece justo después de cada victoria.", "Mapa (M) en una mazmorra." },
        ruRU = { "Карта знает, куда дальше", "Если маршрут не выбран, карта предлагает ближайшего босса, до которого можно дойти, - один щелчок делает его твоей целью. Босс, к которому уже не вернуться, так и говорит, а следующий путь появляется сразу после каждой победы.", "Карта (M) в подземелье." },
    },
    {
        version = "1.21.0", icon = "Interface\\AddOns\\Sendit_Maps\\Media\\Icon",
        enUS = { "Raid bosses where you fight them", "In the Barrow Deeps and on Mount Hyjal the bosses stand on the floor and spot where raids really fight them. A floor you pick by hand stays.", "Map (M) in a raid." },
        deDE = { "Raidbosse dort, wo du sie bekämpfst", "In den Barrow Deeps und am Hyjal stehen die Bosse auf der Ebene und an der Stelle, wo Raids sie wirklich bekämpfen. Eine von Hand gewählte Ebene bleibt.", "Karte (M) im Raid." },
        frFR = { "Les boss de raid là où on les combat", "Dans les Barrow Deeps et au mont Hyjal, les boss sont à l'étage et à l'endroit où les raids les combattent vraiment. Un étage choisi à la main reste.", "Carte (M) en raid." },
        esES = { "Jefes de banda donde se lucha contra ellos", "En las Barrow Deeps y en el monte Hyjal los jefes están en el piso y el lugar donde las bandas luchan de verdad. Un piso elegido a mano se queda.", "Mapa (M) en una banda." },
        ruRU = { "Рейдовые боссы там, где с ними сражаются", "В Barrow Deeps и на горе Хиджал боссы стоят на том уровне и в том месте, где рейды на самом деле с ними бьются. Уровень, выбранный вручную, остаётся.", "Карта (M) в рейде." },
    },
    {
        version = "1.20.0", icon = "Interface\\AddOns\\Sendit_Maps\\Media\\Icon",
        enUS = { "Better pathfinding in raids", "General improvements.", "Map (M)." },
        deDE = { "Verbesserte Wegfindung in Raids", "Allgemeine Verbesserungen.", "Karte (M)." },
        frFR = { "Meilleur itinéraire en raid", "Améliorations générales.", "Carte (M)." },
        esES = { "Mejor búsqueda de ruta en bandas", "Mejoras generales.", "Mapa (M)." },
        ruRU = { "Улучшенный поиск пути в рейдах", "Общие улучшения.", "Карта (M)." },
    },
    {
        version = "1.19.0", icon = "Interface\\AddOns\\Sendit_Maps\\Media\\Icon",
        enUS = {
            "Your own route, a better way",
            "Pick New route in the route menu, name it and add bosses with a plus. The way keeps off walls, never cuts corners and starts on the floor you walk on, and 30 bosses sit where groups really fight them. No route is picked for you as you walk in, choose one when you like.",
            "Map (M) in a dungeon, the route menu.",
        },
        deDE = {
            "Deine eigene Route, ein besserer Weg",
            "Wähle Neue Route im Routenmenü, gib ihr einen Namen und füge Bosse mit einem Plus hinzu. Der Weg hält Abstand zu Wänden, schneidet nie Ecken und beginnt auf der Ebene, auf der du läufst, und 30 Bosse stehen dort, wo Gruppen sie wirklich bekämpfen. Beim Betreten wird keine Route mehr für dich gewählt, nimm eine, wann du willst.",
            "Karte (M) im Dungeon, das Routenmenü.",
        },
        frFR = {
            "Votre propre parcours, un meilleur chemin",
            "Choisissez Nouveau parcours dans le menu des parcours, nommez-le et ajoutez des boss avec un plus. Le chemin s'écarte des murs, ne coupe jamais les angles et part de l'étage où vous marchez, et 30 boss sont là où les groupes les combattent vraiment. Plus aucun parcours n'est choisi pour vous en entrant, prenez-en un quand vous voulez.",
            "Carte (M) dans un donjon, le menu des parcours.",
        },
        esES = {
            "Tu propia ruta, un camino mejor",
            "Elige Nueva ruta en el menú de rutas, ponle nombre y añade jefes con un más. El camino se aparta de las paredes, nunca corta esquinas y empieza en el piso por el que andas, y 30 jefes están donde los grupos de verdad luchan contra ellos. Al entrar ya no se elige ninguna ruta por ti, toma una cuando quieras.",
            "Mapa (M) en una mazmorra, el menú de rutas.",
        },
        ruRU = {
            "Свой маршрут, путь получше",
            "Выберите Новый маршрут в меню маршрутов, дайте ему имя и добавьте боссов плюсом. Путь держится подальше от стен, не срезает углы и начинается на том уровне, где вы идёте, а 30 боссов стоят там, где группы на самом деле с ними сражаются. При входе маршрут больше не выбирается за вас, берите любой, когда захотите.",
            "Карта (M) в подземелье, меню маршрутов.",
        },
    },
    {
        version = "1.18.0", icon = "Interface\\AddOns\\Sendit_Maps\\Media\\Icon",
        enUS = {
            "Your run follows your group",
            "Your group took another boss first? The run moves the nearest boss still to do to the top and the way leads there. The whole way shows on every level, the parts on other levels dimmed, and the journal has a list of places to pick from.",
            "Map (M) in a dungeon.",
        },
        deDE = {
            "Dein Lauf folgt deiner Gruppe",
            "Deine Gruppe hat zuerst einen anderen Boss gelegt? Der Lauf holt den nächsten offenen Boss nach oben und der Weg führt dorthin. Der ganze Weg steht auf jeder Ebene, die Stücke auf anderen Ebenen gedimmt, und das Journal hat eine Ortsliste zum Auswählen.",
            "Karte (M) im Dungeon.",
        },
        frFR = {
            "Votre parcours suit votre groupe",
            "Votre groupe a pris un autre boss d'abord ? Le parcours remonte le boss le plus proche encore à faire et le chemin y mène. Tout le chemin s'affiche à chaque niveau, les parties des autres niveaux atténuées, et le journal a une liste de lieux.",
            "Carte (M) dans un donjon.",
        },
        esES = {
            "Tu recorrido sigue a tu grupo",
            "¿Tu grupo fue antes a otro jefe? El recorrido sube el jefe pendiente más cercano y el camino lleva allí. El camino entero se ve en cada nivel, los tramos de otros niveles atenuados, y el diario tiene una lista de lugares.",
            "Mapa (M) en una mazmorra.",
        },
        ruRU = {
            "Забег следует за группой",
            "Группа сначала пошла к другому боссу? Забег поднимает ближайшего оставшегося босса наверх, и путь ведёт туда. Весь путь виден на каждом уровне, участки других уровней приглушены, а в журнале есть список мест.",
            "Карта (M) в подземелье.",
        },
    },
    {
        version = "1.17.0", icon = "Interface\\AddOns\\Sendit_Maps\\Media\\Icon", tour = "maps-1.17.0",
        enUS = {
            "Find any dungeon, boss or item",
            "The list of dungeons and raids has a search now: type a boss, an item or a quest and you see where it is, a click takes you to that boss. Filters keep what fits your level, where Reals still wait today or where your quests are.",
            "Map (M): the list on the left.",
        },
        deDE = {
            "Jeden Dungeon, Boss oder Gegenstand finden",
            "Die Liste der Dungeons und Schlachtzüge hat jetzt eine Suche: Tippe einen Boss, ein Item oder eine Quest und du siehst, wo es steckt, ein Klick bringt dich zu dem Boss. Filter zeigen, was zu deinem Level passt, wo heute noch Reales warten oder wo deine Quests sind.",
            "Karte (M): die Liste links.",
        },
        frFR = {
            "Trouvez n'importe quel donjon, boss ou objet",
            "La liste des donjons et raids a une recherche : tapez un boss, un objet ou une quête et vous voyez où il se trouve, un clic vous mène au boss. Des filtres gardent ce qui va à votre niveau, où des réaux attendent encore aujourd'hui ou où sont vos quêtes.",
            "Carte (M) : la liste à gauche.",
        },
        esES = {
            "Encuentra cualquier mazmorra, jefe u objeto",
            "La lista de mazmorras y bandas tiene búsqueda: escribe un jefe, un objeto o una misión y verás dónde está, un clic te lleva a ese jefe. Los filtros dejan lo de tu nivel, donde hoy aún esperan reales o donde están tus misiones.",
            "Mapa (M): la lista de la izquierda.",
        },
        ruRU = {
            "Любое подземелье, босс или предмет",
            "В списке подземелий и рейдов появился поиск: введите босса, предмет или задание - и увидите, где это, щелчок ведёт к боссу. Фильтры оставят то, что подходит по уровню, где сегодня ещё ждут реалы или где ваши задания.",
            "Карта (M): список слева.",
        },
    },
    {
        version = "1.17.0", icon = "Interface\\AddOns\\Sendit_Maps\\Media\\Icon",
        enUS = {
            "Daily Reals on the map",
            "A coin sits on every boss that still gives you Reals today. Its tooltip and boss card say how many, or when you get them again, and the run panel and journal count what you took.",
            "Map (M) in a dungeon.",
        },
        deDE = {
            "Tägliche Reales auf der Karte",
            "Eine Münze sitzt auf jedem Boss, der dir heute noch Reales gibt. Tooltip und Bosskarte sagen wie viele oder wann wieder, und Run-Panel und Journal zählen, was du geholt hast.",
            "Karte (M) im Dungeon.",
        },
        frFR = {
            "Les réaux du jour sur la carte",
            "Une pièce marque chaque boss qui vous donne encore des réaux aujourd'hui. Son infobulle et sa fiche disent combien, ou quand ils reviennent, et le panneau de sortie et le journal comptent ce que vous avez pris.",
            "Carte (M) dans un donjon.",
        },
        esES = {
            "Reales diarios en el mapa",
            "Una moneda marca cada jefe que hoy aún te da reales. Su descripción y su ficha dicen cuántos o cuándo vuelven, y el panel de la visita y el diario cuentan lo que te llevaste.",
            "Mapa (M) en una mazmorra.",
        },
        ruRU = {
            "Ежедневные реалы на карте",
            "Монета отмечает каждого босса, который сегодня ещё даёт реалы. Подсказка и карточка босса скажут, сколько или когда снова, а панель похода и журнал считают полученное.",
            "Карта (M) в подземелье.",
        },
    },
    {
        version = "1.16.0", icon = "Interface\\AddOns\\Sendit_Maps\\Media\\Icon", tour = "maps-1.16.0",
        enUS = {
            "A journal of your runs",
            "Every dungeon run is kept: when, how long, the gold you made, the bosses down and who was with you. A new group or a reset starts a new entry, and a quick in and out doesn't count. Filter by day, week or state, search for places and players, delete what you don't want. The list of dungeons folds away for more room, and the routes are easier to tell apart.",
            "Map (M): the book at the top.",
        },
        deDE = {
            "Ein Journal deiner Läufe",
            "Jeder Dungeonlauf wird festgehalten: wann, wie lange, wie viel Gold, welche Bosse und wer dabei war. Eine neue Gruppe oder ein Reset beginnt einen neuen Eintrag, kurz rein und raus zählt nicht. Filtern nach Tag, Woche oder Stand, Orte und Spieler suchen, löschen, was du nicht brauchst. Die Dungeonliste lässt sich für mehr Platz einklappen, und die Routen sind leichter auseinanderzuhalten.",
            "Karte (M): das Buch oben.",
        },
        frFR = {
            "Un journal de vos sorties",
            "Chaque sortie en donjon est gardée : quand, combien de temps, l'or gagné, les boss tombés et qui était là. Un nouveau groupe ou une réinitialisation ouvre une nouvelle entrée, un simple aller-retour ne compte pas. Filtrez par jour, semaine ou état, cherchez lieux et joueurs, supprimez ce qui ne sert pas. La liste des donjons se replie pour faire de la place et les itinéraires se distinguent mieux.",
            "Carte (M) : le livre en haut.",
        },
        esES = {
            "Un diario de tus visitas",
            "Cada visita a una mazmorra queda guardada: cuándo, cuánto tiempo, el oro ganado, los jefes caídos y quién iba contigo. Un grupo nuevo o un reinicio abre otra entrada, entrar y salir sin más no cuenta. Filtra por día, semana o estado, busca lugares y jugadores, borra lo que no quieras. La lista de mazmorras se pliega para dejar sitio y las rutas se distinguen mejor.",
            "Mapa (M): el libro de arriba.",
        },
        ruRU = {
            "Журнал ваших походов",
            "Каждый поход в подземелье сохраняется: когда, сколько длился, сколько золота, какие боссы и кто был с вами. Новая группа или сброс начинают новую запись, просто зайти и выйти не считается. Фильтры по дню, неделе и состоянию, поиск мест и игроков, удаление ненужного. Список подземелий сворачивается, а маршруты легче различать.",
            "Карта (M): книга вверху.",
        },
    },
    {
        version = "1.16.0", icon = "Interface\\AddOns\\Sendit_Maps\\Media\\Icon",
        pictures = { { "Interface\\AddOns\\Sendit_Maps\\Media\\Atlas\\barrowdeeps", coords = { 0, 1, 0, 0.667 }, map = 3052 }, { "Interface\\AddOns\\Sendit_Maps\\Media\\Atlas\\hyjalsummit", coords = { 0, 1, 0, 0.667 }, map = 2981 } },
        enUS = {
            "The Barrow Deeps and Hyjal Summit",
            "Both new raids are on the map: Santiago Reyes' hand-drawn maps, and inside you see yourself on them with the way to the next boss. The bosses we could place are there, the others appear once you've killed them. Dungeon entrances that were missing in caves and on the world map show up after you've walked in once, and Dire Maul's ruins get a map of their own with all three wing entrances.",
            "Map (M) in the raid.",
        },
        deDE = {
            "Die Tiefengrabhügel und der Hyjalgipfel",
            "Beide neuen Raids sind auf der Karte: mit den handgezeichneten Karten von Santiago Reyes, und drinnen siehst du dich darauf samt Weg zum nächsten Boss. Die Bosse, die wir verorten konnten, stehen schon drauf, die anderen erscheinen, sobald du sie besiegt hast. Dungeon-Eingänge, die in Höhlen und auf der Weltkarte fehlten, tauchen auf, nachdem du einmal hineingegangen bist, und die Ruinen von Düsterbruch haben eine eigene Karte mit allen drei Flügel-Eingängen.",
            "Karte (M) im Raid.",
        },
        frFR = {
            "Les profondeurs des Saisons et le Sommet d'Hyjal",
            "Les deux nouveaux raids sont sur la carte : les cartes dessinées à la main par Santiago Reyes, et à l'intérieur vous vous y voyez avec le chemin vers le prochain boss. Les boss que nous avons pu placer y sont, les autres apparaissent une fois vaincus. Les entrées de donjon qui manquaient dans les grottes et sur la carte du monde apparaissent après votre premier passage, et les ruines de Hache-tripes ont leur propre carte avec les trois entrées des ailes.",
            "Carte (M) dans le raid.",
        },
        esES = {
            "Las Cavernas del Túmulo y la Cima Hyjal",
            "Las dos bandas nuevas están en el mapa: los mapas dibujados a mano por Santiago Reyes, y dentro te ves en ellos con el camino al siguiente jefe. Los jefes que pudimos situar ya están, los demás aparecen cuando los derrotas. Las entradas de mazmorra que faltaban en cuevas y en el mapa del mundo aparecen tras entrar una vez, y las ruinas de La Masacre tienen su propio mapa con las tres entradas de las alas.",
            "Mapa (M) en la banda.",
        },
        ruRU = {
            "Обитель и Вершина Хиджала",
            "Оба новых рейда на карте: нарисованные от руки карты Сантьяго Рейеса, а внутри вы видите себя на них и путь к следующему боссу. Боссы, которых мы смогли разместить, уже отмечены, остальные появятся после победы над ними. Входы в подземелья, которых не было в пещерах и на карте мира, появляются после первого входа, а у руин Забытого Города своя карта со всеми тремя входами в крылья.",
            "Карта (M) в рейде.",
        },
    },
    {
        version = "1.15.0", icon = "Interface\\AddOns\\Sendit_Maps\\Media\\Icon",
        enUS = {
            "Boss numbers and quest goals",
            "Boss numbers now follow the order most groups run a wing. The map remembers where your quest goals were once you've found them. Zul'Farrak's quests from Tanaris count for the dungeon now, and Morphaz and Hazzas in the Sunken Temple are in the right place.",
            "Map (M) in a dungeon.",
        },
        deDE = {
            "Boss-Nummern und Questziele",
            "Die Boss-Nummern folgen jetzt der Reihenfolge, in der die meisten Gruppen einen Flügel laufen. Die Karte merkt sich, wo deine Questziele waren, sobald du sie gefunden hast. Die Quests von Zul'Farrak aus Tanaris zählen jetzt zum Dungeon, und Morphaz und Hazzas im Versunkenen Tempel stehen an der richtigen Stelle.",
            "Karte (M) im Dungeon.",
        },
        frFR = {
            "Numéros des boss et objectifs de quête",
            "Les numéros des boss suivent l'ordre dans lequel la plupart des groupes font une aile. La carte retient où étaient vos objectifs de quête une fois trouvés. Les quêtes de Zul'Farrak données en Tanaris comptent pour le donjon, et Morphaz et Hazzas sont au bon endroit dans le Temple englouti.",
            "Carte (M) dans un donjon.",
        },
        esES = {
            "Números de jefe y objetivos de misión",
            "Los números de los jefes siguen el orden en que la mayoría de grupos hace un ala. El mapa recuerda dónde estaban tus objetivos de misión cuando los encuentras. Las misiones de Zul'Farrak de Tanaris cuentan para la mazmorra, y Morphaz y Hazzas están en su sitio en el Templo Sumergido.",
            "Mapa (M) en una mazmorra.",
        },
        ruRU = {
            "Номера боссов и цели заданий",
            "Номера боссов идут в том порядке, в котором большинство групп проходит крыло. Карта запоминает, где были цели ваших заданий, когда вы их нашли. Задания Зул'Фаррака из Танариса теперь считаются заданиями подземелья, а Морфаз и Хаззас в Затонувшем храме стоят на своих местах.",
            "Карта (M) в подземелье.",
        },
    },
    {
        version = "1.14.0", icon = "Interface\\AddOns\\Sendit_Maps\\Media\\Icon",
        enUS = {
            "Boss cards, search, your own map icons",
            "Click a boss and its card opens: the model, level and type, how it shows up, its abilities with the game's own text and its loot with the upgrade for you. 356 bosses know their abilities, Forever's own ones too. Search the run panel for an item, a boss or a quest - the map jumps to the level where it is. And choose which icons the map shows: bosses, quests by state, ways, entrances, doors.",
            "Map (M): click a boss, the search field in the run panel, the cog for the icons.",
        },
        deDE = {
            "Bosskarten, Suche, deine eigenen Kartensymbole",
            "Klick auf einen Boss und seine Karte öffnet sich: Modell, Stufe und Art, wie er erscheint, seine Fähigkeiten mit dem Text des Spiels und seine Beute mit deinem Upgrade. 356 Bosse kennen ihre Fähigkeiten, auch die eigenen von Forever. Durchsuche das Run-Panel nach Item, Boss oder Quest - die Karte springt auf die Ebene, wo es ist. Und wähle, welche Symbole die Karte zeigt: Bosse, Quests nach Stand, Wege, Eingänge, Türen.",
            "Karte (M): Boss anklicken, das Suchfeld im Run-Panel, das Zahnrad für die Symbole.",
        },
        frFR = {
            "Fiches de boss, recherche, vos icônes de carte",
            "Cliquez sur un boss et sa fiche s'ouvre : le modèle, le niveau et le type, comment il apparaît, ses techniques avec le texte du jeu et son butin avec votre amélioration. 356 boss connaissent leurs techniques, ceux de Forever aussi. Cherchez un objet, un boss ou une quête dans le panneau - la carte passe au niveau où il se trouve. Et choisissez les icônes de la carte : boss, quêtes selon leur état, chemins, entrées, portes.",
            "Carte (M) : cliquez sur un boss, le champ de recherche du panneau, la roue dentée pour les icônes.",
        },
        esES = {
            "Fichas de jefe, búsqueda, tus iconos del mapa",
            "Pulsa un jefe y se abre su ficha: el modelo, nivel y tipo, cómo aparece, sus habilidades con el texto del juego y su botín con tu mejora. 356 jefes conocen sus habilidades, también los propios de Forever. Busca un objeto, un jefe o una misión en el panel - el mapa salta al nivel donde está. Y elige qué iconos muestra el mapa: jefes, misiones según su estado, caminos, entradas, puertas.",
            "Mapa (M): pulsa un jefe, el campo de búsqueda del panel, el engranaje para los iconos.",
        },
        ruRU = {
            "Карточки боссов, поиск, свои значки на карте",
            "Нажмите на босса - откроется его карточка: модель, уровень и тип, как он появляется, его способности с описанием из игры и добыча с вашим улучшением. 356 боссов знают свои способности, включая собственных боссов Forever. Ищите на панели предмет, босса или задание - карта переключится на нужный уровень. И выберите, какие значки показывать: боссы, задания по состоянию, пути, входы, двери.",
            "Карта (M): нажмите на босса, поле поиска на панели, шестерёнка для значков.",
        },
    },
    {
        version = "1.13.0", icon = "Interface\\AddOns\\Sendit_Maps\\Media\\Icon",
        enUS = {
            "Boss bar, quest goals, boss secrets",
            "Under the compact map: your next boss with the distance - click and the way is drawn, open the bar to pick any boss. Click the spyglass on a quest and the map shows which mobs drop your item and how often. A key or a star marks bosses that need a quest, an event or luck - the tooltip tells you how. Every visit starts without a route.",
            "Compact map: the bar under it. Map (M): the quests in the run panel.",
        },
        deDE = {
            "Boss-Leiste, Questziele, Boss-Geheimnisse",
            "Unter der Kompaktkarte: dein nächster Boss mit der Entfernung - Klick und der Weg wird gezeichnet, Leiste aufklappen und jeden Boss wählen. Klick aufs Fernglas einer Quest und die Karte zeigt, welche Mobs deinen Gegenstand droppen und wie oft. Ein Schlüssel oder Stern markiert Bosse, die eine Quest, ein Ereignis oder Glück brauchen - der Tooltip sagt wie. Jeder Besuch startet ohne Route.",
            "Kompaktkarte: die Leiste darunter. Karte (M): die Quests im Run-Panel.",
        },
        frFR = {
            "Barre des boss, objectifs de quête, secrets des boss",
            "Sous la carte compacte : votre prochain boss avec la distance - un clic et le chemin est tracé, ouvrez la barre pour choisir un boss. Cliquez sur la longue-vue d'une quête et la carte montre quels monstres lâchent votre objet et à quelle fréquence. Une clé ou une étoile marque les boss qui demandent une quête, un événement ou de la chance - l'infobulle dit comment. Chaque visite commence sans parcours.",
            "Carte compacte : la barre dessous. Carte (M) : les quêtes du panneau.",
        },
        esES = {
            "Barra de jefes, objetivos de misión, secretos de jefes",
            "Bajo el mapa compacto: tu siguiente jefe con la distancia - un clic y se dibuja el camino, abre la barra para elegir cualquier jefe. Pulsa el catalejo de una misión y el mapa muestra qué enemigos sueltan tu objeto y con qué frecuencia. Una llave o una estrella marca a los jefes que necesitan una misión, un evento o suerte - la descripción dice cómo. Cada visita empieza sin ruta.",
            "Mapa compacto: la barra debajo. Mapa (M): las misiones del panel.",
        },
        ruRU = {
            "Панель боссов, цели заданий, секреты боссов",
            "Под компактной картой: ваш следующий босс и расстояние до него - клик, и путь проложен; раскройте панель, чтобы выбрать любого босса. Нажмите на подзорную трубу задания, и карта покажет, кто роняет ваш предмет и как часто. Ключ или звезда отмечают боссов, которым нужно задание, событие или удача - подсказка скажет как. Каждый визит начинается без маршрута.",
            "Компактная карта: панель под ней. Карта (M): задания на панели.",
        },
    },
    {
        version = "1.12.0", icon = "Interface\\AddOns\\Sendit_Maps\\Media\\Icon",
        enUS = {
            "The Sendit Route and routes of your own",
            "Each dungeon wing of level 50 and up and every new Forever dungeon has a Sendit Route: the order groups run it in, what it needs in your bags (green: there, red: missing) and on the boss cards what to know there - an event to start, a door to open, who dies first. Moved the cards or skipped a boss? Save it as a route under your own name and pick it next time. The arrow turns with your camera without delay and holds its place better, ways take the stairs instead of long drops, and stacked floors draw in the right order.",
            "Open the map (M) in a dungeon, pick the Sendit Route at the bottom right, move a card and click Save as route.",
        },
        deDE = {
            "Die Sendit Route und eigene Routen",
            "Jeder Dungeonflügel ab Stufe 50 und jeder neue Forever-Dungeon hat eine Sendit Route: die Reihenfolge, in der Gruppen ihn laufen, was du dafür in den Taschen brauchst (grün: da, rot: fehlt) und auf den Bosskarten, was man dort wissen muss - ein Event starten, eine Tür öffnen, wer zuerst fällt. Karten verschoben oder einen Boss übersprungen? Speichere es als Route unter eigenem Namen und wähle sie beim nächsten Mal. Der Pfeil dreht sich ohne Verzögerung mit der Kamera und hält seinen Platz besser, Wege nehmen die Treppe statt tiefer Sprünge, und übereinanderliegende Etagen werden richtig gezeichnet.",
            "Karte (M) im Dungeon öffnen, unten rechts die Sendit Route wählen, eine Karte verschieben und Als Route speichern klicken.",
        },
        frFR = {
            "Le parcours Sendit et vos propres parcours",
            "Chaque aile de donjon de niveau 50 et plus et chaque nouveau donjon Forever a un parcours Sendit : l'ordre dans lequel les groupes le parcourent, ce qu'il faut dans vos sacs (vert : présent, rouge : manquant) et sur les cartes de boss ce qu'il faut savoir - un événement à lancer, une porte à ouvrir, qui tombe en premier. Cartes déplacées ou boss sauté ? Enregistrez-le comme parcours sous votre propre nom et choisissez-le la prochaine fois. La flèche tourne avec la caméra sans retard et tient mieux sa place, les chemins prennent l'escalier plutôt que de longues chutes, et les étages superposés s'affichent dans le bon ordre.",
            "Ouvrez la carte (M) dans un donjon, choisissez le parcours Sendit en bas à droite, déplacez une carte et cliquez sur Enregistrer comme parcours.",
        },
        esES = {
            "La ruta Sendit y rutas propias",
            "Cada ala de mazmorra de nivel 50 o más y cada nueva mazmorra de Forever tiene una ruta Sendit: el orden en que la recorren los grupos, lo que necesitas en las bolsas (verde: lo tienes, rojo: falta) y en las cartas de jefe lo que hay que saber allí: un evento que iniciar, una puerta que abrir, quién cae primero. ¿Moviste las cartas o saltaste un jefe? Guárdalo como ruta con tu propio nombre y elígela la próxima vez. La flecha gira con la cámara sin retraso y mantiene mejor su sitio, los caminos toman la escalera en vez de grandes caídas y los pisos superpuestos se dibujan en el orden correcto.",
            "Abre el mapa (M) en una mazmorra, elige la ruta Sendit abajo a la derecha, mueve una carta y pulsa Guardar como ruta.",
        },
        ruRU = {
            "Маршрут Sendit и собственные маршруты",
            "У каждого крыла подземелий от 50-го уровня и у каждого нового подземелья Forever есть маршрут Sendit: порядок, в котором его проходят группы, что нужно в сумках (зелёный: есть, красный: нет) и на карточках боссов то, что нужно знать там - запустить событие, открыть дверь, кто падает первым. Переставили карточки или пропустили босса? Сохраните это как маршрут под своим именем и выберите его в следующий раз. Стрелка поворачивается вместе с камерой без задержки и лучше держит место, пути идут по лестницам вместо долгих прыжков вниз, а этажи друг над другом рисуются в правильном порядке.",
            "Откройте карту (M) в подземелье, выберите маршрут Sendit справа внизу, переставьте карточку и нажмите «Сохранить как маршрут».",
        },
    },
    {
        version = "1.11.0", icon = "Interface\\AddOns\\Sendit_Maps\\Media\\Icon",
        enUS = {
            "Your run as boss cards",
            "The run panel lists the run you picked as boss cards: the next boss on top with the yards left, drag any card to the place you want, click to take a boss next, right-click to skip. A trail leads from you to the next living boss and moves on with each kill. Ways now run on the dungeons' real floors including ramps, bridges and stairs (Blackmaw Hold: every reachable boss), each floor of a drawn map shows its own stretch, closed doors show what opens them, the dungeon's quests sit on its map, and dungeon entrances appear on the zone maps. The arrow keeps to the walkable ground and follows you better.",
            "Open the map (M) in a dungeon, pick a run at the bottom right and drag its cards.",
        },
        deDE = {
            "Dein Run als Bosskarten",
            "Das Run-Panel zeigt den gewählten Run als Bosskarten: der nächste Boss oben mit den Metern bis dorthin, jede Karte lässt sich an die gewünschte Stelle ziehen, ein Klick nimmt einen Boss als nächsten, Rechtsklick überspringt ihn. Eine Spur führt von dir zum nächsten lebenden Boss und rückt mit jedem Kill weiter. Wege laufen jetzt auf den echten Böden der Dungeons samt Rampen, Brücken und Treppen (Schwarzschlundfeste: jeder erreichbare Boss), jede Etage einer gezeichneten Karte zeigt ihr eigenes Wegstück, verschlossene Türen zeigen, was sie öffnet, die Quests des Dungeons stehen auf seiner Karte, und Dungeoneingänge erscheinen auf den Zonenkarten. Der Pfeil bleibt auf begehbarem Boden und folgt dir besser.",
            "Karte (M) im Dungeon öffnen, unten rechts einen Run wählen und seine Karten ziehen.",
        },
        frFR = {
            "Votre parcours en cartes de boss",
            "Le panneau du parcours montre le parcours choisi en cartes de boss : le prochain boss en haut avec les mètres restants, glissez une carte à la place voulue, un clic prend un boss en suivant, un clic droit le saute. Une trace mène de vous au prochain boss vivant et avance à chaque victoire. Les chemins suivent désormais les vrais sols des donjons, rampes, ponts et escaliers compris (Bastion Faucenegra : chaque boss accessible), chaque étage d'une carte dessinée montre son propre tronçon, les portes fermées indiquent ce qui les ouvre, les quêtes du donjon sont sur sa carte et les entrées de donjon apparaissent sur les cartes de zone. La flèche reste sur le sol praticable et vous suit mieux.",
            "Ouvrez la carte (M) dans un donjon, choisissez un parcours en bas à droite et glissez ses cartes.",
        },
        esES = {
            "Tu recorrido como cartas de jefes",
            "El panel del recorrido muestra el recorrido elegido como cartas de jefes: el siguiente jefe arriba con los metros que faltan, arrastra cualquier carta al lugar que quieras, un clic toma un jefe como siguiente, clic derecho lo salta. Un rastro te lleva al siguiente jefe vivo y avanza con cada muerte. Los caminos van ahora por los suelos reales de las mazmorras, con rampas, puentes y escaleras (Bastión Faucenegra: cada jefe alcanzable), cada piso de un mapa dibujado muestra su propio tramo, las puertas cerradas indican qué las abre, las misiones de la mazmorra están en su mapa y las entradas de mazmorras aparecen en los mapas de zona. La flecha se queda en suelo transitable y te sigue mejor.",
            "Abre el mapa (M) en una mazmorra, elige un recorrido abajo a la derecha y arrastra sus cartas.",
        },
        ruRU = {
            "Ваш забег в виде карточек боссов",
            "Панель забега показывает выбранный забег карточками боссов: следующий босс сверху с оставшимися метрами, любую карточку можно перетащить на нужное место, щелчок делает босса следующим, правый щелчок пропускает его. След ведёт от вас к следующему живому боссу и сдвигается с каждым убийством. Пути теперь идут по настоящему полу подземелий, включая пандусы, мосты и лестницы (Крепость Черночревов: каждый достижимый босс), каждый этаж нарисованной карты показывает свой участок, закрытые двери показывают, что их открывает, задания подземелья отмечены на его карте, а входы в подземелья — на картах зон. Стрелка держится проходимого пола и лучше следует за вами.",
            "Откройте карту (M) в подземелье, выберите забег справа внизу и перетащите его карточки.",
        },
    },
    {
        version = "1.10.1", icon = "Interface\\AddOns\\Sendit_Maps\\Media\\Icon",
        enUS = {
            "A steadier arrow and tidier dungeon maps",
            "Your position in dungeons is about a third more accurate, follows you without lag and no longer jumps back and forth. Drawn dungeon maps show each floor's own bosses only (Blackrock Spire, Blackrock Depths and more), Blackrock Spire's lower and upper wing are numbered apart, rares are smaller, and ways reach bosses across gaps (Wailing Caverns).",
            "Open the map (M) in Lower Blackrock Spire and step through its floors.",
        },
        deDE = {
            "Ein ruhigerer Pfeil und aufgeräumte Dungeonkarten",
            "Deine Position in Dungeons ist rund ein Drittel genauer, folgt dir ohne Verzögerung und springt nicht mehr hin und her. Gezeichnete Dungeonkarten zeigen auf jeder Etage nur deren Bosse (Schwarzfelsspitze, Schwarzfelstiefen und mehr), Untere und Obere Schwarzfelsspitze werden getrennt nummeriert, seltene Gegner sind kleiner, und Wege erreichen Bosse auch über Lücken hinweg (Höhlen des Wehklagens).",
            "Karte (M) in der Unteren Schwarzfelsspitze öffnen und durch die Etagen klicken.",
        },
        frFR = {
            "Une flèche plus stable et des cartes de donjon rangées",
            "Votre position en donjon est environ un tiers plus précise, vous suit sans retard et ne saute plus d'avant en arrière. Les cartes dessinées des donjons ne montrent à chaque étage que ses propres boss (pic de Rochenoire, profondeurs de Rochenoire et plus), les ailes inférieure et supérieure du pic de Rochenoire sont numérotées à part, les rares sont plus petits, et les chemins atteignent les boss au-delà des vides (cavernes des Lamentations).",
            "Ouvrez la carte (M) dans le pic de Rochenoire inférieur et parcourez ses étages.",
        },
        esES = {
            "Una flecha más estable y mapas de mazmorra ordenados",
            "Tu posición en mazmorras es cerca de un tercio más precisa, te sigue sin retraso y ya no salta de un lado a otro. Los mapas dibujados muestran en cada piso solo sus propios jefes (Cumbre de Roca Negra, Profundidades de Roca Negra y más), las alas inferior y superior de la Cumbre de Roca Negra se numeran por separado, los raros son más pequeños y los caminos alcanzan jefes al otro lado de huecos (Cuevas de los Lamentos).",
            "Abre el mapa (M) en la Cumbre de Roca Negra inferior y recorre sus pisos.",
        },
        ruRU = {
            "Стрелка спокойнее, карты подземелий аккуратнее",
            "Ваше положение в подземельях примерно на треть точнее, следует за вами без задержки и больше не прыгает туда-сюда. Нарисованные карты показывают на каждом этаже только его боссов (Пик Черной горы, Глубины Черной горы и другие), нижняя и верхняя часть Пика Черной горы нумеруются отдельно, редкие противники меньше, а пути доходят до боссов и через провалы (Пещеры Стенаний).",
            "Откройте карту (M) в Нижней части Пика Черной горы и пролистайте этажи.",
        },
    },
    {
        version = "1.10.0", icon = "Interface\\AddOns\\Sendit_Maps\\Media\\Icon",
        enUS = {
            "The cursor is back - and it knows where you are",
            "The current game client no longer tells addons where you are inside an instance - Maps finds you anyway, with its own new method. The arrow follows the mouse and the turn keys, keeps still while you stand and stays off walls. Boss numbers follow the way from the entrance, and caves drawn from the minimap show their exits.",
            "Open the map (M) or the compact map inside a dungeon - the arrow shows after a second or two.",
        },
        deDE = {
            "Der Cursor ist zurück - und weiß, wo du bist",
            "Der aktuelle Spielclient verrät Addons in Instanzen nicht mehr, wo du bist - Maps findet dich trotzdem, mit einer eigenen neuen Methode. Der Pfeil folgt Maus und Drehtasten, bleibt im Stand ruhig und läuft nicht durch Wände. Die Boss-Nummern folgen dem Weg vom Eingang, und Höhlen aus der Minikarte zeigen ihre Ausgänge.",
            "Karte (M) oder Kompaktkarte im Dungeon öffnen - der Pfeil erscheint nach ein, zwei Sekunden.",
        },
        frFR = {
            "Le curseur est de retour - et il sait où vous êtes",
            "Le client actuel ne dit plus aux addons où vous êtes dans une instance - Maps vous trouve quand même, avec sa propre nouvelle méthode. La flèche suit la souris et les touches de rotation, reste immobile quand vous l'êtes et ne traverse pas les murs. Les numéros des boss suivent le chemin depuis l'entrée, et les grottes tirées de la minicarte montrent leurs sorties.",
            "Ouvrez la carte (M) ou la carte compacte dans un donjon - la flèche apparaît après une ou deux secondes.",
        },
        esES = {
            "El cursor ha vuelto - y sabe dónde estás",
            "El cliente actual ya no dice a los addons dónde estás dentro de una instancia - Maps te encuentra igualmente, con su propio método nuevo. La flecha sigue al ratón y a las teclas de giro, se queda quieta cuando paras y no atraviesa paredes. Los números de los jefes siguen el camino desde la entrada, y las cuevas tomadas del minimapa muestran sus salidas.",
            "Abre el mapa (M) o el mapa compacto en una mazmorra - la flecha aparece tras uno o dos segundos.",
        },
        ruRU = {
            "Курсор вернулся - и знает, где вы",
            "Текущий клиент больше не сообщает аддонам, где вы находитесь в подземелье - Maps все равно находит вас собственным новым способом. Стрелка следует за мышью и клавишами поворота, стоит на месте, когда стоите вы, и не проходит сквозь стены. Номера боссов идут по пути от входа, а пещеры с мини-карты показывают свои выходы.",
            "Откройте карту (M) или мини-карту в подземелье - стрелка появится через секунду-другую.",
        },
    },
    {
        version = "1.9.0", icon = "Interface\\AddOns\\Sendit_Maps\\Media\\Icon",
        enUS = {
            "Dungeon entrances and where to go in caves",
            "Caves show the dungeon entrances inside them (Blackrock Mountain, Scarlet Monastery, Uldaman, Maraudon and more): a click shows the way, a right click opens the dungeon's map. The flag beside the compact map and a list beside the window show every dungeon, exit and quest of the cave.",
            "Compact map in a cave - the flag; the cog switches quests and entrances.",
        },
        deDE = {
            "Dungeon-Eingänge und Ziele in Höhlen",
            "Höhlen zeigen ihre Dungeon-Eingänge (Blackrock Mountain, Scharlachrotes Kloster, Uldaman, Maraudon und mehr): ein Klick zeigt den Weg, ein Rechtsklick öffnet die Karte des Dungeons. Das Fähnchen an der Kompaktkarte und eine Liste neben dem Fenster zeigen alle Dungeons, Ausgänge und Quests der Höhle.",
            "Kompaktkarte in einer Höhle - das Fähnchen; das Zahnrad schaltet Quests und Eingänge.",
        },
        frFR = {
            "Entrées de donjon et destinations dans les grottes",
            "Les grottes montrent leurs entrées de donjon (mont Blackrock, monastère Écarlate, Uldaman, Maraudon et d'autres) : un clic montre le chemin, un clic droit ouvre la carte du donjon. Le drapeau près de la carte compacte et une liste à côté de la fenêtre montrent chaque donjon, sortie et quête de la grotte.",
            "Carte compacte dans une grotte - le drapeau ; l'engrenage active quêtes et entrées.",
        },
        esES = {
            "Entradas de mazmorra y destinos en cuevas",
            "Las cuevas muestran sus entradas de mazmorra (montaña Roca Negra, Monasterio Escarlata, Uldaman, Maraudon y más): un clic muestra el camino, un clic derecho abre el mapa de la mazmorra. La bandera junto al mapa compacto y una lista junto a la ventana muestran cada mazmorra, salida y misión de la cueva.",
            "Mapa compacto en una cueva - la bandera; el engranaje activa misiones y entradas.",
        },
        ruRU = {
            "Входы в подземелья и цели в пещерах",
            "Пещеры показывают входы в подземелья внутри них (Черная гора, Монастырь Алого ордена, Ульдаман, Мародон и другие): щелчок показывает путь, правый щелчок открывает карту подземелья. Флажок у мини-карты и список рядом с окном показывают все подземелья, выходы и задания пещеры.",
            "Мини-карта в пещере - флажок; шестерёнка включает задания и входы.",
        },
    },
    {
        version = "1.9.0", icon = "Interface\\AddOns\\Sendit_Maps\\Media\\Icon",
        enUS = {
            "Your floor, always",
            "In caves the map follows the floor you walk on - down the stairs and back up, also where floors lie above each other - and the way starts there. Browse another level and walk on: after three seconds the map is back on yours. Blackrock Mountain now has rooms, floors and ways.",
            "Map window and compact map, dungeons and caves.",
        },
        deDE = {
            "Immer dein Stockwerk",
            "In Höhlen folgt die Karte dem Stockwerk, auf dem du läufst - die Treppe hinunter und wieder hinauf, auch wo Stockwerke übereinander liegen - und die Route beginnt dort. Blätterst du auf eine andere Ebene und läufst weiter, ist die Karte nach drei Sekunden wieder auf deiner. Blackrock Mountain hat jetzt Räume, Stockwerke und Wege.",
            "Kartenfenster und Kompaktkarte, Dungeons und Höhlen.",
        },
        frFR = {
            "Toujours votre étage",
            "Dans les grottes, la carte suit l'étage où vous marchez - en descendant et en remontant, même là où les étages se superposent - et le chemin part de là. Parcourez un autre niveau puis marchez : après trois secondes la carte revient au vôtre. Le mont Blackrock a maintenant salles, étages et chemins.",
            "Fenêtre de carte et carte compacte, donjons et grottes.",
        },
        esES = {
            "Siempre tu planta",
            "En las cuevas el mapa sigue la planta por la que caminas - escaleras abajo y arriba, también donde las plantas se superponen - y el camino empieza ahí. Mira otro nivel y sigue andando: a los tres segundos el mapa vuelve al tuyo. La montaña Roca Negra ya tiene salas, plantas y caminos.",
            "Ventana del mapa y mapa compacto, mazmorras y cuevas.",
        },
        ruRU = {
            "Всегда ваш этаж",
            "В пещерах карта следует за этажом, по которому вы идёте - вниз по лестнице и обратно, даже там, где этажи лежат друг над другом, - и путь начинается оттуда. Посмотрите другой уровень и идите дальше: через три секунды карта вернётся к вашему. У Черной горы теперь есть залы, этажи и пути.",
            "Окно карты и мини-карта, подземелья и пещеры.",
        },
    },
    {
        version = "1.8.0", icon = "Interface\\AddOns\\Sendit_Maps\\Media\\Icon",
        enUS = {
            "Maps for caves and mines",
            "Over 250 caves and mines get a map that finds your floor by where you stand. Your quests show inside, a shift-click shows the way to any spot, and Exit leads you to the nearest way out (click it again to stop).",
            "Map window (M inside a cave) - Caves.",
        },
        deDE = {
            "Karten für Höhlen und Minen",
            "Über 250 Höhlen und Minen haben eine Karte, die dein Stockwerk daran erkennt, wo du stehst. Deine Quests sind drin zu sehen, Shift-Klick zeigt den Weg zu jedem Punkt, und Ausgang führt dich zum nächsten Ausweg (nochmal klicken beendet ihn).",
            "Kartenfenster (M in einer Höhle) - Höhlen.",
        },
        frFR = {
            "Des cartes pour les grottes et les mines",
            "Plus de 250 grottes et mines ont une carte qui trouve votre étage selon l'endroit où vous êtes. Vos quêtes y apparaissent, un Maj-clic montre le chemin vers n'importe quel point, et Sortie vous mène à la sortie la plus proche (cliquez à nouveau pour arrêter).",
            "Fenêtre de carte (M dans une grotte) - Grottes.",
        },
        esES = {
            "Mapas para cuevas y minas",
            "Más de 250 cuevas y minas tienen un mapa que reconoce tu planta según dónde estás. Tus misiones aparecen dentro, Mayús-clic muestra el camino a cualquier punto y Salida te lleva a la salida más cercana (vuelve a pulsar para quitarlo).",
            "Ventana del mapa (M dentro de una cueva) - Cuevas.",
        },
        ruRU = {
            "Карты пещер и шахт",
            "Более 250 пещер и шахт получили карту, которая определяет ваш этаж по месту, где вы стоите. Ваши задания видны внутри, Shift-клик показывает путь к любой точке, а «Выход» ведёт к ближайшему выходу (повторный клик убирает путь).",
            "Окно карты (M в пещере) - Пещеры.",
        },
    },
    {
        version = "1.8.0", icon = "Interface\\AddOns\\Sendit_Maps\\Media\\Icon",
        enUS = {
            "A new compact map",
            "Framed and solid, drag the map to look around and a button brings you back. Buttons beside its bottom left corner move it and lead out of a cave; floor tiles switch a cave's floor. The loot list shows the bosses of the level you look at, the boss you head for in gold.",
            "Map window - Compact map.",
        },
        deDE = {
            "Eine neue Kompaktkarte",
            "Mit Rahmen und undurchsichtig: Zieh die Karte, um dich umzusehen, ein Knopf holt dich zurück. Knöpfe unten links daneben verschieben sie und führen aus Höhlen hinaus, Stockwerk-Kacheln wechseln das Stockwerk. Die Beute-Liste zeigt die Bosse der Ebene, die du ansiehst, dein Ziel-Boss in Gold.",
            "Kartenfenster - Kompaktkarte.",
        },
        frFR = {
            "Une nouvelle carte compacte",
            "Encadrée et opaque : glissez la carte pour regarder autour, un bouton vous ramène. Les boutons en bas à gauche la déplacent et mènent hors d'une grotte ; des tuiles changent d'étage. La liste du butin montre les boss du niveau affiché, celui que vous visez en or.",
            "Fenêtre de carte - Carte compacte.",
        },
        esES = {
            "Un nuevo mapa compacto",
            "Con marco y opaco: arrastra el mapa para mirar alrededor y un botón te devuelve. Los botones abajo a la izquierda lo mueven y te sacan de una cueva; unas casillas cambian de planta. La lista de botín muestra los jefes del nivel que miras, tu objetivo en dorado.",
            "Ventana del mapa - Mapa compacto.",
        },
        ruRU = {
            "Новая мини-карта",
            "С рамкой и непрозрачная: перетаскивайте карту, чтобы осмотреться, кнопка возвращает к вам. Кнопки слева внизу двигают её и выводят из пещеры, плитки переключают этаж. Список добычи показывает боссов видимого уровня, вашу цель - золотом.",
            "Окно карты - Мини-карта.",
        },
    },
    {
        version = "1.6.0", icon = "Interface\\AddOns\\Sendit_Maps\\Media\\Icon",
        enUS = {
            "The compact map takes the minimap's corner",
            "The dungeon map no longer lies over your minimap. The compact map now starts in the top right corner, in front of the minimap - move and size it as you like.",
            "Map window (M inside a dungeon) - Compact map.",
        },
        deDE = {
            "Die Kompaktkarte nimmt die Ecke der Minimap",
            "Die Dungeon-Karte liegt nicht mehr über deiner Minimap. Die Kompaktkarte startet jetzt oben rechts, vor der Minimap - verschieb sie und zieh sie auf die Größe, die du willst.",
            "Kartenfenster (M im Dungeon) - Kompaktkarte.",
        },
        frFR = {
            "La carte compacte prend le coin de la minicarte",
            "La carte du donjon ne recouvre plus votre minicarte. La carte compacte démarre maintenant en haut à droite, devant la minicarte - déplacez-la et redimensionnez-la à votre guise.",
            "Fenêtre de carte (M dans un donjon) - Carte compacte.",
        },
        esES = {
            "El mapa compacto ocupa la esquina del minimapa",
            "El mapa de la mazmorra ya no cubre tu minimapa. El mapa compacto empieza ahora arriba a la derecha, delante del minimapa: muévelo y ajusta su tamaño como quieras.",
            "Ventana del mapa (M dentro de una mazmorra) - Mapa compacto.",
        },
        ruRU = {
            "Мини-карта Sendit занимает угол миникарты",
            "Карта подземелья больше не закрывает миникарту. Мини-карта Sendit теперь появляется в правом верхнем углу, поверх миникарты - перемещайте её и меняйте размер как угодно.",
            "Окно карты (M в подземелье) - Мини-карта.",
        },
    },
    {
        version = "1.5.0", icon = "Interface\\AddOns\\Sendit_Maps\\Media\\Icon",
        enUS = {
            "Maps of the new Forever dungeons",
            "The dungeons Blizzard drew no map of now have hand-drawn maps by Santiago Reyes - you, the bosses and the way on the right floor.",
            "Inside one of the new dungeons, pick the Blizzard style at the top of the map.",
        },
        deDE = {
            "Karten der neuen Forever-Dungeons",
            "Die Dungeons, für die Blizzard keine Karte gezeichnet hat, haben jetzt handgezeichnete Karten von Santiago Reyes - du, die Bosse und der Weg auf der richtigen Ebene.",
            "Wähle in einem der neuen Dungeons oben auf der Karte den Stil Blizzard.",
        },
        frFR = {
            "Cartes des nouveaux donjons de Forever",
            "Les donjons sans carte Blizzard ont maintenant des cartes dessinées à la main par Santiago Reyes - vous, les boss et le chemin au bon étage.",
            "Dans un des nouveaux donjons, choisissez le style Blizzard en haut de la carte.",
        },
        esES = {
            "Mapas de las nuevas mazmorras de Forever",
            "Las mazmorras sin mapa de Blizzard tienen ahora mapas dibujados a mano por Santiago Reyes - tú, los jefes y el camino en la planta correcta.",
            "En una de las nuevas mazmorras, elige el estilo Blizzard arriba del mapa.",
        },
        ruRU = {
            "Карты новых подземелий Forever",
            "У подземелий без карты Blizzard теперь есть нарисованные вручную карты Santiago Reyes - вы, боссы и путь на нужном этаже.",
            "В одном из новых подземелий выберите стиль Blizzard вверху карты.",
        },
    },
    {
        version = "1.5.0", icon = "Interface\\AddOns\\Sendit_Maps\\Media\\Icon",
        enUS = {
            "The best upgrade beside each boss",
            "A boss that drops an upgrade for you shows its best gain beside its name with a green arrow (+4.3%). One you can only wear later is grey with its level. The gains on the loot icons show again.",
            "Open the map (M) inside a dungeon; the loot is in the panel beside it.",
        },
        deDE = {
            "Das beste Upgrade neben jedem Boss",
            "Ein Boss, der ein Upgrade für dich droppt, zeigt neben seinem Namen den besten Gewinn mit grünem Pfeil (+4,3 %). Eines, das du erst später tragen kannst, ist grau mit seiner Stufe. Die Gewinne auf den Beute-Symbolen erscheinen wieder.",
            "Öffne im Dungeon die Karte (M); die Beute steht im Panel daneben.",
        },
        frFR = {
            "La meilleure amélioration à côté de chaque boss",
            "Un boss qui lâche une amélioration pour vous montre son meilleur gain à côté de son nom avec une flèche verte (+4,3 %). Celle que vous ne pourrez porter que plus tard est grise avec son niveau. Les gains réapparaissent sur les icônes de butin.",
            "Ouvrez la carte (M) dans un donjon ; le butin est dans le panneau à côté.",
        },
        esES = {
            "La mejor mejora junto a cada jefe",
            "Un jefe que suelta una mejora para ti muestra su mayor ganancia junto a su nombre con una flecha verde (+4,3 %). Una que solo podrás llevar más tarde aparece en gris con su nivel. Las ganancias vuelven a verse en los iconos del botín.",
            "Abre el mapa (M) en una mazmorra; el botín está en el panel de al lado.",
        },
        ruRU = {
            "Лучшее улучшение рядом с каждым боссом",
            "Босс, с которого падает улучшение для вас, показывает рядом с именем лучший прирост с зелёной стрелкой (+4,3 %). То, что можно надеть только позже, серое и с уровнем. Прирост снова виден на значках добычи.",
            "Откройте карту (M) в подземелье; добыча - в панели рядом.",
        },
    },
})
