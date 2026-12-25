--[[
  WishTexts: the wishlist's and the item tooltip's texts in five languages, merged into ns.L by Locale.lua.
]]
local _, ns = ...
ns.wishTexts = {
    enUS = {
        dropsFrom = "Drops from: %s (%s)", dropsMore = "+ %d more sources",
        wishAdd = "Add to wishlist", wishRemove = "Remove from wishlist", wishCount = "%d wished",
        wishDropped = "Wishlist item dropped!", wishLooted = "Wishlist item is yours!",
        wishOpen = "Click: show it in Sendit Dungeons",
        optDropTip = "Sources in item tooltips",
        optDropTipHint = "Item tooltips everywhere name the bosses that drop the item; a star marks items on your wishlist.",
    },
    deDE = {
        dropsFrom = "Beute von: %s (%s)", dropsMore = "+ %d weitere Quellen",
        wishAdd = "Auf die Wunschliste", wishRemove = "Von der Wunschliste nehmen", wishCount = "%d gewünscht",
        wishDropped = "Wunsch-Item ist gefallen!", wishLooted = "Wunsch-Item gehört dir!",
        wishOpen = "Klick: in Sendit Dungeons zeigen",
        optDropTip = "Quellen in Item-Tooltips",
        optDropTipHint = "Item-Tooltips nennen überall die Bosse, die das Item fallen lassen; ein Stern markiert Items auf deiner Wunschliste.",
    },
    frFR = {
        dropsFrom = "Butin de : %s (%s)", dropsMore = "+ %d autres sources",
        wishAdd = "Ajouter à la liste de souhaits", wishRemove = "Retirer de la liste de souhaits", wishCount = "%d souhaités",
        wishDropped = "Objet souhaité tombé !", wishLooted = "Objet souhaité obtenu !",
        wishOpen = "Clic : l'afficher dans Sendit Dungeons",
        optDropTip = "Sources dans les infobulles d'objets",
        optDropTipHint = "Les infobulles d'objets nomment partout les boss qui les donnent ; une étoile marque les objets de votre liste de souhaits.",
    },
    esES = {
        dropsFrom = "Lo suelta: %s (%s)", dropsMore = "+ %d fuentes más",
        wishAdd = "Añadir a la lista de deseos", wishRemove = "Quitar de la lista de deseos", wishCount = "%d deseados",
        wishDropped = "¡Ha caído un objeto deseado!", wishLooted = "¡El objeto deseado es tuyo!",
        wishOpen = "Clic: mostrarlo en Sendit Dungeons",
        optDropTip = "Fuentes en las descripciones de objetos",
        optDropTipHint = "Las descripciones de objetos nombran en todas partes a los jefes que los sueltan; una estrella marca los objetos de tu lista de deseos.",
    },
    ruRU = {
        dropsFrom = "Добыча с: %s (%s)", dropsMore = "Ещё источников: %d",
        wishAdd = "В список желаний", wishRemove = "Убрать из списка желаний", wishCount = "Желанных: %d",
        wishDropped = "Выпал желанный предмет!", wishLooted = "Желанный предмет ваш!",
        wishOpen = "Щелчок: показать в Sendit Dungeons",
        optDropTip = "Источники в подсказках предметов",
        optDropTipHint = "Подсказки предметов везде называют боссов, с которых они падают; звезда отмечает предметы из вашего списка желаний.",
    },
}
