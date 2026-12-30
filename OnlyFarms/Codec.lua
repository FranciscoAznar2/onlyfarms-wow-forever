-- Descodificador de fotos OF2. Trabaja por trozos dentro de una corrutina:
-- cede el turno cuando faltan datos por llegar o cuando se pasa del tiempo por fotograma.
local _, OF = ...
local Codec = {}
OF.Codec = Codec

local floor, abs, max, min, byte, char = math.floor, math.abs, math.max, math.min, string.byte, string.char
local yield = coroutine.yield

local ZZ = {[0]=0,1,8,16,9,2,3,10,17,24,32,25,18,11,4,5,12,19,26,33,40,48,41,34,27,20,13,6,7,14,21,28,35,42,49,56,57,50,43,36,29,22,15,23,30,37,44,51,58,59,52,45,38,31,39,46,53,60,61,54,47,55,62,63}
local QY = {[0]=16,11,10,16,24,40,51,61,12,12,14,19,26,58,60,55,14,13,16,24,40,57,69,56,14,17,22,29,51,87,80,62,18,22,37,56,68,109,103,77,24,35,55,64,81,104,113,92,49,64,78,87,103,121,120,101,72,92,95,98,112,100,103,99}
local QC = {[0]=17,18,24,47,99,99,99,99,18,21,26,66,99,99,99,99,24,26,56,99,99,99,99,99,47,66,99,99,99,99,99,99}
for i = 32, 63 do QC[i] = 99 end

local COS = {}
for u = 0, 7 do
	COS[u] = {}
	for x = 0, 7 do
		COS[u][x] = (u == 0 and math.sqrt(0.5) / 2 or 0.5) * math.cos((2 * x + 1) * u * math.pi / 16)
	end
end

-- Base64 -------------------------------------------------------------------
local B64 = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local REV = {}
for i = 1, 64 do REV[byte(B64, i)] = i - 1 end

function Codec.Unb64(s)
	local out, n = {}, 0
	for i = 1, #s, 4 do
		local a, b, c, d = byte(s, i, i + 3)
		a, b = REV[a], REV[b or 0]
		if not a or not b or (c and not REV[c]) or (d and not REV[d]) then return nil end
		local v = a * 262144 + b * 4096 + (c and REV[c] or 0) * 64 + (d and REV[d] or 0)
		n = n + 1
		if d then out[n] = char(floor(v / 65536), floor(v / 256) % 256, v % 256)
		elseif c then out[n] = char(floor(v / 65536), floor(v / 256) % 256)
		else out[n] = char(floor(v / 65536)) end
	end
	return table.concat(out)
end

-- Miniatura borrosa: 64 colores de 12 bits en 128 caracteres.
function Codec.Teaser(s, n)
	n = (n or 8) ^ 2
	if type(s) ~= "string" or #s ~= n * 2 then return nil end
	local t = {}
	for i = 0, n - 1 do
		local a, b = REV[byte(s, i * 2 + 1)], REV[byte(s, i * 2 + 2)]
		if not a or not b then return nil end
		local v = a * 64 + b
		t[i] = { floor(v / 256) / 15, floor(v / 16) % 16 / 15, v % 16 / 15 }
	end
	return t
end

-- Devuelve miniatura, bytes, id, texto y marca de la captura; o nil si el código no vale.
function Codec.Parse(code)
	code = code:gsub("%s+", "")
	local shot, teaser, body = code:match("^OF2:(%x+):([%w%+/]+):([%w%+/]+)$")
	if not teaser or not Codec.Teaser(teaser) or #body > 100000 then return nil end
	local data = Codec.Unb64(body)
	if not data or not Codec.Header(data) then return nil end
	local h = 5381
	for i = 1, #data do h = (h * 33 + byte(data, i)) % 16777216 end
	return teaser, data, string.format("%06x", h), body, shot
end

