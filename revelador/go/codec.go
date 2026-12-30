// Mismo codec que Revelador.ps1 y Codec.lua. Si cambia uno, cambian los tres.
package main

import (
	"encoding/base64"
	"errors"
	"fmt"
	"image"
	_ "image/jpeg"
	_ "image/png"
	"math"
	"os"
	"strings"
)

var zz = [64]int{0, 1, 8, 16, 9, 2, 3, 10, 17, 24, 32, 25, 18, 11, 4, 5, 12, 19, 26, 33, 40, 48, 41, 34, 27, 20, 13, 6, 7, 14, 21, 28, 35, 42, 49, 56, 57, 50, 43, 36, 29, 22, 15, 23, 30, 37, 44, 51, 58, 59, 52, 45, 38, 31, 39, 46, 53, 60, 61, 54, 47, 55, 62, 63}
var qy = [64]int{16, 11, 10, 16, 24, 40, 51, 61, 12, 12, 14, 19, 26, 58, 60, 55, 14, 13, 16, 24, 40, 57, 69, 56, 14, 17, 22, 29, 51, 87, 80, 62, 18, 22, 37, 56, 68, 109, 103, 77, 24, 35, 55, 64, 81, 104, 113, 92, 49, 64, 78, 87, 103, 121, 120, 101, 72, 92, 95, 98, 112, 100, 103, 99}
var qc = [64]int{17, 18, 24, 47, 99, 99, 99, 99, 18, 21, 26, 66, 99, 99, 99, 99, 24, 26, 56, 99, 99, 99, 99, 99, 47, 66, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99}
var cosines [8][8]float64

const b64 = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
const side, maxBytes = 512, 48000

func init() {
	for u := 0; u < 8; u++ {
		k := 0.5
		if u == 0 {
			k = math.Sqrt(0.5) / 2
		}
		for x := 0; x < 8; x++ {
			cosines[u][x] = k * math.Cos(float64((2*x+1)*u)*math.Pi/16)
		}
	}
}

// Codificador aritmético binario adaptativo.
type encoder struct {
	low     uint64
	rng     uint32
	cache   byte
	pending int
	out     []byte
	p       [6000]int
}

func newEncoder() *encoder {
	e := &encoder{rng: 0xFFFFFFFF, pending: 1}
	for i := range e.p {
		e.p[i] = 1024
	}
	return e
}
func (e *encoder) shift() {
	if e.low < 0xFF000000 || e.low >= 0x100000000 {
		carry, t := byte(e.low>>32), e.cache
		for {
			e.out = append(e.out, t+carry)
			t = 255
			e.pending--
			if e.pending <= 0 {
				break
			}
		}
		e.cache = byte(e.low >> 24)
	}
	e.pending++
	e.low = (e.low & 0xFFFFFF) << 8
}
func (e *encoder) norm() {
	for e.rng < 0x1000000 {
		e.rng <<= 8
		e.shift()
	}
}
func (e *encoder) bit(i, b int) {
	bound := (e.rng >> 11) * uint32(e.p[i])
	if b == 0 {
		e.rng = bound
		e.p[i] += (2048 - e.p[i]) / 16
	} else {
		e.low += uint64(bound)
		e.rng -= bound
		e.p[i] -= e.p[i] / 16
	}
	e.norm()
}
func (e *encoder) raw(b int) {
	h := e.rng >> 1
	if b == 0 {
		e.rng = h
	} else {
		e.low += uint64(h)
		e.rng -= h
	}
	e.norm()
}
func (e *encoder) mag(base, v int) {
	m, nb := abs(v), 0
	for m>>(nb+1) > 0 {
		nb++
	}
	for i := 0; i < nb; i++ {
		e.bit(base+i, 1)
	}
	if nb < 13 {
		e.bit(base+nb, 0)
	}
	for i := nb - 1; i >= 0; i-- {
		b := (m >> i) & 1
		if i == nb-1 {
			e.bit(base+14+nb, b)
		} else {
			e.raw(b)
		}
	}
	e.raw(b2i(v < 0))
}
func (e *encoder) end() []byte {
	for i := 0; i < 5; i++ {
		e.shift()
	}
	for len(e.out) > 0 && e.out[len(e.out)-1] == 0 {
		e.out = e.out[:len(e.out)-1]
	}
	return e.out
}

