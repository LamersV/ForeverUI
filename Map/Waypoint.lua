--[[
	ForeverMap: waypoints, using the game's own map pin (C_Map user waypoint + super tracking).
	One waypoint at a time. In the world, the game positions a frame for what it tracks
	(C_Navigation), and its own marker on it is said not to show in WoW Forever: ours is
	WorldMarker.lua.
	Kept here for the marker and the minimap: the name the waypoint was set with (else its map's)
	and its world position, worked out once for each waypoint.
--]]

local _, F = ...
local ns = F.Map

local TOLERANCE = 0.002

-- {mapID, x, y, name = the name it was set with (a place's, a pin's) or nil, onPin = set from a pin}:
-- how our code set the waypoint (the game's "Map Pin" or another addon set it otherwise: nil then)
local named
local world, worldKnown -- its world position {x, y, continent} (false: none), once for each waypoint
local vector

function ns:CanWaypoint(mapID)
	if not (mapID and C_Map.SetUserWaypoint and UiMapPoint and UiMapPoint.CreateFromCoordinates) then
		return false
	end
	return not C_Map.CanSetUserWaypointOnMap or C_Map.CanSetUserWaypointOnMap(mapID)
end

-- name (optional): what the place is called, shown by the marker in the world. onPin: set from a
-- pin of the map or the minimap (that pin's ring marks it; else our map pin does: OwnMapPins.lua,
-- OwnMinimap.lua).
function ns:SetWaypoint(mapID, x, y, name, onPin)
	if not self:CanWaypoint(mapID) then return false end
	-- (before the game's event: USER_WAYPOINT_UPDATED may come at once)
	name = type(name) == "string" and name ~= "" and not ns.issecret(name) and name or nil
	named = {mapID, x, y, name = name, onPin = onPin and true or nil}
	C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(mapID, x, y))
	if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then
		C_SuperTrack.SetSuperTrackedUserWaypoint(true)
	end
	PlaySound(SOUNDKIT.UI_MAP_WAYPOINT_SUPER_TRACK_ON or SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
	return true
end

function ns:ClearWaypoint()
	if C_Map.HasUserWaypoint and C_Map.HasUserWaypoint() then
		C_Map.ClearUserWaypoint()
		PlaySound(SOUNDKIT.UI_MAP_WAYPOINT_REMOVE or SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_OFF)
	end
end

-- The current waypoint as mapID, x, y (0-1), or nil. The position can come as a
-- vector with GetXY or, in this client, as a plain {x, y} table without methods.
function ns:GetWaypoint()
	if not (C_Map.HasUserWaypoint and C_Map.HasUserWaypoint()) then return nil end
	local point = C_Map.GetUserWaypoint()
	local position = point and point.position
	if not (position and point.uiMapID) then return nil end
	local x, y
	if type(position.GetXY) == "function" then
		x, y = position:GetXY()
	else
		x, y = position.x, position.y
	end
	if type(x) ~= "number" or type(y) ~= "number" then return nil end
	return point.uiMapID, x, y
end

function ns:IsWaypoint(mapID, x, y)
	local wmap, px, py = self:GetWaypoint()
	if not wmap or wmap ~= mapID then return false end
	return math.abs(px - x) < TOLERANCE and math.abs(py - y) < TOLERANCE
end

-- Sets the waypoint, or removes it when it is already there. name, onPin: as SetWaypoint's.
function ns:ToggleWaypoint(mapID, x, y, name, onPin)
	if self:IsWaypoint(mapID, x, y) then
		self:ClearWaypoint()
	elseif not self:SetWaypoint(mapID, x, y, name, onPin) then
		self:Print(ns.L.WAY_INVALID)
	end
end

-- how our code set the waypoint there is now, or nil (set otherwise, or none)
local function Named()
	local wmap, wx, wy = ns:GetWaypoint()
	if wmap and named and named[1] == wmap and math.abs(named[2] - wx) < TOLERANCE
		and math.abs(named[3] - wy) < TOLERANCE then
		return named, wmap
	end
	return nil, wmap
end

-- What the waypoint is called: the name it was set with, else the name of its map; nil without one.
function ns:WaypointName()
	local set, wmap = Named()
	if not wmap then return nil end
	return set and set.name or ns.MapName(wmap)
end

-- Whether the waypoint was set from a pin (that pin marks it, by its ring).
function ns:WaypointOnPin()
	local set = Named()
	return set ~= nil and set.onPin == true
end

-- The waypoint in the world: {x, y, continent} (x to the north, y to the west, in yards), or nil.
function ns:WaypointWorld()
	if worldKnown then return world or nil end
	worldKnown, world = true, false
	local wmap, wx, wy = self:GetWaypoint()
	if wmap then
		vector = vector or CreateVector2D(0, 0)
		vector:SetXY(wx, wy)
		local continent, position = C_Map.GetWorldPosFromMapPos(wmap, vector)
		if position and type(position.x) == "number" then
			world = {position.x, position.y, continent}
		end
	end
	return world or nil
end

ns:RegisterEvent("USER_WAYPOINT_UPDATED", function()
	worldKnown = false
	ns:Fire("WaypointChanged")
end)
