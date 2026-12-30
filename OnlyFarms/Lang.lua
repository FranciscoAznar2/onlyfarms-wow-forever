-- Idiomas. El texto en español es la clave; las traducciones están en Texts.lua.
local _, OF = ...
OF.Texts = {}
OF.Languages = { { "es", "Español" }, { "en", "English" }, { "fr", "Français" }, { "de", "Deutsch" }, { "ru", "Русский" } }
local AUTO = { esES = "es", esMX = "es", frFR = "fr", deDE = "de", ruRU = "ru" }
local texts

-- Sin elegir idioma se usa el del juego; si no lo tenemos, inglés.
function OF.SetLanguage(id)
	OF.lang = id or AUTO[GetLocale and GetLocale() or "esES"] or "en"
	texts = OF.Texts[OF.lang]
end
function OF.L(s)
	local t = texts and texts[s]
	return type(t) == "string" and t or s
end
-- Plurales: one y many en español, con %s para el número. shown permite abreviarlo.
function OF.N(n, one, many, shown)
	shown = tostring(shown or n)
	local t = texts and texts[many]
	if type(t) ~= "table" then return (n == 1 and one or many):format(shown) end
	local i = n == 1 and 1 or 2
	if OF.lang == "fr" then i = n < 2 and 1 or 2
	elseif OF.lang == "ru" then
		local d, h = n % 10, n % 100
		i = d == 1 and h ~= 11 and 1 or d >= 2 and d <= 4 and (h < 12 or h > 14) and 2 or 3
	end
	return t[i]:format(shown)
end
