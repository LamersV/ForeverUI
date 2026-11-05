--[[
	ForeverMap: the minimap.

	  * square shape with a thin border, and a size of its own
	  * clutter hidden: zoom buttons gone (the mouse wheel zooms); tracking,
	    calendar, clock and the addon menu only while the mouse is over the minimap
	  * addon buttons gathered in one drawer
	  * mouse wheel zoom, back to the widest view after some seconds
	  * right-click: tracking menu
	  * the world map's pins (entrances, boats, flight masters, quest givers) nearby
	  * the name of who pinged the minimap
	  * zone line above it: zone colored by its PvP status, and the coordinates

	Only the minimap's own looks are changed; Blizzard frames are never made
	insecure: textures are faded, frames re-anchored or hooked, never replaced.

	Pins are the expensive part, so: the list is built only when the zone or the
	quests change (world positions computed once), and positions are recomputed
	at most 20 times a second and only when the player moved, turned or zoomed.
--]]

local _, ns = ...
local L = ns.L

local MiniMap = {}
ns.Minimap = MiniMap

local ZONE = Enum.UIMapType and Enum.UIMapType.Zone or 3
local abs, sin, cos, min, max = math.abs, math.sin, math.cos, math.min, math.max
local issecret = ns.issecret

local hiddenParent = CreateFrame("Frame")
hiddenParent:Hide()

local blizzard -- Blizzard's minimap parts that exist in this client

