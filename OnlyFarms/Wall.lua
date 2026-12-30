-- Muro: quién tiene fotos públicas y cuáles gustan más.
-- No hay servidor. Cada creador que quiere salir se anuncia en un canal oculto y los demás lo apuntan.
-- Los me gusta y los seguidores los cuenta el addon de cada creador.
local _, OF = ...
local Wall = { asked = -999, said = -999, heard = {} }
OF.Wall = Wall
local Net = OF.Net
local CHAN, SEP = "OnlyFarmsMuro", "\031"
local BEST, MAXCARDS, WEEK = 3, 150, 7 * 86400
local online = {} -- a quién se ha oído en esta sesión

local function secret(v) return issecretvalue and issecretvalue(v) end
local function channel()
	local id = GetChannelName(CHAN)
	return type(id) == "number" and id > 0 and id or nil
end

-- Canal --------------------------------------------------------------------
function Wall.Join()
	if channel() or not JoinTemporaryChannel then return end
	pcall(JoinTemporaryChannel, CHAN)
	C_Timer.After(2, function() -- que no aparezca en ninguna ventana de chat
		for i = 1, NUM_CHAT_WINDOWS or 10 do
			local f = _G["ChatFrame" .. i]
			if f and f.RemoveChannel then pcall(f.RemoveChannel, f, CHAN)
			elseif f and ChatFrame_RemoveChannel then pcall(ChatFrame_RemoveChannel, f, CHAN) end
		end
	end)
end
-- Si el canal no está disponible, al menos se entera la hermandad.
function Wall.Route()
	local id = channel()
	if id then return "CHANNEL", id end
	if IsInGuild and IsInGuild() then return "GUILD" end
end
function Wall.FromUs(kind, target, name)
	if kind ~= "CHANNEL" then return kind == "GUILD" end
	if secret(target) or secret(name) then return false end
	return (tostring(name or "") .. " " .. tostring(target or "")):lower():find(CHAN:lower(), 1, true) ~= nil
end

-- Anunciarse ---------------------------------------------------------------
function Wall.Public() return OF.db.open and not OF.db.hidden and not OF.IsBanned(OF.Key(OF.Me())) end
function Wall.Followers()
	local n = 0
	for _ in pairs(OF.db.followers) do n = n + 1 end
	return n
