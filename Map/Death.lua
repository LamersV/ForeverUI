--[[
	ForeverMap: graveyards (the spirit healers) and, while the character is dead, its corpse.

	Graveyards: the game's list for the map (C_DeathInfo.GetGraveyardsForMap) when it gives
	one: it lists only the graveyards tied to a point of interest (battlegrounds and the
	like), none in the zones of this client as far as its UI shows. Else the spirit healers'
	places from MapUtils (Data\Graveyards.lua, tools\convert_maputils.py). On a continent,
	those of its zones. On the world map and, with the map's pins, on the minimap.

	Corpse: a tombstone where the body lies (C_DeathInfo.GetCorpseMapPosition) while the
	character is dead or a ghost, read when the map's pins are rebuilt; the death events only
	mark them to be rebuilt (nothing every frame). The game's world map draws its own corpse
	(its DeathMapDataProvider): ours is drawn on our own map (OwnMap.lua), which hides the
	game's canvas, and on the minimap, not over the game's map.
--]]

local _, F = ...
local ns = F.Map
local L = ns.L

F.AddStrings({
	-- pins
	SPIRIT_HEALER = "Spirit Healer",
	GRAVEYARD = "Graveyard",
	CORPSE = "Your corpse",
}, {
	SPIRIT_HEALER = "Curandeiro Espiritual",
	GRAVEYARD = "Cemitério",
	CORPSE = "Seu corpo",
})

local Pins = ns.Pins
local ZONE = ns.MAP_ZONE
local SPIRIT_HEALER = 6491 -- the spirit healer NPC: its name in the game's language (Services.lua)
local GRAVEYARD_ICON = ns.PIN_MEDIA .. "graveyard"
local CORPSE_ICON = ns.PIN_MEDIA .. "corpse"
local issecret = ns.issecret

local function Number(value)
	return type(value) == "number" and not issecret(value)
end

-- x, y of a game position (a vector, or a plain {x, y} table in some clients), or nil.
local function XY(position)
	if type(position) ~= "table" or issecret(position) then return end
	local x, y
	if type(position.GetXY) == "function" then
		x, y = position:GetXY()
	else
		x, y = position.x, position.y
	end
	if Number(x) and Number(y) then
		return x, y
	end
end


--[[ Graveyards ]]--

local Graveyards = {}

function Graveyards:IsEnabled()
	return ns.db.graveyards
end

-- The game's graveyards of a map, or nil when it lists none.
local function GameGraveyards(mapID)
	if not (C_DeathInfo and C_DeathInfo.GetGraveyardsForMap) then return end
	local ok, list = pcall(C_DeathInfo.GetGraveyardsForMap, mapID)
	if not ok or type(list) ~= "table" or #list == 0 then return end
	return list
end

local function GraveyardEntry(item, x, y, sourceMap)
	return {x = x, y = y, wmap = sourceMap, wx = item.x, wy = item.y, name = item.name,
		icon = GRAVEYARD_ICON, cluster = true, level = 0, scale = 0.85, miniScale = 0.9}
end

