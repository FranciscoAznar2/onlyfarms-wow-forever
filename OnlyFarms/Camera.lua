-- Modo cámara: oculta la interfaz, muestra un visor cuadrado y hace la captura del juego.
local _, OF = ...
local L, N = OF.L, OF.N
local Cam = { shots = 0 }
OF.Camera = Cam
local UI = OF.UI
local K = UI.Kit
local C = K.C

-- Todo lo que pinta letras sobre el mundo. Se guarda el valor anterior y se devuelve al salir.
local NAMES = { "UnitNameOwn", "UnitNameNPC", "UnitNameFriendlySpecialNPCName", "UnitNameHostleNPC", "UnitNameInteractiveNPC",
	"UnitNameNonCombatCreatureName", "UnitNameFriendlyPlayerName", "UnitNameFriendlyPetName", "UnitNameFriendlyGuardianName",
	"UnitNameFriendlyTotemName", "UnitNameFriendlyMinionName", "UnitNameEnemyPlayerName", "UnitNameEnemyPetName",
	"UnitNameEnemyGuardianName", "UnitNameEnemyTotemName", "UnitNameEnemyMinionName", "nameplateShowFriends",
	"nameplateShowFriendlyPlayers", "nameplateShowFriendlyNpcs", "nameplateShowEnemies", "chatBubbles", "chatBubblesParty" }
local POSES = { { "DANCE", "Bailar" }, { "FLEX", "Músculo" }, { "WAVE", "Saludar" }, { "BOW", "Reverencia" }, { "KISS", "Beso" },
	{ "SHY", "Timidez" }, { "LAUGH", "Reír" }, { "ROAR", "Rugir" }, { "KNEEL", "Arrodillarse" }, { "SIT", "Sentarse" }, { "SLEEP", "Dormir" } }
local TIMES = { 0, 3, 10 }

local root, bar, guide, active, busy
local pose, delay, hideNames = 1, 2, true

local function put(name, value)
	local ok, old = pcall(GetCVar, name)
	if not ok or old == nil then return end
	local saved = OF.db.cvars
	if saved[name] == nil then saved[name] = old end
	pcall(SetCVar, name, value)
end
-- También se llama al entrar en el juego, por si la última sesión se cerró con la cámara abierta.
function Cam.Restore()
	for name, old in pairs(OF.db.cvars) do pcall(SetCVar, name, old) end
	wipe(OF.db.cvars)
end
local function names()
	if hideNames then for _, n in ipairs(NAMES) do put(n, "0") end
	else Cam.Restore() end
	put("screenshotQuality", "10")
	put("screenshotFormat", "jpeg")
end

local function labels()
	root.pose:Label((L"Pose: %s"):format(L(POSES[pose][2])))
	root.time:Label(TIMES[delay] == 0 and L"Sin espera" or (L"Espera: %d s"):format(TIMES[delay]))
	root.names:Label(hideNames and L"Nombres: no" or L"Nombres: sí")
end

