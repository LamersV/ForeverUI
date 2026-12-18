--[[
	ForeverMap: rares seen nearby, on the world map and the minimap.

	The game only tells the client about units around the player, so there is no
	way to know whether a rare far away is alive. This shows the rares this
	character has seen: alive (and how long ago) or dead (and since when).

	Sources:
	  * vignettes (the game's rare markers), when the server sends them: exact
	    position, and they show up before the rare is in sight
	  * nameplates, the target and the mouseover: the position is the player's
	    when the rare was seen (a few dozen yards from it)
	Deaths come from the health of a rare whose unit is in sight and from dead
	vignettes (this client gives addons no combat log, so UNIT_DIED never comes).

	Sightings are saved for the account (ForeverUIDB.map.rareSeen), so they survive
	/reload and are shared by alts. Everything stops while the option is off.
--]]

local _, F = ...
local ns = F.Map
local L = ns.L

F.AddStrings({
	-- rares
	RARE = "Rare",
	RARE_ELITE = "Rare elite",
	RARE_UNKNOWN = "Rare",
	RARE_ALIVE = "Alive · seen %s",
	RARE_DEAD = "Dead · %s",
	RARE_CORPSE = "Corpse seen · %s",
	RARE_MAYBE_GONE = "It may have been killed or wandered off since.",
	RARE_APPROX = "Approximate position (where you were when you saw it).",
	RARE_NOW = "just now",
	RARE_ALERT = "Rare: %s",
	RARE_ALERT_CHAT = "rare |cffffd200%s|r alive at %s",
	RARE_OFF = "rares are turned off in the options.",
	RARE_NO_VIGNETTES = "this client has no vignette API: rares come only from nameplates, target and mouseover.",
	RARE_VIGNETTES = "vignettes the game gives now: %d",
	RARE_SEEN = "rares on the map: %d  ·  |cffffd200/foui map rares clear|r forgets them",
	RARE_CLEARED = "rares forgotten.",
}, {
	RARE = "Raro",
	RARE_ELITE = "Raro elite",
	RARE_UNKNOWN = "Raro",
	RARE_ALIVE = "Vivo · visto %s",
	RARE_DEAD = "Morto · %s",
	RARE_CORPSE = "Corpo visto · %s",
	RARE_MAYBE_GONE = "Pode ter sido morto ou ter andado desde então.",
	RARE_APPROX = "Posição aproximada (onde você estava quando o viu).",
	RARE_NOW = "agora",
	RARE_ALERT = "Raro: %s",
	RARE_ALERT_CHAT = "raro |cffffd200%s|r vivo em %s",
	RARE_OFF = "os raros estão desligados nas opções.",
	RARE_NO_VIGNETTES = "este cliente não tem a API de vinhetas: raros vêm só das placas de nome, alvo e mouse.",
	RARE_VIGNETTES = "vinhetas que o jogo informa agora: %d",
	RARE_SEEN = "raros no mapa: %d  ·  |cffffd200/foui map raros limpar|r esquece todos",
	RARE_CLEARED = "raros esquecidos.",
})

local Pins = ns.Pins
local issecret = ns.issecret

local Rares = {}
ns.Rares = Rares

local CONTINENT = ns.MAP_CONTINENT

local ALIVE_SHOW = 30 * 60 -- an alive rare stays on the map this long after it was last seen
local ALIVE_FRESH = 5 * 60 -- after this the tooltip says it may be gone
local DEAD_SHOW = 60 * 60 -- a dead one stays this long after its death
local ALERT_AGAIN = 10 * 60 -- no new alert for the same rare before this
local MOVED = 0.01 -- position change (map units) worth redrawing the pins
local TICK = 30 -- seconds between vignette scans and expiry checks

local RARE = {rare = true, rareelite = true}

local seen -- npcID -> {n name, c classification, lv level, m zone map, x, y, v exact,
--            t last seen alive, d death time, corpse (only the corpse was seen), a last alert}
local watched = {} -- unit token -> npcID of a rare in sight, for its health
local activeCount = 0
local frame = CreateFrame("Frame")

-- UNIT_HEALTH comes for every unit (in a fight with nameplates, all the time): listened to only
-- while a rare is in sight (watched), with the option on.
local healthOn = false
local function WatchHealth()
	local want = ns.db.rares and next(watched) ~= nil or false
	if want == healthOn then return end
	healthOn = want
	if want then
		pcall(frame.RegisterEvent, frame, "UNIT_HEALTH")
	else
		pcall(frame.UnregisterEvent, frame, "UNIT_HEALTH")
	end
end

local function Value(value)
	if issecret(value) then return nil end
	return value
end

local function NpcID(guid)
	guid = Value(guid)
	if type(guid) ~= "string" then return end
	local kind, _, _, _, _, id = strsplit("-", guid)
	if kind == "Creature" or kind == "Vehicle" then
		return tonumber(id)
	end
end

-- The zone the player is in (a cave or a town map goes up to its zone).
local function ZoneMap()
	local info = ns.Minimap.ZoneMap() -- (Minimap.lua)
	return info and info.mapID
end

local function Active(rare, now)
	if rare.d then
		return now - rare.d < DEAD_SHOW
	end
	return now - (rare.t or 0) < ALIVE_SHOW
end

-- How many rares are on the map, and whether one of them is alive.
local function CountActive()
	local now, count, alive = time(), 0, false
	for _, rare in pairs(seen) do
		if Active(rare, now) then
			count = count + 1
			if not rare.d then alive = true end
		end
	end
	return count, alive
end

local Provider -- the pins' provider (below)

local function Changed()
	activeCount = CountActive()
	Pins:MarkDirty(Provider) -- (its own pins only: the others kept by map stay)
end

-- "now", "5 min", "1h 20min"
local function Ago(seconds)
	local minutes = math.floor(seconds / 60)
	if minutes < 1 then return L.RARE_NOW end
	if minutes < 60 then return L.RARE_MINUTES:format(minutes) end
	return L.RARE_HOURS:format(math.floor(minutes / 60), minutes % 60)
end


--[[ Alert ]]--

local function Alert(rare)
	if not ns.db.raresAlert then return end
	local where = ("%s %.1f, %.1f"):format(ns.MapName(rare.m) or "", rare.x * 100, rare.y * 100)
	local name = rare.n or L.RARE_UNKNOWN
	if RaidNotice_AddMessage and RaidWarningFrame and ChatTypeInfo and ChatTypeInfo.RAID_WARNING then
		RaidNotice_AddMessage(RaidWarningFrame, L.RARE_ALERT:format(name), ChatTypeInfo.RAID_WARNING)
	end
	ns:Print(L.RARE_ALERT_CHAT:format(name, where))
	if ns.db.raresSound then
		PlaySound(SOUNDKIT and SOUNDKIT.RAID_WARNING or 8959, "Master")
	end
end


--[[ Sightings ]]--

-- exact: the position is the rare's (vignette), not the player's.
local function Sight(id, mapID, x, y, exact, dead, name, class, level)
	local now = time()
	local rare = seen[id]
	local new = not rare
	if new then
		rare = {}
		seen[id] = rare
	end
	local wasActive = not new and Active(rare, now)
	local wasDead = rare.d ~= nil
	rare.n = name or rare.n
	rare.c = class or rare.c
	rare.lv = level or rare.lv

	-- a new life (it was dead) may spawn elsewhere; an exact position is kept over a guess
	local moved = false
	if exact or (wasDead and not dead) or not rare.v or rare.m ~= mapID or not wasActive then
		moved = rare.m ~= mapID or not rare.x or math.abs(rare.x - x) > MOVED or math.abs(rare.y - y) > MOVED
		rare.m, rare.x, rare.y, rare.v = mapID, x, y, exact or nil
	end

	if dead then
		if not wasDead or not wasActive then
			rare.d = now
			rare.corpse = not wasActive or nil -- never seen alive: it died at some point before
		end
	else
		rare.d, rare.corpse = nil, nil
		rare.t = now
		if not rare.a or now - rare.a > ALERT_AGAIN or wasDead then
			rare.a = now
			Alert(rare)
		end
	end

	if new or moved or not wasActive or wasDead ~= (rare.d ~= nil) then
		Changed()
	end
end

local function MarkDead(id)
	local rare = seen[id]
	if not rare or rare.d or not Active(rare, time()) then return end
	rare.d, rare.corpse = time(), nil
	Changed()
end

local function CheckUnit(unit)
	if not Value(UnitExists(unit)) or Value(UnitIsPlayer(unit)) ~= false then return end
	local class = Value(UnitClassification(unit))
	if not RARE[class] then return end
	local id = NpcID(UnitGUID(unit))
	if not id then return end
	local dead = Value(UnitIsDead(unit))
	if dead == nil then return end
	if not dead and not Value(UnitCanAttack("player", unit)) then return end
	local mapID = ZoneMap()
	local x, y = ns.PlayerPosition(mapID)
	if not x then return end -- instances
	watched[unit] = id
	WatchHealth()
	local level = Value(UnitLevel(unit))
	Sight(id, mapID, x, y, false, dead, Value(UnitName(unit)), class, type(level) == "number" and level or nil)
end

-- Rare vignettes use the "kill" markers (VignetteKill, VignetteKillElite); treasures and events do not.
local function IsRareVignette(info)
	local name = Value(info.atlasName)
	local atlas = type(name) == "string" and name:lower() or ""
	return atlas:find("kill", 1, true) or atlas:find("rare", 1, true)
end

local function ScanVignettes()
	if not (C_VignetteInfo and C_VignetteInfo.GetVignettes) then return end
	if IsInInstance() then return end -- (no rares to map there, and their data may be secret)
	local mapID = ZoneMap()
	local list = mapID and C_VignetteInfo.GetVignettes()
	if type(list) ~= "table" then return end
	for _, guid in ipairs(list) do
		local info = C_VignetteInfo.GetVignetteInfo(guid)
		local id = info and IsRareVignette(info) and NpcID(info.objectGUID)
		local position = id and C_VignetteInfo.GetVignettePosition and C_VignetteInfo.GetVignettePosition(guid, mapID)
		if position then
			local x, y = position:GetXY()
			x, y = Value(x), Value(y)
			if x and y and x >= 0 and x <= 1 and y >= 0 and y <= 1 then
				Sight(id, mapID, x, y, true, Value(info.isDead) and true or false, Value(info.name))
			end
		end
	end
end

local function SafeScan()
	local ok, err = pcall(ScanVignettes)
	if not ok then geterrorhandler()(err) end
end


--[[ Events ]]--

local handlers = {}

handlers.NAME_PLATE_UNIT_ADDED = function(unit) CheckUnit(unit) end

-- Leaving the nameplate range: it was alive until now.
handlers.NAME_PLATE_UNIT_REMOVED = function(unit)
	local id = watched[unit]
	watched[unit] = nil
	WatchHealth()
	local rare = id and seen[id]
	if rare and not rare.d then rare.t = time() end
end

handlers.PLAYER_TARGET_CHANGED = function()
	watched.target = nil
	CheckUnit("target")
	WatchHealth()
end

-- (another unit under the mouse: the one before is not the mouseover any more, as the target above)
handlers.UPDATE_MOUSEOVER_UNIT = function()
	watched.mouseover = nil
	CheckUnit("mouseover")
	WatchHealth()
end

handlers.UNIT_HEALTH = function(unit)
	local id = watched[unit]
	if id and Value(UnitIsDead(unit)) and NpcID(UnitGUID(unit)) == id then
		MarkDead(id)
	end
end

local function VignettesLater()
	ns:Defer("rareVignettes", SafeScan, 0.5)
end
handlers.VIGNETTES_UPDATED = VignettesLater
handlers.VIGNETTE_MINIMAP_UPDATED = VignettesLater
handlers.ZONE_CHANGED_NEW_AREA = VignettesLater

-- (each event in its own pcall, as Core's: one error does not stop the next events)
frame:SetScript("OnEvent", function(_, event, ...)
	local ok, err = pcall(handlers[event], ...)
	if not ok then geterrorhandler()(err) end
end)

-- Rescans the vignettes and takes expired sightings off the map.
local function Tick()
	if not ns.db.rares then return end
	SafeScan()
	if CountActive() ~= activeCount then
		Changed()
	end
	ns:Defer("rareTick", Tick, TICK)
end

function Rares:Apply()
	local on = ns.db.rares
	for event in pairs(handlers) do
		-- (UNIT_HEALTH only while a rare is in sight: WatchHealth)
		if event ~= "UNIT_HEALTH" then
			if on then
				pcall(frame.RegisterEvent, frame, event)
			else
				pcall(frame.UnregisterEvent, frame, event)
			end
		end
	end
	wipe(watched)
	WatchHealth()
	if on then Tick() end
	Changed()
end

function Rares:Clear()
	wipe(seen)
	wipe(watched)
	WatchHealth()
	Changed()
end


--[[ Pins ]]--

Provider = {}
-- our painted skulls (Media\Pins): silver, gold for elites, gray stone once dead
local ICON = ns.PIN_MEDIA .. "rare"
local ICON_ELITE = ns.PIN_MEDIA .. "rare_elite"
local ICON_DEAD = ns.PIN_MEDIA .. "rare_dead"

function Provider:IsEnabled()
	return ns.db.rares
end

function Provider:Collect(mapID, info, add)
	local now = time()
	local continent = info.mapType == CONTINENT
	for id, rare in pairs(seen) do
		if rare.m and Active(rare, now) then
			local x, y
			if rare.m == mapID then
				x, y = rare.x, rare.y
			elseif continent then
				x, y = ns.OnAncestor(rare.m, mapID, rare.x, rare.y)
			end
			if x then
				add({rare = rare, id = id, x = x, y = y, wmap = rare.m, wx = rare.x, wy = rare.y,
					icon = rare.d and ICON_DEAD or rare.c == "rareelite" and ICON_ELITE or ICON, level = 3})
			end
		end
	end
end

-- The rare's name, for the waypoint set by a click (Pins.lua: the marker in the world shows it).
function Provider:Name(entry)
	return entry.rare.n
end

function Provider:Tooltip(_, list)
	local now = time()
	for i, entry in ipairs(list) do
		local rare = entry.rare
		if i > 1 then GameTooltip:AddLine(" ") end
		local level = rare.lv and (rare.lv > 0 and ns.LevelText(rare.lv) or "(??)") or ""
		ns.TipLine((rare.n or L.RARE_UNKNOWN) .. " " .. level, "title")
		ns.TipLine(rare.c == "rareelite" and L.RARE_ELITE or L.RARE, "text")
		if rare.d then
			ns.TipLine((rare.corpse and L.RARE_CORPSE or L.RARE_DEAD):format(Ago(now - rare.d)), "danger")
		else
			ns.TipLine(L.RARE_ALIVE:format(Ago(now - rare.t)), "success")
			if now - rare.t > ALIVE_FRESH then
				ns.TipLine(L.RARE_MAYBE_GONE, "textMuted", true)
			end
		end
		if not rare.v then
			ns.TipLine(L.RARE_APPROX, "textMuted", true)
		end
	end
end

Pins:Register(Provider)


--[[ /foui map raros: what the game gives, to check the vignettes in this client ]]--

function Rares:Report(args)
	if args and args:lower():match("^limpar") or args and args:lower():match("^clear") then
		self:Clear()
		ns:Print(L.RARE_CLEARED)
		return
	end
	if not ns.db.rares then
		ns:Print(L.RARE_OFF)
	end
	-- vignettes
	if not (C_VignetteInfo and C_VignetteInfo.GetVignettes) then
		ns:Print(L.RARE_NO_VIGNETTES)
	else
		local list = C_VignetteInfo.GetVignettes() or {}
		ns:Print(L.RARE_VIGNETTES:format(#list))
		for _, guid in ipairs(list) do
			local info = C_VignetteInfo.GetVignetteInfo(guid)
			if info then
				print(("  %s |cff999999atlas=%s type=%s dead=%s map=%s obj=%s|r"):format(tostring(Value(info.name)),
					tostring(info.atlasName), tostring(info.type), tostring(info.isDead), tostring(info.onWorldMap),
					tostring(Value(info.objectGUID))))
			end
		end
	end
	-- sightings
	local now, count = time(), 0
	for id, rare in pairs(seen) do
		if Active(rare, now) then
			count = count + 1
			local state = rare.d and L.RARE_DEAD:format(Ago(now - rare.d)) or L.RARE_ALIVE:format(Ago(now - rare.t))
			print(("  %s |cff999999(%d)|r  %s  %s %.1f, %.1f%s"):format(rare.n or L.RARE_UNKNOWN, id, state,
				ns.MapName(rare.m) or "?", rare.x * 100, rare.y * 100, rare.v and "" or " ~"))
		end
	end
	ns:Print(L.RARE_SEEN:format(count))
end


--[[ Start ]]--

ns:On("Loaded", function()
	seen = ns.db.rareSeen
	-- old sightings are of no use
	local now = time()
	for id, rare in pairs(seen) do
		if type(rare) ~= "table" or not Active(rare, now) then
			seen[id] = nil
		end
	end
end)

ns:On("Login", function()
	Rares:Apply()
end)
