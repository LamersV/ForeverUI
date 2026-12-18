--[[
	ForeverMap: the buttons and the size of the world map window.

	  * buttons in the map's top right corner: zoom in, zoom out and center on the character
	    (our own map's, OwnMap.lua: the game's map is not zoomed from our code, see below),
	    our own map on or off, the filter, the markers
	  * size: a grip in the bottom right corner makes the window bigger or smaller. What is kept
	    is how much was added to the game's own size, so the quest log beside the map still
	    opens and closes as the game lays it out (the game sets the window's size each time,
	    and fits its map to it right after: never from our code)

	Off while OpenMap is loaded: it zooms and sizes the same window its own way.

	Look: the theme's buttons (Skin.Box "button": dark box, soft gold rim, brighter under the
	mouse); a toggle that is on (our own map, the markers while choosing or placing) keeps
	its rim in the accent.
--]]

local _, F = ...
local ns = F.Map
local L = ns.L

F.AddStrings({
	-- settings
	DETAIL_ALWAYS = "3D map",
	DETAIL_ALWAYS_ON = "On: the minimap's pictures at any zoom.",
	DETAIL_ALWAYS_OFF = "Off: they come in as you zoom in.",
	ZOOM_IN = "Zoom in",
	ZOOM_OUT = "Zoom out",
	ZOOM_WHEEL = "Or the mouse wheel over the map (towards the cursor).",
	ZOOM_CENTER = "Center on you",
	ZOOM_CENTER_TIP = "And follow you as you walk (zooming with the wheel elsewhere, dragging or clicking the map stops it). From another map, it goes back to the one you are in.",
	RESIZE_MAP = "Resize the map",
	RESIZE_MAP_TIP = "Drag to make the window bigger or smaller (the map keeps its shape).",
	OWN_MAP_IS_ON = "On: ForeverUI draws the map.",
	OWN_MAP_IS_OFF = "Off: the game's map.",
	OWN_MAP_TIP = "Click to switch (or /foui map mapa). Left-click a zone opens it, right-click goes back, Ctrl+click sets the waypoint.",
}, {
	DETAIL_ALWAYS = "Mapa 3D",
	DETAIL_ALWAYS_ON = "Ligado: as imagens do minimapa em qualquer zoom.",
	DETAIL_ALWAYS_OFF = "Desligado: elas aparecem ao aproximar.",
	ZOOM_IN = "Aproximar",
	ZOOM_OUT = "Afastar",
	ZOOM_WHEEL = "Ou a rodinha do mouse sobre o mapa (na direção do cursor).",
	ZOOM_CENTER = "Centralizar em você",
	ZOOM_CENTER_TIP = "E seguir você enquanto anda (dar zoom com a rodinha em outro ponto, arrastar ou clicar no mapa interrompe). Em outro mapa, volta para o mapa em que você está.",
	RESIZE_MAP = "Redimensionar o mapa",
	RESIZE_MAP_TIP = "Arraste para deixar a janela maior ou menor (o mapa mantém o formato).",
	OWN_MAP_IS_ON = "Ligado: o ForeverUI desenha o mapa.",
	OWN_MAP_IS_OFF = "Desligado: mapa do jogo.",
	OWN_MAP_TIP = "Clique para alternar (ou /foui map mapa). Clique numa zona para abri-la, clique direito volta, Ctrl+clique marca o destino.",
})

local T = F.Theme
local Skin = T.Skin
local UI = F.UI

local MapZoom = {}
ns.MapZoom = MapZoom

local MIN_W, MIN_H = 480, 340
local GRIP = 16
local BUTTON = 26 -- the rail's buttons (room for the art icons; easy to hit over the map)
local ICON = 20 -- art inside them
local GLYPH = 14 -- the theme's + and -
local GAP = T.space.xs -- between the rail's buttons
local MARGIN = T.space.sm -- from the map view's top right corner

