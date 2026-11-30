--[[
  News: what the "What's new" window shows once after an update - an id (a new id = shown again) and
  items of the modules (an item shows only while its addon is loaded), each a title, a text and a hint
  how to use it, in five languages.
  Sendit.News = { id, items = { { addon, icon, key } } }   Sendit.NewsL[key .. "_T" | "" | "_HOW"]
]]
local _, ns = ...

ns.News = {
    id = "1.6.0",
    items = {
        { addon = "Sendit_Maps", icon = "Interface\\Icons\\INV_Misc_Map_01", key = "COMPACT" },
        { addon = "Sendit_Macros", icon = "Interface\\Icons\\INV_Misc_Note_01", key = "MACROS" },
    },
}

local en = {
    TITLE = "What's new",
    OK = "Got it",
    AGAIN = "/sendit news shows this again.",
    HOW = "How",
    COMPACT_T = "The compact map takes the minimap's corner",
    COMPACT = "The dungeon map no longer lies over your minimap. The compact map now starts in the top right corner, in front of the minimap - move and size it as you like.",
    COMPACT_HOW = "Map window (M inside a dungeon) - Compact map.",
    MACROS_T = "Macros: fixes",
    MACROS = "The list shows the full spell names, and a macro dropped beside the bars no longer stays in your macro list.",
    MACROS_HOW = "Sendit window - Macros (/macros).",
}

local de = {
    TITLE = "Neu in Sendit",
    OK = "Verstanden",
    AGAIN = "/sendit news zeigt das wieder.",
    HOW = "So geht's",
    COMPACT_T = "Die Kompaktkarte nimmt die Ecke der Minimap",
    COMPACT = "Die Dungeon-Karte liegt nicht mehr über deiner Minimap. Die Kompaktkarte startet jetzt oben rechts, vor der Minimap - verschieb sie und zieh sie auf die Größe, die du willst.",
    COMPACT_HOW = "Kartenfenster (M im Dungeon) - Kompaktkarte.",
    MACROS_T = "Makros: Korrekturen",
    MACROS = "Die Liste zeigt die vollen Zaubernamen, und ein neben die Leisten fallen gelassenes Makro bleibt nicht mehr in deiner Makroliste.",
    MACROS_HOW = "Sendit-Fenster - Makros (/macros).",
}

local fr = {
    TITLE = "Nouveautés",
    OK = "Compris",
    AGAIN = "/sendit news l'affiche à nouveau.",
    HOW = "Comment",
    COMPACT_T = "La carte compacte prend le coin de la minicarte",
    COMPACT = "La carte du donjon ne recouvre plus votre minicarte. La carte compacte démarre maintenant en haut à droite, devant la minicarte - déplacez-la et redimensionnez-la à votre guise.",
    COMPACT_HOW = "Fenêtre de carte (M dans un donjon) - Carte compacte.",
    MACROS_T = "Macros : corrections",
    MACROS = "La liste montre les noms complets des sorts, et une macro lâchée à côté des barres ne reste plus dans votre liste de macros.",
    MACROS_HOW = "Fenêtre Sendit - Macros (/macros).",
}

local es = {
    TITLE = "Novedades",
    OK = "Entendido",
    AGAIN = "/sendit news lo vuelve a mostrar.",
    HOW = "Cómo",
    COMPACT_T = "El mapa compacto ocupa la esquina del minimapa",
    COMPACT = "El mapa de la mazmorra ya no cubre tu minimapa. El mapa compacto empieza ahora arriba a la derecha, delante del minimapa: muévelo y ajusta su tamaño como quieras.",
    COMPACT_HOW = "Ventana del mapa (M dentro de una mazmorra) - Mapa compacto.",
    MACROS_T = "Macros: correcciones",
    MACROS = "La lista muestra los nombres completos de los hechizos, y una macro soltada fuera de las barras ya no se queda en tu lista de macros.",
    MACROS_HOW = "Ventana de Sendit - Macros (/macros).",
}

local ru = {
    TITLE = "Что нового",
    OK = "Понятно",
    AGAIN = "/sendit news покажет это снова.",
    HOW = "Как",
    COMPACT_T = "Мини-карта Sendit занимает угол миникарты",
    COMPACT = "Карта подземелья больше не закрывает миникарту. Мини-карта Sendit теперь появляется в правом верхнем углу, поверх миникарты - перемещайте её и меняйте размер как угодно.",
    COMPACT_HOW = "Окно карты (M в подземелье) - Мини-карта.",
    MACROS_T = "Макросы: исправления",
    MACROS = "В списке полные названия заклинаний, а макрос, брошенный мимо панелей, больше не остаётся в списке макросов.",
    MACROS_HOW = "Окно Sendit - Макросы (/macros).",
}

ns.NewsL = ns.Locale.New({ enUS = en, deDE = de, frFR = fr, esES = es, ruRU = ru })
