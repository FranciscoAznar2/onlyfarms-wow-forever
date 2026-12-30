-- Botón del minimapa. Clic: abrir el móvil. Clic derecho: cámara. Arrastrar: moverlo por el borde.
local ADDON, OF = ...
local M = {}
OF.Minimap = M
local btn
-- Cuadrantes redondeados según la forma del minimapa que anuncian otros addons.
local SHAPES = {
	ROUND = { true, true, true, true }, SQUARE = { false, false, false, false },
	["CORNER-TOPLEFT"] = { false, false, false, true }, ["CORNER-TOPRIGHT"] = { false, false, true, false },
	["CORNER-BOTTOMLEFT"] = { false, true, false, false }, ["CORNER-BOTTOMRIGHT"] = { true, false, false, false },
	["SIDE-LEFT"] = { false, true, false, true }, ["SIDE-RIGHT"] = { true, false, true, false },
	["SIDE-TOP"] = { false, false, true, true }, ["SIDE-BOTTOM"] = { true, true, false, false },
	["TRICORNER-TOPLEFT"] = { false, true, true, true }, ["TRICORNER-TOPRIGHT"] = { true, false, true, true },
	["TRICORNER-BOTTOMLEFT"] = { true, true, false, true }, ["TRICORNER-BOTTOMRIGHT"] = { true, true, true, false },
}

local function place()
	local a = math.rad(OF.db.minimap.angle)
	local x, y = math.cos(a), math.sin(a)
	local q = (x < 0 and 2 or 1) + (y > 0 and 2 or 0)
	local shape = SHAPES[GetMinimapShape and GetMinimapShape() or "ROUND"] or SHAPES.ROUND
	local w, h = Minimap:GetWidth() / 2 + 5, Minimap:GetHeight() / 2 + 5
	if shape[q] then x, y = x * w, y * h
	else
		local dw, dh = math.sqrt(2) * w - 10, math.sqrt(2) * h - 10
		x, y = math.max(-w, math.min(x * dw, w)), math.max(-h, math.min(y * dh, h))
	end
	btn:ClearAllPoints()
	btn:SetPoint("CENTER", Minimap, "CENTER", x, y)
end

local function drag()
	local mx, my = Minimap:GetCenter()
	local cx, cy = GetCursorPosition()
	local s = Minimap:GetEffectiveScale()
	OF.db.minimap.angle = math.deg(math.atan2(cy / s - my, cx / s - mx)) % 360
	place()
end

local function newRequests()
	local n = 0
	for _ in pairs(OF.db.requests) do n = n + 1 end
	return n
end

local function newOrders()
	local n = 0
	for _, o in ipairs(OF.db.orders) do if not o.out and o.state == "nuevo" then n = n + 1 end end
	return n
end

local function tooltip()
	GameTooltip:SetOwner(btn, "ANCHOR_LEFT")
	GameTooltip:AddLine("OnlyFarms")
	local n = newOrders()
	if n > 0 then GameTooltip:AddLine(n == 1 and "Tienes 1 encargo nuevo" or ("Tienes %d encargos nuevos"):format(n), 1, .82, .4) end
	local q = newRequests()
	if q > 0 then GameTooltip:AddLine(q == 1 and "1 persona pide acceso" or ("%d personas piden acceso"):format(q), 1, .82, .4) end
	GameTooltip:AddLine("Clic: abrir el móvil", 1, 1, 1)
	GameTooltip:AddLine("Clic derecho: hacer una foto", 1, 1, 1)
	GameTooltip:AddLine("Arrastrar: mover el botón", 1, 1, 1)
	GameTooltip:Show()
end

function M.Update()
	if not btn then return end
	btn:SetShown(not OF.db.minimap.hide)
	btn.dot:SetShown(newOrders() + newRequests() > 0)
end

function M.Toggle()
	OF.db.minimap.hide = not OF.db.minimap.hide
	M.Update()
	OF.Print(OF.db.minimap.hide and "Botón del minimapa oculto. Escribe /of minimapa para recuperarlo." or "Botón del minimapa visible.")
end

function M.Init()
	if btn or not Minimap then return end
	btn = CreateFrame("Button", "OnlyFarmsMinimapButton", Minimap)
	M.button = btn
	btn:SetSize(31, 31)
	btn:SetFrameStrata("MEDIUM")
	btn:SetFrameLevel(8)
	btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	btn:RegisterForDrag("LeftButton")
	btn:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
	local icon = btn:CreateTexture(nil, "ARTWORK")
	icon:SetTexture("Interface\\AddOns\\" .. ADDON .. "\\img\\round.tga")
	icon:SetSize(21, 21)
	icon:SetPoint("TOPLEFT", btn, "TOPLEFT", 5, -5)
	local ring = btn:CreateTexture(nil, "OVERLAY")
	ring:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
	ring:SetSize(53, 53)
	ring:SetPoint("TOPLEFT", btn, "TOPLEFT", 0, 0)
	-- Punto de aviso en un marco propio, para que quede sobre el aro.
	btn.dot = CreateFrame("Frame", nil, btn)
	btn.dot:SetSize(10, 10)
	btn.dot:SetPoint("TOPLEFT", btn, "TOPLEFT", 21, -1)
	local d = btn.dot:CreateTexture(nil, "OVERLAY")
	d:SetTexture("Interface\\AddOns\\" .. ADDON .. "\\img\\circle.tga")
	d:SetVertexColor(1, .25, .3, 1)
	d:SetSize(10, 10)
	d:SetPoint("TOPLEFT", btn.dot, "TOPLEFT", 0, 0)

	btn:SetScript("OnClick", function(_, b)
		GameTooltip:Hide()
		if b == "RightButton" then OF.Camera.Open() else OF.UI.Toggle() end
	end)
	btn:SetScript("OnEnter", tooltip)
	btn:SetScript("OnLeave", function() GameTooltip:Hide() end)
	btn:SetScript("OnDragStart", function() GameTooltip:Hide(); btn:SetScript("OnUpdate", drag) end)
	btn:SetScript("OnDragStop", function() btn:SetScript("OnUpdate", nil) end)
	place()
	M.Update()
end
