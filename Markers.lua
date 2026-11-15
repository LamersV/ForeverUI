--[[
	ForeverMap: markers of your own on the world map, with an icon and an optional name.

	The game's map pin is a single waypoint; these are as many as you want, kept for every
	character of the account. They show on the world map (and on the continent above) and on
	the minimap, like the other pins: left-click sets the game's waypoint on one.

	Placing: the markers button by the zoom buttons opens the icons; pick one and click the map
	(Shift+click places several). Right-click a marker to rename it, change its icon or remove it.
--]]

local _, ns = ...
local L = ns.L
local Pins = ns.Pins

local Markers = {}
ns.Markers = Markers

local CONTINENT = Enum and Enum.UIMapType and Enum.UIMapType.Continent or 2
-- our own painted icons (tools\import_icon_sheets.py)
local MEDIA = "Interface\\AddOns\\ForeverMap\\Media\\Markers\\"

-- Kept by number in the saved markers: the list may grow, never reorder. The first eight
-- are the raid markers' (named by the game).
Markers.ICONS = {
	{MEDIA .. "star.tga"}, {MEDIA .. "circle.tga"}, {MEDIA .. "diamond.tga"}, {MEDIA .. "triangle.tga"},
	{MEDIA .. "moon.tga"}, {MEDIA .. "square.tga"}, {MEDIA .. "cross.tga"}, {MEDIA .. "skull.tga"},
	{MEDIA .. "chest.tga", "MARKER_CHEST"},
	{MEDIA .. "herb.tga", "MARKER_HERB"},
	{MEDIA .. "ore.tga", "MARKER_ORE"},
	{MEDIA .. "fish.tga", "MARKER_FISH"},
	{MEDIA .. "map.tga", "MARKER_MAP"},
	{MEDIA .. "sword.tga", "MARKER_FIGHT"},
	{MEDIA .. "note.tga", "MARKER_NOTE"},
	{MEDIA .. "question.tga", "MARKER_QUESTION"},
}

local function IconFile(index)
	local icon = Markers.ICONS[index] or Markers.ICONS[1]
	return icon[1]
end

local function IconName(index)
	local icon = Markers.ICONS[index]
	if not icon then return "" end
	if icon[2] then return L[icon[2]] end
	return _G["RAID_TARGET_" .. index] or ""
end

local function Inline(index, size)
	return ("|T%s:%d|t"):format(IconFile(index), size or 16)
end

local function Changed()
	Pins:MarkDirty()
end


--[[ Pins ]]--

-- replaces the pins' usual hint (right-click goes back); its right-click menu works on the
-- game's map too (the usual right-click only on our own map: Pins.lua)
local Provider = {hint = L.MARKER_HINT, hintAnyMap = true}

function Provider:IsEnabled()
	return ns.db.markersShown
end

function Provider:Collect(mapID, info, add)
	local continent = info.mapType == CONTINENT
	for _, marker in ipairs(ns.db.markers) do
		local x, y
		if marker.m == mapID then
			x, y = marker.x, marker.y
		elseif continent then
			local rect = ns.ChildRect(marker.m, mapID)
			if rect then
				x = rect[1] + marker.x * (rect[2] - rect[1])
				y = rect[3] + marker.y * (rect[4] - rect[3])
			end
		end
		if x then
			add({marker = marker, x = x, y = y, wmap = marker.m, wx = marker.x, wy = marker.y,
				icon = IconFile(marker.i), level = 5})
		end
	end
end

function Provider:Tooltip(_, list)
	for i, entry in ipairs(list) do
		local marker = entry.marker
		if i > 1 then GameTooltip:AddLine(" ") end
		local name = marker.n and marker.n ~= "" and marker.n or IconName(marker.i)
		GameTooltip:AddLine(Inline(marker.i) .. " " .. (name ~= "" and name or L.MARKER), 1, 0.82, 0)
		GameTooltip:AddLine(("%s  %.1f, %.1f"):format(ns.MapName(marker.m) or "", marker.x * 100, marker.y * 100), 1, 1, 1)
	end
end

local menuMarker -- what the menu acts on

local function Remove(marker)
	for index, item in ipairs(ns.db.markers) do
		if item == marker then
			table.remove(ns.db.markers, index)
			break
		end
	end
	Changed()
end

