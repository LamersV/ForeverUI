--[[
	ForeverMap: the Spoken Places addon's stories on our own map.

	Spoken Places (MIT, by rusty) tells the story of a zone and of each of its areas in its panel
	beside the world map ("História do Lugar"), and a click on an area of the game's map opens its
	story. Its click and its highlight listen to the game's canvas (WorldMapFrame.ScrollContainer,
	UI/SubzoneClick.lua and UI/MapHighlight.lua), which our map hides; so here our map asks the
	same questions through its global table (_G.SpokenPlaces) and does what its click does:
	  * hovering a zone map: the area under the cursor (or within a short reach of it, OwnMap.lua's
	    STORY_REACH) that has a story is lit and named at the top of the map, in the accent colour
	    (a click opens it)
	  * a click on it (not a drag; Ctrl+click stays the waypoint): the area's story in the panel,
	    marked as found; a city inside the zone opens its own map; the panel opens if it was
	    folded (and not turned off in Spoken's settings)
	Every call is guarded: without the addon, with its part switched off in Spoken, or with a
	function renamed, nothing happens and the map behaves as before.
--]]

local _, F = ...
local ns = F.Map
local T = F.Theme

local Spoken = {}
ns.SpokenPlaces = Spoken

-- Spoken's panel tells the story of the map it reads from GetDisplayedMapID: the game's
-- (WorldMapFrame.mapID), which stays where the game left it while ours moves by itself (Core.lua,
-- ShownMapID), so a story chosen on ours was dropped as "made on another map". Asked of Spoken's
-- table once, it answers our shown map (the game's while ours is off). Its table is an addon's
-- own Lua table, not a frame of the game.
local bridged = false
local function Bridge(places)
	if bridged or type(places.GetDisplayedMapID) ~= "function" then return end
	bridged = true
	local original = places.GetDisplayedMapID
	places.GetDisplayedMapID = function(self)
		local mapID = ns.ShownMapID()
		if mapID then return mapID end
		return original(self)
	end
end

local function Places()
	local places = _G.SpokenPlaces
	if type(places) ~= "table" or type(places.AreaAt) ~= "function" then return nil end
	if places.IsPartOn and not places:IsPartOn() then return nil end
	Bridge(places)
	return places
end

-- The area with a story at x, y (0-1): its name, its story and the city map it is, or nil.
local function StoryAt(places, mapID, x, y)
	if x < 0 or x > 1 or y < 0 or y > 1 then return nil end
	local ok, name, entry, _, city = pcall(places.AreaAt, places, mapID, x, y)
	if ok and entry then return name, entry, city end
	return nil
end

-- Where an area answers only at the point under the cursor, a small area (or one under the map's
-- icons, or far zoomed out) had to be pointed at its very middle. So the cursor reaches around
-- it: rings of points at half and all of the reach, the nearest first; the area under the cursor
-- itself always wins.
local RINGS, AROUND = {0.5, 1}, 8
local lastKey, lastName, lastEntry, lastCity, lastX, lastY -- the last answer (the hover asks 20 times a second)

-- The area with a story at x, y (0-1) on the zone map, or within rx, ry of it (shares of the map,
-- optional): its name, its story, the city map it is (a city inside the zone), and the point where
-- it answered; or nil.
function Spoken:AreaAt(mapID, x, y, rx, ry)
	local places = Places()
	if not (places and mapID and x and y) then return nil end
	if places.IsZoneMap and not places:IsZoneMap(mapID) then return nil end
	local key = ("%d:%.3f:%.3f:%.4f:%.4f"):format(mapID, x, y, rx or 0, ry or 0)
	if key ~= lastKey then
		lastKey = key
		lastName, lastEntry, lastCity, lastX, lastY = nil, nil, nil, nil, nil
		local name, entry, city = StoryAt(places, mapID, x, y)
		if name then
			lastName, lastEntry, lastCity, lastX, lastY = name, entry, city, x, y
		elseif rx and ry then
			for _, ring in ipairs(RINGS) do
				for i = 0, AROUND - 1 do
					local angle = i * 2 * math.pi / AROUND
					local px, py = x + math.cos(angle) * rx * ring, y + math.sin(angle) * ry * ring
					name, entry, city = StoryAt(places, mapID, px, py)
					if name then
						lastName, lastEntry, lastCity, lastX, lastY = name, entry, city, px, py
						break
					end
				end
				if lastName then break end
			end
		end
	end
	return lastName, lastEntry, lastCity, lastX, lastY
end

-- A click on the zone map (with the hover's reach): the area's story opened, as Spoken's own click
-- does. True when one was.
function Spoken:Click(mapID, x, y, rx, ry)
	local places = Places()
	local name, entry, city, ax, ay = self:AreaAt(mapID, x, y, rx, ry)
	if not (places and name and entry) then return false end
	local ok, _, _, key = pcall(places.AreaAt, places, mapID, ax, ay)
	if ok and key and places.MarkFound then pcall(places.MarkFound, places, mapID, key) end
	if city then
		ns.OwnMap:ShowMap(city)
	elseif places.SelectSubzone then
		pcall(places.SelectSubzone, places, mapID, name, entry)
	end
	if places.Get and places.SetMapPanelCollapsed and places:Get("showMapPanel") and places:Get("mapPanelCollapsed") then
		pcall(places.SetMapPanelCollapsed, places, false)
	end
	T.Play("click")
	return true
end

-- Our map shows its own map (the game's may stay on the continent, Core.lua's ShownMapID): the
-- panel tells the story of the one on screen (Bridge), and an area chosen on another map is
-- dropped, as Spoken does for the game's map.
ns:On("ShownMapChanged", function(mapID)
	local places = Places()
	if not (places and mapID and places.RefreshPanel) then return end
	local selected = places.selected
	if type(selected) == "table" and selected.mapID ~= mapID then places.selected = nil end
	pcall(places.RefreshPanel, places)
end)


--[[ The hover light: the area's shape lit on our map ]]--

-- The game names an area only where it is explored, and every explored area is drawn as an
-- exploration piece (C_MapExplorationInfo.GetExploredMapTextures). A piece does not say which
-- area it is, and its rectangle reaches into its neighbours, so each piece is matched to an area
-- once: the area most points of a grid over its hit rectangle resolve to. What lights is one
-- piece, the smallest whose rectangle holds the cursor and that is of the area under it (as
-- Spoken's own highlight, UI/MapHighlight.lua): lighting every piece matched to the area lit
-- whole zones where a large piece's grid fell mostly on it (Feralas, Aldeia Mojache).

local SAMPLES = 6 -- points across and down a piece
local pieceArea = setmetatable({}, {__mode = "k"}) -- piece (OwnMap's, new for each map) -> area or false

F.AddStrings({
	SPOKEN_CLICK_HINT = "Click to read its story",
}, {
	SPOKEN_CLICK_HINT = "Clique para ler a história",
})

-- A piece's hit rectangle in art pixels (given in pixels, or as a share of the map where all its
-- sides are within 0..1); its drawn rectangle where it has none.
local function Rect(piece, width, height)
	local r = piece.hitRect
	if type(r) ~= "table" or not (r.left and r.right and r.top and r.bottom) then
		local x, y = piece.offsetX or 0, piece.offsetY or 0
		return x, y, x + (piece.textureWidth or 0), y + (piece.textureHeight or 0)
	end
	local scaleX, scaleY = 1, 1
	if r.right <= 1 and r.bottom <= 1 then scaleX, scaleY = width, height end
	return r.left * scaleX, r.top * scaleY, r.right * scaleX, r.bottom * scaleY
end

-- The area of a piece: the name most points of a grid over its rectangle resolve to, or false.
local function PieceArea(places, mapID, piece, width, height)
	local known = pieceArea[piece]
	if known ~= nil then return known end
	local left, top, right, bottom = Rect(piece, width, height)
	local counts, best, most = {}, false, 0
	for i = 1, SAMPLES do
		for j = 1, SAMPLES do
			local x = (left + (right - left) * (i - 0.5) / SAMPLES) / width
			local y = (top + (bottom - top) * (j - 0.5) / SAMPLES) / height
			local ok, name = pcall(places.AreaAt, places, mapID, x, y)
			if ok and type(name) == "string" then
				counts[name] = (counts[name] or 0) + 1
				if counts[name] > most then best, most = name, counts[name] end
			end
		end
	end
	pieceArea[piece] = best
	return best
end

-- The explored piece to light for the area `name` under the cursor at x, y (0-1) on a map of
-- width x height art pixels: the smallest piece holding the cursor that is of that area, or nil.
function Spoken:PieceAt(mapID, pieces, width, height, x, y, name)
	local places = Places()
	if not (places and name and x and width and height and width > 0 and height > 0) then return nil end
	local px, py = x * width, y * height
	local best, bestSize
	for _, piece in ipairs(pieces) do
		local left, top, right, bottom = Rect(piece, width, height)
		if px >= left and px <= right and py >= top and py <= bottom then
			local size = (right - left) * (bottom - top)
			if (not best or size < bestSize) and PieceArea(places, mapID, piece, width, height) == name then
				best, bestSize = piece, size
			end
		end
	end
	return best
end
