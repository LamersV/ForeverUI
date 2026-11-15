--[[
	ForeverMap: the minimap's buttons (see Core.lua).

	The addon buttons' drawer (other addons' minimap buttons hidden, reached from the
	game's addon menu through our corner button), the corner slots and the buttons of
	the game or of other addons adopted into them (ForeverUI's launcher in the top right
	corner), and the square buttons of the bar and corners in the design system's look.
--]]

local _, F = ...
local ns = F.Map
local L = ns.L
local MiniMap = ns.Minimap
local S = ns.MinimapState
local T = F.Theme
local Skin = T.Skin
local UI = F.UI

local ShowTip, UniformLook = S.ShowTip, S.UniformLook
local ICON_INSET, MINIMAP_MEDIA = S.ICON_INSET, S.MEDIA


--[[ Addon buttons: hidden, reached from the game's addon menu ]]--

local BLIZZARD_NAMES = {
	MinimapZoomIn = true, MinimapZoomOut = true, MinimapZoneTextButton = true, GameTimeFrame = true,
	TimeManagerClockButton = true, QueueStatusButton = true, QueueStatusMinimapButton = true,
	ExpansionLandingPageMinimapButton = true, GarrisonLandingPageMinimapButton = true,
	AddonCompartmentFrame = true, MinimapBackdrop = true, MinimapCluster = true, HybridMinimap = true,
	MinimapToggleButton = true, LFGMinimapFrame = true,
	-- ForeverUI's own buttons stay in sight, in the corners (S.PlaceCorners)
	ForeverUIMinimapButton = true, ForeverHubMinimapButton = true, ForeverGroupsMinimapButton = true,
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
	handle = CreateFrame("Button", nil, Minimap)
	handle:SetSize(24, 24)
	S.SkinBox(handle)
	handle:SetPoint("CENTER", Minimap, "BOTTOMRIGHT", -25, 25)
	handle:SetFrameLevel(Minimap:GetFrameLevel() + 8)
	handle:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	local icon = handle:CreateTexture(nil, "ARTWORK")
	icon:SetTexture(MINIMAP_MEDIA .. "addons") -- gears: settings and addons
	handle.Icon = icon
	UniformLook(handle, icon)
	handle.Count = T.Text(handle, "Number")
	handle.Count:SetPoint("BOTTOMRIGHT", -1, 2)
	local onMouseDown, onClick = S.MenuToggle(OpenCompartment, function()
		local compartment = AddonCompartmentFrame
		return compartment and compartment.IsMenuOpen and compartment:IsMenuOpen() or false
	end, function()
		local compartment = AddonCompartmentFrame
		if compartment and compartment.CloseMenu then
			pcall(compartment.CloseMenu, compartment)
		end
		S.CloseAllMenus()
	end)
	handle:SetScript("OnMouseDown", onMouseDown)
	handle:SetScript("OnClick", onClick)
	handle:SetScript("OnEnter", function(self)
		ShowTip(self, L.MINI_BUTTONS, L.MINI_BUTTONS_HINT:format(self.count or 0))
	end)
	handle:SetScript("OnLeave", GameTooltip_Hide)
	UI.Interactive(handle) -- (after the scripts: it hooks them)
	S.handle = handle
end

function S.SetupDrawer()
	-- without the game's addon menu the buttons stay on the minimap
	if not ns.db.miniButtons or not AddonCompartmentFrame then return end
	holder = CreateFrame("Frame")
	holder:Hide()

	CreateHandle()
	if ns.db.miniClutter then
		S.AddHover(handle)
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


--[[ Square buttons of the bar and corners ]]--

-- One of our painted icons filling a square button, as on the other corner buttons.
function S.ButtonIcon(button, texture)
	local icon = button:CreateTexture(nil, "ARTWORK")
	icon:SetPoint("TOPLEFT", ICON_INSET, -ICON_INSET)
	icon:SetPoint("BOTTOMRIGHT", -ICON_INSET, ICON_INSET)
	icon:SetTexture(texture)
	return icon
end

-- A square button of the bar or of a corner (on parent), in the look of the corner buttons.
-- onMouseDown: its OnMouseDown script, when it has one.
function S.BarButton(parent, onClick, onEnter, onMouseDown)
	local button = CreateFrame("Button", nil, parent)
	S.SkinBox(button)
	button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	button:SetScript("OnClick", onClick)
	button:SetScript("OnEnter", onEnter)
	button:SetScript("OnLeave", GameTooltip_Hide)
	if onMouseDown then
		button:SetScript("OnMouseDown", onMouseDown)
	end
	UI.Interactive(button) -- (after the scripts: it hooks them)
	return button
end


--[[ Corners of the square ]]--

-- A square button in each corner of the map (tracking with mail under it, the launcher,
-- the addons) and the game's coordinates at the bottom center.
--
-- The corner buttons keep one size on screen whatever the map's size; Edit Mode's
-- "Icon scale" changes them, and the map's pins too.

local SLOT, EDGE = 34, 2 -- corner button; gap to the border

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

-- Anchors frame's center at a corner, whatever its scale; below: that many slots further
-- in from the corner, down a top corner or up a bottom one.
local function ToCorner(frame, sx, sy, below)
	local x, y = CornerOffset(sx, sy)
	y = y - sy * (below or 0) * (slotSize + 2)
	local ratio = Minimap:GetEffectiveScale() / frame:GetEffectiveScale()
	frame:ClearAllPoints()
	frame:SetPoint("CENTER", Minimap, "CENTER", x * ratio, y * ratio)
end

local slots = {}

local function Slot(key, sx, sy, below)
	local slot = slots[key]
	if not slot then
		slot = CreateFrame("Frame", nil, Minimap)
		S.SkinBox(slot)
		slot:SetFrameLevel(Minimap:GetFrameLevel() + 6)
		slots[key] = slot
		S.ours[slot] = true
		-- in sight only with the mouse over the minimap, by option (as the game's buttons were)
		if ns.db.miniClutter then S.AddHover(slot) end
	end
	slot:SetSize(slotSize, slotSize)
	ToCorner(slot, sx, sy, below)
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
function S.Adopt(frame, home, size, round)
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

-- A round minimap button of our addons (the launcher) made square: the round background
-- goes, the icon takes the common look, and the slot is only drawn while the button is
-- shown; the slot's box shows the hover. crop: a square game icon.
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
	-- (our launcher, not a game frame: its slot lights up under the mouse like our buttons)
	button:HookScript("OnEnter", function() Skin.SetState(slot, "hover") end)
	button:HookScript("OnLeave", function() Skin.SetState(slot, "normal") end)
end

-- The new-mail icon (MiniMapMailIcon: the mail frame's MailIcon, shown / hidden by the game)
-- in our painted envelope (Media/Tabs/mail_inbox): the game's held at alpha 0, ours shown with
-- it. A texture of ours on the game's mail frame; nothing of the game's moved or scripted.
local MAIL_ICON = 26
local mailIcon
local function HoldHidden(texture, alpha)
	if alpha ~= 0 then texture:SetAlpha(0) end
end
local function SyncMailIcon()
	if mailIcon then mailIcon:SetShown(_G.MiniMapMailIcon:IsShown()) end
end
local function DressMailIcon()
	local game = _G.MiniMapMailIcon
	if mailIcon or not (game and game.GetParent and game:GetParent()) then return end
	mailIcon = game:GetParent():CreateTexture(nil, "ARTWORK", nil, 1)
	mailIcon:SetTexture(F.media .. "Media\\Tabs\\mail_inbox")
	mailIcon:SetSize(MAIL_ICON, MAIL_ICON)
	mailIcon:SetPoint("CENTER", game:GetParent(), "CENTER")
	game:SetAlpha(0)
	hooksecurefunc(game, "SetAlpha", HoldHidden)
	for _, method in ipairs({"Show", "Hide", "SetShown"}) do hooksecurefunc(game, method, SyncMailIcon) end
	SyncMailIcon()
end

function S.PlaceCorners()
	if not mailIcon then pcall(DressMailIcon) end
	local iconScale = IconScale()
	slotSize = SLOT * iconScale * BoxToMap()
	-- tracking in the top left corner; mail and the like just under it
	local below = 0
	local trackingHome = S.trackingHome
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
	-- ForeverUI's buttons (Launcher/Launcher.lua): the options in the top right corner with
	-- the errors under them (or in the corner, the options button hidden), the group finder in
	-- the bottom left corner. paintedIcon: the addon's own painted art (thin margin of its
	-- own), not a game icon to crop.
	local launcher = _G.ForeverUIMinimapButton
	if launcher then
		local slot = Slot("launcher", 1, 1)
		S.Adopt(launcher, slot, 1, true)
		SquareButton(launcher, slot, not launcher.paintedIcon)
	end
	local errors = _G.ForeverHubMinimapButton
	if errors then
		local slot = Slot("errors", 1, 1, (launcher and launcher:IsShown()) and 1 or 0)
		S.Adopt(errors, slot, 1, true)
		SquareButton(errors, slot, not errors.paintedIcon)
	end
	local groups = _G.ForeverGroupsMinimapButton
	if groups then
		local slot = Slot("groups", -1, -1)
		S.Adopt(groups, slot, 1, true)
		SquareButton(groups, slot, not groups.paintedIcon)
	end
	if handle then
		handle:SetSize(slotSize, slotSize)
		UniformLook(handle, handle.Icon)
		ToCorner(handle, 1, -1)
		-- the game's addon menu opens from our button (right-click)
		local compartment = S.blizzard.compartment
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
