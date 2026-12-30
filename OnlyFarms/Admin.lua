-- Moderación. El administrador recibe las denuncias y puede expulsar personajes.
-- El juego garantiza quién envía cada mensaje, así que nadie más puede dar estas órdenes.
local _, OF = ...
local L = OF.L
OF.ADMIN = "Jevymetalero Trencapomes"
local A = { last = -999, given = {}, spam = {} }
OF.Admin = A
local Net, SEP = OF.Net, "\031"

function A.Is(key) return key == OF.Key(OF.ADMIN) end
function A.Me() return OF.IsMe(OF.ADMIN) end
function OF.IsBanned(key)
	local b = OF.db.bans[key]
	return OF.Banned[key] == true or (b ~= nil and b.on == true)
end

-- Lista de expulsados --------------------------------------------------------
-- Cada cambio lleva un número que siempre sube: así se sabe qué le falta a cada uno.
local function state()
	local n, v = 0, 0
	for _, b in pairs(OF.db.bans) do n, v = n + 1, math.max(v, b.v) end
	return v, n
end
local function line(b) return "B" .. table.concat({ b.v, b.on and 1 or 0, b.name }, SEP) end
local function apply(name, on, v)
	local key = OF.Key(name)
	OF.db.bans[key] = { name = name, on = on, v = v, t = time() }
	if on then Net.profiles[key], OF.db.cards[key] = nil, nil end
	if key == OF.Key(OF.Me()) then
		OF.UI.Banner(on and L"Has sido expulsado" or L"Has vuelto a OnlyFarms", on and L"Los demás ya no ven tu perfil." or L"Tu perfil vuelve a estar disponible.")
	end
	OF.Changed("wall"); OF.Changed("admin")
end
function A.Set(name, on)
	name = OF.FullName(OF.Clean(name, 60))
	if not A.Me() or not name or A.Is(OF.Key(name)) then return false end
	apply(name, on, math.max(time(), (state()) + 1))
	OF.db.reports[OF.Key(name)] = nil
	Net.Send("#", line(OF.db.bans[OF.Key(name)]))
	return true
end

-- Denuncias ------------------------------------------------------------------
-- Se guardan hasta que el administrador esté conectado.
function A.Report(name, photo, text)
	local key = OF.Key(name)
	if A.Is(key) then return end
	OF.db.outbox[key] = { name = name, id = photo and photo.id, teaser = photo and photo.teaser, title = photo and photo.title or text }
	A.Flush()
end
function A.Flush()
	if A.Me() then
		for k, r in pairs(OF.db.outbox) do A.Add(OF.Me(), OF.Key(OF.Me()), r); OF.db.outbox[k] = nil end
		return
	end
	if GetTime() - A.last > 700 then return end -- hace rato que no se le oye
	for _, r in pairs(OF.db.outbox) do
		if not r.sent or GetTime() - r.sent > 120 or r.sent > GetTime() then
			r.sent = GetTime()
			Net.Send(OF.ADMIN, "Z" .. table.concat({ OF.Clean(r.name, 60), r.id or "", r.teaser or "", OF.Clean(r.title or "", r.teaser and 40 or 150) }, SEP))
		end
	end
end
function A.Add(from, fkey, r)
	local key = OF.Key(r.name)
	if A.Is(key) or OF.IsBanned(key) then return end
	local list = OF.db.reports
	local x = list[key]
	if not x then
		local n = 0
		for _ in pairs(list) do n = n + 1 end
		if n >= 100 then return end
		x = { name = OF.FullName(r.name), by = {} }
		list[key] = x
	end
	local new = not x.by[fkey]
	x.by[fkey], x.t = from, time()
	if r.teaser and OF.Codec.Teaser(r.teaser) then x.teaser, x.id, x.title = r.teaser, r.id, r.title
	elseif r.title and r.title ~= "" and not x.teaser then x.title = r.title end
	if new then OF.UI.Banner(L"Nueva denuncia", (L"%s denuncia a %s"):format(OF.Short(from), OF.Short(x.name)), "panel") end
	OF.Changed("admin")