function Provider:OnClick(pin, button, entry)
	if button ~= "RightButton" then return false end -- left: the waypoint, as on every pin
	local marker = entry.marker
	if not (MenuUtil and MenuUtil.CreateContextMenu) then
		Remove(marker)
		return true
	end
	menuMarker = marker
	MenuUtil.CreateContextMenu(pin, function(_, root)
		root:CreateTitle(marker.n and marker.n ~= "" and marker.n or L.MARKER)
		root:CreateButton(L.MARKER_RENAME, function() Markers:Rename(menuMarker) end)
		local icons = root:CreateButton(L.MARKER_ICON)
		for index in ipairs(Markers.ICONS) do
			icons:CreateButton(Inline(index) .. " " .. IconName(index), function()
				menuMarker.i = index
				Changed()
			end)
		end
		root:CreateButton("|cffff6060" .. L.MARKER_REMOVE .. "|r", function() Remove(menuMarker) end)
	end)
	return true
end

Pins:Register(Provider)

function Markers:RemoveAll()
	wipe(ns.db.markers)
	Changed()
end

function Markers:Count()
	return #ns.db.markers
end


--[[ Name box ]]--

local nameBox

local function CreateNameBox()
	local box = CreateFrame("Frame", nil, WorldMapFrame, "BackdropTemplate")
	box:SetSize(300, 74)
	box:SetPoint("CENTER", WorldMapFrame.ScrollContainer, "CENTER")
	box:SetFrameLevel(math.min(WorldMapFrame.ScrollContainer:GetFrameLevel() + 9600, 9995))
	box:SetBackdrop({
		bgFile = "Interface\\Buttons\\WHITE8x8",
		edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
		edgeSize = 12, insets = {left = 3, right = 3, top = 3, bottom = 3},
	})
	box:SetBackdropColor(0, 0, 0, 0.85)
	box:SetBackdropBorderColor(0.8, 0.65, 0.25, 0.9)
	box:EnableMouse(true)
	box.Title = box:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	box.Title:SetPoint("TOP", 0, -10)
	box.Edit = CreateFrame("EditBox", nil, box, "InputBoxTemplate")
	box.Edit:SetSize(250, 22)
	box.Edit:SetPoint("TOP", box.Title, "BOTTOM", 0, -6)
	box.Edit:SetAutoFocus(false)
	box.Edit:SetMaxLetters(60)
	box.Hint = box:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	box.Hint:SetPoint("TOP", box.Edit, "BOTTOM", 0, -4)
	box.Hint:SetText(L.MARKER_NAME_HINT)
	local function Close()
		box.Edit:ClearFocus()
		box:Hide()
	end
	box.Edit:SetScript("OnEnterPressed", function(self)
		local marker = box.marker
		if marker then
			local text = strtrim(self:GetText() or "")
			marker.n = text ~= "" and text or nil
			Changed()
		end
		Close()
	end)
	box.Edit:SetScript("OnEscapePressed", Close)
	box:SetScript("OnHide", function() box.marker = nil end)
	box:Hide()
	return box
end

function Markers:Rename(marker)
	if not marker then return end
	nameBox = nameBox or CreateNameBox()
	nameBox.marker = marker
	nameBox.Title:SetText(Inline(marker.i, 18) .. " " .. L.MARKER_NAME)
	nameBox.Edit:SetText(marker.n or "")
	nameBox:Show()
	nameBox.Edit:SetFocus()
	nameBox.Edit:HighlightText()
end


--[[ Placing ]]--

local overlay, palette, button
local placing -- icon number while waiting for the click on the map

local function StopPlacing()
	placing = nil
	if overlay then overlay:Hide() end
end

local function Place(keep)
	local mapID = ns.ShownMapID()
	local x, y = ns.MapCursor()
	if not (mapID and x and y and x >= 0 and x <= 1 and y >= 0 and y <= 1) then return end
	-- (only where a waypoint can be set, as its click sets one: not on a continent or the world)
	if not ns:CanWaypoint(mapID) then
		ns:Print(L.WAY_INVALID)
		return
	end
	x, y = math.floor(x * 10000 + 0.5) / 10000, math.floor(y * 10000 + 0.5) / 10000
	local marker = {m = mapID, x = x, y = y, i = placing or 1}
	table.insert(ns.db.markers, marker)
	Changed()
	if not keep then
		StopPlacing()
		Markers:Rename(marker)
	end
end

