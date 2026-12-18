--[[
	ForeverMap: our own minimap, drawn over the game's.

	On and off by the option "ownMinimap" or /foui map minimapa. The game's minimap stays
	where it is and keeps working underneath (zoom, clicks that ping, the tracking menu):
	only what it draws is covered. Ours is built from the same images the game uses (one
	per map square of 533.33 yards, listed in Data\MinimapTiles.lua), at the game's zoom
	and turned with it when the minimap rotates. On it: our pins (Minimap.lua, above),
	the character's arrow (Arrow.lua), the group, an arrow on the edge toward what the game
	tracks (the waypoint or a quest) when it is out of sight, the waypoint (on the edge when it is
	farther) and a ripple where the minimap is pinged. It moves with the minimap's engine
	(Minimap\Core.lua: one reading of the position, facing and zoom a frame, stopped inside an
	instance, where the game's minimap is the one shown).

	Gone while ours shows: the game's own dots (mailbox, smith, innkeeper... the old
	icons that cannot be repainted), the quest areas and the dots of tracked herbs, ores
	or creatures. So the game's minimap comes back by itself:
	  * indoors (the game shows the building's own map there), in Undercity (under the
	    ground, but outdoors for the game: ours would show the surface) and away from the two
	    continents (dungeons, other maps), or where the game keeps the position secret
	  * while the character is a ghost (the corpse is shown by the game's)
	  * while a tracking spell (herbs, minerals, creatures...) is on, by option
--]]

local _, F = ...
local ns = F.Map
local L = ns.L

F.AddStrings({
	-- settings
	OWN_MINIMAP_ON = "own minimap on.",
	OWN_MINIMAP_OFF = "own minimap off: the game's minimap.",
}, {
	OWN_MINIMAP_ON = "minimapa próprio ligado.",
	OWN_MINIMAP_OFF = "minimapa próprio desligado: minimapa do jogo.",
})

local T = F.Theme

local OwnMinimap = {}
ns.OwnMinimap = OwnMinimap

local SQUARE = 1600 / 3 -- yards of a map square
local MEMBER_SIZE = 12
local WAYPOINT_SIZE = 20
local ARROW_SIZE = 26 -- the edge arrow toward what is tracked
-- our edge arrow (tools\make_tool_icons.py for now; the painted one: temp/prompts/icons/84-edge-arrow.md),
-- greyed then tinted in the game's quest yellow
local EDGE_ARROW = ns.PIN_MEDIA .. "edge_arrow"
local WAYPOINT_PIN = ns.PIN_MEDIA .. "waypoint" -- (pale, its point at the bottom: tinted by the accent)
local ROUND_MASK = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
local UNITS_EVERY = 0.05

local floor, sin, cos, abs, max, sqrt = math.floor, math.sin, math.cos, math.abs, math.max, math.sqrt
local atan2 = math.atan2 or math.atan
local issecret = ns.issecret

local view, content, marks, mask
local areas, areaMap, areaRect, areaSize, areasDirty -- quest areas (QuestAreas.lua) of the zone you are in
local tileOf, spareTiles, usedTiles = {}, {}, {} -- square key -> its texture; textures free; keys drawn
local drawnSize, drawnFacing -- what the shown squares were sized and turned for
local drawnSet -- the continent's list of squares they came from
local members = {}
local waypoint, ripple, targetArrow
local covering = false
local tracking = false -- a tracking spell is on
local last = {}
local unitsWait = 0
local RAID_UNITS, PARTY_UNITS = ns.RAID_UNITS, ns.PARTY_UNITS -- (Core.lua)
local wayWorld -- {x, y, continent} of the waypoint, worked out when it changes
local wayOnPin -- the waypoint was set from a pin (the ring) or not (our map pin): WaypointLook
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
			-- (a protected frame, another addon's secure button, is not touched in combat)
			if child ~= Minimap and child ~= view and child ~= marks and not ns.Minimap.IsOurs(child)
				and not (InCombatLockdown() and child:IsProtected())
				and child:GetFrameStrata() == Minimap:GetFrameStrata() and child:GetFrameLevel() <= level then
				child:SetFrameLevel(level + 3) -- over our squares (+1) and quest areas (+2)
			end
		end
	end
end

local function Cover(on, why)
	if on == covering then return end
	covering = on
	ns.QuestAreas.Log(on and "minimap: ours shown" or ("minimap: the game's shown (" .. tostring(why) .. ")"))
	content:SetShown(on)
	marks:SetShown(on)
	last.x = nil
	if on then
		KeepAbove()
		-- the areas drawn again once placed: their changes were not drawn while uncovered
		areaSize = nil
		OwnMinimap.LoadAreas()
	end
	-- the game's quest data kept on our zone while ours shows (QuestAreas.lua: its frames draw live
	-- from it); left to the game while the game's minimap shows
	ns.QuestAreas:SetHome(on and areaMap or nil)
	ns.Arrow.ApplyMinimap()
	-- the pins only for ours (the town services, the game's quest turn-ins) come or go
	ns.Minimap:RefreshPins()
end


--[[ Squares ]]--

-- A texture for a square: a free one, else a new one.
local function NewTile()
	local tile = table.remove(spareTiles)
	if tile then return tile end
	tile = ns.NoSnap(content:CreateTexture(nil, "ARTWORK"))
	if mask then tile:AddMaskTexture(mask) end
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

-- The squares around you. Each keeps its texture while it is in sight (its image is set
-- once), and its size and turn change only with the zoom and the facing: as you walk, each
-- frame only moves them.
local function Draw(px, py, set, facing, diameter, width)
	local perYard = width / diameter
	local size = SQUARE * perYard
	local reach = diameter / 2 * (facing ~= 0 and 1.42 or 1) + 1 -- yards from the middle to the farthest corner
	local s, c = sin(facing), cos(facing)
	local turned = facing ~= 0
	local resized, returned = size ~= drawnSize, facing ~= drawnFacing
	drawnSize, drawnFacing = size, facing
	-- another continent: its squares have the same numbers, none of the shown images is kept
	if set ~= drawnSet then
		drawnSet = set
		for key, tile in pairs(tileOf) do
			tile:Hide()
			tileOf[key] = nil
			spareTiles[#spareTiles + 1] = tile
		end
	end
	wipe(usedTiles)
	-- columns grow to the east (world y falls), rows to the south (world x falls)
	for row = floor(32 - (px + reach) / SQUARE), floor(32 - (px - reach) / SQUARE) do
		local cells = set[row]
		if cells then
			for col = floor(32 - (py + reach) / SQUARE), floor(32 - (py - reach) / SQUARE) do
				local file = cells[col]
				if file then
					local key = row * 64 + col
					usedTiles[key] = true
					local tile = tileOf[key]
					if not tile then
						tile = NewTile()
						tileOf[key] = tile
						tile:SetTexture(file, "CLAMP", "CLAMP")
						tile:SetSize(size + 1, size + 1) -- a hair over its neighbors: no seam between them
						tile:SetRotation(-facing)
						tile:Show()
					else
						if resized then tile:SetSize(size + 1, size + 1) end
						if returned then tile:SetRotation(-facing) end
					end
					-- the square's middle: row r spans world x (31 - r) to (32 - r) squares
					local cx, cy = ToMinimap((31.5 - row) * SQUARE, (31.5 - col) * SQUARE, px, py, perYard, s, c, turned)
					tile:ClearAllPoints()
					tile:SetPoint("CENTER", view, "CENTER", cx, cy)
				end
			end
		end
	end
	for key, tile in pairs(tileOf) do
		if not usedTiles[key] then
			tile:Hide()
			tileOf[key] = nil
			spareTiles[#spareTiles + 1] = tile
		end
	end
end


--[[ Group, waypoint, pings ]]--

-- The member's name in a tooltip while the mouse is over its mark.
local function MemberEnter(self)
	if not self.unit then return end
	local name = UnitName(self.unit)
	if not name or issecret(name) then return end
	GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
	local _, class = UnitClass(self.unit)
	local color = class and not issecret(class) and RAID_CLASS_COLORS[class]
	if color then
		GameTooltip:SetText(name, color.r, color.g, color.b)
	else
		GameTooltip:SetText(name, T.RGBA("text"))
	end
	GameTooltip:Show()
end

local function MemberLeave(self)
	if GameTooltip:GetOwner() == self then GameTooltip:Hide() end
end

-- A mark for a member: a frame (for the tooltip) that only takes the hover, so clicks
-- still reach the minimap under it (pings).
local function Member(index)
	local member = members[index]
	if member then return member end
	member = CreateFrame("Frame", nil, marks)
	member:SetSize(MEMBER_SIZE, MEMBER_SIZE)
	member.Icon = ns.NoSnap(member:CreateTexture(nil, "OVERLAY"))
	member.Icon:SetAllPoints()
	member.Icon:SetTexture(ns.PARTY_ICON)
	member:EnableMouse(true)
	if member.SetMouseClickEnabled then member:SetMouseClickEnabled(false) end
	member:SetScript("OnEnter", MemberEnter)
	member:SetScript("OnLeave", MemberLeave)
	members[index] = member
	return member
end

-- Inside the minimap's shape, with room for a mark of this size (Minimap/Pins.lua's test).
local function Inside(dx, dy, half)
	return ns.Minimap.Inside(dx, dy, half, ns.db.miniSquare)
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
		local unit = raid and RAID_UNITS[i] or PARTY_UNITS[i]
		if not UnitIsUnit(unit, "player") then
			local x, y, _, where = UnitPosition(unit)
			if x and not issecret(x) and not issecret(y) and not issecret(where) and where == instance then
				local dx, dy = ToMinimap(x, y, px, py, perYard, s, c, turned)
				if Inside(dx, dy, half - MEMBER_SIZE / 2) then
					count = count + 1
					local member = Member(count)
					member.unit = unit
					local _, class = UnitClass(unit)
					local color = class and not issecret(class) and RAID_CLASS_COLORS[class]
					if color then
						member.Icon:SetVertexColor(color.r, color.g, color.b)
					else
						member.Icon:SetVertexColor(1, 1, 1)
					end
					member:ClearAllPoints()
					member:SetPoint("CENTER", view, "CENTER", dx, dy)
					member:Show()
				end
			end
		end
	end
	for i = count + 1, #members do
		MemberLeave(members[i])
		members[i]:Hide()
		members[i].unit = nil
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
		-- (our map pin's point on the spot; the ring around it)
		waypoint:SetPoint(wayOnPin and "CENTER" or "BOTTOM", view, "CENTER", dx, dy)
		waypoint:Show()
	else
		waypoint:Hide()
	end
end

-- The waypoint's look as on the world map: set from a pin, our cyan ring around that place; alone
-- (a /way, a Ctrl+click, the game's "Map Pin"), our map pin in the accent.
local function WaypointLook()
	if not waypoint then return end
	wayOnPin = ns:WaypointOnPin()
	if wayOnPin then
		waypoint:SetTexture(ns.RING)
		waypoint:SetDesaturated(true) -- (the art is gold: grey first, then the accent)
	else
		waypoint:SetTexture(WAYPOINT_PIN)
		waypoint:SetDesaturated(false)
	end
	waypoint:SetVertexColor(F.Theme.RGBA("accent"))
end

local function UpdateWaypoint()
	wayWorld = ns:WaypointWorld() -- (Waypoint.lua: worked out once for each waypoint)
	WaypointLook()
	last.x = nil
end

local function ShowRipple(x, y)
	if not covering then return end
	if Minimap.GetPingPosition then
		x, y = Minimap:GetPingPosition()
	end
	if type(x) ~= "number" or type(y) ~= "number" or issecret(x) or issecret(y) then return end
	-- the game gives the spot on its own zoom; ours may be wider (past its widest zoom)
	local zoom = Minimap:GetZoom()
	local k = ns.Minimap.GameDiameter(zoom, false) / ns.Minimap.Diameter(zoom, false)
	ripple:ClearAllPoints()
	ripple:SetPoint("CENTER", view, "CENTER", x * k * Minimap:GetWidth(), y * k * Minimap:GetHeight())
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

-- The zone map the character is in (the areas are drawn for a whole zone).
local function ZoneMapID()
	local info = ns.Minimap.ZoneMap()
	return info and info.mapID
end

-- A map's corners in the world: {north x, west y, south x, east y, continent}.
local function WorldRect(id)
	local rect = ns.MapRect(id) -- {north x, west y, width, height, continent}, kept by Core
	if rect then
		return {rect[1], rect[2], rect[1] + rect[3], rect[2] + rect[4], rect[5]}
	end
end

local function RedrawAreas()
	if areas and areaMap then ns.QuestAreas:Draw(areas, areaMap) end
end

-- The zone you are in: its areas (only when it changed; a subzone keeps them). True when
-- they are to be drawn again. Also looked at every ZONE_EVERY seconds (the engine's step): right after
-- a loading screen the game may not know the zone yet, and no zone event comes after it.
local function LoadAreas()
	if not areas then return false end
	local id = ZoneMapID()
	if id == areaMap then return false end -- (a map's corners are kept by Core: none now, none later)
	areaMap = id
	areaRect = id and WorldRect(id)
	ns.QuestAreas.Log(("minimap: zone %s%s"):format(tostring(id), id and not areaRect and " (no corners known)" or ""))
	if covering then ns.QuestAreas:SetHome(id) end
	areaSize = nil -- (drawn again once placed for the new zone)
	last.x = nil
	return true
end

OwnMinimap.LoadAreas = LoadAreas

-- The frame spans the whole zone at the minimap's scale, placed so you are in the middle.
local function PlaceAreas(px, py, instance, perYard, facing)
	if not areas then return end
	local rect = areaRect
	-- (not on a turning or a round minimap: the frame neither turns nor takes a mask)
	local hide = (not rect and "no zone") or (not ns.db.questAreas and "option off") or (facing ~= 0 and "turning")
		or (not ns.db.miniSquare and "round") or (rect[5] ~= instance and "another continent")
	local width, height
	if not hide then
		width, height = (rect[2] - rect[4]) * perYard, (rect[1] - rect[3]) * perYard
		if width <= 0 or height <= 0 then hide = "no size" end
	end
	if hide then
		if areas:IsShown() then ns.QuestAreas.Log("minimap: areas hidden (" .. hide .. ")") end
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
	-- (shown again after a hide: a drawing asked for meanwhile was skipped, QuestAreas.lua)
	if not areas:IsShown() then areasDirty = true end
	areas:Show()
end


-- The quest area under the cursor in the tooltip past the game's widest zoom: there our frame
-- over the minimap (Minimap/Zoom.lua's catcher) holds the mouse, and the game's minimap shows
-- its own tooltips only while it holds it. At the game's own zooms the game's tooltip is the one.
local AREA_TIP_EVERY = 0.05
local areaTipWait, areaTip = 0, false -- (ours is up)
local ZONE_EVERY = 1
local zoneWait = 0

local function MouseFocus()
	if GetMouseFoci then
		local foci = GetMouseFoci()
		return foci and foci[1]
	end
	return GetMouseFocus and GetMouseFocus()
end

local function UpdateAreaTooltip(elapsed)
	areaTipWait = areaTipWait - (elapsed or 0)
	if areaTipWait > 0 then return end
	areaTipWait = AREA_TIP_EVERY
	local catcher = ns.MinimapState and ns.MinimapState.catcher
	local x, y
	if areas and catcher and areas:IsShown() and MouseFocus() == catcher then
		local cx, cy = GetCursorPosition()
		local scale = areas:GetEffectiveScale()
		local left, top = areas:GetLeft(), areas:GetTop()
		local w, h = areas:GetWidth(), areas:GetHeight()
		if scale and scale > 0 and left and top and w and h and w > 0 and h > 0 then
			x, y = (cx / scale - left) / w, (top - cy / scale) / h
			if x < 0 or x > 1 or y < 0 or y > 1 then x, y = nil, nil end
		end
	end
	local shown = x and ns.QuestAreas:Tooltip(areas, catcher, x, y)
	if shown then
		areaTip = true
	elseif areaTip then
		areaTip = false
		if catcher and GameTooltip:IsOwned(catcher) then GameTooltip:Hide() end
	end
end

local function HideAreaTooltip()
	if not areaTip then return end
	areaTip = false
	local catcher = ns.MinimapState and ns.MinimapState.catcher
	if catcher and GameTooltip:IsOwned(catcher) then GameTooltip:Hide() end
end


--[[ What the game tracks ]]--

-- The world position of the tracked quest: its spot on the map of your zone (or of the maps
-- above it), else the next step the game gives for it.
local function QuestWorld(questID)
	local mapID = ZoneMapID()
	local x, y, onMap
	local id = mapID
	while id and not x do
		local quests = ns.QuestAreas.QuestsOn(id)
		if quests then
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

-- Under the ground (Minimap/Pins.lua's MiniMap:IsUnderground: the game counts it as outdoors)
-- our squares would show the surface above; the game's minimap shows the city's own map.

-- A step of the minimap's engine (Minimap\Core.lua): now is its reading of this frame (nothing
-- known inside an instance, where the engine is stopped and the game's minimap shows).
local function Step(now)
	local elapsed = now.elapsed or 0
	-- (a placing due first: last.x is cleared until it is done, and the areas drawn at the frame
	-- after it, once they have taken their new size)
	if areasDirty and last.x then
		areasDirty = false
		RedrawAreas()
	end
	local px, py, instance = now.x, now.y, now.instance
	local set = px and instance and ns.MinimapTiles[instance]
	-- (the arrow over ours needs the facing even when the minimap does not turn)
	local playerFacing = now.facing
	if not set or not playerFacing or now.indoors or ns.Minimap:IsUnderground() or UnitIsGhost("player")
		or (tracking and ns.db.ownMinimapTracking) then
		if covering then -- (why, for /foui map areas log: worked out only when it changes)
			local why = (now.paused and "instance") or (not set and "no tiles for this map")
				or (now.indoors and "indoors") or (ns.Minimap:IsUnderground() and "underground")
				or (UnitIsGhost("player") and "ghost") or (tracking and "tracking spell") or "position unknown"
			Cover(false, why)
		end
		HideAreaTooltip()
		return
	end
	Cover(true)
	zoneWait = zoneWait - elapsed
	if zoneWait <= 0 then
		zoneWait = ZONE_EVERY
		LoadAreas()
	end
	UpdateAreaTooltip(elapsed)
	local facing = ns.Minimap:IsRotating() and playerFacing or 0
	local width = Minimap:GetWidth()
	if not (width and width > 0) then return end
	-- the squares only when the view changed (the yards across asked of the game only then); the
	-- group (which moves by itself) a few times a second
	local zoom, extra = now.zoom, ns.Minimap.extraOut
	local moved = not (px == last.x and py == last.y and facing == last.facing and zoom == last.zoom
		and extra == last.extra and width == last.width)
	unitsWait = unitsWait - elapsed
	if not moved and unitsWait > 0 then return end
	if moved then
		-- yards across: the game's zoom, or ours past its widest (Minimap\Pins.lua)
		local diameter = ns.Minimap.Diameter(zoom, false)
		last.x, last.y, last.facing, last.zoom, last.extra, last.width = px, py, facing, zoom, extra, width
		last.perYard = width / diameter
		Draw(px, py, set, facing, diameter, width)
		PlaceAreas(px, py, instance, last.perYard, facing)
	end
	unitsWait = UNITS_EVERY
	UpdateUnits(px, py, instance, last.perYard, sin(facing), cos(facing), facing ~= 0)
end


--[[ Frames ]]--

local function Create()
	if view then return end
	view = CreateFrame("Frame", nil, Minimap)
	view:SetAllPoints()
	-- over what the game draws, under our border (+3), pins (+4) and arrow (+5);
	-- no mouse: clicks and the wheel reach the game's minimap under it
	view:SetFrameLevel(Minimap:GetFrameLevel() + 1)
	view:SetClipsChildren(true)
	view:Hide()

	content = CreateFrame("Frame", nil, view)
	content:SetAllPoints()
	content:SetFrameLevel(view:GetFrameLevel()) -- the squares at +1: under our border (+3)
	content:Hide()
	if not ns.db.miniSquare then
		mask = content:CreateMaskTexture()
		mask:SetTexture(ROUND_MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
		mask:SetAllPoints()
	end
	local background = content:CreateTexture(nil, "BACKGROUND")
	background:SetAllPoints()
	background:SetColorTexture(T.RGBA("track")) -- (opaque: the game's minimap does not show through)
	if mask then background:AddMaskTexture(mask) end

	-- quest areas, over the squares (cut by the view; not turned with a turning minimap)
	areas = ns.QuestAreas:Create(content)
	if areas then
		areas:SetFrameLevel(view:GetFrameLevel() + 1) -- +2: over the squares, under the border
		areas:Hide()
	end

	-- the group and the waypoint, over the map and under our pins
	marks = CreateFrame("Frame", nil, Minimap)
	marks:SetAllPoints()
	marks:SetFrameLevel(Minimap:GetFrameLevel() + 4)
	marks:Hide()
	waypoint = ns.NoSnap(marks:CreateTexture(nil, "OVERLAY"))
	waypoint:SetSize(WAYPOINT_SIZE, WAYPOINT_SIZE)
	-- the destination as on the world map: the ring or our map pin (WaypointLook)
	WaypointLook()
	waypoint:Hide()
	targetArrow = ns.NoSnap(marks:CreateTexture(nil, "OVERLAY", nil, 2))
	targetArrow:SetTexture(EDGE_ARROW)
	targetArrow:SetDesaturated(true) -- (a painted arrow may come in colour: grey first, then the token)
	targetArrow:SetVertexColor(T.RGBA("title"))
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

	-- moved by the minimap's engine while the view shows (Minimap\Core.lua)
	ns.Engine:Add("ownMinimap", Step, view)
	ns.Engine:Want("ownMinimap", true)
	view:SetScript("OnSizeChanged", function() last.x = nil end)
	view:SetScript("OnHide", function()
		Cover(false, "minimap hidden")
		HideAreaTooltip()
	end)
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
		Cover(false, "option off")
	end
end

function OwnMinimap:Toggle()
	ns.db.ownMinimap = not ns.db.ownMinimap
	self:Apply()
	ns:Print(ns.db.ownMinimap and L.OWN_MINIMAP_ON or L.OWN_MINIMAP_OFF)
end

ns:On("QuestAreasChanged", function() -- (the quests or their spots changed)
	if view then UpdateTarget() end
	if covering then
		-- drawn at the next frame, once placed again (the option may have hidden or shown them,
		-- the zone may have changed): drawing now would draw for where they were
		areasDirty = true
		last.x = nil
	end
end)
ns:RegisterEvent("SUPER_TRACKING_CHANGED", function()
	if view then UpdateTarget() end
end)
for _, event in ipairs({"ZONE_CHANGED_NEW_AREA", "ZONE_CHANGED", "ZONE_CHANGED_INDOORS", "PLAYER_ENTERING_WORLD"}) do
	ns:RegisterEvent(event, function(event)
		ns.Minimap:CheckUnderground() -- (also done by Minimap/Pins.lua's own handler: either may run first)
		if event == "ZONE_CHANGED_INDOORS" then return end
		if covering then
			LoadAreas() -- (a new zone's areas are drawn once placed; a subzone keeps them)
			if event == "PLAYER_ENTERING_WORLD" then KeepAbove() end -- (a loading screen may lay frames out again)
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
-- (turning the minimap on or off changes the facing used: seen by the engine's step itself)
ns:On("Login", function()
	OwnMinimap:Apply()
end)
