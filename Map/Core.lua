--[[
	ForeverUI - Map (what was ForeverMap): saved settings, map helpers shared by the pins
	and the coordinates, and the /foui map commands.

	Events, messages (ns:On/Fire) and deferred calls (ns:Defer(key, func, delay)) are the
	core's (Core/Core.lua), kept apart for this domain.
--]]

local _, F = ...
local ns = F:NewDomain("Map", {defer = "timer"})
ns.L = F.L -- (every string is in F.L: each file adds its own with F.AddStrings)

F.AddStrings({
	MAP_OPEN_COMBAT = "The map opens after the fight.",
	WAY_USAGE = "usage: /way 45.2 33.1 [name] (in your zone) or /way <map ID> 45.2 33.1 [name]",
	WAY_SET = "waypoint: %s %.1f, %.1f",
}, {
	MAP_OPEN_COMBAT = "O mapa abre depois da luta.",
	WAY_USAGE = "uso: /way 45,2 33,1 [nome] (na sua zona) ou /way <ID do mapa> 45,2 33,1 [nome]",
	WAY_SET = "destino: %s %.1f, %.1f",
})

-- (the core's, Core/Core.lua: under the name the map's files use)
local issecretvalue = F.IsSecret
ns.issecret = F.IsSecret

-- The game's kinds of map (Enum.UIMapType), for every file of the map.
ns.MAP_CONTINENT = Enum.UIMapType and Enum.UIMapType.Continent or 2
ns.MAP_ZONE = Enum.UIMapType and Enum.UIMapType.Zone or 3

-- "raid1"... and "party1"...: the group's unit tokens, made once (the maps walk the group many
-- times a second: no new string each time)
ns.RAID_UNITS, ns.PARTY_UNITS = {}, {}
for i = 1, 40 do ns.RAID_UNITS[i] = "raid" .. i end
for i = 1, 4 do ns.PARTY_UNITS[i] = "party" .. i end

