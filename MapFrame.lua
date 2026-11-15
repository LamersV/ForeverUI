--[[
	ForeverMap: the world map window.

	  * fades while the character moves (opaque again under the mouse)
	  * the windowed map can be dragged by its title and scaled
	  (the buttons and the resize grip: MapZoom.lua; zoom and follow: OwnMap.lua)

	ForeverHub already moves and scales Blizzard windows, the map included; while
	its mover is on, dragging and scaling are left to it so both never fight.
--]]

local _, ns = ...

local MapFrame = {}
ns.MapFrame = MapFrame

function MapFrame:HubMovesMap()
	local hub = _G.ForeverHub
	return hub and hub.IsModuleActive and hub.db and hub:IsModuleActive("mover") or false
end

local function Maximized()
	return WorldMapFrame.IsMaximized and WorldMapFrame:IsMaximized()
end


--[[ Fade while moving ]]--

local fader
local elapsed, alpha = 0, 1

local function SetAlpha(value)
	if value ~= alpha then
		alpha = value
		WorldMapFrame:SetAlpha(value)
	end
end

local function FadeUpdate(_, delta)
	elapsed = elapsed + delta
	if elapsed < 0.1 then return end
	elapsed = 0
	-- (the game's own fade, same idea at a fixed opacity, would fight ours: off while ours is on,
	-- also when ours is turned on later)
	if ns.db.fade and C_CVar.GetCVar("mapFade") == "1" then
		C_CVar.SetCVar("mapFade", "0")
	end
	if ns.db.fade and IsPlayerMoving() and not WorldMapFrame:IsMouseOver() then
		SetAlpha(ns.db.fadeAlpha)
	else
		SetAlpha(1)
	end
end

local function SetupFade()
	fader = CreateFrame("Frame", nil, WorldMapFrame)
	fader:SetScript("OnUpdate", FadeUpdate)
	fader:SetScript("OnHide", function() SetAlpha(1) end)
	-- the game's own fade (same idea, fixed opacity) would fight ours
	if ns.db.fade and C_CVar.GetCVar("mapFade") == "1" then
		C_CVar.SetCVar("mapFade", "0")
	end
end


--[[ Move and scale ]]--

local handle

-- Remembers where the windowed map is (after a drag, or a resize that pinned its top left).
function MapFrame:SavePosition()
	local point, _, relPoint, x, y = WorldMapFrame:GetPoint(1)
	if type(point) == "string" and type(relPoint) == "string" and type(x) == "number" and type(y) == "number" then
		ns.db.position = {point, relPoint, x, y}
	end
end

local function ApplyPlacement()
	if MapFrame:HubMovesMap() or Maximized() then return end
	WorldMapFrame:SetScale(ns.db.scale)
	local pos = ns.db.position
	if type(pos) == "table" and type(pos[1]) == "string" and type(pos[2]) == "string"
		and type(pos[3]) == "number" and type(pos[4]) == "number" then
		WorldMapFrame:ClearAllPoints()
		WorldMapFrame:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
	end
end

local function SetupMove()
	WorldMapFrame:SetMovable(true)
	WorldMapFrame:SetClampedToScreen(true)

	-- a strip over the title (buttons on the right left uncovered)
	handle = CreateFrame("Frame", nil, WorldMapFrame.BorderFrame or WorldMapFrame)
	handle:SetPoint("TOPLEFT", WorldMapFrame, "TOPLEFT", 60, 0)
	handle:SetPoint("TOPRIGHT", WorldMapFrame, "TOPRIGHT", -90, 0)
	handle:SetHeight(22)
	handle:SetFrameLevel((WorldMapFrame.BorderFrame or WorldMapFrame):GetFrameLevel() + 10)
	handle:EnableMouse(true)
	handle:RegisterForDrag("LeftButton")
	local moving = false
	handle:SetScript("OnDragStart", function()
		if not MapFrame:HubMovesMap() and not Maximized() and not InCombatLockdown() then
			moving = true
			WorldMapFrame:StartMoving()
		end
	end)
	-- (saved only after a move that started: a drag on the full-screen map saves nothing)
	handle:SetScript("OnDragStop", function()
		if not moving then return end
		moving = false
		WorldMapFrame:StopMovingOrSizing()
		WorldMapFrame:SetUserPlaced(false)
		MapFrame:SavePosition()
	end)
	handle:SetScript("OnEnter", function(self)
		if MapFrame:HubMovesMap() or Maximized() then return end
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText(ns.L.DRAG_MAP, 1, 1, 1)
		GameTooltip:Show()
	end)
	handle:SetScript("OnLeave", GameTooltip_Hide)

	-- the game places the map again when it opens and when its size mode changes
	WorldMapFrame:HookScript("OnShow", ApplyPlacement)
	if WorldMapFrame.SynchronizeDisplayState then
		hooksecurefunc(WorldMapFrame, "SynchronizeDisplayState", ApplyPlacement)
	end
end

function MapFrame:ApplySettings()
	if WorldMapFrame:IsShown() then
		ApplyPlacement()
	end
end

function MapFrame:ResetPosition()
	ns.db.position = nil
	ns.db.scale = 1
	-- the game puts the map back in its place the next time it opens
	if not self:HubMovesMap() and not Maximized() then
		WorldMapFrame:SetScale(1)
	end
end

ns:On("Login", function()
	SetupFade()
	SetupMove()
	if handle and MapFrame:HubMovesMap() then
		handle:EnableMouse(false)
	end
end)
