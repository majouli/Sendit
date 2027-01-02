--[[
  News: what is new in the core, for the suite's "What's new" window (Sendit:AddNews, newest first).
]]
Sendit:AddNews({
    {
        version = "1.23.0", icon = "Interface\\AddOns\\Sendit_Dungeons\\Media\\Icon",
        enUS = {
            "Fresh data for the new year",
            "Quests, items, loot and bosses are up to date again, built from real logged fights. Upgrade now rates melee, hunters and tanks at level 60 by what real raids need.",
            "Harvest: the Dribbler can be switched off in the settings.",
        },
        deDE = {
            "Frische Daten fürs neue Jahr",
            "Quests, Items, Beute und Bosse sind wieder aktuell, aufgebaut aus echten geloggten Kämpfen. Upgrade bewertet Nahkämpfer, Jäger und Tanks auf Stufe 60 jetzt danach, was echte Raids brauchen.",
            "Harvest: Der Dribbler lässt sich in den Einstellungen abschalten.",
        },
        frFR = {
            "Des données fraîches pour la nouvelle année",
            "Quêtes, objets, butin et boss sont de nouveau à jour, construits à partir de vrais combats enregistrés. Upgrade évalue désormais les combattants au corps à corps, les chasseurs et les tanks au niveau 60 selon ce dont les vrais raids ont besoin.",
            "Harvest : le Dribbler peut être désactivé dans les options.",
        },
        esES = {
            "Datos frescos para el año nuevo",
            "Misiones, objetos, botín y jefes vuelven a estar al día, a partir de combates reales registrados. Upgrade ahora valora a los cuerpo a cuerpo, cazadores y tanques de nivel 60 según lo que necesitan las bandas reales.",
            "Harvest: el Dribbler se puede desactivar en las opciones.",
        },
        ruRU = {
            "Свежие данные к Новому году",
            "Задания, предметы, добыча и боссы снова актуальны - на основе реальных записанных боёв. Upgrade теперь оценивает бойцов ближнего боя, охотников и танков 60 уровня по тому, что нужно настоящим рейдам.",
            "Harvest: Dribbler можно отключить в настройках.",
        },
    },
    {
        version = "1.22.0", icon = "Interface\\AddOns\\Sendit_GearScore\\Media\\Icon",
        enUS = {
            "GearScore: everyone around you",
            "Your group, your target and the players on name plates get their score read one after another out of combat, so group frames show it. A player not read yet says so in the tooltip.",
            "Settings: GearScore, scan players around me.",
        },
        deDE = {
            "GearScore: alle um dich herum",
            "Deine Gruppe, dein Ziel und die Spieler auf Namensplaketten bekommen außerhalb des Kampfes nacheinander ihren Wert, damit Gruppenrahmen ihn zeigen. Ein noch nicht gelesener Spieler sagt es im Tooltip.",
            "Einstellungen: GearScore, Spieler um mich herum scannen.",
        },
        frFR = {
            "GearScore : tout le monde autour de toi",
            "Ton groupe, ta cible et les joueurs des barres de nom reçoivent leur score l'un après l'autre hors combat, pour que les cadres de groupe l'affichent. Un joueur pas encore lu le dit dans l'infobulle.",
            "Options : GearScore, analyser les joueurs autour de moi.",
        },
        esES = {
            "GearScore: todos a tu alrededor",
            "Tu grupo, tu objetivo y los jugadores de las placas de nombre reciben su puntuación uno tras otro fuera de combate, para que los marcos de grupo la muestren. Un jugador aún sin leer lo indica en el tooltip.",
            "Opciones: GearScore, escanear a los jugadores a mi alrededor.",
        },
        ruRU = {
            "GearScore: все вокруг тебя",
            "Твоя группа, цель и игроки на индикаторах имён по очереди получают свой показатель вне боя, чтобы рамки группы его показывали. Ещё не прочитанный игрок сообщает об этом в подсказке.",
            "Настройки: GearScore, сканировать игроков вокруг.",
        },
    },
    {
        version = "1.21.0", icon = "Interface\\AddOns\\Sendit_Dungeons\\Media\\Icon",
        enUS = {
            "Dungeons: every boss explained",
            "Every boss tactic now tells the whole fight in plain sentences, and Molten Core, Blackwing Lair, Zul'Gurub, both Ahn'Qiraj raids and Naxxramas have one for every boss.",
            "/sd, a boss page, or Map (M): click a boss.",
        },
        deDE = {
            "Dungeons: jeder Boss erklärt",
            "Jede Bosstaktik erzählt jetzt den ganzen Kampf in klaren Sätzen, und Geschmolzener Kern, Pechschwingenhort, Zul'Gurub, beide Ahn'Qiraj-Raids und Naxxramas haben eine für jeden Boss.",
            "/sd, eine Bossseite, oder Karte (M): Klick auf einen Boss.",
        },
        frFR = {
            "Donjons : chaque boss expliqué",
            "Chaque tactique raconte maintenant tout le combat en phrases simples, et le Cœur du Magma, le Repaire de l'Aile noire, Zul'Gurub, les deux raids d'Ahn'Qiraj et Naxxramas en ont une pour chaque boss.",
            "/sd, une page de boss, ou Carte (M) : clic sur un boss.",
        },
        esES = {
            "Mazmorras: cada jefe explicado",
            "Cada táctica cuenta ahora todo el combate con frases claras, y el Núcleo de Magma, la Guarida Alanegra, Zul'Gurub, las dos bandas de Ahn'Qiraj y Naxxramas tienen una para cada jefe.",
            "/sd, una página de jefe, o Mapa (M): clic en un jefe.",
        },
        ruRU = {
            "Подземелья: каждый босс объяснён",
            "Каждая тактика теперь рассказывает весь бой простыми словами, а у Огненных Недр, Логова Крыла Тьмы, Зул'Гуруба, обоих рейдов Ан'Киража и Наксрамаса она есть для каждого босса.",
            "/sd, страница босса, или Карта (M): клик по боссу.",
        },
    },
    {
        version = "1.20.0", icon = "Interface\\AddOns\\Sendit_Dungeons\\Media\\Icon",
        animation = { "Interface\\AddOns\\Sendit_Dungeons\\Media\\News\\tactics_card", cols = 4, rows = 1, frames = 3, w = 256, h = 512, seconds = 4.5, map = 249 },
        enUS = {
            "Dungeons: a plan for every boss",
            "Every boss now has a short plan for tanks, healers and damage dealers.",
            "/sd, a boss page, or Map (M): click a boss.",
        },
        deDE = {
            "Dungeons: ein Plan für jeden Boss",
            "Jeder Boss hat jetzt eine kurze Taktik für Tanks, Heiler und DDs.",
            "/sd, eine Bossseite, oder Karte (M): Klick auf einen Boss.",
        },
        frFR = {
            "Donjons : un plan pour chaque boss",
            "Chaque boss a maintenant une courte tactique pour tanks, soigneurs et dégâts.",
            "/sd, une page de boss, ou Carte (M) : clic sur un boss.",
        },
        esES = {
            "Mazmorras: un plan para cada jefe",
            "Cada jefe tiene ahora una táctica corta para tanques, sanadores y daño.",
            "/sd, una página de jefe, o Mapa (M): clic en un jefe.",
        },
        ruRU = {
            "Подземелья: план на каждого босса",
            "У каждого босса теперь есть короткая тактика для танков, лекарей и бойцов.",
            "/sd, страница босса, или Карта (M): клик по боссу.",
        },
    },
    {
        version = "1.20.0", icon = "Interface\\AddOns\\Sendit_Dungeons\\Media\\Icon",
        enUS = {
            "Dungeons: loot you can trust",
            "Boss loot lists now match what drops on Forever: tier tokens and quest items are in with their chances, items the server doesn't have are gone, and the drop chances are the ones measured on Forever.",
            "/sd, a boss page or Drops.",
        },
        deDE = {
            "Dungeons: Beute, auf die Verlass ist",
            "Die Beutelisten der Bosse stimmen jetzt mit Forever überein: Set-Marken und Questgegenstände stehen mit ihrer Chance drin, was der Server nicht kennt, fliegt raus, und die Dropchancen sind die auf Forever gemessenen.",
            "/sd, eine Bossseite oder Gesamtbeute.",
        },
        frFR = {
            "Donjons : un butin fiable",
            "Les listes de butin des boss correspondent à Forever : les jetons d'ensemble et les objets de quête y sont avec leur chance, ce que le serveur n'a pas a disparu, et les chances de butin sont celles mesurées sur Forever.",
            "/sd, une page de boss ou Tout le butin.",
        },
        esES = {
            "Mazmorras: botín de fiar",
            "Las listas de botín de los jefes coinciden con Forever: las fichas de conjunto y los objetos de misión aparecen con su probabilidad, lo que el servidor no tiene ya no sale, y las probabilidades son las medidas en Forever.",
            "/sd, una página de jefe o Todo el botín.",
        },
        ruRU = {
            "Подземелья: честная добыча",
            "Списки добычи боссов теперь совпадают с Forever: жетоны комплектов и предметы для заданий указаны с шансом, то, чего нет на сервере, убрано, а шансы выпадения - те, что измерены на Forever.",
            "/sd, страница босса или Вся добыча.",
        },
    },
    {
        version = "1.19.0", icon = "Interface\\AddOns\\Sendit_Dungeons\\Media\\Icon",
        enUS = {
            "Dungeons: your wishlist",
            "Right click any drop to wish for it. The moment it drops, a card pops up at the top of the screen, and the wishlist page keeps it all by dungeon and boss with what you already own marked. Item tooltips everywhere name the bosses that drop an item.",
            "/sd, right click a drop.",
        },
        deDE = {
            "Dungeons: deine Wunschliste",
            "Rechtsklick auf eine Beute und sie steht auf deiner Wunschliste. Fällt sie, springt oben eine Karte auf, und die Wunschlistenseite zeigt alles nach Dungeon und Boss, was du schon hast, ist markiert. Item-Tooltips nennen überall die Bosse, die ein Item fallen lassen.",
            "/sd, Rechtsklick auf eine Beute.",
        },
        frFR = {
            "Donjons : votre liste de souhaits",
            "Clic droit sur un butin pour le souhaiter. Dès qu'il tombe, une carte apparaît en haut de l'écran, et la page des souhaits range tout par donjon et par boss, ce que vous avez déjà est marqué. Partout, l'infobulle d'un objet nomme les boss qui le donnent.",
            "/sd, clic droit sur un butin.",
        },
        esES = {
            "Mazmorras: tu lista de deseos",
            "Clic derecho en un botín y lo deseas. En cuanto cae, aparece una tarjeta arriba en la pantalla, y la página de deseos lo guarda todo por mazmorra y jefe, con lo que ya tienes marcado. En todas partes, la descripción de un objeto nombra los jefes que lo sueltan.",
            "/sd, clic derecho en un botín.",
        },
        ruRU = {
            "Подземелья: список желаний",
            "Правый клик по добыче - и она в списке желаний. Как только она выпадет, вверху экрана появится карточка, а страница желаний хранит всё по подземельям и боссам, то, что у вас уже есть, отмечено. Подсказка предмета везде называет боссов, с которых он падает.",
            "/sd, правый клик по добыче.",
        },
    },
    {
        version = "1.19.0", icon = "Interface\\AddOns\\Sendit_Dungeons\\Media\\Icon",
        enUS = {
            "Dungeons: what a run gives you",
            "The For me filter sorts the dungeons by what a run brings this character: better gear per hour, wished drops and quests. Every boss has its own page with a switch for tanks, healers and damage, a typical fight and its loot by drop chance, and the Drops page shows everything the instance drops.",
            "/sd, the filter above the list.",
        },
        deDE = {
            "Dungeons: was dir ein Lauf bringt",
            "Der Filter Für mich sortiert die Dungeons danach, was ein Lauf diesem Charakter bringt: bessere Ausrüstung pro Stunde, Wunschteile und Quests. Jeder Boss hat seine eigene Seite mit einem Schalter für Tanks, Heiler und Schaden, einem typischen Kampf und seiner Beute nach Dropchance, und die Seite Gesamtbeute zeigt alles, was die Instanz fallen lässt.",
            "/sd, der Filter über der Liste.",
        },
        frFR = {
            "Donjons : ce qu'une partie vous rapporte",
            "Le filtre Pour moi trie les donjons selon ce qu'une partie rapporte à ce personnage : meilleur équipement par heure, objets souhaités et quêtes. Chaque boss a sa page avec un choix tanks, soigneurs ou dégâts, un combat typique et son butin par chance de butin, et la page Tout le butin montre tout ce que donne l'instance.",
            "/sd, le filtre au-dessus de la liste.",
        },
        esES = {
            "Mazmorras: lo que te da una partida",
            "El filtro Para mí ordena las mazmorras según lo que una partida da a este personaje: mejor equipo por hora, objetos deseados y misiones. Cada jefe tiene su página con un selector de tanques, sanadores o daño, un combate típico y su botín por probabilidad, y la página Todo el botín muestra todo lo que suelta la instancia.",
            "/sd, el filtro sobre la lista.",
        },
        ruRU = {
            "Подземелья: что вам даст забег",
            "Фильтр Для меня сортирует подземелья по тому, что забег даёт этому персонажу: лучшее снаряжение за час, желанная добыча и задания. У каждого босса своя страница с выбором для танков, лекарей и бойцов, типичным боем и добычей по шансу, а страница Вся добыча показывает всё, что падает в подземелье.",
            "/sd, фильтр над списком.",
        },
    },
    {
        version = "1.19.0", icon = "Interface\\AddOns\\Sendit_Quests\\Media\\Icon",
        enUS = {
            "Quests: worth it right here",
            "The zone card now also points to quests whose reward is a mount, a key or a faster ride you don't have yet, and with Sendit Upgrade to rewards that make you at least 2 % stronger. The Nearby tab lists everything worth doing where you stand, and the start page comes from your own log: what to turn in, what is under way and the dungeons for your level.",
            "/sq, the overview.",
        },
        deDE = {
            "Quests: lohnt sich genau hier",
            "Die Gebietskarte zeigt jetzt auch Quests, deren Belohnung ein Reittier, ein Schlüssel oder schnelleres Reiten ist, das du noch nicht hast, und mit Sendit Upgrade Belohnungen, die dich mindestens 2 % stärker machen. Der Reiter In der Nähe listet alles, was sich dort lohnt, wo du stehst, und die Startseite kommt aus deinem eigenen Log: was abzugeben ist, was läuft und die Dungeons für dein Level.",
            "/sq, die Übersicht.",
        },
        frFR = {
            "Quêtes : ça vaut le coup ici même",
            "La carte de zone montre aussi les quêtes dont la récompense est une monture, une clé ou une monte plus rapide que vous n'avez pas encore, et avec Sendit Upgrade les récompenses qui vous rendent au moins 2 % plus fort. L'onglet À proximité liste tout ce qui vaut le coup là où vous êtes, et la page d'accueil vient de votre propre journal : à rendre, en cours et les donjons de votre niveau.",
            "/sq, la vue d'ensemble.",
        },
        esES = {
            "Misiones: vale la pena justo aquí",
            "La tarjeta de zona también señala misiones cuya recompensa es una montura, una llave o cabalgar más rápido que aún no tienes, y con Sendit Upgrade recompensas que te hacen al menos un 2 % más fuerte. La pestaña Cerca lista todo lo que vale la pena donde estás, y la página de inicio sale de tu propio registro: qué entregar, qué está en marcha y las mazmorras de tu nivel.",
            "/sq, la vista general.",
        },
        ruRU = {
            "Задания: стоит того прямо здесь",
            "Карточка зоны теперь показывает и задания с наградой-скакуном, ключом или более быстрой ездой, которых у вас ещё нет, а с Sendit Upgrade - награды, делающие вас сильнее хотя бы на 2 %. Вкладка Рядом показывает всё, что стоит сделать там, где вы стоите, а стартовая страница берётся из вашего журнала: что сдать, что в работе и подземелья вашего уровня.",
            "/sq, обзор.",
        },
    },
    {
        version = "1.18.0", icon = "Interface\\AddOns\\Sendit_Quests\\Media\\Icon",
        enUS = {
            "Quests: a tip where you stand",
            "Walk into a zone where a step towards a dungeon key or an attunement waits and a small card tells you: take it here, it goes on here or turn it in here. Once per step, never in combat or on a flight.",
            "Turn it off in Sendit, Quests.",
        },
        deDE = {
            "Quests: ein Tipp, wo du gerade stehst",
            "Betrittst du ein Gebiet, in dem ein Schritt zu einem Dungeon-Schlüssel oder einer Freischaltung wartet, sagt dir eine kleine Karte: hier annehmen, hier geht's weiter oder hier abgeben. Einmal pro Schritt, nie im Kampf oder im Flug.",
            "Abschalten in Sendit, Quests.",
        },
        frFR = {
            "Quêtes : un conseil là où vous êtes",
            "Entrez dans une zone où une étape vers une clé de donjon ou une harmonisation vous attend et une petite carte vous le dit : à prendre ici, ça continue ici ou à rendre ici. Une fois par étape, jamais en combat ni en vol.",
            "À désactiver dans Sendit, Quêtes.",
        },
        esES = {
            "Misiones: un consejo donde estás",
            "Entra en una zona donde espera un paso hacia una llave de mazmorra o una sintonización y una pequeña tarjeta te lo dice: acéptala aquí, sigue aquí o entrégala aquí. Una vez por paso, nunca en combate ni en vuelo.",
            "Se desactiva en Sendit, Misiones.",
        },
        ruRU = {
            "Задания: подсказка там, где вы стоите",
            "Входите в зону, где ждёт шаг к ключу подземелья или допуску, - маленькая карточка подскажет: взять здесь, продолжить здесь или сдать здесь. Один раз на шаг, никогда в бою или в полёте.",
            "Отключается в Sendit, Задания.",
        },
    },
    {
        version = "1.18.0", icon = "Interface\\AddOns\\Sendit_Quests\\Media\\Icon",
        enUS = {
            "Quests: only what is still yours to do",
            "Quests you no longer need say so, and chains count only your own way to the goal, so a finished key chain reads done. Profession quests check your skill, the worthwhile chains are the ones you can do now, and a search by number tells you why a quest showed up.",
            "/sq",
        },
        deDE = {
            "Quests: nur, was für dich noch offen ist",
            "Quests, die du nicht mehr brauchst, sagen das, und Ketten zählen nur deinen Weg zum Ziel, eine fertige Schlüsselkette steht also auf erledigt. Berufsquests prüfen deine Stufe, die lohnenden Ketten sind die, die du jetzt schaffst, und bei einer Suche nach einer Zahl steht da, warum eine Quest kam.",
            "/sq",
        },
        frFR = {
            "Quêtes : seulement ce qui reste à faire",
            "Les quêtes dont vous n'avez plus besoin le disent, et les suites ne comptent que votre chemin vers le but : une suite de clé finie apparaît terminée. Les quêtes de métier vérifient votre niveau, les suites rentables sont celles faisables maintenant, et une recherche par numéro dit pourquoi une quête apparaît.",
            "/sq",
        },
        esES = {
            "Misiones: solo lo que aún te toca",
            "Las misiones que ya no necesitas lo dicen, y las cadenas solo cuentan tu camino al objetivo, así una cadena de llave terminada aparece hecha. Las misiones de profesión miran tu nivel, las cadenas rentables son las que puedes hacer ya, y al buscar un número verás por qué salió una misión.",
            "/sq",
        },
        ruRU = {
            "Задания: только то, что ещё ваше",
            "Ненужные задания так и помечены, а цепочки считают только ваш путь к цели, поэтому законченная цепочка ключа выглядит выполненной. Задания профессий проверяют ваш навык, выгодные цепочки - те, что можно сделать сейчас, а поиск по номеру объясняет, почему задание нашлось.",
            "/sq",
        },
    },
    {
        version = "1.18.0", icon = "Interface\\AddOns\\Sendit_Quests\\Media\\Icon",
        enUS = {
            "New: Quest Items",
            "Your bags know your quests: a red cross on quest items you no longer need, a gold plus where you carry more than your quests want, and the tooltip names the quests. Nothing is ever deleted for you.",
            "Your bags.",
        },
        deDE = {
            "Neu: Quest Items",
            "Deine Taschen kennen deine Quests: ein rotes Kreuz auf Questgegenständen, die du nicht mehr brauchst, ein goldenes Plus, wo du mehr trägst, als deine Quests wollen, und der Tooltip nennt die Quests. Gelöscht wird nie etwas für dich.",
            "Deine Taschen.",
        },
        frFR = {
            "Nouveau : Objets de quête",
            "Vos sacs connaissent vos quêtes : une croix rouge sur les objets de quête dont vous n'avez plus besoin, un plus doré là où vous en portez plus que vos quêtes n'en veulent, et l'infobulle nomme les quêtes. Rien n'est jamais supprimé à votre place.",
            "Vos sacs.",
        },
        esES = {
            "Nuevo: Objetos de misión",
            "Tus bolsas conocen tus misiones: una cruz roja en los objetos de misión que ya no necesitas, un más dorado donde llevas más de lo que piden tus misiones, y la descripción nombra las misiones. Nunca se borra nada por ti.",
            "Tus bolsas.",
        },
        ruRU = {
            "Новое: Предметы заданий",
            "Сумки знают ваши задания: красный крест на ненужных предметах заданий, золотой плюс там, где их больше, чем нужно, а подсказка называет задания. Ничего не удаляется за вас.",
            "Ваши сумки.",
        },
    },
    {
        version = "1.18.0", icon = "Interface\\AddOns\\Sendit_Chat\\Media\\Icon",
        enUS = {
            "Chat: whispers other addons hide",
            "Some addons hide whispers from the chat, a group finder for example. Turn this on and those whispers stay out of Messages and the bubble too.",
            "Sendit, Chat: Addons may hide whispers.",
        },
        deDE = {
            "Chat: Flüstern, das andere Addons ausblenden",
            "Manche Addons blenden Flüstern im Chat aus, etwa eine Gruppensuche. Schalte das ein, dann bleibt solches Flüstern auch aus Nachrichten und der Blase draußen.",
            "Sendit, Chat: Addons dürfen Flüstern ausblenden.",
        },
        frFR = {
            "Discussion : chuchotements masqués par d'autres addons",
            "Certains addons masquent des chuchotements dans le chat, un outil de recherche de groupe par exemple. Activez ceci et ces chuchotements restent aussi hors de Messages et de la bulle.",
            "Sendit, Discussion : Les addons peuvent masquer des chuchotements.",
        },
        esES = {
            "Chat: susurros que ocultan otros addons",
            "Algunos addons ocultan susurros en el chat, un buscador de grupo por ejemplo. Actívalo y esos susurros tampoco llegan a Mensajes ni a la burbuja.",
            "Sendit, Chat: Los addons pueden ocultar susurros.",
        },
        ruRU = {
            "Чат: шёпот, скрытый другими аддонами",
            "Некоторые аддоны скрывают шёпот в чате, например поиск группы. Включите это - и такой шёпот не попадёт ни в Сообщения, ни в пузырь.",
            "Sendit, Чат: Аддоны могут скрывать шёпот.",
        },
    },
    {
        version = "1.17.0", icon = "Interface\\AddOns\\Sendit_Dungeons\\Media\\Icon",
        enUS = {
            "Dungeons: search for items",
            "Type an item, a slot or an armor type into the search and the bosses that drop it light up in the list, the matching loot glows and the page jumps to the first one.",
            "/sd, then the search at the top left.",
        },
        deDE = {
            "Dungeons: Suche nach Items",
            "Tippe ein Item, einen Platz oder eine Rüstungsart in die Suche: Die Bosse, die es fallen lassen, leuchten in der Liste, passende Beute glüht und die Seite springt zum ersten.",
            "/sd, dann die Suche oben links.",
        },
        frFR = {
            "Donjons : chercher des objets",
            "Tapez un objet, un emplacement ou un type d'armure : les boss qui le donnent s'allument dans la liste, le butin trouvé brille et la page saute au premier.",
            "/sd, puis la recherche en haut à gauche.",
        },
        esES = {
            "Mazmorras: busca objetos",
            "Escribe un objeto, una ranura o un tipo de armadura: los jefes que lo sueltan se iluminan en la lista, el botín encontrado brilla y la página salta al primero.",
            "/sd, luego la búsqueda arriba a la izquierda.",
        },
        ruRU = {
            "Подземелья: поиск предметов",
            "Введите предмет, слот или тип брони: боссы, с которых он падает, подсвечиваются в списке, найденная добыча светится, а страница переходит к первому.",
            "/sd, затем поиск слева вверху.",
        },
    },
    {
        version = "1.17.0", icon = "Interface\\AddOns\\Sendit_Quests\\Media\\Icon",
        enUS = {
            "Quests: an overview first",
            "Quests opens on what matters now: quests ready to turn in and where, what to do next, your reputation, the regions and the history of your turn-ins with what they paid.",
            "/sq",
        },
        deDE = {
            "Quests: zuerst der Überblick",
            "Quests öffnet mit dem, was jetzt zählt: fertige Quests und wo du sie abgibst, was als Nächstes dran ist, dein Ruf, die Gebiete und deine Abgaben mit dem, was sie gebracht haben.",
            "/sq",
        },
        frFR = {
            "Quêtes : d'abord la vue d'ensemble",
            "Quêtes s'ouvre sur l'essentiel : les quêtes à rendre et où, quoi faire ensuite, votre réputation, les régions et l'historique de vos quêtes rendues avec ce qu'elles ont rapporté.",
            "/sq",
        },
        esES = {
            "Misiones: primero el resumen",
            "Misiones abre con lo que importa ahora: misiones listas para entregar y dónde, qué hacer después, tu reputación, las regiones y el historial de entregas con lo que te dieron.",
            "/sq",
        },
        ruRU = {
            "Задания: сначала обзор",
            "Задания открываются с главного: что сдать и где, что делать дальше, ваша репутация, регионы и история сданных заданий с наградами.",
            "/sq",
        },
    },
    {
        version = "1.15.0", icon = "Interface\\AddOns\\Sendit_Dungeons\\Media\\Icon",
        enUS = {
            "Dungeons: a page for every dungeon",
            "Pick a dungeon and you get its story, the bosses with what they do and what to watch out for, its quests and how to get in. The bosses are listed under the dungeon, click one to jump to it.",
            "/sd, then pick a dungeon.",
        },
        deDE = {
            "Dungeons: eine Seite für jeden Dungeon",
            "Wähl einen Dungeon und du bekommst seine Geschichte, die Bosse mit dem, was sie tun und worauf du achten musst, seine Quests und wie du reinkommst. Die Bosse stehen unter dem Dungeon, ein Klick springt hin.",
            "/sd, dann einen Dungeon wählen.",
        },
        frFR = {
            "Donjons : une page pour chaque donjon",
            "Choisissez un donjon : son histoire, les boss avec ce qu'ils font et ce qu'il faut surveiller, ses quêtes et comment y entrer. Les boss sont listés sous le donjon, un clic y mène.",
            "/sd, puis choisissez un donjon.",
        },
        esES = {
            "Mazmorras: una página para cada mazmorra",
            "Elige una mazmorra y verás su historia, los jefes con lo que hacen y a qué prestar atención, sus misiones y cómo entrar. Los jefes aparecen bajo la mazmorra, un clic te lleva a ellos.",
            "/sd, luego elige una mazmorra.",
        },
        ruRU = {
            "Подземелья: страница для каждого подземелья",
            "Выберите подземелье: его история, боссы с тем, что они делают и чего опасаться, задания и как попасть внутрь. Боссы перечислены под подземельем, щелчок ведёт к нужному.",
            "/sd, затем выберите подземелье.",
        },
    },
    {
        version = "1.14.0", icon = "Interface\\AddOns\\Sendit\\Media\\Icon",
        enUS = {
            "System: a task manager for your addons",
            "See which addon eats your frame rate and memory right now, which ones caused a stutter and in which boss fight. The addon scanner shows what every addon does in your game - tooltips, auction house, chat, events - and lets you switch single parts off, like the lines one addon writes into your tooltips.",
            "/sendit system, or System in the Sendit window.",
        },
        deDE = {
            "System: ein Task-Manager für deine Addons",
            "Sieh, welches Addon gerade Bildrate und Speicher frisst, welche geruckelt haben und in welchem Bosskampf. Der Addon-Scanner zeigt, was jedes Addon in deinem Spiel tut - Tooltips, Auktionshaus, Chat, Ereignisse - und schaltet einzelne Teile ab, etwa die Zeilen, die ein Addon in deine Tooltips schreibt.",
            "/sendit system oder System im Sendit-Fenster.",
        },
        frFR = {
            "Système : un gestionnaire des tâches pour vos addons",
            "Voyez quel addon dévore vos images par seconde et votre mémoire, lesquels ont fait saccader le jeu et pendant quel combat de boss. Le scanner d'addons montre ce que fait chaque addon dans votre jeu - infobulles, hôtel des ventes, discussion, événements - et coupe des parties une à une, comme les lignes qu'un addon ajoute à vos infobulles.",
            "/sendit system, ou Système dans la fenêtre Sendit.",
        },
        esES = {
            "Sistema: un administrador de tareas para tus addons",
            "Mira qué addon se come tus fotogramas y tu memoria ahora mismo, cuáles provocaron tirones y en qué combate de jefe. El escáner de addons muestra lo que hace cada addon en tu juego - descripciones, casa de subastas, chat, eventos - y apaga partes sueltas, como las líneas que un addon escribe en tus descripciones.",
            "/sendit system, o Sistema en la ventana de Sendit.",
        },
        ruRU = {
            "Система: диспетчер задач для ваших аддонов",
            "Смотрите, какой аддон прямо сейчас съедает частоту кадров и память, какие вызывали подтормаживания и в каком бою с боссом. Сканер аддонов показывает, что каждый аддон делает в игре - подсказки, аукцион, чат, события - и отключает отдельные части, например строки, которые аддон добавляет в ваши подсказки.",
            "/sendit system или «Система» в окне Sendit.",
        },
    },
    {
        version = "1.13.0", icon = "Interface\\AddOns\\Sendit\\Media\\Icon",
        enUS = {
            "Gear boost: armour type and sets",
            "The gear boost of Quests and Dungeons filters by armour type (cloth, leather, mail, plate). Dungeons: a set filter with a tier menu (T0, T0.5, T1, T2, T3) - set pieces lead and glow, hits counted per dungeon and boss.",
            "Quests or Dungeons: the gear boost button.",
        },
        deDE = {
            "Ausrüstungs-Boost: Rüstungsart und Sets",
            "Der Ausrüstungs-Boost von Quests und Dungeons filtert nach Rüstungsart (Stoff, Leder, Kette, Platte). Dungeons: ein Set-Filter mit Stufenmenü (T0, T0.5, T1, T2, T3) - Set-Teile stehen vorn und leuchten, Treffer pro Dungeon und Boss gezählt.",
            "Quests oder Dungeons: der Boost-Knopf.",
        },
        frFR = {
            "Boost d'équipement : type d'armure et ensembles",
            "Le boost d'équipement de Quêtes et Donjons filtre par type d'armure (tissu, cuir, mailles, plaques). Donjons : un filtre d'ensembles avec un menu de paliers (T0, T0.5, T1, T2, T3) - les pièces d'ensemble en tête et brillantes, résultats comptés par donjon et boss.",
            "Quêtes ou Donjons : le bouton de boost.",
        },
        esES = {
            "Mejora de equipo: tipo de armadura y conjuntos",
            "La mejora de equipo de Misiones y Mazmorras filtra por tipo de armadura (tela, cuero, malla, placas). Mazmorras: un filtro de conjuntos con menú de niveles (T0, T0.5, T1, T2, T3) - las piezas de conjunto delante y brillando, resultados por mazmorra y jefe.",
            "Misiones o Mazmorras: el botón de mejora.",
        },
        ruRU = {
            "Подбор снаряжения: тип брони и комплекты",
            "Подбор снаряжения в Заданиях и Подземельях фильтрует по типу брони (ткань, кожа, кольчуга, латы). Подземелья: фильтр комплектов с меню уровней (T0, T0.5, T1, T2, T3) - части комплектов впереди и светятся, совпадения по подземельям и боссам.",
            "Задания или Подземелья: кнопка подбора.",
        },
    },
    {
        version = "1.11.0", icon = "Interface\\AddOns\\Sendit\\Media\\Icon",
        enUS = {
            "Debug mode",
            "The switch on the Errors page now also records what the modules measure (a few lines and values each) - send your SavedVariables along with a bug report and we see what went on.",
            "/sendit errors",
        },
        deDE = {
            "Debug-Modus",
            "Der Schalter auf der Seite Fehler zeichnet jetzt auch auf, was die Module messen (je ein paar Zeilen und Werte) - schick deine SavedVariables mit einem Fehlerbericht, dann sehen wir, was passiert ist.",
            "/sendit errors",
        },
        frFR = {
            "Mode débogage",
            "L'interrupteur de la page Erreurs enregistre désormais aussi ce que les modules mesurent (quelques lignes et valeurs chacun) - joignez vos SavedVariables à un rapport de bug et nous verrons ce qui s'est passé.",
            "/sendit errors",
        },
        esES = {
            "Modo de depuración",
            "El interruptor de la página Errores ahora también registra lo que miden los módulos (unas líneas y valores cada uno): envía tus SavedVariables con un informe de error y veremos qué pasó.",
            "/sendit errors",
        },
        ruRU = {
            "Режим отладки",
            "Переключатель на странице «Ошибки» теперь также записывает, что измеряют модули (по нескольку строк и значений), — приложите свои SavedVariables к сообщению об ошибке, и мы увидим, что произошло.",
            "/sendit errors",
        },
    },
    {
        version = "1.7.0", icon = "Interface\\AddOns\\Sendit\\Media\\Icon",
        enUS = {
            "Your news only",
            "This window now shows only what is new in the Sendit addons you have installed - and everything you missed since your last update, under each version.",
            "It opens by itself after an update; /sendit news shows it again.",
        },
        deDE = {
            "Nur deine Neuigkeiten",
            "Dieses Fenster zeigt jetzt nur, was in deinen installierten Sendit-Addons neu ist - und alles, was du seit deinem letzten Update verpasst hast, nach Version geordnet.",
            "Es öffnet sich nach einem Update von selbst; /sendit news zeigt es wieder.",
        },
        frFR = {
            "Vos nouveautés seulement",
            "Cette fenêtre ne montre plus que les nouveautés des addons Sendit installés - et tout ce que vous avez manqué depuis votre dernière mise à jour, version par version.",
            "Elle s'ouvre d'elle-même après une mise à jour ; /sendit news l'affiche à nouveau.",
        },
        esES = {
            "Solo tus novedades",
            "Esta ventana ya solo muestra lo nuevo de los addons de Sendit que tienes instalados - y todo lo que te perdiste desde tu última actualización, por versión.",
            "Se abre sola tras una actualización; /sendit news la vuelve a mostrar.",
        },
        ruRU = {
            "Только ваши новости",
            "Это окно теперь показывает только новое в установленных у вас аддонах Sendit - и всё, что вы пропустили с последнего обновления, по версиям.",
            "Оно открывается само после обновления; /sendit news покажет его снова.",
        },
    },
    {
        version = "1.5.0", icon = "Interface\\AddOns\\Sendit\\Media\\Icon",
        enUS = {
            "Thanks",
            "A new page for the people in Sendit: Santiago Reyes for his maps, Adam the Elite Rogue for tests and ideas, and the WoW community.",
            "Sendit window - Thanks, at the end of the suite list (/sendit thanks).",
        },
        deDE = {
            "Danke",
            "Eine neue Seite für die Menschen in Sendit: Santiago Reyes für seine Karten, Adam, die Elite-Schurkin, für Tests und Ideen, und die WoW-Community.",
            "Sendit-Fenster - Danke, am Ende der Suite-Liste (/sendit thanks).",
        },
        frFR = {
            "Merci",
            "Une nouvelle page pour les personnes derrière Sendit : Santiago Reyes pour ses cartes, Adam, la voleuse d'élite, pour les tests et les idées, et la communauté WoW.",
            "Fenêtre Sendit - Merci, à la fin de la liste de la suite (/sendit thanks).",
        },
        esES = {
            "Gracias",
            "Una página nueva para las personas de Sendit: Santiago Reyes por sus mapas, Adam, la pícara de élite, por las pruebas y las ideas, y la comunidad de WoW.",
            "Ventana de Sendit - Gracias, al final de la lista de la suite (/sendit thanks).",
        },
        ruRU = {
            "Спасибо",
            "Новая страница для людей, чья работа в Sendit: Santiago Reyes за карты, Адам, элитная разбойница, за тесты и идеи, и сообщество WoW.",
            "Окно Sendit - Спасибо, в конце списка пакета (/sendit thanks).",
        },
    },
})
