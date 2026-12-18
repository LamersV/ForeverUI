--[[
	ForeverMap: the place a guard points to when asked for directions (a capital's guards:
	"the bank", "the auction house"...).

	The game keeps that point (C_GossipInfo.GetPoiForUiMapID / GetPoiInfo) and draws it on
	its world map (its GossipDataProvider) and its minimap. Ours cover both, so it is drawn
	here: on our own map (OwnMap.lua) and on our own minimap (OwnMinimap.lua) while they are
	on; with the game's showing, the game's mark stays alone. DYNAMIC_GOSSIP_POI_UPDATED (a
	new point, or the point gone) marks the pins to be rebuilt; nothing runs every frame.
	A click sets the waypoint there, as on the other pins.
--]]

local _, F = ...
local ns = F.Map
local L = ns.L

F.AddStrings({
	-- pins
	GUARD_POI = "Pointed out by a guard",
}, {
	GUARD_POI = "Indicado por um guarda",
})

local T = F.Theme

local Pins = ns.Pins
local ICON = ns.MEDIA .. "Tracking\\poi"
local CONTINENT = Enum.UIMapType and Enum.UIMapType.Continent or 2
local issecret = ns.issecret

-- The guard's point on a map: x, y, its name; nil when that map has none.
local function PointOn(mapID)
	if not (mapID and C_GossipInfo and C_GossipInfo.GetPoiForUiMapID and C_GossipInfo.GetPoiInfo) then return end
	local ok, poiID = pcall(C_GossipInfo.GetPoiForUiMapID, mapID)
	if not ok or type(poiID) ~= "number" or issecret(poiID) then return end
	local info
	ok, info = pcall(C_GossipInfo.GetPoiInfo, mapID, poiID)
	local position = ok and type(info) == "table" and info.position
	if type(position) ~= "table" or type(position.GetXY) ~= "function" then return end
	local x, y = position:GetXY()
	if type(x) ~= "number" or type(y) ~= "number" or issecret(x) or issecret(y)
		or x < 0 or x > 1 or y < 0 or y > 1 then
		return
	end
	local name = info.name
	return x, y, type(name) == "string" and not issecret(name) and name ~= "" and name or nil
end

local function Entry(x, y, name)
	return {x = x, y = y, name = name, icon = ICON, level = 5, scale = 1.1, miniScale = 1.1}
end

local function Tooltip(_, _, list)
	local name = list[1].name
	local r, g, b = T.RGBA("text")
	GameTooltip:AddLine(name or L.GUARD_POI, r, g, b)
	if name then
		r, g, b = T.RGBA("title")
		GameTooltip:AddLine(L.GUARD_POI, r, g, b)
	end
end

-- On the world map: only on our own map (the game's draws its own).
local Directions = {worldOnly = true, Tooltip = Tooltip}

function Directions:IsEnabled()
	return ns.OwnMap and ns.OwnMap:IsActive()
end

function Directions:Collect(mapID, _, add)
	local x, y, name = PointOn(mapID)
	if x then
		add(Entry(x, y, name))
	end
end

Pins:Register(Directions)

-- On the minimap: only on our own (the game's draws its own). The zone's map, else the maps
-- above it up to the continent (a guard of a city may point to a place outside it).
local MiniDirections = {miniOnly = true, Tooltip = Tooltip}

function MiniDirections:IsEnabled()
	return ns.OwnMinimap and ns.OwnMinimap:IsCovering()
end

-- (not for a zone beside yours, Minimap/Pins.lua: one place, already in from yours)
function MiniDirections:Collect(mapID, info, add, context)
	if context and context.neighbor then return end
	local guard = 0
	while mapID and guard < 6 do
		local x, y, name = PointOn(mapID)
		if x then
			-- (the minimap places a pin by its waypoint's spot: the map it was found on)
			local entry = Entry(x, y, name)
			entry.wmap, entry.wx, entry.wy = mapID, x, y
			add(entry)
			return
		end
		if not info or (info.mapType and info.mapType <= CONTINENT) then return end
		mapID = info.parentMapID
		info = mapID and mapID > 0 and C_Map.GetMapInfo(mapID) or nil
		guard = guard + 1
	end
end

Pins:Register(MiniDirections)

-- (ns:RegisterEvent skips an event this client does not have)
-- (its own pins only: the others kept by map stay; MiniDirections is collected again with them)
ns:RegisterEvent("DYNAMIC_GOSSIP_POI_UPDATED", function() Pins:MarkDirty(Directions) end)
