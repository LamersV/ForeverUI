--[[
	ForeverMap: the minimap's zoom range and pins (see Core.lua).

	The minimap's width in yards at each zoom (also past the game's widest, with our own
	minimap), and the world map's pins nearby drawn on it.
--]]

local _, F = ...
local ns = F.Map
local L = ns.L
local MiniMap = ns.Minimap
local S = ns.MinimapState

local ZONE = Enum.UIMapType and Enum.UIMapType.Zone or 3
local abs, sin, cos, min, max, floor = math.abs, math.sin, math.cos, math.min, math.max, math.floor
local issecret = ns.issecret


--[[ Zoom range ]]--

-- Minimap diameter in yards, by zoom level.
local OUTDOOR = {466 + 2 / 3, 400, 333 + 1 / 3, 266 + 2 / 3, 200, 133 + 1 / 3}
local INDOOR = {300, 240, 180, 120, 80, 50}
MiniMap.OUTDOOR = OUTDOOR -- (also OwnMinimap.lua's)

-- Past the game's widest zoom: more of the map, wheeling out once the game's zoom is all
-- the way out. Only while our own minimap (OwnMinimap.lua) covers the game's: it draws the
-- squares itself, the game's cannot show more. The game's zoom stays at its widest.
local EXTRA_OUT = {600, 800, 1066 + 2 / 3}
MiniMap.extraOut = 0

local function OwnCovers()
	return ns.OwnMinimap and ns.OwnMinimap:IsCovering()
end

-- The minimap's width in yards now (ours, past the game's zoom, included).
-- Maps under the ground that the game counts as outdoors (IsIndoors is false there) while its
-- minimap shows the city's own map at its indoor scale: our own minimap stays off there
-- (OwnMinimap.lua), and the pins and the ping use the indoor scale too (at the outdoor one the
-- pins sat at about two thirds of their distance and seemed to follow the player).
local UNDERGROUND = {
	[1458] = true, -- Undercity (classic map ID)
	[90] = true, -- Undercity (later clients)
}
local underground = false

function MiniMap:CheckUnderground()
	local mapID = C_Map.GetBestMapForUnit("player")
	underground = type(mapID) == "number" and not issecret(mapID) and UNDERGROUND[mapID] or false
	return underground
end

function MiniMap:IsUnderground()
	return underground
end

-- The game's minimap at its indoor scale: indoors, or under the ground
function MiniMap:IsIndoorView()
	return (IsIndoors and IsIndoors()) or underground
end

for _, event in ipairs({"ZONE_CHANGED_NEW_AREA", "ZONE_CHANGED", "ZONE_CHANGED_INDOORS", "PLAYER_ENTERING_WORLD"}) do
	ns:RegisterEvent(event, function() MiniMap:CheckUnderground() end)
end

function MiniMap.Diameter(zoom, indoor)
	if indoor then
		return INDOOR[zoom + 1] or INDOOR[1]
	end
	if zoom == 0 and MiniMap.extraOut > 0 and OwnCovers() then
		return EXTRA_OUT[MiniMap.extraOut]
	end
	return OUTDOOR[zoom + 1] or OUTDOOR[1]
end