-- (read by Blizzard/WorldMap.lua: the game's filter and the quest log toggle sit on this column)
MapZoom.BUTTON, MapZoom.MARGIN = BUTTON, MARGIN

local map, sc
local openMap = false

local function Maximized()
	return map.IsMaximized and map:IsMaximized()
end

function MapZoom:IsBlocked()
	return openMap
end

-- Our own map (OwnMap.lua) is drawn over the game's: the buttons and the wheel are its.
local function Own()
	return ns.OwnMap and ns.OwnMap:IsActive()
end


--[[ Zoom: our own map's ]]--

-- The zoom, the drag and following you are our own map's (OwnMap.lua). The game's map is
-- never zoomed, moved or rebuilt from our code: the game reads its scale (and writes it only
-- after reading it) in every pin it takes, so one value written by an addon stays marked as
-- the addon's for the whole session, and in combat every pin's protected setup is blocked
-- (ADDON_ACTION_BLOCKED, "SetPassThroughButtons"). The game's map keeps its own zoom.
function MapZoom:Zoom(direction)
	if Own() then return ns.OwnMap:Zoom(direction) end
end

function MapZoom:Center()
	if Own() then return ns.OwnMap:Center() end
end


--[[ Buttons ]]--

local buttons

-- (hooked, not set: the hover and press states use the same scripts)
local function Tip(button, title, line)
	UI.AttachTooltip(button, {title, line}, "ANCHOR_LEFT")
end

-- After the style painted the box: a toggle that is on keeps the accent rim.
local function RailOnState(self, state)
	if self.fuiActive and state ~= "disabled" then
		self.fuiRim:SetVertexColor(T.RGBA("accent"))
	end
end

-- A toggle on the rail lit (accent) or not.
local function SetActive(button, on)
	button.fuiActive = on and true or false
	UI.Refresh(button)
end

-- A rail button: the theme's box with its hover and press states. Scripts that other code
-- sets on it: OnClick (here, from onClick) and OnHide; OnEnter/OnLeave only hooked.
local function MakeButton(parent, size, onClick)
	local button = CreateFrame("Button", nil, parent)
	button:SetSize(size, size)
	Skin.Box(button, "button")
	button.fuiOnState = RailOnState
	button.SetActive = SetActive
	UI.Interactive(button)
	if onClick then
		-- (no click sound: zooming clicks a lot; the on/off ones play the theme's checkOn/Off: OnOff)
		button:SetScript("OnClick", onClick)
	end
	UI.Refresh(button)
	return button
end

-- the theme's + or - in the text colour
local function Glyph(button, name)
	local icon = Skin.Glyph(button, name, GLYPH, "ARTWORK", nil, "text")
	icon:SetPoint("CENTER")
	return icon
end

-- A toggle's click: switches it (toggle), then the theme's sound for on or off (isOn: whether it is on now).
local function OnOff(toggle, isOn)
	return function()
		toggle()
		T.Play(isOn() and "checkOn" or "checkOff")
	end
end

-- art (ours or the game's) in its own colours
local function Art(button, file, size)
	local icon = button:CreateTexture(nil, "ARTWORK")
	icon:SetPoint("CENTER")
	icon:SetSize(size or ICON, size or ICON)
	icon:SetTexture(file)
	return icon
end

-- The game's own map pin button (one waypoint), found by the mixin it is made from.
local function IsInstance(frame, mixin)
	local any = false
	for key, value in pairs(mixin) do
		if type(value) == "function" then
			if frame[key] ~= value then return false end
			any = true
		end
	end
	return any
end

local function FindPinButton()
	local mixin = _G.WorldMapTrackingPinButtonMixin
	if type(mixin) ~= "table" then return end
	for _, frame in ipairs(map.overlayFrames or {}) do
		if IsInstance(frame, mixin) then return frame end
	end
	for _, frame in ipairs({map:GetChildren()}) do
		if IsInstance(frame, mixin) then return frame end
	end
end

local rail = {} -- our buttons, top to bottom: zoom in, zoom out, center, own map, filter, markers
local ownButton
local detailButton -- the minimap's pictures always (MapDetail.lua)
local pinButton -- the game's, under ours
local movingPin = false

local function PlacePinButton()
	if not (pinButton and buttons) then return end
	local last
	for _, item in ipairs(rail) do
		if item:IsShown() then last = item end
	end
	movingPin = true
	pinButton:ClearAllPoints()
	if last then
		pinButton:SetPoint("TOP", last, "BOTTOM", 0, -GAP)
	else
		pinButton:SetPoint("TOP", buttons, "TOP")
	end
	movingPin = false
end

local function CreateButtons()
	local holder = CreateFrame("Frame", nil, map)
	holder:SetSize(BUTTON, BUTTON)
	holder:SetPoint("TOPRIGHT", sc, "TOPRIGHT", -MARGIN, -MARGIN)
	holder:SetFrameLevel(math.min(sc:GetFrameLevel() + 9000, 9900)) -- over the map's icons
	buttons = holder

	local zoomIn = MakeButton(holder, BUTTON, function() MapZoom:Zoom(1) end)
	Glyph(zoomIn, "plus")
	Tip(zoomIn, L.ZOOM_IN, L.ZOOM_WHEEL)
	zoomIn.zoom = true

	local zoomOut = MakeButton(holder, BUTTON, function() MapZoom:Zoom(-1) end)
	Glyph(zoomOut, "minus")
	Tip(zoomOut, L.ZOOM_OUT, L.ZOOM_WHEEL)
	zoomOut.zoom = true

	local center = MakeButton(holder, BUTTON, function() MapZoom:Center() end)
	Art(center, ns.Arrow.TEXTURE)
	Tip(center, L.ZOOM_CENTER, L.ZOOM_CENTER_TIP)
	center.zoom = true

	-- the minimap's pictures (MapDetail.lua) always, at any zoom, or only up close: lit while always
	local detail = MakeButton(holder, BUTTON, OnOff(function() ns.MapDetail:ToggleAlways() end,
		function() return ns.db.mapDetailAlways end))
	-- (its own icon: temp/prompts/icons/66-map3d.md, imported 22/11)
	detail.Icon = Art(detail, ns.MEDIA .. "map3d")
	detail:HookScript("OnEnter", function(self)
		local on = ns.db.mapDetailAlways
		UI.ShowTooltip(self, L.DETAIL_ALWAYS, nil, "ANCHOR_LEFT")
		local r, g, b = T.RGBA(on and "accent" or "textMuted")
		GameTooltip:AddLine(on and L.DETAIL_ALWAYS_ON or L.DETAIL_ALWAYS_OFF, r, g, b, true)
		r, g, b = T.RGBA("text")
		GameTooltip:AddLine(L.DETAIL_ALWAYS_TIP, r, g, b, true)
		GameTooltip:Show()
	end)
	detail:HookScript("OnLeave", UI.HideTooltip)
	detail.detail = true
	detailButton = detail

	rail = {zoomIn, zoomOut, center, detail}

	-- our own map on and off (OwnMap.lua): lit (accent rim, icon in colour) while it is on
	local own = MakeButton(holder, BUTTON, OnOff(function() ns.OwnMap:Toggle() end,
		function() return ns.db.ownMap end))
	own.Icon = Art(own, ns.MEDIA .. "icon")
	own:HookScript("OnEnter", function(self)
		local on = Own()
		UI.ShowTooltip(self, L.OWN_MAP, nil, "ANCHOR_LEFT")
		local r, g, b = T.RGBA(on and "accent" or "textMuted")
		GameTooltip:AddLine(on and L.OWN_MAP_IS_ON or L.OWN_MAP_IS_OFF, r, g, b, true)
		r, g, b = T.RGBA("text")
		GameTooltip:AddLine(L.OWN_MAP_TIP, r, g, b, true)
		GameTooltip:Show()
	end)
	own:HookScript("OnLeave", UI.HideTooltip)
	own.ownMap = true
	ownButton = own
	rail[#rail + 1] = own

	-- what the map shows (MapFilter.lua)
	local filter = MakeButton(holder, BUTTON, function(self) ns.MapFilter:Open(self) end)
	Art(filter, ns.MEDIA .. "Minimap\\tracking")
	Tip(filter, L.FILTER_TITLE, L.FILTER_TIP)
	filter.filter = true
	rail[#rail + 1] = filter

	if ns.Markers then
		-- (its look and size from here; its icon, click and palette are Markers.lua's)
		local markers = ns.Markers:CreateButton(holder, function(parent, onClick)
			return MakeButton(parent, BUTTON, onClick)
		end)
		markers.markers = true
		rail[#rail + 1] = markers
	end

	-- the game's pin button joins the column, under ours (the game shows and hides it by map)
	pinButton = FindPinButton()
	if pinButton then
		hooksecurefunc(pinButton, "SetPoint", function()
			if not movingPin then PlacePinButton() end
		end)
	end
end

local function UpdateButtons()
	if not buttons then CreateButtons() end
	local zoomShown = Own() and ns.db.mapButtons
	local previous
	if ownButton then
		local on = Own() and true or false
		ownButton:SetActive(on)
		ownButton.Icon:SetDesaturated(not on)
	end
	if detailButton then
		local on = ns.db.mapDetailAlways and true or false
		detailButton:SetActive(on)
		detailButton.Icon:SetDesaturated(not on)
	end
	for _, item in ipairs(rail) do
		local shown = (item.zoom and zoomShown) or (item.detail and zoomShown and ns.db.mapDetail)
			or (item.markers and ns.db.markersShown)
			or (item.ownMap and ns.db.ownMapButton) or (item.filter and ns.db.mapFilterButton)
		item:SetShown(shown and true or false)
		if shown then
			item:ClearAllPoints()
			if previous then
				item:SetPoint("TOP", previous, "BOTTOM", 0, -GAP)
			else
				item:SetPoint("TOP", buttons, "TOP")
			end
			previous = item
		end
	end
	PlacePinButton()
end

-- The buttons again (our own map switched on or off).
function MapZoom:RefreshButtons()
	if buttons then UpdateButtons() end
end

-- /foui map botoes: what is on the map window, to find a button the game made.
function MapZoom:DumpButtons()
	if not map then return end
	ns:Print(("pin button: %s"):format(pinButton and "found" or "not found"))
	for _, frame in ipairs({map:GetChildren()}) do
		local point, relative, relativePoint, x, y = frame:GetPoint(1)
		local relativeName = relative and relative.GetName and relative:GetName() or (relative and "?") or "-"
		print(("  %s %s %.0fx%.0f %s>%s.%s %+.0f,%+.0f shown=%s"):format(frame:GetObjectType(), frame:GetName() or "",
			frame:GetWidth() or 0, frame:GetHeight() or 0, point or "-", relativeName, relativePoint or "-", x or 0, y or 0,
			tostring(frame:IsShown())))
	end
end


--[[ Window size ]]--

local base = {} -- the size the game last gave the windowed map (its own layout)
local ours = false -- this module is sizing the window: not the game's size
local grip

local function HubPlaces()
	return ns.MapFrame:HubMovesMap()
end

-- Height of the map's art for each unit of its width: the window grows keeping it, so the
-- map always fills its view (a view taller or wider than the map makes the game's drag
-- jump against the edges).
local function Ratio()
	local canvas = map.GetCanvas and map:GetCanvas()
	local width, height = 0, 0
	if canvas then width, height = canvas:GetSize() end
	if width and width > 0 and height and height > 0 then return height / width end
	return 2 / 3
end

-- The window's height for a width: the game's height plus the share of what was added.
local function HeightFor(width)
	return math.max(MIN_H, base.h + (width - base.w) * Ratio())
end

-- The game's size plus what was added (nothing when the grip is off or the map is full screen).
local function ApplySize()
	if Maximized() or not base.w or InCombatLockdown() then return end
	local extraW = ns.db.mapResize and ns.db.mapExtraW or 0
	local w = math.max(MIN_W, base.w + extraW)
	local h = extraW ~= 0 and HeightFor(w) or base.h
	if math.abs(map:GetWidth() - w) < 0.5 and math.abs(map:GetHeight() - h) < 0.5 then return end
	ours = true
	map:SetSize(w, h)
	ours = false
end

-- The game just sized the window (opening, the quest log, back from full screen): its own
-- numbers are taken from the call, never read back (the window holds what was added too).
local function OnGameSize(_, width, height)
	if ours or Maximized() then return end
	if type(width) == "number" then base.w = width end
	if type(height) == "number" then base.h = height end
	ApplySize() -- (the game fits its map to the window itself, right after sizing it)
end

local function OnGameWidth(_, width)
	OnGameSize(nil, width, nil)
end

local function OnGameHeight(_, height)
	OnGameSize(nil, nil, height)
end

local function GripTip(self)
	UI.ShowTooltip(self, L.RESIZE_MAP, L.RESIZE_MAP_TIP, "ANCHOR_RIGHT")
end

local function CreateGrip()
	grip = CreateFrame("Button", nil, map)
	grip:SetSize(GRIP, GRIP)
	-- on the window's corner, mostly outside it: clear of the quest log's scroll bar
	grip:SetPoint("BOTTOMRIGHT", map, "BOTTOMRIGHT", 6, -6)
	grip:SetFrameLevel(math.min(sc:GetFrameLevel() + 9500, 9990))
	grip:SetHitRectInsets(-4, -4, -4, -4)
	-- the theme's painted grip (Theme/Media/grip), as every window's (Widgets/Window.lua): soft
	-- gold at rest, bright gold under the mouse
	Skin.HoverGlyph(grip, "grip", GRIP, "rimSoft", "rimStrong")

	local start
	local function Finish()
		if not start then return end
		start = nil
		grip:SetScript("OnUpdate", nil)
		if base.w then
			ns.db.mapExtraW = math.floor(map:GetWidth() - base.w + 0.5)
		end
		if not HubPlaces() then ns.MapFrame:SavePosition() end
		-- (the game's map fits the new size when the map opens again; our own map at once)
	end
	local function Drag()
		if not IsMouseButtonDown("LeftButton") then return Finish() end
		local x = GetCursorPosition()
		local scale = map:GetEffectiveScale()
		-- the width follows the mouse, the height keeps the map's shape
		local w = math.max(MIN_W, start.w + (x - start.x) / scale)
		local h = HeightFor(w)
		ours = true
		map:SetSize(w, h)
		ours = false
	end
	grip:SetScript("OnMouseDown", function(_, button)
		if button ~= "LeftButton" or Maximized() or InCombatLockdown() then return end
		if not base.w then base.w, base.h = map:GetWidth(), map:GetHeight() end
		-- the top left corner stays where it is while the bottom right one follows the mouse
		if not HubPlaces() then
			local left, top = map:GetLeft(), map:GetTop()
			if left and top then
				ours = true
				map:ClearAllPoints()
				map:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
				ours = false
			end
		end
		local x, y = GetCursorPosition()
		start = {x = x, y = y, w = map:GetWidth(), h = map:GetHeight()}
		grip:SetScript("OnUpdate", Drag)
	end)
	grip:SetScript("OnMouseUp", Finish)
	grip:SetScript("OnHide", Finish) -- the map closed mid-drag
	grip:SetScript("OnEnter", GripTip)
	grip:SetScript("OnLeave", GameTooltip_Hide)
end

local function UpdateGrip()
	local shown = ns.db.mapResize and not Maximized()
	if shown and not grip then CreateGrip() end
	if grip then grip:SetShown(shown and true or false) end
end

function MapZoom:ResetSize()
	ns.db.mapExtraW = 0
	if base.w and not Maximized() and not InCombatLockdown() then
		ours = true
		map:SetSize(base.w, base.h)
		ours = false
	end
end


--[[ Settings ]]--

function MapZoom:Apply()
	if not map or openMap then return end
	UpdateButtons()
	UpdateGrip()
	ApplySize()
end

local function Setup()
	map = WorldMapFrame
	sc = map and map.ScrollContainer
	if not sc then return end
	-- OpenMap zooms and sizes the same window its own way: everything here stays off
	openMap = C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("OpenMap") or false
	if openMap then return end

	-- the game sizes the window when it opens, when the quest log shows or hides and when
	-- it leaves full screen: what was added goes back on each time
	if not Maximized() then base.w, base.h = map:GetWidth(), map:GetHeight() end
	hooksecurefunc(map, "SetSize", OnGameSize)
	if map.SetWidth then hooksecurefunc(map, "SetWidth", OnGameWidth) end
	if map.SetHeight then hooksecurefunc(map, "SetHeight", OnGameHeight) end
	map:HookScript("OnShow", function()
		UpdateGrip()
		ApplySize()
	end)
	for _, method in ipairs({"Maximize", "Minimize"}) do
		if map[method] then hooksecurefunc(map, method, UpdateGrip) end
	end
	ns:RegisterEvent("PLAYER_REGEN_ENABLED", function()
		if map:IsShown() then ApplySize() end
	end)

	MapZoom:Apply()
end

ns:On("Login", function()
	if WorldMapFrame then
		Setup()
	elseif EventUtil and EventUtil.ContinueOnAddOnLoaded then
		EventUtil.ContinueOnAddOnLoaded("Blizzard_WorldMap", Setup)
	end
end)