func abs(v int) int {
	if v < 0 {
		return -v
	}
	return v
}
func b2i(b bool) int {
	if b {
		return 1
	}
	return 0
}
func cls(n int) int {
	if n == 0 {
		return 0
	} else if n < 3 {
		return 1
	}
	return 2
}

type plane struct {
	f         []float64
	z         []int
	bw, bh, t int
}

func dct(d []float64, w, h, t int) *plane {
	p := &plane{bw: w / 8, bh: h / 8, t: t, f: make([]float64, w*h), z: make([]int, w*h)}
	var m [64]float64
	for b := 0; b < p.bw*p.bh; b++ {
		X, Y := b%p.bw*8, b/p.bw*8
		for y := 0; y < 8; y++ {
			for u := 0; u < 8; u++ {
				s := 0.0
				for x := 0; x < 8; x++ {
					s += cosines[u][x] * d[(Y+y)*w+X+x]
				}
				m[y*8+u] = s
			}
		}
		for u := 0; u < 8; u++ {
			for v := 0; v < 8; v++ {
				s := 0.0
				for y := 0; y < 8; y++ {
					s += cosines[v][y] * m[y*8+u]
				}
				p.f[b*64+v*8+u] = s
			}
		}
	}
	return p
}

func (p *plane) quant(q int) {
	T := &qy
	if p.t == 1 {
		T = &qc
	}
	var S [64]float64
	for i := range S {
		S[i] = math.Max(1, math.Floor(float64(T[i]*q)/50+0.5))
	}
	for i := 0; i < len(p.z); i += 64 {
		for k := 0; k < 64; k++ {
			v, r := p.f[i+zz[k]]/S[zz[k]], 0.5
			if k > 0 {
				r = 0.4
			}
			a := int(math.Floor(math.Abs(v) + r))
			if v < 0 {
				a = -a
			}
			p.z[i+k] = a
		}
	}
}

func entropy(P []*plane, q, n int) []byte {
	e := newEncoder()
	for _, p := range P {
		bw, z, res := p.bw, p.z, make([]int, p.bw*p.bh)
		for b := range res {
			L, T := b%bw > 0, b >= bw
			l, t, rl, rt, pr := 0, 0, 0, 0, 0
			if L {
				l, rl = z[(b-1)*64], res[b-1]
			}
			if T {
				t, rt = z[(b-bw)*64], res[b-bw]
			}
			switch {
			case L && T:
				pr = (l + t) >> 1
			case L:
				pr = l
			default:
				pr = t
			}
			v, c := z[b*64]-pr, p.t*3+cls(rl+rt)
			res[b] = abs(v)
			e.bit(c, b2i(v != 0))
			if v != 0 {
				e.mag(100+c*32, v)
			}
		}
	}
	for pi := 0; pi < 2; pi++ {
		a, zb, bits := 1, 5, 3
		if pi == 1 {
			a, zb, bits = 6, 63, 6
		}
		for _, p := range P {
			bw, z, last := p.bw, p.z, make([]int, p.bw*p.bh)
			for b := range last {
				L, T := b%bw > 0, b >= bw
				o, n := b*64, 0
				ol, ot := o-64, o-bw*64
				for k := zb; k >= a; k-- {
					if z[o+k] != 0 {
						n = k - a + 1
						break
					}
				}
				last[b] = n
				lc := b2i(L && last[max(0, b-1)] > 0) + b2i(T && last[max(0, b-bw)] > 0)
				LB, node := 4000+((p.t*2+pi)*3+lc)*64, 1
				for i := bits - 1; i >= 0; i-- {
					bt := (n >> i) & 1
					e.bit(LB+node, bt)
					node = node*2 + bt
				}
				prev := 0
				for j := 1; j <= n; j++ {
					k := a + j - 1
					v, near := z[o+k], 2*prev
					if L {
						near += abs(z[ol+k])
					}
					if T {
						near += abs(z[ot+k])
					}
					c, band := cls(near), 3
					if k < 3 {
						band = 0
					} else if k < 10 {
						band = 1
					} else if k < 25 {
						band = 2
					}
					if j < n {
						e.bit(1000+(p.t*64+k)*3+c, b2i(v != 0))
					}
					if v != 0 {
						e.mag(2000+((p.t*4+band)*3+c)*32, v)
					}
					prev = abs(v)
				}
			}
		}
	}
	return append([]byte{1, byte(q), byte(n / 8), byte(n / 8)}, e.end()...)
}