local function CreateOverlay()
	local sc = WorldMapFrame.ScrollContainer
	overlay = CreateFrame("Button", nil, sc)
	overlay:SetAllPoints(sc)
	-- over the pins, under the zoom buttons (9000) so they still work while placing
	overlay:SetFrameLevel(math.min(sc:GetFrameLevel() + 8900, 9890))
	overlay:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	overlay:SetScript("OnClick", function(_, mouse)
		if mouse == "RightButton" then return StopPlacing() end
		Place(IsShiftKeyDown())
	end)
	overlay.Hint = overlay:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	overlay.Hint:SetPoint("TOP", 0, -10)
	overlay.Hint:SetText(L.MARKER_PLACE_HINT)
	local hintBack = overlay:CreateTexture(nil, "BACKGROUND")
	hintBack:SetColorTexture(0, 0, 0, 0.6)
	hintBack:SetPoint("TOPLEFT", overlay.Hint, "TOPLEFT", -10, 4)
	hintBack:SetPoint("BOTTOMRIGHT", overlay.Hint, "BOTTOMRIGHT", 10, -4)
	-- the chosen icon follows the cursor
	overlay.Icon = overlay:CreateTexture(nil, "OVERLAY")
	overlay.Icon:SetSize(22, 22)
	overlay:SetScript("OnUpdate", function(self)
		local x, y = GetCursorPosition()
		local scale = UIParent:GetEffectiveScale()
		self.Icon:ClearAllPoints()
		self.Icon:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x / scale, y / scale)
		self.Icon:SetShown(self:IsMouseOver())
	end)
	overlay:SetScript("OnHide", function() placing = nil end)
	overlay:Hide()
end

local function StartPlacing(index)
	-- made first: making it hides it, and hiding forgets the icon being placed
	if not overlay then CreateOverlay() end
	placing = index
	overlay.Icon:SetTexture(IconFile(index))
	overlay:Show()
end

local function CreatePalette()
	local columns, size, gap = 4, 26, 4
	palette = CreateFrame("Frame", nil, button, "BackdropTemplate")
	local rows = math.ceil(#Markers.ICONS / columns)
	palette:SetSize(columns * (size + gap) + gap + 8, rows * (size + gap) + gap + 30)
	palette:SetPoint("TOPRIGHT", button, "TOPLEFT", -4, 0)
	palette:SetFrameLevel(button:GetFrameLevel() + 5)
	palette:SetBackdrop({
		bgFile = "Interface\\Buttons\\WHITE8x8",
		edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
		edgeSize = 12, insets = {left = 3, right = 3, top = 3, bottom = 3},
	})
	palette:SetBackdropColor(0, 0, 0, 0.85)
	palette:SetBackdropBorderColor(0.8, 0.65, 0.25, 0.9)
	palette:EnableMouse(true)
	local title = palette:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	title:SetPoint("TOP", 0, -8)
	title:SetText(L.MARKER_PICK)
	for index in ipairs(Markers.ICONS) do
		local icon = CreateFrame("Button", nil, palette)
		icon:SetSize(size, size)
		local column, row = (index - 1) % columns, math.floor((index - 1) / columns)
		icon:SetPoint("TOPLEFT", 4 + gap + column * (size + gap), -24 - row * (size + gap))
		icon:SetNormalTexture(IconFile(index))
		icon:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
		icon:SetScript("OnClick", function()
			palette:Hide()
			StartPlacing(index)
		end)
		icon:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:SetText(IconName(index), 1, 1, 1)
			GameTooltip:Show()
		end)
		icon:SetScript("OnLeave", GameTooltip_Hide)
	end
	palette:Hide()
end

-- The markers button, made by the zoom buttons' rail (MapZoom.lua) with its look.
function Markers:CreateButton(parent, make)
	button = make(parent, 26)
	local icon = button:CreateTexture(nil, "ARTWORK")
	icon:SetPoint("CENTER")
	icon:SetSize(20, 20)
	icon:SetTexture(IconFile(1))
	button:SetScript("OnClick", function()
		if placing then return StopPlacing() end
		if not palette then CreatePalette() end
		palette:SetShown(not palette:IsShown())
	end)
	button:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_LEFT")
		GameTooltip:SetText(L.MARKERS, 1, 1, 1)
		GameTooltip:AddLine(L.MARKERS_TIP, 1, 0.82, 0, true)
		GameTooltip:Show()
	end)
	button:SetScript("OnLeave", GameTooltip_Hide)
	button:SetScript("OnHide", function()
		if palette then palette:Hide() end
		StopPlacing()
	end)
	return button
end
