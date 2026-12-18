--[[
	ForeverMap: the minimap's zoom range and pins (see Core.lua).

	The minimap's width in yards at each zoom (the game's own answer when it gives one; also past
	its widest, with our own minimap), and the world map's pins nearby drawn on it: those of your
	zone and of the zones beside it (a place just over the border shows before you cross), the
	places of one kind close together sharing a pin with how many they are.
--]]

local _, F = ...
local ns = F.Map
local L = ns.L
local T = F.Theme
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

-- The game's own minimap width in yards: what it says it shows now (C_Minimap.GetViewRadius, for
-- the zoom it is at: under the ground and in any place it draws at its indoor scale too), else the
-- table above. Its answer is taken only near the table's (within a fifth): a value of another
-- meaning, or the outdoor scale under the ground where the game draws the indoor one, would put
-- every pin out of place. (/foui map raio compares them.)
local function LiveDiameter(zoom, indoor)
	if not (C_Minimap and C_Minimap.GetViewRadius) or Minimap:GetZoom() ~= zoom then return end
	local ok, radius = pcall(C_Minimap.GetViewRadius)
	if not ok or type(radius) ~= "number" or issecret(radius) then return end
	local listed = (indoor and INDOOR or OUTDOOR)[zoom + 1] or OUTDOOR[1]
	local diameter = radius * 2
	if diameter >= listed * 0.8 and diameter <= listed * 1.25 then
		return diameter
	end
end

function MiniMap.GameDiameter(zoom, indoor)
	local live = LiveDiameter(zoom, indoor)
	if live then return live end
	if indoor then
		return INDOOR[zoom + 1] or INDOOR[1]
	end
	return OUTDOOR[zoom + 1] or OUTDOOR[1]
end

-- What our pins and our own minimap show across: the game's, or ours past its widest zoom.
function MiniMap.Diameter(zoom, indoor)
	if not indoor and zoom == 0 and MiniMap.extraOut > 0 and OwnCovers() then
		return EXTRA_OUT[MiniMap.extraOut]
	end
	return MiniMap.GameDiameter(zoom, indoor)
end

-- /foui map raio: the game's answer next to the table, at the zoom it is at.
function MiniMap.ReportRadius()
	local zoom = Minimap:GetZoom()
	local indoor = MiniMap:IsIndoorView() and true or false
	local ok, radius = false, nil
	if C_Minimap and C_Minimap.GetViewRadius then ok, radius = pcall(C_Minimap.GetViewRadius) end
	local listed = (indoor and INDOOR or OUTDOOR)[zoom + 1]
	ns:Print(("minimap zoom %d (%s%s): the game says %s yards across, the table %s; in use %s"):format(zoom,
		indoor and "indoor scale" or "outdoors", underground and ", under the ground" or "",
		ok and type(radius) == "number" and ("%.1f"):format(radius * 2) or "nothing",
		listed and ("%.1f"):format(listed) or "-", ("%.1f"):format(MiniMap.Diameter(zoom, indoor))))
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

local pinLayer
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
	pin.tipEntry, pin.tipCount = entry, #pin.list
	ns.PinArt(pin, entry)
	GameTooltip:SetOwner(pin, "ANCHOR_LEFT")
	entry.provider:Tooltip(pin, pin.list)
	GameTooltip:AddLine(" ")
	local r, g, b = T.RGBA("textMuted")
	GameTooltip:AddLine(entry.provider.miniHint or L.MINI_PIN_HINT, r, g, b)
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
		-- (an entry that has a name gives it to the marker in the world: WorldMarker.lua)
		local name = entry.provider and entry.provider.Name and entry.provider:Name(entry) or entry.name
		ns:ToggleWaypoint(entry.wmap, entry.wx, entry.wy, type(name) == "string" and name or nil, true)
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
	-- how many places the pin holds (several of one kind close together: one pin)
	pin.Count = pin:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
	pin.Count:SetPoint("BOTTOMRIGHT", T.space.xs, -2)
	pin:SetScript("OnEnter", PinEnter)
	pin:SetScript("OnLeave", PinLeave)
	pin:SetScript("OnClick", PinClick)
	pin.list = {} -- the entries it shows (its tooltip lists them all)
	pin.next = {} -- the entries gathered for it in a pass (swapped with list at the end)
	pins[index] = pin
	return pin
end

local function HidePins(from)
	for i = from, shown do
		pins[i]:Hide()
	end
	shown = min(shown, from - 1)
end

-- Places close together on the minimap share a pin, as on the world map: those of one provider
-- whose entries cluster (entry.cluster or clusterKey: quest givers, town services, flight
-- masters...) closer than a pin, the first one's mark with how many they are, all of them in its
-- tooltip. The rest (the selected quest, the corpse, the waypoint) stay alone, over them.
-- (provider, cell of the minimap) -> the pin index of the group started there, for one pass.
local groupAt = {}
local CELL_KEY = 1000 -- cells of a pin's width: a few dozen across the minimap, offset to stay positive
local CELL_OFFSET = CELL_KEY / 2

