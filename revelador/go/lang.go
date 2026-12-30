package main

import (
	"fmt"
	"os"
	"runtime"
	"strings"
)

var lang = func() string {
	l := os.Getenv("LC_ALL") + " " + os.Getenv("LC_MESSAGES") + " " + os.Getenv("LANG")
	if runtime.GOOS == "darwin" {
		if x := run("defaults", "read", "-g", "AppleLocale"); x != "" {
			l = x
		}
	}
	l = strings.TrimSpace(l)
	for _, k := range []string{"es", "fr", "de", "ru"} {
		if strings.HasPrefix(l, k) {
			return k
		}
	}
	return "en"
}()

var texts = map[string]map[string]string{
	"es": {
		"comment":  "Revela las fotos de OnlyFarms mientras juegas",
		"notfound": "No encuentro el addon. Instala OnlyFarms primero.",
		"ask":      "Si ya lo tienes, arrastra aquí la carpeta World of Warcraft y pulsa Intro:",
		"notit":    "En esa carpeta no está el addon.",
		"shortcut": "He creado el acceso «OnlyFarms». Úsalo a partir de ahora.",
		"running":  "Revelador de OnlyFarms en marcha. Deja esta ventana abierta mientras juegas.\nSe cierra solo diez minutos después de salir del juego.\nAddon: %s\n",
		"photo":    "Foto de las %s revelada.",
		"bad":      "No se pudo leer %s",
		"write":    "No puedo escribir en la carpeta del addon: %v",
		"replaced": "He cerrado el revelador que ya estaba abierto.",
		"bye":      "El juego está cerrado. Hasta luego.",
	},
	"en": {
		"comment":  "Develops OnlyFarms photos while you play",
		"notfound": "I can't find the addon. Install OnlyFarms first.",
		"ask":      "If you already have it, drag the World of Warcraft folder here and press Enter:",
		"notit":    "The addon is not in that folder.",
		"shortcut": "I created the “OnlyFarms” shortcut. Use it from now on.",
		"running":  "The OnlyFarms darkroom is running. Keep this window open while you play.\nIt closes by itself ten minutes after you leave the game.\nAddon: %s\n",
		"photo":    "Photo from %s developed.",
		"bad":      "Could not read %s",
		"write":    "I can't write to the addon folder: %v",
		"replaced": "I closed the darkroom that was already open.",
		"bye":      "The game is closed. See you later.",
	},
	"fr": {
		"comment":  "Développe les photos OnlyFarms pendant que tu joues",
		"notfound": "Addon introuvable. Installe d'abord OnlyFarms.",
		"ask":      "Si tu l'as déjà, glisse ici le dossier World of Warcraft et appuie sur Entrée :",
		"notit":    "L'addon n'est pas dans ce dossier.",
		"shortcut": "Raccourci « OnlyFarms » créé. Utilise-le désormais.",
		"running":  "Le labo photo OnlyFarms tourne. Garde cette fenêtre ouverte pendant que tu joues.\nIl se ferme tout seul dix minutes après la fin du jeu.\nAddon : %s\n",
		"photo":    "Photo de %s développée.",
		"bad":      "Impossible de lire %s",
		"write":    "Impossible d'écrire dans le dossier de l'addon : %v",
		"replaced": "J'ai fermé le labo photo déjà ouvert.",
		"bye":      "Le jeu est fermé. À bientôt.",
	},
	"de": {
		"comment":  "Entwickelt OnlyFarms-Fotos, während du spielst",
		"notfound": "Addon nicht gefunden. Installiere zuerst OnlyFarms.",
		"ask":      "Falls du es schon hast, zieh den Ordner World of Warcraft hierher und drücke Enter:",
		"notit":    "In diesem Ordner ist das Addon nicht.",
		"shortcut": "Verknüpfung „OnlyFarms“ erstellt. Nutze sie ab jetzt.",
		"running":  "Die OnlyFarms-Dunkelkammer läuft. Lass dieses Fenster beim Spielen offen.\nSie schließt sich zehn Minuten nach Spielende von selbst.\nAddon: %s\n",
		"photo":    "Foto von %s entwickelt.",
		"bad":      "%s konnte nicht gelesen werden",
		"write":    "Kein Schreibzugriff auf den Addon-Ordner: %v",
		"replaced": "Die bereits offene Dunkelkammer wurde geschlossen.",
		"bye":      "Das Spiel ist beendet. Bis bald.",
	},
	"ru": {
		"comment":  "Проявляет фото OnlyFarms, пока вы играете",
		"notfound": "Аддон не найден. Сначала установите OnlyFarms.",
		"ask":      "Если он уже установлен, перетащите сюда папку World of Warcraft и нажмите Enter:",
		"notit":    "В этой папке нет аддона.",
		"shortcut": "Создан ярлык «OnlyFarms». Дальше используйте его.",
		"running":  "Фотолаборатория OnlyFarms работает. Не закрывайте это окно во время игры.\nОна закроется сама через десять минут после выхода из игры.\nАддон: %s\n",
		"photo":    "Фото от %s проявлено.",
		"bad":      "Не удалось прочитать %s",
		"write":    "Нет доступа к папке аддона: %v",
		"replaced": "Уже открытая фотолаборатория закрыта.",
		"bye":      "Игра закрыта. До встречи.",
	},
}

func msg(k string) string    { return texts[lang][k] }
func say(k string, a ...any) { fmt.Println(fmt.Sprintf(msg(k), a...)) }
