-- Comunicación entre jugadores por susurros de addon. Nadie recibe una foto que no haya pedido.
local ADDON, OF = ...
local L = OF.L
local Net = { profiles = {}, incoming = {}, status = {} }
OF.Net = Net

local PREFIX, SEP, CHUNK = "OnlyFarms", "\031", 243
local MAXBYTES, MAXPHOTOS = 60000, 40
local small, jobs = {}, {} -- mensajes cortos / fotos en envío
local tokens, waitUntil = 8, 0
local lastAsk = {}

-- Nombres ------------------------------------------------------------------
local function realm()
	return (GetNormalizedRealmName and GetNormalizedRealmName()) or (GetRealmName() or ""):gsub("[%s%-]", "")
end
function OF.FullName(n)
	n = strtrim(n or ""):gsub("%-$", "")
	if n == "" then return nil end
	-- En Forever puede no haber reino; entonces el nombre va solo.
	if not n:find("-", 1, true) then
		local r = realm() or ""
		if r ~= "" then n = n .. "-" .. r end
	end
	return (n:gsub("^%l", string.upper))
end
function OF.Key(n) return (OF.FullName(n) or ""):lower() end
function OF.Me() return OF.FullName(UnitName("player")) end
function OF.IsMe(n) return OF.Key(n) == OF.Key(OF.Me()) end
function OF.Short(n) return (n:gsub("%-.*$", "")) end

-- Quita códigos de color, enlaces y caracteres de control de lo que escriben otros.
function OF.Clean(s, maxBytes)
	s = tostring(s or ""):gsub("[%c|]", "")
	if maxBytes and #s > maxBytes then
		local n = maxBytes
		while n > 0 and s:byte(n + 1) >= 128 and s:byte(n + 1) < 192 do n = n - 1 end -- no parte letras acentuadas
		s = s:sub(1, n)
	end
	return s
end

-- Los mensajes no admiten el byte 0.
local function esc(s) return (s:gsub("[%z\1]", { ["\0"] = "\1\1", ["\1"] = "\1\2" })) end
local function unesc(s) return (s:gsub("\1(.)", { ["\1"] = "\0", ["\2"] = "\1" })) end
Net.esc, Net.unesc = esc, unesc

