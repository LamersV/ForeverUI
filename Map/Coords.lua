--[[
	ForeverMap: coordinates of the player and of the cursor on the world map,
	and of the player below the minimap.

	The world map line updates only while the map is open; the minimap one
	five times a second, writing the text only when it changes.
--]]

local _, F = ...
local ns = F.Map
local L = ns.L

F.AddStrings({
	-- coordinates
	PLAYER = "Player",
	CURSOR = "Cursor",
}, {
	PLAYER = "Jogador",
	CURSOR = "Cursor",
})

local T = F.Theme

local format = string.format


--[[ World map ]]--

local bar, text
local lastTick -- (ns.MapTick: on the same frames as our map's hover and the levels' line)
local lastText

-- Positions in tenths of a percent, as shown: the line is rebuilt only when one changes.
local lastKey
local function Tenth(value)
	return value and math.floor(value * 1000 + 0.5) or -1
end

local function MapLine()
	local mapID = ns.ShownMapID()
	local px, py = ns.PlayerPosition(mapID)
	local cx, cy = ns.MapCursor()
	if not (cx and cx >= 0 and cx <= 1 and cy and cy >= 0 and cy <= 1) then
		cx, cy = nil, nil
	end
	local key = ((Tenth(px) * 1001 + Tenth(py)) * 1001 + Tenth(cx)) * 1001 + Tenth(cy)
	if key == lastKey then return lastText end
	lastKey = key

	local player
	if px then
		player = T.Paint("textMuted", L.PLAYER) .. " " .. T.Paint("text", format("%.1f, %.1f", px * 100, py * 100))
	else
		player = T.Paint("textMuted", L.PLAYER) .. " " .. T.Paint("textDisabled", "--")
	end

	if cx then
		return player .. "     " .. T.Paint("textMuted", L.CURSOR) .. " "
			.. T.Paint("accent", format("%.1f, %.1f", cx * 100, cy * 100))
	end
	return player
end

local EVERY = 0.05

local function OnUpdate()
	local tick = ns.MapTick(EVERY)
	if tick == lastTick then return end
	lastTick = tick
	local line = MapLine()
	if line ~= lastText then
		lastText = line
		text:SetText(line)
		bar:SetWidth(text:GetStringWidth() + 2 * ns.CARD.padX)
	end
end

-- The map's see-through card (Core.lua, MapCard) at the bottom middle of the map: the player's
-- position, and the cursor's in the accent colour while it is over the map.
local BAR_HEIGHT, BAR_BOTTOM = ns.CARD.height, ns.CARD.gap

local function CreateMapBar()
	local scroll = WorldMapFrame.ScrollContainer
	if not scroll then return end
	-- as wide as its text (OnUpdate), in the middle: the corners keep the map's own buttons
	bar = CreateFrame("Frame", nil, scroll)
	bar:SetPoint("BOTTOM", 0, BAR_BOTTOM)
	bar:SetSize(2 * ns.CARD.padX, BAR_HEIGHT)
	bar:SetFrameLevel(scroll:GetFrameLevel() + 500)
	ns.MapCard(bar)
	text = T.Text(bar, "SmallText", "OVERLAY")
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
Coords.BAR_SPACE = BAR_HEIGHT + BAR_BOTTOM -- what the zone levels line (ZoneLevels.lua) sits above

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
			-- above the compass' S when it is drawn (Minimap\Core.lua)
			local compass = ns.Minimap and ns.Minimap.HasCompass and ns.Minimap:HasCompass()
			mini.Text:ClearAllPoints()
			mini.Text:SetPoint("BOTTOM", 0, compass and T.space.lg + T.space.xs or 6)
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
	Coords:Refresh()
	for _, event in ipairs({"ZONE_CHANGED", "ZONE_CHANGED_INDOORS", "ZONE_CHANGED_NEW_AREA", "PLAYER_ENTERING_WORLD"}) do
		ns:RegisterEvent(event, ZoneChanged)
	end
end)
