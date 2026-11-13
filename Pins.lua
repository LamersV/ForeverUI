--[[
	ForeverMap: pins on the world map.

	Our own buttons on the map canvas, kept at a fixed size on screen. Nothing is
	registered into Blizzard's map (no data provider, no pin pools): the map is
	only hooked, so its code keeps running untainted.

	Providers add entries for the shown map:
	  provider:IsEnabled()
	  provider:Collect(mapID, mapInfo, add)   add(entry)
	  provider:Tooltip(pin, entries)          entries of this pin (a cluster has several)
	  provider:OnClick(pin, button, entry)    optional; return true when handled
	Entry: x, y (on the shown map), icon, [iconSelected] (under the mouse or the
	  waypoint, in place of the ring), [desaturate], [cluster], [level],
	  [wmap, wx, wy] waypoint target (defaults to the shown map and x, y).

	Work happens only while the map is open: a refresh when the map changes,
	a layout (positions, clusters) when it is zoomed or resized.
--]]

local _, ns = ...

local Pins = {}
ns.Pins = Pins

local SIZE = 20
local floor = math.floor

local providers = {}
local entries = {}
local pins = {}
local shownCount = 0
local canvas, baseLevel
local currentMap, dirty = nil, true

-- cluster groups, reused between layouts (zooming lays out every frame)
local groups, groupCount, groupByKey = {}, 0, {}

