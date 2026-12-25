--[[
  LookTexts: the texts of the window's states in words, empty states and tooltips in five languages, merged into ns.L by
  Locale.lua.
]]
local _, ns = ...
ns.lookTexts = {
    enUS = {
        killedRun = "Killed this run", bossesOne = "1 boss", 
        openBoss = "Click: open this boss", wishClick = "Right click: wishlist",
        setsEmpty = "No dungeon drops pieces of this set.",
        overviewEmpty = "Nothing is known about this instance yet: no bosses, quests or way in.",
        filterTitle = "List", filterTip = "Which dungeons the list holds: all, those for your level, dungeons or raids.",
        mapTip = "Open its map in Sendit Maps", moreBosses = "More bosses",
    },
    deDE = {
        killedRun = "In diesem Lauf besiegt", bossesOne = "1 Boss", 
        openBoss = "Klick: diesen Boss öffnen", wishClick = "Rechtsklick: Wunschliste",
        setsEmpty = "Kein Dungeon lässt Teile dieses Sets fallen.",
        overviewEmpty = "Über diese Instanz ist noch nichts bekannt: keine Bosse, Quests oder Zugang.",
        filterTitle = "Liste", filterTip = "Welche Dungeons die Liste zeigt: alle, die für deine Stufe, Dungeons oder Schlachtzüge.",
        mapTip = "Ihre Karte in Sendit Maps öffnen", moreBosses = "Weitere Bosse",
    },
    frFR = {
        killedRun = "Vaincu pendant cette sortie", bossesOne = "1 boss", 
        openBoss = "Clic : ouvrir ce boss", wishClick = "Clic droit : liste de souhaits",
        setsEmpty = "Aucun donjon ne donne de pièces de cet ensemble.",
        overviewEmpty = "Rien n'est encore connu de cette instance : ni boss, ni quêtes, ni accès.",
        filterTitle = "Liste", filterTip = "Les donjons que montre la liste : tous, ceux de votre niveau, les donjons ou les raids.",
        mapTip = "Ouvrir sa carte dans Sendit Maps", moreBosses = "Autres boss",
    },
    esES = {
        killedRun = "Derrotado en esta incursión", bossesOne = "1 jefe", 
        openBoss = "Clic: abrir este jefe", wishClick = "Clic derecho: lista de deseos",
        setsEmpty = "Ninguna mazmorra suelta piezas de este conjunto.",
        overviewEmpty = "Aún no se sabe nada de esta instancia: ni jefes, ni misiones, ni acceso.",
        filterTitle = "Lista", filterTip = "Qué mazmorras muestra la lista: todas, las de tu nivel, mazmorras o bandas.",
        mapTip = "Abrir su mapa en Sendit Maps", moreBosses = "Más jefes",
    },
    ruRU = {
        killedRun = "Убит в этом забеге", bossesOne = "Боссов: 1", 
        openBoss = "Щелчок: открыть босса", wishClick = "Правый щелчок: список желаний",
        setsEmpty = "Ни в одном подземелье не падают вещи этого комплекта.",
        overviewEmpty = "Об этом подземелье пока ничего не известно: ни боссов, ни заданий, ни входа.",
        filterTitle = "Список", filterTip = "Какие подземелья показывает список: все, по вашему уровню, подземелья или рейды.",
        mapTip = "Открыть его карту в Sendit Maps", moreBosses = "Другие боссы",
    },
}
