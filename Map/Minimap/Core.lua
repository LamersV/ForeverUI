--[[
	ForeverMap: the minimap.

	  * square shape with the gold rim of the addon's windows, and a size of its own
	  * clutter faded: zoom buttons gone (the mouse wheel zooms); by option, the corner
	    and bar buttons shown only while the mouse is over the minimap
	  * addon buttons hidden, reached from the game's addon menu (corner button)
	  * mouse wheel zoom, back to the widest view after some seconds
	  * right-click: tracking menu
	  * the world map's pins (entrances, boats, flight masters, quest givers) nearby
	  * the name of who pinged the minimap

	Blizzard's parts stay where the game puts them (the zone bar on top keeps its
	look and already colors the zone by its PvP status); they are only faded or
	hooked, never replaced or moved.

	Pins are the expensive part, so: the list is built only when the zone or the
	quests change (world positions computed once), and positions are recomputed
	only while the player moves, turns or zooms (standing still, a comparison of what the
	engine read stops there: Pins.lua's UpdatePins).

	One engine (below) reads, once a frame, where the character is, which way it faces and the
	zoom, and hands it to every part that follows the character: the arrow, the pins, our own
	minimap, a turning compass, the destination in the world (WorldMarker.lua). It is stopped
	inside an instance, where the game keeps the position to itself.

	The files of Map\Minimap, in load order:
	  Core.lua     the module, shared helpers and look, the engine, shape and border, scale, clutter
	  Pins.lua     zoom range (in yards) and the world map's pins on the minimap
	  Zoom.lua     wheel zoom, the tracking menu, pings
	  Buttons.lua  the addon buttons' drawer, corner slots, adopted buttons
	  Info.lua     the top bar (day and night, zone, clock, calendar), layout, dump, start
	They share ns.MinimapState (S below): what one file makes and another reads.
--]]

local _, F = ...
local ns = F.Map

F.AddStrings({
	-- settings
	COMPASS_N = "N", COMPASS_E = "E", COMPASS_S = "S", COMPASS_W = "W",
}, {
	COMPASS_N = "N", COMPASS_E = "L", COMPASS_S = "S", COMPASS_W = "O",
})

local T = F.Theme
local Skin = T.Skin

local MiniMap = {}
ns.Minimap = MiniMap

-- State shared by the minimap's files (never a global).
local S = {}
ns.MinimapState = S

local max = math.max
local issecret = ns.issecret

local hiddenParent = CreateFrame("Frame")
hiddenParent:Hide()
S.hiddenParent = hiddenParent

local mapBorder -- the gold rim around the square (and its top bar)
local mapBack -- the window's dark body under the map, showing in the gap to the rim

-- Blizzard's minimap parts that exist in this client (S.blizzard).
function S.FindParts()
	local cluster = MinimapCluster
	S.blizzard = {
		zoomIn = Minimap.ZoomIn or MinimapZoomIn,
		zoomOut = Minimap.ZoomOut or MinimapZoomOut,
		header = cluster and cluster.BorderTop or MinimapBorderTop,
		compass = MinimapCompassTexture,
		border = MinimapBorder,
		north = MinimapNorthTag,
		worldMap = MiniMapWorldMapButton,
		toggle = MinimapToggleButton,
		tracking = cluster and (cluster.Tracking or cluster.TrackingFrame) or MiniMapTracking,
		clock = TimeManagerClockButton,
		calendar = GameTimeFrame,
		landing = ExpansionLandingPageMinimapButton,
		compartment = AddonCompartmentFrame,
	}
end

-- Frames of the minimap's files, never moved by our own minimap (OwnMinimap.lua).
local ours = {}
S.ours = ours

function MiniMap.IsOurs(frame)
	return ours[frame] or frame == mapBorder
end

-- Options that need the minimap rebuilt.
-- Each part on its own: one failing (a frame missing in this client) leaves the others working.
function S.Run(func)
	F.Call(func) -- (reported where it happened: its stack and locals kept)
end


--[[ Shared helpers ]]--

-- The shared tooltip (gold title, white wrapped body), to the left by default: the minimap
-- sits at the screen's right edge.
function S.ShowTip(owner, title, text, anchor)
	F.UI.ShowTooltip(owner, title, text, anchor or "ANCHOR_LEFT")
end

