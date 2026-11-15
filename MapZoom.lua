--[[
	ForeverMap: zoom, drag, follow and size on the world map window.

	  * zoom: the mouse wheel zooms in and out at the middle of the view (the game's own wheel
	    zooms toward the cursor: it is turned off for ours), and once zoomed the map is dragged
	    with the left button. On this client the game only knows each map whole (one zoom level):
	    the map's own scroll container is given more levels, so the game's wheel, drag, pins,
	    coordinates and right-click keep working as they are
	  * buttons: zoom in, zoom out and center on the character, in the map's top right corner
	  * follow: zoomed in on the map you are in, the view keeps you in the middle as you walk;
	    dragging the map stops it until the center button is clicked or the map opens again
	  * size: a grip in the bottom right corner makes the window bigger or smaller. What is kept
	    is how much was added to the game's own size, so the quest log beside the map still
	    opens and closes as the game lays it out (the game sets the window's size each time)

	Off while OpenMap is loaded: it builds the same zoom levels its own way.
--]]

local _, ns = ...
local L = ns.L

local MapZoom = {}
ns.MapZoom = MapZoom

local STEP, CENTER_ZOOM, FOLLOW_EVERY, DRAG_PIXELS = ns.ZOOM_STEP, ns.CENTER_ZOOM, ns.FOLLOW_EVERY, ns.DRAG_PIXELS
local MIN_W, MIN_H = 480, 340
local GRIP = 16

local map, sc
local openMap = false
local follow = {paused = false, dragging = false, downX = 0, downY = 0}

local function Maximized()
	return map.IsMaximized and map:IsMaximized()
end

function MapZoom:IsBlocked()
	return openMap
end

local function ZoomOn()
	return ns.db.mapZoom and not openMap
end

-- Our own map (OwnMap.lua) is drawn over the game's: the buttons and the wheel are its.
local function Own()
	return ns.OwnMap and ns.OwnMap:IsActive()
end


--[[ Zoom levels ]]--

-- After the game builds the levels of a map: more of them, past its deepest, up to the
-- maximum zoom (times the whole map). The game's table is extended in place.
-- (not while our own map is on: it zooms itself, and the game reads this table as it takes
-- pins for a map, which our entries would mark as an addon's: blocked in combat)
-- In combat the same happens with the game's own map: every pin it takes reads the deepest
-- level (the zoom's range), and with ours there the pin's protected setup is blocked
-- (ADDON_ACTION_BLOCKED, "SetPassThroughButtons"). So ours leave the table when combat
-- starts (TrimZoom) and come back when it ends; a table built in combat stays the game's.
local gameLevels = setmetatable({}, {__mode = "k"}) -- zoomLevels table -> how many are the game's

local function ExtendZoom(self)
	if not ZoomOn() or Own() or InCombatLockdown() then return end
	local levels = self.zoomLevels
	local count = type(levels) == "table" and #levels or 0
	if count == 0 then return end
	gameLevels[levels] = gameLevels[levels] or count
	local deepest = levels[1].scale * ns.db.mapMaxZoom
	local last = levels[count]
	local scale, layer = last.scale, last.layerIndex
	while scale < deepest - 0.0001 do
		scale = math.min(scale * STEP, deepest)
		count = count + 1
		levels[count] = {scale = scale, layerIndex = layer}
	end
end

-- Our levels out of the game's table (combat starts): it ends at the game's deepest again.
local function TrimZoom()
	local levels = type(sc.zoomLevels) == "table" and sc.zoomLevels
	local count = levels and gameLevels[levels]
	if not count then return end
	for i = #levels, count + 1, -1 do
		levels[i] = nil
	end
	gameLevels[levels] = nil
end

-- Zooming and moving the game's map from our code in combat would mark its scale as an
-- addon's, and the pins it takes next would be blocked: in combat only the game moves it.
local combatNote = 0
local function CombatBlocked(quiet)
	if not InCombatLockdown() then return false end
	if not quiet and GetTime() - combatNote > 5 then
		combatNote = GetTime()
		ns:Print(L.MAP_ZOOM_COMBAT)
	end
	return true
end

local wheelMode -- the game's own wheel mode, given back when the zoom is turned off
local ownWheel = false -- the wheel is ours: zooms at the middle of the view, not at the cursor

local function ApplyWheel()
	if not sc.SetMouseWheelZoomMode then return end
	local none = MAP_CANVAS_MOUSE_WHEEL_ZOOM_BEHAVIOR_NONE
	local full = MAP_CANVAS_MOUSE_WHEEL_ZOOM_BEHAVIOR_FULL
	if wheelMode == nil then wheelMode = sc.mouseWheelZoomMode or false end
	ownWheel = false
	if ZoomOn() then
		if none then
			-- the game's wheel zooms toward the cursor: off, and OnWheel below zooms in place
			sc:SetMouseWheelZoomMode(none)
			ownWheel = true
		elseif full and sc.mouseWheelZoomMode == nil then
			sc:SetMouseWheelZoomMode(full)
		end
	elseif wheelMode then
		sc:SetMouseWheelZoomMode(wheelMode)
	end
end

-- Builds the levels again (after a setting changes), as the game does when the window resizes.
-- Built from our code, the game's levels and scale are marked as an addon's until the game
-- builds them again itself (another map): the pins it takes read the scale, and in combat
-- their protected setup is then blocked. So never while our own map is on (the game's canvas
-- is hidden: nothing to fit), only when it goes off (OwnMap.lua).
local function Rebuild()
	if map:IsShown() and sc.OnCanvasSizeChanged and not InCombatLockdown() and not Own() then
		sc:OnCanvasSizeChanged()
	end
end

function MapZoom:Rebuild()
	if map and not openMap then Rebuild() end
end

local function Levels()
	return type(sc.zoomLevels) == "table" and sc.zoomLevels or nil
end

local function TargetScale()
	return sc.targetScale or sc:GetCanvasScale()
end

local function Zoomed()
	local levels = Levels()
	return levels and levels[1] and TargetScale() > levels[1].scale * 1.01 or false
end

-- The next level in a direction (1: in, -1: out), or nil at the end.
local function NextScale(direction)
	local levels = Levels()
	if not levels then return end
	local current = TargetScale()
	if direction > 0 then
		for i = 1, #levels do
			if levels[i].scale > current + 0.0001 then return levels[i].scale end
		end
	else
		for i = #levels, 1, -1 do
			if levels[i].scale < current - 0.0001 then return levels[i].scale end
		end
	end
end

-- direction (1 or -1) is used only when the game has no zoom target to set
local function ZoomTo(scale, direction)
	if not scale or CombatBlocked(true) then return end
	if sc.SetZoomTarget then
		sc:SetZoomTarget(scale)
	elseif direction == 1 and sc.ZoomIn then
		sc:ZoomIn()
	elseif direction == -1 and sc.ZoomOut then
		sc:ZoomOut()
	end
end

function MapZoom:Zoom(direction)
	if Own() then return ns.OwnMap:Zoom(direction) end
	if not ZoomOn() or CombatBlocked() then return end
	ZoomTo(NextScale(direction), direction)
end

-- The wheel over the map: one level per notch, the middle of the view staying where it is
-- (on you while following).
local function OnWheel(_, delta)
	if not ownWheel or not ZoomOn() then return end
	MapZoom:Zoom(delta > 0 and 1 or -1)
end


--[[ Follow ]]--

local function PlayerHere()
	return ns.PlayerPosition(map:GetMapID())
end

-- The view's center kept where the map fills the view at a scale (default: the one being
-- zoomed to). The game changes only the scale when it zooms out: near an edge, the old
-- center then shows past the map, and once the map is whole the game lets nothing drag
-- it back.
local function Clamp(x, y, scale)
	scale = scale or TargetScale()
	local canvas = map.GetCanvas and map:GetCanvas()
	if not (canvas and scale and scale > 0) then return x, y end
	local canvasW, canvasH = canvas:GetSize()
	local viewW, viewH = sc:GetSize()
	if not (canvasW and canvasW > 0 and canvasH and canvasH > 0) then return x, y end
	local halfX = math.min(0.5, viewW / (canvasW * scale) / 2)
	local halfY = math.min(0.5, viewH / (canvasH * scale) / 2)
	return math.max(halfX, math.min(1 - halfX, x)), math.max(halfY, math.min(1 - halfY, y))
end

local function PanTo(x, y)
	if CombatBlocked(true) then return end
	x, y = Clamp(x, y)
	if sc.SetPanTarget then
		sc:SetPanTarget(x, y)
	elseif map.PanTo then
		map:PanTo(x, y)
	end
end

-- After a zoom target is set: the center moved back onto the map for that scale.
local keeping = false
local function KeepOnMap(_, scale)
	if keeping or Own() then return end
	local x, y = sc.targetScrollX, sc.targetScrollY
	if type(x) ~= "number" or type(y) ~= "number" then return end
	local cx, cy = Clamp(x, y, scale)
	if math.abs(cx - x) > 0.0005 or math.abs(cy - y) > 0.0005 then
		keeping = true
		PanTo(cx, cy)
		keeping = false
	end
end

-- Centers on the character (zooming in when the map is whole) and follows again, on the map
-- you are in.
function MapZoom:Center()
	if Own() then return ns.OwnMap:Center() end
	if not ZoomOn() or CombatBlocked() then return end
	follow.paused = false
	local x, y = PlayerHere()
	-- (on another map nothing: going to yours would be our code changing the game's map, see
	-- Core.lua, ShownMapID; its navigation bar does it)
	if not x then return end
	if not Zoomed() then
		local levels = Levels()
		if levels and levels[1] then
			local wanted, best = levels[1].scale * CENTER_ZOOM, nil
			for i = 2, #levels do
				if not best or math.abs(levels[i].scale - wanted) < math.abs(best - wanted) then best = levels[i].scale end
			end
			ZoomTo(best, 1)
		end
	end
	PanTo(x, y)
end

local wait = 0

local function FollowUpdate(_, elapsed)
	wait = wait - elapsed
	if wait > 0 then return end
	wait = FOLLOW_EVERY
	-- the press was let go somewhere the map did not see
	if follow.dragging and not IsMouseButtonDown("LeftButton") then
		follow.dragging = false
	end
	if Own() or not (ZoomOn() and ns.db.mapFollow) or follow.paused or follow.dragging or not Zoomed() then return end
	local x, y = PlayerHere()
	if not x then return end
	local cx, cy = sc.targetScrollX, sc.targetScrollY
	if not (cx and cy) or math.abs(cx - x) > 0.002 or math.abs(cy - y) > 0.002 then
		PanTo(x, y)
	end
end

local function OnMouseDown(_, button)
	if button ~= "LeftButton" then return end
	follow.dragging = true
	follow.downX, follow.downY = GetCursorPosition()
end

local function OnMouseUp(_, button)
	if button ~= "LeftButton" or not follow.dragging then return end
	follow.dragging = false
	local x, y = GetCursorPosition()
	-- (only a zoomed map moves when dragged)
	if Zoomed() and (math.abs(x - follow.downX) > DRAG_PIXELS or math.abs(y - follow.downY) > DRAG_PIXELS) then
		follow.paused = true -- the map was dragged somewhere: it stays there
	end
end


--[[ Buttons ]]--

local buttons

local function Tip(button, title, line)
	button:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_LEFT")
		GameTooltip:SetText(title, 1, 1, 1)
		if line then GameTooltip:AddLine(line, 1, 0.82, 0, true) end
		GameTooltip:Show()
	end)
	button:SetScript("OnLeave", GameTooltip_Hide)
end

local function MakeButton(parent, size)
	local button = CreateFrame("Button", nil, parent, "BackdropTemplate")
	button:SetSize(size, size)
	button:SetBackdrop({
		bgFile = "Interface\\Buttons\\WHITE8x8",
		edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
		edgeSize = 10, insets = {left = 2, right = 2, top = 2, bottom = 2},
	})
	button:SetBackdropColor(0, 0, 0, 0.7)
	button:SetBackdropBorderColor(0.8, 0.65, 0.25, 0.9)
	local light = button:CreateTexture(nil, "HIGHLIGHT")
	light:SetPoint("TOPLEFT", 3, -3)
	light:SetPoint("BOTTOMRIGHT", -3, 3)
	light:SetColorTexture(1, 1, 1, 0.15)
	return button
end

local function Glyph(button, text)
	local label = button:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	label:SetPoint("CENTER", 0, 1)
	label:SetText(text)
	return label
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
		pinButton:SetPoint("TOP", last, "BOTTOM", 0, -2)
	else
		pinButton:SetPoint("TOP", buttons, "TOP")
	end
	movingPin = false
end

local function CreateButtons()
	local holder = CreateFrame("Frame", nil, map)
	holder:SetSize(26, 26)
	holder:SetPoint("TOPRIGHT", sc, "TOPRIGHT", -8, -8)
	holder:SetFrameLevel(math.min(sc:GetFrameLevel() + 9000, 9900)) -- over the map's icons
	buttons = holder

	local zoomIn = MakeButton(holder, 26)
	Glyph(zoomIn, "+")
	zoomIn:SetScript("OnClick", function() MapZoom:Zoom(1) end)
	Tip(zoomIn, L.ZOOM_IN, L.ZOOM_WHEEL)
	zoomIn.zoom = true

	local zoomOut = MakeButton(holder, 26)
	Glyph(zoomOut, "-")
	zoomOut:SetScript("OnClick", function() MapZoom:Zoom(-1) end)
	Tip(zoomOut, L.ZOOM_OUT, L.ZOOM_WHEEL)
	zoomOut.zoom = true

	local center = MakeButton(holder, 26)
	local arrow = center:CreateTexture(nil, "ARTWORK")
	arrow:SetPoint("CENTER")
	arrow:SetSize(22, 22)
	arrow:SetTexture(ns.Arrow.TEXTURE)
	center:SetScript("OnClick", function() MapZoom:Center() end)
	Tip(center, L.ZOOM_CENTER, L.ZOOM_CENTER_TIP)
	center.zoom = true

	rail = {zoomIn, zoomOut, center}

	-- our own map on and off (OwnMap.lua): lit while it is on
	local own = MakeButton(holder, 26)
	local ownIcon = own:CreateTexture(nil, "ARTWORK")
	ownIcon:SetPoint("CENTER")
	ownIcon:SetSize(20, 20)
	ownIcon:SetTexture("Interface\\AddOns\\ForeverMap\\Media\\icon")
	own.Icon = ownIcon
	own:SetScript("OnClick", function() ns.OwnMap:Toggle() end)
	own:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_LEFT")
		GameTooltip:SetText(L.OWN_MAP, 1, 1, 1)
		GameTooltip:AddLine(Own() and L.OWN_MAP_IS_ON or L.OWN_MAP_IS_OFF, 1, 0.82, 0, true)
		GameTooltip:AddLine(L.OWN_MAP_TIP, 0.8, 0.8, 0.8, true)
		GameTooltip:Show()
	end)
	own:SetScript("OnLeave", GameTooltip_Hide)
	own.ownMap = true
	ownButton = own
	rail[#rail + 1] = own

	-- what the map shows (MapFilter.lua)
	local filter = MakeButton(holder, 26)
	local filterIcon = filter:CreateTexture(nil, "ARTWORK")
	filterIcon:SetPoint("CENTER")
	filterIcon:SetSize(20, 20)
	filterIcon:SetTexture("Interface\\AddOns\\ForeverMap\\Media\\Minimap\\tracking")
	filter:SetScript("OnClick", function(self) ns.MapFilter:Open(self) end)
	Tip(filter, L.FILTER_TITLE, L.FILTER_TIP)
	filter.filter = true
	rail[#rail + 1] = filter

	if ns.Markers then
		local markers = ns.Markers:CreateButton(holder, MakeButton)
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
	local zoomShown = (ZoomOn() or Own()) and ns.db.mapButtons
	local previous
	if ownButton then
		local on = Own()
		ownButton:SetBackdropBorderColor(on and 1 or 0.5, on and 0.82 or 0.5, on and 0.2 or 0.5, 0.9)
		ownButton.Icon:SetDesaturated(not on)
	end
	for _, item in ipairs(rail) do
		local shown = (item.zoom and zoomShown) or (item.markers and ns.db.markersShown)
			or (item.ownMap and ns.db.ownMapButton) or (item.filter and ns.db.mapFilterButton)
		item:SetShown(shown and true or false)
		if shown then
			item:ClearAllPoints()
			if previous then
				item:SetPoint("TOP", previous, "BOTTOM", 0, -2)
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

-- /fmap botoes: what is on the map window, to find a button the game made.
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
local function ApplySize(refit)
	if Maximized() or not base.w or InCombatLockdown() then return end
	local extraW = ns.db.mapResize and ns.db.mapExtraW or 0
	local w = math.max(MIN_W, base.w + extraW)
	local h = extraW ~= 0 and HeightFor(w) or base.h
	if math.abs(map:GetWidth() - w) < 0.5 and math.abs(map:GetHeight() - h) < 0.5 then return end
	ours = true
	map:SetSize(w, h)
	ours = false
	if refit then Rebuild() end
end

-- The game just sized the window (opening, the quest log, back from full screen): its own
-- numbers are taken from the call, never read back (the window holds what was added too).
local function OnGameSize(_, width, height)
	if ours or Maximized() then return end
	if type(width) == "number" then base.w = width end
	if type(height) == "number" then base.h = height end
	ApplySize(true)
end

local function OnGameWidth(_, width)
	OnGameSize(nil, width, nil)
end

local function OnGameHeight(_, height)
	OnGameSize(nil, nil, height)
end

local function GripTip(self)
	GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
	GameTooltip:SetText(L.RESIZE_MAP, 1, 1, 1)
	GameTooltip:AddLine(L.RESIZE_MAP_TIP, 1, 0.82, 0, true)
	GameTooltip:Show()
end

local function CreateGrip()
	grip = CreateFrame("Button", nil, map)
	grip:SetSize(GRIP, GRIP)
	-- on the window's corner, mostly outside it: clear of the quest log's scroll bar
	grip:SetPoint("BOTTOMRIGHT", map, "BOTTOMRIGHT", 6, -6)
	grip:SetFrameLevel(math.min(sc:GetFrameLevel() + 9500, 9990))
	grip:SetHitRectInsets(-4, -4, -4, -4)
	grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
	grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
	grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")

	local start
	local function Finish()
		if not start then return end
		start = nil
		grip:SetScript("OnUpdate", nil)
		if base.w then
			ns.db.mapExtraW = math.floor(map:GetWidth() - base.w + 0.5)
		end
		if not HubPlaces() then ns.MapFrame:SavePosition() end
		Rebuild()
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
		Rebuild()
	end
end


--[[ Settings ]]--

function MapZoom:Apply()
	if not map or openMap then return end
	ApplyWheel()
	UpdateButtons()
	UpdateGrip()
	ApplySize(true)
	Rebuild()
end

local function Setup()
	map = WorldMapFrame
	sc = map and map.ScrollContainer
	if not (sc and sc.CreateZoomLevels) then return end
	-- OpenMap zooms and sizes the same window its own way: everything here stays off
	openMap = C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("OpenMap") or false
	if openMap then return end

	hooksecurefunc(sc, "CreateZoomLevels", ExtendZoom)
	-- every zoom (ours, the game's buttons and clicks) keeps the view on the map
	if sc.SetZoomTarget then
		hooksecurefunc(sc, "SetZoomTarget", KeepOnMap)
	end
	sc:HookScript("OnMouseDown", OnMouseDown)
	sc:HookScript("OnMouseUp", OnMouseUp)
	sc:HookScript("OnMouseWheel", OnWheel)
	local ticker = CreateFrame("Frame", nil, map) -- runs only while the map is shown
	ticker:SetScript("OnUpdate", FollowUpdate)

	-- the game sizes the window when it opens, when the quest log shows or hides and when
	-- it leaves full screen: what was added goes back on each time
	if not Maximized() then base.w, base.h = map:GetWidth(), map:GetHeight() end
	hooksecurefunc(map, "SetSize", OnGameSize)
	if map.SetWidth then hooksecurefunc(map, "SetWidth", OnGameWidth) end
	if map.SetHeight then hooksecurefunc(map, "SetHeight", OnGameHeight) end
	map:HookScript("OnShow", function()
		follow.paused, follow.dragging = false, false
		UpdateGrip()
		ApplySize(true)
		KeepOnMap(nil, TargetScale())
	end)
	for _, method in ipairs({"Maximize", "Minimize"}) do
		if map[method] then hooksecurefunc(map, method, UpdateGrip) end
	end
	ns:RegisterEvent("PLAYER_REGEN_DISABLED", TrimZoom)
	ns:RegisterEvent("PLAYER_REGEN_ENABLED", function()
		-- our levels back on the table the game has now (ApplySize may build a new one)
		if type(sc.zoomLevels) == "table" and not gameLevels[sc.zoomLevels] then
			ExtendZoom(sc)
		end
		if map:IsShown() then ApplySize(true) end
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
