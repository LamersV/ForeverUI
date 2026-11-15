--[[
	ForeverMap: waypoints, using the game's own map pin and on-screen marker
	(C_Map user waypoint + super tracking). One waypoint at a time.
--]]

local _, F = ...
local ns = F.Map

local TOLERANCE = 0.002

function ns:CanWaypoint(mapID)
	if not (mapID and C_Map.SetUserWaypoint and UiMapPoint and UiMapPoint.CreateFromCoordinates) then
		return false
	end
	return not C_Map.CanSetUserWaypointOnMap or C_Map.CanSetUserWaypointOnMap(mapID)
end

function ns:SetWaypoint(mapID, x, y)
	if not self:CanWaypoint(mapID) then return false end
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

-- Sets the waypoint, or removes it when it is already there.
function ns:ToggleWaypoint(mapID, x, y)
	if self:IsWaypoint(mapID, x, y) then
		self:ClearWaypoint()
	elseif not self:SetWaypoint(mapID, x, y) then
		self:Print(ns.L.WAY_INVALID)
	end
end

ns:RegisterEvent("USER_WAYPOINT_UPDATED", function()
	ns:Fire("WaypointChanged")
end)