end
function A.Reports()
	local out = {}
	for k, r in pairs(OF.db.reports) do
		local n, who = 0, {}
		for _, name in pairs(r.by) do n = n + 1; who[n] = OF.Short(name) end
		table.sort(who)
		out[#out + 1] = { key = k, name = r.name, n = n, who = table.concat(who, ", "), title = r.title, teaser = r.teaser, t = r.t }
	end
	table.sort(out, function(a, b) if a.n ~= b.n then return a.n > b.n end if a.t ~= b.t then return a.t > b.t end return a.key < b.key end)
	return out
end
function A.Bans()
	local out = {}
	for k, b in pairs(OF.db.bans) do if b.on then out[#out + 1] = { key = k, name = b.name, t = b.t } end end
	table.sort(out, function(a, b) if a.t ~= b.t then return a.t > b.t end return a.key < b.key end)
	return out
end

-- Cuentas: perfiles abiertos cuyo dueño ha aceptado las normas. Quien solo mira no aparece.
function A.Accounts()
	local out = {}
	for k, c in pairs(OF.db.accounts) do
		if not OF.IsBanned(k) then out[#out + 1] = { key = k, name = c.name, hidden = c.hidden, photos = c.photos, fol = c.fol, t = c.t, on = c.heard ~= nil and c.heard <= GetTime() and GetTime() - c.heard < 2100 } end
	end
	table.sort(out, function(a, b) if a.on ~= b.on then return a.on end if a.photos ~= b.photos then return a.photos > b.photos end return a.key < b.key end)
	return out
end
local function present()
	local db = OF.db
	if not db.open or not db.rules or GetTime() - (A.told or -9999) < 1800 then return end
	A.told = GetTime()
	Net.Send(OF.ADMIN, "a" .. table.concat({ db.hidden and 1 or 0, #db.photos, OF.Wall.Followers() }, SEP))
end
function Net.On.a(from, body, key)
	if not A.Me() then return end
	local list = OF.db.accounts
	if not list[key] then
		local n = 0
		for k, c in pairs(list) do if time() - c.t > 30 * 86400 then list[k] = nil else n = n + 1 end end
		if n >= 1000 then return end
	end
	local h, p, f = strsplit(SEP, body)
	local function num(v) return math.min(99999, math.max(0, math.floor(tonumber(v) or 0))) end
	list[key] = { name = from, hidden = h == "1", photos = num(p), fol = num(f), t = time(), heard = GetTime() }
	OF.Changed("admin")
end

-- Mensajes -------------------------------------------------------------------
-- Al administrador se le oye por el canal cada cinco minutos: manda el estado de la lista.
function A.Tick()
	if not A.Me() or GetTime() - (A.said or -999) < 300 or not OF.Wall.Route() then return end
	A.said = GetTime()
	local v, n = state()
	Net.Send("#", "D" .. v .. SEP .. n)
end
local function heard(_, body, key)
	if not A.Is(key) then return end
	A.last = GetTime()
	local v, n = strsplit(SEP, body)
	v, n = tonumber(v) or 0, tonumber(n) or 0
	local mv, mn = state()
	if v > mv or n > mn then
		local from = n > mn and mn > 0 and 0 or mv
		C_Timer.After(math.random() * 20, function() Net.Send(OF.ADMIN, "b" .. from) end)
	end
	C_Timer.After(1 + math.random() * 20, function() A.Flush(); present() end)
end
local function ban(_, body, key)
	if not A.Is(key) then return end
	A.last = GetTime()
	local v, on, name = strsplit(SEP, body)
	v, name = tonumber(v), OF.FullName(OF.Clean(name, 60))
	if not v or not name or A.Is(OF.Key(name)) then return end
	local old = OF.db.bans[OF.Key(name)]
	if old and old.v >= v then return end
	apply(name, on == "1", v)
end
OF.Wall.On.D, OF.Wall.On.B, Net.On.B = heard, ban, ban

function Net.On.b(from, body, key)
	if not A.Me() or (A.given[key] and GetTime() - A.given[key] < 60) then return end
	A.given[key] = GetTime()
	local since, list = tonumber(body) or 0, {}
	for _, b in pairs(OF.db.bans) do if b.v > since then list[#list + 1] = b end end
	table.sort(list, function(a, b) return a.v < b.v end)
	for i = 1, math.min(60, #list) do Net.Send(from, line(list[i])) end
end
function Net.On.Z(from, body, key)
	if not A.Me() then return end
	local s = A.spam[key]
	if not s or GetTime() - s.t > 600 then s = { t = GetTime(), n = 0 }; A.spam[key] = s end
	s.n = s.n + 1
	if s.n > 5 then return end -- cinco denuncias por persona cada diez minutos
	local name, id, teaser, title = strsplit(SEP, body)
	name = OF.FullName(OF.Clean(name, 60))
	if not name then return end
	A.Add(from, key, { name = name, id = id, teaser = teaser, title = OF.Clean(title or "", 150) })
	Net.Send(from, "z" .. name)
end
function Net.On.z(_, body, key)
	if A.Is(key) then OF.db.outbox[OF.Key(OF.Clean(body, 60))] = nil end
end
