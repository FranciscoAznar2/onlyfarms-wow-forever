-- Interfaz con forma de móvil: carcasa, barra de estado, pestañas y avisos.
local ADDON, OF = ...
local UI = {}
OF.UI = UI
local Net = OF.Net

local W, H = 360, 698 -- pantalla
local BW, BH, BX, BY = 394, 726, 17, 14 -- carcasa y margen hasta la pantalla
local TOP, TAB = 38, 634
local WHITE = "Interface\\Buttons\\WHITE8X8"
local IMG = "Interface\\AddOns\\" .. ADDON .. "\\img\\"
local FONT = "Fonts\\ARIALN.TTF"
-- Colores del tema activo. OF.Themes los rellena; blanco y sombra no cambian.
local C = { white = { 1, 1, 1 }, shade = { .1, .08, .07, .72 } }
for _, k in ipairs({ "bg", "ink", "muted", "line", "field", "accent", "dark", "link", "soft", "panel", "peach" }) do C[k] = { 1, 1, 1 } end
local main, screen, page, current, banner
local pages, tabs = {}, {}

-- Piezas -------------------------------------------------------------------
local function at(o, p, x, y, w, h)
	o:ClearAllPoints()
	o:SetPoint("TOPLEFT", p, "TOPLEFT", x, -y)
	if w then o:SetSize(w, h) end
	return o
end
-- Cada pieza recuerda qué color usa, y así se repinta sola al cambiar de tema.
local shapes, texts = {}, {}
local function paint(t, c) shapes[t] = c; t:SetVertexColor(c[1], c[2], c[3], c[4] or 1) end
local function tint(t, c) texts[t] = c; t:SetTextColor(c[1], c[2], c[3], 1) end
local function setTheme(id)
	local t = OF.Theme(id)
	for k, c in pairs(C) do
		local hex = t[k]
		if hex then for i = 1, 3 do c[i] = tonumber(hex:sub(i * 2 - 1, i * 2), 16) / 255 end end
	end
	for o, c in pairs(shapes) do o:SetVertexColor(c[1], c[2], c[3], c[4] or 1) end
	for o, c in pairs(texts) do o:SetTextColor(c[1], c[2], c[3], 1) end
end
local function Box(p, x, y, w, h, c, layer, img)
	local t = p:CreateTexture(nil, layer or "BACKGROUND")
	t:SetTexture(img and IMG .. img .. ".tga" or WHITE)
	paint(t, c)
	return at(t, p, x, y, w, h)
end
local function Icon(p, x, y, s, img, c, layer) return Box(p, x, y, s, s, c, layer or "ARTWORK", img) end

-- Caja con los extremos redondos, hecha con medio círculo a cada lado.
local function Pill(p, x, y, w, h, c, layer)
	local a = Box(p, x, y, h / 2, h, c, layer, "circle")
	a:SetTexCoord(0, .5, 0, 1)
	local b = Box(p, x + w - h / 2, y, h / 2, h, c, layer, "circle")
	b:SetTexCoord(.5, 1, 0, 1)
	local m = Box(p, x + h / 2, y, w - h, h, c, layer)
	return { Paint = function(_, k) paint(a, k); paint(b, k); paint(m, k) end }
end
local function Text(p, x, y, w, h, size, c, str, align, valign)
	local t = p:CreateFontString(nil, "OVERLAY")
	t:SetFont(FONT, size, "")
	tint(t, c)
	t:SetJustifyH(align or "LEFT")
	t:SetJustifyV(valign or "TOP")
	t:SetText(str or "")
	return at(t, p, x, y, w, h)
end
local function Line(p, x, y, w, h, size, c, str, align) -- una sola línea, centrada en vertical
	local t = Text(p, x, y, w, h, size, c, str, align, "MIDDLE")
	t:SetWordWrap(false)
	return t
end
local function Panel(p, x, y, w, h) return at(CreateFrame("Frame", nil, p), p, x, y, w, h) end

local function Button(p, x, y, w, h, label, fn, quiet)
	local b = at(CreateFrame("Button", nil, p), p, x, y, w, h)
	Pill(b, 0, 0, w, h, C.accent)
	local fill = quiet and Pill(b, 1.5, 1.5, w - 3, h - 3, C.bg, "BORDER") or Pill(b, 0, 0, w, h, C.accent, "BORDER")
	b.label = Line(b, 8, 0, w - 16, h, 15, quiet and C.link or C.white, label, "CENTER")
	b:SetScript("OnClick", fn)
	b:SetScript("OnEnter", function() fill:Paint(quiet and C.soft or C.dark) end)
	b:SetScript("OnLeave", function() fill:Paint(quiet and C.bg or C.accent) end)
	function b:Label(s) self.label:SetText(s) end
	return b
end
local function IconButton(p, x, y, s, img, c, fn, size)
	local b = at(CreateFrame("Button", nil, p), p, x, y, s, s)
	size = size or s * .55
	b.icon = Icon(b, (s - size) / 2, (s - size) / 2, size, img, c)
	b:SetScript("OnClick", fn)
	b:SetScript("OnEnter", function(self) self.icon:SetAlpha(.65) end)
	b:SetScript("OnLeave", function(self) self.icon:SetAlpha(1) end)
	return b
end

local function Edit(p, x, y, w, h, hint, maxBytes, multi)
	local f = Panel(p, x, y, w, h)
	if multi then Box(f, 0, 0, w, h, C.field) else Pill(f, 0, 0, w, h, C.field) end
	f:SetClipsChildren(true)
	local top = multi and 10 or 0
	local e = at(CreateFrame("EditBox", nil, f), f, 14, top, w - 28, h - top * 2)
	e:SetFont(FONT, 15, "")
	tint(e, C.ink)
	e:SetAutoFocus(false)
	e:SetMultiLine(multi or false)
	if maxBytes then e:SetMaxBytes(maxBytes + 1) end
	local ph = Text(f, 14, top, w - 28, h - top * 2, 15, C.muted, hint, "LEFT", multi and "TOP" or "MIDDLE")
	e:SetScript("OnTextChanged", function(self)
		ph:SetShown((self:GetText() or "") == "")
		if self.changed then self:changed() end
	end)
	e:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	f:EnableMouse(true)
	f:SetScript("OnMouseDown", function() e:SetFocus() end)
	return e
end

local function Switch(p, x, y, fn)
	local sw = at(CreateFrame("Button", nil, p), p, x, y, 56, 32)
	local track = Pill(sw, 0, 0, 56, 32, C.muted)
	local knob = Icon(sw, 3, 3, 26, "circle", C.white)
	sw:SetScript("OnClick", fn)
	function sw:Set(on)
		track:Paint(on and C.accent or C.muted)
		at(knob, sw, on and 27 or 3, 3)
	end
	return sw
end

-- Portada del tema; h permite usar solo la parte de arriba.
local function Cover(p, x, y, w, h, part)
	local t = Box(p, x, y, w, h, C.white, "BACKGROUND", "ashen")
	t:SetTexCoord(0, 1, 0, part or 1)
	function p:SetCover(id) t:SetTexture(IMG .. OF.Theme(id).id .. ".tga") end
	return t
end

