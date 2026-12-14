--[[
	Options of the Map part (world map and minimap), declared for the options window
	(Settings/Registry.lua explains the rows; Settings/Panel.lua draws them). The commands
	and the data credit are on the General page.

	Every option of the old pages is here, with the same saved key and the same effect.
--]]

local _, F = ...
local ns = F.Map
local L = ns.L
local S = F.Settings
local UI = F.UI

local function Page(key, title, icon, order)
	return {key = key, title = title, icon = "Interface\\Icons\\" .. icon, order = order, group = "map",
		domain = "map", db = function() return ns.db end, defaults = ns.defaults}
end

local function Pins() ns.Pins:MarkDirty() end


--[[ World map ]]--

S:AddPage(Page("worldmap", L.SECTION_MAP, "INV_Misc_Map_01", 10), function(P)
	P:Section(L.SEC_ICONS, {note = L.PINS_DESC})
	P:Check{"dungeons", L.OPT_DUNGEONS, half = true, apply = Pins}
	P:Check{"piers", L.OPT_PIERS, half = true, apply = Pins}
	-- (the game's flight master tracking is off only while ours are drawn: back at once when not)
	P:Check{"flights", L.OPT_FLIGHTS, tip = L.OPT_FLIGHTS_DESC, half = true, apply = function()
		Pins()
		ns.Minimap:ApplyOwnTracking()
	end}
	local quests = P:Check{"quests", L.OPT_QUESTS, tip = L.OPT_QUESTS_DESC, half = true, apply = Pins}
	local turnins = P:Check{"turnins", L.OPT_TURNINS, tip = L.OPT_TURNINS_DESC, half = true, apply = Pins}
	P:Check{"graveyards", L.OPT_GRAVEYARDS, tip = L.OPT_GRAVEYARDS_DESC, half = true, apply = Pins}
	P:Check{"corpse", L.OPT_CORPSE, tip = L.OPT_CORPSE_DESC, half = true, apply = Pins}
	-- (the gray turn-ins are a kind of turn-in; the blue repeatables, of the quests to take)
	P:Check{"turninsPending", L.OPT_TURNINS_PENDING, parent = turnins, apply = Pins}
	P:Check{"repeatables", L.OPT_REPEATABLES, parent = quests, tip = L.OPT_REPEATABLES_DESC,
		apply = function() ns.Quests:Reset() end}
	local convergences = P:Check{"convergences", L.OPT_CONVERGENCES, tip = L.OPT_CONVERGENCES_DESC, apply = Pins}
	P:Check{"convergencesAll", L.OPT_CONVERGENCES_ALL, parent = convergences, apply = Pins}
	P:Check{"playerArrow", L.OPT_PLAYER_ARROW, apply = function() ns.Arrow:Apply() end}
	P:Check{"gamePins", L.OPT_GAME_PINS, tip = L.OPT_GAME_PINS_DESC, apply = function() ns.GamePins:Apply() end}
	P:Check{"questLog", L.OPT_QUEST_LOG, tip = L.OPT_QUEST_LOG_DESC, apply = function() ns.QuestLog:Apply() end}
	P:Check{"mapFilterButton", L.OPT_MAP_FILTER_BUTTON, tip = L.FILTER_TIP, apply = function() ns.MapZoom:RefreshButtons() end}
	P:Slider{"pinScale", L.OPT_PIN_SCALE, 0.6, 1.6, 0.1, percent = true, live = true, half = true,
		apply = function() ns.Pins:Layout() end}
	P:Slider{"pinAlpha", L.OPT_PIN_ALPHA, 0.3, 1, 0.05, percent = true, live = true, half = true,
		apply = function() ns.Pins:Layout() end}

	P:Section(L.SEC_SERVICES, {note = L.SERVICES_DESC})
	local services = P:Check{"mapServices", L.OPT_MAP_SERVICES, apply = Pins}
	for _, kind in ipairs(ns.ServicePins.KINDS) do
		P:Check{"svc_" .. kind, ns.ServicePins.LABELS[kind], half = true, parent = services, apply = Pins}
	end

	P:Section(L.SEC_RARES, {note = L.RARES_DESC})
	local rares = P:Check{"rares", L.OPT_RARES, tip = L.OPT_RARES_TIP, apply = function() ns.Rares:Apply() end}
	P:Check{"raresAlert", L.OPT_RARES_ALERT, parent = rares}
	P:Check{"raresSound", L.OPT_RARES_SOUND, parent = rares}
	P:Button{L.RARES_CLEAR, parent = rares, onClick = function() ns.Rares:Clear() end}

	P:Section(F.L.SEC_GATHER, {note = F.L.GATHER_DESC})
	P:Button{F.L.GATHER_OPEN, onClick = function() ns.Gathering:Open() end}
	local gather = P:Check{"gather", F.L.OPT_GATHER, tip = F.L.OPT_GATHER_TIP, apply = Pins}
	P:Check{"gatherOnlyMine", F.L.OPT_GATHER_MINE, tip = F.L.OPT_GATHER_MINE_TIP, parent = gather, apply = Pins}
	P:Button{F.L.GATHER_CLEAR, parent = gather, onClick = function()
		UI.Confirm({text = F.L.GATHER_CLEAR_ASK, onAccept = function() ns.Gathering:Clear() end})
	end}

	P:Section(L.MARKERS, {note = L.MARKERS_DESC})
	local markers = P:Check{"markersShown", L.OPT_MARKERS, apply = function()
		ns.Pins:MarkDirty()
		ns.MapZoom:RefreshButtons() -- (only the markers button: no rebuild of the game's map)
	end}
	-- the account's list or each character's own (the clear button then counts the one in use)
	local clearButton
	P:Choice{"markersScope", L.OPT_MARKERS_SCOPE, {
		{"account", L.MARKERS_SCOPE_ACCOUNT}, {"character", L.MARKERS_SCOPE_CHARACTER},
	}, tip = L.OPT_MARKERS_SCOPE_TIP, parent = markers, apply = function()
		ns.Pins:MarkDirty()
		if clearButton then clearButton:Refresh() end
	end}
	-- the button says how many there are
	P:Custom{label = L.MARKERS_CLEAR:format(0), parent = markers, build = function(parent)
		local button
		button = UI.Button(parent, {text = L.MARKERS_CLEAR:format(ns.Markers:Count()), onClick = function()
			ns.Markers:RemoveAll()
			button:Refresh()
		end})
		function button:Refresh()
			self:SetText(L.MARKERS_CLEAR:format(ns.Markers:Count()))
			self:SetWidth(math.max(80, math.ceil(self.fuiLabel:GetUnboundedStringWidth()) + 2 * F.Theme.space.lg))
		end
		button:Refresh()
		clearButton = button
		return button
	end}

	P:Section(L.SEC_INFO)
	P:Check{"coordsMap", L.OPT_COORDS_MAP, apply = function() ns.Coords:Refresh() end}
	local levels = P:Check{"zoneLevels", L.OPT_ZONE_LEVELS, apply = function() ns.ZoneLevels:Refresh() end}
	P:Check{"zoneFishing", L.OPT_ZONE_FISHING, tip = L.OPT_ZONE_FISHING_TIP, parent = levels,
		apply = function() ns.ZoneLevels:Refresh() end}
	local flight = P:Check{"flightTimer", F.L.OPT_FLIGHT_TIMER, tip = F.L.OPT_FLIGHT_TIMER_TIP,
		apply = function() ns.FlightTimer:Apply() end}
	P:Button{F.L.FLIGHT_FORGET, parent = flight, onClick = function() ns.FlightTimer:Forget() end}
	P:Check{"flightList", F.L.OPT_FLIGHT_LIST, tip = F.L.OPT_FLIGHT_LIST_TIP, apply = function() ns.FlightList:Apply() end}

	P:Section(L.SEC_WINDOW)
	local fade = P:Check{"fade", L.OPT_FADE, tip = L.OPT_FADE_TIP, apply = function() ns.MapFrame:ApplyGameFade() end}
	P:Slider{"fadeAlpha", L.OPT_FADE_ALPHA, 0.1, 0.9, 0.05, percent = true, live = true, parent = fade}
	-- the window's place and scale: the Hub's frame mover has it when it is on
	local function HubMoves() return ns.MapFrame:HubMovesMap() end
	local function OwnMoves() return not ns.MapFrame:HubMovesMap() end
	P:Note{L.MAP_BY_HUB, hidden = OwnMoves}
	P:Note{L.DRAG_MAP, hidden = HubMoves}
	P:Slider{"scale", L.OPT_SCALE, 0.5, 1.5, 0.05, percent = true, live = true, hidden = HubMoves,
		apply = function() ns.MapFrame:ApplySettings() end}
	P:Button{L.RESET_MAP, hidden = HubMoves, onClick = function() ns.MapFrame:ResetPosition() end}

	P:Section(L.OWN_MAP, {note = L.OWN_MAP_DESC})
	local own = P:Check{"ownMap", L.OPT_OWN_MAP, apply = function() ns.OwnMap:Apply() end}
	P:Check{"ownMapButton", L.OPT_OWN_MAP_BUTTON, parent = own, apply = function() ns.MapZoom:RefreshButtons() end}
	-- (not under the own map: the areas are on the own minimap too)
	local areas = P:Check{"questAreas", L.OPT_QUEST_AREAS, tip = L.OPT_QUEST_AREAS_TIP,
		apply = function() ns:Fire("QuestAreasChanged") end}
	P:Slider{"questAreaAlpha", L.OPT_QUEST_AREA_ALPHA, 0.15, 0.9, 0.05, percent = true, live = true, parent = areas,
		apply = function() ns.QuestAreas:Restyle() end}
	local inside = P:Check{"questAreaInside", L.OPT_QUEST_AREA_INSIDE, tip = L.OPT_QUEST_AREA_INSIDE_TIP,
		apply = function() ns.QuestAreas:ApplyInside() end}
	P:Check{"questAreaInsideSound", L.OPT_QUEST_AREA_INSIDE_SOUND, parent = inside}

	-- (the zoom is our own map's: the game's map is not zoomed from our code, MapZoom.lua)
	P:Section(L.SEC_MAP_ZOOM)
	local function Blocked() return ns.MapZoom:IsBlocked() end
	local function Open() return not ns.MapZoom:IsBlocked() end
	P:Note{L.MAP_ZOOM_OPENMAP, hidden = Open}
	P:Note{L.MAP_ZOOM_OWN, hidden = Blocked}
	P:Slider{"mapMaxZoom", L.OPT_MAP_MAX_ZOOM, 2, 8, 1, format = "%dx", hidden = Blocked}
	local detail = P:Check{"mapDetail", L.OPT_MAP_DETAIL, tip = L.OPT_MAP_DETAIL_TIP, hidden = Blocked,
		apply = function() ns.MapDetail:Apply() end}
	P:Slider{"mapDetailAlpha", L.OPT_MAP_DETAIL_ALPHA, 0.2, 1, 0.05, percent = true, live = true, parent = detail,
		hidden = Blocked, apply = function() ns.MapDetail:Apply() end}
	P:Check{"mapDetailAlways", L.OPT_MAP_DETAIL_ALWAYS, tip = L.DETAIL_ALWAYS_TIP, parent = detail, hidden = Blocked,
		apply = function() ns.MapDetail:Apply() end}
	local reveal = P:Check{"mapReveal", L.OPT_MAP_REVEAL, tip = L.OPT_MAP_REVEAL_TIP, hidden = Blocked,
		apply = function() ns.OwnMap:RefreshExplored() end}
	P:Slider{"mapRevealDim", L.OPT_MAP_REVEAL_DIM, 0.2, 0.9, 0.05, percent = true, live = true, parent = reveal,
		hidden = Blocked, apply = function() ns.OwnMap:RefreshExplored() end}
	local levelColors = P:Check{"mapLevels", L.OPT_MAP_LEVELS, tip = L.OPT_MAP_LEVELS_TIP, hidden = Blocked,
		apply = function() ns.OwnMap:RefreshExplored() end}
	P:Slider{"mapLevelsAlpha", L.OPT_MAP_LEVELS_ALPHA, 0.1, 0.7, 0.05, percent = true, live = true, parent = levelColors,
		hidden = Blocked, apply = function() ns.OwnMap:RefreshExplored() end}
	P:Check{"mapButtons", L.OPT_MAP_BUTTONS, hidden = Blocked, apply = function() ns.MapZoom:RefreshButtons() end}
	P:Check{"mapFollow", L.OPT_MAP_FOLLOW, tip = L.OPT_MAP_FOLLOW_TIP, hidden = Blocked}
	P:Check{"mapOpenZoom", L.OPT_MAP_OPEN_ZOOM, tip = L.OPT_MAP_OPEN_ZOOM_TIP, hidden = Blocked}
	local resize = P:Check{"mapResize", L.OPT_MAP_RESIZE, tip = L.OPT_MAP_RESIZE_TIP, hidden = Blocked,
		apply = function() ns.MapZoom:Apply() end}
	P:Button{L.RESET_MAP_SIZE, parent = resize, hidden = Blocked, onClick = function() ns.MapZoom:ResetSize() end}

	P:Section(L.SEC_DUNGEON_MAP)
	P:Check{"dungeonMap", L.OPT_DUNGEON_MAP, tip = L.OPT_DUNGEON_MAP_TIP, apply = function() ns.DungeonMap:Apply() end}
	P:Check{"dungeonTracker", F.L.OPT_DUNGEON_TRACKER, tip = F.L.OPT_DUNGEON_TRACKER_TIP,
		apply = function() ns.DungeonTracker:Refresh() end}
	P:Button{F.L.HISTORY_OPEN, onClick = function() ns.DungeonTracker:OpenHistory() end}
end)


--[[ Minimap ]]--

S:AddPage(Page("minimap", L.SECTION_MINIMAP, "Ability_Hunter_Pathfinding", 20), function(P)
	local Mini = ns.Minimap
	P:Section(L.SEC_SHAPE)
	local square = P:Check{"miniSquare", L.OPT_MINI_SQUARE, reload = true}
	P:Check{"miniCompass", L.OPT_MINI_COMPASS, parent = square, tip = L.OPT_MINI_COMPASS_TIP,
		apply = function() Mini:ApplyCompass() end}
	P:Slider{"miniScale", L.OPT_MINI_SCALE, 0.7, 1.6, 0.05, percent = true, live = true, half = true,
		apply = function() Mini:ApplyScale() end}
	P:Slider{"miniPinScale", L.OPT_MINI_PIN_SCALE, 0.5, 1.5, 0.05, percent = true, live = true, half = true,
		apply = function() Mini:UpdatePins(true) end}
	P:Slider{"miniPinAlpha", L.OPT_MINI_PIN_ALPHA, 0.3, 1, 0.05, percent = true, live = true, half = true,
		apply = function() Mini:UpdatePins(true) end}
	P:Check{"miniClutter", L.OPT_MINI_CLUTTER, reload = true, tip = L.OPT_MINI_CLUTTER_TIP}
	P:Check{"miniButtons", L.OPT_MINI_BUTTONS, reload = true, tip = L.OPT_MINI_BUTTONS_TIP}

	P:Section(L.OWN_MINIMAP, {note = L.OWN_MINIMAP_DESC})
	local own = P:Check{"ownMinimap", L.OPT_OWN_MINIMAP, apply = function() ns.OwnMinimap:Apply() end}
	P:Check{"ownMinimapTracking", L.OPT_OWN_MINIMAP_TRACKING, parent = own, tip = L.OPT_OWN_MINIMAP_TRACKING_TIP}

	P:Section(L.SEC_ZOOM)
	local wheel = P:Check{"miniWheel", L.OPT_MINI_WHEEL, reload = true, tip = L.OPT_MINI_WHEEL_TIP}
	P:Slider{"miniZoomReset", L.OPT_MINI_ZOOM_RESET, 0, 60, 5, parent = wheel, format = function(value)
		return value == 0 and L.MINI_NEVER or L.MINI_SECONDS:format(value)
	end}

	P:Section(L.SEC_MINI_EXTRAS)
	P:Check{"miniPins", L.OPT_MINI_PINS, tip = L.OPT_MINI_PINS_TIP, apply = function()
		Mini:RefreshPins()
		Mini:ApplyOwnTracking() -- (our flight masters go with the pins: the game's back, or off)
	end}
	P:Check{"miniTracking", L.OPT_MINI_TRACKING}
	P:Check{"miniOwnFlights", L.OPT_MINI_OWN_FLIGHTS, tip = L.OPT_MINI_OWN_FLIGHTS_TIP,
		apply = function() Mini:ApplyOwnTracking() end}
	P:Check{"miniOwnServices", L.OPT_MINI_OWN_SERVICES, tip = L.OPT_MINI_OWN_SERVICES_TIP,
		apply = function()
			Mini:ApplyOwnTracking(true)
			Mini:RefreshPins()
		end}
	P:Check{"miniPing", L.OPT_MINI_PING}
	P:Check{"coordsMinimap", L.OPT_COORDS_MINIMAP, tip = L.OPT_COORDS_MINIMAP_TIP,
		apply = function() ns.Coords:Refresh() end}
end)


-- Opens the options on the world map's page, or the minimap's ("minimap"). The window is
-- ours: it opens in combat too (its page waits for the fight to end).
function ns:OpenSettings(page)
	F:OpenOptions(page == "minimap" and "minimap" or "worldmap")
end