local function GroupBase(entry)
	if entry.cluster or entry.clusterKey then
		local provider = entry.provider
		return (provider and provider.index or 0) * CELL_KEY * CELL_KEY
	end
end

local function CellKey(base, cx, cy)
	return base + (cx + CELL_OFFSET) * CELL_KEY + (cy + CELL_OFFSET)
end

-- The pin, among those started in the entry's cell and the 8 around it, whose first place is closer
-- than cell (a grid alone would split two places a pixel apart on each side of a cell line).
local function NearPin(base, cx, cy, dx, dy, cell)
	for gx = -1, 1 do
		for gy = -1, 1 do
			local index = groupAt[CellKey(base, cx + gx, cy + gy)]
			local pin = index and pins[index]
			if pin and abs(pin.dx - dx) < cell and abs(pin.dy - dy) < cell then return pin end
		end
	end
end

-- Places the pins around the player. force: redo even if nothing moved. now: the engine's reading
-- (Core.lua), when called by it; else a fresh one.
function MiniMap:UpdatePins(force, now)
	if not pinLayer or numCandidates == 0 then return end
	now = now or ns.Engine.Read(force)
	local px, py, instance = now.x, now.y, now.instance
	if not px or ns.Engine:IsPaused() then
		HidePins(1)
		last.x, near.x = nil, nil -- (picked again when the position is back)
		return
	end
	local zoom = now.zoom
	local indoor = (now.indoors or underground) and true or false
	local facing = rotate and now.facing or 0
	-- (standing still, this is where it stops: the width in yards, which asks the game, only after;
	-- our own zoom past the game's, SetExtraOut, and the zone's pins, RebuildPins, force a pass)
	if not force and px == last.x and py == last.y and zoom == last.zoom and indoor == last.indoor
		and facing == last.facing then
		return
	end
	last.x, last.y, last.zoom, last.indoor, last.facing = px, py, zoom, indoor, facing
	local diameter = MiniMap.Diameter(zoom, indoor)

	local half = Minimap:GetWidth() / 2
	local perYard = half * 2 / diameter
	local square = ns.db.miniSquare
	local s, c = sin(facing), cos(facing)
	local scale = ns.db.miniPinScale * (MiniMap.iconScale or 1) -- (read here: the size option applies at once)
	local alpha = ns.db.miniPinAlpha or 1
	local cell = PIN_SIZE * scale * 0.8 -- (closer than most of a pin: they would cover each other)

	-- The candidates close enough to come into sight, picked again only after a walk of
	-- NEAR_MARGIN yards: each frame then looks at those few, not the zone and its neighbors.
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

	-- gathered: each place in sight into a pin, a new one or the group of its kind it is close to
	local count = 0
	wipe(groupAt)
	for i = 1, numNear do
		local candidate = near[i]
		local entry = candidate.entry
		-- world x grows to the north and world y to the west
		local dx = (py - candidate.y) * perYard
		local dy = (candidate.x - px) * perYard
		if facing ~= 0 then
			dx, dy = dx * c + dy * s, dy * c - dx * s
		end
		-- (inside with room for the pin at its own size)
		local edge = half - PIN_SIZE * scale * (entry.miniScale or 1) / 2
		if MiniMap.Inside(dx, dy, edge, square) then
			local base = GroupBase(entry)
			local pin, key
			if base then
				local cx, cy = floor(dx / cell), floor(dy / cell)
				pin = NearPin(base, cx, cy, dx, dy, cell)
				key = CellKey(base, cx, cy)
			end
			if pin then
				pin.n = pin.n + 1
				pin.next[pin.n] = entry
			else
				count = count + 1
				pin = GetPin(count)
				pin.n, pin.dx, pin.dy = 1, dx, dy
				pin.next[1] = entry
				if key and not groupAt[key] then groupAt[key] = count end
			end
		end
	end

	-- shown: a pin's look only when it holds other places or another selection (walking, it only
	-- moves), its place each time
	wipe(trackContext) -- (the selection read once for this pass: Quests:IsTracked)
	for i = 1, count do
		local pin = pins[i]
		local list, n = pin.next, pin.n
		for j = n + 1, #list do list[j] = nil end
		local entry = list[1]
		-- selected like on the map (the selected quest: its light badge), for providers that say
		local tracked = false
		for j = 1, n do
			local item = list[j]
			local provider = item.provider
			if provider and provider.IsTracked and provider:IsTracked(item, trackContext) then
				tracked = true
				break
			end
		end
		local changed = force or pin.list[1] ~= entry or pin.shownCount ~= n or pin.tracked ~= tracked
		pin.list, pin.next = list, pin.list
		if changed then
			pin.shownCount, pin.tracked = n, tracked
			ns.PinArt(pin, entry)
			pin.Count:SetText(n > 1 and n or "")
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
			-- the tooltip again only when the pin now shows other places
			if GameTooltip:IsOwned(pin) and (pin.tipEntry ~= entry or pin.tipCount ~= n) then PinEnter(pin) end
		end
		if pin.alpha ~= alpha then
			pin.alpha = alpha
			pin:SetAlpha(alpha)
		end
		local pinScale = scale * (entry.miniScale or 1)
		if pin.scale ~= pinScale then
			pin.scale = pinScale
			pin:SetScale(pinScale)
		end
		pin:ClearAllPoints()
		pin:SetPoint("CENTER", Minimap, "CENTER", pin.dx / pinScale, pin.dy / pinScale)
		pin:Show()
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