// Busca la mejor calidad que cabe en limit bytes.
func encode(rgb []byte, N, limit int) []byte {
	n := N / 2
	Y, U, V := make([]float64, N*N), make([]float64, n*n), make([]float64, n*n)
	for y := 0; y < N; y++ {
		for x := 0; x < N; x++ {
			i, c := y*N+x, (y>>1)*n+(x>>1)
			r, g, b := float64(rgb[i*3]), float64(rgb[i*3+1]), float64(rgb[i*3+2])
			Y[i] = .299*r + .587*g + .114*b - 128
			U[c] += (-.168736*r - .331264*g + .5*b) / 4
			V[c] += (.5*r - .418688*g - .081312*b) / 4
		}
	}
	P := []*plane{dct(Y, N, N, 0), dct(U, n, n, 1), dct(V, n, n, 1)}
	lo, hi := 1, 255
	var best []byte
	for lo <= hi {
		q := (lo + hi) >> 1
		for _, p := range P {
			p.quant(q)
		}
		by := entropy(P, q, N)
		if len(by) <= limit || q == 255 {
			best, hi = by, q-1
		} else {
			lo = q + 1
		}
	}
	return best
}

// Miniatura de n x n colores de 12 bits, dos letras por color.
func thumb(rgb []byte, N, n int) string {
	var s strings.Builder
	k := N / n
	for ty := 0; ty < n; ty++ {
		for tx := 0; tx < n; tx++ {
			var a [3]float64
			for y := ty * k; y < (ty+1)*k; y++ {
				for x := tx * k; x < (tx+1)*k; x++ {
					for c := 0; c < 3; c++ {
						a[c] += float64(rgb[(y*N+x)*3+c])
					}
				}
			}
			v := 0
			for c := 0; c < 3; c++ {
				v = v*16 + int(math.Floor(a[c]/float64(k*k)/17+0.5))
			}
			s.WriteByte(b64[v>>6])
			s.WriteByte(b64[v&63])
		}
	}
	return s.String()
}

func lanczos(x float64) float64 {
	if x == 0 {
		return 1
	}
	if x <= -3 || x >= 3 {
		return 0
	}
	x *= math.Pi
	return 3 * math.Sin(x) * math.Sin(x/3) / (x * x)
}

// Captura en memoria, tres bytes por punto.
type shot struct {
	px   []byte
	w, h int
}

// Reduce un cuadrado de la captura a N x N con filtro Lanczos.
func (s *shot) resize(x0, y0, size, N int) []byte {
	sc := float64(size) / float64(N)
	f := math.Max(1, sc)
	sup := 3 * f
	st, w := make([]int, N), make([][]float64, N)
	for i := range w {
		c := (float64(i) + .5) * sc
		a, b := max(0, int(math.Floor(c-sup))), min(size-1, int(math.Ceil(c+sup)))
		st[i], w[i] = a, make([]float64, b-a+1)
		t := 0.0
		for j := range w[i] {
			w[i][j] = lanczos((float64(a+j) + .5 - c) / f)
			t += w[i][j]
		}
		for j := range w[i] {
			w[i][j] /= t
		}
	}
	m := make([]float64, size*N*3)
	for y := 0; y < size; y++ {
		for i := 0; i < N; i++ {
			for c := 0; c < 3; c++ {
				v, o := 0.0, ((y0+y)*s.w+x0+st[i])*3+c
				for j, k := range w[i] {
					v += k * float64(s.px[o+j*3])
				}
				m[(y*N+i)*3+c] = v
			}
		}
	}
	r := make([]byte, N*N*3)
	for i := 0; i < N; i++ {
		for x := 0; x < N; x++ {
			for c := 0; c < 3; c++ {
				v := 0.0
				for j, k := range w[i] {
					v += k * m[((st[i]+j)*N+x)*3+c]
				}
				r[(i*N+x)*3+c] = byte(math.Max(0, math.Min(255, math.RoundToEven(v))))
			}
		}
	}
	return r
}

