--[[
	ForeverMap: markers of your own on the world map, with an icon and an optional name.

	The game's map pin is a single waypoint; these are as many as you want, kept for every
	character of the account, or each character its own (the option markersScope). They show on the world map (and on the continent above) and on
	the minimap, like the other pins: left-click sets the game's waypoint on one.

	Placing: the markers button by the zoom buttons opens the icons; pick one and click the map
	(Shift+click places several). Right-click a marker to rename it, change its icon or remove it.

	Look: the name box and the icon palette are small theme windows (Skin.Window), the name is
	typed in the theme's input; the markers button is lit (accent) while choosing or placing.
--]]

local _, F = ...
local ns = F.Map
local L = ns.L
local Pins = ns.Pins
local T = F.Theme
local Skin = T.Skin
local UI = F.UI

local Markers = {}
ns.Markers = Markers

local CONTINENT = Enum and Enum.UIMapType and Enum.UIMapType.Continent or 2
-- our own painted icons (tools\import_icon_sheets.py)
local MEDIA = ns.MEDIA .. "Markers\\"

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

-- The markers in use: the account's (every character sees them) or this character's own, as the
-- option says (markersScope; both lists are kept, switching back shows the other again).
local function List()
	if ns.db.markersScope == "character" then
		if type(ns.char.markers) ~= "table" then ns.char.markers = {} end
		return ns.char.markers
	end
	return ns.db.markers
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
	for _, marker in ipairs(List()) do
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
		local r, g, b = T.RGBA("title")
		GameTooltip:AddLine(Inline(marker.i) .. " " .. (name ~= "" and name or L.MARKER), r, g, b)
		r, g, b = T.RGBA("text")
		GameTooltip:AddLine(("%s  %.1f, %.1f"):format(ns.MapName(marker.m) or "", marker.x * 100, marker.y * 100), r, g, b)
	end
end

local menuMarker -- what the menu acts on

local function Remove(marker)
	for index, item in ipairs(List()) do
		if item == marker then
			table.remove(List(), index)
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
		root:CreateButton(T.Paint("danger", L.MARKER_REMOVE), function() Remove(menuMarker) end)
	end)
	return true
end

Pins:Register(Provider)

function Markers:RemoveAll()
	wipe(List())
	Changed()
end

function Markers:Count()
	return #List()
end


--[[ Name box ]]--

local nameBox

local NAME_W = 340 -- (the medallion at the left of the form)
local TITLE_H = 18 -- the title's line
local HINT_H = 12 -- the small font's line