-- The zones beside yours whose places may come into sight on the minimap before you cross into
-- them (the flight master, the dungeon's entrance just over the border): those of the same
-- continent whose world rectangle lies closer than the minimap's widest reach (its corners, past
-- the game's widest zoom). Worked out once per zone.
local CONTINENT = Enum.UIMapType and Enum.UIMapType.Continent or 2
local NEIGHBOR_YARDS = EXTRA_OUT[#EXTRA_OUT] / 2 * 1.42 + NEAR_MARGIN
local neighborsOf = {}

local function ContinentOf(info)
	local guard = 0
	while info and info.mapType ~= CONTINENT and info.parentMapID and info.parentMapID > 0 and guard < 10 do
		info = C_Map.GetMapInfo(info.parentMapID)
		guard = guard + 1
	end
	return info and info.mapType == CONTINENT and info.mapID or nil
end

-- How far apart two world rectangles are (yards, 0 when they touch or overlap).
local function Gap(a, b)
	local ax1, ax2 = min(a[1], a[1] + a[3]), max(a[1], a[1] + a[3])
	local ay1, ay2 = min(a[2], a[2] + a[4]), max(a[2], a[2] + a[4])
	local bx1, bx2 = min(b[1], b[1] + b[3]), max(b[1], b[1] + b[3])
	local by1, by2 = min(b[2], b[2] + b[4]), max(b[2], b[2] + b[4])
	return max(0, max(ax1, bx1) - min(ax2, bx2), max(ay1, by1) - min(ay2, by2))
end

local function Neighbors(info)
	local list = neighborsOf[info.mapID]
	if list then return list end
	list = {}
	local rect = ns.MapRect(info.mapID)
	local continent = rect and ContinentOf(info)
	if continent then
		local ok, children = pcall(C_Map.GetMapChildrenInfo, continent, ZONE, true)
		for _, child in ipairs(ok and type(children) == "table" and children or {}) do
			if child.mapID ~= info.mapID and child.mapType == ZONE then
				local other = ns.MapRect(child.mapID)
				if other and other[5] == rect[5] and Gap(rect, other) <= NEIGHBOR_YARDS then
					list[#list + 1] = child
				end
			end
		end
	end
	neighborsOf[info.mapID] = list
	return list
end

-- What a provider is told when it collects for a neighbor (Pins.lua: Collect's context): it may
-- leave out what reads the game's quest data, held for your zone only.
local NEIGHBOR = {neighbor = true}

-- A neighbor's place at the same spot as one already in (a town that both zones hold, a dungeon
-- entrance listed on both sides): left out. provider, yard and mark make the key.
local seenSpots = {}
local function SpotKey(entry, pos)
	return (entry.provider and entry.provider.index or 0) .. ":" .. floor(pos[1]) .. ":" .. floor(pos[2])
		.. ":" .. tostring(entry.icon)
end

local collectProvider, collectMap, collectNeighbor
local function AddCandidate(entry)
	entry.provider = collectProvider
	entry.wmap = entry.wmap or collectMap
	entry.wx, entry.wy = entry.wx or entry.x, entry.wy or entry.y
	local pos = WorldPos(entry.wmap, entry.wx, entry.wy)
	if pos then
		local key = SpotKey(entry, pos)
		if collectNeighbor and seenSpots[key] then return end
		seenSpots[key] = true
		numCandidates = numCandidates + 1
		local candidate = candidates[numCandidates]
		if not candidate then
			candidate = {}
			candidates[numCandidates] = candidate
		end
		candidate.entry, candidate.x, candidate.y, candidate.continent = entry, pos[1], pos[2], pos[3]
	end
end

local function CollectZone(info, neighbor)
	collectMap, collectNeighbor = info.mapID, neighbor
	for _, provider in ipairs(ns.Pins:GetProviders()) do
		if not provider.worldOnly and (ns.db.miniPins or provider.miniOnly) and provider:IsEnabled() then
			collectProvider = provider
			provider:Collect(info.mapID, info, AddCandidate, neighbor and NEIGHBOR or nil)
		end
	end
	collectProvider, collectNeighbor = nil, nil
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
	wipe(seenSpots)
	if info then
		CollectZone(info, false)
		for _, neighbor in ipairs(Neighbors(info)) do
			CollectZone(neighbor, true)
		end
	end
	for i = numCandidates + 1, before do
		candidates[i].entry = nil -- let the old entries go
	end
	-- the near ones are picked again from the new list (they may hold released entries)
	near.x, numNear = nil, 0
	ns.Engine:Want("pins", numCandidates > 0)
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

	-- every frame, as the terrain moves (a few times a second left the pins trailing it in small
	-- jumps), from the engine's reading (Core.lua); standing still it stops at the first check, and
	-- walking only the near ones move
	ns.Engine:Add("pins", function(now) MiniMap:UpdatePins(false, now) end, pinLayer)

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
