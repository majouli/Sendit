--[[
  News: what the "What's new" window shows once after an update - an id (a new id = shown again) and
  items of the modules (an item shows only while its addon is loaded), each a title, a text and a hint
  how to use it, in five languages.
  Sendit.News = { id, items = { { addon, icon, key } } }   Sendit.NewsL[key .. "_T" | "" | "_HOW"]
]]
local _, ns = ...

ns.News = {
    id = "1.5.0",
    items = {
        { addon = "Sendit_Maps", icon = "Interface\\Icons\\INV_Misc_Map_01", key = "ATLAS" },
        { addon = "Sendit_Maps", icon = "Interface\\Icons\\INV_Misc_Bag_10", key = "GAINS" },
        { addon = "Sendit", icon = "Interface\\Icons\\INV_Misc_Note_01", key = "THANKS" },
    },
}

local en = {
    TITLE = "What's new",
    OK = "Got it",
    AGAIN = "/sendit news shows this again.",
    HOW = "How",
    ATLAS_T = "Maps of the new Forever dungeons",
    ATLAS = "The dungeons Blizzard drew no map of now have hand-drawn maps by Santiago Reyes - you, the bosses and the way on the right floor.",
    ATLAS_HOW = "Inside one of the new dungeons, pick the Blizzard style at the top of the map.",
    GAINS_T = "The best upgrade beside each boss",
    GAINS = "A boss that drops an upgrade for you shows its best gain beside its name with a green arrow (+4.3%). One you can only wear later is grey with its level. The gains on the loot icons show again.",
    GAINS_HOW = "Open the map (M) inside a dungeon; the loot is in the panel beside it.",
    THANKS_T = "Thanks",
    THANKS = "A new page for the people in Sendit: Santiago Reyes for his maps, Adam the Elite Rogue for tests and ideas, and the WoW community.",
    THANKS_HOW = "Sendit window - Thanks, at the end of the suite list (/sendit thanks).",
}

local de = {
    TITLE = "Neu in Sendit",
    OK = "Verstanden",
    AGAIN = "/sendit news zeigt das wieder.",
    HOW = "So geht's",
    ATLAS_T = "Karten der neuen Forever-Dungeons",
    ATLAS = "Die Dungeons, für die Blizzard keine Karte gezeichnet hat, haben jetzt handgezeichnete Karten von Santiago Reyes - du, die Bosse und der Weg auf der richtigen Ebene.",
    ATLAS_HOW = "Wähle in einem der neuen Dungeons oben auf der Karte den Stil Blizzard.",
    GAINS_T = "Das beste Upgrade neben jedem Boss",
    GAINS = "Ein Boss, der ein Upgrade für dich droppt, zeigt neben seinem Namen den besten Gewinn mit grünem Pfeil (+4,3 %). Eines, das du erst später tragen kannst, ist grau mit seiner Stufe. Die Gewinne auf den Beute-Symbolen erscheinen wieder.",
    GAINS_HOW = "Öffne im Dungeon die Karte (M); die Beute steht im Panel daneben.",
    THANKS_T = "Danke",
    THANKS = "Eine neue Seite für die Menschen in Sendit: Santiago Reyes für seine Karten, Adam, die Elite-Schurkin, für Tests und Ideen, und die WoW-Community.",
    THANKS_HOW = "Sendit-Fenster - Danke, am Ende der Suite-Liste (/sendit thanks).",
}

local fr = {
    TITLE = "Nouveautés",
    OK = "Compris",
    AGAIN = "/sendit news l'affiche à nouveau.",
    HOW = "Comment",
    ATLAS_T = "Cartes des nouveaux donjons de Forever",
    ATLAS = "Les donjons sans carte Blizzard ont maintenant des cartes dessinées à la main par Santiago Reyes - vous, les boss et le chemin au bon étage.",
    ATLAS_HOW = "Dans un des nouveaux donjons, choisissez le style Blizzard en haut de la carte.",
    GAINS_T = "La meilleure amélioration à côté de chaque boss",
    GAINS = "Un boss qui lâche une amélioration pour vous montre son meilleur gain à côté de son nom avec une flèche verte (+4,3 %). Celle que vous ne pourrez porter que plus tard est grise avec son niveau. Les gains réapparaissent sur les icônes de butin.",
    GAINS_HOW = "Ouvrez la carte (M) dans un donjon ; le butin est dans le panneau à côté.",
    THANKS_T = "Merci",
    THANKS = "Une nouvelle page pour les personnes derrière Sendit : Santiago Reyes pour ses cartes, Adam, la voleuse d'élite, pour les tests et les idées, et la communauté WoW.",
    THANKS_HOW = "Fenêtre Sendit - Merci, à la fin de la liste de la suite (/sendit thanks).",
}

local es = {
    TITLE = "Novedades",
    OK = "Entendido",
    AGAIN = "/sendit news lo vuelve a mostrar.",
    HOW = "Cómo",
    ATLAS_T = "Mapas de las nuevas mazmorras de Forever",
    ATLAS = "Las mazmorras sin mapa de Blizzard tienen ahora mapas dibujados a mano por Santiago Reyes - tú, los jefes y el camino en la planta correcta.",
    ATLAS_HOW = "En una de las nuevas mazmorras, elige el estilo Blizzard arriba del mapa.",
    GAINS_T = "La mejor mejora junto a cada jefe",
    GAINS = "Un jefe que suelta una mejora para ti muestra su mayor ganancia junto a su nombre con una flecha verde (+4,3 %). Una que solo podrás llevar más tarde aparece en gris con su nivel. Las ganancias vuelven a verse en los iconos del botín.",
    GAINS_HOW = "Abre el mapa (M) en una mazmorra; el botín está en el panel de al lado.",
    THANKS_T = "Gracias",
    THANKS = "Una página nueva para las personas de Sendit: Santiago Reyes por sus mapas, Adam, la pícara de élite, por las pruebas y las ideas, y la comunidad de WoW.",
    THANKS_HOW = "Ventana de Sendit - Gracias, al final de la lista de la suite (/sendit thanks).",
}

local ru = {
    TITLE = "Что нового",
    OK = "Понятно",
    AGAIN = "/sendit news покажет это снова.",
    HOW = "Как",
    ATLAS_T = "Карты новых подземелий Forever",
    ATLAS = "У подземелий без карты Blizzard теперь есть нарисованные вручную карты Santiago Reyes - вы, боссы и путь на нужном этаже.",
    ATLAS_HOW = "В одном из новых подземелий выберите стиль Blizzard вверху карты.",
    GAINS_T = "Лучшее улучшение рядом с каждым боссом",
    GAINS = "Босс, с которого падает улучшение для вас, показывает рядом с именем лучший прирост с зелёной стрелкой (+4,3 %). То, что можно надеть только позже, серое и с уровнем. Прирост снова виден на значках добычи.",
    GAINS_HOW = "Откройте карту (M) в подземелье; добыча - в панели рядом.",
    THANKS_T = "Спасибо",
    THANKS = "Новая страница для людей, чья работа в Sendit: Santiago Reyes за карты, Адам, элитная разбойница, за тесты и идеи, и сообщество WoW.",
    THANKS_HOW = "Окно Sendit - Спасибо, в конце списка пакета (/sendit thanks).",
}

ns.NewsL = ns.Locale.New({ enUS = en, deDE = de, frFR = fr, esES = es, ruRU = ru })
