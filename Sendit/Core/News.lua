--[[
  News: what the "What's new" window shows once after an update - an id (a new id = shown again) and
  items of the modules (an item shows only while its addon is loaded), each a title, a text and a hint
  how to use it, in five languages.
  Sendit.News = { id, items = { { addon, icon, key } } }   Sendit.NewsL[key .. "_T" | "" | "_HOW"]
]]
local _, ns = ...

ns.News = {
    id = "1.4.0",
    items = {
        { addon = "Sendit_Maps", icon = "Interface\\Icons\\INV_Misc_Bag_10", key = "LOOT" },
        { addon = "Sendit_Maps", icon = "Interface\\Icons\\INV_Misc_Spyglass_02", key = "MINIMAP" },
        { addon = "Sendit_Maps", icon = "Interface\\Icons\\INV_Misc_Map_01", key = "STYLE" },
    },
}

local en = {
    TITLE = "What's new",
    OK = "Got it",
    AGAIN = "/sendit news shows this again.",
    HOW = "How",
    LOOT_T = "Loot and upgrades beside the map",
    LOOT = "Every boss with its portrait and drops as icons, quests as whole chains (Step 2 of 3), done ones checked. An upgrade for you shows how much better it is (+4.3%), rated on your own character.",
    LOOT_HOW = "Hover a boss portrait for its 3D model, click it for its loot, shift-click for the way there. Fold the panel with its tab.",
    MINIMAP_T = "The dungeon on your minimap",
    MINIMAP = "While the map finds your position, the dungeon map lies over the minimap - you, the bosses and the way, instead of a jumping arrow. Leaving the dungeon gives the minimap back.",
    MINIMAP_HOW = "Open the map (M) or turn on the compact map inside a dungeon.",
    STYLE_T = "Map style in the header",
    STYLE = "Switch Drawn, Blizzard and Rooms right on the map. A gold \"!\" shows where Blizzard drew no map; Wailing Caverns is completed, Scholomance shows the right floor. The compact map now sizes by its corner.",
    STYLE_HOW = "Click a style at the top of the map window.",
}

local de = {
    TITLE = "Neu in Sendit",
    OK = "Verstanden",
    AGAIN = "/sendit news zeigt das wieder.",
    HOW = "So geht's",
    LOOT_T = "Beute und Upgrades neben der Karte",
    LOOT = "Jeder Boss mit Porträt und seiner Beute als Symbole, Quests als ganze Ketten (Schritt 2 von 3), erledigte abgehakt. Ein Upgrade für dich zeigt, um wie viel besser es ist (+4,3 %), berechnet auf deinem Charakter.",
    LOOT_HOW = "Maus über ein Boss-Porträt zeigt sein 3D-Modell, Klick seine Beute, Shift-Klick den Weg hin. Der Reiter klappt das Panel ein.",
    MINIMAP_T = "Der Dungeon auf deiner Minimap",
    MINIMAP = "Während die Karte deine Position bestimmt, liegt die Dungeonkarte über der Minimap - du, die Bosse und der Weg statt eines springenden Pfeils. Beim Verlassen ist die Minimap wieder da.",
    MINIMAP_HOW = "Im Dungeon die Karte öffnen (M) oder die Kompaktkarte einschalten.",
    STYLE_T = "Kartenstil im Kopf",
    STYLE = "Gezeichnet, Blizzard und Räume direkt auf der Karte wechseln. Ein goldenes \"!\" zeigt, wo Blizzard keine Karte hat; die Höhlen des Wehklagens sind vervollständigt, Scholomance zeigt die richtige Ebene. Die Kompaktkarte lässt sich an der Ecke vergrößern.",
    STYLE_HOW = "Oben im Kartenfenster einen Stil anklicken.",
}

