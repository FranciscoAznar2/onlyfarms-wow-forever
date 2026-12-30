package main

import (
	"image"
	"image/color"
	"image/png"
	"os"
	"path/filepath"
	"strings"
	"testing"
	"time"
)

func fake(t *testing.T) (root, addon string) {
	root = filepath.Join(t.TempDir(), "World of Warcraft")
	addon = filepath.Join(root, filepath.FromSlash(addonDir))
	for _, d := range []string{filepath.Join(addon, "img"), filepath.Join(root, "_forever_", "Screenshots")} {
		if err := os.MkdirAll(d, 0o755); err != nil {
			t.Fatal(err)
		}
	}
	os.WriteFile(filepath.Join(addon, "OnlyFarms.toc"), []byte("x"), 0o644)
	os.WriteFile(filepath.Join(addon, "Carrete.lua"), []byte("local _, OF = ...\nOF.Reel = {}\n"), 0o644)
	return
}

// Captura inventada con la marca que dibuja la cámara del addon.
func capture(t *testing.T, path string, b [4]int) {
	const w, h = 1280, 720
	im := image.NewRGBA(image.Rect(0, 0, w, h))
	for y := 0; y < h; y++ {
		for x := 0; x < w; x++ {
			im.Set(x, y, color.RGBA{byte(x / 5), byte(y / 3), byte((x ^ y) & 255), 255})
		}
	}
	rows := []int{178, b[0], b[1], b[2], b[3], (b[0]*3 + b[1]*5 + b[2]*7 + b[3]*11 + 90) % 256, 77}
	u := float64(h) / 64
	for y := 0; y < int(7*u); y++ {
		for x := 0; x < int(8*u); x++ {
			v := byte(255 * (rows[int(float64(y)/u)] >> (7 - int(float64(x)/u)) & 1))
			im.Set(x, y, color.RGBA{v, v, v, 255})
		}
	}
	f, err := os.Create(path)
	if err != nil {
		t.Fatal(err)
	}
	defer f.Close()
	if err := png.Encode(f, im); err != nil {
		t.Fatal(err)
	}
}

func TestRutas(t *testing.T) {
	root, addon := fake(t)
	esc := strings.ReplaceAll(root, " ", `\ `)
	for _, p := range []string{root, root + "/", " " + esc + " \n", `"` + root + `"`, "'" + root + "'", addon, filepath.Dir(addon), filepath.Join(root, "_forever_")} {
		want := addon
		if got := fromPath(p); p != filepath.Join(root, "_forever_") && got != want {
			t.Errorf("%q -> %q", p, got)
		}
	}
	if fromPath("") != "" || fromPath("/no/existe") != "" {
		t.Error("ruta falsa aceptada")
	}
}

func TestJuego(t *testing.T) {
	yes := []string{"/Applications/World of Warcraft/_forever_/World of Warcraft Forever.app/Contents/MacOS/World of Warcraft Forever", `C:\Program Files (x86)\World of Warcraft\_forever_\WowForever.exe -launch`, "/home/a/World of Warcraft/_forever_/Wow.exe", "Wow-64.exe"}
	no := []string{"/Applications/WowUp-CF.app/Contents/MacOS/WowUp-CF", "/Applications/World of Warcraft/World of Warcraft Launcher.app/Contents/MacOS/World of Warcraft Launcher", "WowUp.exe", "vim wow.txt", "/usr/bin/meow"}
	for _, l := range yes {
		if !game.MatchString(l) || notGame.MatchString(l) {
			t.Error("no detecta", l)
		}
	}
	for _, l := range no {
		if game.MatchString(l) && !notGame.MatchString(l) {
			t.Error("confunde", l)
		}
	}
}

func TestCarrete(t *testing.T) {
	root, addon := fake(t)
	shots := filepath.Join(root, "_forever_", "Screenshots")
	r := &reel{dir: addon}
	r.reset()
	r.loadSlots()
	for i := 0; i < 18; i++ { // más fotos que huecos
		p := filepath.Join(shots, "WoWScrnShot_"+string(rune('a'+i))+".png")
		capture(t, p, [4]int{i, 2, 3, 4})
		when := time.Now().Add(time.Duration(i-30) * time.Minute)
		os.Chtimes(p, when, when)
		if i%6 == 5 {
			r.scan(shots)
		}
	}
	os.WriteFile(filepath.Join(shots, "otra.jpg"), []byte("no soy una foto"), 0o644)
	r.write()
	b, _ := os.ReadFile(filepath.Join(addon, "Carrete.lua"))
	if n := strings.Count(string(b), "{ s ="); n != listed {
		t.Fatal("fotos en el carrete:", n)
	}
	if !strings.Contains(strings.SplitN(string(b), "\n", 4)[2], `"11020304"`) {
		t.Error("la más nueva no va primero")
	}
	used := map[int]bool{}
	for _, n := range r.slot {
		if used[n] || n < 1 || n > slots {
			t.Error("hueco repetido", n)
		}
		used[n] = true
	}
	r2 := &reel{dir: addon}
	r2.loadSlots()
	for k, n := range r2.slot {
		if r.slot[k] != n {
			t.Error("hueco cambiado", k)
		}
		if st, err := os.Stat(filepath.Join(addon, "img", "carrete"+string(rune('0'+n/10))+string(rune('0'+n%10))+".tga")); err != nil || st.Size() != 18+side*side*4 {
			t.Error("imagen", n, err)
		}
	}
}

func TestIdiomas(t *testing.T) {
	for l, m := range texts {
		for k, es := range texts["es"] {
			if strings.Count(m[k], "%") != strings.Count(es, "%") || m[k] == "" {
				t.Error(l, k)
			}
		}
	}
}
