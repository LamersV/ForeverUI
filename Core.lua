--[[
	ForeverMap: core

	One event frame, a small message bus between the files, saved settings,
	map helpers shared by the pins and the coordinates, and slash commands.
--]]

local ADDON, ns = ...

ns.name = "ForeverMap"
ns.title = "|cff4fc3f7Forever|rMap"
ns.version = C_AddOns.GetAddOnMetadata(ADDON, "Version") or "dev"

local issecretvalue = issecretvalue or function() return false end
ns.issecret = issecretvalue

-- Zooming and dragging our own map (OwnMap.lua; the game's map is not zoomed by us, MapZoom.lua).
ns.ZOOM_STEP = 1.35 -- zoom of each wheel notch or button click
ns.CENTER_ZOOM = 2 -- the center button zooms in this far when the map is whole
ns.FOLLOW_EVERY = 0.1 -- seconds between follow checks
ns.DRAG_PIXELS = 4 -- a press that moves farther is a drag, not a click (it stops following)

-- Our painted pin icons (tools\import_icon_sheets.py).
ns.PIN_MEDIA = "Interface\\AddOns\\ForeverMap\\Media\\Pins\\"


--[[ Events and messages ]]--

local eventFrame = CreateFrame("Frame")
local handlers = {}

-- Each handler on its own: one failing (an error in one file) leaves the others running.
eventFrame:SetScript("OnEvent", function(_, event, ...)
	local list = handlers[event]
	for i = 1, #list do
		local ok, err = pcall(list[i], event, ...)
		if not ok then
			geterrorhandler()(err)
		end
	end
end)

-- Some events may not exist in this client: those are skipped quietly.
function ns:RegisterEvent(event, func)
	local list = handlers[event]
	if not list then
		if not pcall(eventFrame.RegisterEvent, eventFrame, event) then return end
		list = {}
		handlers[event] = list
	end
	list[#list + 1] = func
end

local listeners = {}

function ns:On(message, func)
	listeners[message] = listeners[message] or {}
	table.insert(listeners[message], func)
end

function ns:Fire(message, ...)
	local list = listeners[message]
	if not list then return end
	for i = 1, #list do
		local ok, err = pcall(list[i], ...)
		if not ok then
			geterrorhandler()(err)
		end
	end
end

-- Runs func after `delay` seconds; repeated calls with the same key restart the wait.
-- One frame checks the deadlines and is shown only while something waits: no timer per call.
do
	local due, funcs, ready = {}, {}, {}
	local frame = CreateFrame("Frame")
	frame:Hide()
	frame:SetScript("OnUpdate", function(self)
		local now = GetTime()
		local count = 0
		for key, time in pairs(due) do
			if now >= time then
				count = count + 1
				ready[count] = key
			end
		end
		for i = 1, count do
			local key = ready[i]
			ready[i] = nil
			local func = funcs[key]
			due[key], funcs[key] = nil, nil
			local ok, err = pcall(func)
			if not ok then
				geterrorhandler()(err)
			end
		end
		if next(due) == nil then
			self:Hide()
		end
	end)

	function ns:Defer(key, func, delay)
		due[key] = GetTime() + (delay or 0)
		funcs[key] = func
		frame:Show()
	end
end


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
	pinScale = 1,
	coordsMap = false, -- the game writes the player's and the cursor's in the map's corner
	zoneLevels = true, -- level range of the zone under the cursor on the world map
	coordsMinimap = false, -- the game writes them under the minimap
	fade = true, -- world map fades while moving
	fadeAlpha = 0.5,
	scale = 1, -- windowed world map (when ForeverHub does not move it)
	mapMaxZoom = 4, -- times the whole map
	mapButtons = true, -- zoom in, zoom out and center buttons
	mapFollow = true, -- zoomed in, the view follows the character
	mapResize = true, -- grip in the window's bottom right corner
	mapExtraW = 0, -- what the grip added to the game's width (the height follows: the map keeps its shape)
	ownMap = true, -- our own map drawn over the game's (OwnMap.lua)
	questAreas = true, -- areas of the quests in progress on our own map and minimap (QuestAreas.lua)
	questAreaAlpha = 0.45, -- strength of their fill
	ownMapButton = true, -- its on/off button by the zoom buttons
	mapFilterButton = true, -- the button with the menu of what the map shows (MapFilter.lua)
	markersShown = true, -- markers of your own (Markers.lua)
	markers = {}, -- {m = mapID, x, y, i = icon number, n = name}, shared by the account's characters
	-- minimap
	miniSquare = true,
	miniScale = 1,
	miniPinScale = 0.8, -- the pins on the minimap, apart from the world map's (pinScale)
	miniClutter = false, -- tracking, calendar, clock and addon menu only with the mouse over
	miniButtons = true, -- addon buttons in a drawer
	miniWheel = true, -- mouse wheel zoom (zoom buttons hidden)
	miniZoomReset = 15, -- seconds before the zoom goes back; 0: never
	miniTracking = true, -- right-click: tracking menu
	miniOwnFlights = true, -- the game's flight master tracking off: ours are drawn (no old icon under them)
	miniPins = true, -- the world map's pins nearby
	miniPing = true, -- who pinged
	-- town services on the world map (Services.lua), by kind
	mapServices = true,
	svc_innkeeper = true, svc_banker = true, svc_auctioneer = true, svc_mailbox = true,
	svc_classtrainer = true, svc_professiontrainer = true, svc_stablemaster = true, svc_battlemaster = true,
	svc_repair = false, svc_food = false, svc_reagents = false,
	ownMinimap = true, -- our own minimap drawn over the game's (OwnMinimap.lua)
	ownMinimapServices = true, -- ...with the town services the game drew (Services.lua)
	ownMinimapTracking = true, -- ...the game's back while a tracking spell (herbs, minerals...) is on
}

ns.charDefaults = {
	flights = {}, -- taxi nodeID -> true: known by this character
	flightMaps = {}, -- continent mapID -> true: known nodes were read there
}

local function Merge(target, defaults)
	for key, value in pairs(defaults) do
		if type(value) == "table" then
			if type(target[key]) ~= "table" then
				target[key] = {}
			end
			Merge(target[key], value)
		elseif target[key] == nil then
			target[key] = value
		end
	end
end

-- Settings no longer used (features removed or changed) and the marks of one-time changes
-- of old versions, now in the defaults: dropped from the saved file.
local OBSOLETE = {
	"questAreaColor", "questAreaByLevel", "miniZone", "mapExtraH",
	"coordsMinimapChecked", "coordsMapChecked", "miniClutterChecked", "turninsPendingReset",
	"mapZoom", -- (the zoom is our own map's now: always on there)
}

-- One-time changes to saved settings, in order: db.version is the last one applied.
local MIGRATIONS = {}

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

ns:RegisterEvent("ADDON_LOADED", function(_, name)
	if name ~= ADDON then return end
	ForeverMapDB = type(ForeverMapDB) == "table" and ForeverMapDB or {}
	ForeverMapCharDB = type(ForeverMapCharDB) == "table" and ForeverMapCharDB or {}
	Migrate(ForeverMapDB)
	Merge(ForeverMapDB, ns.defaults)
	Merge(ForeverMapCharDB, ns.charDefaults)
	ns.db, ns.char = ForeverMapDB, ForeverMapCharDB
	ns:Fire("Loaded")
end)

ns:RegisterEvent("PLAYER_LOGIN", function()
	ns:Fire("Login")
end)

function ns:Print(...)
	print(ns.title .. ":", ...)
end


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

-- The cursor on the shown world map (0-1): our own map's while it is on, else the game's;
-- nil when the cursor is not over the map.
function ns.MapCursor()
	local own = ns.OwnMap
	if own and own:IsActive() then
		return own:Cursor()
	end
	local scroll = WorldMapFrame and WorldMapFrame.ScrollContainer
	if scroll and scroll:IsMouseOver() and scroll.GetNormalizedCursorPosition then
		return scroll:GetNormalizedCursorPosition()
	end
end

local CONTINENT = Enum.UIMapType and Enum.UIMapType.Continent or 2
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
			if x then
				local rect = ns.ChildRect(continentID, mapID) -- left, right, top, bottom
				if not rect then return end
				return rect[1] + x * (rect[2] - rect[1]), rect[3] + y * (rect[4] - rect[3])
			end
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

-- The quest the game tracks (its super tracking), or nil.
function ns.SuperTrackedQuest()
	local questID = C_SuperTrack and C_SuperTrack.GetSuperTrackedQuestID and C_SuperTrack.GetSuperTrackedQuestID()
	if type(questID) == "number" and not issecretvalue(questID) and questID > 0 then
		return questID
	end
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

-- Level range text colored like quest difficulty for the character.
function ns.LevelText(minLevel, maxLevel)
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
	return ("|cff%02x%02x%02x(%s)|r"):format(color.r * 255, color.g * 255, color.b * 255, range)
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
	if ns:SetWaypoint(mapID, x, y) then
		ns:Print(ns.L.WAY_SET:format(ns.MapName(mapID) or mapID, x * 100, y * 100))
	else
		ns:Print(ns.L.WAY_INVALID)
	end
end

SLASH_FOREVERMAP1 = "/fmap"
SLASH_FOREVERMAP2 = "/forevermap"
SlashCmdList.FOREVERMAP = function(msg)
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
	elseif cmd == "pinos" or cmd == "pins" then
		ns.Pins:DumpUnderCursor(rest == "todos" or rest == "all")
	elseif cmd == "" or cmd == "config" or cmd == "options" then
		ns:OpenSettings()
	else
		ns:Print(ns.L.HELP)
	end
end

-- /way is TomTom's; take it only when no other addon has it.
ns:On("Login", function()
	if not SlashCmdList.TOMTOM_WAY and not C_AddOns.IsAddOnLoaded("TomTom") then
		SLASH_FOREVERMAPWAY1 = "/way"
		SlashCmdList.FOREVERMAPWAY = Way
	end
end)


--[[ Addon compartment ]]--

function ForeverMap_OnCompartmentClick()
	ns:OpenSettings()
end