function Graveyards:Collect(mapID, info, add)
	local list = GameGraveyards(mapID)
	if list then
		for _, graveyard in ipairs(list) do
			local x, y = XY(graveyard.position)
			if x then
				local name = graveyard.name
				local item = {x = x, y = y,
					name = type(name) == "string" and not issecret(name) and name ~= "" and name or nil}
				add(GraveyardEntry(item, x, y, mapID))
			end
		end
		return false -- (the game's list: read each time, not kept by Pins:Remember)
	end
	if ns.graveyards then
		ns.CollectMapData(ns.graveyards, mapID, info, add, GraveyardEntry)
	end
end

function Graveyards:Tooltip(_, list)
	-- the spirit healer's name as the game writes it (asked from the server once), else ours
	local healer = ns.NpcName and ns.NpcName(SPIRIT_HEALER) or L.SPIRIT_HEALER
	local unnamed = false -- (several unnamed ones in a cluster: their lines once)
	for _, entry in ipairs(list) do
		if entry.name or not unnamed then
			if GameTooltip:NumLines() > 0 then GameTooltip:AddLine(" ") end
			if entry.name then
				ns.TipLine(entry.name, "title")
				ns.TipLine(healer, "text")
			else
				unnamed = true
				ns.TipLine(healer, "title")
				ns.TipLine(L.GRAVEYARD, "text")
			end
		end
	end
end

Pins:Register(Graveyards)
Pins:Remember(Graveyards)


--[[ Corpse ]]--

local dead = false -- dead or a ghost (kept by the events below)

local function IsDead()
	local value = UnitIsDeadOrGhost("player")
	return not issecret(value) and value and true or false
end

-- The corpse on a map (0-1), or nil.
local function CorpseOn(mapID)
	if not (mapID and C_DeathInfo and C_DeathInfo.GetCorpseMapPosition) then return end
	local ok, position = pcall(C_DeathInfo.GetCorpseMapPosition, mapID)
	if not ok then return end
	local x, y = XY(position)
	if x and x >= 0 and x <= 1 and y >= 0 and y <= 1 then
		return x, y
	end
end

-- The corpse on a map and where its waypoint goes: the zone it lies in, when the map is
-- bigger than a zone (a waypoint cannot be set on a continent).
local function CorpseSpot(mapID, mapType)
	local x, y = CorpseOn(mapID)
	if not x then return end
	if mapType and mapType >= ZONE then
		return x, y, mapID, x, y
	end
	local ok, zone = pcall(C_Map.GetMapInfoAtPosition, mapID, x, y)
	local zoneID = ok and zone and zone.mapID
	if Number(zoneID) and zoneID ~= mapID then
		local zx, zy = CorpseOn(zoneID)
		if zx then
			return x, y, zoneID, zx, zy
		end
	end
	return x, y, mapID, x, y
end

local function CorpseEntry(x, y, wmap, wx, wy)
	return {x = x, y = y, wmap = wmap, wx = wx, wy = wy, icon = CORPSE_ICON, level = 7, scale = 1.1, miniScale = 1.1}
end

-- On the world map: only on our own map (the game's draws its own corpse).
local Corpse = {worldOnly = true}

function Corpse:IsEnabled()
	return ns.db.corpse and dead and ns.OwnMap and ns.OwnMap:IsActive()
end

function Corpse:Collect(mapID, info, add)
	local x, y, wmap, wx, wy = CorpseSpot(mapID, info.mapType)
	if x then
		add(CorpseEntry(x, y, wmap, wx, wy))
	end
end

function Corpse:Tooltip()
	ns.TipLine(L.CORPSE, "text")
end

Pins:Register(Corpse)

-- On the minimap (with or without the map's other pins): on the zone's map, or on its
-- continent when the corpse lies in another zone.
local MiniCorpse = {miniOnly = true, Tooltip = Corpse.Tooltip}

function MiniCorpse:IsEnabled()
	return ns.db.corpse and dead
end

-- (not for a zone beside yours, Minimap/Pins.lua: the corpse is one place, already in from yours)
function MiniCorpse:Collect(mapID, info, add, context)
	if context and context.neighbor then return end
	local x, y, wmap, wx, wy = CorpseSpot(mapID, info.mapType)
	if not x then
		local continent = ns.ContinentOf(mapID)
		if not continent or continent == mapID then return end
		-- (the minimap places a pin by its waypoint's spot: the zone's, or the continent's)
		x, y, wmap, wx, wy = CorpseSpot(continent)
		if not x then return end
	end
	add(CorpseEntry(x, y, wmap, wx, wy))
end

Pins:Register(MiniCorpse)

-- Dead or alive again, released, or the corpse moved: the pins are rebuilt (only then).
local function DeathChanged()
	local now = IsDead()
	if now == dead and not now then return end
	dead = now
	Pins:MarkDirty(Corpse)
	-- (and the graveyards: the game's own list, as in a battleground, can come after the map was kept)
	Pins:MarkDirty(Graveyards)
end

-- (CORPSE_POSITION_UPDATE may not exist in this client: ns:RegisterEvent skips it then)
for _, event in ipairs({"PLAYER_DEAD", "PLAYER_ALIVE", "PLAYER_UNGHOST", "CORPSE_POSITION_UPDATE",
	"PLAYER_ENTERING_WORLD"}) do
	ns:RegisterEvent(event, DeathChanged)
end
