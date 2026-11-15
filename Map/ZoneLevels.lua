--[[
	ForeverMap: level range of the zones on the world map.

	A line at the bottom of the map, above the coordinates: the zone under the cursor
	(on a continent) or the zone being shown, with its level range in the colors of
	quest difficulty for the character. The game's own ranges are used when it has
	them; otherwise the usual ranges of the original zones below.
--]]

local _, F = ...
local ns = F.Map

local ZoneLevels = {}
ns.ZoneLevels = ZoneLevels

-- uiMapID -> {min, max}; capitals and Moonglade have none.
local LEVELS = {
	[1411] = {1, 10}, -- Durotar
	[1412] = {1, 10}, -- Mulgore
	[1413] = {10, 25}, -- The Barrens
	[1416] = {30, 40}, -- Alterac Mountains
	[1417] = {30, 40}, -- Arathi Highlands
	[1418] = {35, 45}, -- Badlands
	[1419] = {45, 55}, -- Blasted Lands
	[1420] = {1, 10}, -- Tirisfal Glades
	[1421] = {10, 20}, -- Silverpine Forest
	[1422] = {51, 58}, -- Western Plaguelands
	[1423] = {53, 60}, -- Eastern Plaguelands
	[1424] = {20, 30}, -- Hillsbrad Foothills
	[1425] = {40, 50}, -- The Hinterlands
	[1426] = {1, 10}, -- Dun Morogh
	[1427] = {43, 50}, -- Searing Gorge
	[1428] = {50, 58}, -- Burning Steppes
	[1429] = {1, 10}, -- Elwynn Forest
	[1430] = {55, 60}, -- Deadwind Pass
	[1431] = {18, 30}, -- Duskwood
	[1432] = {10, 20}, -- Loch Modan
	[1433] = {15, 25}, -- Redridge Mountains
	[1434] = {30, 45}, -- Stranglethorn Vale
	[1435] = {35, 45}, -- Swamp of Sorrows
	[1436] = {10, 20}, -- Westfall
	[1437] = {20, 30}, -- Wetlands
	[1438] = {1, 10}, -- Teldrassil
	[1439] = {10, 20}, -- Darkshore
	[1440] = {18, 30}, -- Ashenvale
	[1441] = {25, 35}, -- Thousand Needles
	[1442] = {15, 27}, -- Stonetalon Mountains
	[1443] = {30, 40}, -- Desolace
	[1444] = {40, 50}, -- Feralas
	[1445] = {35, 45}, -- Dustwallow Marsh
	[1446] = {40, 50}, -- Tanaris
	[1447] = {45, 55}, -- Azshara
	[1448] = {48, 55}, -- Felwood
	[1449] = {48, 55}, -- Un'Goro Crater
	[1451] = {55, 60}, -- Silithus
	[1452] = {55, 60}, -- Winterspring
}

local bar, text
local elapsed, lastKey = 0, nil

-- The game's range when it has one, else the table's.
local levelCache = {} -- mapID -> {low, high} or false: a map's range never changes

local function ReadLevels(mapID)
	if C_Map.GetMapLevels then
		local ok, low, high = pcall(C_Map.GetMapLevels, mapID)
		if ok and type(low) == "number" and low > 0 then
			return low, high
		end
	end
	local range = LEVELS[mapID]
	if range then
		return range[1], range[2]
	end
end

local function Levels(mapID)
	local cached = levelCache[mapID]
	if cached == nil then
		local low, high = ReadLevels(mapID)
		cached = low and {low, high} or false
		levelCache[mapID] = cached
	end
	if cached then
		return cached[1], cached[2]
	end
end

-- The zone under the cursor when it is a different map (a continent shows its zones),
-- else the map being shown.
-- The last answer, kept while the cursor stays on the same spot of the same map.
local lastMap, lastX, lastY, lastID, lastName

local function Target()
	local mapID = ns.ShownMapID()
	if not mapID then return end
	local x, y = ns.MapCursor()
	-- a hundredth of the map is far below any zone's size
	x, y = x and y and math.floor(x * 100), x and y and math.floor(y * 100)
	if mapID == lastMap and x == lastX and y == lastY then
		return lastID, lastName
	end
	lastMap, lastX, lastY = mapID, x, y
	lastID, lastName = mapID, ns.MapName(mapID)
	if x and x >= 0 and x <= 100 and y >= 0 and y <= 100 then
		local info = C_Map.GetMapInfoAtPosition(mapID, x / 100, y / 100)
		if info and info.mapID and info.mapID ~= mapID and Levels(info.mapID) then
			lastID, lastName = info.mapID, info.name
		end
	end
	return lastID, lastName
end

local function Update()
	local mapID, name = Target()
	local low, high
	if mapID then
		low, high = Levels(mapID)
	end
	-- the level shifts the colors, so it is part of the key
	local key = low and (mapID .. ":" .. UnitLevel("player")) or nil
	if key == lastKey then return end
	lastKey = key
	if not low then
		bar:Hide()
		return
	end
	text:SetText(("%s  %s"):format(name or "", ns.LevelText(low, high)))
	bar:SetWidth(text:GetStringWidth() + 24)
	bar:Show()
end

local function Create()
	local scroll = WorldMapFrame.ScrollContainer
	if not scroll then return end
	local holder = CreateFrame("Frame", nil, scroll)
	holder:SetAllPoints()
	holder:SetFrameLevel(scroll:GetFrameLevel() + 500)
	holder:SetScript("OnUpdate", function(_, delta)
		elapsed = elapsed + delta
		if elapsed < 0.1 then return end
		elapsed = 0
		Update()
	end)
	ZoneLevels.holder = holder

	bar = CreateFrame("Frame", nil, holder)
	bar:SetHeight(20)
	ZoneLevels:Place()
	-- (the coordinates bar's look, Coords.lua: the two sit one above the other)
	local T = F.Theme
	T.Skin.Box(bar, "card")
	bar.fuiFill:SetVertexColor(T.RGBA("window", 0.85))
	bar.fuiRim:SetVertexColor(T.RGBA("rimSoft"))
	text = T.Text(bar, "SmallText", "OVERLAY")
	text:SetPoint("CENTER")
	bar:Hide()
end

-- Just above the coordinates when they are on, at the map's bottom edge when not.
function ZoneLevels:Place()
	if not bar then return end
	bar:ClearAllPoints()
	bar:SetPoint("BOTTOM", self.holder, "BOTTOM", 0, ns.db.coordsMap and (ns.Coords.BAR_SPACE + 2) or 2)
end

function ZoneLevels:Refresh()
	if ns.db.zoneLevels and not bar then
		Create()
	end
	if self.holder then
		self.holder:SetShown(ns.db.zoneLevels)
		lastKey = false -- (not nil: a zone without levels has the key nil and must hide the bar)
	end
end

ns:On("Login", function() ZoneLevels:Refresh() end)
