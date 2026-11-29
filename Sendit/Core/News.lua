--[[
  News: what the "What's new" window shows once after an update - an id (a new id = shown again) and
  items of the modules (an item shows only while its addon is loaded), each a title, a text and a hint
  how to use it, in five languages.
  Sendit.News = { id, items = { { addon, icon, key } } }   Sendit.NewsL[key .. "_T" | "" | "_HOW"]
]]
local _, ns = ...

ns.News = {
    id = "1.3.0",
    items = {
        { addon = "Sendit_Maps", icon = "Interface\\Icons\\INV_Misc_PocketWatch_01", key = "RUN" },
        { addon = "Sendit_Maps", icon = "Interface\\Icons\\INV_Misc_Note_01", key = "QUESTS" },
        { addon = "Sendit_Maps", icon = "Interface\\Icons\\INV_Misc_Bone_HumanSkull_01", key = "BOSSES" },
    },
}

local en = {
    TITLE = "What's new",
    OK = "Got it",
    AGAIN = "/sendit news shows this again.",
    HOW = "How",
    RUN_T = "Your run at a glance",
    RUN = "Beside the dungeon map a clock runs from the moment you enter and stops when the last boss falls. Gold and experience gained inside are counted with a rate per hour, next to the bosses down.",
    RUN_HOW = "Enter a dungeon and press M. A new instance or a reset starts a new run.",
    QUESTS_T = "The dungeon's quests",
    QUESTS = "Below the run: every quest of this dungeon you can still do - to turn in, in your log with its objectives, ready to take, and greyed out what needs a higher level or an earlier quest.",
    QUESTS_HOW = "Click a quest to open it in Sendit Quests, right click to pin its quest giver.",
    BOSSES_T = "Bosses in order",
    BOSSES = "Boss pins show their portrait and kill order, the next living boss glows, names appear as you zoom in. Kills are checked off by themselves and cleared for a new instance.",
    BOSSES_HOW = "Click a boss for its panel, shift-click to be routed there - across floors too.",
}

local de = {
    TITLE = "Neu in Sendit",
    OK = "Verstanden",
    AGAIN = "/sendit news zeigt das wieder.",
    HOW = "So geht's",
    RUN_T = "Dein Run auf einen Blick",
    RUN = "Neben der Dungeonkarte läuft eine Uhr ab dem Betreten und hält an, wenn der letzte Boss fällt. Gold und Erfahrung von drinnen werden gezählt, mit Rate pro Stunde, dazu die besiegten Bosse.",
    RUN_HOW = "Geh in einen Dungeon und drück M. Eine neue Instanz oder ein Reset startet einen neuen Run.",
    QUESTS_T = "Die Quests des Dungeons",
    QUESTS = "Unter dem Run: jede Quest dieses Dungeons, die du noch machen kannst - abzugeben, im Questlog mit ihren Zielen, annehmbar, und ausgegraut, was eine höhere Stufe oder eine Vorquest braucht.",
    QUESTS_HOW = "Klick öffnet die Quest in Sendit Quests, Rechtsklick setzt einen Pin auf den Questgeber.",
    BOSSES_T = "Bosse in Reihenfolge",
    BOSSES = "Boss-Pins zeigen Porträt und Reihenfolge, der nächste lebende Boss leuchtet, Namen erscheinen beim Hineinzoomen. Kills werden von selbst abgehakt und für eine neue Instanz zurückgesetzt.",
    BOSSES_HOW = "Klick auf einen Boss öffnet sein Panel, Shift-Klick führt dich hin - auch über Ebenen.",
}

local fr = {
    TITLE = "Nouveautés",
    OK = "Compris",
    AGAIN = "/sendit news l'affiche à nouveau.",
    HOW = "Comment",
    RUN_T = "Votre run en un coup d'œil",
    RUN = "À côté de la carte du donjon, un chrono démarre dès l'entrée et s'arrête à la chute du dernier boss. L'or et l'expérience gagnés à l'intérieur sont comptés avec un taux par heure, avec les boss vaincus.",
    RUN_HOW = "Entrez dans un donjon et appuyez sur M. Une nouvelle instance ou une réinitialisation lance un nouveau run.",
    QUESTS_T = "Les quêtes du donjon",
    QUESTS = "Sous le run : chaque quête de ce donjon encore faisable - à rendre, dans le journal avec ses objectifs, à prendre, et en gris ce qui demande un niveau plus haut ou une quête précédente.",
    QUESTS_HOW = "Un clic ouvre la quête dans Sendit Quests, un clic droit épingle son donneur.",
    BOSSES_T = "Les boss dans l'ordre",
    BOSSES = "Les repères de boss montrent portrait et ordre, le prochain boss vivant brille, les noms apparaissent en zoomant. Les victoires sont cochées seules et effacées pour une nouvelle instance.",
    BOSSES_HOW = "Cliquez un boss pour son panneau, Maj-clic pour y être guidé - même entre les étages.",
}

local es = {
    TITLE = "Novedades",
    OK = "Entendido",
    AGAIN = "/sendit news lo vuelve a mostrar.",
    HOW = "Cómo",
    RUN_T = "Tu run de un vistazo",
    RUN = "Junto al mapa de la mazmorra corre un reloj desde que entras y se detiene cuando cae el último jefe. El oro y la experiencia ganados dentro se cuentan con un ritmo por hora, junto a los jefes derrotados.",
    RUN_HOW = "Entra en una mazmorra y pulsa M. Una instancia nueva o un reinicio empieza un run nuevo.",
    QUESTS_T = "Las misiones de la mazmorra",
    QUESTS = "Bajo el run: cada misión de esta mazmorra que aún puedes hacer - para entregar, en tu registro con sus objetivos, para aceptar, y en gris lo que pide más nivel o una misión previa.",
    QUESTS_HOW = "Clic abre la misión en Sendit Quests, clic derecho marca a quien la da.",
    BOSSES_T = "Jefes en orden",
    BOSSES = "Los marcadores de jefe muestran retrato y orden, el siguiente jefe vivo brilla, los nombres aparecen al acercar. Las muertes se marcan solas y se borran en una instancia nueva.",
    BOSSES_HOW = "Clic en un jefe abre su panel, Mayús-clic te guía hasta él - también entre plantas.",
}

local ru = {
    TITLE = "Что нового",
    OK = "Понятно",
    AGAIN = "/sendit news покажет это снова.",
    HOW = "Как",
    RUN_T = "Ваш забег с первого взгляда",
    RUN = "Рядом с картой подземелья идут часы с момента входа и останавливаются, когда падает последний босс. Золото и опыт внутри считаются с темпом в час, рядом - побеждённые боссы.",
    RUN_HOW = "Войдите в подземелье и нажмите M. Новое подземелье или сброс начинают новый забег.",
    QUESTS_T = "Задания подземелья",
    QUESTS = "Под забегом: каждое задание этого подземелья, которое ещё можно выполнить - сдать, в журнале с целями, можно взять, и серым то, что требует уровня выше или прошлого задания.",
    QUESTS_HOW = "Щелчок открывает задание в Sendit Quests, правый щелчок отмечает того, кто его даёт.",
    BOSSES_T = "Боссы по порядку",
    BOSSES = "Метки боссов показывают портрет и порядок, следующий живой босс светится, имена появляются при приближении. Убийства отмечаются сами и сбрасываются в новом подземелье.",
    BOSSES_HOW = "Щелчок по боссу открывает его панель, Shift-щелчок ведёт к нему - и между этажами.",
}

ns.NewsL = ns.Locale.New({ enUS = en, deDE = de, frFR = fr, esES = es, ruRU = ru })