end
local function best()
	local list, total = {}, 0
	for i, p in ipairs(OF.db.photos) do
		total = total + (p.likes or 0)
		if p.free then list[#list + 1] = { p = p, i = i } end
	end
	table.sort(list, function(a, b)
		if (a.p.likes or 0) ~= (b.p.likes or 0) then return (a.p.likes or 0) > (b.p.likes or 0) end
		return a.i > b.i
	end)
	return list, total
end
function Wall.Announce()
	Wall.due = nil
	if not OF.db.wall or not Wall.Public() or not Wall.Route() then return end
	local list, total = best()
	local head = table.concat({ Wall.Followers(), total, OF.db.theme }, SEP)
	for i = 1, math.min(BEST, #list) do
		local p = list[i].p
		Net.Send("#", "W" .. table.concat({ i, head, p.id, p.teaser, p.likes or 0, p.f or "0", OF.Clean(p.title, 40) }, SEP))
	end
	Wall.said = GetTime()
end
-- Reparte las respuestas en el tiempo para que no hablen todos a la vez.
function Wall.Soon(sec)
	if Wall.due then return end
	Wall.due = GetTime() + sec
end
function Wall.Ask()
	Wall.Join()
	if GetTime() - Wall.asked < 60 then return end
	Wall.asked = GetTime()
	C_Timer.After(channel() and 0 or 3, function() if Wall.Route() then Net.Send("#", "w") end end)
end
function Wall.Set(on)
	OF.db.wall = on
	if on then Wall.Join(); Wall.Soon(4) end
	OF.Changed("wall")
end
function Wall.Tick()
	local now = GetTime()
	if Wall.due and now >= Wall.due then Wall.Announce() end
	if OF.db.wall and not Wall.due and now - Wall.said > 600 then Wall.Soon(math.random(5, 60)) end
end
function Wall.Login()
	local now = time()
	for k, c in pairs(OF.db.cards) do if now - c.t > WEEK or OF.db.blocked[k] or OF.IsBanned(k) then OF.db.cards[k] = nil end end
	-- Se espera a que el juego entre en General y Comercio, para no quitarles el número.
	-- Entran todos, salgan o no en el muro: por ahí llega la lista de expulsados.
	C_Timer.After(20, function() Wall.Join(); Wall.said = GetTime() - 600 end)
end

-- Escuchar -----------------------------------------------------------------
local On = {}
Wall.On = On
function On.w()
	Wall.asked = math.max(Wall.asked, GetTime() - 30) -- otro ya ha preguntado
	if OF.db.wall and GetTime() - Wall.said > 120 then Wall.Soon(math.random() * 9) end
end
local function num(v, top) return math.min(top, math.max(0, math.floor(tonumber(v) or 0))) end
function On.W(from, body, key)
	local h = Wall.heard[key]
	if not h or GetTime() - h.t > 60 then h = { t = GetTime(), n = 0 }; Wall.heard[key] = h end
	h.n = h.n + 1
	if h.n > 9 then return end
	local i, fol, total, theme, id, teaser, likes, f, title = strsplit(SEP, body)
	i = num(i, 99)
	if i < 1 or i > BEST or not (id or ""):match("^%x%x%x%x%x%x$") or not teaser or not OF.Codec.Teaser(teaser) then return end
	local cards = OF.db.cards
	local c = cards[key]
	if not c then
		local n, oldest = 0, nil
		for k, v in pairs(cards) do
			n = n + 1
			if not oldest or v.t < cards[oldest].t then oldest = k end
		end
		if n >= MAXCARDS then cards[oldest] = nil end
		c = { photos = {} }
		cards[key] = c
	end
	if i == 1 then c.photos = {} end
	c.name, c.t, c.fol, c.likes, c.theme = from, time(), num(fol, 99999), num(total, 999999), OF.Theme(theme).id
	c.photos[i] = { id = id, teaser = teaser, likes = num(likes, 99999), f = (OF.Filter(f)).id, title = OF.Clean(title or "", 40), free = true }
	online[key] = GetTime()
	OF.Changed("wall")
end

-- Listas para la pantalla ----------------------------------------------------
function Wall.Online(key) return key == OF.Key(OF.Me()) or (online[key] ~= nil and GetTime() - online[key] < 900) end
local function mine()
	if not OF.db.wall or not Wall.Public() then return end
	local list, total = best()
	if #list == 0 then return end
	local c = { name = OF.Me(), t = time(), fol = Wall.Followers(), likes = total, photos = {} }
	for i = 1, math.min(BEST, #list) do c.photos[i] = list[i].p end
	return c
end
local function each(fn)
	local me = mine()
	if me then fn(OF.Key(me.name), me) end
	for k, c in pairs(OF.db.cards) do if not OF.db.blocked[k] and not OF.IsBanned(k) and not OF.IsMe(c.name) then fn(k, c) end end
end
-- Primero quien está conectado, que es a quien se le pueden pedir fotos.
local function order(list, a1, a2)
	table.sort(list, function(a, b)
		if a.on ~= b.on then return a.on end
		if a[a1] ~= b[a1] then return a[a1] > b[a1] end
		if a[a2] ~= b[a2] then return a[a2] > b[a2] end
		return a.sort < b.sort
	end)
	return list
end
function Wall.Photos()
	local out = {}
	each(function(k, c)
		for i = 1, BEST do
			local p = c.photos[i]
			if p then out[#out + 1] = { photo = p, name = c.name, t = c.t, on = Wall.Online(k), likes = p.likes or 0, fol = c.fol, sort = k .. i } end
		end
	end)
	return order(out, "likes", "fol")
end
function Wall.Creators()
	local out = {}
	each(function(k, c) out[#out + 1] = { name = c.name, t = c.t, on = Wall.Online(k), likes = c.likes, fol = c.fol, sort = k } end)
	return order(out, "fol", "likes")
end
