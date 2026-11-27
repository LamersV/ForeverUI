--[[
	ForeverMap: the minimap's detail on our own map, up close.

	Zoomed in, the world map's painted art runs out of pixels; the game's minimap images of
	the same ground (one per map square of 533.33 yards, Data\MinimapTiles.lua, the ones our
	own minimap draws) show the tree cover, rocks, roads and buildings. So, as you zoom in on
	our map (OwnMap.lua), those squares are blended over the art: none with the whole map in
	view, up to its strength by 2x (ENTRY_FADE), and from halfway to the maximum zoom on toward
	all of it (DEEP_FADE: 21/11, at the strength alone the painted art, stretched past its
	pixels, still led at the maximum zoom). By the zoom, not by a square's size on screen: a big
	zone (the Barrens, three times Elwynn's width) had its squares too small to ever show (21/11);
	the size is only a floor (SIZE_FADE), so a continent's tiny squares stay off. Softened a little and warmed
	toward the map's parchment, so it sits in the painted map's colours.
	Idea and blend after OpenMap's Map\Close.lua (MIT): a plain alpha blend (an additive one
	blows out pale zones, a multiply also multiplies the map's opacity).

	Only on the maps of the two continents (a continent or a zone; not caves, dungeons or
	Azeroth); none over the cities under the ground (their minimap is the surface above), and
	less over the other capitals (their own plan leads). On and off by the option "mapDetail",
	its strength by "mapDetailAlpha". "mapDetailAlways" (the "3D" button by the zoom buttons,
	MapZoom.lua; the user, 22/11): the minimap's pictures in full at any zoom, the whole zone too
	(MOST_ALWAYS of them), the capitals in full too, on black: where no square is, no painted art.
--]]

local _, F = ...
local ns = F.Map
local T = F.Theme

local MapDetail = {}
ns.MapDetail = MapDetail

local SQUARE = 1600 / 3 -- yards of a map square
local ENTRY_FADE = {1.2, 2} -- the zoom (times the whole map) where the detail starts / reaches its strength
local DEEP_FADE = {0.5, 1} -- the zoom (of the maximum) where it rises from there toward DEEP_SHARE of what is left
local SIZE_FADE = {48, 96} -- a square's width on screen below which it fades out (too small to read)
local DEEP_SHARE = 0.9
local MOST_SQUARES = 100 -- in view at once, at most (small squares are not drawn anyway)
local MOST_ALWAYS = 700 -- ...when always shown: a big zone whole (the Barrens: ~600)
local DESATURATION = 0.2
local TINT_R, TINT_G, TINT_B = 1, 0.96, 0.88 -- toward the map's parchment
local UNDERGROUND = {[1455] = true, [1458] = true} -- Ironforge, Undercity: their minimap is the surface
local CITIES = {[1453] = true, [1454] = true, [1456] = true, [1457] = true} -- Stormwind, Orgrimmar, Thunder Bluff, Darnassus
local CITY_MOST = 0.5
local CONTINENT = Enum.UIMapType and Enum.UIMapType.Continent or 2
local ZONE = Enum.UIMapType and Enum.UIMapType.Zone or 3

local floor, min, max = math.floor, math.min, math.max

local layer -- the frame the squares are drawn on (our map's art: cut at the map's edges)
local void -- always shown (the "3D" button): black over the painted art, so where there is no square
-- (the sea, past the edge of the ground) none of the art shows cut at a square's edge (the user, 26/11)
local rect, set, cityMost -- the shown map's world rectangle (ns.MapRect), its continent's squares, its cap
local shown, spare, wanted = {}, {}, {} -- square key -> texture; free textures; keys in view
local lastAlpha

local function ShowVoid(on)
	if on and not void then
		-- over the art and its explored areas (ARTWORK 0-2), under the squares (5)
		void = layer:CreateTexture(nil, "ARTWORK", nil, 4)
		void:SetAllPoints(layer)
		void:SetColorTexture(T.RGBA("shadow"))
	end
	if void then void:SetShown(on) end
end

local function Smooth(value, range)
	local t = max(0, min(1, (value - range[1]) / (range[2] - range[1])))
	return t * t * (3 - 2 * t)
end

local function Drop(key)
	local texture = shown[key]
	texture:Hide()
	shown[key] = nil
	spare[#spare + 1] = texture
end

local function DropAll()
	for key in pairs(shown) do
		Drop(key)
	end
	lastAlpha = nil
	ShowVoid(false)
end

-- frame: our map's art frame (its size is the map's: 0-1 on the map is its width and height).
function MapDetail:Attach(frame)
	layer = frame
end

-- The shown map changed: its rectangle in the world and its continent's squares.
function MapDetail:Load(mapID)
	DropAll()
	rect, set, cityMost = nil, nil, 1
	if not (layer and mapID) or UNDERGROUND[mapID] then return end
	local info = C_Map.GetMapInfo(mapID)
	if not info or (info.mapType ~= ZONE and info.mapType ~= CONTINENT) then return end
	local world = ns.MapRect(mapID) -- {top x, left y, height, width, continent} in yards
	local continent = world and world[5]
	if not continent or ns.issecret(continent) or not ns.MinimapTiles[continent] then return end
	rect, set = world, ns.MinimapTiles[continent]
	cityMost = CITIES[mapID] and CITY_MOST or 1
end

local function Strength(squareOnScreen, zoom, maxZoom)
	if not ns.db.mapDetail then return 0 end
	if ns.db.mapDetailAlways then return 1 end
	local base = ns.db.mapDetailAlpha or 0.5
	local most = base + (1 - base) * DEEP_SHARE
	local alpha = Smooth(squareOnScreen, SIZE_FADE) * Smooth(zoom, ENTRY_FADE)
		* (base + (most - base) * Smooth(zoom / maxZoom, DEEP_FADE))
	return min(alpha, cityMost)
end

-- The view moved or zoomed: x, y its middle on the map (0-1), halfX, halfY half its size (map
-- units), w, h the map's size in its own units and scale the canvas' (w * scale: its width on screen),
-- zoom and maxZoom our map's (times the whole map).
function MapDetail:Update(x, y, halfX, halfY, w, h, scale, zoom, maxZoom)
	if not (rect and set and layer and w > 0 and h > 0) then return end
	local alpha = Strength(SQUARE / math.abs(rect[4]) * w * scale, zoom, maxZoom)
	if alpha < 0.01 then
		if next(shown) then DropAll() end
		return
	end
	-- the view's corners in the world: a map's x runs along the world's y (west to east: falling),
	-- its y along the world's x (north to south: falling)
	local worldLeft, worldRight = rect[2] + (x - halfX) * rect[4], rect[2] + (x + halfX) * rect[4]
	local worldTop, worldBottom = rect[1] + (y - halfY) * rect[3], rect[1] + (y + halfY) * rect[3]
	-- columns grow to the east (world y falls), rows to the south (world x falls)
	local col0, col1 = floor(32 - worldLeft / SQUARE), floor(32 - worldRight / SQUARE)
	local row0, row1 = floor(32 - worldTop / SQUARE), floor(32 - worldBottom / SQUARE)
	if (col1 - col0 + 1) * (row1 - row0 + 1) > (ns.db.mapDetailAlways and MOST_ALWAYS or MOST_SQUARES) then
		if next(shown) then DropAll() end
		return
	end
	local changed = alpha ~= lastAlpha
	lastAlpha = alpha
	ShowVoid(ns.db.mapDetailAlways and true or false)
	wipe(wanted)
	for row = row0, row1 do
		local cells = set[row]
		if cells then
			for col = col0, col1 do
				local file = cells[col]
				if file then
					local key = row * 64 + col
					wanted[key] = true
					local texture = shown[key]
					if not texture then
						texture = tremove(spare)
						if not texture then
							-- over the art and its explored areas (ARTWORK 0-2), under the highlight (OVERLAY)
							texture = layer:CreateTexture(nil, "ARTWORK", nil, 5)
							texture:SetDesaturation(DESATURATION)
							texture:SetVertexColor(TINT_R, TINT_G, TINT_B)
						end
						shown[key] = texture
						texture:SetTexture(file, "CLAMP", "CLAMP", "LINEAR")
						-- row r spans world x (32 - r) to (31 - r) squares, column c world y (32 - c) to (31 - c)
						local left = ((32 - col) * SQUARE - rect[2]) / rect[4]
						local right = ((31 - col) * SQUARE - rect[2]) / rect[4]
						local top = ((32 - row) * SQUARE - rect[1]) / rect[3]
						local bottom = ((31 - row) * SQUARE - rect[1]) / rect[3]
						texture:ClearAllPoints()
						texture:SetPoint("TOPLEFT", layer, "TOPLEFT", left * w, -top * h)
						texture:SetSize((right - left) * w, (bottom - top) * h)
						texture:SetAlpha(alpha)
						texture:Show()
					elseif changed then
						texture:SetAlpha(alpha)
					end
				end
			end
		end
	end
	for key in pairs(shown) do
		if not wanted[key] then Drop(key) end
	end
end

-- Our map closed or off.
function MapDetail:Clear()
	DropAll()
end

-- The option changed: drawn again at the next move of the view (OwnMap:Refresh places it).
function MapDetail:Apply()
	DropAll()
	if ns.OwnMap and ns.OwnMap:IsActive() then ns.OwnMap:Replace() end
	if ns.MapZoom then ns.MapZoom:RefreshButtons() end
end

-- The "3D" button: the minimap's pictures always, or only up close.
function MapDetail:ToggleAlways()
	ns.db.mapDetailAlways = not ns.db.mapDetailAlways
	self:Apply()
end
