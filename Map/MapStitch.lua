--[[
	ForeverMap: the stitched world on our own map (OwnMap.lua), as OpenMap draws it.

	Route B of docs/PLANO-MAPA-CONTINUO.md. Drawing the zones live, each cut by masks, left blocks,
	torn frames and seams; the zone's own art over the stitched world, a sharper, brighter zone
	with a blurred band round it (22/11). OpenMap (MIT, Map\Stitch.lua) ships the whole world's zone
	art already stitched (its render.py --bake-zones): every zone painted, the colours matched across
	the borders, the land no zone paints filled, lettered in Portuguese. Here those world tiles
	(Map\Media\Stitch\World, placed by Azeroth's map, 947, as OpenMap places them) are the map, at
	OpenMap's own default look (a tenth of the colour taken out, DESATURATION):
	  * on a zone of Kalimdor or the Eastern Kingdoms (not a capital) the zone too: its own art is
	    not drawn (OwnMap.lua), so the zone and the land past its edge are one painting; up close the
	    minimap's pictures take over (MapDetail.lua);
	  * on those continents' maps, over their art, coming in as you zoom (CONTINENT_FADE): the
	    continent zoomed in is the zones' own painting.
	Over them, the land not explored yet under a light grey veil (the fog: Stitch\Fog, one texture
	per explored-area piece, baked by OpenMap so pieces that overlap never stack darker), its
	strength the option "mapFogAlpha" (none: OpenMap's default, every area as it is). Only the
	tiles and fog near the view are drawn, each made the first time it comes near. Option
	"mapNeighbors". Media and data: tools/import_map_masks.py (Data\StitchWorld.lua). The sea under
	the tiles: OwnMap.lua.
--]]

local _, F = ...
local ns = F.Map

local Stitch = {}
ns.MapStitch = Stitch

local PATH = ns.MEDIA .. "Stitch\\"
local WORLD = 947
local ZONE = Enum.UIMapType and Enum.UIMapType.Zone or 3
local CONTINENT = Enum.UIMapType and Enum.UIMapType.Continent or 2
local CONTINENT_FADE = {1.5, 3} -- the continent's zoom where the world tiles come in over its art
local NEAR = 0.15 -- of the view's size: tiles and fog this close to it are drawn already
local FOG_R, FOG_G, FOG_B = 0.55, 0.55, 0.57 -- the unexplored land's veil, light grey (its shape baked in the fog)
local DESATURATION = 0.1 -- OpenMap's default "take colour out"

local floor, max, min = math.floor, math.max, math.min

local canvas, worldOffset, fogOffset
local worldFrame, fogFrame
local tiles -- {key, x, y, size (world units: Azeroth's map's art pixels), tex}
local W, H -- Azeroth's map's art size
local shown -- {mapID, continent, rect (the shown map on Azeroth's), fade, zones = {zone records}}
local fogs = {} -- mapID -> {textures = {key -> texture}, rect, layerW, layerH, explored}
local generation = 0
local ofContinent = {}

local function On()
	return ns.db.mapNeighbors and true or false
end

-- canvas: our map's canvas; world / fog: how far over the canvas' frame level the tiles go (under
-- the shown zone's art) and the fog (over it and the minimap's pictures). (Levels set from the
-- canvas' each time: the game may move the map's levels after our frames are made.)
function Stitch:Attach(frame, world, fog)
	canvas, worldOffset, fogOffset = frame, world, fog
end

-- Whether the stitched world paints this zone (its art is then not drawn: OwnMap.lua).
function Stitch:Covers(mapID)
	return On() and ns.StitchFog[mapID] and true or false
end

-- The open sea's field for a continent (and the sea paper's two files), or nil.
function Stitch:Sea(continent)
	if On() and ns.SeaContinents[continent] then
		return PATH .. "SeaField\\" .. continent, PATH .. "SeaDark", PATH .. "SeaLight"
	end
end

local function Smooth(value, range)
	local t = max(0, min(1, (value - range[1]) / (range[2] - range[1])))
	return t * t * (3 - 2 * t)
end

local function Frames()
	if worldFrame then return end
	worldFrame = CreateFrame("Frame", nil, canvas)
	worldFrame:SetAllPoints(canvas)
	fogFrame = CreateFrame("Frame", nil, canvas)
	fogFrame:SetAllPoints(canvas)
	local art = ns.StitchWorld
	local size = art.step / art.px -- world units a tile covers
	tiles = {}
	for _, key in ipairs(art.tiles) do
		local i, j = floor(key / 256), key % 256
		tiles[#tiles + 1] = {name = i .. "_" .. j, x = i * size, y = j * size, size = size}
	end
	tiles.inset = (art.size - art.step) / 2 / art.size
end

-- The continent's zones that have fog (worked out once per continent).
local function ZonesOf(continent)
	local list = ofContinent[continent]
	if list then return list end
	list = {}
	local ok, children = pcall(C_Map.GetMapChildrenInfo, continent, ZONE, true)
	for _, child in ipairs(ok and type(children) == "table" and children or {}) do
		if ns.StitchFog[child.mapID] and ns.ChildRect(child.mapID, WORLD) then
			list[#list + 1] = child.mapID
		end
	end
	ofContinent[continent] = list
	return list
end

-- The continent a map lies on (itself for a continent), when the world tiles cover it.
local function ContinentOf(id)
	for _ = 1, 6 do
		local info = type(id) == "number" and id > 0 and C_Map.GetMapInfo(id)
		if not info then return end
		if info.mapType == CONTINENT then return ns.SeaContinents[id] and id or nil end
		id = info.parentMapID
	end
end

local function HideAll()
	if worldFrame then
		worldFrame:Hide()
		fogFrame:Hide()
	end
end

local function HideFog(id)
	local fog = fogs[id]
	if fog and fog.shownNow then
		fog.shownNow = nil
		for _, texture in pairs(fog.textures) do
			texture:Hide()
		end
	end
end

-- The shown map changed. beyond: OwnMap's past-the-edge (a zone of a continent), or nil. True when
-- the world is drawn under it (OwnMap then cuts the zone's art to its core and draws the sea).
function Stitch:Load(mapID, beyond)
	shown = nil
	generation = generation + 1
	HideAll()
	for id in pairs(fogs) do
		HideFog(id)
	end
	if not (canvas and mapID and On()) then return false end
	local info = C_Map.GetMapInfo(mapID)
	local continent
	if info and info.mapType == CONTINENT then
		continent = ns.SeaContinents[mapID] and mapID
	elseif beyond and self:Covers(mapID) then
		continent = ContinentOf(beyond.continent)
	end
	local rect = continent and ns.ChildRect(mapID, WORLD)
	if not rect then return false end
	if not W then
		local layers = C_Map.GetMapArtLayers(WORLD)
		local layer = layers and layers[1]
		if not layer then return false end
		W, H = layer.layerWidth, layer.layerHeight
	end
	Frames()
	shown = {mapID = mapID, rect = rect, continentMap = mapID == continent, zones = ZonesOf(continent)}
	return not shown.continentMap
end

-- A world rectangle (Azeroth's map's art pixels) placed on the canvas (the shown map's).
local function PlaceWorld(region, x, y, w, h)
	local rect = shown.rect
	local cw, ch = canvas:GetSize()
	local kx, ky = cw / ((rect[2] - rect[1]) * W), ch / ((rect[4] - rect[3]) * H)
	region:ClearAllPoints()
	region:SetPoint("TOPLEFT", canvas, "TOPLEFT", (x - rect[1] * W) * kx, -(y - rect[3] * H) * ky)
	region:SetSize(w * kx, h * ky)
end

-- The zone's explored pieces (keys "width:height:x:y"), read again after something is explored.
local function Explored(fog, id)
	if fog.explored then return fog.explored end
	local set = {}
	local list = C_MapExplorationInfo and C_MapExplorationInfo.GetExploredMapTextures(id)
	for _, piece in ipairs(list or {}) do
		set[piece.textureWidth .. ":" .. piece.textureHeight .. ":" .. piece.offsetX .. ":" .. piece.offsetY] = true
	end
	fog.explored = set
	return set
end

-- The fog of a zone near the view: its pieces not explored yet, shaded.
local function ShowFog(id)
	local fog = fogs[id]
	if not fog then
		local layers = C_Map.GetMapArtLayers(id)
		local layer = layers and layers[1]
		local rect = ns.ChildRect(id, WORLD)
		if not (layer and rect) then return end
		fog = {textures = {}, rect = rect, layerW = layer.layerWidth, layerH = layer.layerHeight}
		for key, entry in pairs(ns.StitchFog[id]) do
			local texture = fogFrame:CreateTexture(nil, "ARTWORK")
			texture:SetTexture(PATH .. "Fog\\" .. id .. "_" .. entry[1], nil, nil, "TRILINEAR")
			texture:SetTexCoord(0, entry[2] / entry[4], 0, entry[3] / entry[5])
			texture:SetVertexColor(FOG_R, FOG_G, FOG_B)
			fog.textures[key] = texture
		end
		fogs[id] = fog
	end
	local explored = Explored(fog, id)
	local place = fog.placed ~= generation
	fog.placed = generation
	-- (a piece's rectangle: its zone's art pixels, to Azeroth's map's)
	local rect = fog.rect
	local sx, sy = (rect[2] - rect[1]) * W / fog.layerW, (rect[4] - rect[3]) * H / fog.layerH
	for key, texture in pairs(fog.textures) do
		if explored[key] then
			texture:Hide()
		else
			if place or not texture:IsShown() then
				local w, h, x, y = strsplit(":", key)
				PlaceWorld(texture, rect[1] * W + x * sx, rect[3] * H + y * sy, w * sx, h * sy)
			end
			texture:Show()
		end
	end
	fog.shownNow = true
end

-- The view moved: x, y its middle and halfX, halfY half its size on the shown map's 0-1, zoom
-- our map's (times the whole map). The tiles and fog near it shown, the others hidden.
function Stitch:Update(x, y, halfX, halfY, zoom)
	if not shown then return end
	local alpha = shown.continentMap and Smooth(zoom, CONTINENT_FADE) or 1
	if alpha < 0.01 then
		HideAll()
		return
	end
	local level = canvas:GetFrameLevel()
	if worldFrame:GetFrameLevel() ~= level + worldOffset then worldFrame:SetFrameLevel(level + worldOffset) end
	if fogFrame:GetFrameLevel() ~= level + fogOffset then fogFrame:SetFrameLevel(level + fogOffset) end
	local veil = ns.db.mapFogAlpha or 0
	worldFrame:SetAlpha(alpha)
	fogFrame:SetAlpha(alpha * veil)
	worldFrame:Show()
	fogFrame:SetShown(veil > 0.01)
	-- the view on Azeroth's map (0-1), a little larger
	local rect = shown.rect
	local spanX, spanY = rect[2] - rect[1], rect[4] - rect[3]
	local mx, my = halfX * (1 + 2 * NEAR), halfY * (1 + 2 * NEAR)
	local u0, u1 = rect[1] + (x - mx) * spanX, rect[1] + (x + mx) * spanX
	local v0, v1 = rect[3] + (y - my) * spanY, rect[3] + (y + my) * spanY
	for _, tile in ipairs(tiles) do
		local near = (tile.x + tile.size) / W > u0 and tile.x / W < u1 and (tile.y + tile.size) / H > v0 and tile.y / H < v1
		if near then
			if not tile.tex then
				tile.tex = worldFrame:CreateTexture(nil, "ARTWORK")
				tile.tex:SetTexture(PATH .. "World\\" .. tile.name, nil, nil, "TRILINEAR")
				tile.tex:SetTexCoord(tiles.inset, 1 - tiles.inset, tiles.inset, 1 - tiles.inset)
				tile.tex:SetDesaturation(DESATURATION)
			end
			if tile.placed ~= generation then
				tile.placed = generation
				PlaceWorld(tile.tex, tile.x, tile.y, tile.size, tile.size)
			end
			tile.tex:Show()
		elseif tile.tex then
			tile.tex:Hide()
		end
	end
	for _, id in ipairs(shown.zones) do
		local zone = ns.ChildRect(id, WORLD)
		if zone[2] > u0 and zone[1] < u1 and zone[4] > v0 and zone[3] < v1 then
			ShowFog(id)
		else
			HideFog(id)
		end
	end
end

-- Something was explored: the fog read again (drawn again at the next move of the view).
function Stitch:Explored()
	for _, fog in pairs(fogs) do
		fog.explored = nil
		fog.placed = nil
	end
end

-- Our map off.
function Stitch:Clear()
	shown = nil
	HideAll()
end