// Lee la marca que deja la cámara del addon. Devuelve "" si no la hay.
func (s *shot) mark() string {
	u := float64(s.h) / 64
	if float64(s.w) < u*8 {
		return ""
	}
	var R [7]int
	for r := 0; r < 7; r++ {
		for k := 0; k < 8; k++ {
			sum, n := 0.0, 0
			for y := int((float64(r) + .3) * u); float64(y) < (float64(r)+.7)*u; y++ {
				for x := int((float64(k) + .3) * u); float64(x) < (float64(k)+.7)*u; x++ {
					i := (y*s.w + x) * 3
					sum += float64(s.px[i]) + float64(s.px[i+1]) + float64(s.px[i+2])
					n += 3
				}
			}
			sum /= float64(max(1, n))
			if sum > 95 && sum < 160 {
				return ""
			}
			R[r] = R[r]*2 + b2i(sum >= 160)
		}
	}
	if R[0] != 178 || R[6] != 77 || R[5] != (R[1]*3+R[2]*5+R[3]*7+R[4]*11+90)%256 {
		return ""
	}
	return fmt.Sprintf("%02x%02x%02x%02x", R[1], R[2], R[3], R[4])
}

func tga(rgb []byte, N int) []byte {
	t := make([]byte, 18+N*N*4)
	t[2], t[12], t[13], t[14], t[15], t[16], t[17] = 2, byte(N), byte(N>>8), byte(N), byte(N>>8), 32, 8
	for y := 0; y < N; y++ {
		for x := 0; x < N; x++ {
			o, i := 18+((N-1-y)*N+x)*4, (y*N+x)*3
			t[o], t[o+1], t[o+2], t[o+3] = rgb[i+2], rgb[i+1], rgb[i], 255
		}
	}
	return t
}

func load(path string) (*shot, error) {
	f, err := os.Open(path)
	if err != nil {
		return nil, err
	}
	defer f.Close()
	if c, _, err := image.DecodeConfig(f); err != nil {
		return nil, err
	} else if c.Width > 16384 || c.Height > 16384 || c.Width < 1 || c.Height < 1 {
		return nil, errors.New("tamaño")
	}
	if _, err := f.Seek(0, 0); err != nil {
		return nil, err
	}
	im, _, err := image.Decode(f)
	if err != nil {
		return nil, err
	}
	b := im.Bounds()
	s := &shot{w: b.Dx(), h: b.Dy(), px: make([]byte, b.Dx()*b.Dy()*3)}
	i := 0
	for y := b.Min.Y; y < b.Max.Y; y++ {
		for x := b.Min.X; x < b.Max.X; x++ {
			r, g, bl, _ := im.At(x, y).RGBA()
			s.px[i], s.px[i+1], s.px[i+2] = byte(r>>8), byte(g>>8), byte(bl>>8)
			i += 3
		}
	}
	return s, nil
}

// Devuelve marca, código e imagen; marca vacía si no es una foto de OnlyFarms.
func reveal(path string) (id, code string, picture []byte, err error) {
	s, err := load(path)
	if err != nil {
		return
	}
	id = s.mark()
	if id == "" {
		return
	}
	x0 := max((s.w-s.h)/2, s.h/8+1)
	size := min(s.h, s.w-x0)
	if size < 256 {
		return "", "", nil, nil
	}
	rgb := s.resize(x0, (s.h-size)/2, size, side)
	code = "OF2:" + id + ":" + thumb(rgb, side, 8) + ":" + base64.RawStdEncoding.EncodeToString(encode(rgb, side, maxBytes))
	return id, code, tga(rgb, side), nil
}
