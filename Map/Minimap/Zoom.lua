--[[
	ForeverMap: the minimap's wheel zoom, tracking menu and pings (see Core.lua).
--]]

local _, F = ...
local ns = F.Map
local L = ns.L

F.AddStrings({
	-- settings
	MINI_TRACKING_NONE = "Nothing to track",
	MINI_TRACKING_FAIL = "the game did not allow changing this tracking here.",
}, {
	MINI_TRACKING_NONE = "Nada para rastrear",
	MINI_TRACKING_FAIL = "o jogo não deixou mudar este rastreamento aqui.",
})

local MiniMap = ns.Minimap
local S = ns.MinimapState

local min, max = math.min, math.max
local issecret = ns.issecret


--[[ Zoom ]]--

local function ResetZoom()
	MiniMap:SetExtraOut(0)
	if Minimap:GetZoom() ~= 0 then
		Minimap:SetZoom(0)
	end
end

-- The game's zoom buttons enable each other only when clicked: after a zoom set by code
-- (our wheel, the reset) they are put right, or one stays disabled (the wheel through the
-- game's buttons then stops on that side).
local function SyncZoomButtons(zoom)
	local blizzard = S.blizzard
	local zoomIn, zoomOut = blizzard and blizzard.zoomIn, blizzard and blizzard.zoomOut
	local levels = Minimap:GetZoomLevels() or 6
	if zoomIn and zoomIn.SetEnabled then zoomIn:SetEnabled(zoom < levels - 1) end
	if zoomOut and zoomOut.SetEnabled then zoomOut:SetEnabled(zoom > 0) end
end

local function Wheel(_, delta)
	if not ns.db.miniWheel then return end
	-- past the game's widest zoom, and back (OUTDOOR, EXTRA_OUT in Pins.lua)
	if delta < 0 and Minimap:GetZoom() == 0 and MiniMap:CanZoomOutMore() then
		return MiniMap:SetExtraOut(MiniMap.extraOut + 1)
	elseif delta > 0 and MiniMap:IsZoomedOutMore() then
		return MiniMap:SetExtraOut(MiniMap.extraOut - 1)
	end
	local zoom = Minimap:GetZoom() + (delta > 0 and 1 or -1)
	zoom = max(0, min(Minimap:GetZoomLevels() - 1, zoom))
	Minimap:SetZoom(zoom)
end

-- A click on the minimap pings where it was clicked. Past the game's widest zoom the game
-- would read the spot at its own zoom (nearer to you than where you clicked): the click is
-- sent scaled to ours.
local function PingScaled()
	if not Minimap.PingLocation then return end
	local x, y = GetCursorPosition()
	local scale = Minimap:GetEffectiveScale()
	local cx, cy = Minimap:GetCenter()
	if not (cx and scale and scale > 0) then return end
	local k = MiniMap.Diameter(0, false) / MiniMap.GameDiameter(0, false)
	Minimap:PingLocation((x / scale - cx) * k, (y / scale - cy) * k)
end

-- Our own frame over the minimap (no script of the game's Minimap is set: its wheel and click
-- stay the game's). It takes nothing at the game's own zooms: a frame of ours that took the
-- mouse or the wheel there would hold the mouse focus, and the game's minimap shows its
-- tooltips (blips, quest areas) only while it holds it. The game's wheel zooms its own levels
-- (a hook after it goes on past the widest one); past the widest, where our minimap covers the
-- game's (whose blips mean nothing at that scale), our frame takes the wheel (back in, and
-- further out) and the clicks: a ping where clicked, scaled to our zoom; the right button
-- opens the tracking menu as the minimap's does.
local catcher

local function SyncCatcher()
	if not catcher then return end
	local out = MiniMap:IsZoomedOutMore() and true or false
	if catcher.out ~= out then
		catcher.out = out
		catcher:EnableMouse(out)
		catcher:EnableMouseWheel(out and ns.db.miniWheel and true or false)
	end
end

-- the game's last zoom change: when, and from which level (the wheel's hook runs after the
-- game's own zoom: it needs the level the wheel found)
local knownZoom, zoomBefore, zoomChangedAt = 0, 0, nil

-- After the game's wheel on its minimap (it zooms its own levels through its zoom buttons): a
-- turn out at the widest level it already was at goes on past it, as far as our zoom allows.
local function AfterGameWheel(_, delta)
	if not ns.db.miniWheel or type(delta) ~= "number" or delta >= 0 then return end
	local before = zoomChangedAt == GetTime() and zoomBefore or Minimap:GetZoom()
	if before == 0 and Minimap:GetZoom() == 0 and MiniMap:CanZoomOutMore() then
		MiniMap:SetExtraOut(MiniMap.extraOut + 1)
	end
end

local function CatcherUp(_, button)
	if button == "RightButton" and ns.db.miniTracking and S.ShowTrackingMenu then
		S.ShowTrackingMenu()
		return
	end
	PingScaled()
end

function S.SetupZoom()
	catcher = CreateFrame("Frame", nil, Minimap)
	catcher:SetAllPoints(Minimap)
	catcher:SetFrameLevel(Minimap:GetFrameLevel() + 1) -- (under our pins and the minimap's buttons)
	catcher:EnableMouse(false)
	catcher:EnableMouseWheel(false)
	catcher.out = false
	catcher:SetScript("OnMouseWheel", Wheel)
	catcher:SetScript("OnMouseUp", CatcherUp)
	S.catcher = catcher -- (OwnMinimap.lua: its quest areas' tooltip while this holds the mouse)
	Minimap:HookScript("OnMouseWheel", AfterGameWheel)
	hooksecurefunc(MiniMap, "SetExtraOut", SyncCatcher)
	-- any zoom (wheel, buttons, keys) goes back after the chosen time
	hooksecurefunc(Minimap, "SetZoom", function(_, zoom)
		if type(zoom) == "number" and zoom ~= knownZoom then
			zoomBefore, knownZoom, zoomChangedAt = knownZoom, zoom, GetTime()
		end
		if zoom ~= 0 then MiniMap.extraOut = 0 end -- (zoomed in by the game's keys or buttons)
		SyncCatcher()
		SyncZoomButtons(zoom)
		local seconds = ns.db.miniZoomReset
		if zoom ~= 0 and seconds > 0 then
			ns:Defer("miniZoom", ResetZoom, seconds)
		end
		MiniMap:UpdatePins(true)
	end)
end


--[[ Tracking menu (right-click) ]]--

local function TrackingInfo(index)
	local a, b, c = C_Minimap.GetTrackingInfo(index)
	if type(a) == "table" then
		return a.name, a.texture, a.active
	end
	return a, b, c
end

-- Tracking the retail engine lists but the Forever realms (classic content) don't have:
-- no barbers, item upgrades, archaeology or account-wide quests there (transmogrification is).
local MISSING_FILTERS = {"Barber", "ItemUpgrade", "Digsites", "AccountCompletedQuests"}
local MISSING_NAMES = {
	["barber"] = true, ["barbeiro"] = true,
	["item upgrade"] = true, ["aprimoramento de item"] = true,
	["track digsites"] = true, ["rastrear sítios de escavação"] = true,
	["account completed quests"] = true, ["missões concluídas da conta"] = true,
}

-- The game's filter of a tracking type, when this client tells it.
local function FilterID(index)
	if not C_Minimap.GetTrackingFilter then return end
	local ok, filter = pcall(C_Minimap.GetTrackingFilter, index)
	return ok and type(filter) == "table" and filter.filterID or nil
end

local missingFilterIDs
local function IsMissingTracking(index, name)
	if not missingFilterIDs then
		missingFilterIDs = {}
		local enum = Enum.MinimapTrackingFilter
		for _, key in ipairs(MISSING_FILTERS) do
			if enum and enum[key] then
				missingFilterIDs[enum[key]] = true
			end
		end
	end
	local id = FilterID(index)
	if id and missingFilterIDs[id] then return true end
	return type(name) == "string" and MISSING_NAMES[name:lower()] == true
end

-- Our painted icons (Media\Tracking, from tools\import_icon_sheets.py) in place of the
-- game's: found by the filter's name in the game's list when the client tells it, else
-- by the shown name (English or Portuguese). The first match wins, so the narrower
-- words come first (quest points before points, focus before target, poison before poi).
local TRACKING_MEDIA = ns.MEDIA .. "Tracking\\"
local TRACKING_ICONS = {
	{"lowquest", "trivial", "low", "nível baixo", "nivel baixo"},
	{"questpoi", "questpoi", "quest poi", "interesse de miss"},
	{"reagents", "reagent", "poison", "veneno"},
	{"poi", "poi", "points of interest", "pontos de interesse"},
	{"focus", "focus", "foco"},
	{"target", "target", "alvo"},
	{"auctioneer", "auction", "leiloe"},
	{"banker", "bank", "banq"},
	{"battlemaster", "battle", "batalha"},
	{"flightmaster", "taxi", "flight", "voo"},
	{"food", "food", "comida"},
	{"innkeeper", "innkeeper", "estalaj"},
	{"mailbox", "mail", "correio"},
	{"classtrainer", "trainerclass", "class", "classe"},
	{"professiontrainer", "profession", "profiss"},
	{"repair", "repair", "conserto", "reparo"},
	{"stablemaster", "stable", "estábulo", "estabulo"},
	{"transmog", "transmog"},
}

local function MatchTrackingIcon(text)
	if type(text) ~= "string" or text == "" then return end
	text = text:lower()
	for _, entry in ipairs(TRACKING_ICONS) do
		for i = 2, #entry do
			if text:find(entry[i], 1, true) then
				return TRACKING_MEDIA .. entry[1]
			end
		end
	end
end

local filterNames -- filter ID -> its key in the game's list
local function TrackingIcon(index, name, texture)
	if not filterNames then
		filterNames = {}
		for key, value in pairs(Enum.MinimapTrackingFilter or {}) do
			filterNames[value] = key
		end
	end
	local id = FilterID(index)
	return MatchTrackingIcon(id and filterNames[id]) or MatchTrackingIcon(name) or texture
end

-- The key of our icon (Media\Tracking) for a tracking type, or nil.
local function TrackingKey(index, name, texture)
	local icon = TrackingIcon(index, name, texture)
	local key = type(icon) == "string" and icon:match("Tracking\\(%w+)$")
	return key and key:lower() or nil -- (the game's own art has the same names)
end

-- Flight masters: ForeverMap draws every one on the minimap (Points.lua). The game's
-- tracking drew its old icon under ours, so it is turned off while ours are shown, and
-- left out of the menu.
local FLIGHT_ICON = TRACKING_MEDIA .. "flightmaster"

local function OwnFlights()
	return ns.db.miniOwnFlights and ns.db.flights and ns.db.miniPins
end

-- Town services (Services.lua): drawn by ForeverMap on the minimap, indoors too, where the
-- game drew its own art. The game's tracking of these kinds is off while ours are drawn;
-- what the player wants on or off is kept per character in ns.char.miniServices (kind ->
-- true/false), read and written by our tracking menu and read by Services.lua.
local serviceKinds
local function IsServiceKind(key)
	if not key then return false end
	if not serviceKinds then
		local kinds = ns.ServicePins and ns.ServicePins.KINDS
		if not kinds then return false end
		serviceKinds = {}
		for _, kind in ipairs(kinds) do serviceKinds[kind] = true end
	end
	return serviceKinds[key] == true
end

local function OwnServices()
	return ns.db.miniOwnServices
end

-- The player's wanted on/off of the town services while ours are drawn, or nil.
local function WantedServices()
	return OwnServices() and ns.char.miniServices or nil
end

-- The game's tracking of what we draw ourselves off (remembered), and back when the option
-- is off. servicesOnly: the town services alone (the game's tracking changed).
-- (per character: tracking is each character's own)
function MiniMap:ApplyOwnTracking(servicesOnly)
	if not C_Minimap.GetNumTrackingTypes then return end
	local char = ns.char
	local flights = not servicesOnly and OwnFlights()
	local doFlights = not servicesOnly and (flights or char.miniFlightsTurnedOff)
	local services = OwnServices()
	if not doFlights and not services and not char.miniServices then return end
	local restored = false
	local byKind = {} -- service kind -> {indexes..., active = {index -> on}, on = any on}
	for i = 1, C_Minimap.GetNumTrackingTypes() or 0 do
		local name, texture, active = TrackingInfo(i)
		local key = name and not issecret(name) and TrackingKey(i, name, texture)
		if key == "flightmaster" and doFlights then
			if flights and active == true then
				pcall(C_Minimap.SetTracking, i, false)
				char.miniFlightsTurnedOff = true
			elseif not flights then
				if active == false then pcall(C_Minimap.SetTracking, i, true) end
				restored = true
			end
		elseif IsServiceKind(key) then
			local kind = byKind[key]
			if not kind then
				kind = {active = {}, on = false}
				byKind[key] = kind
			end
			kind[#kind + 1] = i
			kind.active[i] = active == true
			kind.on = kind.on or active == true
		end
	end
	-- (kept until the entry was found: the tracking list may not be ready yet)
	if doFlights and not flights and restored then char.miniFlightsTurnedOff = nil end

	if services then
		local wanted = char.miniServices or {}
		char.miniServices = wanted
		for key, kind in pairs(byKind) do
			-- the first time as the game had it; on again by other means (the game's own menu): wanted
			if wanted[key] == nil or kind.on then
				wanted[key] = kind.on
			end
			for _, i in ipairs(kind) do
				if kind.active[i] then pcall(C_Minimap.SetTracking, i, false) end
			end
		end
		MiniMap:RefreshPins()
	elseif char.miniServices and next(byKind) then
		-- the game's tracking back as the player wanted it
		for key, kind in pairs(byKind) do
			local want = char.miniServices[key]
			if want ~= nil then
				for _, i in ipairs(kind) do
					if kind.active[i] ~= want then pcall(C_Minimap.SetTracking, i, want) end
				end
			end
		end
		char.miniServices = nil
	end
end

-- Leaving the game (a reload too): the game's tracking back as the player wants it, so it is
-- right with ForeverUI turned off or removed. The wishes are kept: ApplyOwnTracking takes what we
-- draw off again at the next login.
function MiniMap:RestoreGameTracking()
	if not C_Minimap.GetNumTrackingTypes then return end
	local char = ns.char
	local wanted = char.miniServices
	if not (char.miniFlightsTurnedOff or wanted) then return end
	for i = 1, C_Minimap.GetNumTrackingTypes() or 0 do
		local name, texture, active = TrackingInfo(i)
		local key = name and not issecret(name) and TrackingKey(i, name, texture)
		if key == "flightmaster" and char.miniFlightsTurnedOff then
			if active == false then pcall(C_Minimap.SetTracking, i, true) end
		elseif wanted and IsServiceKind(key) and wanted[key] ~= nil and active ~= wanted[key] then
			pcall(C_Minimap.SetTracking, i, wanted[key])
		end
	end
end

-- Keys of our tracking icons (Media\Tracking) whose tracking is on now, as a set.
function MiniMap.ActiveTrackingKeys()
	local keys = {}
	if not C_Minimap.GetNumTrackingTypes then return keys end
	for i = 1, C_Minimap.GetNumTrackingTypes() or 0 do
		local name, texture, active = TrackingInfo(i)
		if active == true and name and not issecret(name) then
			local key = TrackingKey(i, name, texture)
			if key then keys[key] = true end
		end
	end
	return keys
end

-- The town services to show on the minimap, as a set of kinds: what the player wants while
-- ours stand in for the game's (its tracking is off then), else what the game tracks.
function MiniMap.TrackedServiceKeys()
	local keys = MiniMap.ActiveTrackingKeys()
	local wanted = WantedServices()
	if wanted then
		for key, on in pairs(wanted) do
			keys[key] = on or nil
		end
	end
	return keys
end

-- What can be tracked here, one entry per name (the game lists some twice, as the
-- character's and the account's banker): {name, texture, indexes}.
local function TrackingList()
	local list, byName = {}, {}
	local ownFlights = OwnFlights()
	for i = 1, C_Minimap.GetNumTrackingTypes() or 0 do
		local name, texture = TrackingInfo(i)
		if name and not issecret(name) and not IsMissingTracking(i, name)
			and not (ownFlights and TrackingIcon(i, name, texture) == FLIGHT_ICON) then
			local entry = byName[name]
			if entry then
				entry.indexes[#entry.indexes + 1] = i
			else
				entry = {name = name, texture = TrackingIcon(i, name, texture), indexes = {i},
					key = TrackingKey(i, name, texture)}
				byName[name] = entry
				list[#list + 1] = entry
			end
		end
	end
	return list
end

-- The town services' wanted state while ours stand in for the game's, or nil.
local function EntryWanted(entry)
	return IsServiceKind(entry.key) and WantedServices() or nil
end

local function IsTracking(entry)
	local wanted = EntryWanted(entry)
	if wanted and wanted[entry.key] ~= nil then
		return wanted[entry.key]
	end
	for _, i in ipairs(entry.indexes) do
		if select(3, TrackingInfo(i)) then return true end
	end
	return false
end

local function SetTracking(entry, on)
	local wanted = EntryWanted(entry)
	if wanted then
		-- ours on or off; the game's stays off
		wanted[entry.key] = on
		for _, i in ipairs(entry.indexes) do
			if select(3, TrackingInfo(i)) == true then pcall(C_Minimap.SetTracking, i, false) end
		end
		MiniMap:RefreshPins()
		return
	end
	for _, i in ipairs(entry.indexes) do
		if not pcall(C_Minimap.SetTracking, i, on) then
			ns:Print(L.MINI_TRACKING_FAIL)
			break
		end
	end
end

-- Whether the tracking menu is open: told by the menu itself when the client can,
-- else the menu frame that opening returned.
local trackingMenu, trackingOpen, trackingTold = nil, false, false

function S.IsTrackingMenuOpen()
	if trackingMenu and trackingMenu.IsShown then
		if not trackingMenu:IsShown() then return false end
		return not trackingTold or trackingOpen
	end
	return trackingTold and trackingOpen
end

function S.CloseTrackingMenu()
	S.CloseAllMenus()
	if S.IsTrackingMenuOpen() and trackingMenu and trackingMenu.Hide then
		trackingMenu:Hide()
	end
	trackingOpen = false
end

local function ShowTrackingMenu()
	if not (C_Minimap and C_Minimap.GetNumTrackingTypes and MenuUtil and MenuUtil.CreateContextMenu) then return end
	trackingMenu = MenuUtil.CreateContextMenu(Minimap, function(_, root)
		if root.AddMenuAcquiredCallback and root.AddMenuReleasedCallback then
			trackingTold, trackingOpen = true, true
			root:AddMenuAcquiredCallback(function() trackingOpen = true end)
			root:AddMenuReleasedCallback(function() trackingOpen = false end)
		end
		root:CreateTitle(L.MINI_TRACKING)
		local list = TrackingList()
		if #list == 0 then
			root:CreateTitle(L.MINI_TRACKING_NONE)
		end
		for _, entry in ipairs(list) do
			local label = entry.texture and ("|T%s:16:16:0:0|t %s"):format(entry.texture, entry.name) or entry.name
			root:CreateCheckbox(label,
				function() return IsTracking(entry) end,
				function() SetTracking(entry, not IsTracking(entry)) end)
		end
	end)
	if type(trackingMenu) ~= "table" then
		trackingMenu = nil
	end
end
S.ShowTrackingMenu = ShowTrackingMenu

function S.SetupTracking()
	Minimap:HookScript("OnMouseUp", function(_, button)
		if button == "RightButton" and ns.db.miniTracking then
			ShowTrackingMenu()
		end
	end)
	-- the game reads its tracking a moment after the login
	local function Own() C_Timer.After(2, function() MiniMap:ApplyOwnTracking() end) end
	Own()
	ns:RegisterEvent("PLAYER_ENTERING_WORLD", Own)
	ns:RegisterEvent("PLAYER_LOGOUT", function() MiniMap:RestoreGameTracking() end)
	-- a town service turned on by other means (the game's own menu): wanted, and ours shown instead
	ns:RegisterEvent("MINIMAP_UPDATE_TRACKING", function()
		if OwnServices() then
			ns:Defer("miniOwnTracking", function() MiniMap:ApplyOwnTracking(true) end, 0.1)
		end
	end)
end


--[[ Pings ]]--

local ping

local function ShowPing(unit, x, y)
	if not unit or issecret(unit) or issecret(x) or issecret(y) then return end
	local mine = UnitIsUnit(unit, "player")
	if issecret(mine) or mine then return end
	local name = UnitName(unit)
	if not name or issecret(name) then return end
	local _, class = UnitClass(unit)
	local color = class and not issecret(class) and RAID_CLASS_COLORS[class]
	ping.Text:SetText(color and color:WrapTextInColorCode(name) or name)
	local width, height = Minimap:GetWidth(), Minimap:GetHeight()
	-- the game gives the spot on its own zoom; ours may be wider (past its widest zoom)
	local zoom = Minimap:GetZoom()
	local indoor = MiniMap:IsIndoorView() and true or false
	local k = (indoor and 1) or MiniMap.GameDiameter(zoom, false) / MiniMap.Diameter(zoom, false)
	x, y = (x or 0) * k, (y or 0) * k
	local limitX = width / 2 - ping.Text:GetStringWidth() / 2 - 2
	local px = max(-limitX, min(limitX, x * width))
	local py = max(-height / 2 + 8, min(height / 2 - 20, y * height + 14))
	ping:ClearAllPoints()
	ping:SetPoint("CENTER", Minimap, "CENTER", px, py)
	ping:Show()
	ns:Defer("miniPing", function() ping:Hide() end, 3)
end

function S.SetupPing()
	ping = CreateFrame("Frame", nil, Minimap)
	ping:SetSize(1, 1)
	ping:SetFrameLevel(Minimap:GetFrameLevel() + 9)
	ping.Text = ping:CreateFontString(nil, "OVERLAY")
	ping.Text:SetFontObject(F.Theme.font.SmallText)
	ping.Text:SetPoint("CENTER")
	ping.Text:SetShadowOffset(1, -1)
	ping:Hide()
	S.ping = ping
	ns:RegisterEvent("MINIMAP_PING", function(_, unit, x, y)
		if not ns.db.miniPing then return end
		-- the spot, from the center, as a fraction of the minimap's size
		if Minimap.GetPingPosition then
			x, y = Minimap:GetPingPosition()
		end
		F.Call(ShowPing, unit, x, y) -- (secret unit data is checked in it)
	end)
end