local function build()
	root = CreateFrame("Frame", "OnlyFarmsCamera", nil) -- sin padre: sigue visible con la interfaz oculta
	root:SetFrameStrata("FULLSCREEN_DIALOG")
	root:Hide()
	guide = CreateFrame("Frame", nil, root)
	local line = { 1, 1, 1, .9 }
	local thin = { 1, 1, 1, .28 }
	guide.parts = {}
	for i = 1, 12 do guide.parts[i] = K.Box(guide, 0, 0, 1, 1, i > 8 and thin or line, "ARTWORK") end
	root.count = K.Text(root, 0, 0, 200, 160, 110, C.white, "", "CENTER", "MIDDLE")
	root.msg = K.Text(root, 0, 0, 500, 30, 18, C.white, "", "CENTER", "MIDDLE")

	bar = CreateFrame("Frame", nil, root)
	bar:EnableMouse(true)
	K.Pill(bar, 0, 0, 700, 76, C.panel)
	root.pose = K.Button(bar, 22, 19, 158, 38, "", function()
		DoEmote(POSES[pose][1])
		pose = pose % #POSES + 1
		labels()
	end)
	root.time = K.Button(bar, 188, 19, 118, 38, "", function() delay = delay % #TIMES + 1; labels() end)
	local s = K.at(CreateFrame("Button", nil, bar), bar, 318, 6, 64, 64)
	K.Icon(s, 0, 0, 64, "circle", C.white, "BACKGROUND")
	K.Icon(s, 5, 5, 54, "circle", C.panel, "BORDER")
	local dot = K.Icon(s, 9, 9, 46, "circle", C.white, "ARTWORK")
	s:SetScript("OnEnter", function() dot:SetAlpha(.7) end)
	s:SetScript("OnLeave", function() dot:SetAlpha(1) end)
	s:SetScript("OnClick", function() Cam.Shoot() end)
	root.shutter = s
	root.names = K.Button(bar, 394, 19, 126, 38, "", function() hideNames = not hideNames; names(); labels() end)
	root.exit = K.Button(bar, 528, 19, 150, 38, L"Terminar", function() Cam.Close() end)

	root:SetScript("OnUpdate", function(_, dt)
		if not root.left then return end
		root.left = root.left - dt
		if root.left <= 0 then root.left = nil; Cam.Fire()
		else root.count:SetText(tostring(math.ceil(root.left))) end
	end)
	root:SetScript("OnEvent", function(_, event)
		if event == "PLAYER_REGEN_DISABLED" then if active then Cam.Close() end
		elseif busy then Cam.Done(event == "SCREENSHOT_SUCCEEDED") end
	end)
	for _, e in ipairs({ "SCREENSHOT_SUCCEEDED", "SCREENSHOT_FAILED", "PLAYER_REGEN_DISABLED" }) do root:RegisterEvent(e) end
	-- Escape, Alt+Z o cualquier otra cosa que devuelva la interfaz cierra también la cámara.
	UIParent:HookScript("OnShow", function() if active then Cam.Close() end end)
end

local function layout()
	root:SetScale(UIParent:GetEffectiveScale())
	local w, h = GetScreenWidth(), GetScreenHeight()
	K.at(root, WorldFrame, 0, 0, w, h)
	-- El revelador recorta un cuadrado del alto de la pantalla: el visor enseña justo eso.
	local s, x = h, (w - h) / 2
	K.at(guide, root, x, 0, s, s)
	local L, m = 46, 14
	local p = guide.parts
	local far = s - m
	K.at(p[1], guide, m, m, L, 3); K.at(p[2], guide, m, m, 3, L)
	K.at(p[3], guide, far - L, m, L, 3); K.at(p[4], guide, far - 3, m, 3, L)
	K.at(p[5], guide, m, far - 3, L, 3); K.at(p[6], guide, m, far - L, 3, L)
	K.at(p[7], guide, far - L, far - 3, L, 3); K.at(p[8], guide, far - 3, far - L, 3, L)
	for i = 1, 2 do
		K.at(p[8 + i], guide, m, s * i / 3, s - m * 2, 1)
		K.at(p[10 + i], guide, s * i / 3, m, 1, s - m * 2)
	end
	K.at(bar, root, (w - 700) / 2, h - 100, 700, 76)
	K.at(root.count, root, (w - 200) / 2, h / 2 - 80, 200, 160)
	K.at(root.msg, root, (w - 500) / 2, 26, 500, 30)
end

-- Marca de autenticidad: 8x7 cuadros en blanco y negro en la esquina, fuera del encuadre.
-- El revelador la lee y el addon comprueba que esa captura la hizo él.
local function mark()
	if not root.mark then
		root.mark = CreateFrame("Frame", nil, root)
		root.mark.cells = {}
		for i = 0, 55 do root.mark.cells[i] = K.Box(root.mark, 0, 0, 1, 1, { 0, 0, 0 }, "ARTWORK") end
	end
	local b = {}
	for i = 1, 4 do b[i] = math.random(0, 255) end
	local rows = { 178, b[1], b[2], b[3], b[4], (b[1] * 3 + b[2] * 5 + b[3] * 7 + b[4] * 11 + 90) % 256, 77 }
	local u = GetScreenHeight() / 64
	K.at(root.mark, root, 0, 0, u * 8, u * 7)
	for r = 0, 6 do for c = 0, 7 do
		local v = math.floor(rows[r + 1] / 2 ^ (7 - c)) % 2
		local cell = root.mark.cells[r * 8 + c]
		K.at(cell, root.mark, c * u, r * u, u, u)
		cell:SetVertexColor(v, v, v, 1)
	end end
	root.mark:Show()
	return ("%02x%02x%02x%02x"):format(b[1], b[2], b[3], b[4])
end

local function chrome(shown) guide:SetShown(shown); bar:SetShown(shown); root.msg:SetShown(shown) end

function Cam.Open()
	if active then return end
	UI.Ensure()
	if InCombatLockdown() then UI.Banner(L"En combate", L"Espera a que termine para abrir la cámara.") return end
	if not root then build() end
	active, busy, Cam.shots = true, false, 0
	names(); labels(); layout()
	root.left = nil
	root.count:SetText("")
	root.msg:SetText(OF.Alive and L"Encuadra dentro del cuadrado. Escape para salir." or L"Abre «OnlyFarms» en tu escritorio para poder revelar las fotos.")
	chrome(true)
	UIParent:Hide()
	root:Show()
end

function Cam.Shoot()
	if busy then return end
	busy = true
	bar:Hide(); root.msg:Hide()
	if TIMES[delay] == 0 then Cam.Fire() else root.left = TIMES[delay] end
end

function Cam.Fire()
	root.count:SetText("")
	chrome(false)
	Cam.code = mark()
	-- Un respiro para que el visor desaparezca de la pantalla antes de la captura.
	C_Timer.After(.15, function()
		if not active then return end
		Cam.file = date("%H:%M:%S")
		Screenshot()
		local n = Cam.shots
		C_Timer.After(3, function() if active and busy and Cam.shots == n then Cam.Done(false) end end)
	end)
end

function Cam.Done(ok)
	busy = false
	root.mark:Hide()
	if ok then
		Cam.shots, Cam.last = Cam.shots + 1, Cam.file
		table.insert(OF.db.shots, 1, Cam.code)
		OF.db.pending[Cam.code] = time()
		while #OF.db.shots > 200 do table.remove(OF.db.shots) end
	end
	if not active then return end
	chrome(true)
	root.msg:SetText(ok and (L"Foto guardada. Llevas %d."):format(Cam.shots) or L"No se pudo guardar la captura. Prueba otra vez.")
end

-- Prueba para las fotos animadas: seis capturas seguidas y cuánto tarda el juego en cada una.
function Cam.Burst()
	if active or Cam.burst or InCombatLockdown() then return end
	local b = { ms = {}, worst = 0, ok = 0 }
	Cam.burst = b
	put("screenshotQuality", "10")
	put("screenshotFormat", "jpeg")
	local f = CreateFrame("Frame")
	f:RegisterEvent("SCREENSHOT_SUCCEEDED")
	f:RegisterEvent("SCREENSHOT_FAILED")
	local n, wait, sent, begun = 0, .3, nil, GetTime()
	f:SetScript("OnEvent", function(_, e)
		if not sent then return end
		b.ms[#b.ms + 1] = math.floor((GetTime() - sent) * 1000 + .5)
		if e == "SCREENSHOT_SUCCEEDED" then b.ok = b.ok + 1 end
		sent = nil
	end)
	f:SetScript("OnUpdate", function(_, dt)
		if n > 0 then b.worst = math.max(b.worst, math.floor(dt * 1000)) end
		wait = wait - dt
		if sent and GetTime() - sent < 3 then return end
		if wait > 0 then return end
		if n < 6 then n, wait, sent = n + 1, .2, GetTime(); Screenshot() return end
		f:SetScript("OnUpdate", nil)
		f:UnregisterAllEvents()
		Cam.Restore()
		UIParent:Show()
		Cam.burst = nil
		b.total = math.floor((GetTime() - begun) * 1000)
		OF.db.burst = b
		OF.Print((L"Prueba de ráfaga: %d de 6 capturas en %.1f s. Pausa más larga: %d ms. Por captura: %s ms."):format(b.ok, b.total / 1000, b.worst, table.concat(b.ms, ", ")))
	end)
	UIParent:Hide()
end

function Cam.Close()
	if not active then return end
	active, busy = false, false
	root.left = nil
	if root.mark then root.mark:Hide() end
	root:Hide()
	Cam.Restore()
	if not UIParent:IsShown() then UIParent:Show() end
	UI.Ensure(true)
	UI.Go("nueva")
	if Cam.shots > 0 then UI.Banner(N(Cam.shots, "%s foto guardada", "%s fotos guardadas"), L"Pulsa «Revelar fotos» para verlas.") end
end
