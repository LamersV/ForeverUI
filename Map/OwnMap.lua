--[[
	ForeverMap: our own map, drawn over the game's.

	On and off by the option "ownMap", the button by the zoom buttons or /foui map mapa. The
	game's window stays as it is (title, navigation bar, quest log, its buttons, which map is
	shown); only the map inside is ours: the game's canvas is hidden and ours shows in its
	place, built from the same art the game uses (the map's art layer, the explored areas,
	the highlight of the zone under the cursor). On it:
	  * the wheel (towards the cursor) and the buttons zoom smoothly up to the maximum zoom,
	    dragging moves the map, and zoomed in on the map you are in the view follows you until
	    you take the map over (see follow)
	  * on a zone, dragging goes on past its edge: over the world as OpenMap stitches it (every
	    zone painted, the land not explored yet shaded: MapStitch.lua), or else its continent's
	    art, the minimap's pictures there too; let go with the view's middle on the next zone,
	    that one opens as it is on screen, and the view following you crosses the same way. On a
	    continent the zoom goes on to a zone's scale, the stitched world coming in over its art
	    (docs/PLANO-MAPA-CONTINUO.md, routes A and B)
	  * left-click a zone to open it (past the edge too), right-click goes back to the map
	    above, Ctrl+click sets the waypoint there
	  * our pins (Pins.lua move onto this canvas) and, in our look, what the game's canvas
	    showed: quests of the log, points of interest (capitals...), the waypoint, the
	    character and the group
	  * the areas of the quests in progress (QuestAreas.lua), with their tooltip
	  * other addons' frames anchored on the game's canvas (the Dungeon Journal's markers),
	    moved onto ours (see FindForeign)
	Not drawn here: the game's own dungeon entrance and vignette pins,
	and the fog of war of the maps that have it.
--]]

local _, F = ...
local ns = F.Map
local TITLE_R, TITLE_G, TITLE_B = F.Theme.RGBA("title") -- (the game's gold, from the theme)
local L = ns.L

local OwnMap = {}
ns.OwnMap = OwnMap

local STEP, CENTER_ZOOM, DRAG_PIXELS, FOLLOW_EVERY = ns.ZOOM_STEP, ns.CENTER_ZOOM, ns.DRAG_PIXELS, ns.FOLLOW_EVERY
local HOVER_EVERY = 0.05 -- the zone under the cursor, explored areas shown by hovering, units
local ARROW_SIZE = 30 -- on screen, times the pin scale option
local MEMBER_SIZE = 14
local POI_ICONS = "Interface\\Minimap\\POIIcons"

local ceil, min, max, abs = math.ceil, math.min, math.max, math.abs
local issecret = ns.issecret

local map, scroll, gameCanvas
local view, canvas, art, marks, label, highlight
local tiles, overlays, hoverOverlays = {}, {}, {}
local arrow
local areas, areasScale, areasDirty -- quest areas (QuestAreas.lua), the scale they were drawn at, a redraw due
local areasSettle -- drawn while the scale changed: once more at the next frame, laid out by then
local laidScale -- the canvas' scale the pins were last laid out for
local rescaled -- the pins kept for a gliding zoom's scale since (Pins:Rescale): laid out once it settles
local exploredDirty -- something was explored while the map was closed
local members = {}
local active = false
local mapID
local zoom, target = 1, 1 -- shown and wanted zoom (times the whole map)
local wantX, wantY = 0.5, 0.5 -- the wanted middle of the view (kept on the map when shown)
-- Following the character stops once you take the map over (a wheel zoom away from the
-- character, a drag, a click) and comes back with the center button, the map opened again or
-- another map shown.
local follow = {paused = false, wait = 0}
local anchor -- {x, y, dx, dy} while a wheel zoom glides: the map point kept under the cursor
local drag -- {x, y, cx, cy, moved} while the left button is held on the map
local hoverWait = 0
local hoverGroup
-- Past the zone's edge (docs/PLANO-MAPA-CONTINUO.md, route A): on a zone of a continent the view
-- goes on past its edge, over the continent's art (and the minimap's pictures, MapDetail.lua);
-- let go with the view's middle on another zone, that zone opens, as it is on screen.
local beyond -- {continent, rect = the zone on it {left, right, top, bottom}, left, right, top, bottom = the continent on the zone}, or nil (stops at its edge)
local backTiles = {}
local cross -- a drag let go, a zoom or the view following you may have left the zone: looked at once the zoom settles
local deep = 1 -- the maximum zoom, times the option's (a continent goes on to a zone's scale)
local stitched -- the stitched world paints the shown zone (MapStitch.lua): its own art not drawn
local detail -- the minimap's pictures (MapDetail.lua), over the art, cut at the map's edges only when it stops there
local LoadMap, PlaceSea

function OwnMap:IsActive()
	return active
end

function OwnMap:MapID()
	return mapID
end


--[[ Geometry ]]--

local function Size()
	return canvas:GetWidth(), canvas:GetHeight()
end

-- The scale that shows the whole map in the view.
local function Fit()
	local vw, vh = view:GetSize()
	local w, h = Size()
	if not (vw and vw > 0 and vh and vh > 0 and w > 0 and h > 0) then return end
	return min(vw / w, vh / h)
end

local function MaxZoom()
	return max(1, ns.db.mapMaxZoom or 4) * deep
end

-- Past a zone's edge, the view's middle goes at most MARGIN of the map out, and only over its
-- continent; the zone's own middle is always allowed (a zone on the continent's edge, whole).
local MARGIN = 0.5
local function Between(value, low, high)
	low = min(max(-MARGIN, low), 0.5)
	high = max(min(1 + MARGIN, high), 0.5)
	return max(low, min(high, value))
end

-- Half the view's size on the map (map units) at a scale.
local function Half(scale)
	local vw, vh = view:GetSize()
	local w, h = Size()
	return vw / (w * scale) / 2, vh / (h * scale) / 2
end

-- A middle of the view kept where the map fills the view at a scale (past the edge: see Between).
local function Clamp(x, y, scale)
	local halfX, halfY = Half(scale)
	if beyond then
		return Between(x, beyond.left + halfX, beyond.right - halfX), Between(y, beyond.top + halfY, beyond.bottom - halfY)
	end
	halfX, halfY = min(0.5, halfX), min(0.5, halfY)
	return max(halfX, min(1 - halfX, x)), max(halfY, min(1 - halfY, y))
end

