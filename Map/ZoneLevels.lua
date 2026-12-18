--[[
	ForeverMap: level range and Fishing skill of the zones on the world map.

	A line at the bottom of the map, above the coordinates: the zone under the cursor
	(on a continent or over a city) or the zone being shown, with its level range in the
	colors of quest difficulty for the character. The game's own ranges are used when it
	has them; otherwise the usual ranges of the original zones below.

	After it, the zone's Fishing skill: the minimum to fish there and the skill from which
	no fish gets away, colored by the character's skill (red: can't fish yet, yellow: fish
	get away, green: none does; gray without Fishing). Subzones with their own range go on a
	second line, by the game's names of those areas.
--]]

local _, F = ...
local ns = F.Map
local L = ns.L

F.AddStrings({
	-- settings
	ZONE_FISHING = "Fishing",
}, {
	ZONE_FISHING = "Pesca",
})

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

-- Fishing: uiMapID -> {minimum skill, skill from which no fish gets away}. The server's own
-- table (WoW Forever), given by the user on 27/11/2026; the game's files don't have it.
local T1, T2, T3, T4, T5, T6 = {1, 25}, {1, 75}, {55, 150}, {130, 225}, {205, 300}, {330, 425}
local FISHING = {
	[1426] = T1, [1411] = T1, [1429] = T1, [1412] = T1, [1438] = T1, [1420] = T1,
	[2521] = T1, -- Zephras Isle
	[1439] = T2, [1432] = T2, [1421] = T2, [1413] = T2, [1436] = T2,
	[1457] = T2, [1455] = T2, [1454] = T2, [1453] = T2, [1456] = T2, [1458] = T2, -- the capitals
	[1440] = T3, [1431] = T3, [1424] = T3, [1433] = T3, [1442] = T3, [1437] = T3,
	[1416] = T4, [1417] = T4, [1443] = T4, [1445] = T4, [1434] = T4, [1435] = T4, [1441] = T4,
	[2548] = T4, -- Riverglades
	[1447] = T5, [1448] = T5, [1444] = T5, [1425] = T5, [1450] = T5, [1446] = T5, [1449] = T5,
	[1422] = T5,
	[1428] = T6, [1430] = T6, [1423] = T6, [1451] = T6, [1452] = T6,
}

-- Subzones with a range of their own: uiMapID -> {{areaID (AreaTable), range}, ...}.
local FISHING_AREAS = {
	[1434] = {{297, T5}}, -- Jaguero Isle
	[1447] = {{1227, T6}, {1222, T6}, {3140, T6}}, -- Bay of Storms, Hetaera's Clutch, Scalebeard's Cave
	[1444] = {{1112, T6}}, -- Jademir Lake
}