local fr = {
    TITLE = "Nouveautés",
    OK = "Compris",
    AGAIN = "/sendit news l'affiche à nouveau.",
    HOW = "Comment",
    LOOT_T = "Butin et améliorations à côté de la carte",
    LOOT = "Chaque boss avec son portrait et son butin en icônes, les quêtes en chaînes entières (Étape 2 sur 3), les terminées cochées. Une amélioration montre de combien elle est meilleure (+4,3 %), calculée sur votre personnage.",
    LOOT_HOW = "Survolez un portrait pour son modèle 3D, cliquez pour son butin, Maj-clic pour le chemin. L'onglet replie le panneau.",
    MINIMAP_T = "Le donjon sur votre minicarte",
    MINIMAP = "Pendant que la carte trouve votre position, la carte du donjon recouvre la minicarte - vous, les boss et le chemin, au lieu d'une flèche qui saute. En sortant, la minicarte revient.",
    MINIMAP_HOW = "Ouvrez la carte (M) ou activez la carte compacte en donjon.",
    STYLE_T = "Style de carte dans l'en-tête",
    STYLE = "Passez de Dessinée à Blizzard ou Salles directement sur la carte. Un \"!\" doré montre où Blizzard n'a pas de carte ; les Cavernes des lamentations sont complétées, Scholomance montre le bon étage. La carte compacte se redimensionne par son coin.",
    STYLE_HOW = "Cliquez un style en haut de la fenêtre de carte.",
}

local es = {
    TITLE = "Novedades",
    OK = "Entendido",
    AGAIN = "/sendit news lo vuelve a mostrar.",
    HOW = "Cómo",
    LOOT_T = "Botín y mejoras junto al mapa",
    LOOT = "Cada jefe con su retrato y su botín en iconos, las misiones como cadenas enteras (Paso 2 de 3), las hechas marcadas. Una mejora muestra cuánto mejor es (+4,3 %), calculada sobre tu personaje.",
    LOOT_HOW = "Pasa el ratón por un retrato para su modelo 3D, clic para su botín, Mayús-clic para el camino. La pestaña pliega el panel.",
    MINIMAP_T = "La mazmorra en tu minimapa",
    MINIMAP = "Mientras el mapa halla tu posición, el mapa de la mazmorra cubre el minimapa - tú, los jefes y el camino, en vez de una flecha que salta. Al salir vuelve el minimapa.",
    MINIMAP_HOW = "Abre el mapa (M) o activa el mapa compacto en una mazmorra.",
    STYLE_T = "Estilo del mapa en la cabecera",
    STYLE = "Cambia entre Dibujado, Blizzard y Salas sobre el propio mapa. Un \"!\" dorado indica dónde Blizzard no tiene mapa; las Cuevas de los Lamentos están completas, Scholomance muestra la planta correcta. El mapa compacto cambia de tamaño por su esquina.",
    STYLE_HOW = "Haz clic en un estilo arriba en la ventana del mapa.",
}

local ru = {
    TITLE = "Что нового",
    OK = "Понятно",
    AGAIN = "/sendit news покажет это снова.",
    HOW = "Как",
    LOOT_T = "Добыча и улучшения рядом с картой",
    LOOT = "Каждый босс с портретом и добычей значками, задания целыми цепочками (Шаг 2 из 3), выполненные отмечены. Улучшение показывает, насколько оно лучше (+4,3 %), по вашему персонажу.",
    LOOT_HOW = "Наведите на портрет босса - его 3D-модель, щелчок - добыча, Shift-щелчок - путь к нему. Вкладка сворачивает панель.",
    MINIMAP_T = "Подземелье на вашей миникарте",
    MINIMAP = "Пока карта определяет ваше положение, карта подземелья лежит поверх миникарты Blizzard - вы, боссы и путь вместо прыгающей стрелки. При выходе миникарта возвращается.",
    MINIMAP_HOW = "В подземелье откройте карту (M) или включите «Мини-карту» Sendit.",
    STYLE_T = "Стиль карты в заголовке",
    STYLE = "Переключайте Рисованную, Blizzard и Залы прямо на карте. Золотой \"!\" показывает, где у Blizzard нет карты; Пещеры Стенаний дополнены, Некроситет показывает верный этаж. «Мини-карта» меняет размер за угол.",
    STYLE_HOW = "Щёлкните стиль вверху окна карты.",
}

ns.NewsL = ns.Locale.New({ enUS = en, deDE = de, frFR = fr, esES = es, ruRU = ru })
