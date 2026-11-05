--[[
	ForeverMap: waypoints, using the game's own map pin and on-screen marker
	(C_Map user waypoint + super tracking). One waypoint at a time.
--]]

local _, ns = ...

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

function ns:IsWaypoint(mapID, x, y)
	if not (C_Map.HasUserWaypoint and C_Map.HasUserWaypoint()) then return false end
	local point = C_Map.GetUserWaypoint()
	if not (point and point.position and point.uiMapID == mapID) then return false end
	local px, py = point.position:GetXY()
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