function Pins:Register(provider)
	providers[#providers + 1] = provider
	provider.index = #providers
end

-- The minimap shows the same providers.
function Pins:GetProviders()
	return providers
end


--[[ Icons ]]--

local atlases = {}

function ns.HasAtlas(name)
	local known = atlases[name]
	if known == nil then
		known = C_Texture.GetAtlasInfo(name) ~= nil
		atlases[name] = known
	end
	return known
end

-- First atlas of the list that exists in this client, else the file.
function ns.PickIcon(file, ...)
	for i = 1, select("#", ...) do
		local atlas = select(i, ...)
		if ns.HasAtlas(atlas) then
			return atlas
		end
	end
	return file
end

local function SetIcon(texture, icon)
	if ns.HasAtlas(icon) then
		texture:SetAtlas(icon)
	else
		texture:SetTexture(icon)
		texture:SetTexCoord(0, 1, 0, 1)
	end
end
ns.SetIcon = SetIcon

-- The icon a pin shows now: the selected look while under the mouse or holding the
-- waypoint, when its entry has one. Shared with the minimap's pins.
function ns.PinArt(pin, entry)
	local icon = entry.icon
	if (pin.hover or pin.tracked) and entry.iconSelected then
		icon = entry.iconSelected
	end
	if pin.icon ~= icon then
		pin.icon = icon
		SetIcon(pin.Icon, icon)
	end
end


--[[ Pin frames ]]--

local function Target(entry)
	return entry.wmap or currentMap, entry.wx or entry.x, entry.wy or entry.y
end

local function OnEnter(pin)
	local list = pin.list
	if not list then return end
	pin.hover = true
	ns.PinArt(pin, list[1])
	GameTooltip:SetOwner(pin, "ANCHOR_RIGHT")
	local provider = list[1].provider
	provider:Tooltip(pin, list)
	GameTooltip:AddLine(" ")
	GameTooltip:AddLine(provider.hint or ns.L.PIN_HINT, 0.6, 0.6, 0.6)
	GameTooltip:Show()
end

local function OnLeave(pin)
	pin.hover = nil
	if pin.list then ns.PinArt(pin, pin.list[1]) end
	if GameTooltip:IsOwned(pin) then
		GameTooltip:Hide()
	end
end

local function OnClick(pin, button)
	local entry = pin.list and pin.list[1]
	if not entry then return end
	if entry.provider.OnClick and entry.provider:OnClick(pin, button, entry) then return end
	if button == "RightButton" then
		if WorldMapFrame.NavigateToParentMap then
			WorldMapFrame:NavigateToParentMap()
		end
		return
	end
	ns:ToggleWaypoint(Target(entry))
end

local function CreatePin()
	local pin = CreateFrame("Button", nil, canvas)
	pin:SetSize(SIZE, SIZE)
	pin:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	pin.Ring = pin:CreateTexture(nil, "BACKGROUND")
	pin.Ring:SetPoint("CENTER")
	pin.Ring:SetSize(SIZE * 1.9, SIZE * 1.9)
	SetIcon(pin.Ring, ns.PickIcon("Interface\\Buttons\\UI-ActionButton-Border", "UI-QuestPoi-OuterGlow", "UI-QuestPoi-InnerGlow"))
	pin.Ring:SetBlendMode("ADD")
	pin.Ring:Hide()
	pin.Icon = pin:CreateTexture(nil, "ARTWORK")
	pin.Icon:SetAllPoints()
	pin.Count = pin:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
	pin.Count:SetPoint("BOTTOMRIGHT", 4, -2)
	pin:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight", "ADD")
	pin:SetScript("OnEnter", OnEnter)
	pin:SetScript("OnLeave", OnLeave)
	pin:SetScript("OnClick", OnClick)
	pin.single = {}
	return pin
end

local function BaseLevel()
	local manager = WorldMapFrame.GetPinFrameLevelsManager and WorldMapFrame:GetPinFrameLevelsManager()
	if manager then
		local ok, level = pcall(manager.GetValidFrameLevel, manager, "PIN_FRAME_LEVEL_FLIGHT_POINT")
		if ok and type(level) == "number" then
			return level
		end
	end
	return canvas:GetFrameLevel() + 100
end


--[[ Layout ]]--

local function AddGroup(key, entry)
	local group = groupByKey[key]
	if not group then
		groupCount = groupCount + 1
		group = groups[groupCount]
		if not group then
			group = {list = {}}
			groups[groupCount] = group
		end
		group.x, group.y, group.n = 0, 0, 0
		wipe(group.list)
		groupByKey[key] = group
	end
	group.n = group.n + 1
	group.x = group.x + (entry.x - group.x) / group.n
	group.y = group.y + (entry.y - group.y) / group.n
	group.list[group.n] = entry
end

local function GetPin(index)
	local pin = pins[index]
	if not pin then
		pin = CreatePin()
		pins[index] = pin
	end
	return pin
end

local function ShowPin(index, list, x, y, count, width, height, scale)
	local pin = GetPin(index)
	local entry = list[1]
	pin.list = list
	ns.PinArt(pin, entry)
	pin.Icon:SetDesaturated(entry.desaturate and true or false)
	pin.Icon:SetVertexColor(1, 1, 1, entry.desaturate and 0.75 or 1)
	pin.Count:SetText(count > 1 and count or "")
	pin:SetFrameLevel(baseLevel + (entry.level or 0))
	pin:SetScale(scale)
	pin:ClearAllPoints()
	pin:SetPoint("CENTER", canvas, "TOPLEFT", x * width / scale, -y * height / scale)
	pin:Show()
	if GameTooltip:IsOwned(pin) then
		OnEnter(pin)
	end
end

function Pins:Layout()
	if not canvas or not WorldMapFrame:IsShown() then return end
	local canvasScale = canvas:GetScale()
	local width, height = canvas:GetSize()
	if not canvasScale or canvasScale <= 0 or width <= 0 or height <= 0 then return end
	local scale = ns.db.pinScale / canvasScale
	-- clusters: entries closer than one pin on screen share a pin
	local cell = SIZE * ns.db.pinScale / canvasScale

	groupCount = 0
	wipe(groupByKey)
	local index = 0
	for i = 1, #entries do
		local entry = entries[i]
		if entry.cluster then
			AddGroup(entry.provider.index * 1e10 + floor(entry.x * width / cell) * 1e5 + floor(entry.y * height / cell), entry)
		else
			index = index + 1
			local single = GetPin(index).single
			single[1] = entry
			ShowPin(index, single, entry.x, entry.y, 1, width, height, scale)
		end
	end
	for i = 1, groupCount do
		local group = groups[i]
		index = index + 1
		ShowPin(index, group.list, group.x, group.y, group.n, width, height, scale)
	end

	for i = index + 1, shownCount do
		pins[i]:Hide()
		pins[i].list = nil
	end
	shownCount = index
	self:UpdateWaypoint()
end

-- Marks the pin(s) holding the current waypoint: their selected icon, else a ring.
function Pins:UpdateWaypoint()
	local wmap, wx, wy = ns:GetWaypoint()
	for i = 1, shownCount do
		local pin = pins[i]
		local tracked = false
		if wmap then
			for _, entry in ipairs(pin.list) do
				local map, x, y = Target(entry)
				if map == wmap and math.abs(x - wx) < 0.002 and math.abs(y - wy) < 0.002 then
					tracked = true
					break
				end
			end
		end
		pin.tracked = tracked
		local entry = pin.list[1]
		ns.PinArt(pin, entry)
		pin.Ring:SetShown(tracked and not entry.iconSelected)
	end
end


--[[ Refresh ]]--

local function Add(entry)
	entries[#entries + 1] = entry
end

function Pins:Refresh()
	if not canvas then return end
	if not WorldMapFrame:IsShown() then
		dirty = true
		return
	end
	dirty = false
	currentMap = WorldMapFrame:GetMapID()
	wipe(entries)
	local info = currentMap and C_Map.GetMapInfo(currentMap)
	if info then
		for _, provider in ipairs(providers) do
			if provider:IsEnabled() then
				local first = #entries + 1
				provider:Collect(currentMap, info, Add)
				for i = first, #entries do
					entries[i].provider = provider
				end
			end
		end
	end
	self:Layout()
end

-- Something a provider shows changed (quest log, level, settings).
function Pins:MarkDirty()
	dirty = true
	ns:Fire("PinsDirty")
	if WorldMapFrame and WorldMapFrame:IsShown() then
		ns:Defer("pins", function() Pins:Refresh() end, 0.2)
	end
end

function Pins:GetMapID()
	return currentMap
end

ns:On("Login", function()
	canvas = WorldMapFrame:GetCanvas()
	baseLevel = BaseLevel()
	hooksecurefunc(WorldMapFrame, "OnMapChanged", function() Pins:Refresh() end)
	if WorldMapFrame.OnCanvasScaleChanged then
		hooksecurefunc(WorldMapFrame, "OnCanvasScaleChanged", function() Pins:Layout() end)
	end
	if WorldMapFrame.OnCanvasSizeChanged then
		hooksecurefunc(WorldMapFrame, "OnCanvasSizeChanged", function() Pins:Layout() end)
	end
	WorldMapFrame:HookScript("OnShow", function()
		if dirty or WorldMapFrame:GetMapID() ~= currentMap then
			Pins:Refresh()
		end
	end)
end)

ns:On("WaypointChanged", function()
	if WorldMapFrame:IsShown() then
		Pins:UpdateWaypoint()
	end
end)
