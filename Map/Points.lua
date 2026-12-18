--[[
	ForeverMap: dungeon entrances, piers (boats, zeppelins, tram) and flight masters.

	Entrances and piers come from the data files; on a continent the entries of
	its zones are shown too. Flight masters come from the game (C_TaxiMap); the
	ones this character knows are read at each flight master.
--]]

local _, F = ...
local ns = F.Map
local L = ns.L

F.AddStrings({
	-- pins
	PIER_HINT = "Click: waypoint  ·  Right-click: map of the destination",
	RAID_ENTRANCE = "Raid entrance",
	DUNGEON_RAID_ENTRANCE = "Dungeon and raid entrance",
	DUNGEON_PATH = "Way to the entrance",
	BOAT = "Boat",
	ZEPPELIN = "Zeppelin",
	TRAM = "Tram",
	TO = "To %s",
	FLIGHT = "Flight master",
	FLIGHT_UNKNOWN = "Flight master (not discovered)",
}, {
	PIER_HINT = "Clique: marcar destino  ·  Clique direito: mapa do destino",
	RAID_ENTRANCE = "Entrada da raide",
	DUNGEON_RAID_ENTRANCE = "Entrada de masmorra e raide",
	DUNGEON_PATH = "Caminho até a entrada",
	BOAT = "Barco",
	ZEPPELIN = "Zepelim",
	TRAM = "Metrô",
	TO = "Para %s",
	FLIGHT = "Mestre de voo",
	FLIGHT_UNKNOWN = "Mestre de voo (não descoberto)",
})

local Pins = ns.Pins
local ZONE = ns.MAP_ZONE
local CONTINENT = ns.MAP_CONTINENT

local ICONS = {}

local function Icons()
	if ICONS.dungeon then return end
	-- our painted icons (Media\Pins)
	ICONS.dungeon = ns.PIN_MEDIA .. "dungeon"
	ICONS.raid = ns.PIN_MEDIA .. "raid"
	ICONS.both = ns.PIN_MEDIA .. "dungeon_raid"
	ICONS.path = ns.PIN_MEDIA .. "dungeon_path"
	ICONS.ship = ns.PIN_MEDIA .. "boat"
	ICONS.zeppelin = ns.PIN_MEDIA .. "zeppelin"
	ICONS.tram = ns.PIN_MEDIA .. "tram"
	-- flight masters: our painted wings, one colour per side, gray while not known
	ICONS.Alliance = ns.PIN_MEDIA .. "flight_alliance"
	ICONS.Horde = ns.PIN_MEDIA .. "flight_horde"
	ICONS.Neutral = ns.PIN_MEDIA .. "flight_neutral"
	ICONS.unknown = ns.PIN_MEDIA .. "flight_unknown"
end

-- The entries of one map's list: makeEntry(item, x, y, sourceMap) for each (nil: left out), placed
-- through the map's rectangle on the shown one when given.
local function AddList(list, sourceMap, add, makeEntry, rect)
	for _, item in ipairs(list) do
		local x, y = item.x, item.y
		if rect then x, y = ns.OnRect(rect, x, y) end
		local entry = makeEntry(item, x, y, sourceMap)
		if entry then add(entry) end
	end
end

-- Entries of a data table (map ID -> list of {x, y...}) for the shown map: its own, plus (on a
-- continent) those of its zones, placed with the zone's rectangle on the continent. learned: a table
-- of what was learned in play (any map: Gathering.lua), each of its maps with a place on the continent.
local function CollectData(data, mapID, info, add, makeEntry, learned)
	local own = data[mapID]
	if own then AddList(own, mapID, add, makeEntry) end
	if info.mapType ~= CONTINENT then return end
	if learned then
		for childID, list in pairs(data) do
			local rect = childID ~= mapID and ns.ChildRect(childID, mapID)
			if rect then AddList(list, childID, add, makeEntry, rect) end
		end
		return
	end
	local children = C_Map.GetMapChildrenInfo(mapID, ZONE)
	for _, child in ipairs(children or {}) do
		local list = data[child.mapID]
		local rect = list and ns.ChildRect(child.mapID, mapID)
		if rect then AddList(list, child.mapID, add, makeEntry, rect) end
	end
end

ns.CollectMapData = CollectData -- (graveyards, Death.lua; the gathering places, Gathering.lua)

