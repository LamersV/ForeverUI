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
	  * left-click a zone to open it, right-click goes back to the map above, Ctrl+click
	    sets the waypoint there
	  * our pins (Pins.lua move onto this canvas) and, in our look, what the game's canvas
	    showed: quests of the log, points of interest (capitals...), the waypoint, the
	    character and the group
	  * the areas of the quests in progress (QuestAreas.lua), with their tooltip; on a neighbour of
	    the game's map too, laid where that map lies (see DrawAreas)
	  * the zone or explored area under the cursor named at the top with its level, on a
	    see-through card (ShowLabel); with Spoken Places an area with a story is named in the
	    accent, and a click opens its story in Spoken's panel (SpokenPlaces.lua)
	  * other addons' frames anchored on the game's canvas (the Dungeon Journal's markers),
	    moved onto ours (see FindForeign)
	  * with the map without fog (mapReveal), the parts not explored yet, dimmed
	  * with the level colors (mapLevels), each area painted in the color of quest difficulty its
	    level has for you (see TintPiece)
	Not drawn here: the game's own dungeon entrance and vignette pins.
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

local ZONE_TYPE = ns.MAP_ZONE
local CARD = ns.CARD -- the see-through cards: the name under the cursor, other addons' markers line (Core.lua)

local ceil, floor, min, max, abs = math.ceil, math.floor, math.min, math.max, math.abs
local issecret = ns.issecret

local map, scroll, gameCanvas
local view, canvas, art, marks, labelBox, label, levelLine, highlight, storyHint
local tiles, overlays, hoverOverlays = {}, {}, {}
local storyPieces, storyTile = {}, {} -- the explored pieces (the game's info) and the tile size, for the story light
local storyGlow, storyLit = {}, nil -- the light's textures, the piece lit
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
local hoverTick -- the hover's tick (ns.MapTick: on the same frames as the coordinates' and the levels' lines)
local hover = {} -- what the hover last looked at (UpdateHover); map = nil: look again
local hoverGroup
local opening = true -- the map closed: its next LoadMap while shown is its opening (OpenZoom; OnHide arms it)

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
	return max(1, ns.db.mapMaxZoom or 4)
end

-- A middle of the view kept where the map fills the view at a scale.
local function Clamp(x, y, scale)
	local vw, vh = view:GetSize()
	local w, h = Size()
	local halfX = min(0.5, vw / (w * scale) / 2)
	local halfY = min(0.5, vh / (h * scale) / 2)
	return max(halfX, min(1 - halfX, x)), max(halfY, min(1 - halfY, y))
end

-- fresh: a new map, whose pins are collected and laid out right after (LoadMap: ShownMapChanged ->
-- Pins:Refresh), not laid out here first with the map before's entries.
local function Place(fresh)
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
	-- the minimap's detail up close (MapDetail.lua): the squares in view, at the strength of this zoom
	F.Call(ns.MapDetail.Update, ns.MapDetail, x, y, min(0.5, vw / (w * scale) / 2), min(0.5, vh / (h * scale) / 2), w, h, scale, zoom, MaxZoom())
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
			if not fresh then ns.Pins:Layout() end
		end
		OwnMap:UpdateUnits()
	else
		-- (moved at the same scale: only the pins of places coming into view, Pins:Pan)
		ns.Pins:Pan()
	end
	-- the areas are drawn for a size on screen (the frame's scale does not scale what it drew):
	-- again for each new scale, in the same frame (OnUpdate, after this), so they keep with the
	-- map while the zoom glides
	if areas and scale ~= areasScale then
		areasDirty = true
	end
end

-- What is in view (0-1 on the map: left, top, right, bottom), for the pins (Pins:SetView: only the
-- places in view get one).
local function ViewRect()
	local fit = Fit()
	if not fit then return end
	local scale = fit * zoom
	local x, y = Clamp(wantX, wantY, scale)
	local vw, vh = view:GetSize()
	local w, h = Size()
	local halfX, halfY = vw / (w * scale) / 2, vh / (h * scale) / 2
	return x - halfX, y - halfY, x + halfX, y + halfY
end

-- The view placed again where it is (an option of what it draws changed).
function OwnMap:Replace()
	if active then Place() end
end

-- The quest areas come from the data the game holds for one map: its own map's while the world
-- map is open (QuestAreas.lua), and ours moves by itself (Core.lua: our code never changes the
-- game's map). Shown on another zone of the same continent, the frame is laid where the game's map
-- lies on ours and draws for that map: the areas near the zone the map was opened in show on its
-- neighbours too, in place (Un'Goro opened from Thousand Needles, 30/11). areasOn: the map drawn for
-- and its rectangle on ours (0-1).
local areasOn = {left = 0, right = 1, top = 0, bottom = 1}
local zoneLike = {} -- uiMapID -> a zone or below (not a continent, not the world)
local function ZoneLike(id)
	local known = zoneLike[id]
	if known == nil then
		local info = C_Map.GetMapInfo(id)
		known = info and info.mapType and info.mapType >= ZONE_TYPE or false
		zoneLike[id] = known
	end
	return known
end

local function AreasFor()
	local held = ns.QuestAreas.HeldMap()
	if held and held ~= mapID and ZoneLike(held) and ZoneLike(mapID) then
		local h, m = ns.MapRect(held), ns.MapRect(mapID)
		if h and m and h[5] == m[5] then
			-- (a map's x runs along the world's y: Core.lua, MapRect)
			return held, (h[2] - m[2]) / m[4], (h[2] + h[4] - m[2]) / m[4], (h[1] - m[1]) / m[3], (h[1] + h[3] - m[1]) / m[3]
		end
	end
	return mapID, 0, 1, 0, 1
end

function OwnMap.DrawAreas()
	if not (active and areas and mapID) then return end
	local drawFor, left, right, top, bottom = AreasFor()
	areasOn.map, areasOn.left, areasOn.right, areasOn.top, areasOn.bottom = drawFor, left, right, top, bottom
	local w, h = Size()
	areas:ClearAllPoints()
	areas:SetPoint("TOPLEFT", canvas, "TOPLEFT", left * w, -top * h)
	areas:SetSize((right - left) * w, (bottom - top) * h)
	areasScale = canvas:GetScale()
	areas:GetRect() -- (its place for the new scale worked out now, not at the frame's end)
	ns.QuestAreas:Draw(areas, drawFor)
	hover.map = nil -- (the quest under the cursor looked at again, the cursor still or not)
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

-- One side of a piece's texture at row or column i of n, as the game's exploration layer lays
-- them out: tile pixels each, the last cut to the piece (its file then the next power of two
-- from 16). Returns its pixels on the map and in the file.
local function TileSize(size, tile, i, n)
	if i < n then return tile, tile end
	local pixels = size % tile
	if pixels == 0 then pixels = tile end
	local file = 16
	while file < pixels do file = file * 2 end
	return pixels, file
end

-- One explore piece's textures laid over the tiles from a pool (new ones on the art, ARTWORK
-- sublevel), files in row order. Returns the next count: the caller styles and shows them.
local function LayPiece(pool, sublevel, count, tileW, tileH, width, height, offsetX, offsetY, files)
	local wide, tall = ceil(width / tileW), ceil(height / tileH)
	for j = 1, tall do
		local pixelH, fileH = TileSize(height, tileH, j, tall)
		for k = 1, wide do
			local pixelW, fileW = TileSize(width, tileW, k, wide)
			count = count + 1
			local texture = pool[count]
			if not texture then
				texture = art:CreateTexture(nil, "ARTWORK", nil, sublevel)
				pool[count] = texture
			end
			texture:SetSize(pixelW, pixelH)
			texture:SetTexture(files[(j - 1) * wide + k], nil, nil, "TRILINEAR")
			texture:SetTexCoord(0, pixelW / fileW, 0, pixelH / fileH)
			texture:ClearAllPoints()
			texture:SetPoint("TOPLEFT", art, "TOPLEFT", offsetX + tileW * (k - 1), -(offsetY + tileH * (j - 1)))
		end
	end
	return count
end

-- One explore piece drawn as the game's exploration layer does. dim: the brightness of a piece
-- not explored yet (nil: explored, full colour). Returns the next count.
local function DrawPiece(count, tileW, tileH, width, height, offsetX, offsetY, files, dim, onTop, onHover, group, hit)
	local first = count + 1
	count = LayPiece(overlays, 0, count, tileW, tileH, width, height, offsetX, offsetY, files)
	local sub = onTop and 1 or 0
	for i = first, count do
		local texture = overlays[i]
		texture:SetVertexColor(dim or 1, dim or 1, dim or 1)
		texture:SetDesaturated(dim ~= nil)
		if onHover then
			texture:SetDrawLayer("ARTWORK", sub + 1)
			texture.group, texture.hit = group, hit
			hoverOverlays[#hoverOverlays + 1] = texture
			texture:Hide()
		else
			-- (the pieces not explored yet under the explored ones)
			texture:SetDrawLayer("ARTWORK", dim and -1 or sub)
			texture:Show()
		end
	end
	return count
end

--[[ The level colors ]]--

-- With "mapLevels", each piece drawn (explored, or every one with the map without fog) is
-- painted in the color of quest difficulty its area's level has for the character: green,
-- yellow, orange, red. The areas far below you (gray) are left as they are. The levels are the
-- game's (AreaTable, in Data/MapOverlays.lua); the paint is the piece again, desaturated, in the
-- color at the strength "mapLevelsAlpha", over the pieces and under the minimap's detail
-- (MapDetail.lua: ARTWORK 4-5). Nothing is made while the option is off.
local tints = {}
local parsedLevels = {} -- uiMapID -> {"x:y" -> level}, parsed once

local function PieceLevels(id)
	local levels = parsedLevels[id]
	if levels then return levels end
	levels = {}
	local spec = ns.MapOverlayLevels and ns.MapOverlayLevels[id]
	if spec then
		for key, level in spec:gmatch("(%d+:%d+):(%d+)") do levels[key] = tonumber(level) end
	end
	parsedLevels[id] = levels
	return levels
end

-- A piece painted in its level's color (nothing for no level or a gray one). Returns the next count.
local function TintPiece(count, tileW, tileH, width, height, offsetX, offsetY, files, level, strength)
	local color = level and GetQuestDifficultyColor(level)
	if not color or color == (QuestDifficultyColors and QuestDifficultyColors.trivial) then return count end
	local first = count + 1
	count = LayPiece(tints, 3, count, tileW, tileH, width, height, offsetX, offsetY, files)
	for i = first, count do
		local texture = tints[i]
		texture:SetDesaturated(true)
		texture:SetVertexColor(color.r, color.g, color.b, strength)
		texture:Show()
	end
	return count
end

-- An area's level (AreaTable, Data/MapOverlays.lua), or nil; parsed at the first hover.
local areaLevels
local function AreaLevel(areaID)
	if not areaLevels then
		areaLevels = {}
		for id, level in (ns.AreaLevels or ""):gmatch("(%d+):(%d+)") do areaLevels[tonumber(id)] = tonumber(level) end
	end
	return areaLevels[areaID]
end

-- A level in the color of quest difficulty it has for the character (its area's paint, TintPiece).
local function LevelInColor(level)
	local color = GetQuestDifficultyColor(level)
	return ("|cff%02x%02x%02x%d|r"):format(floor(color.r * 255 + 0.5), floor(color.g * 255 + 0.5),
		floor(color.b * 255 + 0.5), level)
end

-- A map's pieces from the generated data (Data/MapOverlays.lua), parsed once:
-- {width, height, offsetX, offsetY, files}.
local parsedPieces = {}
local function AllPieces(id)
	local pieces = parsedPieces[id]
	if pieces then return pieces end
	pieces = {}
	for _, spec in ipairs(ns.MapOverlays and ns.MapOverlays[id] or {}) do
		local w, h, x, y, list = spec:match("^(%d+):(%d+):(%d+):(%d+):(.+)$")
		if w then
			local files = {}
			for file in list:gmatch("%d+") do files[#files + 1] = tonumber(file) end
			pieces[#pieces + 1] = {tonumber(w), tonumber(h), tonumber(x), tonumber(y), files}
		end
	end
	parsedPieces[id] = pieces
	return pieces
end

-- The explored areas drawn over the tiles (as the game's exploration layer); those the
-- game shows only under the mouse are kept with their hit rectangle. With the map without
-- fog (mapReveal), the pieces not explored yet are drawn too, dimmed: the client gives addons
-- only the explored ones, the rest come from the game's tables (Data/MapOverlays.lua).
local function LoadExplored()
	for _, texture in ipairs(overlays) do
		texture:Hide()
	end
	for _, texture in ipairs(tints) do
		texture:Hide()
	end
	wipe(hoverOverlays)
	hoverGroup = nil
	hover.map = nil -- (the area under the cursor shown again from the new pieces)
	local layers = mapID and C_Map.GetMapArtLayers(mapID)
	local layer = layers and layers[1]
	local list = layer and C_MapExplorationInfo and C_MapExplorationInfo.GetExploredMapTextures(mapID)
	if not list then return end
	local tileW, tileH = layer.tileWidth, layer.tileHeight
	local count = 0
	local explored = {}
	wipe(storyPieces)
	storyLit = nil -- (the light's pieces drawn again at the next hover)
	for _, texture in ipairs(storyGlow) do texture:Hide() end
	storyTile.w, storyTile.h, storyTile.mapW, storyTile.mapH = tileW, tileH, layer.layerWidth, layer.layerHeight
	local levels = ns.db.mapLevels and PieceLevels(mapID)
	local tinted, strength = 0, ns.db.mapLevelsAlpha or 0.35
	for group, info in ipairs(list) do
		local key = info.offsetX .. ":" .. info.offsetY
		explored[key] = true
		storyPieces[#storyPieces + 1] = info
		count = DrawPiece(count, tileW, tileH, info.textureWidth, info.textureHeight, info.offsetX, info.offsetY,
			info.fileDataIDs, nil, info.isDrawOnTopLayer, info.isShownByMouseOver, group, info.hitRect)
		if levels and not info.isShownByMouseOver then
			tinted = TintPiece(tinted, tileW, tileH, info.textureWidth, info.textureHeight, info.offsetX, info.offsetY,
				info.fileDataIDs, levels[key], strength)
		end
	end
	if ns.db.mapReveal then
		local dim = ns.db.mapRevealDim or 0.5
		for _, piece in ipairs(AllPieces(mapID)) do
			local key = piece[3] .. ":" .. piece[4]
			if not explored[key] then
				count = DrawPiece(count, tileW, tileH, piece[1], piece[2], piece[3], piece[4], piece[5], dim)
				if levels then
					tinted = TintPiece(tinted, tileW, tileH, piece[1], piece[2], piece[3], piece[4], piece[5], levels[key], strength)
				end
			end
		end
	end
end

-- The story light: the explored piece of the area under the cursor that has a story of Spoken
-- Places (SpokenPlaces.lua, PieceAt), drawn again over the map, added in our cyan (a click opens
-- its story).
local function LightStory(piece)
	if piece == storyLit then return end
	storyLit = piece
	for _, texture in ipairs(storyGlow) do texture:Hide() end
	if not piece then return end
	local tileW, tileH = storyTile.w, storyTile.h
	if not tileW then return end
	local files = piece.fileDataIDs
	if not files then return end
	local r, g, b = F.Theme.RGBA("accent")
	local count = LayPiece(storyGlow, 7, 0, tileW, tileH, piece.textureWidth, piece.textureHeight,
		piece.offsetX, piece.offsetY, files)
	for i = 1, count do
		local texture = storyGlow[i]
		texture:SetBlendMode("ADD")
		texture:SetDesaturated(true)
		texture:SetVertexColor(r, g, b, 0.45)
		texture:Show()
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

-- How far around the cursor an area with a story still answers, in UI pixels on screen, as
-- shares of the map (SpokenPlaces.lua, AreaAt): the same reach at every zoom.
local STORY_REACH = 24
local function StoryReach()
	local w, h = Size()
	local scale = canvas:GetEffectiveScale() / UIParent:GetEffectiveScale()
	if not (w > 0 and h > 0 and scale > 0) then return nil end
	return STORY_REACH / (w * scale), STORY_REACH / (h * scale)
end

-- The explored area at x, y on the shown map (the game names only explored ones, as its own map's
-- label does: MapUtil.FindBestAreaNameAtMouse): its name and level, or nil. Asked again only when
-- the cursor moves (the hover asks 20 times a second).
local lastArea = {}
local function AreaAt(x, y)
	local kx, ky = floor(x * 1000), floor(y * 1000)
	if lastArea.map == mapID and lastArea.x == kx and lastArea.y == ky then
		return lastArea.name, lastArea.level
	end
	lastArea.map, lastArea.x, lastArea.y, lastArea.name, lastArea.level = mapID, kx, ky, nil, nil
	local explore = C_MapExplorationInfo
	if not (explore and explore.GetExploredAreaIDsAtPosition) then return end
	local ok, ids = pcall(explore.GetExploredAreaIDsAtPosition, mapID, CreateVector2D(x, y))
	if not (ok and type(ids) == "table") then return end
	for _, areaID in ipairs(ids) do
		local name = type(areaID) == "number" and not issecret(areaID) and F.ReadableText(C_Map.GetAreaInfo(areaID))
		if name then
			lastArea.name, lastArea.level = name, AreaLevel(areaID)
			break
		end
	end
	return lastArea.name, lastArea.level
end

-- The name under the cursor at the top of the map, its level under it (colored text, or nil) and,
-- for an area with a story, the hint to click: on a dark see-through card, readable over any art.
local labelName, labelLevel, labelHint
local function ShowLabel(name, level, hint)
	hint = hint and true or false
	if name == labelName and level == labelLevel and hint == labelHint then return end
	labelName, labelLevel, labelHint = name, level, hint
	if not name then
		labelBox:Hide()
		return
	end
	label:SetText(name)
	local width, height = label:GetStringWidth(), label:GetStringHeight()
	levelLine:SetShown(level ~= nil)
	if level then
		levelLine:SetText(L.HOVER_LEVEL:format(level))
		width, height = max(width, levelLine:GetStringWidth()), height + CARD.lineGap + levelLine:GetStringHeight()
	end
	storyHint:ClearAllPoints()
	storyHint:SetPoint("TOP", level and levelLine or label, "BOTTOM", 0, -CARD.lineGap)
	storyHint:SetShown(hint)
	if hint then
		width, height = max(width, storyHint:GetStringWidth()), height + CARD.lineGap + storyHint:GetStringHeight()
	end
	labelBox:SetSize(width + 2 * CARD.padX, height + 2 * CARD.padY)
	labelBox:Show()
end

local function UpdateHover()
	local x, y = ns.MapCursor() -- (ours: read once a frame for the lines at the bottom too)
	if (drag and drag.moved) or not x or x < 0 or x > 1 or y < 0 or y > 1 then
		x, y = nil, nil
	end
	-- the cursor on the same spot of the same map, at the same scale, the tooltip's owner the same:
	-- nothing to look at again (twenty times a second with the map open and still)
	local scale, owner = canvas:GetScale(), GameTooltip:GetOwner()
	if hover.map == mapID and hover.x == x and hover.y == y and hover.scale == scale and hover.owner == owner then
		return
	end
	hover.map, hover.x, hover.y, hover.scale, hover.owner = mapID, x, y, scale, owner
	local name, level, story, storyX, storyY = nil, nil, nil, nil, nil
	if x then
		local info = C_Map.GetMapInfoAtPosition(mapID, x, y)
		if info and info.mapID and info.mapID ~= mapID and info.name then
			-- a zone of the continent (a city of the zone): its range, as the level line has it
			name = info.name
			local low, high = ns.ZoneLevels.Range(info.mapID)
			level = low and ns.LevelText(low, high, true)
		elseif not (drag and drag.moved) then
			-- an area with a story of Spoken Places: named in the accent, lit, a hint to click
			-- (within a reach of the cursor; the light is the piece where it answered); else the
			-- explored area under the cursor, in the game's gold. Its level under it, in its color.
			local area, _, _, ax, ay = ns.SpokenPlaces:AreaAt(mapID, x, y, StoryReach())
			story, storyX, storyY = area, ax, ay
			local areaName, areaLevel = AreaAt(ax or x, ay or y)
			name = story and F.Theme.Paint("accent", story) or areaName
			level = name and areaLevel and LevelInColor(areaLevel)
		end
	end
	ShowLabel(name, level, story ~= nil)
	LightStory(story and ns.SpokenPlaces:PieceAt(mapID, storyPieces, storyTile.mapW, storyTile.mapH, storyX, storyY, story))
	-- the quest whose area is under the cursor, unless a pin has the tooltip (the areas' frame may lie
	-- on another map's place: DrawAreas; owner: read above)
	local shown = x and (not owner or owner == view) and ns.QuestAreas:Tooltip(areas, view,
		(x - areasOn.left) / (areasOn.right - areasOn.left), (y - areasOn.top) / (areasOn.bottom - areasOn.top))
	if not shown and owner == view then
		GameTooltip:Hide()
	end
	UpdateHighlight(x, y)
	UpdateHoverOverlays(x, y)
end


--[[ The character and the group ]]--

-- (our marks: what each was placed at is kept on it, and it is placed again only when that changed:
-- twenty times a second, up to 40 of them in a raid, most of them still)
local function PlaceMark(frame, x, y, k, w, h)
	if frame.markX == x and frame.markY == y and frame.markK == k and frame.markW == w and frame.markH == h
		and frame:IsShown() then return end
	frame.markX, frame.markY, frame.markK, frame.markW, frame.markH = x, y, k, w, h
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
				if issecret(class) or not class then class = false end
				if frame.markClass ~= class then -- (painted again only for another class)
					frame.markClass = class
					local color = class and RAID_CLASS_COLORS[class]
					if color then
						frame.Icon:SetVertexColor(color.r, color.g, color.b)
					else
						frame.Icon:SetVertexColor(1, 1, 1)
					end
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
		local texture = ns.db.playerArrow and ns.Arrow.TEXTURE or ns.Arrow.GAME_MAP
		if arrow.markTexture ~= texture then
			arrow.markTexture = texture
			arrow.Icon:SetTexture(texture)
		end
		if arrow.markFacing ~= facing then
			arrow.markFacing = facing
			arrow.Icon:SetRotation(facing)
		end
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
	if not (x and x >= 0 and x <= 1 and y >= 0 and y <= 1) then return end
	if IsControlKeyDown() then
		ns:ToggleWaypoint(mapID, x, y)
		return
	end
	local info = C_Map.GetMapInfoAtPosition(mapID, x, y)
	if info and info.mapID and info.mapID ~= mapID then
		OwnMap:ShowMap(info.mapID)
	else
		-- an area of the zone with a story of Spoken Places: its story (SpokenPlaces.lua)
		ns.SpokenPlaces:Click(mapID, x, y, StoryReach())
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
	return ns.OnAncestor(gameID, mapID, x, y)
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
local foreignBox, foreignHint, foreignWait = nil, nil, 0 -- the line's card and its text

local function Unseen(frame)
	if frame:GetParent() ~= gameCanvas or not frame:IsShown() or IsMapPin(frame) or frame.canvasMapID ~= nil
		or frame.rescaleFactor ~= nil or frame:GetNumPoints() ~= 1 then return false end
	local point, relative, relativePoint = frame:GetPoint(1)
	return point == "CENTER" and relative == gameCanvas and relativePoint == "TOPLEFT"
end

-- The line's card above the lines at the map's bottom (the zone's levels over the coordinates:
-- ZoneLevels:Top), never under them; placed again when they move (MapLinesChanged).
local function PlaceForeignHint()
	if not foreignBox then return end
	local lines = ns.ZoneLevels and ns.ZoneLevels.Top and ns.ZoneLevels:Top() or 0
	foreignBox:ClearAllPoints()
	foreignBox:SetPoint("BOTTOM", view, "BOTTOM", 0, lines + CARD.gap)
end

ns:On("MapLinesChanged", function()
	if foreignBox and foreignBox:IsShown() then PlaceForeignHint() end
end)

local function UpdateForeignHint()
	if not foreignBox then return end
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
		foreignBox:SetWidth(foreignHint:GetStringWidth() + 2 * CARD.padX)
		PlaceForeignHint()
	end
	foreignBox:SetShown(away)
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
			if x and (abs(x - wantX) > 0.0005 or abs(y - wantY) > 0.0005) then
				wantX, wantY = x, y
				moved = true
			end
		end
	end
	if moved then Place() end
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
	local tick = ns.MapTick(HOVER_EVERY)
	if tick ~= hoverTick then
		hoverTick = tick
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

local function QuestEntry(questID, x, y, waypoint)
	local complete = C_QuestLog.IsComplete(questID)
	local icon = complete and "quest_poi_complete" or "quest_poi_progress"
	return {x = x, y = y, questID = questID, complete = complete, waypoint = waypoint, level = 4, cluster = true,
		icon = ns.PIN_MEDIA .. icon, iconSelected = ns.PIN_MEDIA .. icon .. "_selected"}
end

-- The selected quest's next step on map id when its objective is on another map (the way out,
-- the flight master, the boat): x, y, or nil. The game's map shows it as a pin of the quest
-- (QuestDataProviderMixin:RefreshAllData); ours hides the game's canvas, so it is drawn here.
-- onMap: the quests on the map at their own spot (none for them).
local function SelectedStep(id, onMap)
	local selected = ns.SuperTrackedQuest()
	if not selected or onMap[selected] then return end
	local x, y = ns.QuestAreas.WaypointOn(selected, id)
	if x and x >= 0 and x <= 1 and y >= 0 and y <= 1 then
		return selected, x, y
	end
end

local onMapScratch = {}
function Quests:Collect(id, _, add)
	wipe(onMapScratch)
	for i = 1, QuestsShown(id) do
		local questID = shownIDs[i]
		onMapScratch[questID] = true
		add(QuestEntry(questID, shownX[i], shownY[i]))
	end
	local questID, x, y = SelectedStep(id, onMapScratch)
	if questID then add(QuestEntry(questID, x, y, true)) end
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
-- the selected one marked with the theme's check in the accent (a click on a shared pin steps to the next).
local SELECTED_MARK
local function SelectedMark()
	if not SELECTED_MARK then
		local r, g, b = F.Theme.RGBA("accent")
		SELECTED_MARK = ("|T%s:14:14:0:0:32:32:0:32:0:32:%d:%d:%d|t"):format(F.Theme.Texture("check"),
			floor(r * 255 + 0.5), floor(g * 255 + 0.5), floor(b * 255 + 0.5))
	end
	return SELECTED_MARK
end

function Quests:Tooltip(_, list)
	local selected = #list > 1 and ns.SuperTrackedQuest()
	for i, entry in ipairs(list) do
		if i > 1 then GameTooltip:AddLine(" ") end
		local title = C_QuestLog.GetTitleForQuestID(entry.questID)
		title = type(title) == "string" and not issecret(title) and title or ("#" .. entry.questID)
		title = ns.QuestTitleText(title, ns.LogQuestLevel(entry.questID))
		if entry.questID == selected then title = SelectedMark() .. title end
		GameTooltip:AddLine(title, TITLE_R, TITLE_G, TITLE_B)
		if entry.complete then
			ns.TipLine(L.QUEST_READY, "success")
		end
		-- the next step (a pin of the way to another map), as the game's quest pin says it
		local step = entry.waypoint and C_QuestLog.GetNextWaypointText and C_QuestLog.GetNextWaypointText(entry.questID)
		if type(step) == "string" and step ~= "" and not issecret(step) then
			ns.TipLine("- " .. step, "text", true)
		elseif entry.waypoint then
			ns.TipLine(L.QUEST_STEP, "text", true)
		end
		local objectives = C_QuestLog.GetQuestObjectives(entry.questID)
		for _, objective in ipairs(objectives or {}) do
			local text = objective.text
			if type(text) == "string" and text ~= "" and not issecret(text) then
				ns.TipLine("- " .. text, objective.finished and "textMuted" or "text")
			end
		end
		-- items that drop for it, still to get (GetQuestLogItemDrop: the game's quest pin lists them too)
		local index = not entry.complete and GetNumQuestItemDrops and C_QuestLog.GetLogIndexForQuestID(entry.questID)
		for drop = 1, index and GetNumQuestItemDrops(index) or 0 do
			local text, _, finished = GetQuestLogItemDrop(drop, index)
			if type(text) == "string" and text ~= "" and not issecret(text) and not finished then
				ns.TipLine("- " .. text, "text", true)
			end
		end
	end
end

-- Shift+click: tracked in the objectives or not, as Shift+click does in the quest log.
local function ToggleWatch(questID)
	if not (C_QuestLog.GetQuestWatchType and C_QuestLog.AddQuestWatch) then return end
	if C_QuestLog.GetQuestWatchType(questID) ~= nil then
		C_QuestLog.RemoveQuestWatch(questID)
		F.Theme.Play("checkOff")
	elseif C_QuestLog.AddQuestWatch(questID) == false then
		if OBJECTIVES_WATCH_TOO_MANY then
			UIErrorsFrame:AddMessage(OBJECTIVES_WATCH_TOO_MANY, 1, 0.1, 0.1, 1)
		end
	else
		F.Theme.Play("checkOn")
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
	F.Theme.Play(nextQuest and "checkOn" or "checkOff")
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

-- (context.neighbor: a zone beside yours, for the pins near its border. The game's data is held for
-- your zone: reading a neighbor's quests would point it there and back for each. Its quests are
-- left out; the selected quest's way there is the step on your zone.)
local miniOnMap = {}
function MiniQuests:Collect(id, _, add, context)
	if context and context.neighbor then return end
	local list = ns.QuestAreas.QuestsOn(id)
	if not list then return end
	local covering = ns.OwnMinimap and ns.OwnMinimap:IsCovering()
	local selected = ns.SuperTrackedQuest()
	wipe(miniOnMap)
	for _, quest in ipairs(list) do
		local questID, x, y = quest.questID, quest.x, quest.y
		if type(questID) == "number" and type(x) == "number" and type(y) == "number"
			and not issecret(questID) and not issecret(x) and not issecret(y) then
			miniOnMap[questID] = true
			local complete = C_QuestLog.IsComplete(questID)
			if (covering and complete) or questID == selected then
				local entry = QuestEntry(questID, x, y)
				-- (the selected one a little larger: it covers the game's mark, ~19 px)
				entry.miniScale, entry.cluster = questID == selected and 1 or 0.9, nil
				add(entry)
			end
		end
	end
	local questID, x, y = SelectedStep(id, miniOnMap)
	if questID then
		local entry = QuestEntry(questID, x, y, true)
		entry.miniScale, entry.cluster = 1, nil
		add(entry)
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
	-- (not on your zone: its next step there, which moves as the quest goes on)
	local x, y = ns.QuestAreas.WaypointOn(questID, zone.mapID)
	return questID .. (x and (":w" .. x .. ":" .. y) or "")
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
			ns.TipLine(entry.name, "text")
		end
		if type(entry.description) == "string" and entry.description ~= "" and not issecret(entry.description) then
			GameTooltip:AddLine(entry.description, TITLE_R, TITLE_G, TITLE_B, true)
		end
	end
end

ns.Pins:Register(POIs)

-- The game's waypoint (its own pin is on the hidden canvas): on its map and the maps above. Only our
-- cyan selection ring, no icon of its own. Where another entry is at the same place (the waypoint was
-- set from it) it is not shown at all: that entry's ring marks the destination (Pins.lua, yieldToEntries).
local Waypoint = {worldOnly = true, hint = L.WAYPOINT_HINT, yieldToEntries = true}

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
		x, y = ns.OnAncestor(wmap, id, wx, wy)
		if not x then return end
	end
	add({x = x, y = y, wmap = wmap, wx = wx, wy = wy, level = 6, ring = true})
end

function Waypoint:Tooltip(_, list)
	local entry = list[1]
	ns.TipLine(L.WAYPOINT, "text")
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

	-- the art, cut at the map's edges (its tiles reach past them); the pins are not cut
	art = CreateFrame("Frame", nil, canvas)
	art:SetAllPoints()
	art:SetClipsChildren(true)
	highlight = art:CreateTexture(nil, "OVERLAY")
	highlight:SetBlendMode("ADD")
	highlight:Hide()
	ns.MapDetail:Attach(art) -- the minimap's squares, over the art (MapDetail.lua)

	-- quest areas, over the art and under the pins (+5)
	areas = ns.QuestAreas:Create(canvas)
	if areas then
		areas:SetAllPoints()
		areas:SetFrameLevel(canvas:GetFrameLevel() + 2)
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

	-- the zone or area under the cursor, at the top (the game's area label is on its hidden canvas):
	-- its name, its level and the story hint on a see-through card (ShowLabel; the map's card, Core.lua)
	local T = F.Theme
	local top = CreateFrame("Frame", nil, view)
	top:SetAllPoints()
	top:SetFrameLevel(view:GetFrameLevel() + 60)
	labelBox = CreateFrame("Frame", nil, top)
	labelBox:SetPoint("TOP", 0, -T.space.sm)
	ns.MapCard(labelBox)
	labelBox:Hide()
	label = T.Text(labelBox, "Title", "OVERLAY")
	label:SetPoint("TOP", 0, -CARD.padY)
	levelLine = T.Text(labelBox, "Body", "OVERLAY")
	levelLine:SetPoint("TOP", label, "BOTTOM", 0, -CARD.lineGap)
	levelLine:Hide()
	-- other addons' markers left on the game's map (UpdateForeignHint): a line on its own card, above
	-- the lines at the bottom (the zone's levels over the coordinates: PlaceForeignHint)
	foreignBox = CreateFrame("Frame", nil, top)
	foreignBox:SetHeight(CARD.height)
	ns.MapCard(foreignBox)
	foreignBox:Hide()
	foreignHint = T.Text(foreignBox, "SmallText", "OVERLAY")
	foreignHint:SetPoint("CENTER")
	-- under the area's name: a click opens its story (SpokenPlaces.lua)
	storyHint = T.Text(labelBox, "Small", "OVERLAY")
	storyHint:SetPoint("TOP", label, "BOTTOM", 0, -CARD.lineGap)
	storyHint:SetText(F.L.SPOKEN_CLICK_HINT)
	storyHint:Hide()

	-- The game's quest log toggle (an overlay frame of the map, at the view's bottom right, a level
	-- over the game's view) stayed under ours: once the log was closed, it could not be opened
	-- again. Raised with our rail (MapZoom.lua); not protected, only its level changes.
	local toggle = map.SidePanelToggle
	if toggle and toggle.SetFrameLevel then
		toggle:SetFrameLevel(math.min(scroll:GetFrameLevel() + 9000, 9900))
	end

	view:SetScript("OnMouseDown", OnMouseDown)
	view:SetScript("OnMouseUp", OnMouseUp)
	view:SetScript("OnMouseWheel", function(_, delta) OwnMap:Zoom(delta > 0 and 1 or -1, true) end)
	view:SetScript("OnUpdate", OnUpdate)
	view:SetScript("OnSizeChanged", function() if active then Place() end end)
	view:Hide()
end

-- Opened on a map shown whole (the game opens it on the map you are in, a new one starts whole:
-- LoadMap): back at the zoom it was closed at on the map you were in, around you (the option
-- "mapOpenZoom"; the zoom kept by OnHide). True when it zoomed (the caller places the map).
local function OpenZoom()
	local saved = ns.db.mapLastZoom
	if not (ns.db.mapOpenZoom and target < 1.01 and type(saved) == "number" and saved > 1.01) then return false end
	local x, y = ns.PlayerPosition(mapID)
	if not x then return false end
	target = min(MaxZoom(), saved)
	zoom = target
	anchor = nil
	wantX, wantY = x, y
	return true
end

-- Builds the shown map (a new map starts whole): the one asked for, or the game's (it changed
-- its map: opening, its navigation bar). Our map moves by itself: see Core.lua, ShownMapID.
-- One layout of the pins per opening or new map: a new map's pins are laid out once collected
-- (ShownMapChanged -> Pins:Refresh, Place(fresh) lays out none before), and the opening's zoom is
-- set before the map is placed (OpenZoom here, not after in OnShow: one more layout).
local function LoadMap(force, wanted)
	if not active then return end
	local id = wanted or map:GetMapID()
	local changed = id ~= mapID
	local fresh = changed or force
	if fresh then
		if id ~= mapID then
			zoom, target, wantX, wantY = 1, 1, 0.5, 0.5
			drag, anchor = nil, nil
			follow.paused = false -- another map: not taken over yet
		end
		mapID = id
		laidScale = nil -- another canvas: the pins are laid out again
		exploredDirty = false
		LoadArt()
		LoadExplored()
		F.Call(ns.MapDetail.Load, ns.MapDetail, mapID) -- (after LoadArt: the canvas has the map's size)
		OwnMap.DrawAreas()
		lastHighlight = nil
		highlight:Hide()
		ShowLabel(nil)
		LightStory(nil)
	end
	-- the map's opening (the game sets its map as it opens: WorldMapMixin:OnShow)
	if opening and map:IsShown() then
		opening = false
		OpenZoom()
	end
	Place(fresh)
	if fresh then
		ns:Fire("ShownMapChanged", mapID)
	end
end

function OwnMap:ShowMap(id)
	LoadMap(false, id)
end

--[[ Our breadcrumb ]]--

-- The game's breadcrumb (map.NavBar, dressed by Blizzard/WorldMap.lua) follows the game's map,
-- and ours moves by itself (Core.lua, ShownMapID): opened into a zone from ours, the game's
-- still said "World" and gave no way back. While ours is on, a breadcrumb of ours lies over the
-- game's (faded, its clicks caught by ours): the shown map and the maps above it, each a theme
-- button that opens it on our map; the shown one disabled, as the game's last crumb. In the look the
-- skin gives the game's crumbs (Blizzard/WorldMap.lua, PaintCrumb): gold names (brighter under the
-- mouse), the shown one in the selected look with a light name, the theme's chevron between them.
local COSMIC = Enum.UIMapType and Enum.UIMapType.Cosmic or 0
local CRUMB_H = F.Theme.size.controlSmall + 2 -- (the dressed game crumbs' boxes: 22)
local CRUMB_GAP, CRUMB_MAX = F.Theme.space.lg, 6
local CHEVRON = 10 -- (as on the dressed game crumbs)
local crumbBar
local crumbs, chevrons = {}, {}

local function CrumbOnState(self, state)
	local token = self.crumbCurrent and "text" or ((state == "hover" or state == "pressed") and "gold" or "title")
	self.fuiLabel:SetTextColor(F.Theme.RGBA(token))
	self.fuiLabel:SetPoint("CENTER", 0, state == "pressed" and -1 or 0) -- (pressed: sinks a pixel, as UI.Button)
end

local function Crumb(index)
	local button = crumbs[index]
	if button then return button end
	button = F.UI.Button(crumbBar, {height = CRUMB_H, onClick = function(self)
		if self.crumbMap then OwnMap:ShowMap(self.crumbMap) end
	end})
	button.fuiLabelColor = "title"
	button.fuiOnState = CrumbOnState
	crumbs[index] = button
	if index > 1 then
		local chevron = F.Theme.Skin.Glyph(crumbBar, "chevron", CHEVRON, "OVERLAY", nil, "textMuted")
		F.SkinKit.PointChevron(chevron, "right")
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
		-- (the shown map: selected look, nothing to open; a crumb may be the shown one in one chain and
		-- a map above it in the next)
		local current = index == #chain
		button.crumbCurrent = current
		F.Theme.Skin.SetStyle(button, current and "selected" or "button")
		button:SetEnabled(not current)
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
		ns.Pins:SetView(ViewRect)
		ns.Pins:SetHost(canvas, canvas:GetFrameLevel() + 5)
		LoadMap(true)
	else
		if view then view:Hide() end
		drag = nil
		ns.MapDetail:Clear()
		F.Call(ReleaseForeign)
		gameCanvas:Show()
		ns.Pins:SetView(nil)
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

-- The map without fog or the level colors switched or changed: the explored layer drawn again (now,
-- or at the next open).
function OwnMap:RefreshExplored()
	if not active then return end
	if map:IsShown() then LoadExplored() else exploredDirty = true end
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
	hooksecurefunc(map, "OnMapChanged", function() LoadMap() end)
	-- every map the game is set to, the same one too: opening (back to the map you are in),
	-- its navigation bar, the quest log. (OnMapChanged fires only for another map: ours, which
	-- moves by itself, would stay where it was browsed.)
	hooksecurefunc(map, "SetMapID", function(_, id)
		if type(id) == "number" then LoadMap(false, id) end
	end)
	map:HookScript("OnShow", function()
		if not active then return end
		follow.paused = false
		-- (the opening's zoom: set by LoadMap as the game set its map; else, opened without it, now)
		if opening then
			opening = false
			if OpenZoom() then Place() end
		end
		if exploredDirty then -- explored while the map was closed
			exploredDirty = false
			LoadExplored()
		end
		areasDirty = true -- the quests may have changed meanwhile
	end)
	-- closed: a switch asked for with the map open now (see Switch); the game's canvas kept
	-- hidden under ours (only now: no script runs on a closed map)
	map:HookScript("OnHide", function()
		opening = true -- (the next LoadMap while shown is the opening's: OpenZoom)
		-- the zoom of the map you are in, for the next opening (shown whole: whole next time too);
		-- a zone's or a town's, not a continent's (the map opens on yours)
		local info = active and mapID and C_Map.GetMapInfo(mapID)
		if info and info.mapType and info.mapType >= ZONE_TYPE and ns.PlayerPosition(mapID) then
			ns.db.mapLastZoom = target
		end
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
	wipe(onMapScratch)
	for i = 1, QuestsShown(mapID) do
		local questID = shownIDs[i]
		onMapScratch[questID] = true
		parts[i] = questID .. (C_QuestLog.IsComplete(questID) and "c" or "")
	end
	-- (and the selected quest's step to another map, which moves as the quest goes on)
	local stepQuest, stepX, stepY = SelectedStep(mapID, onMapScratch)
	if stepQuest then parts[#parts + 1] = ("w%d:%.4f:%.4f"):format(stepQuest, stepX, stepY) end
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
	-- (another quest selected: its step to another map, when it has one, comes or goes)
	if not questsQueued then
		questsQueued = true
		ns:Defer("ownMapQuests", QuestLogSettled, QUESTS_SETTLE)
	end
end)
ns:RegisterEvent("MAP_EXPLORATION_UPDATED", function()
	if not active then return end
	if map:IsShown() then
		LoadExplored() -- (only the explored areas change, not the map's art)
	else
		exploredDirty = true
	end
end)
-- (the level colors are the character's level's: painted again a moment after it changes, the
-- game's level being late at the event)
ns:RegisterEvent("PLAYER_LEVEL_UP", function()
	if ns.db.mapLevels then ns:Defer("ownMapLevels", function() OwnMap:RefreshExplored() end, 1) end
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
