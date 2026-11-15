--[[
	ForeverUI - the entry in the game's addon compartment (the minimap's addon menu)

	One entry for the whole addon (the old addons had one each):
		left-click   the error window (as ForeverHub's)
		right-click  the options
		shift+click  the group finder window (as ForeverGroups')
--]]

local _, F = ...
local L = F.L

function ForeverUI_OnCompartmentClick(_, button)
	local hub, groups = F.Hub, F.Groups
	if IsShiftKeyDown() and groups and groups.ToggleWindow then
		groups:ToggleWindow()
	elseif button == "RightButton" then
		F:OpenOptions()
	elseif hub and hub.ErrorWindow and hub:IsModuleActive("errors") then
		hub.ErrorWindow:Toggle()
	else
		F:OpenOptions()
	end
end

function ForeverUI_OnCompartmentEnter(_, frame)
	local hub = F.Hub
	GameTooltip:SetOwner(frame, "ANCHOR_LEFT")
	GameTooltip:AddLine(F.title .. " " .. F.version)
	if hub and hub.Errors and hub:IsModuleActive("errors") then
		GameTooltip:AddLine(hub:Plural("ERRORS_COUNT", hub.Errors:CountSession()), 1, 1, 1)
	end
	GameTooltip:AddLine(L.COMPARTMENT_HINT, 0.7, 0.7, 0.7, true)
	GameTooltip:Show()
end

function ForeverUI_OnCompartmentLeave()
	GameTooltip:Hide()
end