function Codec.Header(data)
	local ver, q, w, h = byte(data, 1, 4)
	if ver ~= 1 or not h or q < 1 or w < 2 or h < 2 or w > 64 or h > 64 or w % 2 > 0 or h % 2 > 0 then return nil end
	return w * 8, h * 8, q
end

-- Flujo --------------------------------------------------------------------
-- stream = { data = string, done = bool }. onPass(img, n) recibe la imagen tras cada pasada.
local function class(n) return n == 0 and 0 or n < 3 and 1 or 2 end

function Codec.Run(stream, tick, onPass)
	local pos = 4
	while #stream.data < 4 do
		if stream.done then return end
		yield()
	end
	local W, H, q = Codec.Header(stream.data)
	if not W then return end

	local function nextByte()
		pos = pos + 1
		while pos > #stream.data do
			if stream.done then return 0 end
			yield()
		end
		return byte(stream.data, pos)
	end

	local code, range, P = 0, 4294967295, {}
	for i = 1, 5 do
		local b = nextByte()
		if i > 1 then code = code * 256 + b end
	end
	local function bit(i)
		local p, r = P[i] or 1024, nil
		local bound = floor(range / 2048) * p
		if code < bound then
			range, r = bound, 0
			P[i] = p + floor((2048 - p) / 16)
		else
			code, range, r = code - bound, range - bound, 1
			P[i] = p - floor(p / 16)
		end
		while range < 16777216 do
			range = range * 256
			code = code * 256 + nextByte()
		end
		return r
	end
	local function raw()
		local h, r = floor(range / 2), 0
		if code < h then range = h else code, range, r = code - h, range - h, 1 end
		while range < 16777216 do
			range = range * 256
			code = code * 256 + nextByte()
		end
		return r
	end
	local function mag(B)
		local nb = 0
		while nb < 13 and bit(B + nb) == 1 do nb = nb + 1 end
		local m = 1
		for i = nb - 1, 0, -1 do
			m = m * 2 + (i == nb - 1 and bit(B + 14 + nb) or raw())
		end
		if raw() == 1 then return -m end
		return m
	end

	local planes = {}
	for i = 1, 3 do
		local c = i > 1
		local T, S = c and QC or QY, {}
		for k = 0, 63 do S[k] = max(1, floor(T[ZZ[k]] * q / 50 + 0.5)) end
		planes[i] = { t = c and 1 or 0, bw = W / (c and 16 or 8), bh = H / (c and 16 or 8), z = {}, S = S, px = {} }
	end

	-- Coeficientes a píxeles
	local function idct(p)
		local z, S, bw, px, w = p.z, p.S, p.bw, p.px, p.bw * 8
		local c, t = {}, {}
		for b = 0, bw * p.bh - 1 do
			local o, X = b * 64, (b % bw) * 8
			local base = floor(b / bw) * 8 * w + X
			local ac = false
			for k = 1, 63 do
				local v = z[o + k]
				if v and v ~= 0 then c[ZZ[k]] = v * S[k]; ac = true else c[ZZ[k]] = 0 end
			end
			c[0] = z[o] * S[0]
			if not ac then
				local v = c[0] / 8
				for y = 0, 7 do for x = 0, 7 do px[base + y * w + x] = v end end
			else
				for v = 0, 7 do
					local r, a0, a1, a2, a3, a4, a5, a6, a7 = v * 8, 0
					a0, a1, a2, a3, a4, a5, a6, a7 = c[r], c[r+1], c[r+2], c[r+3], c[r+4], c[r+5], c[r+6], c[r+7]
					for x = 0, 7 do
						t[r + x] = COS[0][x]*a0 + COS[1][x]*a1 + COS[2][x]*a2 + COS[3][x]*a3 + COS[4][x]*a4 + COS[5][x]*a5 + COS[6][x]*a6 + COS[7][x]*a7
					end
				end
				for x = 0, 7 do
					local a0, a1, a2, a3, a4, a5, a6, a7 = t[x], t[8+x], t[16+x], t[24+x], t[32+x], t[40+x], t[48+x], t[56+x]
					for y = 0, 7 do
						px[base + y * w + x] = COS[0][y]*a0 + COS[1][y]*a1 + COS[2][y]*a2 + COS[3][y]*a3 + COS[4][y]*a4 + COS[5][y]*a5 + COS[6][y]*a6 + COS[7][y]*a7
					end
				end
			end
			tick()
		end
	end

	local function emit(n)
		for i = 1, 3 do idct(planes[i]) end
		local Y, U, V, w, h = planes[1].px, planes[2].px, planes[3].px, W / 2, H / 2
		local img = { w = W, h = H, r = {}, g = {}, b = {} }
		local R, G, B = img.r, img.g, img.b
		for y = 0, H - 1 do
			local cy = floor(y / 2)
			local ny = min(h - 1, max(0, cy + (y % 2 == 1 and 1 or -1)))
			local r1, r2 = cy * w, ny * w
			for x = 0, W - 1 do
				local cx = floor(x / 2)
				local nx = min(w - 1, max(0, cx + (x % 2 == 1 and 1 or -1)))
				local i = y * W + x
				local l = Y[i] + 128
				local u = 0.5625*U[r1+cx] + 0.1875*(U[r1+nx] + U[r2+cx]) + 0.0625*U[r2+nx]
				local v = 0.5625*V[r1+cx] + 0.1875*(V[r1+nx] + V[r2+cx]) + 0.0625*V[r2+nx]
				R[i] = max(0, min(255, l + 1.402 * v))
				G[i] = max(0, min(255, l - 0.344136 * u - 0.714136 * v))
				B[i] = max(0, min(255, l + 1.772 * u))
			end
			tick()
		end
		onPass(img, n)
	end

	-- Pasada 1: color medio de cada bloque
	for i = 1, 3 do
		local p, res = planes[i], {}
		local z, bw = p.z, p.bw
		for b = 0, bw * p.bh - 1 do
			local x = b % bw
			local L, T = x > 0 and z[(b - 1) * 64] or nil, b >= bw and z[(b - bw) * 64] or nil
			local pr = L and T and floor((L + T) / 2) or L or T or 0
			local c = p.t * 3 + class((L and res[b - 1] or 0) + (T and res[b - bw] or 0))
			local v = bit(c) == 1 and mag(100 + c * 32) or 0
			res[b] = abs(v)
			z[b * 64] = pr + v
			tick()
		end
	end
	emit(1)

	-- Pasadas 2 y 3: detalle
	for pi = 0, 1 do
		local a, bits, size = pi == 0 and 1 or 6, pi == 0 and 3 or 6, pi == 0 and 5 or 58
		for i = 1, 3 do
			local p, last = planes[i], {}
			local z, bw, t = p.z, p.bw, p.t
			for b = 0, bw * p.bh - 1 do
				local hasL, hasT, o = b % bw > 0, b >= bw, b * 64
				local ol, ot = o - 64, o - bw * 64
				local lc = (hasL and last[b - 1] > 0 and 1 or 0) + (hasT and last[b - bw] > 0 and 1 or 0)
				local LB, node, n = 4000 + ((t * 2 + pi) * 3 + lc) * 64, 1, 0
				for _ = 1, bits do
					local bt = bit(LB + node)
					node, n = node * 2 + bt, n * 2 + bt
				end
				n = min(n, size)
				last[b] = n
				local prev = 0
				for j = 1, n do
					local k = a + j - 1
					local c = class(2 * prev + (hasL and abs(z[ol + k] or 0) or 0) + (hasT and abs(z[ot + k] or 0) or 0))
					local v = 0
					if j == n or bit(1000 + (t * 64 + k) * 3 + c) == 1 then
						v = mag(2000 + ((t * 4 + (k < 3 and 0 or k < 10 and 1 or k < 25 and 2 or 3)) * 3 + c) * 32)
					end
					z[o + k] = v
					prev = abs(v)
				end
				tick()
			end
		end
		emit(pi + 2)
	end
end
