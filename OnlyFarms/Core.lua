local ADDON, OF = ...
local L = OF.L

function OF.Print(s) print("|cffb58cffOnlyFarms:|r " .. s) end

function OF.Changed(what, id)
	OF.UI.Changed(what, id)
	if what == "orders" or what == "clients" then OF.Minimap.Update() end
end

function OF.SaveCache(inc)
	local c = OF.db.cache
	table.insert(c, 1, { id = inc.meta.id, title = inc.meta.title, teaser = inc.meta.teaser, from = inc.name, raw = OF.B64(inc.stream.data) })
	while #c > 60 do table.remove(c) end
end
function OF.Cached(id)
	for _, c in ipairs(OF.db.cache) do if c.id == id then return c end end
end

local B = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
function OF.B64(s)
	local out, floor = {}, math.floor
	local function ch(n) return B:sub(n + 1, n + 1) end
	for i = 1, #s, 3 do
		local a, b, c = s:byte(i, i + 2)
		local v = a * 65536 + (b or 0) * 256 + (c or 0)
		out[#out + 1] = ch(floor(v / 262144)) .. ch(floor(v / 4096) % 64) .. (b and ch(floor(v / 64) % 64) or "") .. (c and ch(v % 64) or "")
	end
	return table.concat(out)
end

-- Expulsados por el autor del addon. Añade "nombre-reino" en minúsculas y reparte la nueva versión.
OF.Banned = {
	-- ["pepito-camelot"] = true,
}

-- Bloquea a un creador y borra todo lo suyo de este ordenador.
function OF.Report(name, photo, text)
	OF.Admin.Report(name, photo, text)
	local key = OF.Key(name)
	OF.db.blocked[key] = name
	for i = #OF.db.cache, 1, -1 do if OF.Key(OF.db.cache[i].from) == key then table.remove(OF.db.cache, i) end end
	for i = #OF.db.subs, 1, -1 do if OF.Key(OF.db.subs[i]) == key then table.remove(OF.db.subs, i) end end
	OF.Net.profiles[key], OF.db.cards[key], OF.db.followers[key], OF.db.told[key] = nil, nil, nil, nil
end

-- Solo acepta fotos del carrete, hechas con la cámara del addon en esta cuenta.
function OF.Publish(title, item, free, filter)
	local real = false
	for _, r in ipairs(OF.ReelPhotos()) do if r == item then real = true end end
	if not real then return nil, L"Solo se pueden publicar fotos de tu carrete." end
	local teaser, _, id, body, shot = OF.Codec.Parse(item.c)
	if not teaser or shot ~= item.s then return nil, L"Esta foto está dañada. Descártala y repítela." end
	for _, p in ipairs(OF.db.photos) do if p.id == id then return nil, L"Esa foto ya está publicada." end end
	if OF.IsBanned(OF.Key(OF.Me())) then return nil, L"Tu personaje está expulsado de OnlyFarms." end
	title = OF.Clean(title, 80)
	table.insert(OF.db.photos, { id = id, title = title ~= "" and title or L"Sin título", teaser = teaser, data = body, shot = shot, likes = 0, free = free or nil, f = filter ~= "0" and filter or nil })
	if OF.db.wall and free then OF.Wall.Soon(8) end
	return id
end

local f = CreateFrame("Frame")
f:RegisterEvent("ADDON_LOADED")
f:RegisterEvent("CHAT_MSG_ADDON")
f:RegisterEvent("PLAYER_LOGIN")
f:SetScript("OnEvent", function(self, event, ...)
	if event == "CHAT_MSG_ADDON" then
		OF.Net.Receive(...)
	elseif event == "PLAYER_LOGIN" then
		if OF.db then OF.Camera.Restore(); OF.Minimap.Init(); OF.ReelLogin(); OF.Wall.Login() end
	elseif ... == ADDON then
		OnlyFarmsDB = OnlyFarmsDB or {}
		OF.db = OnlyFarmsDB
		-- Quien ya usaba el addon lo tenía en español.
		if OF.db.lang == nil and OF.db.photos then OF.db.lang = "es" end
		OF.SetLanguage(OF.db.lang)
		for k, v in pairs({ open = false, bio = "", tarifa = L"3 lingotes de torio y un abrazo", photos = {}, cache = {}, orders = {}, blocked = {}, subs = {}, liked = {}, scale = 1, clients = {}, codes = {}, theme = "ashen", price = 0, income = 0, asked = {}, mails = {}, cvars = {}, shots = {}, pending = {}, discarded = {}, requests = {}, denied = {}, followers = {}, told = {}, cards = {}, wall = false, bans = {}, reports = {}, outbox = {}, accounts = {}, tips = {}, tipped = 0, hidden = false, minimap = { angle = 205 } }) do
			if OF.db[k] == nil then OF.db[k] = v end
		end
		-- Versiones anteriores guardaban un guion suelto al final de los nombres.
		for i, s in ipairs(OF.db.subs) do OF.db.subs[i] = (s:gsub("%-$", "")) end
		for _, k in ipairs({ "clients", "blocked", "asked" }) do
			local fix = {}
			for key, v in pairs(OF.db[k]) do fix[(key:gsub("%-$", ""))] = v end
			OF.db[k] = fix
		end
		-- Antes el pago se elegía para todas las fotos a la vez; ahora, en cada una.
		if OF.db.private == false then for _, p in ipairs(OF.db.photos) do p.free = true end end
		OF.db.private = nil
		OF.TextureLimit = OF.db.pieces or OF.TextureLimit
		OF.Net.Init()
		self:UnregisterEvent("ADDON_LOADED")
	end
end)
f:SetScript("OnUpdate", function(_, dt) if OF.db then OF.Wall.Tick(); OF.Admin.Tick(); OF.Net.Pump(dt) end end)

function OnlyFarms_Toggle() OF.UI.Toggle() end
SLASH_ONLYFARMS1, SLASH_ONLYFARMS2 = "/onlyfarms", "/of"
SlashCmdList.ONLYFARMS = function(arg)
	arg = strtrim(arg or "")
	if (arg:lower() == "foto" or arg:lower() == "photo") then OF.Camera.Open()
	elseif arg:lower():match("^piezas") then
		-- Para probar cuánto aguanta cada ordenador. Sin número, vuelve al valor normal.
		local n = tonumber(arg:match("%d+"))
		OF.db.pieces = n and math.max(5000, math.min(60000, n)) or nil
		OF.TextureLimit = OF.db.pieces or 15000
		OF.Print(L"Piezas por foto: " .. OF.TextureLimit)
	elseif arg:lower() == "rafaga" then OF.Camera.Burst() -- mide si se pueden hacer fotos animadas
	elseif arg:lower() == "panel" and OF.Admin.Me() then OF.UI.Ensure(true); OF.UI.Go("panel")
	elseif (arg:lower() == "minimapa" or arg:lower() == "minimap") then OF.Minimap.Toggle()
	elseif arg ~= "" then OF.UI.Visit(arg) else OF.UI.Toggle() end
end
