# OnlyFarms - Revelador
# Mira la carpeta Screenshots, convierte las fotos hechas con la camara del addon y las deja en el carrete.
# Solo escribe en la carpeta del addon (Carrete.lua, Latido.lua y las imagenes img/carreteNN.tga) y crea un acceso en el escritorio. No usa internet.
$ErrorActionPreference = 'Stop'
# El revelador puede estar dentro de la carpeta del addon o en cualquier otra.
function Buscar-Addon {
    $aqui = $PSScriptRoot
    $lista = @($aqui)
    $nota = Join-Path $aqui 'ruta.txt'
    if (Test-Path -LiteralPath $nota) { $lista += ([IO.File]::ReadAllText($nota)).Trim() }
    if ($env:OF_ADDON) { $lista += $env:OF_ADDON }
    $wow = @()
    try { $wow += (Get-ItemProperty 'HKLM:\SOFTWARE\WOW6432Node\Blizzard Entertainment\World of Warcraft').InstallPath } catch { }
    $wow += 'C:\Program Files (x86)\World of Warcraft', 'C:\World of Warcraft', 'C:\Games\World of Warcraft', 'D:\World of Warcraft', 'D:\Games\World of Warcraft', 'E:\World of Warcraft'
    foreach ($w in $wow) {
        if (-not $w) { continue }
        $w = $w.TrimEnd('\') -replace '\\_[a-z_]+_$', ''
        $lista += [IO.Path]::Combine($w, '_forever_', 'Interface', 'AddOns', 'OnlyFarms')
    }
    # Join-Path falla con unidades que no existen; Combine y Exists, no.
    foreach ($d in $lista) { if ($d -and [IO.File]::Exists([IO.Path]::Combine($d, 'OnlyFarms.toc'))) { return $d } }
    Write-Host 'No encuentro el addon. Instala OnlyFarms primero.'
    Write-Host 'Si ya lo tienes, pega aqui la ruta de la carpeta Interface\AddOns\OnlyFarms y pulsa Intro:'
    $d = (Read-Host).Trim().Trim([char]34)
    if ($d -and [IO.File]::Exists([IO.Path]::Combine($d, 'OnlyFarms.toc'))) { [IO.File]::WriteAllText($nota, $d); return $d }
    Write-Host 'Esa carpeta no es la del addon.'
    Start-Sleep -Seconds 6
    exit 1
}
$dir = Buscar-Addon
$yoMismo = $PSCommandPath
$firma = (Get-Item -LiteralPath $yoMismo).LastWriteTimeUtc
$reinicia = $false
$shots = [IO.Path]::GetFullPath([IO.Path]::Combine($dir, '..', '..', '..', 'Screenshots'))
try { $host.UI.RawUI.WindowTitle = 'OnlyFarms - Revelador' } catch { }

function Crear-Acceso {
    try {
        $desk = [Environment]::GetFolderPath('Desktop')
        if (-not $desk) { return }
        $lnk = Join-Path $desk 'OnlyFarms.lnk'
        $sh = New-Object -ComObject WScript.Shell
        $s = $sh.CreateShortcut($lnk)
        $yo = '-NoProfile -ExecutionPolicy Bypass -File "' + $yoMismo + '"'
        if ((Test-Path -LiteralPath $lnk) -and $s.Arguments -eq $yo) { return }
        $s.TargetPath = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
        $s.Arguments = $yo
        $s.WorkingDirectory = $PSScriptRoot
        $s.IconLocation = $(if (Test-Path -LiteralPath (Join-Path $PSScriptRoot 'OnlyFarms.ico')) { Join-Path $PSScriptRoot 'OnlyFarms.ico' } else { Join-Path $dir 'img\OnlyFarms.ico' }) + ',0'
        $s.WindowStyle = 7
        $s.Description = 'Revela las fotos de OnlyFarms mientras juegas'
        $s.Save()
        Write-Host 'Acceso "OnlyFarms" creado en el escritorio.'
    } catch { Write-Host ('No se pudo crear el acceso del escritorio: ' + $_.Exception.Message) }
}

# Escribe primero en un archivo aparte para que el juego nunca lea uno a medias.
function Guardar($name, $text) {
    $file = Join-Path $dir $name
    $tmp = $file + '.tmp'
    [IO.File]::WriteAllText($tmp, $text, (New-Object Text.UTF8Encoding $false))
    if (Test-Path -LiteralPath $file) { [IO.File]::Replace($tmp, $file, [NullString]::Value) } else { [IO.File]::Move($tmp, $file) }
}
function Latido($n) {
    try { Guardar 'Latido.lua' ("local _, OF = ...`nOF.Latido = $n`nOF.RevVersion = 2`n"); $script:fallo = $false }
    catch {
        if (-not $script:fallo) { Write-Host ('No puedo escribir en la carpeta del addon: ' + $_.Exception.Message) }
        $script:fallo = $true
    }
}
function Ahora { [DateTimeOffset]::UtcNow.ToUnixTimeSeconds() }

Crear-Acceso

# Si ya habia un revelador abierto (quiza de una version anterior), este lo sustituye.
try {
    Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" |
        Where-Object { $_.ProcessId -ne $PID -and $_.CommandLine -like '*OnlyFarms*\Revelador.ps1*' } |
        ForEach-Object { Stop-Process -Id $_.ProcessId -Force; Write-Host 'Cerrado el revelador que ya estaba abierto.' }
    Start-Sleep -Milliseconds 500
} catch { }

$lock = New-Object System.Threading.Mutex($false, 'OnlyFarmsRevelador')
$mio = $false
try { $mio = $lock.WaitOne(0) } catch { $mio = $true }
if (-not $mio) { Write-Host 'El revelador ya estaba abierto.'; Start-Sleep -Seconds 3; exit }

Latido (Ahora)
if (-not ('OnlyFarmsCodec' -as [type])) {
    Add-Type -ReferencedAssemblies 'System.Drawing' -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.Drawing;
using System.Drawing.Imaging;
using System.Runtime.InteropServices;
using System.Text;

// Mismo codec que Conversor.html y Codec.lua. Si cambia uno, cambian los tres.
public static class OnlyFarmsCodec
{
    static readonly int[] ZZ = {0,1,8,16,9,2,3,10,17,24,32,25,18,11,4,5,12,19,26,33,40,48,41,34,27,20,13,6,7,14,21,28,35,42,49,56,57,50,43,36,29,22,15,23,30,37,44,51,58,59,52,45,38,31,39,46,53,60,61,54,47,55,62,63};
    static readonly int[] QY = {16,11,10,16,24,40,51,61,12,12,14,19,26,58,60,55,14,13,16,24,40,57,69,56,14,17,22,29,51,87,80,62,18,22,37,56,68,109,103,77,24,35,55,64,81,104,113,92,49,64,78,87,103,121,120,101,72,92,95,98,112,100,103,99};
    static readonly int[] QC = {17,18,24,47,99,99,99,99,18,21,26,66,99,99,99,99,24,26,56,99,99,99,99,99,47,66,99,99,99,99,99,99,99,99,99,99,99,99,99,99,99,99,99,99,99,99,99,99,99,99,99,99,99,99,99,99,99,99,99,99,99,99,99,99};
    const string B64 = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
    static readonly double[,] C = Cosines();

    static double[,] Cosines()
    {
        double[,] c = new double[8, 8];
        for (int u = 0; u < 8; u++) for (int x = 0; x < 8; x++)
            c[u, x] = (u == 0 ? Math.Sqrt(0.5) / 2 : 0.5) * Math.Cos((2 * x + 1) * u * Math.PI / 16);
        return c;
    }

    class Plane { public double[] F; public int[] Z; public int BW, BH, T; }

    class Encoder
    {
        ulong low; uint range = 0xFFFFFFFF; byte cache; long pending = 1;
        readonly List<byte> o = new List<byte>(); readonly int[] p = new int[6000];
        public Encoder() { for (int i = 0; i < p.Length; i++) p[i] = 1024; }
        void Shift()
        {
            if (low < 0xFF000000UL || low >= 0x100000000UL)
            {
                byte carry = (byte)(low >= 0x100000000UL ? 1 : 0), t = cache;
                do { o.Add((byte)(t + carry)); t = 255; } while (--pending > 0);
                cache = (byte)((low >> 24) & 255);
            }
            pending++; low = (low & 0xFFFFFF) << 8;
        }
        void Norm() { while (range < 0x1000000) { range <<= 8; Shift(); } }
        public void Bit(int i, int b)
        {
            uint bound = (range >> 11) * (uint)p[i];
            if (b == 0) { range = bound; p[i] += (2048 - p[i]) / 16; } else { low += bound; range -= bound; p[i] -= p[i] / 16; }
            Norm();
        }
        public void Raw(int b) { uint h = range >> 1; if (b == 0) range = h; else { low += h; range -= h; } Norm(); }
        public void Mag(int B, int v)
        {
            int m = Math.Abs(v), nb = 0; while ((m >> (nb + 1)) > 0) nb++;
            for (int i = 0; i < nb; i++) Bit(B + i, 1);
            if (nb < 13) Bit(B + nb, 0);
            for (int i = nb - 1; i >= 0; i--) { int b = (m >> i) & 1; if (i == nb - 1) Bit(B + 14 + nb, b); else Raw(b); }
            Raw(v < 0 ? 1 : 0);
        }
        public List<byte> End() { for (int i = 0; i < 5; i++) Shift(); while (o.Count > 0 && o[o.Count - 1] == 0) o.RemoveAt(o.Count - 1); return o; }
    }

    static int Cls(int n) { return n == 0 ? 0 : n < 3 ? 1 : 2; }

    static Plane Dct(double[] d, int w, int h, int t)
    {
        Plane p = new Plane(); p.BW = w / 8; p.BH = h / 8; p.T = t; p.F = new double[w * h];
        double[] m = new double[64];
        for (int b = 0; b < p.BW * p.BH; b++)
        {
            int X = b % p.BW * 8, Y = b / p.BW * 8;
            for (int y = 0; y < 8; y++) for (int u = 0; u < 8; u++) { double s = 0; for (int x = 0; x < 8; x++) s += C[u, x] * d[(Y + y) * w + X + x]; m[y * 8 + u] = s; }
            for (int u = 0; u < 8; u++) for (int v = 0; v < 8; v++) { double s = 0; for (int y = 0; y < 8; y++) s += C[v, y] * m[y * 8 + u]; p.F[b * 64 + v * 8 + u] = s; }
        }
        return p;
    }

    static void Quant(Plane f, int q)
    {
        int[] T = f.T == 1 ? QC : QY; double[] S = new double[64];
        for (int i = 0; i < 64; i++) S[i] = Math.Max(1, Math.Floor(T[i] * q / 50.0 + 0.5));
        f.Z = new int[f.F.Length];
        for (int i = 0; i < f.Z.Length; i += 64) for (int k = 0; k < 64; k++)
        {
            double v = f.F[i + ZZ[k]] / S[ZZ[k]]; int a = (int)Math.Floor(Math.Abs(v) + (k > 0 ? 0.4 : 0.5));
            f.Z[i + k] = v < 0 ? -a : a;
        }
    }

    static byte[] Entropy(Plane[] P, int q, int N)
    {
        Encoder e = new Encoder();
        foreach (Plane p in P)
        {
            int bw = p.BW; int[] z = p.Z, res = new int[bw * p.BH];
            for (int b = 0; b < res.Length; b++)
            {
                bool L = b % bw > 0, T = b >= bw; int l = L ? z[(b - 1) * 64] : 0, t = T ? z[(b - bw) * 64] : 0;
                int pr = L && T ? (l + t) >> 1 : L ? l : t, v = z[b * 64] - pr;
                int c = p.T * 3 + Cls((L ? res[b - 1] : 0) + (T ? res[b - bw] : 0));
                res[b] = Math.Abs(v); e.Bit(c, v != 0 ? 1 : 0); if (v != 0) e.Mag(100 + c * 32, v);
            }
        }
        for (int pi = 0; pi < 2; pi++)
        {
            int a = pi == 0 ? 1 : 6, zb = pi == 0 ? 5 : 63, bits = pi == 0 ? 3 : 6;
            foreach (Plane p in P)
            {
                int bw = p.BW; int[] z = p.Z, last = new int[bw * p.BH];
                for (int b = 0; b < last.Length; b++)
                {
                    bool L = b % bw > 0, T = b >= bw; int o = b * 64, ol = o - 64, ot = o - bw * 64, n = 0;
                    for (int k = zb; k >= a; k--) if (z[o + k] != 0) { n = k - a + 1; break; }
                    last[b] = n;
                    int lc = (L && last[b - 1] > 0 ? 1 : 0) + (T && last[b - bw] > 0 ? 1 : 0), LB = 4000 + ((p.T * 2 + pi) * 3 + lc) * 64, node = 1;
                    for (int i = bits - 1; i >= 0; i--) { int bt = (n >> i) & 1; e.Bit(LB + node, bt); node = node * 2 + bt; }
                    int prev = 0;
                    for (int j = 1; j <= n; j++)
                    {
                        int k = a + j - 1, v = z[o + k], c = Cls(2 * prev + (L ? Math.Abs(z[ol + k]) : 0) + (T ? Math.Abs(z[ot + k]) : 0));
                        if (j < n) e.Bit(1000 + (p.T * 64 + k) * 3 + c, v != 0 ? 1 : 0);
                        if (v != 0) e.Mag(2000 + ((p.T * 4 + (k < 3 ? 0 : k < 10 ? 1 : k < 25 ? 2 : 3)) * 3 + c) * 32, v);
                        prev = Math.Abs(v);
                    }
                }
            }
        }
        List<byte> r = new List<byte>(); r.Add(1); r.Add((byte)q); r.Add((byte)(N / 8)); r.Add((byte)(N / 8)); r.AddRange(e.End());
        return r.ToArray();
    }

    // rgb: N*N*3 bytes. Busca la mejor calidad que cabe en max bytes.
    public static byte[] Encode(byte[] rgb, int N, int max)
    {
        int n = N / 2; double[] Y = new double[N * N], U = new double[n * n], V = new double[n * n];
        for (int y = 0; y < N; y++) for (int x = 0; x < N; x++)
        {
            int i = y * N + x, c = (y >> 1) * n + (x >> 1); double r = rgb[i * 3], g = rgb[i * 3 + 1], b = rgb[i * 3 + 2];
            Y[i] = .299 * r + .587 * g + .114 * b - 128;
            U[c] += (-.168736 * r - .331264 * g + .5 * b) / 4; V[c] += (.5 * r - .418688 * g - .081312 * b) / 4;
        }
        Plane[] P = { Dct(Y, N, N, 0), Dct(U, n, n, 1), Dct(V, n, n, 1) };
        int lo = 1, hi = 255; byte[] best = null;
        while (lo <= hi)
        {
            int q = (lo + hi) >> 1; foreach (Plane p in P) Quant(p, q);
            byte[] by = Entropy(P, q, N);
            if (by.Length <= max || q == 255) { best = by; hi = q - 1; } else lo = q + 1;
        }
        return best;
    }

    // Miniatura de n x n colores de 12 bits, dos letras por color.
    public static string Thumb(byte[] rgb, int N, int n)
    {
        StringBuilder s = new StringBuilder(); int k = N / n;
        for (int ty = 0; ty < n; ty++) for (int tx = 0; tx < n; tx++)
        {
            double[] a = new double[3];
            for (int y = ty * k; y < (ty + 1) * k; y++) for (int x = tx * k; x < (tx + 1) * k; x++) for (int c = 0; c < 3; c++) a[c] += rgb[(y * N + x) * 3 + c];
            int v = 0; for (int c = 0; c < 3; c++) v = v * 16 + (int)Math.Floor(a[c] / (k * k) / 17 + 0.5);
            s.Append(B64[v >> 6]).Append(B64[v & 63]);
        }
        return s.ToString();
    }

    static double Lanczos(double x) { if (x == 0) return 1; if (x <= -3 || x >= 3) return 0; x *= Math.PI; return 3 * Math.Sin(x) * Math.Sin(x / 3) / (x * x); }

    // Reduce un cuadrado de la captura a N x N con filtro Lanczos.
    static byte[] Resize(byte[] src, int W, int H, int stride, int x0, int y0, int size, int N)
    {
        double sc = (double)size / N, sup = 3 * Math.Max(1, sc), f = Math.Max(1, sc);
        int[] st = new int[N]; double[][] w = new double[N][];
        for (int i = 0; i < N; i++)
        {
            double c = (i + .5) * sc; int a = Math.Max(0, (int)Math.Floor(c - sup)), b = Math.Min(size - 1, (int)Math.Ceiling(c + sup)); double t = 0;
            st[i] = a; w[i] = new double[b - a + 1];
            for (int j = a; j <= b; j++) t += w[i][j - a] = Lanczos((j + .5 - c) / f);
            for (int j = 0; j < w[i].Length; j++) w[i][j] /= t;
        }
        double[] m = new double[size * N * 3];
        for (int y = 0; y < size; y++) for (int i = 0; i < N; i++) for (int c = 0; c < 3; c++)
        { double s = 0; int o = (y0 + y) * stride + (x0 + st[i]) * 3 + 2 - c; for (int j = 0; j < w[i].Length; j++) s += w[i][j] * src[o + j * 3]; m[(y * N + i) * 3 + c] = s; }
        byte[] r = new byte[N * N * 3];
        for (int i = 0; i < N; i++) for (int x = 0; x < N; x++) for (int c = 0; c < 3; c++)
        { double s = 0; for (int j = 0; j < w[i].Length; j++) s += w[i][j] * m[((st[i] + j) * N + x) * 3 + c]; r[(i * N + x) * 3 + c] = (byte)Math.Max(0, Math.Min(255, Math.Round(s))); }
        return r;
    }

    // Lee la marca que deja la camara del addon. Devuelve null si no la hay.
    static string Mark(byte[] p, int W, int H, int stride)
    {
        double u = H / 64.0; int[] R = new int[7];
        if (W < u * 8) return null;
        for (int r = 0; r < 7; r++) for (int k = 0; k < 8; k++)
        {
            double s = 0; int n = 0;
            for (int y = (int)((r + .3) * u); y < (r + .7) * u; y++) for (int x = (int)((k + .3) * u); x < (k + .7) * u; x++) { int i = y * stride + x * 3; s += p[i] + p[i + 1] + p[i + 2]; n += 3; }
            s /= Math.Max(1, n); if (s > 95 && s < 160) return null;
            R[r] = R[r] * 2 + (s >= 160 ? 1 : 0);
        }
        if (R[0] != 178 || R[6] != 77 || R[5] != (R[1] * 3 + R[2] * 5 + R[3] * 7 + R[4] * 11 + 90) % 256) return null;
        return R[1].ToString("x2") + R[2].ToString("x2") + R[3].ToString("x2") + R[4].ToString("x2");
    }

    static byte[] Tga(byte[] rgb, int N)
    {
        byte[] t = new byte[18 + N * N * 4]; t[2] = 2; t[12] = (byte)N; t[13] = (byte)(N >> 8); t[14] = t[12]; t[15] = t[13]; t[16] = 32; t[17] = 8;
        for (int y = 0; y < N; y++) for (int x = 0; x < N; x++)
        { int o = 18 + ((N - 1 - y) * N + x) * 4, i = (y * N + x) * 3; t[o] = rgb[i + 2]; t[o + 1] = rgb[i + 1]; t[o + 2] = rgb[i]; t[o + 3] = 255; }
        return t;
    }

    // Devuelve { marca, codigo } y deja la imagen en tga, o null si no es una foto de OnlyFarms.
    public static string[] Reveal(string path, string tga)
    {
        byte[] px; int W, H, stride;
        using (Bitmap b = new Bitmap(path))
        {
            W = b.Width; H = b.Height; BitmapData d = b.LockBits(new Rectangle(0, 0, W, H), ImageLockMode.ReadOnly, PixelFormat.Format24bppRgb);
            stride = d.Stride; px = new byte[stride * H]; Marshal.Copy(d.Scan0, px, 0, px.Length); b.UnlockBits(d);
        }
        string shot = Mark(px, W, H, stride); if (shot == null) return null;
        int x0 = Math.Max((W - H) / 2, H / 8 + 1), size = Math.Min(H, W - x0); if (size < 256) return null;
        byte[] rgb = Resize(px, W, H, stride, x0, (H - size) / 2, size, 512);
        string code = "OF2:" + shot + ":" + Thumb(rgb, 512, 8) + ":" + Convert.ToBase64String(Encode(rgb, 512, 48000)).TrimEnd('=');
        System.IO.File.WriteAllBytes(tga, Tga(rgb, 512));
        return new string[] { shot, code };
    }
}
'@
}
try { (Get-Process -Id $PID).PriorityClass = 'BelowNormal' } catch { }

Write-Host ''
Write-Host 'Revelador de OnlyFarms en marcha. Deja esta ventana minimizada mientras juegas.'
Write-Host 'Se cierra sola diez minutos despues de salir del juego.'
Write-Host ''

$vistas = @{}
$fotos = @{}
$nueva = Join-Path $dir 'img/nueva.tmp'
# Cada foto conserva su hueco de imagen (1 a 16) entre una sesion y otra.
$huecos = @{}
try { [regex]::Matches([IO.File]::ReadAllText((Join-Path $dir 'Carrete.lua')), 's = .(\w{8})., i = (\d+)') | ForEach-Object { $huecos[$_.Groups[1].Value] = [int]$_.Groups[2].Value } } catch { }
$intentos = @{}
$cambio = $true
$juego = $null
$marca = $null
$fin = (Get-Date).AddHours(12)
try {
    while ((Get-Date) -lt $fin) {
        Latido (Ahora)
        $lista = @()
        if (Test-Path -LiteralPath $shots) {
            $lista = @(Get-ChildItem -LiteralPath $shots -File |
                Where-Object { $_.Extension -match '^\.(jpg|jpeg|png)$' -and $_.LastWriteTime -lt (Get-Date).AddSeconds(-1) } |
                Sort-Object LastWriteTime -Descending | Select-Object -First 30)
        }
        # Si el addon se reinstala, el carrete vuelve a estar vacio: hay que rellenarlo.
        $sello = try { (Get-Item -LiteralPath (Join-Path $dir 'Carrete.lua')).LastWriteTimeUtc } catch { $null }
        if ($marca -and $sello -and $sello -ne $marca) { $vistas = @{}; $fotos = @{}; $cambio = $true; $marca = $null }
        foreach ($f in $lista) {
            $k = $f.Name + $f.Length
            if ($vistas.ContainsKey($k)) { continue }
            try { $r = [OnlyFarmsCodec]::Reveal($f.FullName, $nueva) } catch {
                # Puede que el juego aun la este guardando: se reintenta unas cuantas veces.
                $intentos[$k] = 1 + $intentos[$k]
                if ($intentos[$k] -lt 5) { continue }
                $r = $null
                Write-Host ('No se pudo leer ' + $f.Name)
            }
            $vistas[$k] = $true
            if ($r) {
                $fotos[$r[0]] = @{ t = ([DateTimeOffset]$f.LastWriteTime).ToUnixTimeSeconds(); c = $r[1] }
                if (-not $huecos[$r[0]]) {
                    $libre = @(1..16 | Where-Object { $huecos.Values -notcontains $_ })
                    if (-not $libre.Count) {
                        # Sin huecos: se reutiliza el de la foto mas antigua.
                        $vieja = @($huecos.Keys | Sort-Object { if ($fotos[$_]) { $fotos[$_].t } else { 0 } })[0]
                        $libre = @($huecos[$vieja]); $huecos.Remove($vieja); $fotos.Remove($vieja)
                    }
                    $huecos[$r[0]] = $libre[0]
                }
                try { [IO.File]::Copy($nueva, (Join-Path $dir ('img/carrete{0:00}.tga' -f $huecos[$r[0]])), $true) } catch { $vistas.Remove($k); continue }
                $cambio = $true
                Write-Host ('Foto de las ' + $f.LastWriteTime.ToString('HH:mm:ss') + ' revelada.')
            }
            Latido (Ahora)
        }
        if ($cambio) {
            $orden = @($fotos.Keys | Sort-Object { -$fotos[$_].t } | Select-Object -First 12)
            $sb = New-Object Text.StringBuilder
            [void]$sb.Append("local _, OF = ...`nOF.Reel = {`n")
            foreach ($s in $orden) { $x = $fotos[$s]; [void]$sb.Append('{ s = "' + $s + '", i = ' + $huecos[$s] + ', t = ' + $x.t + ', c = "' + $x.c + '" },' + "`n") }
            [void]$sb.Append("}`n")
            try { Guardar 'Carrete.lua' $sb.ToString(); $cambio = $false; $marca = (Get-Item -LiteralPath (Join-Path $dir 'Carrete.lua')).LastWriteTimeUtc } catch { }
        }
        if (@(Get-Process | Where-Object { $_.ProcessName -like 'Wow*' -and $_.ProcessName -notlike 'WowUp*' }).Count) { $juego = Get-Date }
        elseif ($juego -and (Get-Date) -gt $juego.AddMinutes(10)) { break }
        # Si el addon se ha actualizado, este programa se cierra y abre la version nueva.
        if ((Get-Item -LiteralPath $yoMismo).LastWriteTimeUtc -ne $firma) { $reinicia = $true; break }
        Start-Sleep -Seconds 2
    }
} finally { Latido 0 }
if ($reinicia) {
    Write-Host 'Hay una version nueva del revelador. Reiniciando...'
    try { $lock.ReleaseMutex() } catch { }
    $lock.Dispose()
    $arg = '-NoProfile -ExecutionPolicy Bypass -File "' + $yoMismo + '"'
    $exe = (Get-Process -Id $PID).Path
    if ($env:OS -eq 'Windows_NT') { Start-Process -FilePath $exe -ArgumentList $arg -WindowStyle Minimized } else { Start-Process -FilePath $exe -ArgumentList $arg }
}
