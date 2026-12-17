--[[
	ForeverMap: flight timer.

	While on a flight path a small banner near the top of the screen shows where to, a bar of
	the way flown and the time left. On the flight master's map, a reachable point's tooltip
	says how long the flight takes.

	The time of a route: the character's own last flight of it when there is one (learned at
	every landing, per account: ns.db.flightLearned["fromNode:toNode"] = seconds), else its hops
	added up, each a learned time or the game's path length (Data/FlightTimes.lua, made by
	tools/game/taxi_times.py). Unknown when a hop is in neither: then the banner counts up.

	The route is read from the flight map when the flight is taken (TakeTaxiNode, followed): the
	hops (GetNumRoutes / TaxiGetNodeSlot) and their taxi node IDs (C_TaxiMap.GetAllTaxiNodes, by
	the slot's name: this client's nodes have no slot index).
	The flight starts when the character is on the taxi (UnitOnTaxi after PLAYER_CONTROL_LOST)
	and ends when it is not (PLAYER_CONTROL_GAINED). The flight in progress is kept for the
	character (ns.char.flight), so a /reload in the air picks the banner up again. A flight's
	time is not learned when it does not fly the whole route in one go: landed early (the leave
	button: TaxiRequestEarlyLanding), or picked up after a login in the air (the time away in it).
	The banner moves in the game's Edit Mode (Layout/EditMode.lua).
--]]