local function initial(name) return OF.Short(name):match("^[%z\1-\127\194-\244][\128-\191]*") or "?" end
local function Avatar(p, x, y, s)
	local f = Panel(p, x, y, s, s)
	Icon(f, 0, 0, s, "circle", C.bg, "BACKGROUND")
	Icon(f, 3, 3, s - 6, "circle", C.dark, "BORDER")
	f.t = Text(f, 0, 0, s, s, math.floor(s * .45), C.white, "", "CENTER", "MIDDLE")
	function f:Set(name) self.t:SetText(initial(name)) end
	return f
end

-- Vista previa borrosa de 8x8 colores.
local function Teaser(p, x, y, s, n)
	n = n or 8
	local f = Panel(p, x, y, s, s)
	local q, tex = s / n, {}
	local a, b = CreateColor(1, 1, 1, 1), CreateColor(1, 1, 1, 1)
	for r = 0, n - 1 do for c = 0, n - 2 do
		local l = c == 0 and 0 or (c + .5) * q
		local rr = c == n - 2 and s or (c + 1.5) * q
		local t = Box(f, l, r * q, rr - l + .05, q + .05, C.white)
		shapes[t] = nil -- sus colores son los de la foto
		tex[r * (n - 1) + c] = t
	end end
	function f:Set(str)
		local t = OF.Codec.Teaser(str, n)
		if not t then return end
		for r = 0, n - 1 do for c = 0, n - 2 do
			local u, v = t[r * n + c], t[r * n + c + 1]
			a:SetRGBA(u[1], u[2], u[3], 1)
			b:SetRGBA(v[1], v[2], v[3], 1)
			tex[r * (n - 1) + c]:SetGradient("HORIZONTAL", a, b)
		end end
	end
	return f
end

-- Piezas compartidas con la cámara
UI.Kit = { C = C, at = at, Box = Box, Icon = Icon, Pill = Pill, Text = Text, Button = Button }

-- Navegación ---------------------------------------------------------------
local function go(name, who, ...)
	for k, p in pairs(pages) do p:SetShown(k == name) end
	current, page = name, pages[name]
	local mark = name
	if name == "perfil" or name == "foto" or name == "encargar" or name == "codigo" then mark = OF.IsMe(who) and "perfil" or "inicio" end
	if name == "clientes" or name == "temas" then mark = "ajustes" end
	for k, b in pairs(tabs) do paint(b.icon, k == mark and C.accent or C.muted) end
	page:Open(who, ...)
	if main.clock then UI.Status() end
end
UI.Go = go

local function newPage(name, title, back)
	local p = Panel(screen, 0, 0, W, H)
	p:Hide()
	pages[name] = p
	if title then
		if back then IconButton(p, 6, TOP, 44, "back", C.ink, back, 22) end
		p.title = Line(p, back and 50 or 18, TOP, back and 260 or 320, 44, 20, C.ink, title, back and "CENTER" or "LEFT")
		Box(p, 0, TOP + 44, W, 1, C.line)
	end
	return p
end

-- Pasar página con la rueda o con las flechas.
local function Pager(p, y, step)
	p.off = 0
	local function move(d) p.off = math.max(0, p.off + d * step); p:Refresh() end
	p.prev = IconButton(p, 110, y, 36, "back", C.link, function() move(-1) end, 20)
	p.next = IconButton(p, 214, y, 36, "next", C.link, function() move(1) end, 20)
	p.count = Line(p, 146, y, 68, 36, 14, C.muted, "", "CENTER")
	p:EnableMouseWheel(true)
	p:SetScript("OnMouseWheel", function(_, d) if d > 0 and p.off > 0 then move(-1) elseif d < 0 and p.next:IsShown() then move(1) end end)
	function p:Paging(n)
		self.off = math.min(self.off, math.max(0, math.floor((n - 1) / step) * step))
		self.prev:SetShown(self.off > 0)
		self.next:SetShown(self.off + step < n)
		self.count:SetText(n > step and ("%d de %d"):format(self.off / step + 1, math.ceil(n / step)) or "")
	end
end

local function visit(name)
	local full = OF.FullName(name)
	if not full then return end
	if not OF.IsMe(full) then
		if IsInInstance() then UI.Banner("Sin cobertura", "Dentro de una instancia los addons no pueden comunicarse.") end
		Net.AskProfile(full)
	end
	go("perfil", full)
end

local function getProfile(name)
	if OF.IsMe(name) then
		local p = { name = OF.Me(), bio = OF.db.bio, tarifa = OF.db.tarifa, photos = {}, me = true, theme = OF.db.theme }
		for i = #OF.db.photos, 1, -1 do p.photos[#p.photos + 1] = OF.db.photos[i] end
		return p
	end
	return Net.profiles[OF.Key(name)]
end

