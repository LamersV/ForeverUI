--[[
	ForeverMap: the minimap.

	  * square shape with the border of the game's windows, and a size of its own
	  * clutter faded: zoom buttons gone (the mouse wheel zooms); by option, the corner
	    and bar buttons shown only while the mouse is over the minimap
	  * addon buttons hidden, reached from the game's addon menu (corner button)
	  * mouse wheel zoom, back to the widest view after some seconds
	  * right-click: tracking menu
	  * the world map's pins (entrances, boats, flight masters, quest givers) nearby
	  * the name of who pinged the minimap

	Blizzard's parts stay where the game puts them (the zone bar on top keeps its
	look and already colors the zone by its PvP status); they are only faded or
	hooked, never replaced or moved.

	Pins are the expensive part, so: the list is built only when the zone or the
	quests change (world positions computed once), and positions are recomputed
	at most 20 times a second and only when the player moved, turned or zoomed.
--]]

local _, ns = ...
local L = ns.L

local MiniMap = {}
ns.Minimap = MiniMap

local ZONE = Enum.UIMapType and Enum.UIMapType.Zone or 3
local abs, sin, cos, min, max, floor = math.abs, math.sin, math.cos, math.min, math.max, math.floor
local issecret = ns.issecret

local hiddenParent = CreateFrame("Frame")
hiddenParent:Hide()

local blizzard -- Blizzard's minimap parts that exist in this client
local SquareStyle
local mapBorder -- the border around the square (and its top bar)

local function FindParts()
	local cluster = MinimapCluster
	blizzard = {
		zoomIn = Minimap.ZoomIn or MinimapZoomIn,
		zoomOut = Minimap.ZoomOut or MinimapZoomOut,
		header = cluster and cluster.BorderTop or MinimapBorderTop,
		compass = MinimapCompassTexture,
		border = MinimapBorder,
		north = MinimapNorthTag,
		worldMap = MiniMapWorldMapButton,
		toggle = MinimapToggleButton,
		tracking = cluster and (cluster.Tracking or cluster.TrackingFrame) or MiniMapTracking,
		clock = TimeManagerClockButton,
		calendar = GameTimeFrame,
		landing = ExpansionLandingPageMinimapButton,
		compartment = AddonCompartmentFrame,
	}
end


--[[ Shape and size ]]--

-- Tooltip in the look of ForeverGroups' button: white title, hint lines in the game's gold.
local function ShowTip(owner, title, text, anchor)
	GameTooltip:SetOwner(owner, anchor or "ANCHOR_LEFT")
	GameTooltip:SetText(title, 1, 1, 1, 1, true)
	if text then
		GameTooltip:AddLine(text, nil, nil, nil, true)
	end
	GameTooltip:Show()
end

-- A button that opens a menu and closes it when clicked again. The game closes a menu
-- on any press outside it, and that may come before or after the button sees the press:
-- so while the menu is open it is seen each frame, and a press within a moment of the
-- menu being open (open now, or closed by this very press) only closes it.
-- isOpen: whether the menu is open now. close: closes it.
-- Returns the OnMouseDown and OnClick scripts.
local function MenuToggle(open, isOpen, close)
	local lastSeenOpen, openAtPress = 0, false
	local watcher = CreateFrame("Frame")
	watcher:Hide()
	watcher:SetScript("OnUpdate", function(self)
		local now = GetTime()
		if isOpen() then
			lastSeenOpen = now
		elseif now - lastSeenOpen > 1 then
			self:Hide() -- closed for a while: nothing to watch
		end
	end)
	local function OnMouseDown()
		openAtPress = isOpen() or GetTime() - lastSeenOpen < 0.25
	end
	local function OnClick(...)
		if openAtPress then
			openAtPress = false
			lastSeenOpen = 0
			if isOpen() then
				close()
			end
			return
		end
		open(...)
		watcher:Show()
	end
	return OnMouseDown, OnClick
end

-- Closes every open menu of the game's menu system.
local function CloseAllMenus()
	local manager = Menu and Menu.GetManager and Menu.GetManager()
	if manager and manager.CloseMenus then
		pcall(manager.CloseMenus, manager)
	end
end

-- Room between a corner button's edge and its icon, as on the tracking button.
local ICON_INSET = 3

-- Our painted icons of the bar and corner buttons (tools\import_icon_sheets.py): their
-- art keeps its own thin margin, so unlike the game's square icons they are not cropped.
local MINIMAP_MEDIA = "Interface\\AddOns\\ForeverMap\\Media\\Minimap\\"

