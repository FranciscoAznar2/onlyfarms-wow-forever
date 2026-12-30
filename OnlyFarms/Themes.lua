-- Temas: seis paletas con portada propia. Los colores van en hexadecimal.
local _, OF = ...
OF.Themes = {
	{ id = "ashen", name = "Vallefresno", bg = "ffffff", ink = "211730", muted = "6b617a", line = "e3deeb", field = "f2f0f6", accent = "6333ad", dark = "471f85", link = "471f85", soft = "f0e8fa", panel = "211430", peach = "ffd166" },
	{ id = "elwynn", name = "Elwynn", bg = "fffdf4", ink = "22301a", muted = "5f684c", line = "e2e2cc", field = "f1f0df", accent = "3b7a2e", dark = "255a1f", link = "255a1f", soft = "e5f1d8", panel = "1d2c16", peach = "ffd75e" },
	{ id = "durotar", name = "Durotar", bg = "fff8f1", ink = "33170d", muted = "7a5c4d", line = "ecd9ca", field = "f7e9de", accent = "b83a1b", dark = "8a2410", link = "8a2410", soft = "fbe3d6", panel = "2e130a", peach = "ffc46b" },
	{ id = "winter", name = "Cuna del Invierno", bg = "f8fcff", ink = "14283a", muted = "526776", line = "d5e3ec", field = "e8f1f7", accent = "2c6a94", dark = "1b4a6c", link = "1b4a6c", soft = "dcedf7", panel = "10273a", peach = "bfe6ff" },
	{ id = "blackrock", name = "Roca Negra", bg = "1d1715", ink = "f6e9df", muted = "b5a196", line = "40332d", field = "2e2521", accent = "c74510", dark = "8f2c08", link = "ff9a5c", soft = "3d2a21", panel = "4a332a", peach = "ffc46b" },
	{ id = "undercity", name = "Entrañas", bg = "14191a", ink = "e6f0e2", muted = "9bad9c", line = "2f3b38", field = "212a2a", accent = "3a7a35", dark = "2a5a2a", link = "9fe070", soft = "24352a", panel = "2c3f39", peach = "c8f06e" },
}
function OF.Theme(id)
	for _, t in ipairs(OF.Themes) do if t.id == id then return t end end
	return OF.Themes[1]
end
