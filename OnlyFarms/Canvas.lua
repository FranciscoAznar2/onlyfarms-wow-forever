-- Dibuja una foto con tiras horizontales de degradado. Unir píxeles parecidos
-- baja de 65.536 texturas a unos pocos miles.
local _, OF = ...
local max, min, floor = math.max, math.min, math.floor
local WHITE = "Interface\\Buttons\\WHITE8X8"
local BUDGET = 7 -- milisegundos por fotograma
-- El juego reparte el espacio de dibujo entre toda la interfaz: si una foto usa demasiadas
-- piezas, lo demás deja de verse. Con este tope, reducir a 320 líneas da la mejor imagen.
OF.TextureLimit = 15000
local LINES = 320

-- Divide una fila en tramos cuyo color cambia de forma lineal (error <= tol en 0..255).
local function segments(img, y, tol, out)
	local W, R, G, B = img.w, img.r, img.g, img.b
	local row, n, x = y * W, 0, 0
	while x < W do
		local i = row + x
		local r0, g0, b0 = R[i], G[i], B[i]
		local rl, rh, gl, gh, bl, bh = -999, 999, -999, 999, -999, 999
		local len = 1
		while x + len < W do
			local j = i + len
			local a, b = (R[j] - r0 - tol) / len, (R[j] - r0 + tol) / len
			local c, d = (G[j] - g0 - tol) / len, (G[j] - g0 + tol) / len
			local e, f = (B[j] - b0 - tol) / len, (B[j] - b0 + tol) / len
			a, b, c, d, e, f = max(rl, a), min(rh, b), max(gl, c), min(gh, d), max(bl, e), min(bh, f)
			if a > b or c > d or e > f then break end
			rl, rh, gl, gh, bl, bh = a, b, c, d, e, f
			len = len + 1
		end
		if out then
			local sr, sg, sb = 0, 0, 0
			if len > 1 then sr, sg, sb = (rl + rh) / 2, (gl + gh) / 2, (bl + bh) / 2 end
			local q = len - 0.5
			out(n + 1, x, len,
				max(0, min(1, (r0 - sr / 2) / 255)), max(0, min(1, (g0 - sg / 2) / 255)), max(0, min(1, (b0 - sb / 2) / 255)),
				max(0, min(1, (r0 + sr * q) / 255)), max(0, min(1, (g0 + sg * q) / 255)), max(0, min(1, (b0 + sb * q) / 255)))
		end
		n = n + 1
		x = x + len
	end
	return n
end

function OF.NewCanvas(parent, x, y, size)
	local canvas = CreateFrame("Frame", nil, parent)
	canvas:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
	canvas:SetSize(size, size)
	local strips, rows = {}, {}
	local c1, c2 = CreateColor(1, 1, 1, 1), CreateColor(1, 1, 1, 1)
	local started

	local function tick()
		if debugprofilestop() - started > BUDGET then coroutine.yield() end
	end

	-- Reduce la foto promediando áreas.
	local function shrink(img)
		local N = OF.TextureLimit > 40000 and 512 or LINES
		if img.w <= N then return img end
		local k, W = img.w / N, img.w
		local at, wt = {}, {}
		for i = 0, N - 1 do
			local a, b = i * k, (i + 1) * k
			at[i], wt[i] = floor(a), {}
			for j = floor(a), math.ceil(b) - 1 do wt[i][#wt[i] + 1] = (min(b, j + 1) - max(a, j)) / k end
		end
		local out = { w = N, h = N, r = {}, g = {}, b = {} }
		for y = 0, N - 1 do
			for x = 0, N - 1 do
				local r, g, b = 0, 0, 0
				for v, wy in ipairs(wt[y]) do
					local row = (at[y] + v - 1) * W + at[x]
					for u, wx in ipairs(wt[x]) do
						local i, w = row + u - 1, wx * wy
						r, g, b = r + img.r[i] * w, g + img.g[i] * w, b + img.b[i] * w
					end
				end
				local i = y * N + x
				out.r[i], out.g[i], out.b[i] = r, g, b
			end
			tick()
		end
		return out
	end

	-- Copia la foto con el filtro puesto; la original sigue recibiendo datos.
	local function filtered(img, f)
		if f.gray == 0 and f.tint[1] + f.tint[2] + f.tint[3] == 3 then return img end
		local out = { w = img.w, h = img.h, r = {}, g = {}, b = {} }
		for y = 0, img.h - 1 do
			for i = y * img.w, (y + 1) * img.w - 1 do
				out.r[i], out.g[i], out.b[i] = OF.FilterRGB(f, img.r[i], img.g[i], img.b[i])
			end
			tick()
		end
		return out
	end

	local function paint(img, f)
		img = filtered(shrink(img), f)
		local limit = OF.TextureLimit
		local tol, total = 2, nil
		repeat
			tol, total = tol * 1.4, 0
			for yy = 0, img.h - 1 do
				total = total + segments(img, yy, tol)
				tick()
			end
		until total <= limit or tol > 40
		local s = size / max(img.w, img.h)
		local ox, oy = (size - img.w * s) / 2, (size - img.h * s) / 2
		for yy = 0, img.h - 1 do
			local k = floor(yy / 16)
			local strip = strips[k]
			if not strip then
				strip = CreateFrame("Frame", nil, canvas)
				strip:SetPoint("TOPLEFT", canvas, "TOPLEFT", 0, 0)
				strip:SetSize(size, size)
				strips[k] = strip
			end
			local row = rows[yy]
			if not row then row = {}; rows[yy] = row end
			local n = segments(img, yy, tol, function(i, sx, len, r, g, b, r2, g2, b2)
				local t = row[i]
				if not t then
					t = strip:CreateTexture(nil, "ARTWORK")
					t:SetTexture(WHITE)
					if t.SetSnapToPixelGrid then t:SetSnapToPixelGrid(false); t:SetTexelSnappingBias(0) end
					row[i] = t
				end
				t:ClearAllPoints()
				t:SetPoint("TOPLEFT", strip, "TOPLEFT", ox + sx * s, -(oy + yy * s))
				t:SetSize(len * s + 0.05, s + 0.05)
				c1:SetRGBA(r, g, b, 1)
				c2:SetRGBA(r2, g2, b2, 1)
				t:SetGradient("HORIZONTAL", c1, c2)
				t:Show()
			end)
			for i = n + 1, #row do row[i]:Hide() end
			tick()
		end
		canvas.textures = total
	end

	function canvas:Clear()
		self.co = nil
		self:SetScript("OnUpdate", nil)
		for _, row in pairs(rows) do for _, t in ipairs(row) do t:Hide() end end
	end

	-- stream puede seguir recibiendo datos mientras se dibuja.
	function canvas:Play(stream, onPass, filter)
		self:Clear()
		self.co = coroutine.create(function()
			OF.Codec.Run(stream, tick, function(img, n)
				paint(img, filter or OF.Filters[1])
				if onPass then onPass(n) end
			end)
		end)
		self:SetScript("OnUpdate", function()
			started = debugprofilestop()
			local ok, err = coroutine.resume(self.co)
			if not ok or coroutine.status(self.co) == "dead" then
				self:SetScript("OnUpdate", nil)
				if not ok and onPass then onPass(nil, err) end
			end
		end)
	end
	return canvas
end
