// Revelador de OnlyFarms para macOS y Linux.
// Mira la carpeta Screenshots, convierte las fotos hechas con la cámara del addon y las deja en el carrete.
// Solo escribe en la carpeta del addon (Carrete.lua, Latido.lua y las imágenes img/carreteNN.tga), crea un
// acceso para abrirlo y apunta la ruta del juego a su lado. No usa internet ni toca el juego.
package main

import (
	"fmt"
	"os"
	"os/signal"
	"path/filepath"
	"regexp"
	"sort"
	"strconv"
	"strings"
	"syscall"
	"time"
)

const slots, listed = 16, 12

type photo struct {
	t    int64
	code string
}

type reel struct {
	dir     string
	warned  bool
	stamp   time.Time // fecha y contenido de Carrete.lua al escribirlo
	text    string
	seen    map[string]bool
	tries   map[string]int
	photos  map[string]photo
	slot    map[string]int // hueco de imagen de cada foto, de 1 a 16
	changed bool
}

func (r *reel) reset() {
	r.seen, r.tries, r.photos, r.changed = map[string]bool{}, map[string]int{}, map[string]photo{}, true
}

// Escribe primero en un archivo aparte para que el juego nunca lea uno a medias.
func (r *reel) save(name string, data []byte) error {
	file := filepath.Join(r.dir, filepath.FromSlash(name))
	err := os.WriteFile(file+".tmp", data, 0o644)
	if err == nil {
		err = os.Rename(file+".tmp", file)
	}
	if err != nil && !r.warned {
		say("write", err)
	}
	r.warned = err != nil
	return err
}
func (r *reel) beat(n int64) {
	_ = r.save("Latido.lua", []byte(fmt.Sprintf("local _, OF = ...\nOF.Latido = %d\nOF.RevVersion = 2\n", n)))
}
func (r *reel) mtime() time.Time {
	if st, err := os.Stat(filepath.Join(r.dir, "Carrete.lua")); err == nil {
		return st.ModTime()
	}
	return time.Time{}
}

// Cada foto conserva su hueco entre una sesión y otra.
func (r *reel) loadSlots() {
	r.slot = map[string]int{}
	b, _ := os.ReadFile(filepath.Join(r.dir, "Carrete.lua"))
	for _, m := range regexp.MustCompile(`s = "(\w{8})", i = (\d+)`).FindAllStringSubmatch(string(b), -1) {
		if n, _ := strconv.Atoi(m[2]); n >= 1 && n <= slots {
			r.slot[m[1]] = n
		}
	}
}
func (r *reel) slotFor(id string) int {
	if n := r.slot[id]; n > 0 {
		return n
	}
	used := map[int]bool{}
	for _, n := range r.slot {
		used[n] = true
	}
	for n := 1; n <= slots; n++ {
		if !used[n] {
			r.slot[id] = n
			return n
		}
	}
	old := "" // sin huecos: se reutiliza el de la foto más antigua
	for k := range r.slot {
		if old == "" || r.photos[k].t < r.photos[old].t || (r.photos[k].t == r.photos[old].t && k < old) {
			old = k
		}
	}
	n := r.slot[old]
	delete(r.slot, old)
	delete(r.photos, old)
	r.slot[id] = n
	return n
}

func (r *reel) scan(dir string) {
	type file struct {
		name string
		size int64
		t    time.Time
	}
	var list []file
	entries, _ := os.ReadDir(dir)
	for _, e := range entries {
		switch strings.ToLower(filepath.Ext(e.Name())) {
		case ".jpg", ".jpeg", ".png":
			if st, err := e.Info(); err == nil && st.Mode().IsRegular() && time.Since(st.ModTime()) > time.Second {
				list = append(list, file{e.Name(), st.Size(), st.ModTime()})
			}
		}
	}
	sort.Slice(list, func(i, j int) bool { return list[i].t.After(list[j].t) })
	if len(list) > 30 {
		list = list[:30]
	}
	for _, f := range list {
		k := fmt.Sprint(f.name, f.size)
		if r.seen[k] {
			continue
		}
		id, code, pic, err := reveal(filepath.Join(dir, f.name))
		if err != nil { // puede que el juego aún la esté guardando
			if r.tries[k]++; r.tries[k] < 5 {
				continue
			}
			say("bad", f.name)
		}
		r.seen[k] = true
		if id != "" && err == nil {
			n := r.slotFor(id)
			if r.save(fmt.Sprintf("img/carrete%02d.tga", n), pic) != nil {
				delete(r.seen, k)
				continue
			}
			r.photos[id] = photo{f.t.Unix(), code}
			r.changed = true
			say("photo", f.t.Format("15:04:05"))
		}
		r.beat(time.Now().Unix())
	}
}