-- A button that opens a menu and closes it when clicked again. The game closes a menu
-- on any press outside it, and that may come before or after the button sees the press:
-- so while the menu is open it is seen each frame, and a press within a moment of the
-- menu being open (open now, or closed by this very press) only closes it.
-- isOpen: whether the menu is open now. close: closes it.
-- Returns the OnMouseDown and OnClick scripts.
function S.MenuToggle(open, isOpen, close)
	local lastSeenOpen, openAtPress = 0, false
	local watcher = CreateFrame("Frame")
	watcher:Hide()
	watcher:SetScript("OnUpdate", function(self)
		local now = GetTime()
		if isOpen() then
			lastSeenOpen = now
		elseif now - lastSeenOpen > 1 then
			self:Hide() -- closed for a while: nothing to watch
		end
	end)
	local function OnMouseDown()
		openAtPress = isOpen() or GetTime() - lastSeenOpen < 0.25
	end
	local function OnClick(...)
		if openAtPress then
			openAtPress = false
			lastSeenOpen = 0
			if isOpen() then
				close()
			end
			return
		end
		open(...)
		watcher:Show()
	end
	return OnMouseDown, OnClick
end

-- Closes every open menu of the game's menu system.
function S.CloseAllMenus()
	local manager = Menu and Menu.GetManager and Menu.GetManager()
	if manager and manager.CloseMenus then
		pcall(manager.CloseMenus, manager)
	end
end

-- Room between a corner button's edge and its icon, as on the tracking button.
local ICON_INSET = 3
S.ICON_INSET = ICON_INSET

-- Our painted icons of the bar and corner buttons (tools\import_icon_sheets.py): their
-- art keeps its own thin margin, so unlike the game's square icons they are not cropped.
S.MEDIA = ns.MEDIA .. "Minimap\\"

-- The look of our corner and bar boxes (design system): a near-black body with a soft
-- gold rim, the rim bright and the body lighter under the mouse (UI.Interactive).
local BOX_STYLE = {
	normal = {"window", "rimSoft"}, hover = {"hover", "rimStrong"},
	pressed = {"pressed", "rimStrong"}, disabled = {"window", "line"},
}

-- Gives one of our frames the box of the corner buttons (Skin.Box, nine-slice fill and rim).
function S.SkinBox(frame)
	Skin.Box(frame)
	frame.fuiStyle = BOX_STYLE
	Skin.SetState(frame, "normal")
end

