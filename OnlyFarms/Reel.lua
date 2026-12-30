-- Carrete: fotos que ha convertido el revelador, el programa del escritorio.
-- El juego solo lee archivos al cargar la interfaz, así que todo esto se sabe en ese momento.
local _, OF = ...
local L = OF.L
OF.Reel = OF.Reel or {}
local beat = OF.Latido or 0
OF.Alive = math.abs(time() - beat) < 45 -- el revelador deja la hora cada pocos segundos
OF.SeenRev = beat > 0
OF.OldRev = OF.Alive and (OF.RevVersion or 1) < 2 -- abierto, pero de una versión anterior

local function has(list, v)
	for _, x in ipairs(list) do if x == v then return true end end
	return false
end

-- Fotos por publicar, de la más nueva a la más antigua.
function OF.ReelPhotos()
	local out = {}
	for _, r in ipairs(OF.Reel) do
		local ok = r.i and has(OF.db.shots, r.s) and not OF.db.discarded[r.s]
		for _, p in ipairs(OF.db.photos) do if p.shot == r.s then ok = false end end
		if ok then out[#out + 1] = r end
	end
	return out
end

-- Imagen a calidad completa de una foto propia, si el revelador la tiene todavía.
function OF.FullPicture(photo)
	for _, r in ipairs(OF.Reel) do
		if r.i and photo.data and r.s == photo.shot and r.c:sub(-#photo.data) == photo.data then return ("carrete%02d"):format(r.i) end
	end
end

-- Fotos hechas que el revelador todavía no ha entregado.
function OF.Pending()
	local n = 0
	for _ in pairs(OF.db.pending) do n = n + 1 end
	return n
end

function OF.ReelLogin()
	for _, r in ipairs(OF.Reel) do OF.db.pending[r.s] = nil end
	for s, t in pairs(OF.db.pending) do if time() - t > 2 * 86400 then OF.db.pending[s] = nil end end
	if OF.db.reopen then
		local to = OF.db.reopen
		OF.db.reopen = nil
		OF.UI.Ensure(true)
		OF.UI.Go(to == true and "nueva" or to)
	elseif not OF.Alive and (OF.Pending() > 0 or #OF.db.photos > 0) then
		C_Timer.After(6, function()
			OF.UI.Banner(L"El revelador está cerrado", L"Si vas a hacer fotos, abre «OnlyFarms» en tu escritorio", "nueva")
		end)
	end
end

function OF.Develop()
	if InCombatLockdown() then OF.UI.Banner(L"En combate", L"Espera a que termine para revelar.") return end
	OF.db.reopen = true
	ReloadUI()
end