local function Place()
	local fit = Fit()
	if not fit then return end
	local scale = fit * zoom
	local x, y = Clamp(wantX, wantY, scale)
	local vw, vh = view:GetSize()
	local w, h = Size()
	canvas:SetScale(scale)
	canvas:ClearAllPoints()
	-- (offsets in the canvas' own units)
	canvas:SetPoint("TOPLEFT", view, "TOPLEFT", vw / 2 / scale - x * w, -(vh / 2 / scale - y * h))
	-- the minimap's detail up close (MapDetail.lua): the squares in view, at the strength of this
	-- zoom (past the edge too, when the view goes there)
	local halfX, halfY = Half(scale)
	F.Call(ns.MapStitch.Update, ns.MapStitch, x, y, halfX, halfY, zoom) -- (the world near the view)
	PlaceSea(scale)
	if not beyond then halfX, halfY = min(0.5, halfX), min(0.5, halfY) end
	F.Call(ns.MapDetail.Update, ns.MapDetail, x, y, halfX, halfY, w, h, scale, zoom, MaxZoom())
	-- the pins, the character and the group are on the canvas and move with it: laid out
	-- again only when its scale changes (zoom, a new map, the window's size). While the zoom
	-- glides, only kept at their size on screen (Pins:Rescale: no clusters, no selection), laid
	-- out once it settles (this same call, with zoom == target)
	if scale ~= laidScale or (rescaled and zoom == target) then
		if zoom ~= target then
			rescaled = true
			ns.Pins:Rescale()
		else
			-- (also when the glide came back to the scale laid out before: the pins were kept for
			-- the frames in between)
			rescaled = false
			laidScale = scale
			ns.Pins:Layout()
		end
		OwnMap:UpdateUnits()
	end
	-- the areas are drawn for a size on screen (the frame's scale does not scale what it drew):
	-- again for each new scale, in the same frame (OnUpdate, after this), so they keep with the
	-- map while the zoom glides
	if areas and scale ~= areasScale then
		areasDirty = true
	end
end

-- The view placed again where it is (an option of what it draws changed).
function OwnMap:Replace()
	if active then Place() end
end

function OwnMap.DrawAreas()
	if not (active and areas and mapID) then return end
	areasScale = canvas:GetScale()
	areas:GetRect() -- (its place for the new scale worked out now, not at the frame's end)
	ns.QuestAreas:Draw(areas, mapID)
end

-- The cursor on our map (0-1), or nil when it is not over it.
function OwnMap:Cursor()
	if not (active and view:IsVisible() and view:IsMouseOver()) then return end
	local x, y = GetCursorPosition()
	local scale = canvas:GetEffectiveScale()
	local left, top = canvas:GetLeft(), canvas:GetTop()
	local w, h = Size()
	if not (left and top and w > 0 and h > 0) then return end
	return (x / scale - left) / w, (top - y / scale) / h
end


--[[ Art ]]--

-- The map's tiles, as the game lays them out (its first art layer is the canvas' size).
local function LoadArt()
	for _, tile in ipairs(tiles) do
		tile:Hide()
	end
	local layers = mapID and C_Map.GetMapArtLayers(mapID)
	local layer = layers and layers[1]
	if not layer then
		canvas:SetSize(1002, 668)
		return
	end
	canvas:SetSize(layer.layerWidth, layer.layerHeight)
	local cols = ceil(layer.layerWidth / layer.tileWidth)
	local rows = ceil(layer.layerHeight / layer.tileHeight)
	local textures = C_Map.GetMapArtLayerTextures(mapID, 1) or {}
	local index = 0
	for row = 1, rows do
		for col = 1, cols do
			index = index + 1
			local tile = tiles[index]
			if not tile then
				tile = art:CreateTexture(nil, "BACKGROUND", nil, -7)
				tiles[index] = tile
			end
			local file = textures[(row - 1) * cols + col]
			if file then
				tile:SetSize(layer.tileWidth, layer.tileHeight)
				tile:ClearAllPoints()
				tile:SetPoint("TOPLEFT", art, "TOPLEFT", (col - 1) * layer.tileWidth, -(row - 1) * layer.tileHeight)
				tile:SetTexture(file, nil, nil, "TRILINEAR")
				tile:Show()
			end
		end
	end
end

--[[ Past the zone's edge ]]--

local ZONE = Enum.UIMapType and Enum.UIMapType.Zone or 3
local CONTINENT = Enum.UIMapType and Enum.UIMapType.Continent or 2
-- the capitals: never opened by passing over them (a click opens them, as before)
local CAPITALS = {[1453] = true, [1454] = true, [1455] = true, [1456] = true, [1457] = true, [1458] = true}
local BEYOND_SHADE = 0.85 -- the continent's art past the edge, a little darker than the zone's own
local MOST_DEPTH = 12 -- a continent's maximum zoom, at most this many times the option's

-- The continent a zone lies on (up its parents), or nil: not a zone, or on none, or a capital (its
-- small rectangle blew the land round it up into blocks over the city, 22/11: it stops at its edge).
local function ContinentOf(id)
	if CAPITALS[id] then return end
	local info = C_Map.GetMapInfo(id)
	if not info or info.mapType ~= ZONE then return end
	local parent = info.parentMapID
	for _ = 1, 6 do
		if type(parent) ~= "number" or parent <= 0 then return end
		local up = C_Map.GetMapInfo(parent)
		if not up then return end
		if up.mapType == CONTINENT then return parent end
		parent = up.parentMapID
	end
end

-- The continent's art laid out around the zone (on the canvas itself: under the zone's art, not
-- cut at the zone's edges), placed by the zone's rectangle on the continent (ns.ChildRect, as our
-- pins use). The continent's last tiles cut at its art's size (their files reach past it).
-- With the stitched world drawn (MapStitch.lua: its tiles paint the land and the sea off the coasts):
-- no continent art (blown up, it fell into blocks, 22/11) but the open sea, a smooth field of its
-- colour (SeaField) mottled by the sea paper (its grain kept on screen by PlaceSea), as OpenMap's.
local SEA_TILE = 512 -- the sea paper's tile, in pixels on screen (its file's own size)
local SEA_SHIFT = {0, 0.37} -- (the two papers' offsets, in tiles: their grains do not line up)
local SEA_PAPER_ALPHA = 0.6
local seaField
local seaPaper = {}

function PlaceSea(scale)
	local sea = beyond and beyond.sea
	if not sea then return end
	local tile = SEA_TILE / scale
	for i, texture in ipairs(seaPaper) do
		local shift = SEA_SHIFT[i]
		texture:SetTexCoord(sea[1] / tile + shift, (sea[1] + sea[3]) / tile + shift,
			sea[2] / tile + shift * 1.7, (sea[2] + sea[4]) / tile + shift * 1.7)
	end
end

local function LoadBeyond()
	beyond = nil
	for _, tile in ipairs(backTiles) do
		tile:Hide()
	end
	if seaField then seaField:Hide() end
	for _, texture in ipairs(seaPaper) do
		texture:Hide()
	end
	local continent = mapID and ContinentOf(mapID)
	local rect = continent and ns.ChildRect(mapID, continent)
	local layers = rect and C_Map.GetMapArtLayers(continent)
	local layer = layers and layers[1]
	if not layer then return end
	local spanX, spanY = rect[2] - rect[1], rect[4] - rect[3]
	beyond = {continent = continent, rect = rect, left = -rect[1] / spanX, right = (1 - rect[1]) / spanX,
		top = -rect[3] / spanY, bottom = (1 - rect[3]) / spanY}
	local w, h = Size()
	local kx, ky = w / spanX / layer.layerWidth, h / spanY / layer.layerHeight -- a continent pixel in the zone's units
	local x0, y0 = beyond.left * w, beyond.top * h
	local contW, contH = layer.layerWidth * kx, layer.layerHeight * ky

	local field, dark, light = ns.MapStitch:Sea(continent)
	if field and ns.MapStitch:Covers(mapID) then
		if not seaField then
			seaField = canvas:CreateTexture(nil, "BACKGROUND", nil, -8)
			for i, file in ipairs({dark, light}) do
				local texture = canvas:CreateTexture(nil, "BACKGROUND", nil, -7)
				texture:SetTexture(file, "REPEAT", "REPEAT")
				texture:SetAlpha(SEA_PAPER_ALPHA)
				seaPaper[i] = texture
			end
		end
		seaField:SetTexture(field, nil, nil, "LINEAR")
		for _, texture in ipairs({seaField, unpack(seaPaper)}) do
			texture:ClearAllPoints()
			texture:SetPoint("TOPLEFT", canvas, "TOPLEFT", x0, -y0)
			texture:SetSize(contW, contH)
			texture:Show()
		end
		beyond.sea = {x0, y0, contW, contH}
		return
	end

	local cols = ceil(layer.layerWidth / layer.tileWidth)
	local rows = ceil(layer.layerHeight / layer.tileHeight)
	local textures = C_Map.GetMapArtLayerTextures(continent, 1) or {}
	local index = 0
	for row = 1, rows do
		for col = 1, cols do
			index = index + 1
			local tile = backTiles[index]
			if not tile then
				tile = canvas:CreateTexture(nil, "BACKGROUND", nil, -6)
				tile:SetVertexColor(BEYOND_SHADE, BEYOND_SHADE, BEYOND_SHADE)
				backTiles[index] = tile
			end
			local file = textures[(row - 1) * cols + col]
			if file then
				local pw = min(layer.tileWidth, layer.layerWidth - (col - 1) * layer.tileWidth)
				local ph = min(layer.tileHeight, layer.layerHeight - (row - 1) * layer.tileHeight)
				tile:SetTexture(file, nil, nil, "TRILINEAR")
				tile:SetTexCoord(0, pw / layer.tileWidth, 0, ph / layer.tileHeight)
				tile:SetSize(pw * kx, ph * ky)
				tile:ClearAllPoints()
				tile:SetPoint("TOPLEFT", canvas, "TOPLEFT", x0 + (col - 1) * layer.tileWidth * kx, -(y0 + (row - 1) * layer.tileHeight * ky))
				tile:Show()
			end
		end
	end
end

-- On a continent the zoom goes on until a zone of middle size fills the view as at its own
-- maximum zoom: the option's maximum over the middle zone's width on the continent (worked out
-- once per continent). 1 on any other map.
local depths = {}
local function Depth(id)
	local info = id and C_Map.GetMapInfo(id)
	if not info or info.mapType ~= CONTINENT then return 1 end
	if depths[id] then return depths[id] end
	local widths = {}
	local ok, children = pcall(C_Map.GetMapChildrenInfo, id, ZONE)
	for _, child in ipairs(ok and type(children) == "table" and children or {}) do
		local rect = not CAPITALS[child.mapID] and ns.ChildRect(child.mapID, id)
		if rect then widths[#widths + 1] = rect[2] - rect[1] end
	end
	local depth = 1
	if #widths > 0 then
		table.sort(widths)
		depth = max(1, min(MOST_DEPTH, 1 / widths[ceil(#widths / 2)]))
	end
	depths[id] = depth
	return depth
end

-- The zone at x, y past the shown zone's edge (on its map's 0-1, out of it): its id, name and the
-- spot on the continent; nil over the sea, the zone itself, a capital or a map that is no zone.
local function ZoneAt(x, y)
	if not beyond then return end
	local rect = beyond.rect
	local cx, cy = rect[1] + x * (rect[2] - rect[1]), rect[3] + y * (rect[4] - rect[3])
	if cx < 0 or cx > 1 or cy < 0 or cy > 1 then return end
	local info = C_Map.GetMapInfoAtPosition(beyond.continent, cx, cy)
	local id = info and info.mapID
	if type(id) ~= "number" or id == mapID or CAPITALS[id] or info.mapType ~= ZONE then return end
	if not ns.ChildRect(id, beyond.continent) then return end
	return id, info.name, cx, cy
end

-- The view as it is on screen, to be kept into another zone of the same continent: the spot on
-- the continent for its middle (cx, cy) and the continent's width on screen.
local function CarryAt(cx, cy)
	local rect = beyond.rect
	return {continent = beyond.continent, x = cx, y = cy, width = (Fit() or 1) * zoom * canvas:GetWidth() / (rect[2] - rect[1])}
end

-- The character on the shown zone's 0-1 even off it (by the continent), or nil.
local function PlayerBeyond()
	if not beyond then return end
	local cx, cy = ns.PlayerPosition(beyond.continent)
	if not cx then return end
	local rect = beyond.rect
	return (cx - rect[1]) / (rect[2] - rect[1]), (cy - rect[3]) / (rect[4] - rect[3])
end

-- The game moved its map while the view follows you on a zoom (you walked into the next zone):
-- the view kept as it is, on you, instead of the new zone whole.
local function FollowCarry(id)
	if not (active and beyond and type(id) == "number" and id ~= mapID) then return end
	if not (ns.db.mapFollow and not follow.paused and target > 1.01) then return end
	local cx, cy = ns.PlayerPosition(beyond.continent)
	if cx and ns.PlayerPosition(id) then return CarryAt(cx, cy) end
end

-- Let go with the view's middle past the zone's edge, over another zone: that zone opens, the view
-- kept as it is on screen.
local function CrossOver()
	if not beyond then return end
	local x, y = Clamp(wantX, wantY, (Fit() or 1) * zoom)
	if x >= 0 and x <= 1 and y >= 0 and y <= 1 then return end
	local id, _, cx, cy = ZoneAt(x, y)
	if id then LoadMap(false, id, CarryAt(cx, cy)) end
end

-- The explored areas drawn over the tiles (as the game's exploration layer); those the
-- game shows only under the mouse are kept with their hit rectangle.
local function LoadExplored()
	for _, texture in ipairs(overlays) do
		texture:Hide()
	end
	wipe(hoverOverlays)
	hoverGroup = nil
	local layers = mapID and C_Map.GetMapArtLayers(mapID)
	local layer = layers and layers[1]
	local list = layer and C_MapExplorationInfo and C_MapExplorationInfo.GetExploredMapTextures(mapID)
	if not list then return end
	local tileW, tileH = layer.tileWidth, layer.tileHeight
	local count = 0
	for group, info in ipairs(list) do
		local wide, tall = ceil(info.textureWidth / tileW), ceil(info.textureHeight / tileH)
		for j = 1, tall do
			local pixelH, fileH = tileH, tileH
			if j == tall then
				pixelH = info.textureHeight % tileH
				if pixelH == 0 then pixelH = tileH end
				fileH = 16
				while fileH < pixelH do fileH = fileH * 2 end
			end
			for k = 1, wide do
				local pixelW, fileW = tileW, tileW
				if k == wide then
					pixelW = info.textureWidth % tileW
					if pixelW == 0 then pixelW = tileW end
					fileW = 16
					while fileW < pixelW do fileW = fileW * 2 end
				end
				count = count + 1
				local texture = overlays[count]
				if not texture then
					texture = art:CreateTexture(nil, "ARTWORK")
					overlays[count] = texture
				end
				texture:SetSize(pixelW, pixelH)
				texture:SetTexture(info.fileDataIDs[(j - 1) * wide + k], nil, nil, "TRILINEAR")
				texture:SetTexCoord(0, pixelW / fileW, 0, pixelH / fileH)
				texture:ClearAllPoints()
				texture:SetPoint("TOPLEFT", art, "TOPLEFT", info.offsetX + tileW * (k - 1), -(info.offsetY + tileH * (j - 1)))
				local sub = info.isDrawOnTopLayer and 1 or 0
				if info.isShownByMouseOver then
					texture:SetDrawLayer("ARTWORK", sub + 1)
					texture.group, texture.hit = group, info.hitRect
					hoverOverlays[#hoverOverlays + 1] = texture
					texture:Hide()
				else
					texture:SetDrawLayer("ARTWORK", sub)
					texture:Show()
				end
			end
		end
	end
end

-- The highlight of the zone under the cursor (as the game's), x, y on the map or nil.
local lastHighlight
local function UpdateHighlight(x, y)
	if not x then
		highlight:Hide()
		lastHighlight = nil
		return
	end
	local fileID, atlas, texX, texY, sizeX, sizeY, posX, posY = C_Map.GetMapHighlightInfoAtPosition(mapID, x, y)
	local key = (atlas or fileID or 0) .. ":" .. (posX or 0) .. ":" .. (posY or 0)
	if key == lastHighlight then return end
	lastHighlight = key
	local w, h = Size()
	highlight:ClearAllPoints()
	if atlas then
		highlight:SetAtlas(atlas, true, "TRILINEAR")
		highlight:SetPoint("CENTER", art, "CENTER", (posX + 0.5 * sizeX - 0.5) * w, -(posY + 0.5 * sizeY - 0.5) * h)
		highlight:Show()
	elseif fileID and fileID > 0 and sizeX > 0 and sizeY > 0 then
		highlight:SetTexture(fileID, nil, nil, "TRILINEAR")
		highlight:SetTexCoord(0, texX, 0, texY)
		highlight:SetSize(sizeX * w, sizeY * h)
		highlight:SetPoint("TOPLEFT", art, "TOPLEFT", posX * w, -posY * h)
		highlight:Show()
	else
		highlight:Hide()
	end
end

-- The explored area shown only under the mouse (x, y on the map or nil).
local function UpdateHoverOverlays(x, y)
	local group
	if x and #hoverOverlays > 0 then
		local w, h = Size()
		local px, py = x * w, y * h
		for _, texture in ipairs(hoverOverlays) do
			local hit = texture.hit
			if px >= hit.left and px <= hit.right and py >= hit.top and py <= hit.bottom then
				group = texture.group
				break
			end
		end
	end
	if group == hoverGroup then return end
	hoverGroup = group
	for _, texture in ipairs(hoverOverlays) do
		texture:SetShown(texture.group == group)
	end
end

local function UpdateHover()
	local x, y = OwnMap:Cursor()
	local name = ""
	if (drag and drag.moved) or not x then
		x, y = nil, nil
	elseif x < 0 or x > 1 or y < 0 or y > 1 then
		name = select(2, ZoneAt(x, y)) or "" -- past the edge: the zone there
		x, y = nil, nil
	end
	if x then
		local info = C_Map.GetMapInfoAtPosition(mapID, x, y)
		if info and info.mapID and info.mapID ~= mapID and info.name then
			name = info.name
		end
	end
	label:SetText(name)
	-- the quest whose area is under the cursor, unless a pin has the tooltip
	local owner = GameTooltip:GetOwner()
	local shown = x and (not owner or owner == view) and ns.QuestAreas:Tooltip(areas, view, x, y)
	if not shown and owner == view then
		GameTooltip:Hide()
	end
	UpdateHighlight(x, y)
	UpdateHoverOverlays(x, y)
end


--[[ The character and the group ]]--

local function PlaceMark(frame, x, y, k, w, h)
	frame:SetScale(k)
	frame:ClearAllPoints()
	frame:SetPoint("CENTER", canvas, "TOPLEFT", x * w / k, -y * h / k)
	frame:Show()
end

local function MemberEnter(self)
	if not self.unit then return end
	GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
	GameTooltip:SetText(UnitName(self.unit) or "", 1, 1, 1)
	GameTooltip:Show()
end

local function Member(index)
	local frame = members[index]
	if frame then return frame end
	frame = CreateFrame("Button", nil, marks)
	frame:SetSize(MEMBER_SIZE, MEMBER_SIZE)
	frame.Icon = frame:CreateTexture(nil, "ARTWORK")
	frame.Icon:SetAllPoints()
	frame.Icon:SetTexture(ns.PARTY_ICON)
	frame:SetScript("OnEnter", MemberEnter)
	frame:SetScript("OnLeave", GameTooltip_Hide)
	members[index] = frame
	return frame
end

function OwnMap:UpdateUnits()
	if not (active and mapID) then return end
	local scale = canvas:GetScale()
	if not scale or scale <= 0 then return end
	local k = ns.db.pinScale / scale
	local w, h = Size()

	local count = 0
	local raid = IsInRaid()
	local size = raid and GetNumGroupMembers() or GetNumSubgroupMembers()
	for i = 1, size do
		local unit = raid and ns.RAID_UNITS[i] or ns.PARTY_UNITS[i]
		if not UnitIsUnit(unit, "player") then
			local x, y = ns.PlayerPosition(mapID, unit)
			if x then
				count = count + 1
				local frame = Member(count)
				frame.unit = unit
				local _, class = UnitClass(unit)
				local color = class and not issecret(class) and RAID_CLASS_COLORS[class]
				if color then
					frame.Icon:SetVertexColor(color.r, color.g, color.b)
				else
					frame.Icon:SetVertexColor(1, 1, 1)
				end
				PlaceMark(frame, x, y, k, w, h)
			end
		end
	end
	for i = count + 1, #members do
		members[i]:Hide()
		members[i].unit = nil
	end

	local x, y = ns.PlayerPosition(mapID)
	local facing = GetPlayerFacing and GetPlayerFacing()
	if x and type(facing) == "number" and not issecret(facing) then
		arrow.Icon:SetTexture(ns.db.playerArrow and ns.Arrow.TEXTURE or ns.Arrow.GAME_MAP)
		arrow.Icon:SetRotation(facing)
		PlaceMark(arrow, x, y, k, w, h)
	else
		arrow:Hide()
	end
end


--[[ Zoom, drag, follow ]]--

local function CurrentScale()
	return (Fit() or 1) * zoom
end

-- Where a wheel zoom holds the map: the point under the cursor, and how far it is from the
-- view's middle (view units), kept as the scale changes. Over the character's arrow it holds
-- the arrow and following goes on; anywhere else following stops.
local function WheelAnchor()
	local mx, my = OwnMap:Cursor()
	local fit = Fit()
	if not (mx and fit) then
		follow.paused = true
		return
	end
	local scale = fit * zoom
	local w, h = Size()
	local px, py = ns.PlayerPosition(mapID)
	local reach = ARROW_SIZE * (ns.db.pinScale or 1) * 0.6
	if px and abs(px - mx) * w * scale <= reach and abs(py - my) * h * scale <= reach then
		mx, my = px, py
	else
		follow.paused = true
	end
	local x, y = Clamp(wantX, wantY, scale)
	return {x = mx, y = my, dx = (mx - x) * w * scale, dy = (my - y) * h * scale}
end

-- atCursor: the wheel, which zooms towards the point under the cursor (the buttons zoom
-- around the view's middle).
function OwnMap:Zoom(direction, atCursor)
	if not active then return end
	local wanted = target * (direction > 0 and STEP or 1 / STEP)
	wanted = max(1, min(MaxZoom(), wanted))
	if wanted < 1.02 then wanted = 1 end
	if wanted == target then return end -- (already all the way in or out)
	-- from where the view is now: a middle wanted past the edge would pull the view back there
	wantX, wantY = Clamp(wantX, wantY, CurrentScale())
	anchor = atCursor and WheelAnchor() or nil
	target = wanted
	cross = true -- (towards a spot past the edge: that zone, once it settles)
end

-- Centers on the character (zooming in when the map is whole) and follows again. On another
-- map it goes back to the one you are in first. switched: already went back.
function OwnMap:Center(switched)
	if not active then return end
	follow.paused = false
	anchor = nil
	local x, y = ns.PlayerPosition(mapID)
	if not x then
		local best = not switched and C_Map.GetBestMapForUnit("player")
		if not best or best == mapID then return end
		OwnMap:ShowMap(best)
		return OwnMap:Center(true)
	end
	if target < 1.01 then
		target = min(MaxZoom(), CENTER_ZOOM)
	end
	wantX, wantY = x, y
	Place()
end

local function Click()
	local x, y = OwnMap:Cursor()
	if not x then return end
	if x < 0 or x > 1 or y < 0 or y > 1 then
		-- past the edge: the zone there opens, as a zone clicked on its continent
		local id = not IsControlKeyDown() and ZoneAt(x, y)
		if id then OwnMap:ShowMap(id) end
		return
	end
	if IsControlKeyDown() then
		ns:ToggleWaypoint(mapID, x, y)
		return
	end
	local info = C_Map.GetMapInfoAtPosition(mapID, x, y)
	if info and info.mapID and info.mapID ~= mapID then
		OwnMap:ShowMap(info.mapID)
	end
end

local function OnMouseDown(_, button)
	if button ~= "LeftButton" then return end
	local x, y = GetCursorPosition()
	local cx, cy = Clamp(wantX, wantY, CurrentScale())
	drag = {x = x, y = y, cx = cx, cy = cy, moved = false}
end

local function OnMouseUp(_, button)
	if button == "LeftButton" then
		local held = drag
		drag = nil
		if held and not held.moved then
			follow.paused = true -- clicked somewhere (a zone opened follows again: LoadMap)
			Click()
		elseif held then
			cross = true
		end
	elseif button == "RightButton" then
		ns.ShowParentMap()
	end
end

--[[ Other addons' frames on the game's canvas (the Dungeon Journal's markers...) ]]--

-- An addon may put its own frames on the game's canvas and anchor them itself, a point on
-- the canvas' top left at (width * x, -height * y) (the Dungeon Journal does, every 0.05 s:
-- WorldMapFrame:SetPinPosition fails on a frame that is not a game pin). With the game's
-- canvas hidden they would vanish. So each such frame (a child of that canvas that is not a
-- pin of the game's map system: IsMapPin) is hooked once, and each time its owner
-- anchors it there while ours is on, it is moved onto ours, in the same call (no frame drawn
-- in between): the same spot on the game's map (when ours shows another map, only a map inside
-- ours, through the maps' rectangles: OnOurMap; else it stays unseen on the hidden canvas, and a
-- line on our map says where they are: UpdateForeignHint), at the size it has on the game's map,
-- kept on screen as ours zooms. New frames are looked for when the canvas' number of children
-- changes (FindForeign). Once ours is off, it is given back its scale and the game's canvas (its
-- owner anchors it again). Its click, tooltip and look stay its owner's.
local foreign = setmetatable({}, {__mode = "k"}) -- frame -> its own scale
local hooked = setmetatable({}, {__mode = "k"})
local adopting = false
local childCount = 0

-- A pin of the game's map system (MapCanvasPinMixin: the game's pools' pins, and other addons' made
-- the same way): the game places and draws it on its own canvas, never ours to move. Told by the
-- mixin's method, which a pin keeps for good, not by owningMap alone: the game clears owningMap when
-- a pin goes back to its pool (OnPinReleased, Blizzard_MapCanvas.lua), and a pin seen then was taken
-- for another addon's frame and moved onto our map each time the game used it again (18/11: the
-- game's own quest button beside each of our badges, at the game's rounded spot).
local function IsMapPin(frame)
	return frame.owningMap ~= nil or frame.SetOwningMap ~= nil
end

local function OnOurMap(x, y)
	local gameID = map:GetMapID()
	if gameID == mapID then return x, y end
	-- Only the game's map or a map inside ours (a zone on the continent we show): the maps' own
	-- rectangles (ns.ChildRect, as our pins and the player's arrow use), not the world positions,
	-- whose continent rectangles do not match this client's art (a Dungeon Journal pin landed out
	-- in the sea). Never from a larger map into ours: with the game on the world map and ours on a
	-- zone, the world's pins (other addons' quests and places) landed all over the zone.
	if type(gameID) ~= "number" or type(mapID) ~= "number" then return end
	local rect = ns.ChildRect(gameID, mapID)
	if not rect then return end
	return rect[1] + x * (rect[2] - rect[1]), rect[3] + y * (rect[4] - rect[3])
end

-- A Dungeon Journal map marker (Systems/MapMarkers.lua: dungeonIcon and dungeonGlow, both the
-- game's "Dungeon" atlas, a small grey house on this client, set once when the marker is made;
-- the addon only shows or hides them after): our painted dungeon icon, as our own dungeon pins,
-- and no glow copy behind it; its quest turn-in marker, our complete-quest badge. Looks only,
-- once per marker.
local DUNGEON_ICON = ns.PIN_MEDIA .. "dungeon"
local TURN_IN_ICON, TURN_IN_SIZE = ns.PIN_MEDIA .. "quest_poi_complete", 26
local dressed = setmetatable({}, {__mode = "k"})

local function DressForeign(frame)
	if dressed[frame] then return end
	dressed[frame] = true
	local icon, glow = frame.dungeonIcon, frame.dungeonGlow
	if type(icon) == "table" and icon.SetTexture and icon.IsObjectType and icon:IsObjectType("Texture") then
		icon:SetTexture(DUNGEON_ICON)
		icon:SetTexCoord(0, 1, 0, 1)
		icon:SetSize(22, 22)
	end
	if type(glow) == "table" and glow.SetAlpha then glow:SetAlpha(0) end
	-- its quest turn-in marker (turnInButton: the game's quest POI ring, its inner glow on hover
	-- and the turn-in "?" atlas, or the addon's own picture; set once when made): our painted
	-- complete-quest badge, as our own quest POIs, the ring and glow out of sight
	local turnIn = frame.turnInButton
	if type(turnIn) == "table" and type(turnIn.icon) == "table" and turnIn.icon.SetTexture then
		for _, key in ipairs({"ring", "lit"}) do
			local region = turnIn[key]
			if type(region) == "table" and region.SetAlpha then region:SetAlpha(0) end
		end
		turnIn.icon:SetTexture(TURN_IN_ICON)
		turnIn.icon:SetTexCoord(0, 1, 0, 1)
		turnIn.icon:SetSize(TURN_IN_SIZE, TURN_IN_SIZE)
	end
end

-- (its owner anchors it again every 0.05 s: the parent and scale set again only when they changed,
-- each a new layout of the frame and its children)
local function Move(frame, point, scale, x, y)
	local parent = frame:GetParent()
	if parent ~= canvas then
		local level = frame:GetFrameLevel()
		-- (one child less on the game's canvas, not one more frame of its own: FindForeign)
		if parent == gameCanvas then childCount = childCount - 1 end
		frame:SetParent(canvas)
		frame:SetFrameLevel(level) -- (its owner's: the Dungeon Journal's are over everything)
	end
	if abs(frame:GetScale() - scale) > 1e-4 then frame:SetScale(scale) end
	frame:ClearAllPoints()
	frame:SetPoint(point, canvas, "TOPLEFT", x, y)
end

local function Adopt(frame, point, relative, relativePoint, x, y)
	-- (a pin's shape: its center on a point of the map; the game's own layers, anchored by
	-- their corners, and protected frames are never moved)
	if adopting or not (active and mapID and canvas) or relative ~= gameCanvas or point ~= "CENTER"
		or relativePoint ~= "TOPLEFT" then return end
	if type(x) ~= "number" or type(y) ~= "number" or issecret(x) or issecret(y) then return end
	if frame:IsProtected() or IsMapPin(frame) then return end
	-- MapUtils' pins (its quests, quest givers, dungeons, piers, markers: MapUtils:SetCanvasPinScale
	-- marks each one with canvasMapID / rescaleFactor before placing it) stay on the game's
	-- canvas: our map draws the same things itself (Data\ from MapUtils, the quest log's quests),
	-- and with the game's canvas hidden MapUtils draws a pin for every quest, a second badge
	-- beside ours
	if frame.canvasMapID ~= nil or frame.rescaleFactor ~= nil then return end
	local gw, gh = gameCanvas:GetSize()
	if not (gw and gw > 0 and gh and gh > 0) then return end
	local px, py = OnOurMap(x / gw, -y / gh)
	if not px then
		-- (not on our map now: one taken before goes back to the game's hidden canvas, at its own
		-- scale, anchored where its owner just put it; else it stayed where it was last moved)
		local own = foreign[frame]
		if own and frame:GetParent() == canvas then
			adopting = true
			if pcall(frame.SetParent, frame, gameCanvas) then childCount = childCount + 1 end
			pcall(frame.SetScale, frame, own)
			adopting = false
		end
		return
	end
	local own = foreign[frame]
	if not own then
		own = frame:GetScale()
		foreign[frame] = own
		F.Call(DressForeign, frame)
	end
	local ours = canvas:GetEffectiveScale()
	local scale = ours > 0 and own * gameCanvas:GetEffectiveScale() / ours or own
	local w, h = Size()
	adopting = true -- (our own SetPoint below comes back through the hook)
	pcall(Move, frame, point, scale, w * px / scale, -h * py / scale) -- (offsets in its own units)
	adopting = false
end

-- Hooks the frames not seen yet, and moves those already anchored on the game's canvas. The count
-- kept follows the frames we move off and back onto the game's canvas (Move, Adopt) and is taken
-- again after the look: it changes only when frames come or go by their owners' doing (else a
-- frame born as another was moved here would leave it where it was: never seen).
local function FindForeign()
	if gameCanvas:GetNumChildren() == childCount then return end
	for _, child in ipairs({gameCanvas:GetChildren()}) do
		if not hooked[child] and not IsMapPin(child) and not child:IsProtected() then
			hooked[child] = true
			hooksecurefunc(child, "SetPoint", function(frame, ...)
				if active then F.Call(Adopt, frame, ...) end
			end)
			if child:GetNumPoints() == 1 then F.Call(Adopt, child, child:GetPoint(1)) end
		end
	end
	childCount = gameCanvas:GetNumChildren()
end

-- the other addons' frames moved onto our map (frame -> its own scale), for /foui map pinos
function OwnMap:ForeignFrames()
	return foreign
end

-- Other addons draw their markers for the game's map only, and ours never changes the game's (it
-- would bring back the blocked actions in a fight): browsed to another map, a marker the game's map
-- holds is not on ours. Then a line at the bottom says where they are. A marker: a shown frame left
-- on the game's canvas, anchored by its center as Adopt takes them (not MapUtils', drawn by us).
local FOREIGN_EVERY = 0.5
local foreignHint, foreignWait = nil, 0

local function Unseen(frame)
	if frame:GetParent() ~= gameCanvas or not frame:IsShown() or IsMapPin(frame) or frame.canvasMapID ~= nil
		or frame.rescaleFactor ~= nil or frame:GetNumPoints() ~= 1 then return false end
	local point, relative, relativePoint = frame:GetPoint(1)
	return point == "CENTER" and relative == gameCanvas and relativePoint == "TOPLEFT"
end

local function UpdateForeignHint()
	if not foreignHint then return end
	local gameID = map:GetMapID()
	local away = false
	if type(gameID) == "number" and gameID ~= mapID then
		for frame in pairs(hooked) do
			if Unseen(frame) then
				away = true
				break
			end
		end
	end
	if away then
		local info = C_Map.GetMapInfo(gameID)
		foreignHint:SetFormattedText(L.OWN_MAP_FOREIGN_AWAY, info and info.name or "?")
	end
	foreignHint:SetShown(away)
end

local function ReleaseForeign()
	for frame, own in pairs(foreign) do
		if frame:GetParent() == canvas then frame:SetParent(gameCanvas) end
		frame:SetScale(own)
	end
	wipe(foreign)
	childCount = 0
end


local function OnUpdate(_, elapsed)
	local moved = false
	if zoom ~= target then
		zoom = zoom + (target - zoom) * min(1, elapsed * 12)
		if abs(target - zoom) < 0.002 then zoom = target end
		local fit = anchor and Fit()
		if fit then -- the point under the cursor stays there
			local w, h = Size()
			wantX = anchor.x - anchor.dx / (w * fit * zoom)
			wantY = anchor.y - anchor.dy / (h * fit * zoom)
		end
		moved = true
	elseif anchor then
		anchor = nil
	end
	if drag then
		if not IsMouseButtonDown("LeftButton") then
			cross = drag.moved or cross
			drag = nil -- let go somewhere the map did not see
		else
			local x, y = GetCursorPosition()
			local dx, dy = x - drag.x, y - drag.y
			if not drag.moved and (abs(dx) > DRAG_PIXELS or abs(dy) > DRAG_PIXELS) then
				drag.moved = true
				follow.paused = true -- dragged somewhere: it stays there
				anchor = nil
			end
			if drag.moved then
				local scale = canvas:GetEffectiveScale()
				local w, h = Size()
				wantX, wantY = Clamp(drag.cx - dx / scale / w, drag.cy + dy / scale / h, CurrentScale())
				moved = true
			end
		end
	end
	follow.wait = follow.wait - elapsed
	if follow.wait <= 0 then
		follow.wait = FOLLOW_EVERY
		if ns.db.mapFollow and not follow.paused and not drag and not anchor and target > 1.01 then
			local x, y = ns.PlayerPosition(mapID)
			if not x then x, y = PlayerBeyond() end -- (off the zone: past its edge, into the next)
			if x and (abs(x - wantX) > 0.0005 or abs(y - wantY) > 0.0005) then
				wantX, wantY = x, y
				moved = true
				if x < 0 or x > 1 or y < 0 or y > 1 then cross = true end
			end
		end
	end
	if moved then Place() end
	-- let go past the edge, once the zoom settles: the zone there opens (CrossOver)
	if cross and not drag and zoom == target then
		cross = false
		CrossOver()
	end
	-- the areas after the map is placed: drawn for the scale shown in this frame. Drawn with the
	-- scale still changing, once more at the next frame (the client may lay out the new scale
	-- only by then): the last one is right.
	if areasDirty then
		areasDirty = false
		areasSettle = true
		OwnMap.DrawAreas()
	elseif areasSettle then
		areasSettle = false
		OwnMap.DrawAreas()
	end
	hoverWait = hoverWait - elapsed
	if hoverWait <= 0 then
		hoverWait = HOVER_EVERY
		UpdateHover()
		OwnMap:UpdateUnits() -- (the character and the group move by themselves)
		FindForeign()
	end
	foreignWait = foreignWait - elapsed
	if foreignWait <= 0 then
		foreignWait = FOREIGN_EVERY
		UpdateForeignHint()
	end
end


--[[ The game's things on our map (pin providers, only while it is on) ]]--

-- Our pins again; with the map closed they are only marked to be rebuilt when it opens.
local function Refresh()
	if not active then return end
	if map:IsShown() then
		ns:Defer("ownMapPins", function() ns.Pins:Refresh() end, 0.3)
	else
		ns.Pins:Refresh()
	end
end

-- Quests of the log where the game shows them: a dark "..." badge in progress, dark "?" ready
-- to turn in. Selected as on the game's map and in its quest log: a light badge for the
-- super-tracked quest (its area stronger, marked and scrolled to in the list: QuestLog.lua).
-- Quests closer than a pin share one (stacked, only the top one could be reached).
local Quests = {worldOnly = true, hint = L.GAME_QUEST_HINT}

function Quests:IsEnabled()
	return active
end

-- The quests the game shows on map id: how many, into shownIDs / shownX / shownY (positions on id).
-- Read for the map shown (QuestAreas.QuestsOn: the game's data is held for one map at a time, the
-- game's own map's while it is open; another map is read by a snapshot of the data pointed there).
-- When the map shown has none and the held one lies inside it (a zone on its continent: this client
-- may keep a continent's quests empty), the held map's quests are put in place through the maps'
-- rectangles (ns.ChildRect, as our pins and the player's arrow), as before. A position off the map
-- shown is left out. Entries the game leaves off its own map are left out too (isMapIndicatorQuest:
-- QuestDataProviderMixin:ShouldShowQuest).
local shownIDs, shownX, shownY = {}, {}, {}
local function QuestsShown(id)
	local scaleX, scaleY, offsetX, offsetY = 1, 1, 0, 0
	local list = ns.QuestAreas.QuestsOn(id)
	if not list or #list == 0 then
		local held = ns.QuestAreas.HeldMap()
		local rect = held and held ~= id and ns.ChildRect(held, id)
		if not rect then return 0 end
		-- x on id = left + x on held * width
		scaleX, scaleY, offsetX, offsetY = rect[2] - rect[1], rect[4] - rect[3], rect[1], rect[3]
		list = ns.QuestAreas.QuestsOn(held)
		if not list then return 0 end
	end
	local count = 0
	for _, quest in ipairs(list) do
		local questID, x, y, indicator = quest.questID, quest.x, quest.y, quest.isMapIndicatorQuest
		if type(questID) == "number" and type(x) == "number" and type(y) == "number"
			and not issecret(questID) and not issecret(x) and not issecret(y)
			and not (indicator ~= nil and not issecret(indicator) and indicator) then
			x, y = offsetX + x * scaleX, offsetY + y * scaleY
			if x >= 0 and x <= 1 and y >= 0 and y <= 1 then
				count = count + 1
				shownIDs[count], shownX[count], shownY[count] = questID, x, y
			end
		end
	end
	return count
end

function Quests:Collect(id, _, add)
	for i = 1, QuestsShown(id) do
		local questID = shownIDs[i]
		local complete = C_QuestLog.IsComplete(questID)
		local icon = complete and "quest_poi_complete" or "quest_poi_progress"
		local iconSelected = complete and "quest_poi_complete_selected" or "quest_poi_progress_selected"
		add({x = shownX[i], y = shownY[i], questID = questID, complete = complete, level = 4, cluster = true,
			icon = ns.PIN_MEDIA .. icon, iconSelected = ns.PIN_MEDIA .. iconSelected})
	end
end

-- Selected, or pointed at in the quest log (under the mouse there, or its details open).
-- (context: Pins' table for one pass over every entry of every pin, the selected and the pointed
-- quest read once for all of them)
function Quests:IsTracked(entry, context)
	local questID = entry.questID
	if not context then
		return ns.SuperTrackedQuest() == questID or (ns.QuestLog and ns.QuestLog:PointedQuest() == questID)
	end
	if not context.quests then
		context.quests = true
		context.selected = ns.SuperTrackedQuest()
		context.pointed = ns.QuestLog and ns.QuestLog:PointedQuest()
	end
	return questID ~= nil and (questID == context.selected or questID == context.pointed)
end

-- Each quest of the pin: "[31] Title" in the color of its difficulty (as in the quest log),
-- the selected one marked (a click on a shared pin steps to the next).
local SELECTED_MARK = "|TInterface\\Buttons\\UI-CheckBox-Check:14:14|t"

function Quests:Tooltip(_, list)
	local selected = #list > 1 and ns.SuperTrackedQuest()
	for i, entry in ipairs(list) do
		if i > 1 then GameTooltip:AddLine(" ") end
		local title = C_QuestLog.GetTitleForQuestID(entry.questID)
		title = type(title) == "string" and not issecret(title) and title or ("#" .. entry.questID)
		title = ns.QuestTitleText(title, ns.LogQuestLevel(entry.questID))
		if entry.questID == selected then title = SELECTED_MARK .. title end
		GameTooltip:AddLine(title, TITLE_R, TITLE_G, TITLE_B)
		if entry.complete then
			GameTooltip:AddLine(L.QUEST_READY, 0.2, 1, 0.2)
		end
		local objectives = C_QuestLog.GetQuestObjectives(entry.questID)
		for _, objective in ipairs(objectives or {}) do
			local text = objective.text
			if type(text) == "string" and text ~= "" and not issecret(text) then
				if objective.finished then
					GameTooltip:AddLine("- " .. text, 0.5, 0.5, 0.5)
				else
					GameTooltip:AddLine("- " .. text, 1, 1, 1)
				end
			end
		end
	end
end

-- Shift+click: tracked in the objectives or not, as Shift+click does in the quest log.
local function ToggleWatch(questID)
	if not (C_QuestLog.GetQuestWatchType and C_QuestLog.AddQuestWatch) then return end
	if C_QuestLog.GetQuestWatchType(questID) ~= nil then
		C_QuestLog.RemoveQuestWatch(questID)
		PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_OFF)
	elseif C_QuestLog.AddQuestWatch(questID) == false then
		if OBJECTIVES_WATCH_TOO_MANY then
			UIErrorsFrame:AddMessage(OBJECTIVES_WATCH_TOO_MANY, 1, 0.1, 0.1, 1)
		end
	else
		PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
	end
end

-- Click: selects the quest (as the game's pin does), or none when it was the selected one; on
-- a pin shared by several, the next of them at each click, then none.
-- (no Shift+click to the quest's details: the game's function changes the game's map)
function Quests:OnClick(pin, button, entry)
	if button ~= "LeftButton" then return end
	local list = pin.list or {entry}
	local selected = ns.SuperTrackedQuest()
	local at -- the selected quest's place in the pin's list
	for i, item in ipairs(list) do
		if item.questID == selected then
			at = i
			break
		end
	end
	if IsShiftKeyDown() then
		ToggleWatch(list[at or 1].questID)
		return true
	end
	if not (C_SuperTrack and C_SuperTrack.SetSuperTrackedQuestID) then return true end
	local nextQuest = list[(at or 0) + 1]
	PlaySound(nextQuest and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_OFF)
	C_SuperTrack.SetSuperTrackedQuestID(nextQuest and nextQuest.questID or 0)
	return true
end

-- The quest pointed at in the quest log changed: its pins get the ring.
ns:On("QuestPointedChanged", function()
	if active and map and map:IsShown() then ns.Pins:UpdateWaypoint() end
end)

ns.Pins:Register(Quests)

-- The same quests on the minimap. Our own (OwnMinimap.lua) covers the game's minimap and its
-- "?" where a complete quest is turned in (Quests.lua leaves those to the game): the complete
-- ones there (the game's minimap marks a quest in progress by its area, drawn by ours). And on
-- both, the game's or ours, the selected quest (super-tracked) with its light badge: the game's
-- minimap marks it with its own gold mark (an engine icon, no addon can repaint it), which our
-- badge, on the pins' layer over the game's minimap, covers. A click selects the quest as on
-- the map.
local MiniQuests = {miniOnly = true, hint = L.GAME_QUEST_HINT, miniHint = L.MINI_QUEST_HINT,
	Tooltip = Quests.Tooltip, OnClick = Quests.OnClick, IsTracked = Quests.IsTracked}

function MiniQuests:IsEnabled()
	return true
end

function MiniQuests:Collect(id, _, add)
	local list = ns.QuestAreas.QuestsOn(id)
	if not list then return end
	local covering = ns.OwnMinimap and ns.OwnMinimap:IsCovering()
	local selected = ns.SuperTrackedQuest()
	for _, quest in ipairs(list) do
		local questID, x, y = quest.questID, quest.x, quest.y
		if type(questID) == "number" and type(x) == "number" and type(y) == "number"
			and not issecret(questID) and not issecret(x) and not issecret(y) then
			local complete = C_QuestLog.IsComplete(questID)
			if (covering and complete) or questID == selected then
				local icon = complete and "quest_poi_complete" or "quest_poi_progress"
				-- (the selected one a little larger: it covers the game's mark, ~19 px)
				add({x = x, y = y, questID = questID, complete = complete, level = 4,
					miniScale = questID == selected and 1 or 0.9,
					icon = ns.PIN_MEDIA .. icon, iconSelected = ns.PIN_MEDIA .. icon .. "_selected"})
			end
		end
	end
end

ns.Pins:Register(MiniQuests)

-- Another quest selected, or the selected one's spot moved (its next objective): the minimap's
-- pins collected again (only then: the quest log updates at every kill).
local selectedKey
local function SelectedSpot()
	local questID = ns.SuperTrackedQuest()
	local zone = ns.Minimap and ns.Minimap.ZoneMap and ns.Minimap.ZoneMap()
	if not (questID and zone) then return tostring(questID) end
	local list = ns.QuestAreas.QuestsOn(zone.mapID)
	if list then
		for _, quest in ipairs(list) do
			if quest.questID == questID and not issecret(quest.x) and not issecret(quest.y) then
				return questID .. ":" .. tostring(quest.x) .. ":" .. tostring(quest.y)
			end
		end
	end
	return tostring(questID)
end

local function SelectedMoved()
	local key = SelectedSpot()
	if key == selectedKey then return end
	selectedKey = key
	if ns.Minimap and ns.Minimap.RefreshPins then ns.Minimap:RefreshPins() end
end

ns:RegisterEvent("SUPER_TRACKING_CHANGED", SelectedMoved) -- (and after the quest log's bursts: QuestLogSettled)

-- Points of interest (capitals and the like); the towns' and cities' art becomes our house.
local POIs = {worldOnly = true}

function POIs:IsEnabled()
	return active
end

local function PoiIcon(info)
	if ns.IsTownPOI(info) then return ns.PIN_MEDIA .. "capital" end
	local atlas = info.atlasName
	if type(atlas) == "string" and not issecret(atlas) and atlas ~= "" and ns.HasAtlas(atlas) then
		return atlas
	end
	local index = info.textureIndex
	if type(index) == "number" and not issecret(index) then
		if C_Minimap and C_Minimap.GetPOITextureCoords then
			local x1, x2, y1, y2 = C_Minimap.GetPOITextureCoords(index)
			if x1 then return POI_ICONS, {x1, x2, y1, y2} end
		end
	end
end

function POIs:Collect(id, _, add)
	if not (C_AreaPoiInfo and C_AreaPoiInfo.GetAreaPOIForMap) then return end
	local ok, ids = pcall(C_AreaPoiInfo.GetAreaPOIForMap, id)
	if not ok or type(ids) ~= "table" then return end
	for _, poiID in ipairs(ids) do
		local info = C_AreaPoiInfo.GetAreaPOIInfo(id, poiID)
		local position = info and info.position
		if position then
			local x, y = position:GetXY()
			local icon, coords = PoiIcon(info)
			if icon and type(x) == "number" and type(y) == "number" and not issecret(x) and not issecret(y) then
				add({x = x, y = y, icon = icon, coords = coords, level = 1,
					name = info.name, description = info.description})
			end
		end
	end
end

function POIs:Tooltip(_, list)
	for i, entry in ipairs(list) do
		if i > 1 then GameTooltip:AddLine(" ") end
		if type(entry.name) == "string" and not issecret(entry.name) then
			GameTooltip:AddLine(entry.name, 1, 1, 1)
		end
		if type(entry.description) == "string" and entry.description ~= "" and not issecret(entry.description) then
			GameTooltip:AddLine(entry.description, TITLE_R, TITLE_G, TITLE_B, true)
		end
	end
end

ns.Pins:Register(POIs)

-- The game's waypoint (its own pin is on the hidden canvas): on its map and the maps above.
local Waypoint = {worldOnly = true, hint = L.WAYPOINT_HINT}

function Waypoint:IsEnabled()
	return active
end

function Waypoint:Collect(id, _, add)
	local wmap, wx, wy = ns:GetWaypoint()
	if not wmap then return end
	local x, y
	if wmap == id then
		x, y = wx, wy
	else
		local rect = ns.ChildRect(wmap, id)
		if not rect then return end
		x, y = rect[1] + wx * (rect[2] - rect[1]), rect[3] + wy * (rect[4] - rect[3])
	end
	add({x = x, y = y, wmap = wmap, wx = wx, wy = wy, level = 6,
		icon = ns.PickIcon(ns.MEDIA .. "Tracking\\focus", "Waypoint-MapPin-Tracked")})
end

function Waypoint:Tooltip(_, list)
	local entry = list[1]
	GameTooltip:AddLine(L.WAYPOINT, 1, 1, 1)
	GameTooltip:AddLine(("%s %.1f, %.1f"):format(ns.MapName(entry.wmap) or "", entry.wx * 100, entry.wy * 100), TITLE_R, TITLE_G, TITLE_B)
end

ns.Pins:Register(Waypoint)


--[[ Frames ]]--

local function Create()
	if view then return end
	view = CreateFrame("Frame", nil, scroll)
	view:SetAllPoints(scroll)
	view:SetFrameLevel(scroll:GetFrameLevel() + 2) -- over the game's canvas, under our bars and buttons
	view:SetClipsChildren(true)
	view:EnableMouse(true)
	view:EnableMouseWheel(true)
	local background = view:CreateTexture(nil, "BACKGROUND", nil, -8)
	background:SetAllPoints()
	background:SetColorTexture(0, 0, 0, 1)

	canvas = CreateFrame("Frame", nil, view)
	canvas:SetSize(1002, 668)
	canvas:SetFrameLevel(view:GetFrameLevel() + 1)

	-- the art, cut at the map's edges (its tiles reach past them); the pins are not cut. Past a
	-- zone's edge, the continent's art on the canvas itself, under it (LoadBeyond)
	art = CreateFrame("Frame", nil, canvas)
	art:SetAllPoints()
	art:SetFrameLevel(canvas:GetFrameLevel() + 2)
	art:SetClipsChildren(true)
	-- the stitched world (MapStitch.lua): its tiles just under the art, its fog over the art and
	-- the minimap's pictures
	ns.MapStitch:Attach(canvas, 1, 4)
	-- the minimap's squares, over the art (MapDetail.lua), past a zone's edge too; the zone's
	-- highlight over them
	detail = CreateFrame("Frame", nil, canvas)
	detail:SetAllPoints()
	detail:SetFrameLevel(canvas:GetFrameLevel() + 3)
	detail:SetClipsChildren(true)
	ns.MapDetail:Attach(detail)
	highlight = detail:CreateTexture(nil, "OVERLAY")
	highlight:SetBlendMode("ADD")
	highlight:Hide()

	-- quest areas, over the art and under the pins (+6)
	areas = ns.QuestAreas:Create(canvas)
	if areas then
		areas:SetAllPoints()
		areas:SetFrameLevel(canvas:GetFrameLevel() + 5)
	end

	-- the character and the group, over the pins
	marks = CreateFrame("Frame", nil, canvas)
	marks:SetAllPoints()
	marks:SetFrameLevel(canvas:GetFrameLevel() + 40)
	arrow = CreateFrame("Frame", nil, marks)
	arrow:SetSize(ARROW_SIZE, ARROW_SIZE)
	arrow:SetFrameLevel(marks:GetFrameLevel() + 5)
	arrow.Icon = arrow:CreateTexture(nil, "OVERLAY")
	arrow.Icon:SetAllPoints()
	arrow:Hide()

	-- the zone under the cursor, at the top (the game's area label is on its hidden canvas)
	local top = CreateFrame("Frame", nil, view)
	top:SetAllPoints()
	top:SetFrameLevel(view:GetFrameLevel() + 60)
	label = top:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
	label:SetPoint("TOP", 0, -14)
	label:SetShadowOffset(1, -1)
	-- other addons' markers left on the game's map (UpdateForeignHint)
	-- (over the coordinates' box at the bottom middle, Coords.lua: 22 px from 6 up)
	foreignHint = top:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	foreignHint:SetPoint("BOTTOM", 0, 36)
	foreignHint:SetTextColor(0.85, 0.82, 0.7)
	foreignHint:SetShadowOffset(1, -1)
	foreignHint:Hide()

	view:SetScript("OnMouseDown", OnMouseDown)
	view:SetScript("OnMouseUp", OnMouseUp)
	view:SetScript("OnMouseWheel", function(_, delta) OwnMap:Zoom(delta > 0 and 1 or -1, true) end)
	view:SetScript("OnUpdate", OnUpdate)
	view:SetScript("OnSizeChanged", function() if active then Place() end end)
	view:Hide()
end

-- Builds the shown map (a new map starts whole): the one asked for, or the game's (it changed
-- its map: opening, its navigation bar). Our map moves by itself: see Core.lua, ShownMapID.
-- carry: the view kept as it was on screen (CarryAt: crossed into this zone from the one beside
-- it), instead of the map whole.
function LoadMap(force, wanted, carry)
	if not active then return end
	local id = wanted or map:GetMapID()
	local changed = id ~= mapID
	if changed or force then
		if id ~= mapID then
			zoom, target, wantX, wantY = 1, 1, 0.5, 0.5
			drag, anchor, cross = nil, nil, false
			if not carry then follow.paused = false end -- another map: not taken over yet
		end
		mapID = id
		laidScale = nil -- another canvas: the pins are laid out again
		exploredDirty = false
		-- (the layers' levels from the canvas' again: the game may have moved the map's since)
		local level = canvas:GetFrameLevel()
		art:SetFrameLevel(level + 2)
		detail:SetFrameLevel(level + 3)
		if areas then areas:SetFrameLevel(level + 5) end
		LoadArt()
		LoadBeyond() -- (after LoadArt: the canvas has the map's size)
		stitched = ns.MapStitch:Load(mapID, beyond)
		art:SetShown(not stitched) -- (one painting: the zone's own art, brighter and sharper, stood out, 22/11)
		deep = Depth(mapID)
		detail:SetClipsChildren(not beyond)
		if carry and changed and beyond and beyond.continent == carry.continent then
			local fit = Fit()
			if fit then
				-- the same continent's width on screen, the same spot in the view's middle (the
				-- zoom glides back within this map's limits from there)
				local rect = beyond.rect
				zoom = carry.width * (rect[2] - rect[1]) / canvas:GetWidth() / fit
				target = max(1, min(MaxZoom(), zoom))
				wantX = (carry.x - rect[1]) / (rect[2] - rect[1])
				wantY = (carry.y - rect[3]) / (rect[4] - rect[3])
			end
		end
		LoadExplored()
		F.Call(ns.MapDetail.Load, ns.MapDetail, mapID) -- (after LoadArt: the canvas has the map's size)
		OwnMap.DrawAreas()
		lastHighlight = nil
		highlight:Hide()
		label:SetText("")
	end
	Place()
	if changed or force then
		ns:Fire("ShownMapChanged", mapID)
	end
end

function OwnMap:ShowMap(id)
	LoadMap(false, id)
end

-- The shown map built again where it is (an option of what it draws past the edge changed).
function OwnMap:Reload()
	if active then LoadMap(true) end
end

--[[ Our breadcrumb ]]--

-- The game's breadcrumb (map.NavBar, dressed by Blizzard/WorldMap.lua) follows the game's map,
-- and ours moves by itself (Core.lua, ShownMapID): opened into a zone from ours, the game's
-- still said "World" and gave no way back. While ours is on, a breadcrumb of ours lies over the
-- game's (faded, its clicks caught by ours): the shown map and the maps above it, each a theme
-- button that opens it on our map; the shown one disabled, as the game's last crumb.
local COSMIC = Enum.UIMapType and Enum.UIMapType.Cosmic or 0
local CRUMB_H, CRUMB_GAP, CRUMB_MAX = 22, 16, 6
local crumbBar
local crumbs, chevrons = {}, {}

local function Crumb(index)
	local button = crumbs[index]
	if button then return button end
	button = F.UI.Button(crumbBar, {height = CRUMB_H, onClick = function(self)
		if self.crumbMap then OwnMap:ShowMap(self.crumbMap) end
	end})
	crumbs[index] = button
	if index > 1 then
		local chevron = crumbBar:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		chevron:SetText(">")
		chevron:SetTextColor(F.Theme.RGBA("textMuted"))
		chevrons[index] = chevron
	end
	return button
end

local function UpdateCrumbs()
	local nav = map and map.NavBar
	if not nav then return end
	if not active then
		if crumbBar then crumbBar:Hide() end
		nav:SetAlpha(1)
		return
	end
	if not crumbBar then
		-- (on the window, not on the faded bar: a child would fade with it)
		crumbBar = CreateFrame("Frame", nil, map)
		crumbBar:SetAllPoints(nav)
		crumbBar:EnableMouse(true) -- (the game's crumbs, faded under it, take no click)
	end
	crumbBar:SetFrameStrata(nav:GetFrameStrata())
	crumbBar:SetFrameLevel(nav:GetFrameLevel() + 60)
	nav:SetAlpha(0)
	-- the shown map and the maps above it (the cosmic one is not shown, as by the game's)
	local chain, id = {}, mapID
	while type(id) == "number" and id > 0 and #chain < CRUMB_MAX do
		local info = C_Map.GetMapInfo(id)
		if not info or info.mapType == COSMIC then break end
		table.insert(chain, 1, {id = id, name = info.name})
		id = info.parentMapID
	end
	local x = 0
	for index, item in ipairs(chain) do
		local button = Crumb(index)
		button.crumbMap = item.id
		button:SetText(item.name or "")
		button:ClearAllPoints()
		if index > 1 then
			chevrons[index]:ClearAllPoints()
			chevrons[index]:SetPoint("CENTER", crumbBar, "LEFT", x + CRUMB_GAP / 2, 0)
			chevrons[index]:Show()
			x = x + CRUMB_GAP
		end
		button:SetPoint("LEFT", crumbBar, "LEFT", x, 0)
		x = x + button:GetWidth()
		button:SetEnabled(index < #chain)
		F.UI.Refresh(button)
		button:Show()
	end
	for index = #chain + 1, #crumbs do
		crumbs[index]:Hide()
		if chevrons[index] then chevrons[index]:Hide() end
	end
	crumbBar:Show()
end

ns:On("ShownMapChanged", function() F.Call(UpdateCrumbs) end)


-- The game's canvas is hidden and shown again only while the map is closed: with the map
-- open, hiding or showing it runs the scripts of every pin on it from our code, which marks
-- them as ours (in combat the game then blocks them). Switched with the map open, ours takes
-- over when the map opens again.
local pending

local function Switch(on)
	if on == active then
		pending = nil
		return
	end
	if map:IsVisible() then
		pending = on
		ns:Print(L.OWN_MAP_REOPEN)
		return
	end
	pending = nil
	active = on
	if on then
		Create()
		mapID = nil
		gameCanvas:Hide()
		view:Show()
		ns.Pins:SetHost(canvas, canvas:GetFrameLevel() + 6)
		LoadMap(true)
	else
		if view then view:Hide() end
		drag = nil
		ns.MapDetail:Clear()
		ns.MapStitch:Clear()
		F.Call(ReleaseForeign)
		gameCanvas:Show()
		ns.Pins:SetHost(gameCanvas)
		ns.GamePins:Apply() -- the game's pins in our look again (left alone while ours was on)
		ns:Fire("ShownMapChanged", map:GetMapID())
	end
	laidScale = nil
	ns.MapZoom:RefreshButtons()
end

function OwnMap:Apply()
	if not map then return end
	Switch(ns.db.ownMap and true or false)
end

function OwnMap:Toggle()
	ns.db.ownMap = not ns.db.ownMap
	self:Apply()
	if pending == nil then -- (else it told it waits for the map to open again)
		ns:Print(ns.db.ownMap and L.OWN_MAP_ON or L.OWN_MAP_OFF)
	end
end

local function Setup()
	map = WorldMapFrame
	scroll = map and map.ScrollContainer
	gameCanvas = map and map.GetCanvas and map:GetCanvas()
	if not (scroll and gameCanvas) then return end
	-- (following you on a zoom into the next zone: the view kept as it is, FollowCarry)
	hooksecurefunc(map, "OnMapChanged", function() LoadMap(false, nil, FollowCarry(map:GetMapID())) end)
	-- every map the game is set to, the same one too: opening (back to the map you are in),
	-- its navigation bar, the quest log. (OnMapChanged fires only for another map: ours, which
	-- moves by itself, would stay where it was browsed.)
	hooksecurefunc(map, "SetMapID", function(_, id)
		if type(id) == "number" then LoadMap(false, id, FollowCarry(id)) end
	end)
	map:HookScript("OnShow", function()
		if not active then return end
		follow.paused = false
		if exploredDirty then -- explored while the map was closed
			exploredDirty = false
			LoadExplored()
		end
		areasDirty = true -- the quests may have changed meanwhile
	end)
	-- closed: a switch asked for with the map open now (see Switch); the game's canvas kept
	-- hidden under ours (only now: no script runs on a closed map)
	map:HookScript("OnHide", function()
		if pending ~= nil then
			Switch(pending)
		elseif active and gameCanvas:IsShown() then
			gameCanvas:Hide()
		end
	end)
	OwnMap:Apply()
end

-- The quest log changes often, in bursts (each kill of an objective, each loot, several times a
-- second in a fight): looked at once, QUESTS_SETTLE after the first of a burst (the later ones do
-- not put it off: a fight's steady stream would put it off for good). Then:
--   * the minimap's pins collected again when the selected quest's spot moved (SelectedMoved);
--   * our map's pins rebuilt only when the quests the game shows on it, or which of them are
--     complete, change. Closed, nothing is looked at: the pins are only marked to be collected again
--     when it opens (Pins' own OnShow), and the key is taken again then.
local QUESTS_SETTLE = 0.2
local questKey, questsQueued

local function QuestLogSettled()
	questsQueued = false
	SelectedMoved()
	if not (active and mapID) then return end
	if not map:IsShown() then
		questKey = nil
		ns.Pins:Refresh() -- (closed: only marks the pins to be collected when it opens)
		return
	end
	-- (the quests our badges show, read as Quests:Collect reads them)
	local parts = {}
	for i = 1, QuestsShown(mapID) do
		local questID = shownIDs[i]
		parts[i] = questID .. (C_QuestLog.IsComplete(questID) and "c" or "")
	end
	local key = table.concat(parts, ",")
	if key ~= questKey then
		questKey = key
		Refresh()
	end
end

ns:RegisterEvent("QUEST_LOG_UPDATE", function()
	if questsQueued then return end
	questsQueued = true
	ns:Defer("ownMapQuests", QuestLogSettled, QUESTS_SETTLE)
end)
ns:RegisterEvent("AREA_POIS_UPDATED", Refresh)
ns:RegisterEvent("SUPER_TRACKING_CHANGED", function()
	if active and map:IsShown() then ns.Pins:UpdateWaypoint() end
end)
ns:RegisterEvent("MAP_EXPLORATION_UPDATED", function()
	if not active then return end
	ns.MapStitch:Explored() -- (the fog read again)
	if map:IsShown() then
		LoadExplored() -- (only the explored areas change, not the map's art)
	else
		exploredDirty = true
	end
end)
ns:On("WaypointChanged", Refresh)
ns:On("QuestAreasChanged", function()
	if active and map:IsShown() then
		OwnMap.DrawAreas()
		-- (the quest data may have come since the map was shown: the badges looked at again)
		if not questsQueued then
			questsQueued = true
			ns:Defer("ownMapQuests", QuestLogSettled, QUESTS_SETTLE)
		end
	end
end)

ns:On("Login", function()
	if WorldMapFrame then
		Setup()
	elseif EventUtil and EventUtil.ContinueOnAddOnLoaded then
		EventUtil.ContinueOnAddOnLoaded("Blizzard_WorldMap", Setup)
	end
end)
