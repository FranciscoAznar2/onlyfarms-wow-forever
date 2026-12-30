-- Filtros. No cambian la foto: solo cómo se pinta, así que se pueden quitar y no pierde calidad.
-- gray: cuánto color se quita. tint: por cuánto se multiplica. lift: luz que se suma. vig: bordes oscuros.
local _, OF = ...
local WHITE = "Interface\\Buttons\\WHITE8X8"
local N = { 1, 1, 1 }
OF.Filters = {
	{ id = "0", name = "Original", gray = 0, tint = N },
	{ id = "1", name = "Blanco y negro", gray = 1, tint = N, vig = .5 },
	{ id = "2", name = "Pergamino", gray = 1, tint = { 1, .85, .62 }, lift = { .07, .04, .01 }, vig = .45 },
	{ id = "3", name = "Taberna", gray = .1, tint = { 1, .86, .66 }, lift = { .06, .025, 0 }, vig = .35 },
	{ id = "4", name = "Vallefresno", gray = .3, tint = { .84, .74, 1 }, lift = { .03, .01, .08 }, vig = .35 },
	{ id = "5", name = "Cuna del Invierno", gray = .4, tint = { .8, .93, 1 }, lift = { .02, .05, .09 } },
	{ id = "6", name = "Entrañas", gray = .45, tint = { .78, 1, .66 }, lift = { 0, .035, 0 }, vig = .5 },
	{ id = "7", name = "Medianoche", gray = .5, tint = { .5, .6, .95 }, lift = { 0, .01, .05 }, vig = .7 },
	{ id = "8", name = "Sueño", gray = .15, tint = { 1, .93, .97 }, lift = { .13, .1, .12 } },
}
function OF.Filter(id)
	for i, f in ipairs(OF.Filters) do if f.id == id then return f, i end end
	return OF.Filters[1], 1
end

-- Color ya filtrado, en 0..1. Se usa en las fotos de otros, que se pintan punto a punto.
function OF.FilterRGB(f, r, g, b)
	local y = (.3 * r + .59 * g + .11 * b) * f.gray
	local k, t = 1 - f.gray, f.tint
	return (r * k + y) * t[1], (g * k + y) * t[2], (b * k + y) * t[3]
end
-- Lo mismo para una imagen del juego.
function OF.FilterTexture(tex, f)
	if tex.SetDesaturation then tex:SetDesaturation(f.gray) elseif tex.SetDesaturated then tex:SetDesaturated(f.gray > .5) end
	tex:SetVertexColor(f.tint[1], f.tint[2], f.tint[3], 1)
end
-- Capa de luz y bordes, igual para las dos.
function OF.NewFilterLayer(parent, x, y, size, level)
	local l = CreateFrame("Frame", nil, parent)
	l:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
	l:SetSize(size, size)
	l:SetFrameLevel(level)
	local function tex(path, layer)
		local t = l:CreateTexture(nil, layer)
		t:SetTexture(path)
		t:SetPoint("TOPLEFT", l, "TOPLEFT", 0, 0)
		t:SetSize(size, size)
		return t
	end
	local lift, vig = tex(WHITE, "ARTWORK"), tex("Interface\\AddOns\\OnlyFarms\\img\\vignette.tga", "OVERLAY")
	lift:SetBlendMode("ADD")
	vig:SetVertexColor(1, 1, 1, 1)
	function l:Set(f)
		lift:SetShown(f.lift ~= nil)
		if f.lift then lift:SetVertexColor(f.lift[1], f.lift[2], f.lift[3], 1) end
		vig:SetShown(f.vig ~= nil)
		vig:SetAlpha(f.vig or 0)
	end
	return l
end