-- One look for the corner buttons (tracking, ForeverGroups, ForeverHub, the addon
-- menu): the icon fills the square but for a thin edge, and the hover light covers
-- the whole square. crop: a square game icon, its edges cut like the action bars do.
-- inset: room around the icon, when not the usual (negative: an icon whose art has
-- its own empty margin grows past the button's edge to match the others).
local function UniformLook(button, icon, crop, inset)
	if not icon then return end
	-- an adopted button is scaled to its slot: the edge is given in the slot's units
	local home = button.fmapHome
	inset = inset or ICON_INSET
	if home and button:GetEffectiveScale() > 0 then
		inset = inset * home:GetEffectiveScale() / button:GetEffectiveScale()
	end
	icon:ClearAllPoints()
	icon:SetPoint("TOPLEFT", inset, -inset)
	icon:SetPoint("BOTTOMRIGHT", -inset, inset)
	if crop then
		icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	end
	if button.SetHighlightTexture then
		button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
		local light = button:GetHighlightTexture()
		if light then
			light:ClearAllPoints()
			light:SetAllPoints(button)
		end
	end
end

-- Square look of the corner buttons: dark, with the gray of the map's border.
SquareStyle = function(frame)
	if not frame.SetBackdrop then
		Mixin(frame, BackdropTemplateMixin)
		frame:HookScript("OnSizeChanged", frame.OnBackdropSizeChanged)
	end
	frame:SetBackdrop({
		bgFile = "Interface\\Buttons\\WHITE8X8",
		edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
		edgeSize = 8,
		insets = {left = 2, right = 2, top = 2, bottom = 2},
	})
	frame:SetBackdropColor(0.05, 0.05, 0.05, 0.85)
	frame:SetBackdropBorderColor(0.72, 0.72, 0.72)
end

local function FadeTextures(frame)
	if not frame then return end
	if frame.GetObjectType and frame:GetObjectType() == "Texture" then
		frame:SetAlpha(0)
		return
	end
	for _, region in ipairs({frame:GetRegions()}) do
		if region:GetObjectType() == "Texture" then
			region:SetAlpha(0)
		end
	end
end

local function ApplyShape()
	if not ns.db.miniSquare then return end
	Minimap:SetMaskTexture("Interface\\Buttons\\WHITE8X8")
	-- read by minimap button libraries to place their buttons
	function GetMinimapShape() return "SQUARE" end
	-- quest/archaeology/task areas draw a checkered ring at the round map's
	-- radius; the round border hides it, a square map shows it as an arc
	for _, kind in ipairs({"Quest", "Arch", "Task"}) do
		local scalar, alpha = Minimap["Set" .. kind .. "BlobRingScalar"], Minimap["Set" .. kind .. "BlobRingAlpha"]
		if scalar then scalar(Minimap, 0) end
		if alpha then alpha(Minimap, 0) end
	end
	-- the round ring and compass do not fit a square; the zone bar on top stays
	for _, key in ipairs({"compass", "border", "north"}) do
		FadeTextures(blizzard[key])
	end
	if blizzard.worldMap then blizzard.worldMap:SetParent(hiddenParent) end
	if blizzard.toggle then blizzard.toggle:SetParent(hiddenParent) end

	-- the border of the game's dialog windows
	mapBorder = CreateFrame("Frame", nil, Minimap, "BackdropTemplate")
	mapBorder:SetPoint("TOPLEFT", -5, 5)
	mapBorder:SetPoint("BOTTOMRIGHT", 5, -5)
	mapBorder:SetBackdrop({edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border", edgeSize = 16})
	mapBorder:SetFrameLevel(Minimap:GetFrameLevel() + 3) -- over our own minimap's squares and quest areas
end

-- The whole minimap box grows (zone bar, icons and the box Edit Mode shows),
-- not the map alone: scaling only the map left the rest out of line.
function MiniMap:ApplyScale()
	Minimap:SetScale(1)
	if MinimapCluster then
		MinimapCluster:SetScale(ns.db.miniScale)
	else
		Minimap:SetScale(ns.db.miniScale)
	end
	self:UpdatePins(true)
	if self.Align then self:Align() end
end


--[[ Clutter: shown while the mouse is over the minimap ]]--

local hoverFrames = {}
local hovering = false

local function SetHover(shown)
	hovering = shown
	for _, frame in ipairs(hoverFrames) do
		if not frame.fmapReplaced then
			frame:SetAlpha(shown and 1 or 0)
		end
	end
end

local function CheckLeave()
	if Minimap:IsMouseOver() then return end
	for _, frame in ipairs(hoverFrames) do
		if frame:IsShown() and frame:IsMouseOver() then return end
	end
	SetHover(false)
end

local function HoverEnter()
	if not hovering then SetHover(true) end
end

local function HoverLeave()
	ns:Defer("miniHover", CheckLeave, 0.4)
end

local function AddHover(frame)
	if not frame then return end
	hoverFrames[#hoverFrames + 1] = frame
	frame:HookScript("OnEnter", HoverEnter)
	frame:HookScript("OnLeave", HoverLeave)
	if frame.Button then
		frame.Button:HookScript("OnEnter", HoverEnter)
		frame.Button:HookScript("OnLeave", HoverLeave)
	end
	frame:SetAlpha(hovering and 1 or 0)
end

local function ApplyClutter()
	if ns.db.miniWheel then
		-- the mouse wheel zooms instead
		for _, key in ipairs({"zoomIn", "zoomOut"}) do
			if blizzard[key] then blizzard[key]:SetParent(hiddenParent) end
		end
	end
	if not ns.db.miniClutter then return end
	-- (the landing page button is left alone: in this client it can be the group finder)
	for _, key in ipairs({"tracking", "calendar", "clock"}) do -- the addon menu opens from our corner button
		AddHover(blizzard[key])
	end
	Minimap:HookScript("OnEnter", HoverEnter)
	Minimap:HookScript("OnLeave", HoverLeave)
	SetHover(false)
end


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
	local zoomIn, zoomOut = blizzard and blizzard.zoomIn, blizzard and blizzard.zoomOut
	local levels = Minimap:GetZoomLevels() or 6
	if zoomIn and zoomIn.SetEnabled then zoomIn:SetEnabled(zoom < levels - 1) end
	if zoomOut and zoomOut.SetEnabled then zoomOut:SetEnabled(zoom > 0) end
end

local function Wheel(_, delta)
	if not ns.db.miniWheel then return end
	-- past the game's widest zoom, and back (OUTDOOR, EXTRA_OUT below)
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

local function SetupZoom()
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
local TRACKING_MEDIA = "Interface\\AddOns\\ForeverMap\\Media\\Tracking\\"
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

local function IsTrackingMenuOpen()
	if trackingMenu and trackingMenu.IsShown then
		if not trackingMenu:IsShown() then return false end
		return not trackingTold or trackingOpen
	end
	return trackingTold and trackingOpen
end

local function CloseTrackingMenu()
	CloseAllMenus()
	if IsTrackingMenuOpen() and trackingMenu and trackingMenu.Hide then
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

local function SetupTracking()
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


--[[ Addon buttons: hidden, reached from the game's addon menu ]]--

local BLIZZARD_NAMES = {
	MinimapZoomIn = true, MinimapZoomOut = true, MinimapZoneTextButton = true, GameTimeFrame = true,
	TimeManagerClockButton = true, QueueStatusButton = true, QueueStatusMinimapButton = true,
	ExpansionLandingPageMinimapButton = true, GarrisonLandingPageMinimapButton = true,
	AddonCompartmentFrame = true, MinimapBackdrop = true, MinimapCluster = true, HybridMinimap = true,
	MinimapToggleButton = true, LFGMinimapFrame = true,
	ForeverGroupsMinimapButton = true, -- the group finder stays in sight
	ForeverHubMinimapButton = true, -- and so do the errors (top left corner)
}

local holder, handle -- holder: never shown; the addons' own minimap buttons wait there
local collected = {}

local function IsAddonButton(frame)
	if collected[frame] or frame:GetObjectType() ~= "Button" or frame:IsProtected() then return false end
	local name = frame:GetName()
	if not name or BLIZZARD_NAMES[name] or name:find("^MiniMap") or name:find("Pin") then return false end
	local width, height = frame:GetSize()
	return width >= 20 and width <= 48 and height >= 20 and height <= 48
end

-- Keeps a collected button out of sight; some addons later put it back on the minimap.
local function Keep(button)
	if button.fmapBusy then return end
	button.fmapBusy = true
	if button:GetParent() ~= holder then
		button:SetParent(holder)
	end
	button.fmapBusy = nil
end

local function KeepSelf(self)
	Keep(self)
end

local function Collect()
	for _, parent in ipairs({Minimap, MinimapBackdrop}) do
		for _, frame in ipairs({parent:GetChildren()}) do
			if IsAddonButton(frame) then
				collected[frame] = true
				pcall(frame.RegisterForDrag, frame) -- no dragging around the minimap edge any more
				hooksecurefunc(frame, "SetParent", KeepSelf)
				Keep(frame)
			end
		end
	end
end

-- The game's addon menu, opened from our button.
local function OpenCompartment()
	local compartment = AddonCompartmentFrame
	if not compartment then return end
	if compartment.OpenMenu then
		pcall(compartment.OpenMenu, compartment)
		return
	end
	for _, script in ipairs({"OnMouseDown", "OnClick"}) do
		local func = compartment:GetScript(script)
		if func then
			pcall(func, compartment, "LeftButton")
			return
		end
	end
end

-- Entries of the game's addon menu.
local function CompartmentCount()
	local compartment = AddonCompartmentFrame
	if not compartment then return 0 end
	if type(compartment.registeredAddons) == "table" then
		return #compartment.registeredAddons
	end
	local text = compartment.Text and compartment.Text:GetText()
	return tonumber(text) or 0
end

local function UpdateCount()
	if not handle then return end
	local count = CompartmentCount()
	handle.count = count
	handle.Count:SetText(count > 0 and count or "")
end

-- A square button like the other corners, with the number of addons in the menu.
local function CreateHandle()
	handle = CreateFrame("Button", nil, Minimap, "BackdropTemplate")
	handle:SetSize(24, 24)
	SquareStyle(handle)
	handle:SetPoint("CENTER", Minimap, "BOTTOMRIGHT", -25, 25)
	handle:SetFrameLevel(Minimap:GetFrameLevel() + 8)
	handle:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	local icon = handle:CreateTexture(nil, "ARTWORK")
	icon:SetTexture(MINIMAP_MEDIA .. "addons") -- gears: settings and addons
	handle.Icon = icon
	UniformLook(handle, icon)
	handle.Count = handle:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
	handle.Count:SetPoint("BOTTOMRIGHT", -1, 2)
	local onMouseDown, onClick = MenuToggle(OpenCompartment, function()
		local compartment = AddonCompartmentFrame
		return compartment and compartment.IsMenuOpen and compartment:IsMenuOpen() or false
	end, function()
		local compartment = AddonCompartmentFrame
		if compartment and compartment.CloseMenu then
			pcall(compartment.CloseMenu, compartment)
		end
		CloseAllMenus()
	end)
	handle:SetScript("OnMouseDown", onMouseDown)
	handle:SetScript("OnClick", onClick)
	handle:SetScript("OnEnter", function(self)
		ShowTip(self, L.MINI_BUTTONS, L.MINI_BUTTONS_HINT:format(self.count or 0))
	end)
	handle:SetScript("OnLeave", GameTooltip_Hide)
end

local function SetupDrawer()
	-- without the game's addon menu the buttons stay on the minimap
	if not ns.db.miniButtons or not AddonCompartmentFrame then return end
	holder = CreateFrame("Frame")
	holder:Hide()

	CreateHandle()
	if ns.db.miniClutter then
		AddHover(handle)
	end

	-- the count follows the game's menu
	local compartment = AddonCompartmentFrame
	for _, method in ipairs({"UpdateDisplay", "RegisterAddon", "UnregisterAddon"}) do
		if type(compartment[method]) == "function" then
			hooksecurefunc(compartment, method, function() ns:Defer("miniCount", UpdateCount, 0) end)
		end
	end
	UpdateCount()

	-- buttons and menu entries appear as their addons load
	local function Later()
		Collect()
		UpdateCount()
	end
	C_Timer.After(1, Later)
	C_Timer.After(6, Later)
	ns:RegisterEvent("ADDON_LOADED", function()
		ns:Defer("miniCollect", Later, 2)
	end)
end


--[[ Layout of the square ]]--

-- One block inside one border: on top a bar (day and night, zone, real and game
-- time, calendar), a divider, then the map with a square button in each corner
-- (tracking with mail under it, ForeverHub, the group finder, addons) and the
-- game's coordinates at the bottom center. The minimap's box (the one Edit Mode shows) is made
-- exactly that size.
--
-- The bar and the corner buttons keep one size on screen whatever the map's
-- size; Edit Mode's "Icon scale" changes them, and the map's pins too.

local ours = {} -- frames of this file, never moved

function MiniMap.IsOurs(frame)
	return ours[frame] or frame == mapBorder
end
local SLOT, EDGE, BAR, BORDER = 34, 2, 30, 5 -- corner button; gap to the border; top bar height; border outside the map
local GRAY = {0.72, 0.72, 0.72}

-- Edit Mode's "Icon scale" of the minimap, when this client has it.
local function IconScale()
	local enum = Enum.EditModeMinimapSetting
	local setting = enum and (enum.IconScale or enum.IconSize)
	if enum and not setting then
		for key, value in pairs(enum) do
			if type(key) == "string" and key:find("Icon") then
				setting = value
				break
			end
		end
	end
	local cluster = MinimapCluster
	if setting and cluster and cluster.GetSettingValue then
		local ok, value = pcall(cluster.GetSettingValue, cluster, setting)
		if ok and type(value) == "number" and value > 0 then
			return value > 5 and value / 100 or value -- a percentage or a scale
		end
	end
	return 1
end

-- Minimap units per unit of the minimap's box: the map's own size (Edit Mode)
-- undone, so sizes given here stay the same on screen.
local function BoxToMap()
	local cluster = MinimapCluster or UIParent
	return cluster:GetEffectiveScale() / Minimap:GetEffectiveScale()
end

local slotSize = SLOT -- in minimap units

-- Center of a corner button inside the square, in minimap units.
local function CornerOffset(sx, sy)
	local distance = Minimap:GetWidth() / 2 - EDGE - slotSize / 2
	return sx * distance, sy * distance
end

-- Anchors frame's center at a corner, whatever its scale.
local function ToCorner(frame, sx, sy)
	local x, y = CornerOffset(sx, sy)
	local ratio = Minimap:GetEffectiveScale() / frame:GetEffectiveScale()
	frame:ClearAllPoints()
	frame:SetPoint("CENTER", Minimap, "CENTER", x * ratio, y * ratio)
end

local slots = {}

local function Slot(key, sx, sy)
	local slot = slots[key]
	if not slot then
		slot = CreateFrame("Frame", nil, Minimap, "BackdropTemplate")
		SquareStyle(slot)
		slot:SetFrameLevel(Minimap:GetFrameLevel() + 6)
		slots[key] = slot
		ours[slot] = true
		-- in sight only with the mouse over the minimap, by option (as the game's buttons were)
		if ns.db.miniClutter then AddHover(slot) end
	end
	slot:SetSize(slotSize, slotSize)
	ToCorner(slot, sx, sy)
	return slot
end

-- Round art of a button put into a square: rings and the round highlight.
local function FadeRound(frame)
	local width = frame:GetWidth()
	for _, region in ipairs({frame:GetRegions()}) do
		if region:GetObjectType() == "Texture" then
			local atlas = region.GetAtlas and region:GetAtlas()
			atlas = type(atlas) == "string" and atlas:lower() or ""
			local layer = region:GetDrawLayer()
			if atlas:find("border") or atlas:find("ring")
				or ((layer == "OVERLAY" or layer == "BORDER") and region:GetWidth() >= width * 0.9) then
				region:SetAlpha(0)
			end
		end
	end
	if frame:GetObjectType() == "Button" then
		frame:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
	end
end

-- Keeps an adopted button centered on its home, at its size, above the map.
local function Fit(frame)
	local home = frame.fmapHome
	if frame.fmapFitting or not home then return end
	frame.fmapFitting = true
	local parent, width = frame:GetParent(), frame:GetWidth()
	if parent and width > 0 then
		frame:SetScale(frame.fmapSize * home:GetWidth() * home:GetEffectiveScale() / (width * parent:GetEffectiveScale()))
	end
	frame:ClearAllPoints()
	frame:SetPoint("CENTER", home, "CENTER")
	if frame.SetFixedFrameStrata then
		frame:SetFixedFrameStrata(false)
		frame:SetFixedFrameLevel(false)
	end
	frame:SetFrameStrata(home:GetFrameStrata())
	frame:SetFrameLevel(home:GetFrameLevel() + 1)
	frame.fmapFitting = nil
end

-- A button of the game or of an addon set on a home frame (a corner slot or a
-- place in the top bar); size: its width, as a share of the home's width.
-- round: its round art is faded.
local function Adopt(frame, home, size, round)
	if not frame then return end
	frame.fmapHome, frame.fmapSize = home, size
	if not frame.fmapAdopted then
		frame.fmapAdopted = true
		if round then FadeRound(frame) end
		pcall(frame.RegisterForDrag, frame) -- stays in its place
		hooksecurefunc(frame, "SetPoint", Fit)
	end
	Fit(frame)
end

-- The icon of a minimap button: .Icon, else its first artwork texture.
local function ButtonIconOf(button)
	if button.Icon then return button.Icon end
	for _, region in ipairs({button:GetRegions()}) do
		if region:GetObjectType() == "Texture" and region:GetDrawLayer() == "ARTWORK" then
			return region
		end
	end
end

-- A round minimap button of our addons (ForeverGroups, ForeverHub) made square: the
-- round background goes, the icon takes the common look, and the slot is only drawn
-- while the button is shown. crop: a square game icon.
local function SquareButton(button, slot, crop, inset)
	slot:SetShown(button:IsShown())
	-- again on each layout: the icon's edge depends on the button's scale
	button.fmapIcon = button.fmapIcon or ButtonIconOf(button)
	UniformLook(button, button.fmapIcon, crop, inset)
	if button.fmapSquare then return end
	button.fmapSquare = true
	for _, region in ipairs({button:GetRegions()}) do
		if region:GetObjectType() == "Texture" and region:GetDrawLayer() == "BACKGROUND" then
			region:SetAlpha(0)
		end
	end
	local icon = button.fmapIcon
	if crop and icon then
		-- a pressed look that changes the crop is undone on release
		button:HookScript("OnMouseUp", function() icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end)
	end
	local function Toggle()
		slot:SetShown(button:IsShown())
		ns:Defer("miniAlign", function() MiniMap:Align() end, 0.1) -- mail moves up or down
	end
	button:HookScript("OnShow", Toggle)
	button:HookScript("OnHide", Toggle)
end

-- The day and night indicator: a nameless frame in the minimap's container.
local function DayNight()
	local container = MinimapCluster and MinimapCluster.MinimapContainer
	if not container then return end
	for _, frame in ipairs({container:GetChildren()}) do
		if frame ~= Minimap and not frame:GetName() and frame ~= container.PlayerCoords then
			local width, height = frame:GetSize()
			if width >= 30 and width <= 56 and abs(width - height) < 2 then
				return frame
			end
		end
	end
end


--[[ Top bar ]]--

local bar, trackingHome, calendarHome, clock
local weatherHome -- the game's day and night indicator sits here, at the left of the bar

-- One of our painted icons filling a square button, as on the other corner buttons.
local function ButtonIcon(button, texture)
	local icon = button:CreateTexture(nil, "ARTWORK")
	icon:SetPoint("TOPLEFT", ICON_INSET, -ICON_INSET)
	icon:SetPoint("BOTTOMRIGHT", -ICON_INSET, ICON_INSET)
	icon:SetTexture(texture)
	return icon
end

-- A square button of the bar (or of a corner: parent), in the look of the corner buttons.
local function BarButton(onClick, onEnter, parent)
	local button = CreateFrame("Button", nil, parent or bar, "BackdropTemplate")
	SquareStyle(button)
	button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
	button:SetScript("OnClick", onClick)
	button:SetScript("OnEnter", onEnter)
	button:SetScript("OnLeave", GameTooltip_Hide)
	return button
end

local function GameTimeText()
	local hour, minute = GetGameTime()
	return ("%02d:%02d"):format(hour or 0, minute or 0)
end

local lastClock, lastDay
local function UpdateClock()
	if not clock then return end
	local text = L.MINI_CLOCK:format(date("%H:%M"), GameTimeText())
	local day = tostring(tonumber(date("%d"))) -- (no leading zero)
	if day ~= lastDay then
		lastDay = day
		calendarHome.Day:SetText(day)
	end
	if text ~= lastClock then
		lastClock = text
		clock.Text:SetText(text)
		clock:SetWidth(clock.Text:GetStringWidth() + 6)
	end
end

local function ClockTooltip(self)
	GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
	GameTooltip:SetText(TIMEMANAGER_TITLE or L.MINI_CLOCK_TITLE)
	GameTooltip:AddDoubleLine(L.MINI_TIME_LOCAL, date("%H:%M"), 1, 0.82, 0, 1, 1, 1)
	GameTooltip:AddDoubleLine(L.MINI_TIME_GAME, GameTimeText(), 1, 0.82, 0, 1, 1, 1)
	GameTooltip:AddLine(L.MINI_CLOCK_HINT, 0.6, 0.6, 0.6)
	GameTooltip:Show()
end

local function CreateBar()
	local cluster = MinimapCluster
	bar = CreateFrame("Frame", nil, cluster)
	bar:SetFrameLevel(Minimap:GetFrameLevel() + 3)
	local background = bar:CreateTexture(nil, "BACKGROUND")
	background:SetAllPoints()
	background:SetColorTexture(0.04, 0.04, 0.04, 0.9)
	local divider = bar:CreateTexture(nil, "ARTWORK")
	divider:SetColorTexture(GRAY[1], GRAY[2], GRAY[3], 0.8)
	divider:SetHeight(1)
	divider:SetPoint("BOTTOMLEFT")
	divider:SetPoint("BOTTOMRIGHT")
	ours[bar] = true

	-- tracking, in the top left corner of the map: our menu; the tooltip says what is tracked
	local onMouseDown, onClick = MenuToggle(ShowTrackingMenu, IsTrackingMenuOpen, CloseTrackingMenu)
	trackingHome = BarButton(onClick, function(self)
		ShowTip(self, L.MINI_TRACKING, L.MINI_TRACKING_HINT)
	end, Minimap)
	trackingHome:SetScript("OnMouseDown", onMouseDown)
	trackingHome:SetFrameLevel(Minimap:GetFrameLevel() + 7)
	ButtonIcon(trackingHome, MINIMAP_MEDIA .. "tracking")
	ours[trackingHome] = true
	if ns.db.miniClutter then AddHover(trackingHome) end

	-- the game's day and night indicator, at the left of the bar
	weatherHome = CreateFrame("Frame", nil, bar, "BackdropTemplate")
	SquareStyle(weatherHome)
	weatherHome:SetPoint("LEFT", 3, 0)

	-- calendar: opens the game's calendar
	calendarHome = BarButton(function()
		if ToggleCalendar then
			ToggleCalendar()
		elseif GameTimeFrame then
			GameTimeFrame:Click()
		end
	end, function(self)
		GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
		GameTooltip:SetText(date(L.MINI_DATE))
		GameTooltip:AddLine(L.MINI_CALENDAR_HINT, 0.7, 0.7, 0.7)
		GameTooltip:Show()
	end)
	calendarHome:SetPoint("RIGHT", -3, 0)
	ButtonIcon(calendarHome, MINIMAP_MEDIA .. "calendar")
	if ns.db.miniClutter then AddHover(calendarHome) end
	-- today's day in the corner, like the count on the addons button
	calendarHome.Day = calendarHome:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
	calendarHome.Day:SetPoint("BOTTOMRIGHT", -2, 2)

	-- real time and game time; a click opens the game's clock (alarm, stopwatch)
	clock = CreateFrame("Button", nil, bar)
	clock:SetPoint("RIGHT", calendarHome, "LEFT", -4, 0)
	clock:SetHeight(BAR)
	clock.Text = clock:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	clock.Text:SetPoint("RIGHT")
	clock:SetScript("OnEnter", ClockTooltip)
	clock:SetScript("OnLeave", GameTooltip_Hide)
	clock:SetScript("OnClick", function()
		if TimeManager_Toggle then
			TimeManager_Toggle()
		elseif TimeManagerClockButton then
			TimeManagerClockButton:Click()
		end
	end)
	C_Timer.NewTicker(1, UpdateClock)
	UpdateClock()
end

local function PlaceBar()
	local cluster = MinimapCluster
	local zone = cluster and cluster.ZoneTextButton
	if not cluster then return end
	if not bar then CreateBar() end
	local ratio = Minimap:GetEffectiveScale() / bar:GetEffectiveScale()
	bar:ClearAllPoints()
	bar:SetPoint("BOTTOMLEFT", Minimap, "TOPLEFT", 0, 1 * ratio)
	bar:SetPoint("BOTTOMRIGHT", Minimap, "TOPRIGHT", 0, 1 * ratio)
	bar:SetHeight(BAR)

	local inner = BAR - 4
	weatherHome:SetSize(inner, inner)
	calendarHome:SetSize(inner, inner)
	Adopt(DayNight(), weatherHome, 0.92, true)
	-- the game's tracking and calendar buttons are replaced by ours
	local replaced = {
		tracking = blizzard.tracking,
		trackingButton = blizzard.tracking and blizzard.tracking.Button,
		calendar = blizzard.calendar,
		clock = blizzard.clock,
	}
	for _, frame in pairs(replaced) do
		frame.fmapReplaced = true -- never shown again by the hover option
		frame:SetAlpha(0)
		frame:EnableMouse(false)
	end


	if zone then
		zone:ClearAllPoints()
		zone:SetPoint("TOPLEFT", weatherHome, "TOPRIGHT", 4, 2)
		zone:SetPoint("BOTTOMRIGHT", clock, "BOTTOMLEFT", -6, 0)
		zone:SetFrameLevel(bar:GetFrameLevel() + 2)
		if not zone.fmapFaded then
			zone.fmapFaded = true
			FadeTextures(zone)
			local text = MinimapZoneText or (zone.GetFontString and zone:GetFontString())
			if text then
				text:SetFontObject(GameFontNormal)
				-- a long name ends in "..." before the clock instead of running under it
				text:ClearAllPoints()
				text:SetPoint("LEFT", zone, "LEFT", 0, -1)
				text:SetPoint("RIGHT", zone, "RIGHT", 0, -1)
				text:SetJustifyH("LEFT")
				text:SetWordWrap(false)
				if text.SetMaxLines then text:SetMaxLines(1) end
			end
		end
	end

	-- the map's border goes around the bar as well
	if mapBorder then
		mapBorder:ClearAllPoints()
		mapBorder:SetPoint("TOPLEFT", bar, "TOPLEFT", -BORDER, BORDER)
		mapBorder:SetPoint("BOTTOMRIGHT", Minimap, "BOTTOMRIGHT", BORDER, -BORDER)
	end
end

-- Size of the square map at 100%: the game's round map is 198, too small for a
-- square with a bar and corner buttons of their own size.
local MAP_SIZE = 250

-- The minimap's box hugs the map, the bar and the border.
local function SizeCluster()
	local cluster = MinimapCluster
	if not cluster then return end
	if abs(Minimap:GetWidth() - MAP_SIZE) > 0.5 or abs(Minimap:GetHeight() - MAP_SIZE) > 0.5 then
		Minimap:SetSize(MAP_SIZE, MAP_SIZE)
	end
	local ratio = Minimap:GetEffectiveScale() / cluster:GetEffectiveScale()
	local width = (Minimap:GetWidth() + BORDER * 2) * ratio
	local height = (Minimap:GetHeight() + BORDER * 2 + 1) * ratio + BAR
	if abs(cluster:GetWidth() - width) > 0.5 or abs(cluster:GetHeight() - height) > 0.5 then
		cluster:SetSize(width, height)
	end
	Minimap:ClearAllPoints()
	Minimap:SetPoint("BOTTOM", cluster, "BOTTOM", 0, BORDER)
end

local function PlaceCorners()
	local iconScale = IconScale()
	slotSize = SLOT * iconScale * BoxToMap()
	-- tracking in the top left corner; mail and the like just under it
	local below = 0
	if trackingHome then
		trackingHome:SetSize(slotSize, slotSize)
		ToCorner(trackingHome, -1, 1)
		below = slotSize + 2
	end
	local indicator = MinimapCluster and MinimapCluster.IndicatorFrame
	if indicator then
		local ratio = Minimap:GetEffectiveScale() / indicator:GetEffectiveScale()
		indicator:ClearAllPoints()
		indicator:SetPoint("TOPLEFT", Minimap, "TOPLEFT", EDGE * ratio, -(EDGE + below) * ratio)
		indicator:SetFrameLevel(Minimap:GetFrameLevel() + 7)
	end
	-- ForeverHub's errors in the top right corner
	local hub = _G.ForeverHubMinimapButton
	if hub then
		local slot = Slot("hub", 1, 1)
		Adopt(hub, slot, 1, true)
		-- paintedIcon: the addon's own painted art (thin margin of its own), not a game icon to crop
		SquareButton(hub, slot, not hub.paintedIcon)
	end
	local groups = _G.ForeverGroupsMinimapButton
	if groups then
		local slot = Slot("groups", -1, -1)
		Adopt(groups, slot, 1, true)
		-- the game's eye leaves an empty margin: a thinner edge than the others' fills alike
		SquareButton(groups, slot, false, not groups.paintedIcon and 1 or nil)
	end
	if handle then
		handle:SetSize(slotSize, slotSize)
		UniformLook(handle, handle.Icon)
		ToCorner(handle, 1, -1)
		-- the game's addon menu opens from our button (right-click)
		local compartment = blizzard.compartment
		if compartment then
			compartment:SetAlpha(0)
			compartment:EnableMouse(false)
			compartment:ClearAllPoints()
			compartment:SetPoint("CENTER", handle, "CENTER")
		end
	end
	-- the game's coordinates inside the map, at the bottom center
	local coords = MinimapCluster and MinimapCluster.MinimapContainer and MinimapCluster.MinimapContainer.PlayerCoords
	if coords then
		coords:SetScale(0.88) -- a little smaller than the game's
		local ratio = Minimap:GetEffectiveScale() / coords:GetEffectiveScale()
		coords:ClearAllPoints()
		coords:SetPoint("BOTTOM", Minimap, "BOTTOM", 0, (EDGE + slotSize / 2 - 5) * ratio)
		coords:SetFrameLevel(Minimap:GetFrameLevel() + 7)
	end
	-- the map's pins grow with the map, like the player's arrow, and follow the icon scale
	MiniMap.iconScale = iconScale
	MiniMap:UpdatePins(true)
end

function MiniMap:Align()
	if not ns.db.miniSquare then return end
	SizeCluster()
	PlaceBar()
	PlaceCorners()
end


--[[ /fmap quadros: what is around the minimap, to copy ]]--

local function Describe(frame, label, cx, cy, ms)
	local ok, key = pcall(function() return frame.GetParentKey and frame:GetParentKey() end)
	local name = frame.GetName and frame:GetName() or (ok and key and ("." .. key)) or "?"
	local width, height = frame:GetSize()
	local fx, fy = frame:GetCenter()
	local where = "?"
	if fx and cx then
		local fs = frame:GetEffectiveScale()
		where = ("%+.0f,%+.0f"):format((fx * fs - cx * ms) / ms, (fy * fs - cy * ms) / ms)
	end
	local point, relative, relativePoint, x, y = frame:GetPoint(1)
	local relativeName = relative and relative.GetName and relative:GetName() or "?"
	local anchor = point and ("%s>%s.%s %+.0f,%+.0f"):format(point, relativeName, relativePoint or "?", x or 0, y or 0) or "-"
	return ("%s%s [%s] %.0fx%.0f shown=%s vis=%s a=%.2f %s/%d centro=%s ancora=%s"):format(label, name,
		frame:GetObjectType(), width or 0, height or 0, tostring(frame:IsShown()), tostring(frame:IsVisible()),
		frame:GetAlpha(), frame.GetFrameStrata and frame:GetFrameStrata() or "-",
		frame.GetFrameLevel and frame:GetFrameLevel() or 0, where, anchor)
end

local function Dump()
	local lines = {}
	local cx, cy = Minimap:GetCenter()
	local ms = Minimap:GetEffectiveScale()
	lines[#lines + 1] = ("Minimap %.0fx%.0f escala=%.2f forma=%s"):format(Minimap:GetWidth(), Minimap:GetHeight(), ms,
		GetMinimapShape and GetMinimapShape() or "?")
	local function Walk(frame, label, depth)
		for _, child in ipairs({frame:GetChildren()}) do
			if not ours[child] then
				lines[#lines + 1] = Describe(child, label, cx, cy, ms)
				if depth < 2 then Walk(child, label .. "  ", depth + 1) end
			end
		end
	end
	for _, info in ipairs({{"MinimapCluster", MinimapCluster}, {"Minimap", Minimap}, {"MinimapBackdrop", MinimapBackdrop}}) do
		if info[2] then
			lines[#lines + 1] = "== " .. info[1]
			Walk(info[2], "", info[2] == Minimap and 2 or 1)
		end
	end
	lines[#lines + 1] = "== globais"
	for _, name in ipairs({"QueueStatusButton", "ExpansionLandingPageMinimapButton", "GameTimeFrame", "TimeManagerClockButton",
		"MiniMapLFGFrame", "LFGMinimapFrame", "MiniMapMailFrame", "MiniMapTracking", "MinimapZoneTextButton"}) do
		local frame = _G[name]
		lines[#lines + 1] = frame and frame.GetObjectType and Describe(frame, "", cx, cy, ms) or (name .. " (não existe)")
	end
	local text = table.concat(lines, "\n")
	local hub = _G.ForeverHub
	if hub and hub.Chat and hub.Chat.OpenCopy then
		hub.Chat:OpenCopy("ForeverMap: minimapa", text)
	else
		for _, line in ipairs(lines) do print(line) end
	end
end
MiniMap.Dump = Dump


--[[ Pins ]]--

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
function MiniMap.Diameter(zoom, indoor)
	if indoor then
		return INDOOR[zoom + 1] or INDOOR[1]
	end
	if zoom == 0 and MiniMap.extraOut > 0 and OwnCovers() then
		return EXTRA_OUT[MiniMap.extraOut]
	end
	return OUTDOOR[zoom + 1] or OUTDOOR[1]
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
	GameTooltip:AddLine(L.MINI_PIN_HINT, 0.6, 0.6, 0.6)
	GameTooltip:Show()
end

local function PinLeave(pin)
	pin.hover = nil
	if pin.list[1] then ns.PinArt(pin, pin.list[1]) end
	GameTooltip_Hide()
end

local function PinClick(pin, button)
	local entry = pin.list[1]
	if button == "LeftButton" and entry.wmap then
		ns:ToggleWaypoint(entry.wmap, entry.wx, entry.wy)
	end
end

local function GetPin(index)
	local pin = pins[index]
	if pin then return pin end
	pin = CreateFrame("Button", nil, pinLayer)
	pin:SetSize(PIN_SIZE, PIN_SIZE)
	pin:RegisterForClicks("LeftButtonUp")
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
	local indoor = IsIndoors and IsIndoors() or false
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
		local inside
		if square then
			inside = abs(dx) <= edge and abs(dy) <= edge
		else
			inside = dx * dx + dy * dy <= edge * edge
		end
		if inside then
			count = count + 1
			local pin = GetPin(count)
			local entry = candidate.entry
			-- its look only when the pin now shows another entry: walking, it only moves
			if force or pin.list[1] ~= entry then
				pin.list[1] = entry
				ns.PinArt(pin, entry)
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

local function SetupPins()
	pinLayer = CreateFrame("Frame", nil, Minimap)
	pinLayer:SetAllPoints()
	pinLayer:SetFrameLevel(Minimap:GetFrameLevel() + 4)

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
	MiniMap:RefreshPins()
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

local function SetupPing()
	ping = CreateFrame("Frame", nil, Minimap)
	ping:SetSize(1, 1)
	ping:SetFrameLevel(Minimap:GetFrameLevel() + 9)
	ping.Text = ping:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	ping.Text:SetPoint("CENTER")
	ping.Text:SetShadowOffset(1, -1)
	ping:Hide()
	ns:RegisterEvent("MINIMAP_PING", function(_, unit, x, y)
		if not ns.db.miniPing then return end
		-- the spot, from the center, as a fraction of the minimap's size
		if Minimap.GetPingPosition then
			x, y = Minimap:GetPingPosition()
		end
		pcall(ShowPing, unit, x, y) -- unit data can be secret
	end)
end


--[[ Module ]]--

-- Options that need the minimap rebuilt.
-- Each part on its own: one failing (a frame missing in this client) leaves the others working.
local function Run(func)
	local ok, err = pcall(func)
	if not ok then
		geterrorhandler()(err)
	end
end

ns:On("Login", function()
	FindParts()
	Run(ApplyShape)
	Run(function() MiniMap:ApplyScale() end)
	Run(SetupZoom)
	Run(SetupTracking)
	Run(ApplyClutter)
	Run(SetupDrawer)
	Run(SetupPins)
	Run(SetupPing)
	for _, frame in ipairs({handle, pinLayer, ping}) do
		if frame then ours[frame] = true end
	end
	-- once the game has laid the minimap out
	local function Align() Run(function() MiniMap:Align() end) end
	C_Timer.After(1, Align)
	ns:RegisterEvent("PLAYER_ENTERING_WORLD", function() C_Timer.After(0.5, Align) end)
	-- the game may give the map back its own size
	Minimap:HookScript("OnSizeChanged", function() ns:Defer("miniAlign", Align, 0.1) end)
	if MinimapCluster then
		MinimapCluster:HookScript("OnSizeChanged", function() ns:Defer("miniAlign", Align, 0.1) end)
		-- Edit Mode settings of the minimap (size, icon scale, header)
		if MinimapCluster.UpdateSystemSetting then
			hooksecurefunc(MinimapCluster, "UpdateSystemSetting", function() ns:Defer("miniAlign", Align, 0.1) end)
		end
		-- Edit Mode's minimap size scales the container
		if MinimapCluster.MinimapContainer then
			hooksecurefunc(MinimapCluster.MinimapContainer, "SetScale", function() ns:Defer("miniAlign", Align, 0.1) end)
		end
		if MinimapCluster.SetHeaderUnderneath then
			hooksecurefunc(MinimapCluster, "SetHeaderUnderneath", function() ns:Defer("miniAlign", Align, 0.1) end)
		end
	end
end)
