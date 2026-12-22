-- Tooltip and bag widget text. Quantities refer to all stacks in the character's bags.
local _, ns = ...
local keys = { "title", "done", "extra", "needed", "keep", "protected", "unknown", "total",
    "counts", "questDone", "questActive", "questNeeded", "questOpen", "questRepeat", "questUnknown", "more" }
local rows = {
    deDE = {
        "Questgegenstände", "Alle bekannten Quests abgegeben", "Überschuss in den Taschen",
        "Für die Abgabe aufheben", "Noch aufheben", "Weitere Verwendung möglich", "Bedarf unklar · aufheben",
        "%d in den Taschen", "%d dabei · %d behalten · %d übrig",
        "%s · abgegeben", "%s · aktiv", "%s · %d benötigt", "%s · noch offen",
        "%s · wiederholbar", "%s · Status unklar", "+ %d weitere Quests",
    },
    enUS = {
        "Quest items", "All known quests turned in", "Surplus in your bags",
        "Keep for turn-in", "Keep for now", "May have other uses", "Uncertain · keep",
        "%d in your bags", "%d in bags · keep %d · %d extra",
        "%s · turned in", "%s · active", "%s · needs %d", "%s · still open",
        "%s · repeatable", "%s · unknown status", "+ %d more quests",
    },
    frFR = {
        "Objets de quête", "Toutes les quêtes connues ont été rendues", "Surplus dans vos sacs",
        "À garder pour rendre la quête", "À garder pour le moment", "Autre usage possible", "Besoin incertain · à garder",
        "%d dans vos sacs", "%d dans vos sacs · %d à garder · %d en trop",
        "%s · rendue", "%s · en cours", "%s · %d requis", "%s · encore à faire",
        "%s · répétable", "%s · état inconnu", "+ %d autres quêtes",
    },
    esES = {
        "Objetos de misión", "Todas las misiones conocidas entregadas", "Sobrantes en las bolsas",
        "Guardar para entregar", "Guardar de momento", "Puede tener otros usos", "Cantidad incierta · guardar",
        "%d en las bolsas", "%d en bolsas · guardar %d · sobran %d",
        "%s · entregada", "%s · en curso", "%s · requiere %d", "%s · pendiente",
        "%s · repetible", "%s · estado desconocido", "+ %d misiones más",
    },
    ruRU = {
        "Предметы заданий", "Все известные задания сданы", "Излишек в сумках",
        "Оставить для сдачи", "Пока оставить", "Возможны другие применения", "Нет точных данных · оставить",
        "В сумках %d", "В сумках %d · оставить %d · лишних %d",
        "%s · сдано", "%s · активно", "%s · требуется %d", "%s · не сдано",
        "%s · повторяемое", "%s · статус неизвестен", "Ещё заданий · %d",
    },
}
local tables = {}
for code, row in pairs(rows) do
    tables[code] = {}
    for i, key in ipairs(keys) do tables[code][key] = row[i] end
end
ns.L = Sendit.Locale.New(tables)
