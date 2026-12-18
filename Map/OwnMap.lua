--[[
	ForeverMap: our own map, drawn over the game's.

	On and off by the option "ownMap", the button by the zoom buttons or /foui map mapa. The
	game's window stays as it is (title, navigation bar, quest log, its buttons, which map is
	shown); only the map inside is ours: the game's canvas is hidden and ours shows in its
	place, built from the same art the game uses (the map's art layer, the explored areas,
	the highlight of the zone under the cursor). On it:
	  * the wheel (towards the cursor) and the buttons zoom smoothly up to the maximum zoom,
	    dragging moves the map, and zoomed in on the map you are in the view follows you until
	    you take the map over (see follow)
	  * left-click a zone to open it, right-click goes back to the map above, Ctrl+click
	    sets the waypoint there
	  * our pins (Pins.lua move onto this canvas) and, in our look, what the game's canvas
	    showed: quests of the log, points of interest (capitals...), the waypoint, the
	    character and the group
	  * the areas of the quests in progress (QuestAreas.lua), with their tooltip; on a neighbour of
	    the game's map too, laid where that map lies (see DrawAreas)
	  * the zone or explored area under the cursor named at the top with its level, on a
	    see-through card (ShowLabel); with Spoken Places an area with a story is named in the
	    accent, and a click opens its story in Spoken's panel (SpokenPlaces.lua)
	  * other addons' frames anchored on the game's canvas (the Dungeon Journal's markers),
	    moved onto ours (OwnMapForeign.lua, FindForeign)
	  * with the map without fog (mapReveal), the parts not explored yet, dimmed
	  * with the level colors (mapLevels), each area painted in the color of quest difficulty its
	    level has for you (OwnMapArt.lua, TintPiece)
	Not drawn here: the game's own dungeon entrance and vignette pins.

	The files of our map, in load order:
	  OwnMap.lua         the view: geometry, zoom, drag and follow, the name under the cursor, the
	                     character and the group, the frames, opening, switching on and off
	  OwnMapArt.lua      the art: tiles, explored areas, the map without fog, the level colors, the
	                     highlight under the cursor, the story light
	  OwnMapForeign.lua  other addons' frames moved onto our map, and the line saying where they are
	  OwnMapPins.lua     the game's things as our pins (the log's quests, also on the minimap, points of
	                     interest, the waypoint) and the quest log's bursts
	  OwnMapCrumbs.lua   our breadcrumb over the game's, with the menu of the zones beside each crumb
	They share ns.OwnMapState (S below): what one file makes and another reads (never a global).
--]]

local _, F = ...
local ns = F.Map
local L = ns.L

F.AddStrings({
	-- settings
	HOVER_LEVEL = "Level %s",
	OWN_MAP_ON = "own map on.",
	OWN_MAP_OFF = "own map off: the game's map.",
	OWN_MAP_REOPEN = "the own map goes on or off when the map is opened again.",
}, {
	HOVER_LEVEL = "Nível %s",
	OWN_MAP_ON = "mapa próprio ligado.",
	OWN_MAP_OFF = "mapa próprio desligado: mapa do jogo.",
	OWN_MAP_REOPEN = "o mapa próprio liga ou desliga quando o mapa for aberto de novo.",
})

local OwnMap = {}
ns.OwnMap = OwnMap

-- State shared by our map's files: the frames, made once (Create: S.view, S.canvas, S.art,
-- S.highlight), the game's map (Setup: S.map, S.scroll, S.gameCanvas), what the hover looked at
-- (S.hover) and what each file gives the others (S.LoadArt, S.FindForeign...).
local S = {}
ns.OwnMapState = S

local STEP, CENTER_ZOOM, DRAG_PIXELS, FOLLOW_EVERY = ns.ZOOM_STEP, ns.CENTER_ZOOM, ns.DRAG_PIXELS, ns.FOLLOW_EVERY
local HOVER_EVERY = 0.05 -- the zone under the cursor, explored areas shown by hovering, units
local ARROW_SIZE = 30 -- on screen, times the pin scale option
local MEMBER_SIZE = 14

local ZONE_TYPE = ns.MAP_ZONE
local CARD = ns.CARD -- the see-through cards: the name under the cursor, other addons' markers line (Core.lua)

local floor, min, max, abs = math.floor, math.min, math.max, math.abs
local issecret = ns.issecret

