--[[
	ForeverMap: the world map window.

	  * fades while the character moves (opaque again under the mouse)
	  * the windowed map can be dragged by its title and scaled
	  (the buttons and the resize grip: MapZoom.lua; zoom and follow: OwnMap.lua)

	ForeverHub already moves and scales Blizzard windows, the map included; while
	its mover is on, dragging and scaling are left to it so both never fight.
--]]

local _, F = ...
local ns = F.Map

local MapFrame = {}
ns.MapFrame = MapFrame

function MapFrame:HubMovesMap()
	local hub = F.Hub
	return hub and hub.db and hub:IsModuleActive("mover") or false
end

local function Maximized()
	return WorldMapFrame.IsMaximized and WorldMapFrame:IsMaximized()
end


--[[ Fade while moving ]]--

local fader

-- Read from the map, not remembered: the game's fader also sets it (LeaveGameFader).
local function SetAlpha(value)
	if math.abs(WorldMapFrame:GetAlpha() - value) > 0.01 then
		WorldMapFrame:SetAlpha(value)
	end
end

-- The game fades the map too (PlayerMovementFrameFader, at its own opacity, signed up again each
-- time the map opens): with its fade off (ApplyGameFade) it holds the map opaque every frame while
-- the character moves, so ours blinked and the map went back to opaque. While ours is on, the map
-- is taken out of the game's (a table of the game's fader, not a field of the frame).
local function LeaveGameFader()
	local gameFader = _G.PlayerMovementFrameFader
	if ns.db.fade and type(gameFader) == "table" and type(gameFader.RemoveFrame) == "function" then
		pcall(gameFader.RemoveFrame, WorldMapFrame)
	end
end

-- The game's own fade (the same idea at a fixed opacity) would fight ours: off while ours is on,
-- and back on when ours is turned off (only if it was we who turned it off).
-- Held by the Hub's CVars:Hold (Hub/CVars.lua): the player's value back when ours is turned off
-- and at every logout (and at the next login, after a crash).
local FADE_OWNER = "mapfade"
function MapFrame:ApplyGameFade()
	if not (C_CVar and C_CVar.GetCVar) then return end
	local cvars = F.Hub and F.Hub.CVars
	if cvars and cvars.Hold then
		if ns.db.mapFadeTurnedOff then -- (an older version turned it off: the player's was "1")
			ns.db.mapFadeTurnedOff = nil
			if ns.db.fade then
				cvars:Leftover("mapFade", "1", "0")
			elseif C_CVar.GetCVar("mapFade") == "0" then
				C_CVar.SetCVar("mapFade", "1")
			end
		end
		if ns.db.fade then
			if cvars:Hold(FADE_OWNER, "mapFade", "0") then return end
		else
			cvars:Release(FADE_OWNER, "mapFade")
			return
		end
	end
	if ns.db.fade then
		if C_CVar.GetCVar("mapFade") == "1" then
			C_CVar.SetCVar("mapFade", "0")
			ns.db.mapFadeTurnedOff = true
		end
	elseif ns.db.mapFadeTurnedOff then
		ns.db.mapFadeTurnedOff = nil
		C_CVar.SetCVar("mapFade", "1")
	end
end

-- The mouse on the map, or on a panel beside it that fades with it (Spoken Places' story panel,
-- which hangs off the map's side, outside its rectangle).
local function MouseOnMap()
	if WorldMapFrame:IsMouseOver() then return true end
	local places = _G.SpokenPlaces
	local panel = type(places) == "table" and places.panel
	return F.IsFrame(panel) and panel:IsVisible() and panel:IsMouseOver() or false
end

-- (runs only while the character moves with the map open: faded, opaque under the mouse; every
-- frame, so nothing else's alpha shows in between)
local function FadeUpdate(self)
	if not IsPlayerMoving() then
		self:Hide()
	elseif ns.db.fade and not MouseOnMap() then
		SetAlpha(ns.db.fadeAlpha)
	else
		SetAlpha(1)
	end
end

local function SetupFade()
	fader = CreateFrame("Frame", nil, WorldMapFrame)
	fader:Hide()
	fader:SetScript("OnUpdate", FadeUpdate)
	fader:SetScript("OnHide", function() SetAlpha(1) end)
	-- moving: the check starts (the map shows it only while open); stopping ends it
	ns:RegisterEvent("PLAYER_STARTED_MOVING", function()
		if ns.db.fade then
			LeaveGameFader()
			fader:Show()
		end
	end)
	ns:RegisterEvent("PLAYER_STOPPED_MOVING", function() fader:Hide() end)
	WorldMapFrame:HookScript("OnShow", function()
		-- (after the game's OnShow signed the map up; once more next frame, should it wait a frame)
		LeaveGameFader()
		F:NextFrame("MapLeaveGameFader", LeaveGameFader)
		if ns.db.fade and IsPlayerMoving() then fader:Show() end
	end)
	MapFrame:ApplyGameFade()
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

-- The drag strip's left end: the window's edge on our window skin (Blizzard/WorldMap.lua, once
-- it really dressed the frame: no portrait), else after the game's portrait; and after the
-- game's help button ("?") while it shows (its click area must stay its own).
local function HandleLeft()
	local skin = F.Skins and F.Skins.modules and F.Skins.modules.worldmap
	local left = (skin and skin.dressed) and 4 or 60
	local border = WorldMapFrame.BorderFrame
	local tutorial = border and border.Tutorial
	if tutorial and tutorial:IsShown() then
		local right, mapLeft = F.Readable(tutorial:GetRight()), F.Readable(WorldMapFrame:GetLeft())
		if type(right) == "number" and type(mapLeft) == "number" then
			left = math.max(left, math.ceil(right - mapLeft) + 2)
		end
	end
	return left
end

local function PlaceHandle()
	if handle then
		handle:SetPoint("TOPLEFT", WorldMapFrame, "TOPLEFT", HandleLeft(), 0)
	end
end

local function SetupMove()
	WorldMapFrame:SetMovable(true)
	WorldMapFrame:SetClampedToScreen(true)

	-- a strip over the title bar (its 25 px; the close and maximize buttons, the right 57 px,
	-- left uncovered; its left end: HandleLeft, again on each opening and size mode change)
	handle = CreateFrame("Frame", nil, WorldMapFrame.BorderFrame or WorldMapFrame)
	handle:SetPoint("TOPLEFT", WorldMapFrame, "TOPLEFT", HandleLeft(), 0)
	handle:SetPoint("TOPRIGHT", WorldMapFrame, "TOPRIGHT", -60, 0)
	handle:SetHeight(24)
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

	-- the game places the map again when it opens and when its size mode changes; the strip's
	-- left end follows the skin and the help button (one hook each, both in order)
	local function Placed()
		ApplyPlacement()
		PlaceHandle()
	end
	WorldMapFrame:HookScript("OnShow", Placed)
	if WorldMapFrame.SynchronizeDisplayState then
		hooksecurefunc(WorldMapFrame, "SynchronizeDisplayState", Placed)
	end
	local tutorial = WorldMapFrame.BorderFrame and WorldMapFrame.BorderFrame.Tutorial
	if tutorial and tutorial.HookScript then
		tutorial:HookScript("OnShow", PlaceHandle)
		tutorial:HookScript("OnHide", PlaceHandle)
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