-- Entries are kept by map (Pins:Remember) until the data or an option changes.
local function NewEntry(item, x, y, sourceMap, icon, level)
	-- (cluster: the same spot on a bigger map, as Blackrock Mountain from two zones, shares a pin)
	return {item = item, x = x, y = y, wmap = sourceMap, wx = item.x, wy = item.y, icon = icon, level = level,
		cluster = true}
end


--[[ Dungeon entrances ]]--

local Dungeons = {}

function Dungeons:IsEnabled()
	return ns.db.dungeons
end

local function DungeonEntry(item, x, y, sourceMap)
	local icon = item.e == "raid" and ICONS.raid or item.e == "both" and ICONS.both
		or item.e == "path" and ICONS.path or ICONS.dungeon
	return NewEntry(item, x, y, sourceMap, icon, 1)
end

function Dungeons:Collect(mapID, info, add)
	Icons()
	CollectData(ns.dungeons, mapID, info, add, DungeonEntry)
end

local function DungeonName(item)
	if item.lfg and GetLFGDungeonInfo then
		local name = GetLFGDungeonInfo(item.lfg)
		if type(name) == "string" and name ~= "" then
			return name
		end
	end
	return ns.Name(item.n)
end

-- The place's name, for the waypoint set by a click (Pins.lua: the marker in the world shows it).
function Dungeons:Name(entry)
	return DungeonName(entry.item)
end

function Dungeons:Tooltip(_, list)
	for i, entry in ipairs(list) do
		local item = entry.item
		if i > 1 then GameTooltip:AddLine(" ") end
		ns.TipLine(DungeonName(item) .. " " .. ns.LevelText(item.min, item.max), "title")
		local kind = item.e == "raid" and L.RAID_ENTRANCE or item.e == "both" and L.DUNGEON_RAID_ENTRANCE
			or item.e == "path" and L.DUNGEON_PATH or L.DUNGEON_ENTRANCE
		ns.TipLine(kind, "text")
		for _, name in ipairs(item.c or {}) do
			ns.TipLine("  " .. ns.Name(name), "textMuted")
		end
		ns.DungeonTracker:AddRunLines(GameTooltip, {DungeonName(item), ns.Name(item.b or item.n), item.b or item.n}, item.c)
	end
end

Pins:Register(Dungeons)
Pins:Remember(Dungeons)


--[[ Piers ]]--

local Piers = {}

function Piers:IsEnabled()
	return ns.db.piers
end

local function PierEntry(item, x, y, sourceMap)
	return NewEntry(item, x, y, sourceMap, ICONS[item.t or "ship"] or ICONS.ship, 1)
end

function Piers:Collect(mapID, info, add)
	Icons()
	CollectData(ns.piers, mapID, info, add, PierEntry)
end

local function PierName(item)
	return item.nm and ns.MapName(item.nm) or ns.Name(item.n)
end

function Piers:Tooltip(_, list)
	for i, entry in ipairs(list) do
		local item = entry.item
		if i > 1 then GameTooltip:AddLine(" ") end
		local kind = item.t == "zeppelin" and L.ZEPPELIN or item.t == "tram" and L.TRAM or L.BOAT
		ns.TipLine(PierName(item), "title")
		ns.TipLine(kind, "text")
		for _, route in ipairs(item.r) do
			local dest = route.d and ns.Name(route.d) or ns.MapName(route.m) or "?"
			local zone = route.d and ns.MapName(route.m)
			if zone and zone ~= dest then
				dest = dest .. " " .. F.Theme.Paint("textMuted", "(" .. zone .. ")")
			end
			ns.TipLine(L.TO:format(dest), "text")
		end
		if item.f and item.f ~= "Neutral" then
			GameTooltip:AddLine(item.f == "Horde" and FACTION_HORDE or FACTION_ALLIANCE,
				item.f == "Horde" and 1 or 0.3, item.f == "Horde" and 0.3 or 0.6, item.f == "Horde" and 0.3 or 1)
		end
	end
end
Piers.hint = L.PIER_HINT -- (with the click, under the tooltip: Pins.lua)

-- Right-click opens the map at the other end of the route.
function Piers:OnClick(_, button, entry)
	if button ~= "RightButton" then return end
	local route = entry.item.r[1]
	if route and route.m then
		return ns.ShowMap(route.m) -- (our own map only: see Core.lua, ShownMapID)
	end
end

Pins:Register(Piers)
Pins:Remember(Piers)


--[[ Flight masters ]]--