local map, scroll, gameCanvas
local view, canvas, art, marks, labelBox, label, levelLine, highlight, storyHint
local arrow
local areas, areasScale, areasDirty -- quest areas (QuestAreas.lua), the scale they were drawn at, a redraw due
local areasSettle -- drawn while the scale changed: once more at the next frame, laid out by then
local laidScale -- the canvas' scale the pins were last laid out for
local rescaled -- the pins kept for a gliding zoom's scale since (Pins:Rescale): laid out once it settles
local exploredDirty -- something was explored while the map was closed
local members = {}
local active = false
local mapID
local zoom, target = 1, 1 -- shown and wanted zoom (times the whole map)
local wantX, wantY = 0.5, 0.5 -- the wanted middle of the view (kept on the map when shown)
-- Following the character stops once you take the map over (a wheel zoom away from the
-- character, a drag, a click) and comes back with the center button, the map opened again or
-- another map shown.
local follow = {paused = false, wait = 0}
local anchor -- {x, y, dx, dy} while a wheel zoom glides: the map point kept under the cursor
local drag -- {x, y, cx, cy, moved} while the left button is held on the map
local hoverTick -- the hover's tick (ns.MapTick: on the same frames as the coordinates' and the levels' lines)
local hover = {} -- what the hover last looked at (UpdateHover); map = nil: look again
S.hover = hover
local opening = true -- the map closed: its next LoadMap while shown is its opening (OpenZoom; OnHide arms it)

function OwnMap:IsActive()
	return active
end

function OwnMap:MapID()
	return mapID
end


--[[ Geometry ]]--

local function Size()
	return canvas:GetWidth(), canvas:GetHeight()
end
S.Size = Size

-- The scale that shows the whole map in the view.
local function Fit()
	local vw, vh = view:GetSize()
	local w, h = Size()
	if not (vw and vw > 0 and vh and vh > 0 and w > 0 and h > 0) then return end
	return min(vw / w, vh / h)
end

local function MaxZoom()
	return max(1, ns.db.mapMaxZoom or 4)
end

-- A middle of the view kept where the map fills the view at a scale.
local function Clamp(x, y, scale)
	local vw, vh = view:GetSize()
	local w, h = Size()
	local halfX = min(0.5, vw / (w * scale) / 2)
	local halfY = min(0.5, vh / (h * scale) / 2)
	return max(halfX, min(1 - halfX, x)), max(halfY, min(1 - halfY, y))
end