local function FindParts()
	local cluster = MinimapCluster
	blizzard = {
		zoomIn = Minimap.ZoomIn or MinimapZoomIn,
		zoomOut = Minimap.ZoomOut or MinimapZoomOut,
		zone = cluster and cluster.ZoneTextButton or MinimapZoneTextButton,
		borderTop = cluster and cluster.BorderTop or MinimapBorderTop,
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

local function ReloadNotice()
	ns:Print(L.MINI_RELOAD)
end


--[[ Shape and size ]]--

local border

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
	for _, key in ipairs({"compass", "border", "north", "borderTop"}) do
		FadeTextures(blizzard[key])
	end
	if blizzard.worldMap then blizzard.worldMap:SetParent(hiddenParent) end
	if blizzard.toggle then blizzard.toggle:SetParent(hiddenParent) end

	border = CreateFrame("Frame", nil, Minimap, "BackdropTemplate")
	border:SetPoint("TOPLEFT", -1, 1)
	border:SetPoint("BOTTOMRIGHT", 1, -1)
	border:SetBackdrop({edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1})
	border:SetBackdropBorderColor(0, 0, 0, 1)
	border:SetFrameLevel(Minimap:GetFrameLevel() + 1)
end

function MiniMap:ApplyScale()
	Minimap:SetScale(ns.db.miniScale)
	self:UpdatePins(true)
end


--[[ Clutter: shown while the mouse is over the minimap ]]--

local hoverFrames = {}
local hovering = false

local function SetHover(shown)
	hovering = shown
	for _, frame in ipairs(hoverFrames) do
		frame:SetAlpha(shown and 1 or 0)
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
end

-- On the square minimap the buttons go to its corners, over the map.
local function Corner(frame, point, x, y)
	if not frame then return end
	frame:ClearAllPoints()
	frame:SetPoint(point, Minimap, point, x, y)
	frame:SetFrameStrata(Minimap:GetFrameStrata())
	frame:SetFrameLevel(Minimap:GetFrameLevel() + 8)
end

local function PlaceCorners()
	if not (ns.db.miniSquare and ns.db.miniClutter) then return end
	Corner(blizzard.tracking, "TOPLEFT", 2, -2)
	Corner(blizzard.calendar, "TOPRIGHT", -2, -2)
	Corner(blizzard.compartment, "TOPRIGHT", -30, -4)
	Corner(blizzard.clock, "BOTTOMRIGHT", -2, 2)
end

local function ApplyClutter()
	if ns.db.miniWheel then
		-- the mouse wheel zooms instead
		for _, key in ipairs({"zoomIn", "zoomOut"}) do
			if blizzard[key] then blizzard[key]:SetParent(hiddenParent) end
		end
	end
	if not ns.db.miniClutter then return end
	for _, key in ipairs({"tracking", "calendar", "clock", "compartment", "landing"}) do
		AddHover(blizzard[key])
	end
	Minimap:HookScript("OnEnter", HoverEnter)
	Minimap:HookScript("OnLeave", HoverLeave)
	PlaceCorners()
	-- the game places them again when the minimap's header moves
	if MinimapCluster and MinimapCluster.SetHeaderUnderneath then
		hooksecurefunc(MinimapCluster, "SetHeaderUnderneath", PlaceCorners)
	end
	SetHover(false)
end


--[[ Zoom ]]--

local function ResetZoom()
	if Minimap:GetZoom() ~= 0 then
		Minimap:SetZoom(0)
	end
end

local function Wheel(_, delta)
	if not ns.db.miniWheel then return end
	local zoom = Minimap:GetZoom() + (delta > 0 and 1 or -1)
	zoom = max(0, min(Minimap:GetZoomLevels() - 1, zoom))
	Minimap:SetZoom(zoom)
end

local function SetupZoom()
	Minimap:EnableMouseWheel(true)
	if not Minimap:GetScript("OnMouseWheel") then
		Minimap:SetScript("OnMouseWheel", Wheel)
	end
	-- any zoom (wheel, buttons, keys) goes back after the chosen time
	hooksecurefunc(Minimap, "SetZoom", function(_, zoom)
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

local function ShowTrackingMenu()
	if not (C_Minimap and C_Minimap.GetNumTrackingTypes and MenuUtil and MenuUtil.CreateContextMenu) then return end
	MenuUtil.CreateContextMenu(Minimap, function(_, root)
		root:CreateTitle(L.MINI_TRACKING)
		local count = C_Minimap.GetNumTrackingTypes() or 0
		if count == 0 then
			root:CreateTitle(L.MINI_TRACKING_NONE)
		end
		for i = 1, count do
			local name, texture = TrackingInfo(i)
			if name then
				local label = texture and ("|T%s:16:16:0:0|t %s"):format(texture, name) or name
				root:CreateCheckbox(label,
					function() return select(3, TrackingInfo(i)) and true or false end,
					function()
						local ok = pcall(C_Minimap.SetTracking, i, not select(3, TrackingInfo(i)))
						if not ok then ns:Print(L.MINI_TRACKING_FAIL) end
					end)
			end
		end
	end)
end

local function SetupTracking()
	Minimap:HookScript("OnMouseUp", function(_, button)
		if button == "RightButton" and ns.db.miniTracking then
			ShowTrackingMenu()
		end
	end)
end


--[[ Addon buttons drawer ]]--

local BLIZZARD_NAMES = {
	MinimapZoomIn = true, MinimapZoomOut = true, MinimapZoneTextButton = true, GameTimeFrame = true,
	TimeManagerClockButton = true, QueueStatusButton = true, QueueStatusMinimapButton = true,
	ExpansionLandingPageMinimapButton = true, GarrisonLandingPageMinimapButton = true,
	AddonCompartmentFrame = true, MinimapBackdrop = true, MinimapCluster = true, HybridMinimap = true,
	MinimapToggleButton = true, LFGMinimapFrame = true,
}

local drawer, handle
local collected = {} -- button -> true
local order = {} -- buttons, in the order found
local CELL, COLUMNS, PAD = 34, 5, 6

local function IsAddonButton(frame)
	if collected[frame] or frame:GetObjectType() ~= "Button" or frame:IsProtected() then return false end
	local name = frame:GetName()
	if not name or BLIZZARD_NAMES[name] or name:find("^MiniMap") or name:find("Pin") then return false end
	local width, height = frame:GetSize()
	return width >= 20 and width <= 48 and height >= 20 and height <= 48
end

local function Place(button)
	local slot = button.fmapSlot
	if not slot then return end
	button.fmapPlacing = true
	button:ClearAllPoints()
	button:SetPoint("TOPLEFT", drawer, "TOPLEFT", PAD + (slot - 1) % COLUMNS * CELL, -PAD - math.floor((slot - 1) / COLUMNS) * CELL)
	button.fmapPlacing = nil
end

local function Layout()
	local slot = 0
	for _, button in ipairs(order) do
		if button:IsShown() then
			slot = slot + 1
			button.fmapSlot = slot
			Place(button)
		else
			button.fmapSlot = nil
		end
	end
	local columns = min(COLUMNS, max(slot, 1))
	local rows = max(1, math.ceil(slot / COLUMNS))
	drawer:SetSize(PAD * 2 + columns * CELL - 2, PAD * 2 + rows * CELL - 2)
	handle:SetShown(slot > 0)
	handle.count = slot
end

local function Collect()
	if not drawer then return end
	local found = false
	for _, parent in ipairs({Minimap, MinimapBackdrop}) do
		for _, frame in ipairs({parent:GetChildren()}) do
			if IsAddonButton(frame) then
				collected[frame] = true
				order[#order + 1] = frame
				found = true
				frame:SetParent(drawer)
				frame:SetFrameStrata(drawer:GetFrameStrata())
				frame:SetFrameLevel(drawer:GetFrameLevel() + 2)
				pcall(frame.RegisterForDrag, frame) -- no dragging around the minimap edge any more
				hooksecurefunc(frame, "SetPoint", function(self)
					if not self.fmapPlacing then Place(self) end
				end)
				frame:HookScript("OnShow", function() ns:Defer("miniButtons", Layout, 0) end)
				frame:HookScript("OnHide", function() ns:Defer("miniButtons", Layout, 0) end)
			end
		end
	end
	if found then Layout() end
end

local function CloseIfAway()
	if drawer:IsMouseOver() or handle:IsMouseOver() then
		ns:Defer("miniDrawer", CloseIfAway, 1.5)
	else
		drawer:Hide()
	end
end

local function OpenDrawer()
	-- open toward the middle of the screen
	local x = Minimap:GetCenter()
	drawer:ClearAllPoints()
	if x and x * Minimap:GetEffectiveScale() > UIParent:GetWidth() * UIParent:GetEffectiveScale() / 2 then
		drawer:SetPoint("TOPRIGHT", Minimap, "TOPLEFT", -6, 0)
	else
		drawer:SetPoint("TOPLEFT", Minimap, "TOPRIGHT", 6, 0)
	end
	drawer:Show()
	ns:Defer("miniDrawer", CloseIfAway, 3)
end

local function SetupDrawer()
	if not ns.db.miniButtons then return end
	drawer = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
	drawer:SetFrameStrata("HIGH")
	drawer:SetClampedToScreen(true)
	drawer:SetBackdrop({
		bgFile = "Interface\\Buttons\\WHITE8X8",
		edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
		edgeSize = 12,
		insets = {left = 3, right = 3, top = 3, bottom = 3},
	})
	drawer:SetBackdropColor(0.05, 0.05, 0.05, 0.9)
	drawer:SetBackdropBorderColor(0.6, 0.6, 0.6)
	drawer:EnableMouse(true)
	drawer:Hide()
	drawer:SetScript("OnLeave", function() ns:Defer("miniDrawer", CloseIfAway, 1) end)

	handle = CreateFrame("Button", nil, Minimap)
	handle:SetSize(20, 20)
	handle:SetPoint("BOTTOMLEFT", 2, 2)
	handle:SetFrameLevel(Minimap:GetFrameLevel() + 8)
	handle:SetNormalTexture("Interface\\Icons\\INV_Misc_Bag_08")
	handle:GetNormalTexture():SetTexCoord(0.08, 0.92, 0.08, 0.92)
	handle:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
	handle:SetScript("OnClick", function()
		if drawer:IsShown() then drawer:Hide() else OpenDrawer() end
	end)
	handle:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_LEFT")
		GameTooltip:SetText(L.MINI_BUTTONS)
		GameTooltip:AddLine(L.MINI_BUTTONS_HINT:format(self.count or 0), 1, 1, 1, true)
		GameTooltip:Show()
	end)
	handle:SetScript("OnLeave", GameTooltip_Hide)
	handle:Hide()
	if ns.db.miniClutter then
		AddHover(handle)
		handle:SetAlpha(hovering and 1 or 0)
	end

	-- buttons appear as their addons load
	C_Timer.After(1, Collect)
	C_Timer.After(6, Collect)
	ns:RegisterEvent("ADDON_LOADED", function()
		ns:Defer("miniCollect", Collect, 2)
	end)
end


--[[ Pins ]]--

-- Minimap diameter in yards, by zoom level.
local OUTDOOR = {466 + 2 / 3, 400, 333 + 1 / 3, 266 + 2 / 3, 200, 133 + 1 / 3}
local INDOOR = {300, 240, 180, 120, 80, 50}
local PIN_SIZE = 14

local pinLayer, updater
local candidates = {} -- {entry, x, y, continent} with world positions
local pins = {}
local shown = 0
local rotate = false
local last = {}
local vector

local function PinEnter(pin)
	local entry = pin.list[1]
	GameTooltip:SetOwner(pin, "ANCHOR_LEFT")
	entry.provider:Tooltip(pin, pin.list)
	GameTooltip:AddLine(" ")
	GameTooltip:AddLine(L.MINI_PIN_HINT, 0.6, 0.6, 0.6)
	GameTooltip:Show()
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
	pin.Icon = pin:CreateTexture(nil, "ARTWORK")
	pin.Icon:SetAllPoints()
	pin:SetScript("OnEnter", PinEnter)
	pin:SetScript("OnLeave", GameTooltip_Hide)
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
	if not pinLayer or #candidates == 0 then return end
	local px, py, _, instance = UnitPosition("player")
	if not px or issecret(px) or issecret(py) then
		HidePins(1)
		return
	end
	local zoom = Minimap:GetZoom()
	local indoor = IsIndoors and IsIndoors() or false
	local facing = rotate and GetPlayerFacing and GetPlayerFacing() or 0
	if issecret(facing) then facing = 0 end
	if not force and px == last.x and py == last.y and zoom == last.zoom and indoor == last.indoor and facing == last.facing then
		return
	end
	last.x, last.y, last.zoom, last.indoor, last.facing = px, py, zoom, indoor, facing

	local diameter = (indoor and INDOOR or OUTDOOR)[zoom + 1] or OUTDOOR[1]
	local half = Minimap:GetWidth() / 2
	local perYard = half * 2 / diameter
	local limit = half - PIN_SIZE / 2
	local square = ns.db.miniSquare
	local s, c = sin(facing), cos(facing)
	local scale = ns.db.pinScale
	local count = 0
	for i = 1, #candidates do
		local candidate = candidates[i]
		if not candidate.continent or not instance or candidate.continent == instance then
			-- world x grows to the north and world y to the west
			local dx = (py - candidate.y) * perYard
			local dy = (candidate.x - px) * perYard
			if facing ~= 0 then
				dx, dy = dx * c + dy * s, dy * c - dx * s
			end
			local inside
			if square then
				inside = abs(dx) <= limit and abs(dy) <= limit
			else
				inside = dx * dx + dy * dy <= limit * limit
			end
			if inside then
				count = count + 1
				local pin = GetPin(count)
				local entry = candidate.entry
				if pin.icon ~= entry.icon then
					pin.icon = entry.icon
					ns.SetIcon(pin.Icon, entry.icon)
				end
				pin.Icon:SetDesaturated(entry.desaturate and true or false)
				pin.list[1] = entry
				pin:SetScale(scale)
				pin:ClearAllPoints()
				pin:SetPoint("CENTER", Minimap, "CENTER", dx / scale, dy / scale)
				pin:Show()
				if GameTooltip:IsOwned(pin) then PinEnter(pin) end
			end
		end
	end
	if count < shown then
		HidePins(count + 1)
	end
	shown = count
end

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

local function RebuildPins()
	wipe(candidates)
	if not pinLayer then return end
	local info = ns.db.miniPins and ZoneMap()
	if info then
		vector = vector or CreateVector2D(0, 0)
		for _, provider in ipairs(ns.Pins:GetProviders()) do
			if provider:IsEnabled() then
				provider:Collect(info.mapID, info, function(entry)
					entry.provider = provider
					entry.wmap = entry.wmap or info.mapID
					entry.wx, entry.wy = entry.wx or entry.x, entry.wy or entry.y
					vector:SetXY(entry.wx, entry.wy)
					local continent, world = C_Map.GetWorldPosFromMapPos(entry.wmap, vector)
					if world then
						candidates[#candidates + 1] = {entry = entry, x = world.x, y = world.y, continent = continent}
					end
				end)
			end
		end
	end
	updater:SetShown(#candidates > 0)
	if #candidates == 0 then
		HidePins(1)
	else
		MiniMap:UpdatePins(true)
	end
end

function MiniMap:RefreshPins()
	if not pinLayer then return end
	ns:Defer("miniPins", RebuildPins, 0.5) -- quest log events come in bursts
end

local function SetupPins()
	pinLayer = CreateFrame("Frame", nil, Minimap)
	pinLayer:SetAllPoints()
	pinLayer:SetFrameLevel(Minimap:GetFrameLevel() + 4)

	updater = CreateFrame("Frame", nil, pinLayer)
	updater:Hide()
	local elapsed = 0
	updater:SetScript("OnUpdate", function(_, delta)
		elapsed = elapsed + delta
		if elapsed >= 0.05 then
			elapsed = 0
			MiniMap:UpdatePins()
		end
	end)

	rotate = GetCVar("rotateMinimap") == "1"
	ns:RegisterEvent("CVAR_UPDATE", function(_, name)
		if name == "rotateMinimap" or name == "ROTATE_MINIMAP" then
			rotate = GetCVar("rotateMinimap") == "1"
			MiniMap:UpdatePins(true)
		end
	end)
	for _, event in ipairs({"ZONE_CHANGED_NEW_AREA", "PLAYER_ENTERING_WORLD", "ZONE_CHANGED", "ZONE_CHANGED_INDOORS"}) do
		ns:RegisterEvent(event, function() MiniMap:RefreshPins() end)
	end
	ns:On("PinsDirty", function() MiniMap:RefreshPins() end)
	RebuildPins()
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
	local limitX = width / 2 - ping.Text:GetStringWidth() / 2 - 2
	local px = max(-limitX, min(limitX, (x or 0) * width))
	local py = max(-height / 2 + 8, min(height / 2 - 20, (y or 0) * height + 14))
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


--[[ Zone line ]]--

local zoneLine

local PVP_COLORS = {
	sanctuary = {0.41, 0.8, 0.94},
	friendly = {0.1, 1, 0.1},
	hostile = {1, 0.1, 0.1},
	arena = {1, 0.1, 0.1},
	combat = {1, 0.1, 0.1},
	contested = {1, 0.7, 0},
}

local function UpdateZone()
	if not zoneLine then return end
	local text = GetMinimapZoneText() or ""
	local color = PVP_COLORS[(GetZonePVPInfo())] or {1, 0.82, 0}
	zoneLine.Zone:SetText(text)
	zoneLine.Zone:SetTextColor(color[1], color[2], color[3])
end

local function ZoneTooltip(self)
	GameTooltip:SetOwner(self, "ANCHOR_LEFT")
	local zone, subzone = GetRealZoneText(), GetSubZoneText()
	local pvpType, _, faction = GetZonePVPInfo()
	local color = PVP_COLORS[pvpType] or {1, 0.82, 0}
	GameTooltip:SetText(zone or "", color[1], color[2], color[3])
	if subzone and subzone ~= "" and subzone ~= zone then
		GameTooltip:AddLine(subzone, 1, 1, 1)
	end
	local status = pvpType == "sanctuary" and SANCTUARY_TERRITORY
		or pvpType == "arena" and FREE_FOR_ALL_TERRITORY
		or pvpType == "friendly" and faction and FACTION_CONTROLLED_TERRITORY and FACTION_CONTROLLED_TERRITORY:format(faction)
		or pvpType == "hostile" and faction and FACTION_CONTROLLED_TERRITORY and FACTION_CONTROLLED_TERRITORY:format(faction)
		or pvpType == "contested" and CONTESTED_TERRITORY
		or pvpType == "combat" and COMBAT_ZONE
	if status then
		GameTooltip:AddLine(status, color[1], color[2], color[3])
	end
	GameTooltip:AddLine(L.MINI_ZONE_HINT, 0.6, 0.6, 0.6)
	GameTooltip:Show()
end

local function SetupZone()
	if not ns.db.miniZone then return end
	if blizzard.zone then
		blizzard.zone:SetAlpha(0)
		blizzard.zone:EnableMouse(false)
	end
	zoneLine = CreateFrame("Button", nil, Minimap:GetParent() or UIParent)
	zoneLine:SetHeight(18)
	zoneLine:SetPoint("BOTTOMLEFT", Minimap, "TOPLEFT", 0, 3)
	zoneLine:SetPoint("BOTTOMRIGHT", Minimap, "TOPRIGHT", 0, 3)
	zoneLine:SetFrameStrata(Minimap:GetFrameStrata())
	zoneLine:SetFrameLevel(Minimap:GetFrameLevel() + 10)
	local background = zoneLine:CreateTexture(nil, "BACKGROUND")
	background:SetAllPoints()
	background:SetColorTexture(0, 0, 0, 0.55)
	zoneLine.Coords = zoneLine:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	zoneLine.Coords:SetPoint("RIGHT", -4, 0)
	zoneLine.Zone = zoneLine:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	zoneLine.Zone:SetPoint("LEFT", 4, 0)
	zoneLine.Zone:SetPoint("RIGHT", zoneLine.Coords, "LEFT", -4, 0)
	zoneLine.Zone:SetJustifyH("LEFT")
	zoneLine.Zone:SetWordWrap(false)
	zoneLine:RegisterForClicks("LeftButtonUp")
	zoneLine:SetScript("OnClick", function() ToggleWorldMap() end)
	zoneLine:SetScript("OnEnter", ZoneTooltip)
	zoneLine:SetScript("OnLeave", GameTooltip_Hide)
	for _, event in ipairs({"ZONE_CHANGED", "ZONE_CHANGED_INDOORS", "ZONE_CHANGED_NEW_AREA", "PLAYER_ENTERING_WORLD"}) do
		ns:RegisterEvent(event, UpdateZone)
	end
	UpdateZone()
end

-- Where Coords.lua writes the minimap coordinates, when the zone line is on.
function MiniMap:GetCoordsText()
	return zoneLine and zoneLine.Coords
end


--[[ Module ]]--

ns:On("Login", function()
	FindParts()
	pcall(ApplyShape)
	MiniMap:ApplyScale()
	SetupZoom()
	SetupTracking()
	pcall(ApplyClutter)
	SetupDrawer()
	SetupPins()
	SetupPing()
	SetupZone()
end)

-- Options that need the minimap rebuilt.
function MiniMap:NeedsReload()
	ReloadNotice()
end