-- Inicio -------------------------------------------------------------------
local function buildHome()
	local p = newPage("inicio")
	Icon(p, 14, TOP + 2, 40, "logo", C.white)
	Cover(p, 0, 0, W, TOP + 46, (TOP + 46) / 132)
	Box(p, 0, 0, W, TOP + 46, { 0, 0, 0, .38 }, "BORDER") -- para que se lea el nombre
	Line(p, 60, TOP, 200, 44, 27, C.white, "OnlyFarms")
	local e = Edit(p, 16, 94, 226, 40, "Busca un personaje", 60)
	local function search() if strtrim(e:GetText()) ~= "" then e:ClearFocus(); visit(e:GetText()) end end
	e:SetScript("OnEnterPressed", search)
	Button(p, 250, 94, 94, 40, "Visitar", search)
	Button(p, 16, 144, 328, 38, "Visitar a mi objetivo", function()
		if UnitIsPlayer("target") then
			local n, r = UnitName("target")
			if issecretvalue and issecretvalue(n) then return end
			visit(r and r ~= "" and n .. "-" .. r or n)
		else UI.Banner("Sin objetivo", "Selecciona antes a un jugador.") end
	end, true)
	Line(p, 18, 196, 300, 28, 18, C.ink, "Tus suscripciones")
	p.empty = Text(p, 18, 234, 324, 80, 15, C.muted, "Todavía no sigues a nadie. Busca a un creador por su nombre o selecciónalo en el juego.")
	p.rows = {}
	for i = 1, 5 do
		local r = at(CreateFrame("Button", nil, p), p, 0, 228 + (i - 1) * 62, W, 62)
		r.av = Avatar(r, 14, 6, 50)
		r.name = Line(r, 76, 10, 230, 22, 17, C.ink)
		r.info = Line(r, 76, 32, 230, 18, 14, C.muted)
		Icon(r, 324, 23, 16, "next", C.muted)
		Box(r, 76, 61, W - 76, 1, C.line)
		r:SetScript("OnClick", function() visit(r.who) end)
		p.rows[i] = r
	end
	p.stats = Text(p, 18, 588, 324, 40, 14, C.muted, "", "CENTER", "MIDDLE")
	Pager(p, 546, 5)
	function p:Refresh()
		local list = OF.db.subs
		self:Paging(#list)
		self.empty:SetShown(#list == 0)
		for i, r in ipairs(self.rows) do
			local s = list[self.off + i]
			r:SetShown(s ~= nil)
			if s then
				r.who = s
				local n = 0
				for _, c in ipairs(OF.db.cache) do if OF.Key(c.from) == OF.Key(s) then n = n + 1 end end
				r.av:Set(s)
				r.name:SetText(OF.Short(s))
				r.info:SetText(n == 1 and "1 foto desbloqueada" or n .. " fotos desbloqueadas")
			end
		end
		self:SetCover(OF.db.theme)
		self.stats:SetText(OF.db.open and (OF.db.hidden and "Tu perfil es privado: hay que pedirte acceso." or "Tu perfil es público.") or "Tu perfil está cerrado. Ábrelo en Ajustes para empezar a farmear.")
	end
	p.Open = p.Refresh
end

-- Perfil -------------------------------------------------------------------
local function buildProfile()
	local p = newPage("perfil")
	Cover(p, 0, 0, W, 132)
	p.back = IconButton(p, 6, TOP + 4, 40, "back", C.white, function() go("inicio") end, 22)
	p.av = Avatar(p, 14, 88, 84)
	p.name = Line(p, 108, 138, 236, 28, 22, C.ink)
	p.bio = Text(p, 18, 178, 324, 36, 15, C.ink)
	p.info = Line(p, 18, 216, 324, 18, 14, C.muted)
	p.rate = Line(p, 18, 234, 324, 18, 14, C.muted)
	p.sub = Button(p, 16, 260, 160, 38, "", function()
		if p.data.me then go("nueva") return end
		if p.data.locked then go("codigo", p.data.name) return end
		local k, found = OF.Key(p.who), nil
		for i, s in ipairs(OF.db.subs) do if OF.Key(s) == k then found = i end end
		if found then table.remove(OF.db.subs, found) else table.insert(OF.db.subs, 1, p.data.name) end
		p:Refresh()
	end)
	p.ask = Button(p, 184, 260, 160, 38, "", function()
		if p.data.me then go("ajustes") else go("encargar", p.data.name) end
	end, true)
	p.msg = Text(p, 28, 340, 304, 90, 16, C.muted, "", "CENTER")
	p.tiles = {}
	for i = 1, 6 do
		local b = at(CreateFrame("Button", nil, p), p, ((i - 1) % 3) * 120.5, 310 + math.floor((i - 1) / 3) * 141, 119, 139)
		b.teaser = Teaser(b, 0, 0, 119)
		local over = Panel(b, 0, 0, 119, 139)
		over:SetFrameLevel(b.teaser:GetFrameLevel() + 2)
		b.lockBg = Icon(over, 38, 38, 42, "circle", C.shade, "BACKGROUND")
		b.lock = Icon(over, 48, 47, 22, "lock", C.white)
		b.title = Line(over, 5, 120, 110, 18, 13, C.ink)
		b.free = Panel(over, 6, 6, 50, 20)
		Pill(b.free, 0, 0, 50, 20, C.accent)
		Line(b.free, 0, 0, 50, 20, 13, C.white, "Gratis", "CENTER")
		b:SetScript("OnClick", function() go("foto", p.data.name, b.photo) end)
		p.tiles[i] = b
	end
	Pager(p, 594, 6)

	function p:Open(who) self.who, self.off = who, 0; self:Refresh() end
	function p:Refresh()
		local d = getProfile(self.who)
		if not d then return end
		self.data = d
		self:SetCover(d.theme or OF.db.theme) -- cada creador luce su tema
		self.back:SetShown(not d.me)
		self.av:Set(d.name)
		self.name:SetText(OF.Short(d.name))
		self.bio:SetText(d.bio)
		local likes, sub = 0, false
		for _, f in ipairs(d.photos) do likes = likes + (f.likes or 0) end
		for _, s in ipairs(OF.db.subs) do if OF.Key(s) == OF.Key(d.name) then sub = true end end
		local ready = d.me or not (d.failed or d.closed)
		self.info:SetText(ready and ("%d %s  ·  %d me gusta"):format(#d.photos, #d.photos == 1 and "publicación" or "publicaciones", likes) or "")
		self.rate:SetText(ready and OF.Pay and "Encargos: " .. (d.tarifa ~= "" and d.tarifa or "a convenir") or "")
		local free = 0
		for _, f in ipairs(d.photos) do if f.free then free = free + 1 end end
		if d.locked and ready then
			local total = math.max(d.count or 0, #d.photos)
			self.info:SetText(d.hidden and ("Perfil privado  ·  %d %s"):format(total, total == 1 and "foto" or "fotos") or ("%d gratis  ·  %d solo para clientes"):format(free, total - free))
		end
		self.sub:Label(d.me and "Publicar foto" or d.locked and "Conseguir acceso" or sub and "Suscrito" or "Suscribirse gratis")
		self.ask:Label(d.me and "Editar perfil" or "Encargar foto")
		self.sub:SetShown(ready); self.ask:SetShown(ready)
		local m = ""
		if d.failed and #d.photos == 0 then m = "No responde. Puede que no esté conectado, que no tenga OnlyFarms o que esté en una instancia."
		elseif d.closed then m = "Este perfil está cerrado."
		elseif d.hidden then m = "Este perfil es privado. Consigue acceso para ver sus fotos."
		elseif #d.photos == 0 then m = d.loading and "Cargando perfil..." or d.me and "Aún no has publicado nada. Pulsa «Publicar foto» para ir a tu carrete." or "Todavía no hay fotos." end
		self.msg:SetText(m)
		self:Paging(#d.photos)
		for i, b in ipairs(self.tiles) do
			local f = d.photos[self.off + i]
			b:SetShown(f ~= nil)
			if f then
				b.photo = f
				b.teaser:Set(f.teaser)
				b.title:SetText(f.title)
				local locked = not d.me and not OF.Cached(f.id) and not f.free
				b.free:SetShown(f.free == true and (d.me or d.locked == true))
				b.lock:SetShown(locked); b.lockBg:SetShown(locked)
			end
		end
	end
end

-- Publicación --------------------------------------------------------------
local function buildPhoto()
	local p
	p = newPage("foto", "", function() go("perfil", p.who) end)
	p.av = Avatar(p, 12, 88, 42)
	p.author = Line(p, 62, 88, 150, 42, 17, C.ink)
	Box(p, 0, 136, W, W, C.line)
	p.teaser = Teaser(p, 0, 136, W)
	p.canvas = OF.NewCanvas(p, 0, 136, W)
	p.full = Panel(p, 0, 136, W, W)
	p.full:SetFrameLevel(p.teaser:GetFrameLevel() + 4)
	p.fullPic = Box(p.full, 0, 0, W, W, C.white, "BACKGROUND", "circle")
	p.canvas:SetFrameLevel(p.teaser:GetFrameLevel() + 2)
	p.lock = Panel(p, 0, 136, W, W)
	p.lock:SetFrameLevel(p.canvas:GetFrameLevel() + 10)
	Icon(p.lock, 145, 88, 70, "circle", C.shade, "BACKGROUND")
	Icon(p.lock, 163, 104, 34, "lock", C.white)
	Pill(p.lock, 40, 172, 280, 34, C.shade)
	p.lockText = Line(p.lock, 40, 172, 280, 34, 16, C.white, "", "CENTER")
	p.lockBtn = Button(p.lock, 80, 218, 200, 42, "", function() p:Unlock() end)
	Box(p, 0, 496, W, 4, C.line)
	p.bar = Box(p, 0, 496, 1, 4, C.accent, "BORDER")
	p.like = IconButton(p, 10, 506, 44, "heart", C.muted, function()
		if p.me or OF.db.liked[p.photo.id] then return end
		OF.db.liked[p.photo.id] = true
		p.photo.likes = (p.photo.likes or 0) + 1
		Net.Send(p.who, "H" .. p.photo.id)
		p:Refresh()
	end, 28)
	p.likes = Line(p, 56, 506, 130, 44, 16, C.ink)
	p.order = Button(p, 204, 509, 140, 38, "Encargar foto", function() go("encargar", p.who) end)
	p.status = Line(p, 18, 550, 324, 22, 14, C.muted)
	p.freeText = Text(p, 18, 582, 250, 36, 15, C.ink, "Gratis para todos, sin ser cliente", "LEFT", "MIDDLE")
	p.free = Switch(p, 288, 584, function()
		p.photo.free = not p.photo.free or nil
		p:Refresh()
	end)
	p.del = Button(p, 224, 92, 120, 34, "Borrar", function()
		if not p.sure then p.sure = true; p.del:Label("¿Borrar? Sí") return end
		for i, f in ipairs(OF.db.photos) do if f.id == p.photo.id then table.remove(OF.db.photos, i) break end end
		go("perfil", p.who)
	end, true)
	p.block = Button(p, 224, 92, 120, 34, "Denunciar", function()
		if not p.sure then p.sure = true; p.block:Label("¿Seguro? Sí") return end
		OF.Report(p.who)
		UI.Banner(OF.Short(p.who) .. " bloqueado", "Sus fotos se han borrado de tu álbum.")
		OF.Print("Si la foto era ofensiva, denuncia también a " .. OF.Short(p.who) .. " a Blizzard: clic derecho en su nombre.")
		go("inicio")
	end, true)

	function p:Progress(f, s)
		self.bar:SetSize(math.max(1, W * f), 4)
		self.status:SetText(s)
	end
	function p:Play(stream)
		self.lock:Hide()
		self.ready = false
		self.canvas:Play(stream, function(n, err)
			if not n then self:Progress(1, "No se pudo dibujar la foto.") if err then geterrorhandler()(err) end
			elseif n == 3 then self.ready = true; self:Progress(1, "Máxima calidad") end
		end)
	end
	function p:Unlock()
		local d = getProfile(self.who)
		if d and d.locked and not self.photo.free then go("codigo", self.who, self.photo) return end
		if IsInInstance() then UI.Banner("Sin cobertura", "Dentro de una instancia no se pueden recibir fotos.") return end
		self.inc = Net.AskPhoto(self.who, self.photo)
		self:Play(self.inc.stream)
		self:Refresh()
	end
	function p:Open(who, photo)
		self.who, self.photo, self.me, self.sure, self.inc = who, photo, OF.IsMe(who), false, nil
		self.del:Label("Borrar"); self.block:Label("Denunciar")
		self.canvas:Clear()
		local full = self.me and OF.FullPicture(photo)
		self.full:SetShown(full ~= nil and full ~= false)
		if full then self.fullPic:SetTexture(IMG .. full .. ".tga") end
		self.teaser:Set(photo.teaser)
		self.lock:Show()
		self:Progress(0, "")
		local own = self.me and photo.data
		local c = not own and OF.Cached(photo.id)
		if full then
			self.lock:Hide()
			self.ready = true
			self:Progress(1, "Máxima calidad")
		elseif own or c then
			self:Progress(1, "Revelando...")
			self:Play({ data = OF.Codec.Unb64(own or c.raw), done = true })
		elseif Net.incoming[photo.id] then
			self.inc = Net.incoming[photo.id]
			self:Play(self.inc.stream)
		end
		self:Refresh()
	end
	function p:Refresh()
		local f, inc = self.photo, self.inc
		self.title:SetText(f.title)
		self.av:Set(self.who)
		self.author:SetText(OF.Short(self.who))
		local d = getProfile(self.who)
		local locked = d and d.locked and not f.free
		self.free:SetShown(self.me); self.freeText:SetShown(self.me)
		self.free:Set(f.free == true)
		self.lockText:SetText(locked and "Contenido solo para clientes" or f.free and "Foto gratis" or "Contenido exclusivo")
		self.lockBtn:Label(locked and "Conseguir acceso" or "Desbloquear")
		self.likes:SetText((f.likes or 0) .. " me gusta")
		paint(self.like.icon, (OF.db.liked[f.id] or self.me) and C.accent or C.muted)
		self.order:SetShown(not self.me); self.block:SetShown(not self.me)
		self.del:SetShown(self.me)
		if inc then
			if inc.failed then
				self.canvas:Clear()
				self.lock:Show()
				self:Progress(0, locked and "Esta foto es solo para clientes." or "La foto no ha llegado. Prueba dentro de un rato.")
			elseif self.ready then self:Progress(1, "Máxima calidad")
			elseif inc.stream.done then self:Progress(1, "Revelando...")
			elseif inc.total then self:Progress(inc.have / inc.total, ("Recibiendo: %d %%. Se irá viendo más nítida."):format(inc.have / inc.total * 100))
			else self:Progress(0, "Pidiendo la foto...") end
		end
	end
end

-- Nueva publicación --------------------------------------------------------
local function picture(t, img) t:SetTexture(IMG .. img .. ".tga") end

local function ago(t)
	local d = math.max(0, time() - t)
	if d < 3600 then return ("hace %d min"):format(d / 60) end
	if d < 86400 then return ("hace %d h"):format(d / 3600) end
	return ("hace %d días"):format(d / 86400)
end

-- Carrete: fotos ya reveladas, listas para publicar.
local function buildReel()
	local p = newPage("nueva", "Carrete")
	local cam = Button(p, 16, 92, 160, 42, "Hacer foto", function() OF.Camera.Open() end)
	Icon(cam, 14, 10, 22, "camera", C.white, "OVERLAY")
	Button(p, 184, 92, 160, 42, "Revelar fotos", function() OF.Develop() end)
	p.warn = Panel(p, 16, 146, 328, 86)
	Box(p.warn, 0, 0, 328, 86, C.panel)
	Box(p.warn, 0, 0, 5, 86, C.accent, "BORDER")
	p.warnHead = Line(p.warn, 18, 8, 300, 24, 16, C.peach)
	p.warnText = Text(p.warn, 18, 32, 300, 50, 14, C.white)
	p.info = Text(p, 18, 146, 324, 40, 15, C.muted, "", "CENTER", "MIDDLE")
	p.empty = Text(p, 28, 330, 304, 60, 16, C.muted, "", "CENTER")
	p.tiles = {}
	for i = 1, 6 do
		local b = at(CreateFrame("Button", nil, p), p, ((i - 1) % 3) * 120.5, 244 + math.floor((i - 1) / 3) * 145, 119, 141)
		b.pic = Box(b, 0, 0, 119, 119, C.white, "BACKGROUND", "circle")
		b.when = Line(b, 5, 121, 110, 18, 13, C.ink)
		b:SetScript("OnClick", function() go("revelada", nil, b.item) end)
		p.tiles[i] = b
	end
	Pager(p, 536, 6)
	Text(p, 18, 582, 324, 44, 14, C.muted, "Solo se publican fotos hechas con esta cámara, con la ropa interior del juego como máximo.", "CENTER", "MIDDLE")
	function p:Refresh()
		local list, n = OF.ReelPhotos(), OF.Pending()
		local bad = not OF.Alive or OF.OldRev
		self.warn:SetShown(bad)
		self.info:SetShown(not bad)
		self.warnHead:SetText(OF.OldRev and "El revelador es antiguo" or "El revelador está cerrado")
		self.warnText:SetText(OF.OldRev and "Abre «OnlyFarms» en el escritorio de tu ordenador: se actualiza solo. Después pulsa «Revelar fotos»." or OF.SeenRev and "Abre «OnlyFarms» en el escritorio de tu ordenador y pulsa «Revelar fotos». Tus fotos no se pierden." or "Para publicar necesitas el revelador, un programa gratuito para Windows. Está en la página del addon.")
		self.info:SetText(n == 0 and "Revelador en marcha." or (n == 1 and "Falta 1 foto." or ("Faltan %d fotos."):format(n)) .. " Espera unos segundos y pulsa «Revelar fotos».")
		self.empty:SetText(#list > 0 and "" or n > 0 and "Tus fotos nuevas aparecerán aquí al revelarlas." or "No hay fotos por publicar. Haz una con la cámara.")
		self:Paging(#list)
		for i, b in ipairs(self.tiles) do
			local r = list[self.off + i]
			b:SetShown(r ~= nil)
			if r then b.item = r; picture(b.pic, ("carrete%02d"):format(r.i)); b.when:SetText(ago(r.t)) end
		end
	end
	function p:Open() self.off = 0; self:Refresh() end
end

local function buildDeveloped()
	local p = newPage("revelada", "Publicar foto", function() go("nueva") end)
	p.pic = Box(p, 0, 83, W, W, C.white, "BACKGROUND", "circle")
	p.t = Edit(p, 16, 452, 328, 40, "Título de la foto", 80)
	Text(p, 18, 498, 250, 36, 15, C.ink, "Gratis para todos, sin ser cliente", "LEFT", "MIDDLE")
	p.free = Switch(p, 288, 500, function() p.isFree = not p.isFree; p.free:Set(p.isFree) end)
	Button(p, 16, 540, 328, 42, "Publicar", function()
		local id, err = OF.Publish(p.t:GetText(), p.item, p.isFree)
		if not id then p.err:SetText(err) return end
		go("perfil", OF.Me())
	end)
	p.del = Button(p, 16, 588, 328, 32, "", function()
		if not p.sure then p.sure = true; p.del:Label("¿Descartar? Pulsa otra vez") return end
		OF.db.discarded[p.item.s] = true
		go("nueva")
	end, true)
	p.err = Line(p, 18, 618, 324, 16, 13, C.link, "", "CENTER")
	function p:Open(_, item)
		self.item, self.sure, self.isFree = item, false, false
		self.free:Set(false)
		self.t:SetText(""); self.err:SetText("")
		self.del:Label("Descartar")
		picture(self.pic, ("carrete%02d"):format(item.i))
	end
end

-- Encargos -----------------------------------------------------------------
local function buildAsk()
	local p
	p = newPage("encargar", "Encargar foto", function() go("perfil", p.who) end)
	p.av = Avatar(p, 14, 96, 50)
	p.h = Line(p, 76, 98, 260, 24, 18, C.ink)
	p.rate = Line(p, 76, 122, 260, 20, 14, C.muted)
	p.e = Edit(p, 16, 162, 328, 150, "Quiero una foto con tres gnomos y una elfa sin armadura delante del último jefe de Hyjal", 200, true)
	Button(p, 16, 328, 328, 44, "Enviar encargo", function()
		local s = strtrim(p.e:GetText())
		if s == "" then return end
		Net.Order(p.who, s)
		go("encargos")
	end)
	function p:Open(who)
		self.who = who
		local d = getProfile(who)
		self.av:Set(who)
		self.h:SetText(OF.Short(who))
		self.rate:SetText(not OF.Pay and "Cuéntale qué foto te gustaría" or "Tarifa: " .. (d and d.tarifa ~= "" and d.tarifa or "a convenir"))
		self.e:SetText("")
	end
end

local function buildOrders()
	local p = newPage("encargos", "Encargos")
	p.empty = Text(p, 28, 200, 304, 60, 16, C.muted, "No hay encargos. Los que te hagan y los que hagas aparecerán aquí.", "CENTER")
	p.rows = {}
	for i = 1, 3 do
		local r = Panel(p, 0, 84 + (i - 1) * 168, W, 168)
		r.av = Avatar(r, 14, 10, 42)
		r.head = Line(r, 64, 10, 170, 42, 17, C.ink)
		r.state = Line(r, 234, 10, 110, 42, 14, C.link, "", "RIGHT")
		r.text = Text(r, 18, 58, 324, 56, 15, C.ink)
		r.a = Button(r, 16, 122, 160, 36, "", function()
			Net.SetOrder(r.o, r.o.state == "nuevo" and "a" or "d"); OF.Changed("orders")
		end)
		r.b = Button(r, 184, 122, 160, 36, "", function()
			if not r.o.out and r.o.state == "nuevo" then Net.SetOrder(r.o, "r")
			else for k, o in ipairs(OF.db.orders) do if o == r.o then table.remove(OF.db.orders, k) break end end end
			OF.Changed("orders")
		end, true)
		Box(r, 0, 167, W, 1, C.line)
		p.rows[i] = r
	end
	Pager(p, 594, 3)
	function p:Refresh()
		local list = OF.db.orders
		self:Paging(#list)
		self.empty:SetShown(#list == 0)
		for i, r in ipairs(self.rows) do
			local o = list[self.off + i]
			r:SetShown(o ~= nil)
			if o then
				r.o = o
				r.av:Set(o.name)
				r.head:SetText((o.out and "Para " or "De ") .. OF.Short(o.name))
				r.state:SetText(o.state)
				r.text:SetText(o.text)
				r.a:SetShown(not o.out and (o.state == "nuevo" or o.state == "aceptado"))
				r.a:Label(o.state == "nuevo" and "Aceptar" or "Entregado")
				r.b:Label(not o.out and o.state == "nuevo" and "Rechazar" or "Quitar")
			end
		end
	end
	function p:Open() self.off = 0; self:Refresh() end
end

-- Clientes -----------------------------------------------------------------
local function buildLogin()
	local p
	p = newPage("codigo", "Conseguir acceso", function() if p.photo then go("foto", p.who, p.photo) else go("perfil", p.who) end end)
	p.av = Avatar(p, 145, 96, 70)
	p.h = Line(p, 18, 172, 324, 28, 21, C.ink, "", "CENTER")
	p.price = Text(p, 28, 202, 304, 44, 16, C.link, "", "CENTER", "MIDDLE")
	local function pay(how) return function() p.msg:SetText(OF.Pay[how](p.who, getProfile(p.who).price)) end end
	p.trade = Button(p, 46, 254, 268, 42, "Pagar en mano", pay("ByTrade"))
	p.mail = Button(p, 46, 304, 268, 42, "Pagar por correo", pay("ByMail"), true)
	p.check = Button(p, 46, 354, 268, 36, "Ya he pagado: comprobar", function()
		p.msg:SetText("Comprobando...")
		Net.AskAccess(p.who)
	end, true)
	p.msg = Text(p, 28, 398, 304, 54, 15, C.link, "", "CENTER", "MIDDLE")
	p.request = Button(p, 46, 270, 268, 44, "Solicitar acceso", function()
		p.msg:SetText("Enviando solicitud...")
		Net.Request(p.who)
	end)
	Box(p, 18, 460, W - 36, 1, C.line)
	Line(p, 18, 470, 324, 26, 15, C.muted, "¿Tienes un código?", "CENTER")
	p.e = Edit(p, 46, 502, 170, 42, "GNOMO-XXXXXX", 30)
	local function enter()
		if strtrim(p.e:GetText()) == "" then return end
		if IsInInstance() then p.msg:SetText("Dentro de una instancia no hay cobertura.") return end
		p.e:ClearFocus()
		p.msg:SetText("Comprobando...")
		Net.Login(p.who, p.e:GetText())
	end
	p.enter = enter
	p.e:SetScript("OnEnterPressed", enter)
	Button(p, 224, 502, 90, 42, "Entrar", enter)
	Text(p, 28, 560, 304, 60, 14, C.muted, OF.Pay and "El oro va directo al creador. El addon solo rellena la cantidad: tú confirmas el pago." or "", "CENTER")
	function p:Open(who, photo)
		self.who, self.photo = who, photo
		local d = getProfile(who)
		if d then d.price, d.login = nil, nil end
		self.av:Set(who)
		self.h:SetText(OF.Short(who))
		self.e:SetText(""); self.msg:SetText("")
		Net.AskAccess(who)
		self:Refresh()
	end
	function p:Refresh()
		local d = getProfile(self.who)
		if not d then return end
		local n = d.price
		self.price:SetText(not n and "Preguntando..." or n == 0 and "Pídele acceso y espera a que te acepte." or OF.Pay and "Acceso a todas sus fotos: " .. OF.Pay.Gold(n) or "Pídele acceso por susurro.")
		local can = OF.Pay ~= nil and n ~= nil and n > 0
		self.trade:SetShown(can); self.mail:SetShown(can); self.check:SetShown(can)
		self.request:SetShown(n == 0)
		if n and self.msg:GetText() == "Comprobando..." and not d.login then self.msg:SetText("Todavía no consta el pago completo.") end
		if d.login == "1" then
			local found
			for _, s in ipairs(OF.db.subs) do if OF.Key(s) == OF.Key(d.name) then found = true end end
			if not found then table.insert(OF.db.subs, 1, d.name) end
			UI.Banner("Ya eres cliente", "Tienes acceso a las fotos de " .. OF.Short(d.name))
			d.login = nil
			if self.photo then go("foto", self.who, self.photo) else go("perfil", self.who) end
			return
		elseif d.login then
			self.msg:SetText(d.login == "4" and "Solicitud enviada. Te avisaremos si te acepta." or d.login == "3" and "Por ahora no te ha dado acceso." or d.login == "2" and "Demasiados intentos. Espera diez minutos." or "Ese código no vale o ya se ha usado.")
		end
		d.login = nil
	end
end

local function buildClients()
	local p = newPage("clientes", "Clientes", function() go("ajustes") end)
	p.state = Text(p, 18, 88, 324, 40, 14, C.muted, "", "LEFT", "MIDDLE")
	-- La versión pública no lleva Pay.lua: sin él no hay precios.
	local up = OF.Pay and 0 or -48
	local priceLabel = Line(p, 18, 134, 130, 38, 15, C.ink, "Precio de acceso")
	p.pr = Edit(p, 146, 134, 78, 38, "0", 5)
	p.pr.changed = function(e)
		local n = tonumber((e:GetText():gsub("%D", ""))) or 0
		OF.db.price = math.min(99999, n)
		p:State()
	end
	local goldLabel = Line(p, 230, 134, 14, 38, 15, C.ink, "g")
	priceLabel:SetShown(OF.Pay ~= nil); goldLabel:SetShown(OF.Pay ~= nil); p.pr:GetParent():SetShown(OF.Pay ~= nil)
	p.inc = Line(p, 246, 134, 98, 38, 14, C.muted, "", "RIGHT")
	Button(p, 16, 182 + up, 328, 38, "Crear código de acceso", function() p.code = Net.NewCode(); p.off = 0; p:Refresh(); p.out:HighlightText(); p.out:SetFocus() end)
	p.hint = Line(p, 18, 228 + up, 130, 38, 14, C.muted, "Cópialo (Ctrl+C):")
	p.out = Edit(p, 146, 228 + up, 198, 38, "", nil)
	p.out.changed = function(e) if p.code and e:GetText() ~= p.code then e:SetText(p.code) end end
	p.empty = Text(p, 28, 360, 304, 60, 16, C.muted, "Todavía no tienes clientes ni códigos.", "CENTER")
	Box(p, 0, 276 + up, W, 1, C.line)
	p.rows = {}
	for i = 1, 5 do
		local r = Panel(p, 0, 278 + up + (i - 1) * 53, W, 53)
		r.name = Line(r, 18, 6, 220, 22, 16, C.ink)
		r.info = Line(r, 18, 27, 220, 18, 14, C.muted)
		r.b = Button(r, 244, 10, 100, 33, "", function()
			if r.code then
				for k, c in ipairs(OF.db.codes) do if c == r.code then table.remove(OF.db.codes, k) break end end
				if p.code == r.code then p.code = nil end
			elseif r.ask then Net.Answer(r.key, true)
			else OF.db.clients[r.key] = nil end
			p:Refresh()
		end, true)
		Box(r, 18, 52, W - 18, 1, C.line)
		p.rows[i] = r
	end
	Pager(p, 566, 5)
	for _, r in ipairs(p.rows) do r.no = Button(r, 186, 10, 50, 33, "No", function() Net.Answer(r.key, false); p:Refresh() end, true) end
	function p:State()
		self.state:SetText(OF.Pay and OF.db.price > 0 and "Quien pague el precio verá todas tus fotos. Las gratis las ve cualquiera." or "Te pedirán acceso y tú decides. Las fotos gratis las ve cualquiera.")
	end
	function p:Refresh()
		self:State()
		self.inc:SetText(OF.Pay and "Total: " .. OF.Pay.Gold(OF.db.income) or "")
		local used = true
		for _, c in ipairs(OF.db.codes) do if c == self.code then used = false end end
		if used then self.code = nil end
		self.hint:SetShown(self.code ~= nil); self.out:GetParent():SetShown(self.code ~= nil)
		self.out:SetText(self.code or "")
		local list = {}
		for k, v in pairs(OF.db.requests) do list[#list + 1] = { key = k, name = v.name, t = v.t, ask = true } end
		table.sort(list, function(a, b) return a.t < b.t end)
		for _, c in ipairs(OF.db.codes) do list[#list + 1] = { code = c } end
		local names = {}
		for k, n in pairs(OF.db.clients) do names[#names + 1] = { key = k, name = n } end
		table.sort(names, function(a, b) return a.key < b.key end)
		for _, n in ipairs(names) do list[#list + 1] = n end
		self:Paging(#list)
		self.empty:SetShown(#list == 0)
		for i, r in ipairs(self.rows) do
			local o = list[self.off + i]
			r:SetShown(o ~= nil)
			if o then
				r.code, r.key, r.ask = o.code, o.key, o.ask
				r.no:SetShown(o.ask == true)
				r.name:SetText(o.code or OF.Short(o.name))
				r.info:SetText(o.code and "Código sin usar" or o.ask and "Pide acceso" or "Cliente")
				r.b:Label(o.code and "Anular" or o.ask and "Aceptar" or "Quitar")
			end
		end
	end
	function p:Open() self.off, self.code = 0, nil; self.pr:SetText(OF.db.price > 0 and tostring(OF.db.price) or ""); self:Refresh() end
end

-- Temas --------------------------------------------------------------------
local function buildThemes()
	local p = newPage("temas", "Temas", function() go("ajustes") end)
	p.cards = {}
	for i, t in ipairs(OF.Themes) do
		local b = at(CreateFrame("Button", nil, p), p, 12 + ((i - 1) % 2) * 172, 98 + math.floor((i - 1) / 2) * 174, 164, 160)
		b.edge = Box(b, 0, 0, 164, 160, C.line)
		local own = {}
		for _, k in ipairs({ "bg", "ink", "accent", "field" }) do
			own[k] = {}
			for n = 1, 3 do own[k][n] = tonumber(t[k]:sub(n * 2 - 1, n * 2), 16) / 255 end
		end
		Box(b, 3, 3, 158, 154, own.bg, "BORDER")
		local c = Box(b, 3, 3, 158, 92, C.white, "ARTWORK", t.id)
		c:SetTexCoord(.3, .93, 0, 1)
		Line(b, 12, 100, 140, 24, 16, own.ink, t.name)
		Pill(b, 12, 128, 66, 18, own.accent, "ARTWORK")
		Pill(b, 84, 128, 66, 18, own.field, "ARTWORK")
		b:SetScript("OnClick", function()
			OF.db.theme = t.id
			setTheme(t.id)
			p:Refresh()
			UI.Banner(t.name, "Tema aplicado. Tus visitas verán esta portada.")
		end)
		p.cards[i] = b
	end
	function p:Refresh()
		for i, b in ipairs(self.cards) do paint(b.edge, OF.Themes[i].id == OF.db.theme and C.accent or C.line) end
	end
	p.Open = p.Refresh
end

-- Ajustes ------------------------------------------------------------------
local function buildSettings()
	local p = newPage("ajustes", "Ajustes")
	p.seg = {}
	Pill(p, 16, 92, 328, 34, C.field)
	for i, t in ipairs({ "Cerrado", "Privado", "Público" }) do
		local b = at(CreateFrame("Button", nil, p), p, 18 + (i - 1) * 108, 94, 108, 30)
		b.fill = Pill(b, 0, 0, 108, 30, C.field, "BORDER")
		b.t = Line(b, 0, 0, 108, 30, 15, C.ink, t, "CENTER")
		b:SetScript("OnClick", function() OF.db.open, OF.db.hidden = i > 1, i == 2; p:Refresh() end)
		p.seg[i] = b
	end
	p.state = Text(p, 18, 128, 324, 34, 14, C.muted, "", "LEFT", "MIDDLE")
	Box(p, 18, 162, W - 18, 1, C.line)
	Line(p, 18, 170, 300, 22, 15, C.ink, "Biografía")
	p.bio = Edit(p, 16, 194, 328, OF.Pay and 78 or 150, "Elfa, farmeando oro para comprarme una armadura", 150, true)
	local tarLabel = Line(p, 18, 280, 300, 22, 15, C.ink, "Tarifa de los encargos")
	p.tar = Edit(p, 16, 304, 328, 40, "3 lingotes de torio y un abrazo", 80)
	tarLabel:SetShown(OF.Pay ~= nil); p.tar:GetParent():SetShown(OF.Pay ~= nil)
	p.ok = Button(p, 16, 354, 328, 40, "Guardar perfil", function()
		OF.db.bio, OF.db.tarifa = OF.Clean((p.bio:GetText():gsub("\n", " ")), 150), OF.Clean(p.tar:GetText(), 80)
		p.bio:ClearFocus(); p.tar:ClearFocus()
		UI.Banner("Perfil guardado", "Tus visitas ya verán los cambios.")
	end)
	local function size(d) OF.db.scale = math.max(.6, math.min(1.4, OF.db.scale + d)); UI.Scale(); p:Refresh() end
	local function row(i, str) -- fila con texto a la izquierda y botón a la derecha
		local y = 402 + (i - 1) * 46
		Box(p, 18, y, W - 18, 1, C.line)
		return Text(p, 18, y + 4, 190, 38, 15, C.ink, str or "", "LEFT", "MIDDLE"), y + 6
	end
	local y
	p.th, y = row(1)
	Button(p, 214, y, 130, 34, "Cambiar tema", function() go("temas") end)
	p.cn, y = row(2)
	Button(p, 184, y, 160, 34, "Clientes y códigos", function() go("clientes") end)
	y = select(2, row(3, "Tamaño del móvil"))
	Button(p, 196, y, 44, 34, "-", function() size(-.1) end, true)
	p.pct = Line(p, 240, y, 60, 34, 15, C.ink, "", "CENTER")
	Button(p, 300, y, 44, 34, "+", function() size(.1) end, true)
	p.bl, y = row(4)
	p.un = Button(p, 214, y, 130, 34, "Desbloquear", function() wipe(OF.db.blocked); p:Refresh() end, true)
	p.ca, y = row(5)
	p.cl = Button(p, 214, y, 130, 34, "Vaciar álbum", function() wipe(OF.db.cache); p:Refresh() end, true)
	function p:Refresh()
		local open = OF.db.open
		local mode = not open and 1 or OF.db.hidden and 2 or 3
		for i, b in ipairs(self.seg) do
			b.fill:Paint(i == mode and C.accent or C.field)
			tint(b.t, i == mode and C.white or C.ink)
		end
		self.state:SetText(mode == 1 and "Nadie puede ver tu perfil ni hacerte encargos." or mode == 2 and "Solo se ven tu nombre y tu biografía. Para ver fotos hay que conseguir acceso." or "Cualquiera ve tus fotos gratis y las demás borrosas.")
		local n = 0
		for _ in pairs(OF.db.clients) do n = n + 1 end
		local q = 0
		for _ in pairs(OF.db.requests) do q = q + 1 end
		self.cn:SetText(("Clientes: %d"):format(n) .. (q > 0 and ("  ·  %d %s"):format(q, q == 1 and "solicitud" or "solicitudes") or ""))
		self.th:SetText("Tema: " .. OF.Theme(OF.db.theme).name)
		self.pct:SetText(("%d %%"):format(OF.db.scale * 100 + .5))
		local names = {}
		for _, n in pairs(OF.db.blocked) do names[#names + 1] = OF.Short(n) end
		self.bl:SetText("Bloqueados: " .. (#names == 0 and "nadie" or #names > 2 and #names .. " jugadores" or table.concat(names, ", ")))
		self.un:SetShown(#names > 0)
		self.ca:SetText(("Álbum: %d de 60 fotos"):format(#OF.db.cache))
		self.cl:SetShown(#OF.db.cache > 0)
	end
	function p:Open()
		self.bio:SetText(OF.db.bio); self.tar:SetText(OF.db.tarifa)
		self:Refresh()
	end
end

-- Móvil --------------------------------------------------------------------
function UI.Scale()
	if main then main:SetScale(math.min(OF.db.scale, UIParent:GetHeight() * .98 / BH)) end
end

local function build()
	setTheme(OF.db.theme)
	main = CreateFrame("Frame", "OnlyFarmsFrame", UIParent)
	main:SetSize(BW, BH)
	main:SetPoint("CENTER")
	main:SetFrameStrata("HIGH")
	main:SetClampedToScreen(true)
	main:EnableMouse(true)
	main:SetMovable(true)
	main:RegisterForDrag("LeftButton")
	main:SetScript("OnDragStart", main.StartMoving)
	main:SetScript("OnDragStop", main.StopMovingOrSizing)
	main:Hide()
	tinsert(UISpecialFrames, "OnlyFarmsFrame") -- se cierra con Escape
	screen = Panel(main, BX, BY, W, H)
	-- El fondo deja libres las esquinas; las tapa la carcasa.
	Box(screen, 10, 0, W - 20, H, C.bg)
	Box(screen, 0, 10, W, H - 20, C.bg)

	buildHome(); buildProfile(); buildPhoto(); buildReel(); buildDeveloped(); buildAsk(); buildOrders(); buildLogin(); buildClients(); buildThemes(); buildSettings()

	-- Pestañas
	local bar = CreateFrame("Frame", nil, screen)
	bar:SetFrameLevel(screen:GetFrameLevel() + 30)
	at(bar, screen, 0, TAB, W, H - TAB)
	Box(bar, 0, 0, W, 1, C.line)
	for i, t in ipairs({ { "inicio", "home" }, { "encargos", "mail" }, { "nueva", "plus" }, { "perfil", "user" }, { "ajustes", "gear" } }) do
		local x = 18 + (i - 1) * 68
		if t[1] == "nueva" then
			Icon(bar, x + 3, 4, 46, "circle", C.accent, "BORDER")
			Icon(bar, x + 13, 14, 26, "plus", C.white)
			local b = at(CreateFrame("Button", nil, bar), bar, x, 2, 52, 50)
			b:SetScript("OnClick", function() go("nueva") end)
		else
			tabs[t[1]] = IconButton(bar, x, 2, 50, t[2], C.muted, function() go(t[1], t[1] == "perfil" and OF.Me() or nil) end, 27)
		end
	end
	bar.badge = Panel(bar, 112, 4, 20, 20)
	bar.badge:SetFrameLevel(bar:GetFrameLevel() + 4)
	Icon(bar.badge, 0, 0, 20, "circle", C.dark, "BACKGROUND")
	bar.badge.t = Line(bar.badge, 0, 0, 20, 20, 13, C.white, "", "CENTER")
	Pill(bar, 120, 55, 120, 4, C.ink)
	main.badge = bar.badge

	-- Aviso
	banner = CreateFrame("Button", nil, screen)
	banner:SetFrameLevel(screen:GetFrameLevel() + 45)
	at(banner, screen, 10, TOP + 2, W - 20, 58)
	Pill(banner, 0, 0, W - 20, 58, C.panel)
	Icon(banner, 12, 10, 38, "logo", C.white)
	banner.h = Line(banner, 60, 9, 256, 20, 15, C.white)
	banner.b = Line(banner, 60, 29, 256, 18, 14, C.peach)
	banner:SetScript("OnClick", function(self) self:Hide() if self.to then go(self.to) end end)
	banner:Hide()

	-- Carcasa y barra de estado, por encima de todo y sin capturar el ratón
	local shell = CreateFrame("Frame", nil, main)
	shell:SetFrameLevel(main:GetFrameLevel() + 60)
	at(shell, main, 0, 0, BW, BH)
	Box(shell, 0, 0, BW, BH, C.white, "ARTWORK", "phone")
	main.clock = Line(shell, BX + 30, BY + 8, 60, 24, 14, C.ink)
	main.net = Line(shell, BX + 72, BY + 8, 54, 24, 11, C.ink)
	main.sig = Icon(shell, BX + 274, BY + 12, 16, "signal", C.ink, "OVERLAY")
	main.bat = Icon(shell, BX + 296, BY + 9, 22, "battery", C.ink, "OVERLAY")

	local x = at(CreateFrame("Button", nil, main), main, BW + 4, 24, 30, 30)
	Icon(x, 0, 0, 30, "circle", C.panel, "BACKGROUND")
	Icon(x, 8, 8, 14, "close", C.white)
	x:SetScript("OnClick", function() main:Hide() end)

	local acc = 1
	main:SetScript("OnUpdate", function(_, dt)
		acc = acc + dt
		if banner:IsShown() then
			banner.left = banner.left - dt
			if banner.left <= 0 then banner:Hide() end
		end
		if acc < .5 then return end
		acc = 0
		UI.Status()
	end)
	main:SetScript("OnShow", function() UI.Scale() if not current then go("inicio") end UI.Status() end)
	UI.main, UI.pages = main, pages
end

function UI.Status()
	main.clock:SetText(date("%H:%M"))
	main.net:SetText(Net.Uploading() > 0 and "Enviando" or "")
	local c = (current == "perfil" or current == "inicio") and C.white or C.ink
	tint(main.clock, c)
	tint(main.net, c)
	paint(main.bat, c)
	paint(main.sig, c)
	main.sig:SetAlpha(IsInInstance() and .3 or 1) -- sin cobertura en instancias
	local n = 0
	for _, o in ipairs(OF.db.orders) do if not o.out and o.state == "nuevo" then n = n + 1 end end
	main.badge:SetShown(n > 0)
	main.badge.t:SetText(n > 9 and "9+" or tostring(n))
end

-- Con el móvil abierto sale un aviso en pantalla; cerrado, un mensaje en el chat.
function UI.Banner(head, body, to)
	if not main or not main:IsShown() then OF.Print(head .. ". " .. body) return end
	banner.h:SetText(head); banner.b:SetText(body)
	banner.to, banner.left = to, 5
	banner:Show()
end

function UI.Changed(what, id)
	if not main or (not main:IsShown() and what ~= "login") then return end
	UI.Status()
	if what == "profile" and current == "perfil" and OF.Key(page.who) == id then page:Refresh()
	elseif what == "login" and current ~= "codigo" then
		-- La respuesta puede llegar cuando ya estás en otra pantalla.
		local d = Net.profiles[id]
		if d and d.login == "1" then
			d.login = nil
			UI.Banner("Ya tienes acceso", "Puedes ver todas las fotos de " .. OF.Short(d.name))
		end
	elseif what == "login" and current == "codigo" and OF.Key(page.who) == id then page:Refresh()
	elseif what == "clients" and (current == "clientes" or current == "ajustes") then page:Refresh()
	elseif what == "photo" and current == "foto" and page.photo.id == id then page:Refresh()
	elseif what == "orders" and current == "encargos" then page:Refresh() end
end

function UI.Ensure(show)
	if not main then build() end
	if show then main:Show() end
end
function UI.Toggle()
	if not main then build() end
	main:SetShown(not main:IsShown())
end
function UI.Visit(name)
	if not main then build() end
	main:Show()
	visit(name)
end