local function CreateNameBox()
	local pad, gap = T.space.md, T.space.sm
	-- our medallion with the marker's icon (Markers:Rename) in the corner, the form right of it
	local medal = UI.MedallionSize()
	local left = medal + T.space.lg
	local box = CreateFrame("Frame", nil, WorldMapFrame)
	box:SetSize(NAME_W, math.max(medal + pad, pad + TITLE_H + gap + T.size.control + T.space.xs + HINT_H + pad))
	box:SetPoint("CENTER", WorldMapFrame.ScrollContainer, "CENTER")
	box:SetFrameLevel(math.min(WorldMapFrame.ScrollContainer:GetFrameLevel() + 9600, 9995))
	Skin.Window(box)
	box:EnableMouse(true)
	box.Title = UI.Label(box, nil, "Heading")
	box.Title:SetPoint("TOPLEFT", left, -pad)
	box.Title:SetPoint("RIGHT", -pad, 0)
	box.Title:SetJustifyH("LEFT")
	box.Title:SetHeight(TITLE_H)
	-- the theme's input; Enter and Escape are this box's own (set below): clicking away keeps
	-- the box open and saves nothing, as before
	box.Edit = UI.Input(box, {width = NAME_W - left - T.space.lg, maxLetters = 60})
	box.Edit:SetPoint("TOPLEFT", box.Title, "BOTTOMLEFT", 0, -gap)
	box.Hint = UI.Label(box, L.MARKER_NAME_HINT, "Small")
	box.Hint:SetPoint("TOPLEFT", box.Edit, "BOTTOMLEFT", 0, -T.space.xs)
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
	nameBox.Title:SetText(L.MARKER_NAME)
	-- (the icon's path from the addon's folder, as the medallion takes it)
	UI.Medallion(nameBox, IconFile(marker.i):sub(#F.media + 1))
	nameBox.Edit:SetValue(marker.n or "", true)
	nameBox:Show()
	nameBox.Edit:SetFocus()
	nameBox.Edit:HighlightText()
end


--[[ Placing ]]--

local overlay, palette, button
local placing -- icon number while waiting for the click on the map

-- The markers button lit (accent rim, MapZoom.lua) while the palette is open or a marker waits
-- for its click.
local function ShowActive()
	if button and button.SetActive then
		button:SetActive(placing ~= nil or (palette ~= nil and palette:IsShown()))
	end
end

local function StopPlacing()
	placing = nil
	if overlay then overlay:Hide() end
	ShowActive()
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
	table.insert(List(), marker)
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
	-- the hint on a theme card at the top of the map (no mouse: clicks reach the overlay)
	local hintBox = CreateFrame("Frame", nil, overlay)
	hintBox:EnableMouse(false)
	Skin.Box(hintBox, "card")
	overlay.Hint = UI.Label(hintBox, L.MARKER_PLACE_HINT, "Body")
	overlay.Hint:SetPoint("CENTER")
	hintBox:SetSize(math.ceil(overlay.Hint:GetUnboundedStringWidth()) + 2 * T.space.md, T.size.control)
	hintBox:SetPoint("TOP", 0, -T.space.sm)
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
	overlay:SetScript("OnHide", function()
		placing = nil
		ShowActive()
	end)
	overlay:Hide()
end

local function StartPlacing(index)
	-- made first: making it hides it, and hiding forgets the icon being placed
	if not overlay then CreateOverlay() end
	placing = index
	overlay.Icon:SetTexture(IconFile(index))
	overlay:Show()
	ShowActive()
end

-- The icons to pick from, in a small theme window left of the markers button.
local function CreatePalette()
	local columns, size, gap, pad = 4, T.size.control + 2, T.space.xs, T.space.sm
	local inset = 3 -- the icon inside its square
	palette = CreateFrame("Frame", nil, button)
	palette:SetPoint("TOPRIGHT", button, "TOPLEFT", -T.space.xs, 0)
	palette:SetFrameLevel(button:GetFrameLevel() + 5)
	Skin.Window(palette)
	palette:EnableMouse(true)
	local title = UI.Label(palette, L.MARKER_PICK, "Heading")
	title:SetPoint("TOP", 0, -pad)
	local top = pad + 16 + T.space.xs -- (the heading's line)

	local rows = math.ceil(#Markers.ICONS / columns)
	local gridW = columns * size + (columns - 1) * gap
	local width = math.max(gridW, math.ceil(title:GetUnboundedStringWidth())) + 2 * pad
	palette:SetSize(width, top + rows * size + (rows - 1) * gap + pad)
	local left = math.floor((width - gridW) / 2)

	for index in ipairs(Markers.ICONS) do
		local icon = CreateFrame("Button", nil, palette)
		icon:SetSize(size, size)
		local column, row = (index - 1) % columns, math.floor((index - 1) / columns)
		icon:SetPoint("TOPLEFT", left + column * (size + gap), -(top + row * (size + gap)))
		Skin.Box(icon, "ghost")
		UI.Interactive(icon)
		local art = icon:CreateTexture(nil, "ARTWORK")
		art:SetPoint("TOPLEFT", inset, -inset)
		art:SetPoint("BOTTOMRIGHT", -inset, inset)
		art:SetTexture(IconFile(index))
		icon:SetScript("OnClick", function()
			T.Play("click")
			palette:Hide()
			StartPlacing(index)
		end)
		UI.AttachTooltip(icon, IconName(index), "ANCHOR_RIGHT")
	end
	palette:SetScript("OnShow", ShowActive)
	palette:SetScript("OnHide", ShowActive)
	palette:Hide()
end

-- The markers button: its look comes from the zoom buttons' rail (MapZoom.lua), make(parent,
-- onClick); OnEnter/OnLeave stay hooked (its hover state uses them).
function Markers:CreateButton(parent, make)
	button = make(parent, function()
		if placing then return StopPlacing() end
		if not palette then CreatePalette() end
		palette:SetShown(not palette:IsShown())
	end)
	local icon = button:CreateTexture(nil, "ARTWORK")
	icon:SetPoint("CENTER")
	icon:SetSize(20, 20)
	icon:SetTexture(IconFile(1))
	UI.AttachTooltip(button, {L.MARKERS, L.MARKERS_TIP}, "ANCHOR_LEFT")
	button:SetScript("OnHide", function()
		if palette then palette:Hide() end
		StopPlacing()
	end)
	return button
end
