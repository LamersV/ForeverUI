--[[
	ForeverMap: our own map's art (OwnMap.lua is the view; the files of our map are listed there).

	The map's tiles as the game lays them out; over them the explored areas (as the game's
	exploration layer: those it shows only under the mouse, kept with their hit rectangle), with
	the map without fog the parts not explored yet, dimmed, and with the level colors each area
	painted in the color its level has for you. Under the cursor: the zone's highlight, the
	explored area shown by hovering and the light of an area with a story (SpokenPlaces.lua). All
	on S.art, the canvas' art frame (OwnMap.lua, Create), cut at the map's edges.
--]]

local _, F = ...
local ns = F.Map
local OwnMap = ns.OwnMap
local S = ns.OwnMapState

local ceil, floor = math.ceil, math.floor

local tiles, overlays, hoverOverlays = {}, {}, {}
local hoverGroup -- the explored area shown by hovering now (its group in the game's list)
local storyPieces, storyTile = {}, {} -- the explored pieces (the game's info) and the tile size, for the story light
local storyGlow, storyLit = {}, nil -- the light's textures, the piece lit

--[[ Art ]]--

-- The map's tiles, as the game lays them out (its first art layer is the canvas' size).
local function LoadArt()
	local mapID, canvas, art = OwnMap:MapID(), S.canvas, S.art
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
	local art = S.art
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
	S.hover.map = nil -- (the area under the cursor shown again from the new pieces)
	local mapID = OwnMap:MapID()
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
	local highlight = S.highlight
	if not x then
		highlight:Hide()
		lastHighlight = nil
		return
	end
	local art = S.art
	local fileID, atlas, texX, texY, sizeX, sizeY, posX, posY = C_Map.GetMapHighlightInfoAtPosition(OwnMap:MapID(), x, y)
	local key = (atlas or fileID or 0) .. ":" .. (posX or 0) .. ":" .. (posY or 0)
	if key == lastHighlight then return end
	lastHighlight = key
	local w, h = S.Size()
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
		local w, h = S.Size()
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

-- The story light for the area with a story at x, y on the shown map (story nil: none).
function S.LightStoryAt(story, x, y)
	LightStory(story and ns.SpokenPlaces:PieceAt(OwnMap:MapID(), storyPieces, storyTile.mapW, storyTile.mapH, x, y, story))
end

S.LoadArt, S.LoadExplored, S.LightStory = LoadArt, LoadExplored, LightStory
S.UpdateHighlight, S.UpdateHoverOverlays = UpdateHighlight, UpdateHoverOverlays
S.AreaLevel, S.LevelInColor = AreaLevel, LevelInColor