-- fresh: a new map, whose pins are collected and laid out right after (LoadMap: ShownMapChanged ->
-- Pins:Refresh), not laid out here first with the map before's entries.
local function Place(fresh)
	local fit = Fit()
	if not fit then return end
	local scale = fit * zoom
	local x, y = Clamp(wantX, wantY, scale)
	local vw, vh = view:GetSize()
	local w, h = Size()
	canvas:SetScale(scale)
	canvas:ClearAllPoints()
	-- (offsets in the canvas' own units)
	canvas:SetPoint("TOPLEFT", view, "TOPLEFT", vw / 2 / scale - x * w, -(vh / 2 / scale - y * h))
	-- the minimap's detail up close (MapDetail.lua): the squares in view, at the strength of this zoom
	F.Call(ns.MapDetail.Update, ns.MapDetail, x, y, min(0.5, vw / (w * scale) / 2), min(0.5, vh / (h * scale) / 2), w, h, scale, zoom, MaxZoom())
	-- the pins, the character and the group are on the canvas and move with it: laid out
	-- again only when its scale changes (zoom, a new map, the window's size). While the zoom
	-- glides, only kept at their size on screen (Pins:Rescale: no clusters, no selection), laid
	-- out once it settles (this same call, with zoom == target)
	if scale ~= laidScale or (rescaled and zoom == target) then
		if zoom ~= target then
			rescaled = true
			ns.Pins:Rescale()
		else
			-- (also when the glide came back to the scale laid out before: the pins were kept for
			-- the frames in between)
			rescaled = false
			laidScale = scale
			if not fresh then ns.Pins:Layout() end
		end
		OwnMap:UpdateUnits()
	else
		-- (moved at the same scale: only the pins of places coming into view, Pins:Pan)
		ns.Pins:Pan()
	end
	-- the areas are drawn for a size on screen (the frame's scale does not scale what it drew):
	-- again for each new scale, in the same frame (OnUpdate, after this), so they keep with the
	-- map while the zoom glides
	if areas and scale ~= areasScale then
		areasDirty = true
	end
end

-- What is in view (0-1 on the map: left, top, right, bottom), for the pins (Pins:SetView: only the
-- places in view get one).
local function ViewRect()
	local fit = Fit()
	if not fit then return end
	local scale = fit * zoom
	local x, y = Clamp(wantX, wantY, scale)
	local vw, vh = view:GetSize()
	local w, h = Size()
	local halfX, halfY = vw / (w * scale) / 2, vh / (h * scale) / 2
	return x - halfX, y - halfY, x + halfX, y + halfY
end

-- The view placed again where it is (an option of what it draws changed).
function OwnMap:Replace()
	if active then Place() end
end

-- The quest areas come from the data the game holds for one map: its own map's while the world
-- map is open (QuestAreas.lua), and ours moves by itself (Core.lua: our code never changes the
-- game's map). Shown on another zone of the same continent, the frame is laid where the game's map
-- lies on ours and draws for that map: the areas near the zone the map was opened in show on its
-- neighbours too, in place (Un'Goro opened from Thousand Needles, 30/11). areasOn: the map drawn for
-- and its rectangle on ours (0-1).
local areasOn = {left = 0, right = 1, top = 0, bottom = 1}
local zoneLike = {} -- uiMapID -> a zone or below (not a continent, not the world)
local function ZoneLike(id)
	local known = zoneLike[id]
	if known == nil then
		local info = C_Map.GetMapInfo(id)
		known = info and info.mapType and info.mapType >= ZONE_TYPE or false
		zoneLike[id] = known
	end
	return known
end

local function AreasFor()
	local held = ns.QuestAreas.HeldMap()
	if held and held ~= mapID and ZoneLike(held) and ZoneLike(mapID) then
		local h, m = ns.MapRect(held), ns.MapRect(mapID)
		if h and m and h[5] == m[5] then
			-- (a map's x runs along the world's y: Core.lua, MapRect)
			return held, (h[2] - m[2]) / m[4], (h[2] + h[4] - m[2]) / m[4], (h[1] - m[1]) / m[3], (h[1] + h[3] - m[1]) / m[3]
		end
	end
	return mapID, 0, 1, 0, 1
end

function OwnMap.DrawAreas()
	if not (active and areas and mapID) then return end
	local drawFor, left, right, top, bottom = AreasFor()
	areasOn.map, areasOn.left, areasOn.right, areasOn.top, areasOn.bottom = drawFor, left, right, top, bottom
	local w, h = Size()
	areas:ClearAllPoints()
	areas:SetPoint("TOPLEFT", canvas, "TOPLEFT", left * w, -top * h)
	areas:SetSize((right - left) * w, (bottom - top) * h)
	areasScale = canvas:GetScale()
	areas:GetRect() -- (its place for the new scale worked out now, not at the frame's end)
	ns.QuestAreas:Draw(areas, drawFor)
	hover.map = nil -- (the quest under the cursor looked at again, the cursor still or not)
end

-- The cursor on our map (0-1), or nil when it is not over it.
function OwnMap:Cursor()
	if not (active and view:IsVisible() and view:IsMouseOver()) then return end
	local x, y = GetCursorPosition()
	local scale = canvas:GetEffectiveScale()
	local left, top = canvas:GetLeft(), canvas:GetTop()
	local w, h = Size()
	if not (left and top and w > 0 and h > 0) then return end
	return (x / scale - left) / w, (top - y / scale) / h
end

-- How far around the cursor an area with a story still answers, in UI pixels on screen, as
-- shares of the map (SpokenPlaces.lua, AreaAt): the same reach at every zoom.
local STORY_REACH = 24
local function StoryReach()
	local w, h = Size()
	local scale = canvas:GetEffectiveScale() / UIParent:GetEffectiveScale()
	if not (w > 0 and h > 0 and scale > 0) then return nil end
	return STORY_REACH / (w * scale), STORY_REACH / (h * scale)
end

-- The explored area at x, y on the shown map (the game names only explored ones, as its own map's
-- label does: MapUtil.FindBestAreaNameAtMouse): its name and level, or nil. Asked again only when
-- the cursor moves (the hover asks 20 times a second).
local lastArea = {}
local function AreaAt(x, y)
	local kx, ky = floor(x * 1000), floor(y * 1000)
	if lastArea.map == mapID and lastArea.x == kx and lastArea.y == ky then
		return lastArea.name, lastArea.level
	end
	lastArea.map, lastArea.x, lastArea.y, lastArea.name, lastArea.level = mapID, kx, ky, nil, nil
	local explore = C_MapExplorationInfo
	if not (explore and explore.GetExploredAreaIDsAtPosition) then return end
	local ok, ids = pcall(explore.GetExploredAreaIDsAtPosition, mapID, CreateVector2D(x, y))
	if not (ok and type(ids) == "table") then return end
	for _, areaID in ipairs(ids) do
		local name = type(areaID) == "number" and not issecret(areaID) and F.ReadableText(C_Map.GetAreaInfo(areaID))
		if name then
			lastArea.name, lastArea.level = name, S.AreaLevel(areaID)
			break
		end
	end
	return lastArea.name, lastArea.level
end

-- The name under the cursor at the top of the map, its level under it (colored text, or nil) and,
-- for an area with a story, the hint to click: on a dark see-through card, readable over any art.
local labelName, labelLevel, labelHint
local function ShowLabel(name, level, hint)
	hint = hint and true or false
	if name == labelName and level == labelLevel and hint == labelHint then return end
	labelName, labelLevel, labelHint = name, level, hint
	if not name then
		labelBox:Hide()
		return
	end
	label:SetText(name)
	local width, height = label:GetStringWidth(), label:GetStringHeight()
	levelLine:SetShown(level ~= nil)
	if level then
		levelLine:SetText(L.HOVER_LEVEL:format(level))
		width, height = max(width, levelLine:GetStringWidth()), height + CARD.lineGap + levelLine:GetStringHeight()
	end
	storyHint:ClearAllPoints()
	storyHint:SetPoint("TOP", level and levelLine or label, "BOTTOM", 0, -CARD.lineGap)
	storyHint:SetShown(hint)
	if hint then
		width, height = max(width, storyHint:GetStringWidth()), height + CARD.lineGap + storyHint:GetStringHeight()
	end
	labelBox:SetSize(width + 2 * CARD.padX, height + 2 * CARD.padY)
	labelBox:Show()
end

local function UpdateHover()
	local x, y = ns.MapCursor() -- (ours: read once a frame for the lines at the bottom too)
	if (drag and drag.moved) or not x or x < 0 or x > 1 or y < 0 or y > 1 then
		x, y = nil, nil
	end
	-- the cursor on the same spot of the same map, at the same scale, the tooltip's owner the same:
	-- nothing to look at again (twenty times a second with the map open and still)
	local scale, owner = canvas:GetScale(), GameTooltip:GetOwner()
	if hover.map == mapID and hover.x == x and hover.y == y and hover.scale == scale and hover.owner == owner then
		return
	end
	hover.map, hover.x, hover.y, hover.scale, hover.owner = mapID, x, y, scale, owner
	local name, level, story, storyX, storyY = nil, nil, nil, nil, nil
	if x then
		local info = C_Map.GetMapInfoAtPosition(mapID, x, y)
		if info and info.mapID and info.mapID ~= mapID and info.name then
			-- a zone of the continent (a city of the zone): its range, as the level line has it
			name = info.name
			local low, high = ns.ZoneLevels.Range(info.mapID)
			level = low and ns.LevelText(low, high, true)
		elseif not (drag and drag.moved) then
			-- an area with a story of Spoken Places: named in the accent, lit, a hint to click
			-- (within a reach of the cursor; the light is the piece where it answered); else the
			-- explored area under the cursor, in the game's gold. Its level under it, in its color.
			local area, _, _, ax, ay = ns.SpokenPlaces:AreaAt(mapID, x, y, StoryReach())
			story, storyX, storyY = area, ax, ay
			local areaName, areaLevel = AreaAt(ax or x, ay or y)
			name = story and F.Theme.Paint("accent", story) or areaName
			level = name and areaLevel and S.LevelInColor(areaLevel)
		end
	end
	ShowLabel(name, level, story ~= nil)
	S.LightStoryAt(story, storyX, storyY)
	-- the quest whose area is under the cursor, unless a pin has the tooltip (the areas' frame may lie
	-- on another map's place: DrawAreas; owner: read above)
	local shown = x and (not owner or owner == view) and ns.QuestAreas:Tooltip(areas, view,
		(x - areasOn.left) / (areasOn.right - areasOn.left), (y - areasOn.top) / (areasOn.bottom - areasOn.top))
	if not shown and owner == view then
		GameTooltip:Hide()
	end
	S.UpdateHighlight(x, y)
	S.UpdateHoverOverlays(x, y)
end


--[[ The character and the group ]]--

-- (our marks: what each was placed at is kept on it, and it is placed again only when that changed:
-- twenty times a second, up to 40 of them in a raid, most of them still)
local function PlaceMark(frame, x, y, k, w, h)
	if frame.markX == x and frame.markY == y and frame.markK == k and frame.markW == w and frame.markH == h
		and frame:IsShown() then return end
	frame.markX, frame.markY, frame.markK, frame.markW, frame.markH = x, y, k, w, h
	frame:SetScale(k)
	frame:ClearAllPoints()
	frame:SetPoint("CENTER", canvas, "TOPLEFT", x * w / k, -y * h / k)
	frame:Show()
end

local function MemberEnter(self)
	if not self.unit then return end
	GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
	GameTooltip:SetText(UnitName(self.unit) or "", 1, 1, 1)
	GameTooltip:Show()
end

local function Member(index)
	local frame = members[index]
	if frame then return frame end
	frame = CreateFrame("Button", nil, marks)
	frame:SetSize(MEMBER_SIZE, MEMBER_SIZE)
	frame.Icon = frame:CreateTexture(nil, "ARTWORK")
	frame.Icon:SetAllPoints()
	frame.Icon:SetTexture(ns.PARTY_ICON)
	frame:SetScript("OnEnter", MemberEnter)
	frame:SetScript("OnLeave", GameTooltip_Hide)
	members[index] = frame
	return frame
end

function OwnMap:UpdateUnits()
	if not (active and mapID) then return end
	local scale = canvas:GetScale()
	if not scale or scale <= 0 then return end
	local k = ns.db.pinScale / scale
	local w, h = Size()

	local count = 0
	local raid = IsInRaid()
	local size = raid and GetNumGroupMembers() or GetNumSubgroupMembers()
	for i = 1, size do
		local unit = raid and ns.RAID_UNITS[i] or ns.PARTY_UNITS[i]
		if not UnitIsUnit(unit, "player") then
			local x, y = ns.PlayerPosition(mapID, unit)
			if x then
				count = count + 1
				local frame = Member(count)
				frame.unit = unit
				local _, class = UnitClass(unit)
				if issecret(class) or not class then class = false end
				if frame.markClass ~= class then -- (painted again only for another class)
					frame.markClass = class
					local color = class and RAID_CLASS_COLORS[class]
					if color then
						frame.Icon:SetVertexColor(color.r, color.g, color.b)
					else
						frame.Icon:SetVertexColor(1, 1, 1)
					end
				end
				PlaceMark(frame, x, y, k, w, h)
			end
		end
	end
	for i = count + 1, #members do
		members[i]:Hide()
		members[i].unit = nil
	end

	local x, y = ns.PlayerPosition(mapID)
	local facing = GetPlayerFacing and GetPlayerFacing()
	if x and type(facing) == "number" and not issecret(facing) then
		local texture = ns.db.playerArrow and ns.Arrow.TEXTURE or ns.Arrow.GAME_MAP
		if arrow.markTexture ~= texture then
			arrow.markTexture = texture
			arrow.Icon:SetTexture(texture)
		end
		if arrow.markFacing ~= facing then
			arrow.markFacing = facing
			arrow.Icon:SetRotation(facing)
		end
		PlaceMark(arrow, x, y, k, w, h)
	else
		arrow:Hide()
	end
end


--[[ Zoom, drag, follow ]]--

local function CurrentScale()
	return (Fit() or 1) * zoom
end

-- Where a wheel zoom holds the map: the point under the cursor, and how far it is from the
-- view's middle (view units), kept as the scale changes. Over the character's arrow it holds
-- the arrow and following goes on; anywhere else following stops.
local function WheelAnchor()
	local mx, my = OwnMap:Cursor()
	local fit = Fit()
	if not (mx and fit) then
		follow.paused = true
		return
	end
	local scale = fit * zoom
	local w, h = Size()
	local px, py = ns.PlayerPosition(mapID)
	local reach = ARROW_SIZE * (ns.db.pinScale or 1) * 0.6
	if px and abs(px - mx) * w * scale <= reach and abs(py - my) * h * scale <= reach then
		mx, my = px, py
	else
		follow.paused = true
	end
	local x, y = Clamp(wantX, wantY, scale)
	return {x = mx, y = my, dx = (mx - x) * w * scale, dy = (my - y) * h * scale}
end

-- atCursor: the wheel, which zooms towards the point under the cursor (the buttons zoom
-- around the view's middle).
function OwnMap:Zoom(direction, atCursor)
	if not active then return end
	local wanted = target * (direction > 0 and STEP or 1 / STEP)
	wanted = max(1, min(MaxZoom(), wanted))
	if wanted < 1.02 then wanted = 1 end
	if wanted == target then return end -- (already all the way in or out)
	-- from where the view is now: a middle wanted past the edge would pull the view back there
	wantX, wantY = Clamp(wantX, wantY, CurrentScale())
	anchor = atCursor and WheelAnchor() or nil
	target = wanted
end

-- Centers on the character (zooming in when the map is whole) and follows again. On another
-- map it goes back to the one you are in first. switched: already went back.
function OwnMap:Center(switched)
	if not active then return end
	follow.paused = false
	anchor = nil
	local x, y = ns.PlayerPosition(mapID)
	if not x then
		local best = not switched and C_Map.GetBestMapForUnit("player")
		if not best or best == mapID then return end
		OwnMap:ShowMap(best)
		return OwnMap:Center(true)
	end
	if target < 1.01 then
		target = min(MaxZoom(), CENTER_ZOOM)
	end
	wantX, wantY = x, y
	Place()
end

-- The game's "Map Pin" button (WorldMapTrackingPinButton, on its map's corner) turned on: its next
-- click on the map sets the waypoint there. The game's own canvas, under ours, never gets that click,
-- so ours does it (as a Ctrl+click), and the button turns itself off on USER_WAYPOINT_UPDATED (its own
-- event handler). Only its field is read; nothing is written on it.
local function PinMode()
	local button = WorldMapFrame and WorldMapFrame.WorldMapTrackingPinButton
	return button ~= nil and button.isActive == true and button:IsVisible()
end
local pinCursor = false -- the game's map pin as the cursor over our map, in that mode

local function Click()
	local x, y = OwnMap:Cursor()
	if not (x and x >= 0 and x <= 1 and y >= 0 and y <= 1) then return end
	if IsControlKeyDown() or PinMode() then
		ns:ToggleWaypoint(mapID, x, y)
		return
	end
	local info = C_Map.GetMapInfoAtPosition(mapID, x, y)
	if info and info.mapID and info.mapID ~= mapID then
		OwnMap:ShowMap(info.mapID)
	else
		-- an area of the zone with a story of Spoken Places: its story (SpokenPlaces.lua)
		ns.SpokenPlaces:Click(mapID, x, y, StoryReach())
	end
end

local function OnMouseDown(_, button)
	if button ~= "LeftButton" then return end
	local x, y = GetCursorPosition()
	local cx, cy = Clamp(wantX, wantY, CurrentScale())
	drag = {x = x, y = y, cx = cx, cy = cy, moved = false}
end

local function OnMouseUp(_, button)
	if button == "LeftButton" then
		local held = drag
		drag = nil
		if held and not held.moved then
			follow.paused = true -- clicked somewhere (a zone opened follows again: LoadMap)
			Click()
		end
	elseif button == "RightButton" then
		ns.ShowParentMap()
	end
end

local function OnUpdate(_, elapsed)
	local moved = false
	if zoom ~= target then
		zoom = zoom + (target - zoom) * min(1, elapsed * 12)
		if abs(target - zoom) < 0.002 then zoom = target end
		local fit = anchor and Fit()
		if fit then -- the point under the cursor stays there
			local w, h = Size()
			wantX = anchor.x - anchor.dx / (w * fit * zoom)
			wantY = anchor.y - anchor.dy / (h * fit * zoom)
		end
		moved = true
	elseif anchor then
		anchor = nil
	end
	if drag then
		if not IsMouseButtonDown("LeftButton") then
			drag = nil -- let go somewhere the map did not see
		else
			local x, y = GetCursorPosition()
			local dx, dy = x - drag.x, y - drag.y
			if not drag.moved and (abs(dx) > DRAG_PIXELS or abs(dy) > DRAG_PIXELS) then
				drag.moved = true
				follow.paused = true -- dragged somewhere: it stays there
				anchor = nil
			end
			if drag.moved then
				local scale = canvas:GetEffectiveScale()
				local w, h = Size()
				wantX, wantY = Clamp(drag.cx - dx / scale / w, drag.cy + dy / scale / h, CurrentScale())
				moved = true
			end
		end
	end
	follow.wait = follow.wait - elapsed
	if follow.wait <= 0 then
		follow.wait = FOLLOW_EVERY
		if ns.db.mapFollow and not follow.paused and not drag and not anchor and target > 1.01 then
			local x, y = ns.PlayerPosition(mapID)
			if x and (abs(x - wantX) > 0.0005 or abs(y - wantY) > 0.0005) then
				wantX, wantY = x, y
				moved = true
			end
		end
	end
	if moved then Place() end
	-- the game's map pin as the cursor while its "Map Pin" mode waits for the click (PinMode)
	if PinMode() and view:IsMouseOver() then
		SetCursor("MAP_PIN_CURSOR")
		pinCursor = true
	elseif pinCursor then
		pinCursor = false
		ResetCursor()
	end
	-- the areas after the map is placed: drawn for the scale shown in this frame. Drawn with the
	-- scale still changing, once more at the next frame (the client may lay out the new scale
	-- only by then): the last one is right.
	if areasDirty then
		areasDirty = false
		areasSettle = true
		OwnMap.DrawAreas()
	elseif areasSettle then
		areasSettle = false
		OwnMap.DrawAreas()
	end
	local tick = ns.MapTick(HOVER_EVERY)
	if tick ~= hoverTick then
		hoverTick = tick
		UpdateHover()
		OwnMap:UpdateUnits() -- (the character and the group move by themselves)
		S.FindForeign()
	end
	S.ForeignTick(elapsed)
end

--[[ Frames ]]--

local function Create()
	if view then return end
	view = CreateFrame("Frame", nil, scroll)
	view:SetAllPoints(scroll)
	view:SetFrameLevel(scroll:GetFrameLevel() + 2) -- over the game's canvas, under our bars and buttons
	view:SetClipsChildren(true)
	view:EnableMouse(true)
	view:EnableMouseWheel(true)
	-- (the map closed with the game's map pin as the cursor: the usual one back)
	view:HookScript("OnHide", function()
		if pinCursor then
			pinCursor = false
			ResetCursor()
		end
	end)
	local background = view:CreateTexture(nil, "BACKGROUND", nil, -8)
	background:SetAllPoints()
	background:SetColorTexture(0, 0, 0, 1)

	canvas = CreateFrame("Frame", nil, view)
	canvas:SetSize(1002, 668)
	canvas:SetFrameLevel(view:GetFrameLevel() + 1)

	-- the art, cut at the map's edges (its tiles reach past them); the pins are not cut
	art = CreateFrame("Frame", nil, canvas)
	art:SetAllPoints()
	art:SetClipsChildren(true)
	highlight = art:CreateTexture(nil, "OVERLAY")
	highlight:SetBlendMode("ADD")
	highlight:Hide()
	S.view, S.canvas, S.art, S.highlight = view, canvas, art, highlight
	ns.MapDetail:Attach(art) -- the minimap's squares, over the art (MapDetail.lua)

	-- quest areas, over the art and under the pins (+5)
	areas = ns.QuestAreas:Create(canvas)
	if areas then
		areas:SetAllPoints()
		areas:SetFrameLevel(canvas:GetFrameLevel() + 2)
	end

	-- the character and the group, over the pins
	marks = CreateFrame("Frame", nil, canvas)
	marks:SetAllPoints()
	marks:SetFrameLevel(canvas:GetFrameLevel() + 40)
	arrow = CreateFrame("Frame", nil, marks)
	arrow:SetSize(ARROW_SIZE, ARROW_SIZE)
	arrow:SetFrameLevel(marks:GetFrameLevel() + 5)
	arrow.Icon = arrow:CreateTexture(nil, "OVERLAY")
	arrow.Icon:SetAllPoints()
	arrow:Hide()

	-- the zone or area under the cursor, at the top (the game's area label is on its hidden canvas):
	-- its name, its level and the story hint on a see-through card (ShowLabel; the map's card, Core.lua)
	local T = F.Theme
	local top = CreateFrame("Frame", nil, view)
	top:SetAllPoints()
	top:SetFrameLevel(view:GetFrameLevel() + 60)
	labelBox = CreateFrame("Frame", nil, top)
	labelBox:SetPoint("TOP", 0, -T.space.sm)
	ns.MapCard(labelBox)
	labelBox:Hide()
	label = T.Text(labelBox, "Title", "OVERLAY")
	label:SetPoint("TOP", 0, -CARD.padY)
	levelLine = T.Text(labelBox, "Body", "OVERLAY")
	levelLine:SetPoint("TOP", label, "BOTTOM", 0, -CARD.lineGap)
	levelLine:Hide()
	-- other addons' markers left on the game's map: a line on its own card (OwnMapForeign.lua)
	S.CreateForeignHint(top)
	-- under the area's name: a click opens its story (SpokenPlaces.lua)
	storyHint = T.Text(labelBox, "Small", "OVERLAY")
	storyHint:SetPoint("TOP", label, "BOTTOM", 0, -CARD.lineGap)
	storyHint:SetText(L.SPOKEN_CLICK_HINT)
	storyHint:Hide()

	-- The game's quest log toggle (an overlay frame of the map, at the view's bottom right, a level
	-- over the game's view) stayed under ours: once the log was closed, it could not be opened
	-- again. Raised with our rail (MapZoom.lua); not protected, only its level changes.
	local toggle = map.SidePanelToggle
	if toggle and toggle.SetFrameLevel then
		toggle:SetFrameLevel(math.min(scroll:GetFrameLevel() + 9000, 9900))
	end

	view:SetScript("OnMouseDown", OnMouseDown)
	view:SetScript("OnMouseUp", OnMouseUp)
	view:SetScript("OnMouseWheel", function(_, delta) OwnMap:Zoom(delta > 0 and 1 or -1, true) end)
	view:SetScript("OnUpdate", OnUpdate)
	view:SetScript("OnSizeChanged", function() if active then Place() end end)
	view:Hide()
end

-- Opened on a map shown whole (the game opens it on the map you are in, a new one starts whole:
-- LoadMap): back at the zoom it was closed at on the map you were in, around you (the option
-- "mapOpenZoom"; the zoom kept by OnHide). True when it zoomed (the caller places the map).
local function OpenZoom()
	local saved = ns.db.mapLastZoom
	if not (ns.db.mapOpenZoom and target < 1.01 and type(saved) == "number" and saved > 1.01) then return false end
	local x, y = ns.PlayerPosition(mapID)
	if not x then return false end
	target = min(MaxZoom(), saved)
	zoom = target
	anchor = nil
	wantX, wantY = x, y
	return true
end

-- Builds the shown map (a new map starts whole): the one asked for, or the game's (it changed
-- its map: opening, its navigation bar). Our map moves by itself: see Core.lua, ShownMapID.
-- One layout of the pins per opening or new map: a new map's pins are laid out once collected
-- (ShownMapChanged -> Pins:Refresh, Place(fresh) lays out none before), and the opening's zoom is
-- set before the map is placed (OpenZoom here, not after in OnShow: one more layout).
local function LoadMap(force, wanted)
	if not active then return end
	local id = wanted or map:GetMapID()
	local changed = id ~= mapID
	local fresh = changed or force
	if fresh then
		if id ~= mapID then
			zoom, target, wantX, wantY = 1, 1, 0.5, 0.5
			drag, anchor = nil, nil
			follow.paused = false -- another map: not taken over yet
		end
		mapID = id
		laidScale = nil -- another canvas: the pins are laid out again
		exploredDirty = false
		S.LoadArt()
		S.LoadExplored()
		F.Call(ns.MapDetail.Load, ns.MapDetail, mapID) -- (after LoadArt: the canvas has the map's size)
		OwnMap.DrawAreas()
		S.UpdateHighlight(nil)
		ShowLabel(nil)
		S.LightStory(nil)
	end
	-- the map's opening (the game sets its map as it opens: WorldMapMixin:OnShow)
	if opening and map:IsShown() then
		opening = false
		OpenZoom()
	end
	Place(fresh)
	if fresh then
		ns:Fire("ShownMapChanged", mapID)
	end
end

function OwnMap:ShowMap(id)
	LoadMap(false, id)
end

-- The game's canvas is hidden and shown again only while the map is closed: with the map
-- open, hiding or showing it runs the scripts of every pin on it from our code, which marks
-- them as ours (in combat the game then blocks them). Switched with the map open, ours takes
-- over when the map opens again.
local pending

local function Switch(on)
	if on == active then
		pending = nil
		return
	end
	if map:IsVisible() then
		pending = on
		ns:Print(L.OWN_MAP_REOPEN)
		return
	end
	pending = nil
	active = on
	if on then
		Create()
		mapID = nil
		gameCanvas:Hide()
		view:Show()
		ns.Pins:SetView(ViewRect)
		ns.Pins:SetHost(canvas, canvas:GetFrameLevel() + 5)
		LoadMap(true)
	else
		if view then view:Hide() end
		drag = nil
		ns.MapDetail:Clear()
		F.Call(S.ReleaseForeign)
		gameCanvas:Show()
		ns.Pins:SetView(nil)
		ns.Pins:SetHost(gameCanvas)
		ns.GamePins:Apply() -- the game's pins in our look again (left alone while ours was on)
		ns:Fire("ShownMapChanged", map:GetMapID())
	end
	laidScale = nil
	ns.MapZoom:RefreshButtons()
end

function OwnMap:Apply()
	if not map then return end
	Switch(ns.db.ownMap and true or false)
end

-- The map without fog or the level colors switched or changed: the explored layer drawn again (now,
-- or at the next open).
function OwnMap:RefreshExplored()
	if not active then return end
	if map:IsShown() then S.LoadExplored() else exploredDirty = true end
end

function OwnMap:Toggle()
	ns.db.ownMap = not ns.db.ownMap
	self:Apply()
	if pending == nil then -- (else it told it waits for the map to open again)
		ns:Print(ns.db.ownMap and L.OWN_MAP_ON or L.OWN_MAP_OFF)
	end
end

local function Setup()
	map = WorldMapFrame
	scroll = map and map.ScrollContainer
	gameCanvas = map and map.GetCanvas and map:GetCanvas()
	if not (scroll and gameCanvas) then return end
	S.map, S.scroll, S.gameCanvas = map, scroll, gameCanvas
	hooksecurefunc(map, "OnMapChanged", function() LoadMap() end)
	-- every map the game is set to, the same one too: opening (back to the map you are in),
	-- its navigation bar, the quest log. (OnMapChanged fires only for another map: ours, which
	-- moves by itself, would stay where it was browsed.)
	hooksecurefunc(map, "SetMapID", function(_, id)
		if type(id) == "number" then LoadMap(false, id) end
	end)
	map:HookScript("OnShow", function()
		if not active then return end
		follow.paused = false
		-- (the opening's zoom: set by LoadMap as the game set its map; else, opened without it, now)
		if opening then
			opening = false
			if OpenZoom() then Place() end
		end
		if exploredDirty then -- explored while the map was closed
			exploredDirty = false
			S.LoadExplored()
		end
		areasDirty = true -- the quests may have changed meanwhile
	end)
	-- closed: a switch asked for with the map open now (see Switch); the game's canvas kept
	-- hidden under ours (only now: no script runs on a closed map)
	map:HookScript("OnHide", function()
		opening = true -- (the next LoadMap while shown is the opening's: OpenZoom)
		-- the zoom of the map you are in, for the next opening (shown whole: whole next time too);
		-- a zone's or a town's, not a continent's (the map opens on yours)
		local info = active and mapID and C_Map.GetMapInfo(mapID)
		if info and info.mapType and info.mapType >= ZONE_TYPE and ns.PlayerPosition(mapID) then
			ns.db.mapLastZoom = target
		end
		if pending ~= nil then
			Switch(pending)
		elseif active and gameCanvas:IsShown() then
			gameCanvas:Hide()
		end
	end)
	OwnMap:Apply()
end

ns:RegisterEvent("MAP_EXPLORATION_UPDATED", function()
	if not active then return end
	if map:IsShown() then
		S.LoadExplored() -- (only the explored areas change, not the map's art)
	else
		exploredDirty = true
	end
end)
-- (the level colors are the character's level's: painted again a moment after it changes, the
-- game's level being late at the event)
ns:RegisterEvent("PLAYER_LEVEL_UP", function()
	if ns.db.mapLevels then ns:Defer("ownMapLevels", function() OwnMap:RefreshExplored() end, 1) end
end)

ns:On("Login", function()
	if WorldMapFrame then
		Setup()
	elseif EventUtil and EventUtil.ContinueOnAddOnLoaded then
		EventUtil.ContinueOnAddOnLoaded("Blizzard_WorldMap", Setup)
	end
end)
