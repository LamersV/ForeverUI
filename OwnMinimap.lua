--[[
	ForeverMap: our own minimap, drawn over the game's.

	On and off by the option "ownMinimap" or /fmap minimapa. The game's minimap stays
	where it is and keeps working underneath (zoom, clicks that ping, the tracking menu):
	only what it draws is covered. Ours is built from the same images the game uses (one
	per map square of 533.33 yards, listed in Data\MinimapTiles.lua), at the game's zoom
	and turned with it when the minimap rotates. On it: our pins (Minimap.lua, above),
	the character's arrow (Arrow.lua), the group, an arrow on the edge toward what the game
	tracks (the waypoint or a quest) when it is out of sight, the waypoint (on the edge when it is
	farther) and a ripple where the minimap is pinged.

	Gone while ours shows: the game's own dots (mailbox, smith, innkeeper... the old
	icons that cannot be repainted), the quest areas and the dots of tracked herbs, ores
	or creatures. So the game's minimap comes back by itself:
	  * indoors (the game shows the building's own map there) and away from the two
	    continents (dungeons, other maps), or where the game keeps the position secret
	  * while the character is a ghost (the corpse is shown by the game's)
	  * while a tracking spell (herbs, minerals, creatures...) is on, by option
--]]

local _, ns = ...
local L = ns.L

local OwnMinimap = {}
ns.OwnMinimap = OwnMinimap

local SQUARE = 1600 / 3 -- yards of a map square
local OUTDOOR = {466 + 2 / 3, 400, 333 + 1 / 3, 266 + 2 / 3, 200, 133 + 1 / 3} -- as Minimap.lua
local MEMBER_SIZE = 14
local WAYPOINT_SIZE = 20
local ARROW_SIZE = 26 -- the edge arrow toward what is tracked
local QUEST_ARROW = "Interface\\Minimap\\MiniMap-QuestArrow"
local PARTY_ICON = "Interface\\WorldMap\\WorldMapPartyIcon"
local ROUND_MASK = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
local UNITS_EVERY = 0.05

local floor, sin, cos, abs, max, sqrt = math.floor, math.sin, math.cos, math.abs, math.max, math.sqrt
local atan2 = math.atan2 or math.atan
local issecret = ns.issecret

local view, content, marks, mask
local areas, areaMap, areaRect, areaSize, areasDirty -- quest areas (QuestAreas.lua) of the zone you are in
local tiles = {}
local members = {}
local waypoint, ripple, targetArrow
local covering = false
local rotate = false
local tracking = false -- a tracking spell is on
local last = {}
local unitsWait = 0
local wayWorld -- {x, y, continent} of the waypoint, worked out when it changes
local targetWorld, targetIsWaypoint -- what the game tracks (the waypoint or a quest), the same way
local vector

function OwnMinimap:IsCovering()
	return covering
end


--[[ Covering ]]--

-- Game frames over the minimap that our view would hide (the coordinates under it,
-- the day and night frame...): kept above it.
local function KeepAbove()
	local level = view:GetFrameLevel()
	local parents = {Minimap}
	local container = MinimapCluster and MinimapCluster.MinimapContainer
	if container then parents[#parents + 1] = container end
	for _, parent in ipairs(parents) do
		for _, child in ipairs({parent:GetChildren()}) do
			if child ~= Minimap and child ~= view and child ~= marks and not ns.Minimap.IsOurs(child)
				and child:GetFrameStrata() == Minimap:GetFrameStrata() and child:GetFrameLevel() <= level then
				child:SetFrameLevel(level + 3) -- over our squares (+1) and quest areas (+2)
			end
		end
	end
end

local function Cover(on)
	if on == covering then return end
	covering = on
	content:SetShown(on)
	marks:SetShown(on)
	last.x = nil
	if on then
		KeepAbove()
		if OwnMinimap.LoadAreas then OwnMinimap.LoadAreas() end
	end
	if ns.Arrow.ApplyMinimap then ns.Arrow.ApplyMinimap() end
	ns.Minimap:RefreshPins() -- the town services (Services.lua) show only over ours
end


--[[ Squares ]]--

local function Tile(index)
	local tile = tiles[index]
	if tile then return tile end
	tile = content:CreateTexture(nil, "ARTWORK")
	if tile.SetSnapToPixelGrid then
		tile:SetSnapToPixelGrid(false)
		tile:SetTexelSnappingBias(0)
	end
	if mask then tile:AddMaskTexture(mask) end
	tiles[index] = tile
	return tile
end

-- Where a world point (x north, y west) is on the minimap, from its center, in its units.
local function ToMinimap(x, y, px, py, perYard, s, c, turned)
	local dx = (py - y) * perYard
	local dy = (x - px) * perYard
	if turned then
		dx, dy = dx * c + dy * s, dy * c - dx * s
	end
	return dx, dy
end

local function Draw(px, py, set, facing, zoom, width)
	local diameter = OUTDOOR[zoom + 1] or OUTDOOR[1]
	local perYard = width / diameter
	local size = SQUARE * perYard
	local reach = diameter / 2 * (facing ~= 0 and 1.42 or 1) + 1 -- yards from the middle to the farthest corner
	local s, c = sin(facing), cos(facing)
	local turned = facing ~= 0
	local count = 0
	-- columns grow to the east (world y falls), rows to the south (world x falls)
	for row = floor(32 - (px + reach) / SQUARE), floor(32 - (px - reach) / SQUARE) do
		local cells = set[row]
		if cells then
			for col = floor(32 - (py + reach) / SQUARE), floor(32 - (py - reach) / SQUARE) do
				local file = cells[col]
				if file then
					count = count + 1
					local tile = Tile(count)
					if tile.file ~= file then
						tile.file = file
						tile:SetTexture(file, "CLAMP", "CLAMP")
					end
					-- the square's middle: row r spans world x (31 - r) to (32 - r) squares
					local cx, cy = ToMinimap((31.5 - row) * SQUARE, (31.5 - col) * SQUARE, px, py, perYard, s, c, turned)
					tile:ClearAllPoints()
					tile:SetPoint("CENTER", view, "CENTER", cx, cy)
					tile:SetSize(size + 1, size + 1) -- a hair over its neighbors: no seam between them
					tile:SetRotation(-facing)
					tile:Show()
				end
			end
		end
	end
	for i = count + 1, #tiles do
		tiles[i]:Hide()
	end
end


--[[ Group, waypoint, pings ]]--

local function Member(index)
	local member = members[index]
	if member then return member end
	member = marks:CreateTexture(nil, "OVERLAY")
	member:SetTexture(PARTY_ICON)
	member:SetSize(MEMBER_SIZE, MEMBER_SIZE)
	members[index] = member
	return member
end

-- Inside the minimap's shape, with room for a mark of this size.
local function Inside(dx, dy, half)
	if ns.db.miniSquare then
		return abs(dx) <= half and abs(dy) <= half
	end
	return dx * dx + dy * dy <= half * half
end

-- A point outside the minimap brought onto its edge, toward it.
local function ToEdge(dx, dy, limit)
	local k
	if ns.db.miniSquare then
		k = limit / max(abs(dx), abs(dy))
	else
		k = limit / sqrt(dx * dx + dy * dy)
	end
	return dx * k, dy * k
end

local function UpdateUnits(px, py, instance, perYard, s, c, turned)
	local half = Minimap:GetWidth() / 2
	local count = 0
	local raid = IsInRaid()
	local size = raid and GetNumGroupMembers() or GetNumSubgroupMembers()
	for i = 1, size do
		local unit = (raid and "raid" or "party") .. i
		if not UnitIsUnit(unit, "player") then
			local x, y, _, where = UnitPosition(unit)
			if x and not issecret(x) and not issecret(y) and where == instance then
				local dx, dy = ToMinimap(x, y, px, py, perYard, s, c, turned)
				if Inside(dx, dy, half - MEMBER_SIZE / 2) then
					count = count + 1
					local member = Member(count)
					local _, class = UnitClass(unit)
					local color = class and not issecret(class) and RAID_CLASS_COLORS[class]
					if color then
						member:SetVertexColor(color.r, color.g, color.b)
					else
						member:SetVertexColor(1, 1, 1)
					end
					member:ClearAllPoints()
					member:SetPoint("CENTER", view, "CENTER", dx, dy)
					member:Show()
				end
			end
		end
	end
	for i = count + 1, #members do
		members[i]:Hide()
	end

	-- What the game tracks (the waypoint or a quest), out of sight: an arrow on the edge
	-- pointing to it, as the game's minimap does (ours covers the game's arrow).
	local targetOut = false
	if targetWorld and targetWorld[3] == instance then
		local dx, dy = ToMinimap(targetWorld[1], targetWorld[2], px, py, perYard, s, c, turned)
		local limit = half - ARROW_SIZE / 2
		if not Inside(dx, dy, limit) then
			targetOut = true
			dx, dy = ToEdge(dx, dy, limit)
			targetArrow:ClearAllPoints()
			targetArrow:SetPoint("CENTER", view, "CENTER", dx, dy)
			targetArrow:SetRotation(atan2(-dx, dy)) -- (the art points up)
			targetArrow:Show()
		end
	end
	if not targetOut then targetArrow:Hide() end

	-- the waypoint's mark where it is; on the edge too, unless the arrow already points to it
	if wayWorld and wayWorld[3] == instance and not (targetOut and targetIsWaypoint) then
		local dx, dy = ToMinimap(wayWorld[1], wayWorld[2], px, py, perYard, s, c, turned)
		local limit = half - WAYPOINT_SIZE / 2
		if not Inside(dx, dy, limit) then
			dx, dy = ToEdge(dx, dy, limit)
		end
		waypoint:ClearAllPoints()
		waypoint:SetPoint("CENTER", view, "CENTER", dx, dy)
		waypoint:Show()
	else
		waypoint:Hide()
	end
end

local function UpdateWaypoint()
	wayWorld = nil
	local wmap, wx, wy = ns:GetWaypoint()
	if wmap then
		vector = vector or CreateVector2D(0, 0)
		vector:SetXY(wx, wy)
		local continent, world = C_Map.GetWorldPosFromMapPos(wmap, vector)
		if world then
			wayWorld = {world.x, world.y, continent}
		end
	end
	last.x = nil
end

local function ShowRipple(x, y)
	if not covering then return end
	if Minimap.GetPingPosition then
		x, y = Minimap:GetPingPosition()
	end
	if type(x) ~= "number" or type(y) ~= "number" or issecret(x) or issecret(y) then return end
	ripple:ClearAllPoints()
	ripple:SetPoint("CENTER", view, "CENTER", x * Minimap:GetWidth(), y * Minimap:GetHeight())
	ripple.Grow:Stop()
	ripple.Grow.waves = 1
	ripple:Show()
	ripple.Grow:Play()
end


--[[ Tracking ]]--

-- A tracking spell on (herbs, minerals, creatures...): its dots are the game's.
local function CheckTracking()
	tracking = false
	if not (C_Minimap and C_Minimap.GetNumTrackingTypes) then return end
	for i = 1, C_Minimap.GetNumTrackingTypes() do
		local a, _, c, d = C_Minimap.GetTrackingInfo(i)
		local active, kind
		if type(a) == "table" then
			active, kind = a.active, a.type
		else
			active, kind = c, d
		end
		if active and kind == "spell" then
			tracking = true
			return
		end
	end
end


--[[ Quest areas ]]--

local ZONE = Enum.UIMapType and Enum.UIMapType.Zone or 3

-- The zone map the character is in (the areas are drawn for a whole zone).
local function ZoneMapID()
	local id = C_Map.GetBestMapForUnit("player")
	local info = id and C_Map.GetMapInfo(id)
	while info and info.mapType and info.mapType > ZONE and info.parentMapID and info.parentMapID > 0 do
		info = C_Map.GetMapInfo(info.parentMapID)
	end
	return info and info.mapType == ZONE and info.mapID or nil
end

-- A map's corners in the world: {north x, west y, south x, east y, continent}.
local function WorldRect(id)
	vector = vector or CreateVector2D(0, 0)
	vector:SetXY(0, 0)
	local continent, topLeft = C_Map.GetWorldPosFromMapPos(id, vector)
	vector:SetXY(1, 1)
	local _, bottomRight = C_Map.GetWorldPosFromMapPos(id, vector)
	if topLeft and bottomRight then
		return {topLeft.x, topLeft.y, bottomRight.x, bottomRight.y, continent}
	end
end

local function RedrawAreas()
	if areas and areaMap then ns.QuestAreas:Draw(areas, areaMap) end
end

local function LoadAreas()
	if not areas then return end
	areaMap = ZoneMapID()
	areaRect = areaMap and WorldRect(areaMap)
	areaSize = nil
	last.x = nil
end

OwnMinimap.LoadAreas = LoadAreas

-- The frame spans the whole zone at the minimap's scale, placed so you are in the middle.
local function PlaceAreas(px, py, instance, perYard, facing)
	if not areas then return end
	local rect = areaRect
	if not (rect and ns.db.questAreas and facing == 0 and rect[5] == instance) then
		areas:Hide()
		return
	end
	local width, height = (rect[2] - rect[4]) * perYard, (rect[1] - rect[3]) * perYard
	if width <= 0 or height <= 0 then
		areas:Hide()
		return
	end
	areas:ClearAllPoints()
	areas:SetPoint("TOPLEFT", view, "CENTER", (py - rect[2]) * perYard, (rect[1] - px) * perYard)
	if width ~= areaSize then
		areaSize = width
		areas:SetSize(width, height)
		areasDirty = true -- drawn for its size: at the next frame, once it has taken it
	end
	areas:Show()
end


--[[ What the game tracks ]]--

-- The world position of the tracked quest: its spot on the map of your zone (or of the maps
-- above it), else the next step the game gives for it.
local function QuestWorld(questID)
	local mapID = ZoneMapID()
	local x, y, onMap
	local id = mapID
	while id and not x do
		local ok, quests = pcall(C_QuestLog.GetQuestsOnMap, id)
		if ok and type(quests) == "table" then
			for _, quest in ipairs(quests) do
				if quest.questID == questID and quest.x and quest.y then
					x, y, onMap = quest.x, quest.y, id
					break
				end
			end
		end
		local info = C_Map.GetMapInfo(id)
		id = info and info.parentMapID and info.parentMapID > 0 and info.parentMapID or nil
	end
	if not x and C_QuestLog.GetNextWaypoint then
		local ok, wmap, wx, wy = pcall(C_QuestLog.GetNextWaypoint, questID)
		if ok and wmap and wx then
			onMap, x, y = wmap, wx, wy
		end
	end
	if not (x and onMap) or issecret(x) or issecret(y) then return end
	vector = vector or CreateVector2D(0, 0)
	vector:SetXY(x, y)
	local continent, world = C_Map.GetWorldPosFromMapPos(onMap, vector)
	return world and {world.x, world.y, continent}
end

local function UpdateTarget()
	targetWorld, targetIsWaypoint = nil, false
	if not C_SuperTrack then return end
	if C_SuperTrack.IsSuperTrackingUserWaypoint and C_SuperTrack.IsSuperTrackingUserWaypoint() then
		targetWorld, targetIsWaypoint = wayWorld, true
		return
	end
	local questID = C_SuperTrack.GetSuperTrackedQuestID and C_SuperTrack.GetSuperTrackedQuestID()
	if type(questID) == "number" and not issecret(questID) and questID > 0 then
		targetWorld = QuestWorld(questID)
	end
end


--[[ Update ]]--

local function OnUpdate(_, elapsed)
	if areasDirty then
		areasDirty = false
		RedrawAreas()
	end
	local px, py, _, instance = UnitPosition("player")
	local set = px and instance and ns.MinimapTiles[instance]
	-- (the arrow over ours needs the facing even when the minimap does not turn)
	local playerFacing = GetPlayerFacing and GetPlayerFacing()
	if not set or issecret(px) or issecret(py) or type(playerFacing) ~= "number" or issecret(playerFacing)
		or (IsIndoors and IsIndoors()) or UnitIsGhost("player")
		or (tracking and ns.db.ownMinimapTracking) then
		Cover(false)
		return
	end
	Cover(true)
	local facing = rotate and playerFacing or 0
	local zoom, width = Minimap:GetZoom(), Minimap:GetWidth()
	if not (width and width > 0) then return end
	-- the squares only when the view changed; the group (which moves by itself) a few times a second
	local moved = not (px == last.x and py == last.y and facing == last.facing and zoom == last.zoom and width == last.width)
	unitsWait = unitsWait - elapsed
	if not moved and unitsWait > 0 then return end
	if moved then
		last.x, last.y, last.facing, last.zoom, last.width = px, py, facing, zoom, width
		Draw(px, py, set, facing, zoom, width)
		PlaceAreas(px, py, instance, width / (OUTDOOR[zoom + 1] or OUTDOOR[1]), facing)
	end
	unitsWait = UNITS_EVERY
	UpdateUnits(px, py, instance, width / (OUTDOOR[zoom + 1] or OUTDOOR[1]), sin(facing), cos(facing), facing ~= 0)
end


--[[ Frames ]]--

local function Create()
	if view then return end
	view = CreateFrame("Frame", nil, Minimap)
	view:SetAllPoints()
	-- over what the game draws, under its border (+2), our pins (+4) and arrow (+5);
	-- no mouse: clicks and the wheel reach the game's minimap under it
	view:SetFrameLevel(Minimap:GetFrameLevel() + 1)
	view:SetClipsChildren(true)
	view:Hide()

	content = CreateFrame("Frame", nil, view)
	content:SetAllPoints()
	content:Hide()
	if not ns.db.miniSquare then
		mask = content:CreateMaskTexture()
		mask:SetTexture(ROUND_MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
		mask:SetAllPoints()
	end
	local background = content:CreateTexture(nil, "BACKGROUND")
	background:SetAllPoints()
	background:SetColorTexture(0, 0, 0, 1)
	if mask then background:AddMaskTexture(mask) end

	-- quest areas, over the squares (cut by the view; not turned with a turning minimap)
	areas = ns.QuestAreas:Create(content)
	if areas then
		areas:SetFrameLevel(content:GetFrameLevel() + 1)
		areas:Hide()
	end

	-- the group and the waypoint, over the map and under our pins
	marks = CreateFrame("Frame", nil, Minimap)
	marks:SetAllPoints()
	marks:SetFrameLevel(Minimap:GetFrameLevel() + 4)
	marks:Hide()
	waypoint = marks:CreateTexture(nil, "OVERLAY")
	waypoint:SetSize(WAYPOINT_SIZE, WAYPOINT_SIZE)
	ns.SetIcon(waypoint, ns.PickIcon("Interface\\AddOns\\ForeverMap\\Media\\Tracking\\focus", "Waypoint-MapPin-Tracked"))
	waypoint:Hide()
	targetArrow = marks:CreateTexture(nil, "OVERLAY", nil, 2)
	targetArrow:SetTexture(QUEST_ARROW)
	targetArrow:SetSize(ARROW_SIZE, ARROW_SIZE)
	targetArrow:Hide()

	ripple = marks:CreateTexture(nil, "OVERLAY", nil, 1)
	ripple:SetTexture(ns.RING)
	ripple:SetSize(28, 28)
	ripple:Hide()
	ripple.Grow = ripple:CreateAnimationGroup()
	local scale = ripple.Grow:CreateAnimation("Scale")
	scale:SetScaleFrom(0.3, 0.3)
	scale:SetScaleTo(1.4, 1.4)
	scale:SetDuration(0.8)
	local fade = ripple.Grow:CreateAnimation("Alpha")
	fade:SetFromAlpha(1)
	fade:SetToAlpha(0)
	fade:SetDuration(0.8)
	fade:SetStartDelay(0.4)
	-- three waves, played one after the other (no looping calls: their names vary by client)
	ripple.Grow:SetScript("OnFinished", function(self)
		self.waves = (self.waves or 1) + 1
		if self.waves > 3 then
			self.waves = 1
			ripple:Hide()
		else
			self:Play()
		end
	end)

	view:SetScript("OnUpdate", OnUpdate)
	view:SetScript("OnSizeChanged", function() last.x = nil end)
	view:SetScript("OnHide", function() Cover(false) end)
end

function OwnMinimap:Apply()
	if not Minimap then return end
	if ns.db.ownMinimap then
		Create()
		UpdateWaypoint()
		UpdateTarget()
		CheckTracking()
		view:Show()
	elseif view then
		view:Hide()
		Cover(false)
	end
end

function OwnMinimap:Toggle()
	ns.db.ownMinimap = not ns.db.ownMinimap
	self:Apply()
	ns:Print(ns.db.ownMinimap and L.OWN_MINIMAP_ON or L.OWN_MINIMAP_OFF)
end

ns:On("QuestAreasChanged", function() -- (the quests or their spots changed)
	if view then UpdateTarget() end
	if covering then RedrawAreas() end
end)
ns:RegisterEvent("SUPER_TRACKING_CHANGED", function()
	if view then UpdateTarget() end
end)
for _, event in ipairs({"ZONE_CHANGED_NEW_AREA", "ZONE_CHANGED", "PLAYER_ENTERING_WORLD"}) do
	ns:RegisterEvent(event, function()
		if covering then
			LoadAreas()
			RedrawAreas()
		end
		if view then UpdateTarget() end
	end)
end
ns:On("WaypointChanged", function()
	if view then
		UpdateWaypoint()
		UpdateTarget()
	end
end)
ns:RegisterEvent("MINIMAP_UPDATE_TRACKING", function()
	CheckTracking()
	if view then last.x = nil end
end)
ns:RegisterEvent("MINIMAP_PING", function(_, _, x, y)
	if view then pcall(ShowRipple, x, y) end
end)
ns:RegisterEvent("CVAR_UPDATE", function(_, name)
	if name == "rotateMinimap" or name == "ROTATE_MINIMAP" then
		rotate = GetCVar("rotateMinimap") == "1"
		last.x = nil
	end
end)

ns:On("Login", function()
	rotate = GetCVar("rotateMinimap") == "1"
	OwnMinimap:Apply()
end)