-- One look for the corner buttons (tracking, the launcher, the addon menu): the icon
-- fills the square but for a thin edge. Hover: our boxes repaint their rim (Skin states);
-- other buttons get a light over the whole square, or none when their home is one of our
-- boxes (the box shows the hover instead). crop: a square game icon, its edges cut like
-- the action bars do. inset: room around the icon, when not the usual (negative: an icon
-- whose art has its own empty margin grows past the button's edge to match the others).
function S.UniformLook(button, icon, crop, inset)
	if not icon then return end
	-- an adopted button is scaled to its slot: the edge is given in the slot's units
	local home = ns.Own(button).home
	inset = inset or ICON_INSET
	if home and button:GetEffectiveScale() > 0 then
		inset = inset * home:GetEffectiveScale() / button:GetEffectiveScale()
	end
	icon:ClearAllPoints()
	icon:SetPoint("TOPLEFT", inset, -inset)
	icon:SetPoint("BOTTOMRIGHT", -inset, inset)
	if crop then
		icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	end
	if button.fuiStyle then return end -- one of our boxes: Skin states
	if home and home.fuiStyle and button.ClearHighlightTexture then
		button:ClearHighlightTexture()
	elseif button.SetHighlightTexture then
		button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
		local light = button:GetHighlightTexture()
		if light then
			light:ClearAllPoints()
			light:SetAllPoints(button)
		end
	end
end

function S.FadeTextures(frame)
	if not frame then return end
	if frame.GetObjectType and frame:GetObjectType() == "Texture" then
		frame:SetAlpha(0)
		return
	end
	for _, region in ipairs({frame:GetRegions()}) do
		if region:GetObjectType() == "Texture" then
			region:SetAlpha(0)
		end
	end
end


--[[ Engine: one update a frame for all that follows the character ]]--

-- Each part says what it does with a reading (step), and may name one of our frames it lives on: it
-- runs only while it is wanted and that frame is visible. The engine's own frame is shown only while
-- one part runs, and never inside an instance (dungeons, raids, battlegrounds): there UnitPosition
-- gives nil and the game draws its own minimap. Each running part is then handed, once, a reading
-- with nothing known (PAUSED), so it steps aside: the game's arrow, the game's minimap, no pins,
-- no marker in the world.
local Engine = {}
ns.Engine = Engine

-- The reading, refreshed once a frame (or on demand, fresh: a zoom just changed):
-- x, y, instance: the character in the world (nil where unknown or secret); facing (nil where
-- secret); zoom: the game's minimap zoom; indoors: the game's IsIndoors; elapsed: since the last frame.
local reading = {}
local PAUSED = {paused = true, elapsed = 0, zoom = 0, indoors = false}
local parts = {} -- in the order added: {key, step, frame, wanted, running, told}
local byKey = {}
local inInstance = false
local engineFrame = CreateFrame("Frame")
engineFrame:Hide()

function Engine.Read(fresh)
	local now = GetTime()
	if not fresh and reading.time == now then return reading end
	reading.time = now
	local x, y, _, instance = UnitPosition("player")
	if x == nil or issecret(x) or issecret(y) or issecret(instance) then
		x, y, instance = nil, nil, nil
	end
	reading.x, reading.y, reading.instance = x, y, instance
	local facing = GetPlayerFacing and GetPlayerFacing()
	if type(facing) ~= "number" or issecret(facing) then facing = nil end
	reading.facing = facing
	local zoom = Minimap:GetZoom()
	reading.zoom = type(zoom) == "number" and not issecret(zoom) and zoom or 0
	reading.indoors = IsIndoors and IsIndoors() and true or false
	return reading
end

engineFrame:SetScript("OnUpdate", function(_, elapsed)
	local now = Engine.Read()
	now.elapsed = elapsed
	for i = 1, #parts do
		local part = parts[i]
		if part.running then part.step(now) end
	end
end)

-- Which parts run, and whether the engine does. A part that starts while the engine is stopped
-- for an instance is told so once.
local function Check()
	local any = false
	for i = 1, #parts do
		local part = parts[i]
		part.running = part.wanted and (not part.frame or part.frame:IsVisible()) or false
		any = any or part.running
	end
	engineFrame:SetShown(any and not inInstance)
	for i = 1, #parts do
		local part = parts[i]
		if part.running and inInstance and not part.told then
			part.told = true
			part.step(PAUSED)
		elseif not inInstance or not part.running then
			part.told = false
		end
	end
end
Engine.Check = Check

-- step(reading): what the part does each frame. frame (optional): one of ours it lives on.
function Engine:Add(key, step, frame)
	local part = {key = key, step = step, frame = frame, wanted = false}
	parts[#parts + 1] = part
	byKey[key] = part
	if frame then
		frame:HookScript("OnShow", Check)
		frame:HookScript("OnHide", Check)
	end
end

function Engine:Want(key, on)
	local part = byKey[key]
	on = on and true or false
	if not part or part.wanted == on then return end
	part.wanted = on
	Check()
end

-- Whether the engine is stopped for an instance (the parts then show nothing of theirs).
function Engine:IsPaused()
	return inInstance
end

local function CheckInstance()
	local inside = IsInInstance()
	inside = not issecret(inside) and inside and true or false
	if inside == inInstance then return end
	inInstance = inside
	Check()
end
ns:RegisterEvent("PLAYER_ENTERING_WORLD", CheckInstance)
ns:RegisterEvent("ZONE_CHANGED_NEW_AREA", CheckInstance)


--[[ Shape and size ]]--

local SQUARE_MASK = "Interface\\Buttons\\WHITE8X8"

-- The game's hybrid minimap (Blizzard_HybridMinimap, loaded where the map is drawn from the world
-- map's art) has its own round mask: made square too (FlareUI, Modules/Minimap.lua).
local function SquareHybrid()
	local hybrid = _G.HybridMinimap
	local mask = hybrid and hybrid.CircleMask
	if not (mask and hybrid.MapCanvas and hybrid.MapCanvas.SetMaskTexture) then return end
	mask:SetTexture(SQUARE_MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
	hybrid.MapCanvas:SetMaskTexture(mask)
end

local maskWatched, maskGuard = false, false

function S.ApplyShape()
	if not ns.db.miniSquare then return end
	local blizzard = S.blizzard
	Minimap:SetMaskTexture(SQUARE_MASK)
	-- Forever's own minimap skin puts its round mask back each time rotateMinimap changes (FlareUI
	-- found it: Modules/Minimap.lua, KeepMask): the square goes back on at once
	if not maskWatched then
		maskWatched = true
		hooksecurefunc(Minimap, "SetMaskTexture", function(_, texture)
			if maskGuard or not ns.db.miniSquare or texture == SQUARE_MASK then return end
			maskGuard = true
			Minimap:SetMaskTexture(SQUARE_MASK)
			maskGuard = false
		end)
		if _G.HybridMinimap then
			F.Call(SquareHybrid)
		elseif EventUtil and EventUtil.ContinueOnAddOnLoaded then
			EventUtil.ContinueOnAddOnLoaded("Blizzard_HybridMinimap", function() F.Call(SquareHybrid) end)
		end
	end
	-- read by minimap button libraries to place their buttons
	function GetMinimapShape() return "SQUARE" end
	-- quest/archaeology/task areas draw a checkered ring at the round map's
	-- radius; the round border hides it, a square map shows it as an arc
	for _, kind in ipairs({"Quest", "Arch", "Task"}) do
		local scalar, alpha = Minimap["Set" .. kind .. "BlobRingScalar"], Minimap["Set" .. kind .. "BlobRingAlpha"]
		if scalar then scalar(Minimap, 0) end
		if alpha then alpha(Minimap, 0) end
	end
	-- the round ring and compass do not fit a square; the zone bar on top stays
	for _, key in ipairs({"compass", "border", "north"}) do
		S.FadeTextures(blizzard[key])
	end
	if blizzard.worldMap then blizzard.worldMap:SetParent(hiddenParent) end
	if blizzard.toggle then blizzard.toggle:SetParent(hiddenParent) end

	-- the thin gold rim of the addon's windows (Theme)
	mapBorder = CreateFrame("Frame", nil, Minimap)
	mapBorder:SetPoint("TOPLEFT", -5, 5)
	mapBorder:SetPoint("BOTTOMRIGHT", 5, -5)
	local fill, rim = Skin.Box(mapBorder)
	fill:Hide() -- (the body is mapBack's, under the map)
	mapBorder.fuiStyle = nil -- a fixed rim, no states
	rim:SetVertexColor(T.RGBA("rim"))
	mapBorder:SetFrameLevel(Minimap:GetFrameLevel() + 3) -- over our own minimap's squares and quest areas
	-- the window's body under the map: shadow and dark gradient in the gap to the rim
	mapBack = CreateFrame("Frame", nil, MinimapCluster or UIParent)
	mapBack:SetFrameStrata(Minimap:GetFrameStrata())
	mapBack:SetFrameLevel(max(0, Minimap:GetFrameLevel() - 1))
	mapBack:SetAllPoints(mapBorder)
	local _, backRim = Skin.Window(mapBack)
	backRim:Hide() -- (the rim is mapBorder's, over the map)
	ours[mapBack] = true
	-- not a child of the map (it lies under it): hidden with it (the game's key that hides the
	-- minimap leaves the cluster shown), as the rim is
	local function FollowMap() mapBack:SetShown(Minimap:IsShown()) end
	Minimap:HookScript("OnShow", FollowMap)
	Minimap:HookScript("OnHide", FollowMap)
	FollowMap()
	S.mapBorder, S.mapBack = mapBorder, mapBack
end


--[[ Compass ]]--

-- The square map hides the game's round compass: N, E, S and W are written inside its edges
-- instead, north in the game's yellow. With the game's "rotate minimap" on they go round with
-- the map, along the square's edge (a part of the engine above); still, nothing runs. Where the
-- facing is not known (inside an instance: the engine is stopped there), a turning map's
-- letters are hidden rather than left pointing the wrong way.
local COMPASS = {
	{"COMPASS_N", 0, 1, "title"}, {"COMPASS_E", 1, 0, "text"},
	{"COMPASS_S", 0, -1, "text"}, {"COMPASS_W", -1, 0, "text"},
}
local COMPASS_INSET = T.space.sm -- from the map's edge to a letter's centre
local compass, compassFacing
local rotating = false -- the game's "rotate minimap", kept by Rotation() (CVAR_UPDATE)

-- The letters for a facing (nil: not known, hidden while the map turns). force: placed again even
-- for the same facing (the map's size changed); with no reading given, a fresh one.
local function PlaceCompass(force, now)
	local facing = 0
	if rotating then
		facing = (now or Engine.Read(force)).facing
		if Engine:IsPaused() then facing = nil end
	end
	compass:SetAlpha(facing and 1 or 0)
	if not facing or (not force and facing == compassFacing) then return end
	compassFacing = facing
	local half = math.min(Minimap:GetWidth(), Minimap:GetHeight()) / 2 - COMPASS_INSET
	if half <= 0 then return end
	-- the map turned so the character faces up: a direction turns by -facing
	local c, s = math.cos(-facing), math.sin(-facing)
	for i, spec in ipairs(COMPASS) do
		local dx, dy = spec[2] * c - spec[3] * s, spec[2] * s + spec[3] * c
		local reach = half / max(math.abs(dx), math.abs(dy)) -- out to the square's edge
		local text = compass.letters[i]
		text:ClearAllPoints()
		text:SetPoint("CENTER", Minimap, "CENTER", dx * reach, dy * reach)
	end
end

-- Whether the letters are drawn: the option, on the square map (the round one keeps the game's).
function MiniMap:HasCompass()
	return ns.db.miniSquare and ns.db.miniCompass and true or false
end

function MiniMap:ApplyCompass()
	local on = MiniMap:HasCompass()
	if on and not compass then
		compass = CreateFrame("Frame", nil, Minimap)
		compass:SetAllPoints()
		compass:SetFrameLevel(Minimap:GetFrameLevel() + 4) -- with the pins, under the coordinates
		compass.letters = {}
		for i, spec in ipairs(COMPASS) do
			local text = compass:CreateFontString(nil, "OVERLAY")
			text:SetFontObject(T.font.Heading)
			text:SetTextColor(T.RGBA(spec[4]))
			text:SetShadowColor(T.RGBA("shadow")) -- read over any ground
			text:SetText(ns.L[spec[1]])
			compass.letters[i] = text
		end
		-- turns only with the game's option on (a part of the engine), and then only while the
		-- character turns
		Engine:Add("compass", function(now) PlaceCompass(false, now) end, compass)
		local function Rotation()
			rotating = GetCVar("rotateMinimap") == "1"
			Engine:Want("compass", rotating)
			PlaceCompass(true)
		end
		ns:RegisterEvent("CVAR_UPDATE", function(_, name)
			if name == "rotateMinimap" or name == "ROTATE_MINIMAP" then Rotation() end
		end)
		Minimap:HookScript("OnSizeChanged", function() if compass:IsShown() then PlaceCompass(true) end end)
		Rotation()
		ours[compass] = true
		S.compass = compass
	end
	if compass then
		compass:SetShown(on)
		if on then PlaceCompass(true) end
	end
	if ns.Coords and ns.Coords.Refresh then ns.Coords:Refresh() end -- (the coordinates make room for the S)
end

-- The whole minimap box grows (zone bar, icons and the box Edit Mode shows),
-- not the map alone: scaling only the map left the rest out of line.
function MiniMap:ApplyScale()
	Minimap:SetScale(1)
	if MinimapCluster then
		MinimapCluster:SetScale(ns.db.miniScale)
	else
		Minimap:SetScale(ns.db.miniScale)
	end
	self:UpdatePins(true)
	if self.Align then self:Align() end
end


--[[ Clutter: shown while the mouse is over the minimap ]]--

local hoverFrames = {}
local hovering = false

local function SetHover(shown)
	hovering = shown
	for _, frame in ipairs(hoverFrames) do
		if not ns.Own(frame).replaced then
			frame:SetAlpha(shown and 1 or 0)
		end
	end
end

local function CheckLeave()
	if Minimap:IsMouseOver() then return end
	for _, frame in ipairs(hoverFrames) do
		if frame:IsShown() and frame:IsMouseOver() then return end
	end
	SetHover(false)
end

local function HoverEnter()
	if not hovering then SetHover(true) end
end

local function HoverLeave()
	ns:Defer("miniHover", CheckLeave, 0.4)
end

function S.AddHover(frame)
	if not frame then return end
	hoverFrames[#hoverFrames + 1] = frame
	frame:HookScript("OnEnter", HoverEnter)
	frame:HookScript("OnLeave", HoverLeave)
	if frame.Button then
		frame.Button:HookScript("OnEnter", HoverEnter)
		frame.Button:HookScript("OnLeave", HoverLeave)
	end
	frame:SetAlpha(hovering and 1 or 0)
end

function S.ApplyClutter()
	local blizzard = S.blizzard
	if ns.db.miniWheel then
		-- the mouse wheel zooms instead
		for _, key in ipairs({"zoomIn", "zoomOut"}) do
			if blizzard[key] then blizzard[key]:SetParent(hiddenParent) end
		end
	end
	if not ns.db.miniClutter then return end
	-- (the landing page button is left alone: in this client it can be the group finder)
	for _, key in ipairs({"tracking", "calendar", "clock"}) do -- the addon menu opens from our corner button
		S.AddHover(blizzard[key])
	end
	Minimap:HookScript("OnEnter", HoverEnter)
	Minimap:HookScript("OnLeave", HoverLeave)
	SetHover(false)
end