func (r *reel) write() {
	ids := make([]string, 0, len(r.photos))
	for k := range r.photos {
		ids = append(ids, k)
	}
	sort.Slice(ids, func(i, j int) bool {
		a, b := r.photos[ids[i]], r.photos[ids[j]]
		return a.t > b.t || (a.t == b.t && ids[i] < ids[j])
	})
	if len(ids) > listed {
		ids = ids[:listed]
	}
	var s strings.Builder
	s.WriteString("local _, OF = ...\nOF.Reel = {\n")
	for _, k := range ids {
		fmt.Fprintf(&s, "{ s = \"%s\", i = %d, t = %d, c = \"%s\" },\n", k, r.slot[k], r.photos[k].t, r.photos[k].code)
	}
	s.WriteString("}\n")
	if r.save("Carrete.lua", []byte(s.String())) == nil {
		r.changed, r.stamp, r.text = false, r.mtime(), s.String()
	}
}

// Si ya había un revelador abierto, este lo sustituye.
func single() *os.File {
	f, err := os.OpenFile(filepath.Join(os.TempDir(), fmt.Sprintf("onlyfarms-revelador-%d.lock", os.Getuid())), os.O_RDWR|os.O_CREATE, 0o600)
	if err != nil {
		return nil
	}
	lock := func() bool { return syscall.Flock(int(f.Fd()), syscall.LOCK_EX|syscall.LOCK_NB) == nil }
	if !lock() {
		b := make([]byte, 20)
		n, _ := f.ReadAt(b, 0)
		pid, _ := strconv.Atoi(strings.TrimSpace(string(b[:n])))
		// Solo se cierra si ese proceso es de verdad un revelador.
		if pid > 1 && strings.Contains(strings.ToLower(run("ps", "-p", strconv.Itoa(pid), "-o", "args=")), "revelador") {
			_ = syscall.Kill(pid, syscall.SIGTERM)
		}
		ok := false
		for i := 0; i < 50 && !ok; i++ {
			time.Sleep(100 * time.Millisecond)
			ok = lock()
		}
		if !ok {
			os.Exit(1)
		}
		say("replaced")
	}
	_ = f.Truncate(0)
	_, _ = f.WriteAt([]byte(strconv.Itoa(os.Getpid())), 0)
	return f
}

func main() {
	if len(os.Args) == 3 && os.Args[1] == "-codigo" { // para pruebas: muestra el código de una captura
		id, code, _, err := reveal(os.Args[2])
		if err != nil || id == "" {
			fmt.Println("null")
			os.Exit(2)
		}
		fmt.Println(code)
		return
	}
	exe, err := os.Executable()
	if err == nil {
		if x, e := filepath.EvalSymlinks(exe); e == nil {
			exe = x
		}
	}
	here := filepath.Dir(exe)
	dir := findAddon(here)
	if dir == "" {
		os.Exit(1)
	}
	lock := single()
	defer lock.Close()
	shortcut(exe, here)

	r := &reel{dir: dir}
	r.reset()
	r.loadSlots()
	stop := make(chan os.Signal, 1)
	signal.Notify(stop, os.Interrupt, syscall.SIGTERM, syscall.SIGHUP)
	fmt.Println()
	say("running", dir)
	defer r.beat(0)

	shots := filepath.Join(dir, "..", "..", "..", "Screenshots")
	begun, played := time.Now(), time.Time{}
	idle := 10 * time.Minute
	if d, err := time.ParseDuration(os.Getenv("OF_CIERRE")); err == nil { // para pruebas
		idle = d
	}
	for time.Since(begun) < 12*time.Hour {
		r.beat(time.Now().Unix())
		// Si el addon se reinstala, el carrete vuelve a estar vacío: hay que rellenarlo.
		if t := r.mtime(); !r.stamp.IsZero() && !t.IsZero() && !t.Equal(r.stamp) {
			b, err := os.ReadFile(filepath.Join(dir, "Carrete.lua"))
			if err == nil && string(b) != r.text {
				r.reset()
			}
			r.stamp = t
		}
		r.scan(shots)
		if r.changed {
			r.write()
		}
		if gameRunning() {
			played = time.Now()
		} else if !played.IsZero() && time.Since(played) > idle {
			say("bye")
			return
		}
		select {
		case <-stop:
			return
		case <-time.After(2 * time.Second):
		}
	}
}
