--[[
	ForeverMap: the minimap's wheel zoom, tracking menu and pings (see Core.lua).
--]]

local _, F = ...
local ns = F.Map
local L = ns.L
local MiniMap = ns.Minimap
local S = ns.MinimapState

local min, max = math.min, math.max
local issecret = ns.issecret
local OUTDOOR = MiniMap.OUTDOOR -- (Pins.lua)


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

-- A left click on the minimap pings where it was clicked. Past the game's widest zoom the
-- game would read the spot at its own zoom (nearer to you than where you clicked): the
-- click is sent scaled to ours.
local function PingScaled(self)
	local x, y = GetCursorPosition()
	local scale = self:GetEffectiveScale()
	local cx, cy = self:GetCenter()
	if not (cx and scale and scale > 0) then return end
	local k = MiniMap.Diameter(0, false) / MiniMap.OUTDOOR[1]
	pcall(self.PingLocation, self, (x / scale - cx) * k, (y / scale - cy) * k)
end

function S.SetupZoom()
	Minimap:EnableMouseWheel(true)
	-- ours, also over the game's own wheel (on this client the minimap has one: the extra
	-- zoom-out would never be reached); the game's again when the option is off
	local gameWheel = Minimap:GetScript("OnMouseWheel")
	Minimap:SetScript("OnMouseWheel", function(self, delta)
		if ns.db.miniWheel then
			Wheel(self, delta)
		elseif gameWheel then
			gameWheel(self, delta)
		end
	end)
	local gameMouseUp = Minimap:GetScript("OnMouseUp")
	if gameMouseUp and Minimap.PingLocation then
		Minimap:SetScript("OnMouseUp", function(self, button, ...)
			if button == "LeftButton" and MiniMap:IsZoomedOutMore() then
				return PingScaled(self)
			end
			return gameMouseUp(self, button, ...)
		end)
	end
	-- any zoom (wheel, buttons, keys) goes back after the chosen time
	hooksecurefunc(Minimap, "SetZoom", function(_, zoom)
		if zoom ~= 0 then MiniMap.extraOut = 0 end -- (zoomed in by the game's keys or buttons)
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

-- Flight masters: ForeverMap draws every one on the minimap (Points.lua). The game's
-- tracking drew its old icon under ours, so it is turned off while ours are shown, and
-- left out of the menu.
local FLIGHT_ICON = TRACKING_MEDIA .. "flightmaster"

local function OwnFlights()
	return ns.db.miniOwnFlights and ns.db.flights and ns.db.miniPins
end

-- On: the game's flight master tracking off (remembered). Off again: it comes back.
function MiniMap:ApplyOwnFlights()
	if not C_Minimap.GetNumTrackingTypes then return end
	-- (per character: tracking is each character's own)
	local own = OwnFlights()
	if not own and not ns.char.miniFlightsTurnedOff then return end
	local restored = false
	for i = 1, C_Minimap.GetNumTrackingTypes() or 0 do
		local name, texture, active = TrackingInfo(i)
		if name and not issecret(name) and TrackingIcon(i, name, texture) == FLIGHT_ICON then
			if own and active == true then
				pcall(C_Minimap.SetTracking, i, false)
				ns.char.miniFlightsTurnedOff = true
			elseif not own then
				if active == false then pcall(C_Minimap.SetTracking, i, true) end
				restored = true
			end
		end
	end
	-- (kept until the entry was found: the tracking list may not be ready yet)
	if not own and restored then ns.char.miniFlightsTurnedOff = nil end
end

-- Keys of our tracking icons (Media\Tracking) whose tracking is on now, as a set.
function MiniMap.ActiveTrackingKeys()
	local keys = {}
	if not C_Minimap.GetNumTrackingTypes then return keys end
	for i = 1, C_Minimap.GetNumTrackingTypes() or 0 do
		local name, texture, active = TrackingInfo(i)
		if active == true and name and not issecret(name) then
			local icon = TrackingIcon(i, name, texture)
			local key = type(icon) == "string" and icon:match("Tracking\\(%w+)$")
			if key then keys[key:lower()] = true end -- (the game's own art has the same names)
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
				entry = {name = name, texture = TrackingIcon(i, name, texture), indexes = {i}}
				byName[name] = entry
				list[#list + 1] = entry
			end
		end
	end
	return list
end

local function IsTracking(entry)
	for _, i in ipairs(entry.indexes) do
		if select(3, TrackingInfo(i)) then return true end
	end
	return false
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
				function()
					local on = not IsTracking(entry)
					for _, i in ipairs(entry.indexes) do
						if not pcall(C_Minimap.SetTracking, i, on) then
							ns:Print(L.MINI_TRACKING_FAIL)
							break
						end
					end
				end)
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
	local function Own() C_Timer.After(2, function() MiniMap:ApplyOwnFlights() end) end
	Own()
	ns:RegisterEvent("PLAYER_ENTERING_WORLD", Own)
end


--[[ Pings ]]--

local ping

local function ShowPing(unit, x, y)
	if not unit or UnitIsUnit(unit, "player") then return end
	local name = UnitName(unit)
	if not name or issecret(name) then return end
	local _, class = UnitClass(unit)
	local color = class and not issecret(class) and RAID_CLASS_COLORS[class]
	ping.Text:SetText(color and color:WrapTextInColorCode(name) or name)
	local width, height = Minimap:GetWidth(), Minimap:GetHeight()
	-- the game gives the spot on its own zoom; ours may be wider (past its widest zoom)
	local zoom = Minimap:GetZoom()
	local indoor = IsIndoors and IsIndoors() or false
	local k = (indoor and 1) or (OUTDOOR[zoom + 1] or OUTDOOR[1]) / MiniMap.Diameter(zoom, false)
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
	ping.Text = ping:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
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
		pcall(ShowPing, unit, x, y) -- unit data can be secret
	end)
end