local bar, text, areasText
local lastTick, lastKey = nil, nil -- (ns.MapTick: on the same frames as our map's hover and the coordinates)
local EVERY = 0.1
local CARD = ns.CARD -- the map's see-through card (Core.lua, MapCard)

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

-- A zone's level range (low, high), or nil: for our map's label under the cursor (OwnMap.lua).
ZoneLevels.Range = Levels

local function Fishing(mapID)
	return ns.db.zoneFishing and FISHING[mapID] or nil
end

local function HasInfo(mapID)
	return Levels(mapID) ~= nil or Fishing(mapID) ~= nil
end

--[[ The character's Fishing skill ]]--

local FISHING_LINE, FISHING_SPELL = 356, 7620
local fishingSkill -- nil: not read yet; false: no Fishing; else the skill

local function ReadFishing()
	if GetProfessions and GetProfessionInfo then
		local index = select(4, GetProfessions()) -- archaeology is the third, Fishing the fourth
		if index then
			local _, _, rank, _, _, _, line = GetProfessionInfo(index)
			rank = F.ReadableNumber(rank)
			if line == FISHING_LINE and rank then return rank end
		end
	end
	-- this client's skills window
	if C_SkillInfo and C_SkillInfo.GetNumSkillLines and C_SkillInfo.GetSkillLineInfo then
		for index = 1, C_SkillInfo.GetNumSkillLines() do
			local info = C_SkillInfo.GetSkillLineInfo(index)
			if info and info.skillID == FISHING_LINE and not info.isHeader then
				return F.ReadableNumber(info.rank) or 0
			end
		end
	end
	-- the old skill list, by the name (the skill is named as the spell)
	if GetNumSkillLines and GetSkillLineInfo then
		local name = C_Spell.GetSpellName(FISHING_SPELL)
		for index = 1, name and GetNumSkillLines() or 0 do
			local skillName, isHeader, _, rank = GetSkillLineInfo(index)
			if skillName == name and not isHeader then
				return F.ReadableNumber(rank) or 0
			end
		end
	end
	return false
end

local function FishingSkill()
	if fishingSkill == nil then
		fishingSkill = ReadFishing()
	end
	return fishingSkill or nil
end

ns:RegisterEvent("SKILL_LINES_CHANGED", function()
	fishingSkill = nil
end)

-- "205-300" in the color of what the skill can do there.
local function FishingRange(range, skill)
	local low, high = range[1], range[2]
	local label = ("%d-%d"):format(low, high)
	local colors = QuestDifficultyColors
	if not (skill and colors) then
		return F.Theme.Paint("textMuted", label)
	end
	local color = skill < low and colors.impossible or skill < high and colors.difficult or colors.standard
	return ("|cff%02x%02x%02x%s|r"):format(color.r * 255, color.g * 255, color.b * 255, label)
end

-- The second line: the subzones by range ("Bay of Storms, Hetaera's Clutch 330-425").
local areaNames = {} -- areaID -> the game's name, or false
local function AreaName(areaID)
	local name = areaNames[areaID]
	if name == nil then
		name = C_Map.GetAreaInfo and F.ReadableText(C_Map.GetAreaInfo(areaID)) or false
		areaNames[areaID] = name
	end
	return name or nil
end

local function AreasLine(mapID, skill)
	local areas = FISHING_AREAS[mapID]
	if not areas then return end
	local parts, names, current = {}, {}, nil
	local function Flush()
		if current and #names > 0 then
			parts[#parts + 1] = F.Theme.Paint("textMuted", table.concat(names, ", ")) .. " " .. FishingRange(current, skill)
		end
		wipe(names)
	end
	for _, area in ipairs(areas) do
		if area[2] ~= current then
			Flush()
			current = area[2]
		end
		names[#names + 1] = AreaName(area[1])
	end
	Flush()
	return #parts > 0 and table.concat(parts, "   ") or nil
end

--[[ The line ]]--

-- The zone under the cursor when it is a different map (a continent shows its zones, a zone
-- its city), else the map being shown.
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
		if info and info.mapID and info.mapID ~= mapID and HasInfo(info.mapID) then
			lastID, lastName = info.mapID, info.name
		end
	end
	return lastID, lastName
end

local function Update()
	local mapID, name = Target()
	local low, high, fishing
	if mapID then
		low, high = Levels(mapID)
		fishing = Fishing(mapID)
	end
	local skill = fishing and FishingSkill()
	-- the level and the skill shift the colors, so they are part of the key
	local key = (low or fishing) and (mapID .. ":" .. UnitLevel("player") .. ":" .. tostring(skill)) or nil
	if key == lastKey then return end
	lastKey = key
	if not key then
		bar:Hide()
		ns:Fire("MapLinesChanged") -- (what sits above the line moves down: OwnMap.lua)
		return
	end
	local line = name or ""
	if low then
		line = line .. "  " .. ns.LevelText(low, high)
	end
	if fishing then
		line = line .. "  " .. F.Theme.Paint("textMuted", L.ZONE_FISHING) .. " " .. FishingRange(fishing, skill)
	end
	text:SetText(line)
	local areas = fishing and AreasLine(mapID, skill)
	areasText:SetText(areas or "")
	areasText:SetShown(areas ~= nil)
	local width = text:GetStringWidth()
	if areas then
		width = math.max(width, areasText:GetStringWidth())
	end
	-- (a line of the card's height; the subzones' line under it)
	bar:SetSize(width + 2 * CARD.padX, CARD.height + (areas and areasText:GetStringHeight() + CARD.lineGap or 0))
	bar:Show()
	ns:Fire("MapLinesChanged") -- (what sits above the line moves: OwnMap.lua)
end

local function Create()
	local scroll = WorldMapFrame.ScrollContainer
	if not scroll then return end
	local holder = CreateFrame("Frame", nil, scroll)
	holder:SetAllPoints()
	holder:SetFrameLevel(scroll:GetFrameLevel() + 500)
	holder:SetScript("OnUpdate", function()
		local tick = ns.MapTick(EVERY)
		if tick == lastTick then return end
		lastTick = tick
		Update()
	end)
	ZoneLevels.holder = holder

	bar = CreateFrame("Frame", nil, holder)
	bar:SetHeight(CARD.height)
	ZoneLevels:Place()
	-- (the coordinates bar's card, Coords.lua: the two sit one above the other)
	local T = F.Theme
	ns.MapCard(bar)
	text = T.Text(bar, "SmallText", "OVERLAY")
	text:SetPoint("TOP", 0, -CARD.padY)
	areasText = T.Text(bar, "SmallText", "OVERLAY")
	areasText:SetPoint("TOP", text, "BOTTOM", 0, -CARD.lineGap)
	areasText:Hide()
	bar:Hide()
end

-- The line's bottom: just above the coordinates when they are on, at the map's bottom edge when not.
local function Bottom()
	return ns.db.coordsMap and (ns.Coords.BAR_SPACE + CARD.gap) or CARD.gap
end

function ZoneLevels:Place()
	if not bar then return end
	bar:ClearAllPoints()
	bar:SetPoint("BOTTOM", self.holder, "BOTTOM", 0, Bottom())
	ns:Fire("MapLinesChanged")
end

-- How far up from the map view's bottom the lines there reach (this one, over the coordinates): what
-- goes above them starts there (other addons' markers line, OwnMap.lua). 0 with neither shown.
function ZoneLevels:Top()
	if bar and bar:IsShown() and self.holder:IsShown() then
		return Bottom() + bar:GetHeight()
	end
	return ns.db.coordsMap and ns.Coords.BAR_SPACE or 0
end

function ZoneLevels:Refresh()
	if ns.db.zoneLevels and not bar then
		Create()
	end
	if self.holder then
		self.holder:SetShown(ns.db.zoneLevels)
		lastKey = false -- (not nil: a zone without levels has the key nil and must hide the bar)
		lastMap = nil -- (the cursor's zone depends on what the line shows)
		ns:Fire("MapLinesChanged")
	end
end

ns:On("Login", function() ZoneLevels:Refresh() end)
