package main

import (
	"bufio"
	"os"
	"os/exec"
	"path/filepath"
	"regexp"
	"runtime"
	"strings"
)

const addonDir = "_forever_/Interface/AddOns/OnlyFarms"

func isAddon(d string) bool {
	st, err := os.Stat(filepath.Join(d, "OnlyFarms.toc"))
	return err == nil && !st.IsDir()
}

// Acepta la carpeta del addon, la de AddOns, la de Forever o la de World of Warcraft.
func fromPath(p string) string {
	p = strings.TrimSpace(p)
	if len(p) > 1 && (p[0] == '"' || p[0] == '\'') && p[len(p)-1] == p[0] {
		p = p[1 : len(p)-1]
	} else if runtime.GOOS != "windows" { // al arrastrar una carpeta, el terminal escapa los espacios
		p = regexp.MustCompile(`\\(.)`).ReplaceAllString(p, "$1")
	}
	if h, err := os.UserHomeDir(); err == nil && strings.HasPrefix(p, "~/") {
		p = filepath.Join(h, p[2:])
	}
	if p == "" {
		return ""
	}
	for _, sub := range []string{"", "OnlyFarms", "Interface/AddOns/OnlyFarms", addonDir} {
		if d := filepath.Join(p, sub); isAddon(d) {
			return d
		}
	}
	return ""
}

func candidates() []string {
	home, _ := os.UserHomeDir()
	if runtime.GOOS == "darwin" {
		return []string{"/Applications/World of Warcraft", home + "/Applications/World of Warcraft", home + "/World of Warcraft", "/Volumes/*/World of Warcraft", "/Volumes/*/Applications/World of Warcraft"}
	}
	// Linux: el juego vive dentro del disco C: de Wine, Proton, Lutris, Bottles, etc.
	roots := []string{home + "/.wine", home + "/Games/*", home + "/Games/*/*", home + "/.local/share/lutris/runners/*",
		home + "/.steam/steam/steamapps/compatdata/*/pfx", home + "/.local/share/Steam/steamapps/compatdata/*/pfx",
		home + "/.var/app/com.valvesoftware.Steam/.local/share/Steam/steamapps/compatdata/*/pfx",
		home + "/.local/share/bottles/bottles/*", home + "/.var/app/com.usebottles.bottles/data/bottles/bottles/*",
		home + "/Faugus/*", home + "/.PlayOnLinux/wineprefix/*", home + "/PortProton/data/prefixes/*"}
	var out []string
	for _, r := range roots {
		for _, p := range []string{"Program Files (x86)", "Program Files", "", "Games"} {
			out = append(out, filepath.Join(r, "drive_c", p, "World of Warcraft"))
		}
	}
	return append(out, home+"/World of Warcraft", home+"/Games/World of Warcraft", "/mnt/*/World of Warcraft", "/mnt/*/*/World of Warcraft", "/run/media/*/*/World of Warcraft", "/media/*/*/World of Warcraft")
}

func findAddon(here string) string {
	note := filepath.Join(here, "ruta.txt")
	if b, err := os.ReadFile(note); err == nil {
		if d := fromPath(string(b)); d != "" {
			return d
		}
	}
	if d := fromPath(os.Getenv("OF_ADDON")); d != "" {
		return d
	}
	for _, p := range []string{here, filepath.Dir(here)} {
		if isAddon(p) {
			return p
		}
	}
	best, when := "", int64(0) // si hay varias instalaciones, la usada más recientemente
	for _, c := range candidates() {
		m, _ := filepath.Glob(filepath.Join(c, addonDir))
		for _, d := range m {
			if !isAddon(d) {
				continue
			}
			t := int64(1)
			if st, err := os.Stat(filepath.Join(d, "..", "..", "..", "Screenshots")); err == nil {
				t = st.ModTime().Unix()
			}
			if t > when {
				best, when = d, t
			}
		}
	}
	if best != "" {
		return best
	}
	say("notfound")
	in := bufio.NewReader(os.Stdin)
	for i := 0; i < 5; i++ {
		say("ask")
		line, err := in.ReadString('\n')
		if d := fromPath(line); d != "" {
			_ = os.WriteFile(note, []byte(d), 0o644)
			return d
		}
		if err != nil {
			return ""
		}
		say("notit")
	}
	return ""
}

func run(name string, args ...string) string {
	b, _ := exec.Command(name, args...).Output()
	return string(b)
}

var game = regexp.MustCompile(`(?im)(World of Warcraft[^\n]*\.app/Contents/MacOS/|(^|[\\/ ])Wow[A-Za-z]*(-[A-Za-z0-9]+)?\.exe)`)
var notGame = regexp.MustCompile(`(?i)WowUp|World of Warcraft Launcher`)

func gameRunning() bool {
	for _, l := range strings.Split(run("ps", "-axo", "args="), "\n") {
		if game.MatchString(l) && !notGame.MatchString(l) {
			return true
		}
	}
	return false
}

func desktop() string {
	home, err := os.UserHomeDir()
	if err != nil {
		return ""
	}
	d := filepath.Join(home, "Desktop")
	if runtime.GOOS == "linux" {
		if x := strings.TrimSpace(run("xdg-user-dir", "DESKTOP")); x != "" && x != home {
			d = x
		}
	}
	if st, err := os.Stat(d); err != nil || !st.IsDir() {
		return ""
	}
	return d
}

func writeIfNew(path, text string) bool {
	if b, err := os.ReadFile(path); err == nil && string(b) == text {
		return false
	}
	if os.WriteFile(path, []byte(text), 0o755) != nil {
		return false
	}
	return os.Chmod(path, 0o755) == nil
}

func shQuote(s string) string { return "'" + strings.ReplaceAll(s, "'", `'\''`) + "'" }

func shortcut(exe, here string) {
	if runtime.GOOS == "darwin" {
		if d := desktop(); d != "" && writeIfNew(filepath.Join(d, "OnlyFarms.command"), "#!/bin/sh\nexec "+shQuote(exe)+"\n") {
			say("shortcut")
		}
		return
	}
	// En .desktop se escapan comillas, barras, dólar y acento grave; el % se duplica.
	esc := strings.NewReplacer(`\`, `\\\\`, `"`, `\\"`, "`", "\\\\`", `$`, `\\$`, `%`, `%%`).Replace(exe)
	entry := "[Desktop Entry]\nType=Application\nName=OnlyFarms\nComment=" + msg("comment") + "\nExec=\"" + esc + "\"\nIcon=" + filepath.Join(here, "OnlyFarms.png") + "\nTerminal=true\nCategories=Game;\n"
	made := false
	if d := desktop(); d != "" {
		p := filepath.Join(d, "OnlyFarms.desktop")
		if writeIfNew(p, entry) {
			made = true
			_ = exec.Command("gio", "set", p, "metadata::trusted", "true").Run()
		}
	}
	if home, err := os.UserHomeDir(); err == nil {
		d := filepath.Join(home, ".local", "share", "applications")
		if os.MkdirAll(d, 0o755) == nil && writeIfNew(filepath.Join(d, "onlyfarms.desktop"), entry) {
			made = true
		}
	}
	if made {
		say("shortcut")
	}
}
