--[[
	ForeverMap: coordinates of the player and of the cursor on the world map,
	and of the player below the minimap.

	The world map line updates only while the map is open; the minimap one
	five times a second, writing the text only when it changes.
--]]

local _, ns = ...
local L = ns.L

local format = string.format


--[[ World map ]]--

local bar, text
local elapsed = 0
local lastText

-- Positions in tenths of a percent, as shown: the line is rebuilt only when one changes.
local lastKey
local function Tenth(value)
	return value and math.floor(value * 1000 + 0.5) or -1
end

local function MapLine()
	local mapID = WorldMapFrame:GetMapID()
	local px, py = ns.PlayerPosition(mapID)
	local cx, cy
	local scroll = WorldMapFrame.ScrollContainer
	if scroll and scroll:IsMouseOver() and scroll.GetNormalizedCursorPosition then
		cx, cy = scroll:GetNormalizedCursorPosition()
		if not (cx and cx >= 0 and cx <= 1 and cy and cy >= 0 and cy <= 1) then
			cx, cy = nil, nil
		end
	end
	local key = ((Tenth(px) * 1001 + Tenth(py)) * 1001 + Tenth(cx)) * 1001 + Tenth(cy)
	if key == lastKey then return lastText end
	lastKey = key

	local player
	if px then
		player = format("%s |cffffffff%.1f, %.1f|r", L.PLAYER, px * 100, py * 100)
	else
		player = L.PLAYER .. " |cff999999--|r"
	end

	if cx then
		return format("%s     %s |cffffffff%.1f, %.1f|r", player, L.CURSOR, cx * 100, cy * 100)
	end
	return player
end

local function OnUpdate(_, delta)
	elapsed = elapsed + delta
	if elapsed < 0.05 then return end
	elapsed = 0
	local line = MapLine()
	if line ~= lastText then
		lastText = line
		text:SetText(line)
		bar:SetWidth(text:GetStringWidth() + 24)
	end
end

local function CreateMapBar()
	local scroll = WorldMapFrame.ScrollContainer
	if not scroll then return end
	-- as wide as its text, in the middle: the corners keep the game's own buttons and coordinates
	bar = CreateFrame("Frame", nil, scroll)
	bar:SetPoint("BOTTOM")
	bar:SetSize(200, 20)
	bar:SetFrameLevel(scroll:GetFrameLevel() + 500)
	local background = bar:CreateTexture(nil, "BACKGROUND")
	background:SetAllPoints()
	background:SetColorTexture(0, 0, 0, 0.55)
	text = bar:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	text:SetPoint("CENTER")
	bar:SetScript("OnUpdate", OnUpdate)
end


--[[ Minimap ]]--

-- Written in the minimap's zone line when it is on (Minimap.lua), else at the
-- bottom of the minimap.
local mini, miniText, ticker
local miniMap, miniLast

local function UpdateMinimap()
	local x, y = ns.PlayerPosition(miniMap)
	local line = x and format("%.1f, %.1f", x * 100, y * 100) or ""
	if line ~= miniLast then
		miniLast = line
		miniText:SetText(line)
	end
end

local function ZoneChanged()
	miniMap = C_Map.GetBestMapForUnit("player")
end

local function MinimapTarget()
	local line = ns.Minimap and ns.Minimap:GetCoordsText()
	if line then return line end
	if not mini then
		mini = CreateFrame("Frame", nil, Minimap)
		mini:SetAllPoints()
		mini:SetFrameLevel(Minimap:GetFrameLevel() + 5)
		mini.Text = mini:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
		mini.Text:SetPoint("BOTTOM", 0, 6)
		mini.Text:SetShadowOffset(1, -1)
	end
	return mini.Text
end


--[[ Settings ]]--

local Coords = {}
ns.Coords = Coords

function Coords:Refresh()
	if ns.db.coordsMap and not bar then
		CreateMapBar()
	end
	if ns.ZoneLevels and ns.ZoneLevels.Place then
		ns.ZoneLevels:Place() -- the zone's levels sit just above this bar, or in its place
	end
	if bar then
		bar:SetShown(ns.db.coordsMap)
	end

	-- MapUtils already writes them under the minimap
	if ns.db.coordsMinimap and not C_AddOns.IsAddOnLoaded("MapUtils") then
		miniText = MinimapTarget()
		if mini then
			mini:SetShown(miniText == mini.Text)
		end
		miniLast = nil
		ZoneChanged()
		UpdateMinimap()
		ticker = ticker or C_Timer.NewTicker(0.2, UpdateMinimap)
	else
		if ticker then
			ticker:Cancel()
			ticker = nil
		end
		if miniText then
			miniText:SetText("")
		end
		miniLast = nil
		if mini then
			mini:Hide()
		end
	end
end

ns:On("Login", function()
	-- the game already writes the player's coordinates under the minimap: ours
	-- inside it only doubled them. Turned off once; the option turns them back on.
	if not ns.db.coordsMinimapChecked then
		ns.db.coordsMinimapChecked = true
		ns.db.coordsMinimap = false
	end
	-- the same on the world map: the game writes the player's and the cursor's coordinates in
	-- its bottom left corner. Turned off once; the option turns them back on.
	if not ns.db.coordsMapChecked then
		ns.db.coordsMapChecked = true
		ns.db.coordsMap = false
	end
	Coords:Refresh()
	for _, event in ipairs({"ZONE_CHANGED", "ZONE_CHANGED_INDOORS", "ZONE_CHANGED_NEW_AREA", "PLAYER_ENTERING_WORLD"}) do
		ns:RegisterEvent(event, ZoneChanged)
	end
end)