-- What we keep about a frame that is not ours (the game's map pins and minimap buttons, other
-- addons' minimap buttons): in this weak table, never a field written on the frame.
local owned = setmetatable({}, {__mode = "k"})
function ns.Own(frame)
	local data = owned[frame]
	if not data then
		data = {}
		owned[frame] = data
	end
	return data
end

-- Zooming and dragging our own map (OwnMap.lua; the game's map is not zoomed by us, MapZoom.lua).
ns.ZOOM_STEP = 1.35 -- zoom of each wheel notch or button click
ns.CENTER_ZOOM = 2 -- the center button zooms in this far when the map is whole
ns.FOLLOW_EVERY = 0.1 -- seconds between follow checks
ns.DRAG_PIXELS = 4 -- a press that moves farther is a drag, not a click (it stops following)

-- Our painted pin icons (tools\import_icon_sheets.py).
ns.MEDIA = F.media .. "Map\\Media\\"
ns.PIN_MEDIA = ns.MEDIA .. "Pins\\"


--[[ Saved settings ]]--

ns.defaults = {
	dungeons = true, -- dungeon and raid entrances
	piers = true, -- boats, zeppelins and the tram
	flights = true, -- flight masters
	graveyards = true, -- the spirit healers (Death.lua)
	corpse = true, -- a tombstone on the corpse while dead (own map and minimap)
	quests = true, -- quest givers with quests for the character
	turnins = true, -- ...and where completed quests are handed in
	turninsPending = false, -- ...and, grayed, where quests still in progress will be
	repeatables = true, -- repeatable quests to take, in blue (bounties, reputation turn-ins)
	convergences = true, -- elemental convergences / ley lines (Skyborne characters)
	convergencesAll = false, -- ...on every character
	playerArrow = true, -- our painted arrow for the character (Arrow.lua)
	gamePins = true, -- the game's quest pins in our look (GamePins.lua)
	questLog = true, -- the quest panel beside the map: more about each quest, standard font (QuestLog.lua)
	rares = true, -- rares seen nearby (alive or dead)
	raresAlert = true, -- warning on screen when one is seen alive
	raresSound = true,
	npcNames = {}, -- npcID -> "name\ntitle" in the game's language, asked from the server (Services.lua)
	rareSeen = {}, -- npcID -> sighting (Rares.lua), shared by the account's characters
	gather = true, -- the herbs and ore gathered, on the map and the minimap (Gathering.lua)
	gatherOnlyMine = true, -- ...only the kinds this character gathers
	gatherNodes = {}, -- zone map ID -> the places gathered (Gathering.lua), shared by the account
	pinScale = 1,
	pinAlpha = 1, -- opacity of the world map's pins
	coordsMap = true, -- the player's and the cursor's at the bottom of the world map (this client shows none)
	zoneLevels = true, -- level range of the zone under the cursor on the world map
	zoneFishing = true, -- and its Fishing skill (ZoneLevels.lua)
	coordsMinimap = false, -- the game writes them under the minimap
	fade = true, -- world map fades while moving
	fadeAlpha = 0.5,
	scale = 1, -- windowed world map (when ForeverHub does not move it)
	mapMaxZoom = 4, -- times the whole map
	mapDetail = true, -- the minimap's detail on our own map, zoomed in (MapDetail.lua)
	mapDetailAlpha = 0.5, -- ...its strength
	mapDetailAlways = false, -- ...in full at any zoom (the "3D" button by the zoom buttons)
	mapReveal = true, -- the map without fog: the parts not explored yet, dimmed (OwnMap.lua)
	mapRevealDim = 0.5, -- ...their brightness
	mapLevels = true, -- each area painted in the color of quest difficulty its level has for you (OwnMap.lua)
	mapLevelsAlpha = 0.35, -- ...the paint's strength
	dungeonMap = true, -- the dungeon's map when the map is opened inside one (DungeonMap.lua)
	dungeonMapReal = false, -- ...its 3D view (the game's minimap pictures), not the drawn one
	dungeonList = true, -- ...its list of bosses open
	dungeonFloors = {}, -- dungeon key -> {sub-zone -> floor}: learned where each floor is
	dungeonTracker = true, -- the run's panel inside a dungeon (DungeonTracker.lua)
	dungeonTrackerPositions = {}, -- ...its place
	dungeonTrash = {}, -- dungeon key -> enemies a run with every boss down killed (DungeonRun.lua)
	dungeonHistory = {}, -- the runs that ended, newest first (DungeonRun.lua)
	mapButtons = true, -- zoom in, zoom out and center buttons
	mapFollow = true, -- zoomed in, the view follows the character
	mapOpenZoom = true, -- opened on the map you are in: at the zoom it was closed at there, around you
	mapLastZoom = 1, -- ...that zoom (OwnMap.lua)
	mapResize = true, -- grip in the window's bottom right corner
	mapExtraW = 0, -- what the grip added to the game's width (the height follows: the map keeps its shape)
	ownMap = true, -- our own map drawn over the game's (OwnMap.lua)
	questAreas = true, -- areas of the quests in progress on our own map and minimap (QuestAreas.lua)
	questAreaAlpha = 0.45, -- strength of their fill
	questAreaInside = true, -- the area you stand in drawn stronger (QuestAreas.lua)
	questAreaInsideSound = false, -- ...and a sound on the way in
	ownMapButton = true, -- its on/off button by the zoom buttons
	mapFilterButton = true, -- the button with the menu of what the map shows (MapFilter.lua)
	markersShown = true, -- markers of your own (Markers.lua)
	markers = {}, -- {m = mapID, x, y, i = icon number, n = name}, shared by the account's characters
	markersScope = "account", -- "account": the list above for every character; "character": each its own (charDefaults.markers)
	-- minimap
	miniSquare = true,
	miniCompass = true, -- N, E, S and W inside the square map's edges
	miniScale = 1,
	miniPinScale = 0.8, -- the pins on the minimap, apart from the world map's (pinScale)
	miniPinAlpha = 1, -- ...and their opacity
	miniClutter = false, -- tracking, calendar, clock and addon menu only with the mouse over
	miniButtons = true, -- addon buttons in a drawer
	miniWheel = true, -- mouse wheel zoom (zoom buttons hidden)
	miniZoomReset = 15, -- seconds before the zoom goes back; 0: never
	miniTracking = true, -- right-click: tracking menu
	miniOwnFlights = true, -- the game's flight master tracking off: ours are drawn (no old icon under them)
	miniOwnServices = true, -- town services in our icons (Services.lua), the game's tracking of them off
	miniPins = true, -- the world map's pins nearby
	miniPing = true, -- who pinged
	-- town services on the world map (Services.lua), by kind
	mapServices = true,
	svc_innkeeper = true, svc_banker = true, svc_auctioneer = true, svc_mailbox = true,
	svc_classtrainer = true, svc_professiontrainer = true, svc_stablemaster = true, svc_battlemaster = true,
	svc_repair = false, svc_food = false, svc_reagents = false,
	ownMinimap = true, -- our own minimap drawn over the game's (OwnMinimap.lua)
	ownMinimapTracking = true, -- ...the game's back while a tracking spell (herbs, minerals...) is on
	flightTimer = true, -- the banner while flying and the flight time on the flight map (FlightTimer.lua)
	flightLearned = {}, -- "fromNode:toNode" -> seconds of the last flight made there (any character)
	flightPositions = {}, -- the banner's place
	flightList = true, -- the destinations beside the flight map (FlightList.lua)
	flightFavorites = {}, -- flight point name -> true: listed first (any character)
	worldMarker = true, -- the waypoint marked in the 3D world (WorldMarker.lua)
}

ns.charDefaults = {
	flights = {}, -- taxi nodeID -> true: known by this character
	flightMaps = {}, -- continent mapID -> true: known nodes were read there
	markers = {}, -- this character's own markers (markersScope "character"), as the account's
	-- (also, not defaulted: miniFlightsTurnedOff; miniServices = {kind -> wanted on/off}, while
	-- the game's town services tracking is off for ours, Minimap\Zoom.lua)
}

-- Settings no longer used (features removed or changed) and the marks of one-time changes
-- of old versions, now in the defaults: dropped from the saved file.
local OBSOLETE = {
	"questAreaColor", "questAreaByLevel", "miniZone", "mapExtraH",
	"coordsMinimapChecked", "coordsMapChecked", "miniClutterChecked", "turninsPendingReset",
	"mapZoom", -- (the zoom is our own map's now: always on there)
}

-- One-time changes to saved settings, in order: db.version is the last one applied.
local MIGRATIONS = {
	-- 1: the map's coordinates on (they were off on the belief that the game showed them; it does not)
	function(db) db.coordsMap = true end,
	-- 2: the town services' option is the whole minimap's now (also the game's, indoors)
	function(db)
		if db.ownMinimapServices ~= nil then db.miniOwnServices = db.ownMinimapServices end
		db.ownMinimapServices = nil
	end,
}

local function Migrate(db)
	for _, key in ipairs(OBSOLETE) do
		db[key] = nil
	end
	local version = tonumber(db.version) or 0
	for i = version + 1, #MIGRATIONS do
		MIGRATIONS[i](db)
	end
	db.version = #MIGRATIONS
end

-- After the core opened the saved data (Core/Data.lua registers its handler first).
ns:OnLoad(function()
	local db, char = F:DomainData("map")
	Migrate(db)
	F.MergeDefaults(db, ns.defaults)
	F.MergeDefaults(char, ns.charDefaults)
	ns.db, ns.char = db, char
	ns:Fire("Loaded")
end)

ns:RegisterEvent("PLAYER_LOGIN", function()
	ns:Fire("Login")
end)


--[[ Map helpers ]]--

-- English names from the data, translated when a translation exists.
function ns.Name(english)
	return ns.names and ns.names[english] or english
end

function ns.MapName(mapID)
	local info = mapID and C_Map.GetMapInfo(mapID)
	return info and info.name
end

-- World rectangle of a map, to turn the player's world position into map
-- coordinates without the table C_Map.GetPlayerMapPosition creates each call.
local rects = {}

local function MapRect(mapID)
	local rect = rects[mapID]
	if rect == nil then
		rect = false
		local continent, topLeft = C_Map.GetWorldPosFromMapPos(mapID, CreateVector2D(0, 0))
		local _, bottomRight = C_Map.GetWorldPosFromMapPos(mapID, CreateVector2D(1, 1))
		if topLeft and bottomRight and bottomRight.x ~= topLeft.x and bottomRight.y ~= topLeft.y then
			rect = {topLeft.x, topLeft.y, bottomRight.x - topLeft.x, bottomRight.y - topLeft.y, continent}
		end
		rects[mapID] = rect
	end
	return rect or nil
end

-- {left x, top y, width, height, continent} in world yards (world x grows to the north,
-- world y to the west: a map's x runs along the world's y).
ns.MapRect = MapRect

local function ReadCursor()
	local own = ns.OwnMap
	if own and own:IsActive() then
		return own:Cursor()
	end
	local scroll = WorldMapFrame and WorldMapFrame.ScrollContainer
	if scroll and scroll:IsMouseOver() and scroll.GetNormalizedCursorPosition then
		return scroll:GetNormalizedCursorPosition()
	end
end

-- The cursor on the shown world map (0-1): our own map's while it is on, else the game's;
-- nil when the cursor is not over the map. Read once a frame (GetTime is the frame's): our map's
-- hover, the coordinates and the zone's levels look at it on the same frames (ns.MapTick). fresh:
-- read now (a click: our map may have moved since, in the same frame).
local cursorAt, cursorX, cursorY
function ns.MapCursor(fresh)
	local now = GetTime()
	if fresh or now ~= cursorAt then
		cursorAt = now
		cursorX, cursorY = ReadCursor()
	end
	return cursorX, cursorY
end

-- The tick a map line is on, every few seconds (every): the same on the same frames for all of them
-- (our map's hover, the coordinates, the zone's levels), so the cursor is read once for them.
function ns.MapTick(every)
	return math.floor(GetTime() / every)
end

local CONTINENT = ns.MAP_CONTINENT
local mapTypes, continentsOf = {}, {}

local function MapType(mapID)
	local mapType = mapTypes[mapID]
	if mapType == nil then
		local info = C_Map.GetMapInfo(mapID)
		mapType = info and info.mapType or false
		mapTypes[mapID] = mapType
	end
	return mapType
end

-- The continents shown on a world map, worked out once.
local function Continents(mapID)
	local list = continentsOf[mapID]
	if not list then
		list = {}
		local ok, children = pcall(C_Map.GetMapChildrenInfo, mapID, CONTINENT, true)
		for _, child in ipairs(ok and children or {}) do
			list[#list + 1] = child.mapID
		end
		continentsOf[mapID] = list
	end
	return list
end

local function PositionOn(mapID, unit)
	local rect = MapRect(mapID)
	if not rect then return end
	local worldX, worldY, _, instance = UnitPosition(unit or "player")
	if not worldX or issecretvalue(worldX) or issecretvalue(worldY) then return end
	if rect[5] and instance and not issecretvalue(instance) and rect[5] ~= instance then return end
	local x, y = (worldY - rect[2]) / rect[4], (worldX - rect[1]) / rect[3]
	if x < 0 or x > 1 or y < 0 or y > 1 then return end
	return x, y
end

-- Player position on a map (0-1), or nil (instances, other continent, hidden).
-- unit: another unit of the group (default the player).
-- The world map (Azeroth) holds no world coordinates of its own (they came out in the
-- middle of the sea): the spot on the unit's continent is carried onto it.
function ns.PlayerPosition(mapID, unit)
	if not mapID then return end
	local mapType = MapType(mapID)
	if mapType and mapType < CONTINENT then
		for _, continentID in ipairs(Continents(mapID)) do
			local x, y = PositionOn(continentID, unit)
			if x then return ns.OnAncestor(continentID, mapID, x, y) end
		end
		return
	end
	return PositionOn(mapID, unit)
end

-- Where a child map sits on an ancestor map: left, right, top, bottom (0-1).
local childRects = {}

local function RectOnMap(childID, mapID)
	local ok, left, right, top, bottom = pcall(C_Map.GetMapRectOnMap, childID, mapID)
	if ok and left and right and top and bottom and right > left and bottom > top then
		return left, right, top, bottom
	end
end

-- The game's rectangle, or (when it has none for that pair, as MapUtils does) the child's
-- rectangle on each parent in turn up to the ancestor.
local function ProjectRect(childID, mapID)
	local left, right, top, bottom = 0, 1, 0, 1
	local visited = {}
	while childID ~= mapID do
		if visited[childID] then return end
		visited[childID] = true
		local minX, maxX, minY, maxY = RectOnMap(childID, mapID)
		local nextID = mapID
		if not minX then
			local info = C_Map.GetMapInfo(childID)
			nextID = info and info.parentMapID
			if not nextID or nextID == 0 then return end
			minX, maxX, minY, maxY = RectOnMap(childID, nextID)
			if not minX then return end
		end
		left, right = minX + left * (maxX - minX), minX + right * (maxX - minX)
		top, bottom = minY + top * (maxY - minY), minY + bottom * (maxY - minY)
		childID = nextID
	end
	return {left, right, top, bottom}
end

function ns.ChildRect(childID, mapID)
	local key = childID * 100000 + mapID
	local rect = childRects[key]
	if rect == nil then
		rect = ProjectRect(childID, mapID) or false
		childRects[key] = rect
	end
	return rect or nil
end

-- x, y (0-1) of a child map carried onto an ancestor map through the child's rectangle there (ChildRect).
function ns.OnRect(rect, x, y)
	return rect[1] + x * (rect[2] - rect[1]), rect[3] + y * (rect[4] - rect[3])
end

-- x, y (0-1) on a child map, on an ancestor map; nil when the child has no place there.
function ns.OnAncestor(childID, mapID, x, y)
	local rect = ns.ChildRect(childID, mapID)
	if rect then return ns.OnRect(rect, x, y) end
end

-- The continent a map lies on: the map itself for a continent (and for the world, above them), or nil.
function ns.ContinentOf(mapID)
	local info = mapID and C_Map.GetMapInfo(mapID)
	while info and info.mapType and info.mapType > CONTINENT and info.parentMapID and info.parentMapID > 0 do
		info = C_Map.GetMapInfo(info.parentMapID)
	end
	return info and info.mapID
end

-- Our code never changes the game's map. A map set by an addon is marked as the addon's for
-- the rest of the session (every reading of it by the game is), and each pin the game takes
-- reads it: in combat their protected setup is then blocked (ADDON_ACTION_BLOCKED,
-- "SetPassThroughButtons"), even long after. So our own map (OwnMap.lua) moves between maps
-- by itself, and the game's changes only by the game's own doing (opening, its navigation
-- bar, its clicks), which our map follows.

-- The map on screen: our own map's, or the game's.
function ns.ShownMapID()
	local own = ns.OwnMap
	if own and own:IsActive() then
		return own:MapID()
	end
	return WorldMapFrame and WorldMapFrame:GetMapID()
end

-- Opens a map from our code: on our own map only (false on the game's).
function ns.ShowMap(mapID)
	local own = ns.OwnMap
	if mapID and own and own:IsActive() then
		own:ShowMap(mapID)
		return true
	end
	return false
end

function ns.ShowParentMap()
	local mapID = ns.ShownMapID()
	local info = mapID and C_Map.GetMapInfo(mapID)
	local parent = info and info.parentMapID
	if type(parent) == "number" and parent > 0 then
		return ns.ShowMap(parent)
	end
	return false
end

-- Opens the world map on a map, from a click in one of our windows (the Gathering tab; the bestiary
-- as F.Map.OpenMapAt): the game's map opened as the game opens it (OpenWorldMap with no map: on the
-- map you are in, the game sets it itself) and ours moved to the one asked for at the next frame
-- (ShowMap; the game's own map, never moved by us, stays on yours). Never in a fight: asked in one,
-- it says so and opens after it (as the dungeon panel's boss click, DungeonTracker.lua).
function ns.OpenMapAt(mapID)
	local function open()
		if not (WorldMapFrame and WorldMapFrame:IsShown()) and OpenWorldMap then OpenWorldMap() end
		C_Timer.After(0, function() ns.ShowMap(mapID) end)
	end
	if F:InCombat() then ns:Print(F.L.MAP_OPEN_COMBAT) end
	F:RunOutOfCombat("Map.OpenMapAt", open)
end

-- The see-through cards on the world map (the name under the cursor at the top; the coordinates, the
-- zone's levels and other addons' markers line at the bottom): one look, the window's dark at one
-- strength and the soft gold rim. CARD: their strength and measures (a line's height, the padding,
-- the gap between two cards and between two lines of one).
local T = F.Theme
ns.CARD = {alpha = 0.85, height = T.size.controlSmall, padX = T.space.md, padY = T.space.xs, gap = T.space.xs,
	lineGap = T.space.xs / 2}

-- The card on one of our frames; returns its fill and rim.
function ns.MapCard(frame)
	local fill, rim = T.Skin.Panel(frame, {fill = "window", rim = "rimSoft"})
	fill:SetVertexColor(T.RGBA("window", ns.CARD.alpha))
	return fill, rim
end

-- A line of a pin's tooltip in a theme colour (r, g, b alone: the token's alpha would be taken for wrap).
function ns.TipLine(text, color, wrap)
	local r, g, b = T.RGBA(color)
	GameTooltip:AddLine(text, r, g, b, wrap)
end

-- The quest the game tracks (its super tracking), or nil.
function ns.SuperTrackedQuest()
	local questID = C_SuperTrack and C_SuperTrack.GetSuperTrackedQuestID and C_SuperTrack.GetSuperTrackedQuestID()
	if type(questID) == "number" and not issecretvalue(questID) and questID > 0 then
		return questID
	end
end

-- The level of a quest of the log (as the log shows it), or nil.
function ns.LogQuestLevel(questID)
	local index = C_QuestLog.GetLogIndexForQuestID(questID)
	local info = index and C_QuestLog.GetInfo(index)
	local level = info and (info.difficultyLevel or info.level)
	if type(level) == "number" and not issecretvalue(level) and level > 0 then
		return level
	end
end

-- A quest's title as the quest log shows it: "[31] Title" in the color of its difficulty
-- (the title alone when its level is not known).
function ns.QuestTitleText(title, level)
	if type(level) ~= "number" or level <= 0 then return title end
	local color = GetQuestDifficultyColor(level)
	return ("|cff%02x%02x%02x[%d] %s|r"):format(math.floor(color.r * 255 + 0.5),
		math.floor(color.g * 255 + 0.5), math.floor(color.b * 255 + 0.5), level, title)
end

-- Whether one of the game's points of interest is a town or a city: by the name of its art,
-- or (the old art, Interface\Minimap\POIIcons, has no names) by its place in that image.
local TOWN_INDEXES = {
	[5] = true, -- capitals (Orgrimmar, Darnassus, Thunder Bluff... on the continents)
}

function ns.IsTownPOI(info)
	local atlas = info and info.atlasName
	if type(atlas) == "string" and not issecretvalue(atlas) then
		local lower = atlas:lower()
		if lower:find("town", 1, true) or lower:find("city", 1, true) or lower:find("capital", 1, true) then
			return true
		end
	end
	local index = info and info.textureIndex
	return type(index) == "number" and not issecretvalue(index) and TOWN_INDEXES[index] or false
end

-- The mark of a group member on the maps: a smooth white disc with a dark ring, as on
-- retail, tinted with the member's class color (tools/make_party_dot.py).
ns.PARTY_ICON = ns.PIN_MEDIA .. "party_dot"

-- A texture that moves smoothly: kept off the pixel grid, so a mark that follows the
-- terrain (which moves by fractions of a pixel) does not jump from one pixel to the next.
function ns.NoSnap(texture)
	if texture and texture.SetSnapToPixelGrid then
		texture:SetSnapToPixelGrid(false)
		texture:SetTexelSnappingBias(0)
	end
	return texture
end

-- Level range text colored like quest difficulty for the character ("(40-50)"; bare: "40-50").
function ns.LevelText(minLevel, maxLevel, bare)
	if not minLevel or minLevel <= 0 then return "" end
	maxLevel = (maxLevel and maxLevel >= minLevel) and maxLevel or minLevel
	local level = UnitLevel("player")
	local color
	if level < minLevel then
		color = GetQuestDifficultyColor(minLevel)
	elseif level > maxLevel then
		color = GetQuestDifficultyColor(maxLevel - 2)
	else
		color = QuestDifficultyColors and QuestDifficultyColors.difficult or GetQuestDifficultyColor(level + 3)
	end
	local range = maxLevel > minLevel and ("%d-%d"):format(minLevel, maxLevel) or tostring(minLevel)
	return ("|cff%02x%02x%02x" .. (bare and "%s" or "(%s)") .. "|r"):format(color.r * 255, color.g * 255, color.b * 255, range)
end


--[[ Slash commands ]]--

local function ParseWay(text)
	-- "45.2 33.1", "45.2,33.1" or "45,2 33,1" (decimal comma), with an optional map ID first
	-- (a whole number over 100: coordinates are 0-100); what comes after them is ignored
	-- a comma followed by a space separates ("45,2, 33,1"); then, when the numbers are
	-- separated by spaces, a comma between digits is a decimal comma ("45,2 33,1", "45,5 33");
	-- otherwise it separates them ("45,33" or "45.2,33.1")
	text = text:gsub(",%s+", " ")
	if text:find("%d%s+%d") then
		text = text:gsub("(%d),(%d)", "%1.%2")
	else
		text = text:gsub(",", " ")
	end
	local numbers = {}
	for value in text:gmatch("%d+%.?%d*") do
		numbers[#numbers + 1] = value
	end
	local mapID
	if #numbers >= 3 and not numbers[1]:find(".", 1, true) and tonumber(numbers[1]) > 100 then
		mapID = tonumber(table.remove(numbers, 1))
	end
	local x, y = tonumber(numbers[1]), tonumber(numbers[2])
	if not (x and y) then return end
	return mapID or C_Map.GetBestMapForUnit("player"), x / 100, y / 100
end

local function Way(text)
	if text:match("^%s*$") or text:lower():match("^%s*clear") then
		ns:ClearWaypoint()
		return
	end
	local mapID, x, y = ParseWay(text)
	if not (mapID and x and y and x >= 0 and x <= 1 and y >= 0 and y <= 1) then
		ns:Print(ns.L.WAY_USAGE)
		return
	end
	-- the text beside the numbers names the place, shown by the marker in the world: after them
	-- ("/way 45 33 Copper vein"), or before them ("/way Copper vein 45 33")
	local name
	if text:match("^%s*%d") then
		name = text:match("^[%s%d%.,]*(.-)%s*$")
	else
		name = text:match("^%s*(.-)[%s%d%.,]*$")
	end
	if ns:SetWaypoint(mapID, x, y, name ~= "" and name or nil) then
		ns:Print(ns.L.WAY_SET:format(ns.MapName(mapID) or mapID, x * 100, y * 100))
	else
		ns:Print(ns.L.WAY_INVALID)
	end
end

-- /foui map [command]
ns:RegisterCommand("map", function(msg)
	local cmd, rest = msg:match("^%s*(%S*)%s*(.-)%s*$")
	cmd = cmd:lower()
	if cmd == "way" then
		Way(rest)
	elseif cmd == "raros" or cmd == "rares" then
		ns.Rares:Report(rest)
	elseif cmd == "quadros" or cmd == "frames" then
		ns.Minimap.Dump()
	elseif cmd == "mapa" or cmd == "map" then
		ns.OwnMap:Toggle()
	elseif cmd == "minimapa" or cmd == "minimap" then
		ns.OwnMinimap:Toggle()
	elseif cmd == "botoes" or cmd == "buttons" then
		ns.MapZoom:DumpButtons()
	elseif cmd == "masmorra" or cmd == "dungeon" then
		ns.DungeonTracker:Show()
	elseif cmd == "coleta" or cmd == "gather" then
		ns.Gathering:Report(rest)
	elseif cmd == "historico" or cmd == "history" then
		ns.DungeonTracker:OpenHistory(rest ~= "" and rest or nil)
	elseif cmd == "raio" or cmd == "radius" then
		ns.Minimap.ReportRadius()
	elseif cmd == "destino" or cmd == "destination" then
		ns.WorldMarker:Report()
	elseif cmd == "areas" then
		ns.QuestAreas:Report(rest)
	elseif cmd == "pinos" or cmd == "pins" then
		ns.Pins:DumpUnderCursor(rest == "todos" or rest == "all")
	elseif cmd == "" or cmd == "config" or cmd == "options" then
		ns:OpenSettings()
	else
		ns:Print(ns.L.HELP)
	end
end, F.L.CMD_MAP)

-- /way is TomTom's; take it only when no other addon has it.
ns:On("Login", function()
	if not SlashCmdList.TOMTOM_WAY and not C_AddOns.IsAddOnLoaded("TomTom") then
		SLASH_FOREVERMAPWAY1 = "/way"
		SlashCmdList.FOREVERMAPWAY = Way
	end
end)

