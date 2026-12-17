--[[
	ForeverUI - the minimap buttons and the entry in the game's addon menu

	Three buttons, one per job, as the old addons had them (phase 2 had folded them into one
	that opened the group finder; the user wanted each back where it was):

		ForeverUIMinimapButton      click: the options  ·  right-click: a menu with every window
		ForeverGroupsMinimapButton  click: the group finder  ·  right-click: its options;
		                            the unread whispers in gold (the group finder's option)
		ForeverHubMinimapButton     click: the error window  ·  right-click: its options;
		                            the errors of this session in red

	Each one is dragged around a round minimap and hidden on Options > General; the Map part's
	square minimap puts them in its corners (Map/Minimap/Buttons.lua) and they stay put there.
	The game's addon menu has one entry: click the options, right-click the menu.

	Saved {hide, angle}: F.saved.launcher (the options), F.Groups.db.minimap (the group
	finder's, from ForeverGroups) and F.Hub.db.minimap (the errors', from ForeverHub).
--]]

local _, F = ...
local T = F.Theme
local L = F.L

local Launcher = {}
F.Launcher = Launcher

BINDING_HEADER_FOREVERUI = "ForeverUI" -- (Bindings.xml: every key binding of ForeverUI)
BINDING_NAME_FOREVERUI_OPTIONS = L.BINDING_OPTIONS

local buttons = {} -- key -> button (once created)
local specs = {} -- key -> what the button is (filled at login, when the saved data exists)
local ORDER = {"options", "groups", "errors"}


--[[ What the buttons reach ]]--

local function ErrorsActive()
	local hub = F.Hub
	return hub and hub.Errors and hub.ErrorWindow and hub:IsModuleActive("errors") or false
end

local function ErrorCount()
	return ErrorsActive() and F.Hub.Errors:CountSession() or 0
end

local function UnreadCount()
	local groups = F.Groups
	if not (groups and groups.db and groups.db.unreadCounter and groups.Whispers) then return 0 end
	return groups.Whispers.unread or 0
end

local function ToggleOptions()
	F.Settings:Toggle()
end

local function ToggleGroups()
	if F.Groups and F.Groups.ToggleWindow then
		F.Groups:ToggleWindow()
	else
		F:OpenOptions("groups")
	end
end

local function ToggleErrors()
	if ErrorsActive() then
		F.Hub.ErrorWindow:Toggle()
	else
		F:OpenOptions("windows") -- the error catcher is off: where it is turned on
	end
end

local function WithCount(text, count)
	return count > 0 and (text .. "  " .. T.Paint("accent", "(" .. count .. ")")) or text
end

local function Menu(owner)
	if not (MenuUtil and MenuUtil.CreateContextMenu) then
		F:OpenOptions()
		return
	end
	local hub = F.Hub
	MenuUtil.CreateContextMenu(owner or UIParent, function(_, root)
		root:CreateTitle(F.title)
		root:CreateButton(L.MENU_SETTINGS, function() F:OpenOptions() end)
		root:CreateButton(WithCount(L.MENU_GROUPS, UnreadCount()), ToggleGroups)
		if ErrorsActive() then
			root:CreateButton(WithCount(L.MENU_ERRORS, ErrorCount()), function() hub.ErrorWindow:Toggle() end)
		end
		root:CreateDivider()
		if hub.GlowWindow and hub:IsModuleActive("sparkles") then
			root:CreateButton(L.MENU_GLOW, function() hub.GlowWindow:Open() end)
		end
		if hub.Restock then
			root:CreateButton(L.MENU_RESTOCK, function() hub.Restock:Open() end)
		end
		if hub.Characters then
			root:CreateButton(L.MENU_CHARS, function() hub.Characters:Open() end)
		end
		-- (the character window's pages of the map: Blizzard/CharacterPages.lua)
		local map = F.Map
		if map and map.DungeonTracker then
			root:CreateButton(L.MENU_RUNS, function() map.DungeonTracker:OpenHistory() end)
		end
		if map and map.Gathering then
			root:CreateButton(L.MENU_GATHER, function() map.Gathering:Open() end)
		end
		if hub.Encounters then
			root:CreateButton(L.MENU_PVP, function() hub.Encounters:Open() end)
		end
		if owner and owner == buttons.options and owner:IsShown() then
			root:CreateDivider()
			root:CreateButton(L.MENU_HIDE, function()
				Launcher:SetShown("options", false)
				F:Print(L.LAUNCHER_HIDDEN)
			end)
		end
	end)
end


--[[ Tooltips ]]--

-- a tooltip line in a theme colour (T.RGBA's alpha would land in AddLine's wrap argument)
local function Line(text, token)
	local r, g, b = T.RGBA(token)
	GameTooltip:AddLine(text, r, g, b)
end

local function OptionsStatus()
	Line(F.version, "textMuted")
end

local function GroupsStatus()
	local unread = UnreadCount()
	if unread > 0 then
		Line(F.Groups.L.UNREAD_WHISPERS:format(unread), "gold")
	end
end

local function ErrorsStatus()
	if not ErrorsActive() then
		Line(L.ERRORS_OFF, "textMuted")
		return
	end
	local count = ErrorCount()
	Line(F.Hub:Plural("ERRORS_COUNT", count), count > 0 and "danger" or "textMuted")
end

local function Tooltip(owner, spec, hint, anchor)
	GameTooltip:SetOwner(owner, anchor or "ANCHOR_LEFT")
	Line(spec.title(), "gold")
	spec.status()
	GameTooltip:AddLine(" ")
	GameTooltip:AddLine(hint, 0.7, 0.7, 0.7, true)
	GameTooltip:Show()
end


--[[ A minimap button ]]--

local function Position(button)
	local spec = button.fuiSpec
	local angle = math.rad(spec.saved().angle or spec.angle)
	local x, y = math.cos(angle), math.sin(angle)
	local shape = GetMinimapShape and GetMinimapShape() or "ROUND"
	if shape == "SQUARE" then
		-- out to the corners of a square minimap (the Map part's own square adopts the button
		-- and puts it in a corner instead)
		x = math.max(-1, math.min(1, x * 1.414))
		y = math.max(-1, math.min(1, y * 1.414))
	end
	button:ClearAllPoints()
	button:SetPoint("CENTER", Minimap, "CENTER", x * (Minimap:GetWidth() / 2 + 5), y * (Minimap:GetHeight() / 2 + 5))
end

local function OnDragUpdate(button)
	local mx, my = Minimap:GetCenter()
	local px, py = GetCursorPosition()
	local scale = Minimap:GetEffectiveScale()
	button.fuiSpec.saved().angle = math.deg(math.atan2(py / scale - my, px / scale - mx)) % 360
	Position(button)
end

local function ShowCount(button, count)
	if not (button and button.Count) then return end
	button.Count:SetText(count > 0 and (count > 99 and "99+" or count) or "")
end

function Launcher:Refresh()
	ShowCount(buttons.groups, UnreadCount())
	ShowCount(buttons.errors, ErrorCount())
end

local function Create(key)
	local spec = specs[key]
	local button = CreateFrame("Button", spec.name, Minimap)
	button.fuiSpec = spec
	button:SetSize(31, 31)
	button:SetFrameStrata("MEDIUM")
	button:SetFrameLevel(8)
	button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	button:RegisterForDrag("LeftButton")
	button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

	local background = button:CreateTexture(nil, "BACKGROUND")
	background:SetSize(20, 20)
	background:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
	background:SetPoint("TOPLEFT", 7, -5)
	local icon = button:CreateTexture(nil, "ARTWORK")
	icon:SetSize(20, 20)
	icon:SetTexture(spec.icon)
	icon:SetPoint("TOPLEFT", 6, -5)
	button.Icon = icon
	-- the addon's own painted art (a thin margin of its own): the Map's square minimap does
	-- not crop it like a game icon
	button.paintedIcon = true
	local border = button:CreateTexture(nil, "OVERLAY")
	border:SetSize(53, 53)
	border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
	border:SetPoint("TOPLEFT")

	if spec.count then
		local count = T.Text(button, "Number") -- (as the square minimap's corner button: Map/Minimap/Buttons.lua)
		count:SetPoint("BOTTOMRIGHT", -3, 4)
		count:SetTextColor(T.RGBA(spec.count))
		button.Count = count
	end

	button:SetScript("OnClick", function(self, mouse)
		if mouse == "RightButton" then spec.rightClick(self) else spec.click(self) end
	end)
	button:SetScript("OnEnter", function(self) Tooltip(self, spec, spec.hint) end)
	button:SetScript("OnLeave", GameTooltip_Hide)
	button:SetScript("OnDragStart", function(self)
		self:LockHighlight()
		self:SetScript("OnUpdate", OnDragUpdate)
		GameTooltip:Hide()
	end)
	button:SetScript("OnDragStop", function(self)
		self:UnlockHighlight()
		self:SetScript("OnUpdate", nil)
	end)
	-- a little darker while held (the muted grey over the icon), untinted again on release
	button:SetScript("OnMouseDown", function() icon:SetVertexColor(T.RGBA("textMuted")) end)
	button:SetScript("OnMouseUp", function() icon:SetVertexColor(1, 1, 1) end)

	buttons[key] = button
	Position(button) -- (again once every part has logged in: Launcher:AfterLogin)
	Launcher:Refresh()
	return button
end

-- The Map part's square minimap lays its corners out again (a button made or hidden later).
local function Relayout()
	local map = F.Map
	local square = map and map.MinimapState
	if square and square.PlaceCorners and map.db and map.db.miniSquare then
		F:NextFrame("launcher-corners", function() F.Call(square.PlaceCorners) end)
	end
end

-- key: "options", "groups" or "errors"
function Launcher:SetShown(key, shown)
	local spec = specs[key]
	if not spec then return end
	spec.saved().hide = not shown
	local button = buttons[key]
	if shown and not button then button = Create(key) end
	if button then button:SetShown(shown) end
	Relayout()
	if F.Settings.RefreshShown then F.Settings:RefreshShown() end
end

function Launcher:IsShown(key)
	local button = buttons[key or "options"]
	return button ~= nil and button:IsShown()
end


--[[ The game's addon menu (AddonCompartmentFunc in the TOC) ]]--

function ForeverUI_OnCompartmentClick(_, mouse, menuButton)
	if mouse == "RightButton" then
		-- that menu closes after this click, so ours opens a frame later instead of
		-- closing with it
		C_Timer.After(0, function() Menu(menuButton) end)
	else
		ToggleOptions()
	end
end

-- the addon menu's entry stands for the whole addon: the counts of the other two buttons too
local compartmentSpec = {
	title = function() return F.title end,
	status = function()
		OptionsStatus()
		if ErrorsActive() then ErrorsStatus() end
		GroupsStatus()
	end,
}

function ForeverUI_OnCompartmentEnter(_, frame)
	Tooltip(frame, compartmentSpec, L.COMPARTMENT_HINT)
end

function ForeverUI_OnCompartmentLeave()
	GameTooltip:Hide()
end


--[[ The chat's sidebar (Hub/ChatSidebar.lua): the options button lives there ]]--

function Launcher:ToggleOptions()
	ToggleOptions()
end

-- the menu with every window, under owner (right-click)
function Launcher:OpenMenu(owner)
	Menu(owner)
end

-- the options button's tooltip (no "drag": that button stays in its column)
local sidebarSpec = {title = function() return F.title end, status = OptionsStatus}
function Launcher:OptionsTooltip(owner, anchor)
	Tooltip(owner, sidebarSpec, L.COMPARTMENT_HINT, anchor)
end

-- the chat's sidebar is on (it has the options button)
local function OnSidebar()
	local hub = F.Hub
	return hub and hub.db and hub.db.chat and hub.db.chat.sidebar and true or false
end


--[[ Start ]]--

-- Once every part has logged in (Core/Finish.lua, the last PLAYER_LOGIN handler): the buttons
-- placed again (the Map part may have made the minimap square) and the counts followed (the
-- error catcher and the whisper log have started).
function Launcher:AfterLogin()
	for _, button in pairs(buttons) do Position(button) end
	local hub, groups = F.Hub, F.Groups
	if hub and hub.Errors and hub.Errors.IsActive and hub.Errors:IsActive() then
		hub.Errors:RegisterListener(function() F:NextFrame("launcher-count", function() Launcher:Refresh() end) end)
	end
	if groups then
		for _, message in ipairs({"WhisperReceived", "WhispersRead", "WhispersChanged"}) do
			groups:On(message, function() Launcher:Refresh() end)
		end
	end
	Launcher:Refresh()
end

-- db.minimap of the group finder or the Hub, made whole
local function Saved(db, angle)
	if type(db.minimap) ~= "table" then db.minimap = {} end
	local saved = db.minimap
	if type(saved.angle) ~= "number" then saved.angle = angle end
	return saved
end

F:RegisterEventOnce("PLAYER_LOGIN", function()
	local hub, groups = F.Hub, F.Groups
	local firstTime = type(F.saved.launcher) ~= "table"
	if firstTime then
		F.saved.launcher = {hide = false, angle = 180}
	end
	local launcher = F.saved.launcher
	-- phase 2 gave the options button the error button's place and folded the error and the
	-- group buttons into it (their "hide" left as it was): once, those two come back as the
	-- one button was (hidden if the player had hidden it), and the options button moves aside
	-- on a round minimap when it sits on the error button
	if not launcher.split then
		launcher.split = true
		if not firstTime then
			local errors = Saved(hub.db, 205)
			errors.hide = launcher.hide and true or false
			Saved(groups.db, 225).hide = errors.hide
			local apart = math.abs((launcher.angle or 205) - errors.angle) % 360
			if math.min(apart, 360 - apart) < 25 then launcher.angle = (errors.angle + 335) % 360 end
		end
	end
	-- the chat's sidebar has an options button (Hub/ChatSidebar.lua): once, the minimap's comes
	-- hidden then (a new install too); Options > General and /foui minimap show it again
	if not launcher.sidebar and OnSidebar() then
		launcher.sidebar = true
		launcher.hide = true
	end

	specs.options = {
		name = "ForeverUIMinimapButton", icon = F.media .. "Hub\\Media\\icon", angle = 180,
		saved = function() return F.saved.launcher end,
		title = function() return F.title end, status = OptionsStatus, hint = L.LAUNCHER_HINT,
		click = ToggleOptions, rightClick = Menu,
	}
	specs.groups = {
		name = "ForeverGroupsMinimapButton", icon = F.media .. "Groups\\Media\\icon", angle = 225, count = "gold",
		saved = function() return Saved(groups.db, 225) end,
		title = function() return L.MENU_GROUPS end, status = GroupsStatus, hint = L.GROUPS_BUTTON_HINT,
		click = ToggleGroups, rightClick = function() F:OpenOptions("groups") end,
	}
	specs.errors = {
		name = "ForeverHubMinimapButton", icon = F.media .. "Hub\\Media\\bug", angle = 205, count = "danger",
		saved = function() return Saved(hub.db, 205) end,
		title = function() return L.MENU_ERRORS end, status = ErrorsStatus, hint = L.ERRORS_BUTTON_HINT,
		click = ToggleErrors, rightClick = function() F:OpenOptions("windows") end,
	}
	for _, key in ipairs(ORDER) do
		if not specs[key].saved().hide then Create(key) end
	end


	F:RegisterCommand("minimap", function()
		-- the three together: shown when any is hidden, else hidden
		local anyHidden = false
		for _, key in ipairs(ORDER) do
			if specs[key].saved().hide then anyHidden = true end
		end
		for _, key in ipairs(ORDER) do Launcher:SetShown(key, anyHidden) end
	end, L.CMD_MINIMAP)
end)