-- Inside the minimap's shape (square: the square minimap), half its side or radius less what a
-- mark needs. (The pins here, the group's marks on our own minimap: OwnMinimap.lua.)
function MiniMap.Inside(dx, dy, half, square)
	if square then
		return abs(dx) <= half and abs(dy) <= half
	end
	return dx * dx + dy * dy <= half * half
end

function MiniMap:CanZoomOutMore()
	return OwnCovers() and self.extraOut < #EXTRA_OUT
end

function MiniMap:IsZoomedOutMore()
	return self.extraOut > 0 and OwnCovers() or false
end

function MiniMap:SetExtraOut(level)
	level = max(0, min(#EXTRA_OUT, level))
	if level == self.extraOut then return end
	self.extraOut = level
	local seconds = ns.db.miniZoomReset
	if level > 0 and seconds > 0 then
		ns:Defer("miniZoom", function()
			MiniMap:SetExtraOut(0)
			if Minimap:GetZoom() ~= 0 then Minimap:SetZoom(0) end
		end, seconds)
	end
	self:UpdatePins(true)
end


--[[ Pins ]]--

local PIN_SIZE = 22

local pinLayer, updater
local candidates = {} -- {entry, x, y, continent} with world positions; the tables are reused
local numCandidates = 0
local builtFor -- zone map the candidates were collected for
local pinsDirty = true -- a provider changed: collect again even in the same zone
local worldCache = {} -- mapID -> {[x, y key] = {x, y, continent} or false}; map positions never move
local pins = {}
local shown = 0
local rotate = false
local trackContext = {} -- (IsTracked's state for one pass: see Pins.lua's providers)
local near = {} -- candidates near the player (array) and where they were picked (x, y, reach, instance)
local numNear = 0
local NEAR_MARGIN = 50 -- yards

-- Whether the minimap turns with the character (the game's option), kept up to date.
function MiniMap:IsRotating()
	return rotate
end
local last = {}
local vector

local function PinEnter(pin)
	local entry = pin.list[1]
	pin.hover = true
	pin.tipEntry = entry
	ns.PinArt(pin, entry)
	GameTooltip:SetOwner(pin, "ANCHOR_LEFT")
	entry.provider:Tooltip(pin, pin.list)
	GameTooltip:AddLine(" ")
	GameTooltip:AddLine(entry.provider.miniHint or L.MINI_PIN_HINT, 0.6, 0.6, 0.6)
	GameTooltip:Show()
end

local function PinLeave(pin)
	pin.hover = nil
	if pin.list[1] then ns.PinArt(pin, pin.list[1]) end
	GameTooltip_Hide()
end

-- As on the world map (Pins.lua): the provider's own click first (a marker's menu, a pier's
-- other end, a quest selected), else the left button sets the waypoint.
local function PinClick(pin, button)
	local entry = pin.list[1]
	if not entry then return end
	local provider = entry.provider
	if provider and provider.OnClick and provider:OnClick(pin, button, entry) then
		if GameTooltip:IsOwned(pin) then PinEnter(pin) end -- (what the click changed, as the selected quest)
		return
	end
	if button == "LeftButton" and entry.wmap then
		ns:ToggleWaypoint(entry.wmap, entry.wx, entry.wy)
	end
end

local function GetPin(index)
	local pin = pins[index]
	if pin then return pin end
	pin = CreateFrame("Button", nil, pinLayer)
	pin:SetSize(PIN_SIZE, PIN_SIZE)
	pin:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	pin.Icon = ns.NoSnap(pin:CreateTexture(nil, "ARTWORK"))
	pin.Icon:SetAllPoints()
	pin:SetScript("OnEnter", PinEnter)
	pin:SetScript("OnLeave", PinLeave)
	pin:SetScript("OnClick", PinClick)
	pin.list = {}
	pins[index] = pin
	return pin
end

local function HidePins(from)
	for i = from, shown do
		pins[i]:Hide()
	end
	shown = min(shown, from - 1)
end

-- Places the pins around the player. force: redo even if nothing moved.
function MiniMap:UpdatePins(force)
	if not pinLayer or numCandidates == 0 then return end
	local px, py, _, instance = UnitPosition("player")
	if not px or issecret(px) or issecret(py) then
		HidePins(1)
		last.x, near.x = nil, nil -- (picked again when the position is back)
		return
	end
	if instance and issecret(instance) then instance = nil end
	local zoom = Minimap:GetZoom()
	local indoor = MiniMap:IsIndoorView() and true or false
	local facing = rotate and GetPlayerFacing and GetPlayerFacing() or 0
	if issecret(facing) then facing = 0 end
	local diameter = MiniMap.Diameter(zoom, indoor)
	if not force and px == last.x and py == last.y and diameter == last.diameter and facing == last.facing then
		return
	end
	last.x, last.y, last.diameter, last.facing = px, py, diameter, facing

	local half = Minimap:GetWidth() / 2
	local perYard = half * 2 / diameter
	local square = ns.db.miniSquare
	local s, c = sin(facing), cos(facing)
	local scale = ns.db.miniPinScale * (MiniMap.iconScale or 1) -- (read here: the size option applies at once)

	-- The zone's candidates close enough to come into sight, picked again only after a
	-- walk of NEAR_MARGIN yards: each frame then looks at those few, not the whole zone.
	local reach = diameter / 2 * 1.42 + NEAR_MARGIN -- (1.42: the corners, also when turned)
	if force or not near.x or near.reach ~= reach or near.instance ~= instance
		or abs(px - near.x) > NEAR_MARGIN or abs(py - near.y) > NEAR_MARGIN then
		near.x, near.y, near.reach, near.instance = px, py, reach, instance
		numNear = 0
		for i = 1, numCandidates do
			local candidate = candidates[i]
			if (not candidate.continent or not instance or candidate.continent == instance)
				and abs(candidate.x - px) <= reach and abs(candidate.y - py) <= reach then
				numNear = numNear + 1
				near[numNear] = candidate
			end
		end
		for i = numNear + 1, #near do
			near[i] = nil
		end
	end

	local count = 0
	wipe(trackContext) -- (the selection read once for this pass: Quests:IsTracked)
	for i = 1, numNear do
		local candidate = near[i]
		-- world x grows to the north and world y to the west
		local dx = (py - candidate.y) * perYard
		local dy = (candidate.x - px) * perYard
		if facing ~= 0 then
			dx, dy = dx * c + dy * s, dy * c - dx * s
		end
		-- (inside with room for the pin at its own size)
		local edge = half - PIN_SIZE * scale * (candidate.entry.miniScale or 1) / 2
		if MiniMap.Inside(dx, dy, edge, square) then
			count = count + 1
			local pin = GetPin(count)
			local entry = candidate.entry
			-- selected like on the map (the selected quest: its light badge), for providers that say
			local provider = entry.provider
			local tracked = provider and provider.IsTracked and provider:IsTracked(entry, trackContext) and true or false
			-- its look only when the pin now shows another entry or selection: walking, it only moves
			if force or pin.list[1] ~= entry or pin.tracked ~= tracked then
				pin.list[1] = entry
				pin.tracked = tracked
				ns.PinArt(pin, entry)
				-- quest pins (givers, turn-ins) and the important ones (rares, corpse, waypoint)
				-- one level over the rest (town services), so they are drawn on top
				local front = (entry.giver or entry.questID or (entry.level or 0) >= 2) and 1 or 0
				if pin.front ~= front then
					pin.front = front
					pin:SetFrameLevel(pinLayer:GetFrameLevel() + 1 + front)
				end
				local desaturated = entry.desaturate and true or false
				if pin.desaturated ~= desaturated then
					pin.desaturated = desaturated
					pin.Icon:SetDesaturated(desaturated)
				end
				-- the tooltip again only when the pin now shows another entry
				if pin.tipEntry ~= entry and GameTooltip:IsOwned(pin) then PinEnter(pin) end
			end
			local pinScale = scale * (entry.miniScale or 1)
			if pin.scale ~= pinScale then
				pin.scale = pinScale
				pin:SetScale(pinScale)
			end
			pin:ClearAllPoints()
			pin:SetPoint("CENTER", Minimap, "CENTER", dx / pinScale, dy / pinScale)
			pin:Show()
		end
	end
	if count < shown then
		HidePins(count + 1)
	end
	shown = count
end

-- The zone map you are in (a subzone's or a town's parent zone), as its map info.
local function ZoneMap()
	local mapID = C_Map.GetBestMapForUnit("player")
	local info = mapID and C_Map.GetMapInfo(mapID)
	while info and info.mapType and info.mapType > ZONE and info.parentMapID and info.parentMapID > 0 do
		info = C_Map.GetMapInfo(info.parentMapID)
	end
	if info and info.mapType == ZONE then
		return info
	end
end

MiniMap.ZoneMap = ZoneMap

-- World position of a map point, worked out once.
local function WorldPos(mapID, x, y)
	local byMap = worldCache[mapID]
	if not byMap then
		byMap = {}
		worldCache[mapID] = byMap
	end
	local key = floor(x * 100000 + 0.5) * 1000000 + floor(y * 100000 + 0.5)
	local pos = byMap[key]
	if pos == nil then
		vector = vector or CreateVector2D(0, 0)
		vector:SetXY(x, y)
		local continent, world = C_Map.GetWorldPosFromMapPos(mapID, vector)
		pos = world and {world.x, world.y, continent} or false
		byMap[key] = pos
	end
	return pos
end

local collectProvider, collectMap
local function AddCandidate(entry)
	entry.provider = collectProvider
	entry.wmap = entry.wmap or collectMap
	entry.wx, entry.wy = entry.wx or entry.x, entry.wy or entry.y
	local pos = WorldPos(entry.wmap, entry.wx, entry.wy)
	if pos then
		numCandidates = numCandidates + 1
		local candidate = candidates[numCandidates]
		if not candidate then
			candidate = {}
			candidates[numCandidates] = candidate
		end
		candidate.entry, candidate.x, candidate.y, candidate.continent = entry, pos[1], pos[2], pos[3]
	end
end

local function RebuildPins()
	if not pinLayer then return end
	-- (the world map's pins by option; those only for the minimap, as the town services, always)
	local info = ZoneMap()
	local mapID = info and info.mapID
	if not pinsDirty and mapID == builtFor then return end -- only the subzone changed
	pinsDirty, builtFor = false, mapID

	local before = numCandidates
	numCandidates = 0
	if info then
		collectMap = mapID
		for _, provider in ipairs(ns.Pins:GetProviders()) do
			if not provider.worldOnly and (ns.db.miniPins or provider.miniOnly) and provider:IsEnabled() then
				collectProvider = provider
				provider:Collect(mapID, info, AddCandidate)
			end
		end
		collectProvider = nil
	end
	for i = numCandidates + 1, before do
		candidates[i].entry = nil -- let the old entries go
	end
	-- the near ones are picked again from the new list (they may hold released entries)
	near.x, numNear = nil, 0
	updater:SetShown(numCandidates > 0)
	if numCandidates == 0 then
		HidePins(1)
	else
		MiniMap:UpdatePins(true)
	end
end

-- dirty false: only the zone may have changed.
function MiniMap:RefreshPins(dirty)
	if not pinLayer then return end
	if dirty ~= false then
		pinsDirty = true
	end
	ns:Defer("miniPins", RebuildPins, 0.5) -- quest log events come in bursts
end

function S.SetupPins()
	pinLayer = CreateFrame("Frame", nil, Minimap)
	pinLayer:SetAllPoints()
	pinLayer:SetFrameLevel(Minimap:GetFrameLevel() + 4)
	S.pinLayer = pinLayer

	updater = CreateFrame("Frame", nil, pinLayer)
	updater:Hide()
	-- every frame, as the terrain moves (a few times a second left the pins trailing it in small
	-- jumps); standing still it stops at the first check, and walking only the near ones move
	updater:SetScript("OnUpdate", function()
		MiniMap:UpdatePins()
	end)

	rotate = GetCVar("rotateMinimap") == "1"
	ns:RegisterEvent("CVAR_UPDATE", function(_, name)
		if name == "rotateMinimap" or name == "ROTATE_MINIMAP" then
			rotate = GetCVar("rotateMinimap") == "1"
			MiniMap:UpdatePins(true)
		end
	end)
	for _, event in ipairs({"ZONE_CHANGED_NEW_AREA", "PLAYER_ENTERING_WORLD", "ZONE_CHANGED", "ZONE_CHANGED_INDOORS"}) do
		ns:RegisterEvent(event, function() MiniMap:RefreshPins(false) end)
	end
	ns:On("PinsDirty", function() MiniMap:RefreshPins() end)
	-- another quest selected: its pin's look (and the one it left) at once
	ns:RegisterEvent("SUPER_TRACKING_CHANGED", function() MiniMap:UpdatePins(true) end)
	MiniMap:RefreshPins()
end