local _, F = ...
local ns = F.Map
local T = F.Theme
local Skin = T.Skin
local UI = F.UI
local L = F.L -- (F.AddStrings writes there; the map's own table is ns.L)

local FlightTimer = {}
ns.FlightTimer = FlightTimer

F.AddStrings({
	FLIGHT_TITLE = "Flight timer",
	FLIGHT_TO = "To %s",
	FLIGHT_TIME = "Flight: %s",
	FLIGHT_TIME_LEARNED = "Flight: %s (your last one)",
	FLIGHT_ARRIVING = "arriving",
	OPT_FLIGHT_TIMER = "Flight timer",
	OPT_FLIGHT_TIMER_TIP = "On a flight path, a banner shows where to and the time left; the flight map's tooltip says how long a flight takes. Each flight you make is timed, and that time is used from then on.",
	FLIGHT_FORGET = "Forget the flight times learned",
	FLIGHT_FORGOTTEN = "Flight times learned: forgotten.",
}, {
	FLIGHT_TITLE = "Tempo de voo",
	FLIGHT_TO = "Para %s",
	FLIGHT_TIME = "Voo: %s",
	FLIGHT_TIME_LEARNED = "Voo: %s (o seu último)",
	FLIGHT_ARRIVING = "chegando",
	OPT_FLIGHT_TIMER = "Tempo de voo",
	OPT_FLIGHT_TIMER_TIP = "Num voo, um letreiro mostra o destino e o tempo que falta; a dica do mapa de voo diz quanto um voo leva. Cada voo seu é cronometrado, e esse tempo passa a valer.",
	FLIGHT_FORGET = "Esquecer os tempos de voo aprendidos",
	FLIGHT_FORGOTTEN = "Tempos de voo aprendidos: esquecidos.",
})

local WIDTH, HEIGHT = 280, 46
local TICK = 0.2 -- seconds between redraws of the banner
local MIN_LEARN = 10 -- a shorter flight is not learned (broken off)
local POSITION = "ForeverUIFlightTimer"
local DEFAULT_POINT = {"TOP", 0, -110}

local banner, bar, title, timeText
local pending -- the flight just taken: {to, total, from, toID}
local flight -- the flight in the air: the same, plus at (time() it started)

local function Key(a, b)
	return a .. ":" .. b
end

local function Clock(seconds)
	seconds = math.max(0, math.floor(seconds + 0.5))
	return ("%d:%02d"):format(math.floor(seconds / 60), seconds % 60)
end


--[[ The route ]]--

-- slot of the open flight map -> taxi node ID: the slot's name found among the taxi nodes of the
-- character's map and the maps above it (as Points.lua reads the known flights)
local function NodeIDs()
	local byName = {}
	local mapID = C_Map.GetBestMapForUnit("player")
	local seen = {}
	while mapID and mapID > 0 and not seen[mapID] do
		seen[mapID] = true
		local ok, nodes = pcall(C_TaxiMap.GetAllTaxiNodes, mapID)
		if ok and type(nodes) == "table" then
			for _, node in ipairs(nodes) do
				if type(node) == "table" and node.nodeID and type(node.name) == "string" then
					byName[node.name] = byName[node.name] or node.nodeID
				end
			end
		end
		local info = C_Map.GetMapInfo(mapID)
		mapID = info and info.parentMapID
	end
	local ids = {}
	for slot = 1, NumTaxiNodes() do
		ids[slot] = byName[TaxiNodeName(slot)]
	end
	return ids
end

-- A flight to the map's slot: seconds (nil: a hop unknown), the first and last node IDs, and
-- whether the time is the character's own flight of the whole route. ids: NodeIDs() already
-- read (Map/FlightList.lua asks for every destination at once).
local function Estimate(slot, ids)
	if not (GetNumRoutes and TaxiGetNodeSlot and NumTaxiNodes and C_TaxiMap.GetAllTaxiNodes) then return end
	local hops = GetNumRoutes(slot) or 0
	if hops < 1 then return end
	ids = ids or NodeIDs()
	local first, last = ids[TaxiGetNodeSlot(slot, 1, true)], ids[slot]
	if not (first and last) then return end
	local learned = ns.db.flightLearned
	if learned[Key(first, last)] then return learned[Key(first, last)], first, last, true end
	local total = 0
	for hop = 1, hops do
		local a, b = ids[TaxiGetNodeSlot(slot, hop, true)], ids[TaxiGetNodeSlot(slot, hop, false)]
		local seconds = a and b and (learned[Key(a, b)] or (ns.FlightTimes and ns.FlightTimes[Key(a, b)]))
		if not seconds then return nil, first, last, false end
		total = total + seconds
	end
	return total, first, last, false
end


-- (for Map/FlightList.lua, the destinations beside the flight map)
FlightTimer.NodeIDs = NodeIDs
FlightTimer.Clock = Clock
function FlightTimer:Estimate(slot, ids)
	return Estimate(slot, ids)
end


--[[ The banner ]]--

local function Redraw()
	if not flight then return end
	local flown = time() - flight.at
	if flight.total then
		local left = flight.total - flown
		timeText:SetText(left > 0 and Clock(left) or L.FLIGHT_ARRIVING)
		bar:SetValue(math.min(1, flown / math.max(1, flight.total)))
	else
		timeText:SetText("+" .. Clock(flown))
		bar:SetValue(0)
	end
end

local function Build()
	if banner then return end
	banner = CreateFrame("Frame", POSITION, UIParent)
	banner:SetSize(WIDTH, HEIGHT)
	banner:SetFrameStrata("MEDIUM")
	banner:SetClampedToScreen(true)
	banner:SetMovable(true)
	if not F.ApplyPoint(ns.db.flightPositions, POSITION, banner) then
		banner:SetPoint(DEFAULT_POINT[1], UIParent, DEFAULT_POINT[1], DEFAULT_POINT[2], DEFAULT_POINT[3])
	end
	Skin.Box(banner, "card")
	Skin.Shadow(banner)
	title = UI.Label(banner, nil, "Heading") -- (the HUD panels' header, as the dungeon tracker's)
	title:SetPoint("TOPLEFT", T.space.md, -T.space.sm)
	title:SetJustifyH("LEFT")
	title:SetWordWrap(false)
	timeText = UI.Label(banner, nil, "Number")
	timeText:SetPoint("TOPRIGHT", -T.space.md, -T.space.sm)
	timeText:SetJustifyH("RIGHT")
	title:SetPoint("RIGHT", timeText, "LEFT", -T.space.sm, 0)
	bar = UI.ProgressBar(banner, {width = WIDTH - T.space.md * 2, color = "accent"}) -- (the widget's height)
	bar:SetPoint("BOTTOM", 0, T.space.sm + 2)
	-- (redrawn a few times a second, only while shown)
	local wait = 0
	banner:SetScript("OnUpdate", function(_, elapsed)
		wait = wait - elapsed
		if wait > 0 then return end
		wait = TICK
		Redraw()
	end)
	banner:Hide()
	if F.HUD then
		F.HUD:Register(banner, {key = POSITION, label = L.FLIGHT_TITLE,
			options = {page = "worldmap", paths = {"flightTimer"}},
			save = function(self) F.SavePoint(ns.db.flightPositions, POSITION, self) end,
			reset = function()
				ns.db.flightPositions[POSITION] = nil
				banner:ClearAllPoints()
				banner:SetPoint(DEFAULT_POINT[1], UIParent, DEFAULT_POINT[1], DEFAULT_POINT[2], DEFAULT_POINT[3])
			end,
			shown = function() return ns.db.flightTimer end})
	end
end

local function Start(info)
	flight = info
	ns.char.flight = {to = info.to, total = info.total, from = info.from, toID = info.toID, at = info.at,
		noLearn = info.noLearn}
	if not ns.db.flightTimer then return end
	Build()
	title:SetText(L.FLIGHT_TO:format(info.to or "?"))
	Redraw()
	banner:Show()
end

local function Land()
	if not flight then return end
	local flown = time() - flight.at
	if flown >= MIN_LEARN and not flight.noLearn and flight.from and flight.toID then
		ns.db.flightLearned[Key(flight.from, flight.toID)] = flown
	end
	flight = nil
	ns.char.flight = nil
	if banner then banner:Hide() end
end


--[[ Events ]]--

local function OnControlLost()
	-- (the taxi takes a moment to carry the character)
	C_Timer.After(0.5, function()
		if pending and not flight and UnitOnTaxi("player") then
			pending.at = time()
			Start(pending)
			pending = nil
		end
	end)
end

local function OnControlGained()
	C_Timer.After(0.5, function()
		if flight and not UnitOnTaxi("player") then Land() end
	end)
end

local function OnTaxiEnter(button)
	if not ns.db.flightTimer or not button or not button.GetID then return end
	local slot = button:GetID()
	if TaxiNodeGetType(slot) ~= "REACHABLE" then return end
	local seconds, _, _, own = Estimate(slot)
	if not seconds then return end
	GameTooltip:AddLine((own and L.FLIGHT_TIME_LEARNED or L.FLIGHT_TIME):format(Clock(seconds)), T.RGBA("accent"))
	GameTooltip:Show()
end

local function OnTakeTaxi(slot)
	local total, from, toID = Estimate(slot)
	pending = {to = TaxiNodeName(slot), total = total, from = from, toID = toID}
end

-- Landing early (the leave button): the route was not flown to its end, its time not learned.
local function OnEarlyLanding()
	if not flight then return end
	flight.noLearn = true
	if type(ns.char.flight) == "table" then ns.char.flight.noLearn = true end
end

function FlightTimer:Apply()
	if not ns.db.flightTimer then
		if banner then banner:Hide() end
	elseif flight then
		Start(flight)
	end
end

function FlightTimer:Forget()
	wipe(ns.db.flightLearned)
	F:Print(L.FLIGHT_FORGOTTEN)
end

ns:On("Loaded", function()
	if TakeTaxiNode then hooksecurefunc("TakeTaxiNode", OnTakeTaxi) end
	if TaxiRequestEarlyLanding then hooksecurefunc("TaxiRequestEarlyLanding", OnEarlyLanding) end
	if type(TaxiNodeOnButtonEnter) == "function" then hooksecurefunc("TaxiNodeOnButtonEnter", OnTaxiEnter) end
	ns:RegisterEvent("PLAYER_CONTROL_LOST", OnControlLost)
	ns:RegisterEvent("PLAYER_CONTROL_GAINED", OnControlGained)
	-- a /reload in the air: the flight picked up again. After a login in the air its clock holds
	-- the time away: shown but not learned, and counted up from now once its time is up.
	F:RegisterEventOnce("PLAYER_ENTERING_WORLD", function(_, isInitialLogin)
		C_Timer.After(1, function()
			local saved = ns.char.flight
			if type(saved) == "table" and type(saved.at) == "number" and UnitOnTaxi("player") then
				if F.Readable(isInitialLogin, false) == true then
					saved.noLearn = true
					if not saved.total or time() - saved.at >= saved.total then saved.total, saved.at = nil, time() end
				end
				Start(saved)
			else
				ns.char.flight = nil
			end
		end)
	end)
end)