local function chunks(data)
	local out, pos = {}, 1
	while pos <= #data do
		local e, size = pos, 0
		while e <= #data do
			local c = data:byte(e) < 2 and 2 or 1
			if size + c > CHUNK then break end
			size, e = size + c, e + 1
		end
		out[#out + 1] = data:sub(pos, e - 1)
		pos = e
	end
	return out
end
Net.chunks = chunks

-- Envío --------------------------------------------------------------------
function Net.Send(to, msg) small[#small + 1] = { to = to, msg = msg } end

local function transmit(to, msg)
	local kind, target = "WHISPER", nil
	if to == "#" then -- para todos, por el canal del muro
		kind, target = OF.Wall.Route()
		if not kind then return "fail" end
	else target = Ambiguate(to, "none") end
	local r = C_ChatInfo.SendAddonMessage(PREFIX, msg, kind, target)
	if r == nil or r == true or r == 0 then return "ok" end
	-- 3 y 8: límite de mensajes; 11: comunicaciones bloqueadas (instancia)
	if r == false or r == 3 or r == 8 or r == 11 then return "wait" end
	return "fail"
end

function Net.Pump(dt)
	local now = GetTime()
	tokens = math.min(8, tokens + dt * 0.95)
	for key, p in pairs(Net.profiles) do
		if p.loading and now - p.asked > 10 then
			p.loading, p.failed = false, true
			OF.Changed("profile", key)
		end
	end
	for id, inc in pairs(Net.incoming) do
		if now - inc.last > 15 then Net.Stalled(id, inc) end
	end
	if tokens < 1 or now < waitUntil or IsInInstance() then return end
	local item = small[1]
	if item then
		local r = transmit(item.to, item.msg)
		if r == "wait" then waitUntil = now + 2 return end
		tokens = tokens - 1
		table.remove(small, 1)
		return
	end
	if InCombatLockdown() then return end -- las fotos esperan al final del combate
	local job = jobs[1]
	if not job then return end
	local seq = job.list[job.i]
	local r = transmit(job.to, ("d%s%03d"):format(job.id, seq) .. esc(job.parts[seq]))
	if r == "wait" then waitUntil = now + 2 return end
	tokens = tokens - 1
	job.i = job.i + 1
	table.remove(jobs, 1)
	if r == "ok" and job.i <= #job.list then jobs[#jobs + 1] = job end -- reparte el turno
end

function Net.Uploading() return #jobs end

local function findPhoto(id)
	for _, p in ipairs(OF.db.photos) do if p.id == id then return p end end
end

local function queuePhoto(to, id, list)
	local p = findPhoto(id)
	for _, j in ipairs(jobs) do if j.to == to and j.id == id then return end end
	if not p or #jobs >= 6 then Net.Send(to, "x" .. id) return end
	local data = OF.Codec.Unb64(p.data)
	local parts = chunks(data)
	if not list then
		list = {}
		for i = 1, #parts do list[i] = i end
		Net.Send(to, "s" .. table.concat({ id, #data, #parts }, SEP))
	else
		for i = #list, 1, -1 do if not parts[list[i]] then table.remove(list, i) end end
		if #list == 0 then return end
	end
	jobs[#jobs + 1] = { to = to, id = id, parts = parts, list = list, i = 1 }
end

-- Clientes -----------------------------------------------------------------
-- Cada código sirve una vez y queda ligado al personaje que lo canjea.
local fails = {}
-- El administrador puede revisar los perfiles abiertos, también los privados. Se avisa en las normas
-- y no vale hasta que el dueño del perfil las acepta.
local function allowed(key) return OF.db.clients[key] ~= nil or (OF.db.rules ~= nil and OF.Admin.Is(key)) end
local function normal(code) return (tostring(code or ""):upper():gsub("[^A-Z0-9]", "")) end

function Net.NewCode()
	local words, abc = { "GNOMO", "ELFA", "ORCO", "TROL", "ENANO" }, "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
	local s = words[math.random(#words)] .. "-"
	for _ = 1, 6 do local n = math.random(#abc); s = s .. abc:sub(n, n) end
	table.insert(OF.db.codes, 1, s)
	return s
end
function Net.AskAccess(name) Net.Send(name, "Q") end
function Net.Login(name, code) Net.Send(name, "K" .. normal(code):sub(1, 30)) end

-- Peticiones ---------------------------------------------------------------
function Net.AskProfile(name)
	name = OF.FullName(name)
	local key = OF.Key(name)
	local old = Net.profiles[key]
	if old and (old.loading or (not old.failed and GetTime() - old.asked < 6)) then return key end
	Net.profiles[key] = { name = name, photos = {}, loading = true, asked = GetTime(), bio = "", tarifa = "" }
	Net.Send(name, "P")
	return key
end

function Net.AskPhoto(name, meta)
	if Net.incoming[meta.id] then return Net.incoming[meta.id] end
	local inc = { from = OF.Key(name), name = name, meta = meta, parts = {}, have = 0, next = 1,
		last = GetTime(), tries = 0, stream = { data = "", done = false } }
	Net.incoming[meta.id] = inc
	Net.Send(name, "G" .. meta.id)
	return inc
end

function Net.Stalled(id, inc)
	inc.tries = inc.tries + 1
	inc.last = GetTime()
	if inc.tries > 4 then
		Net.incoming[id] = nil
		inc.failed = true
		inc.stream.done = true
		OF.Changed("photo", id)
	elseif inc.total then
		local miss = {}
		for i = 1, inc.total do
			if not inc.parts[i] then miss[#miss + 1] = i end
			if #miss == 50 then break end
		end
		Net.Send(inc.name, "R" .. id .. table.concat(miss, ","))
	elseif inc.tries == 2 then
		Net.Send(inc.name, "G" .. id)
	end
end

-- Recepción ----------------------------------------------------------------
local On = {}
Net.On = On

function On.P(from, _, key)
	if lastAsk[key] and GetTime() - lastAsk[key] < 5 then return end
	lastAsk[key] = GetTime()
	local db = OF.db
	if not db.open then Net.Send(from, "p0") return end
	Net.Send(from, "p1" .. OF.Clean(db.bio, 150) .. SEP .. (OF.Pay and OF.Clean(db.tarifa, 70) or "") .. SEP .. (allowed(key) and "0" or "1") .. SEP .. db.theme .. SEP .. (db.hidden and "1" or "0") .. SEP .. #db.photos .. SEP .. math.min(99999, OF.Wall.Followers()))
	-- Perfil privado: quien no es cliente solo ve el nombre, la biografía y cuántas fotos hay.
	if db.hidden and not allowed(key) then Net.Send(from, "e") return end
	for i = math.max(1, #db.photos - MAXPHOTOS + 1), #db.photos do
		local p = db.photos[i]
		Net.Send(from, "l" .. table.concat({ p.id, p.teaser, p.likes or 0, OF.Clean(p.title, 80), p.free and "1" or "0", p.f or "0" }, SEP))
	end
	Net.Send(from, "e")
end

function On.p(_, body, key)
	local p = Net.profiles[key]
	if not p or not p.loading then return end
	if body:sub(1, 1) ~= "1" then
		p.loading, p.closed = false, true
	else
		local bio, tarifa, locked, theme, hidden, count, fol = strsplit(SEP, body:sub(2))
		p.locked = locked == "1"
		p.theme = OF.Theme(theme).id
		p.hidden = hidden == "1" and p.locked
		p.count = math.min(9999, math.max(0, math.floor(tonumber(count) or 0)))
		p.fol = fol and math.min(99999, math.max(0, math.floor(tonumber(fol) or 0)))
		p.bio, p.tarifa = OF.Clean(bio, 150), OF.Clean(tarifa, 80)
	end
	p.asked = GetTime()
	OF.Changed("profile", key)
end

function On.l(_, body, key)
	local p = Net.profiles[key]
	if not p or not p.loading or #p.photos >= MAXPHOTOS then return end
	local id, teaser, likes, title, free, f = strsplit(SEP, body)
	if not id:match("^%x%x%x%x%x%x$") or not OF.Codec.Teaser(teaser) then return end
	p.asked = GetTime()
	table.insert(p.photos, 1, { id = id, teaser = teaser, likes = math.min(99999, tonumber(likes) or 0), title = OF.Clean(title, 80), free = free == "1", f = (OF.Filter(f)).id })
	OF.Changed("profile", key)
end

function On.e(_, _, key)
	local p = Net.profiles[key]
	if not p then return end
	p.loading = false
	if not p.closed and Net.Follows(p.name) and not OF.db.told[key] then Net.Follow(p.name, true) end
	if p.locked then -- las gratis, primero: son el gancho
		local a, b = {}, {}
		for _, f in ipairs(p.photos) do table.insert(f.free and a or b, f) end
		for _, f in ipairs(b) do a[#a + 1] = f end
		p.photos = a
	end
	OF.Changed("profile", key)
end

local function canSee(key, id)
	local p = findPhoto(id)
	return allowed(key) or (p and p.free and not OF.db.hidden) or false
end

function On.G(from, body, key)
	if not OF.db.open then return end
	if canSee(key, body:sub(1, 6)) then queuePhoto(from, body:sub(1, 6)) else Net.Send(from, "x" .. body:sub(1, 6) .. "c") end
end

function On.K(from, body, key)
	if not OF.db.open then return end
	local f = fails[key]
	if f and GetTime() - f.t > 600 then f = nil end
	if f and f.n >= 5 then Net.Send(from, "k2") return end -- cinco fallos: diez minutos de espera
	if OF.db.clients[key] then Net.Send(from, "k1") return end
	local code = normal(body)
	for i, c in ipairs(OF.db.codes) do
		if code ~= "" and normal(c) == code then
			table.remove(OF.db.codes, i)
			OF.db.clients[key] = from
			fails[key] = nil
			Net.Send(from, "k1")
			OF.UI.Banner(L"Nuevo cliente", (L"%s ha canjeado su código"):format(OF.Short(from)), "clientes")
			OF.Changed("clients")
			return
		end
	end
	fails[key] = { n = (f and f.n or 0) + 1, t = GetTime() }
	Net.Send(from, "k0")
end

-- El precio solo se manda a quien pide acceso; no aparece en el perfil.
function On.Q(from, _, key)
	if not OF.db.open then return end
	if allowed(key) then Net.Send(from, "k1") return end
	Net.Send(from, "q" .. (OF.Pay and OF.db.price > 0 and OF.Pay.Asked(key) or 0))
end
function On.q(_, body, key)
	local p, n = Net.profiles[key], tonumber(body)
	if not p or not n or n < 0 or n > 1e10 then return end
	p.price = math.floor(n)
	OF.Changed("login", key)
end

-- Solicitudes de acceso, para creadores que no cobran.
function Net.Request(name) Net.Send(name, "A") end
function On.A(from, _, key)
	local db = OF.db
	if not db.open then return end
	if allowed(key) then Net.Send(from, "k1") return end
	if OF.Pay and db.price > 0 then On.Q(from, nil, key) return end
	if db.denied[key] and time() - db.denied[key] < 86400 then Net.Send(from, "k3") return end
	local n = 0
	for _ in pairs(db.requests) do n = n + 1 end
	if not db.requests[key] and n < 30 then
		db.requests[key] = { name = from, t = time() }
		OF.UI.Banner(L"Solicitud de acceso", (L"%s quiere ver tus fotos"):format(OF.Short(from)), "clientes")
		OF.Changed("clients")
	end
	Net.Send(from, "k4")
end
function Net.Answer(key, yes)
	local r = OF.db.requests[key]
	if not r then return end
	OF.db.requests[key] = nil
	if yes then OF.db.clients[key] = r.name else OF.db.denied[key] = time() end
	Net.Send(r.name, yes and "k1" or "k3")
	OF.Changed("clients")
end

function On.k(_, body, key)
	local p, r = Net.profiles[key], body:sub(1, 1)
	if not p then return end
	if r == "1" then p.locked = false end
	p.login = r
	OF.Changed("login", key)
end

function On.R(from, body, key)
	if not OF.db.open or not canSee(key, body:sub(1, 6)) then return end
	local list = {}
	for n in body:sub(7):gmatch("%d+") do if #list < 50 then list[#list + 1] = tonumber(n) end end
	if #list > 0 then queuePhoto(from, body:sub(1, 6), list) end
end

local function mine(id, key)
	local inc = Net.incoming[id]
	return inc and inc.from == key and inc or nil
end

function On.s(_, body, key)
	local id, size, total = strsplit(SEP, body)
	local inc = mine(id, key)
	size, total = tonumber(size), tonumber(total)
	if not inc or not size or not total or size > MAXBYTES or total < 1 or total > 400 then return end
	inc.size, inc.total, inc.last = size, total, GetTime()
end

function On.d(_, body, key)
	local id, seq = body:sub(1, 6), tonumber(body:sub(7, 9))
	local inc = mine(id, key)
	if not inc or not inc.total or not seq or seq < 1 or seq > inc.total or inc.parts[seq] then return end
	inc.parts[seq] = unesc(body:sub(10))
	inc.have, inc.last, inc.tries = inc.have + 1, GetTime(), 0
	while inc.parts[inc.next] do
		inc.stream.data = inc.stream.data .. inc.parts[inc.next]
		inc.next = inc.next + 1
	end
	if inc.have == inc.total then
		Net.incoming[id] = nil
		inc.stream.done = true
		if #inc.stream.data == inc.size and OF.Codec.Header(inc.stream.data) then
			OF.SaveCache(inc)
		else
			inc.failed = true
		end
	end
	OF.Changed("photo", id)
end

function On.x(_, body, key)
	local id = body:sub(1, 6)
	local inc = mine(id, key)
	if not inc then return end
	Net.incoming[id] = nil
	inc.failed, inc.stream.done = true, true
	if body:sub(7, 7) == "c" and Net.profiles[key] then Net.profiles[key].locked = true end
	OF.Changed("photo", id)
end

-- Seguidores: avisan al suscribirse, una vez.
function Net.Follows(name)
	for i, s in ipairs(OF.db.subs) do if OF.Key(s) == OF.Key(name) then return i end end
end
function Net.Follow(name, on)
	local i = Net.Follows(name)
	if on and not i then table.insert(OF.db.subs, 1, name) elseif not on and i then table.remove(OF.db.subs, i) end
	OF.db.told[OF.Key(name)] = on or nil
	Net.Send(name, on and "F1" or "F0")
end
function On.F(from, body, key)
	local db = OF.db
	if body:sub(1, 1) ~= "1" then db.followers[key] = nil
	elseif db.open and not db.followers[key] and OF.Wall.Followers() < 5000 then
		db.followers[key] = from
		OF.UI.Banner(L"Nuevo seguidor", (L"%s se ha suscrito a tu perfil"):format(OF.Short(from)))
	end
	OF.Changed("profile", OF.Key(OF.Me()))
end

function On.H(from, body, key)
	local p = findPhoto(body:sub(1, 6))
	if not p or not OF.db.open then return end
	p.likedBy = p.likedBy or {}
	if p.likedBy[key] then return end
	p.likedBy[key] = true
	p.likes = (p.likes or 0) + 1
	OF.UI.Banner(L"Nuevo me gusta", (L"A %s le gusta «%s»"):format(OF.Short(from), p.title))
	OF.Changed("profile", OF.Key(OF.Me()))
end

function On.O(from, body, key)
	local oid, text = body:sub(1, 6), OF.Clean(body:sub(7), 200)
	if not OF.db.open or not oid:match("^%x+$") or text == "" then return end
	local n = 0
	for _, o in ipairs(OF.db.orders) do
		if not o.out and OF.Key(o.name) == key and o.state == "nuevo" then n = n + 1 end
		if o.id == oid and OF.Key(o.name) == key then return end
	end
	if n >= 3 then return end -- máximo tres encargos pendientes por persona
	table.insert(OF.db.orders, 1, { id = oid, name = from, text = text, state = "nuevo" })
	OF.UI.Banner(L"Nuevo encargo", (L"%s quiere una foto a medida"):format(OF.Short(from)), "encargos")
	OF.Changed("orders")
end

local STATES = { a = "aceptado", r = "rechazado", d = "entregado" }
function On.o(from, body, key)
	local oid, st = body:sub(1, 6), STATES[body:sub(7, 7)]
	for _, o in ipairs(OF.db.orders) do
		if st and o.out and o.id == oid and OF.Key(o.name) == key and o.state ~= st then
			o.state = st
			OF.UI.Banner(L("Encargo " .. st), (L"%s ha respondido a tu encargo"):format(OF.Short(from)), "encargos")
			OF.Changed("orders")
		end
	end
end

function Net.Order(name, text)
	local o = { id = ("%06x"):format(math.random(0, 16777215)), name = name, text = OF.Clean(text, 200), state = "enviado", out = true }
	table.insert(OF.db.orders, 1, o)
	Net.Send(name, "O" .. o.id .. o.text)
end
function Net.SetOrder(o, letter)
	o.state = STATES[letter]
	Net.Send(o.name, "o" .. o.id .. letter)
end

function Net.Receive(prefix, msg, channel, from, target, _, _, name)
	if issecretvalue and (issecretvalue(prefix) or issecretvalue(msg) or issecretvalue(from)) then return end
	if prefix ~= PREFIX or not OF.db then return end
	local wall = channel ~= "WHISPER"
	if wall and not OF.Wall.FromUs(channel, target, name) then return end
	from = OF.FullName(from)
	local key = OF.Key(from)
	if OF.db.blocked[key] and not OF.Admin.Is(key) or OF.IsBanned(key) then return end
	-- Un personaje expulsado solo escucha al administrador.
	if OF.IsBanned(OF.Key(OF.Me())) and not OF.Admin.Is(key) then return end
	if wall and OF.IsMe(from) then return end
	local h = (wall and OF.Wall.On or On)[msg:sub(1, 1)]
	if h then h(from, msg:sub(2), key) end
end

function Net.Init() C_ChatInfo.RegisterAddonMessagePrefix(PREFIX) end