local Flights = {}
local FACTIONS = {[0] = "Neutral", [1] = "Horde", [2] = "Alliance"}
local nodeCache = {} -- mapID -> taxi nodes (the game's list does not change)

function Flights:IsEnabled()
	return ns.db.flights and C_TaxiMap and C_TaxiMap.GetTaxiNodesForMap ~= nil
end

local Continent = ns.ContinentOf

-- Boats can be listed as taxi nodes too: those next to a pier are left to the pier.
local function NearPier(mapID, x, y)
	for _, pier in ipairs(ns.piers[mapID] or {}) do
		if math.abs(pier.x - x) < 0.1 and math.abs(pier.y - y) < 0.1 then -- (MapUtils' distance)
			return true
		end
	end
	return false
end

local function Nodes(mapID)
	local nodes = nodeCache[mapID]
	if nodes then return nodes end
	nodes = {}
	local ok, list = pcall(C_TaxiMap.GetTaxiNodesForMap, mapID)
	if ok and type(list) == "table" then
		for _, node in ipairs(list) do
			local name = node.name
			if node.position and node.nodeID and type(name) == "string" and not name:lower():find("^zzold") then
				local x, y = node.position:GetXY()
				local atlas = node.atlasName
				if atlas and atlas ~= "" and node.textureKit and node.textureKit ~= "" then
					atlas = node.textureKit .. "-" .. atlas
				end
				local boat = atlas and atlas:lower():find("taxinode_continent", 1, true)
				if not (boat and NearPier(mapID, x, y)) then
					nodes[#nodes + 1] = {id = node.nodeID, name = name, x = x, y = y,
						faction = FACTIONS[node.faction] or "Neutral", atlas = atlas}
				end
			end
		end
	end
	nodeCache[mapID] = nodes
	return nodes
end

function Flights:Collect(mapID, info, add)
	if info.mapType < ZONE then return end
	Icons()
	local faction = UnitFactionGroup("player")
	local continent = Continent(mapID)
	local checked = continent and ns.char.flightMaps[continent]
	for _, node in ipairs(Nodes(mapID)) do
		if node.faction == "Neutral" or node.faction == faction then
			local unknown = checked and not ns.char.flights[node.id]
			local icon = unknown and ICONS.unknown or ICONS[node.faction] or ICONS.Neutral
			add({node = node, x = node.x, y = node.y, icon = icon, unknown = unknown, level = 0})
		end
	end
end

function Flights:Name(entry)
	return entry.node.name
end

function Flights:Tooltip(_, list)
	for i, entry in ipairs(list) do
		if i > 1 then GameTooltip:AddLine(" ") end
		ns.TipLine(entry.node.name, "title")
		ns.TipLine(entry.unknown and L.FLIGHT_UNKNOWN or L.FLIGHT, "text")
	end
end

Pins:Register(Flights)
-- (by the character's side: the other side's masters are left out; the known ones: ReadKnownFlights)
Pins:Remember(Flights, function() return UnitFactionGroup("player") or "-" end)

-- At a flight master: every node the character can fly to (or is at) is known.
local function ReadKnownFlights()
	if not (NumTaxiNodes and TaxiNodeName and TaxiNodeGetType and C_TaxiMap.GetAllTaxiNodes) then return end
	local reachable = {}
	for slot = 1, NumTaxiNodes() do
		local kind = TaxiNodeGetType(slot)
		if kind == "CURRENT" or kind == "REACHABLE" then
			reachable[TaxiNodeName(slot)] = true
		end
	end

	-- the taxi map lists nodes per map: read the player's map and every map above it
	local mapID = C_Map.GetBestMapForUnit("player")
	local continent = mapID and Continent(mapID)
	if not continent then return end
	local seen, found = {}, 0
	while mapID and mapID > 0 and not seen[mapID] do
		seen[mapID] = true
		local ok, nodes = pcall(C_TaxiMap.GetAllTaxiNodes, mapID)
		if ok and type(nodes) == "table" then
			for _, node in ipairs(nodes) do
				if node.nodeID and reachable[node.name] then
					ns.char.flights[node.nodeID] = true
					found = found + 1
				end
			end
		end
		local info = C_Map.GetMapInfo(mapID)
		mapID = info and info.parentMapID
	end
	-- (an empty read, the game not ready, must not gray out every flight master of the continent)
	if found == 0 then return end
	ns.char.flightMaps[continent] = true
	Pins:MarkDirty(Flights)
end

ns:RegisterEvent("TAXIMAP_OPENED", function()
	C_Timer.After(0, ReadKnownFlights)
end)
