--[[
	ForeverUI - the launcher: one minimap button and one entry in the game's addon menu (the
	old addons had a button each)

		click         the group finder window
		right-click   a menu with every window of the addon and the options
		shift+click   the options
		drag          around the minimap (the square minimap of the Map part keeps it in its
		              top right corner)

	Two counts on the button: errors of this session (red, top) and unread whispers of the
	group finder (gold, bottom; the group finder's option turns it off).
	F.saved.launcher = {hide, angle}; started from the old error button's place.
--]]

local _, F = ...
local T = F.Theme
local L = F.L

local Launcher = {}
F.Launcher = Launcher

local ICON = F.media .. "Hub\\Media\\icon"
local button, settings

BINDING_NAME_FOREVERUI_OPTIONS = L.BINDING_OPTIONS


--[[ What it reaches ]]--

local function ErrorsActive()
	local hub = F.Hub
	return hub and hub.Errors and hub.ErrorWindow and hub:IsModuleActive("errors") and hub.db.modules.errors ~= false
end

local function ErrorCount()
	return ErrorsActive() and F.Hub.Errors:CountSession() or 0
end

local function UnreadCount()
	local groups = F.Groups
	if not (groups and groups.db and groups.db.unreadCounter and groups.Whispers) then return 0 end
	return groups.Whispers.unread or 0
end

local function ToggleGroups()
	if F.Groups and F.Groups.ToggleWindow then
		F.Groups:ToggleWindow()
	else
		F:OpenOptions()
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
		root:CreateButton(WithCount(L.MENU_GROUPS, UnreadCount()), ToggleGroups)
		if ErrorsActive() then
			root:CreateButton(WithCount(L.MENU_ERRORS, ErrorCount()), function() hub.ErrorWindow:Toggle() end)
		end
		root:CreateButton(L.MENU_SETTINGS, function() F:OpenOptions() end)
		root:CreateDivider()
		if hub.GlowWindow and hub:IsModuleActive("sparkles") then
			root:CreateButton(L.MENU_GLOW, function() hub.GlowWindow:Open() end)
		end
		if hub.Restock then
			root:CreateButton(L.MENU_RESTOCK, function() hub.Restock:Open() end)
		end
		if button and button:IsShown() and owner == button then
			root:CreateDivider()
			root:CreateButton(L.MENU_HIDE, function()
				Launcher:SetShown(false)
				F:Print(L.LAUNCHER_HIDDEN)
			end)
		end
	end)
end

function Launcher:Click(mouse, owner)
	if mouse == "RightButton" then
		if owner ~= button then
			-- from the game's addon menu: that menu closes after this click, so ours opens a
			-- frame later instead of closing with it
			C_Timer.After(0, function() Menu(owner) end)
		else
			Menu(owner)
		end
	elseif IsShiftKeyDown() then
		F:OpenOptions()
	else
		ToggleGroups()
	end
end

function Launcher:Tooltip(owner, hint)
	GameTooltip:SetOwner(owner, "ANCHOR_LEFT")
	GameTooltip:AddLine(F.title .. "  " .. T.Paint("textMuted", F.version))
	if ErrorsActive() then
		local count = ErrorCount()
		local r, g, b = T.RGBA(count > 0 and "danger" or "textMuted")
		GameTooltip:AddLine(F.Hub:Plural("ERRORS_COUNT", count), r, g, b)
	end
	local unread = UnreadCount()
	if unread > 0 then
		local r, g, b = T.RGBA("gold")
		GameTooltip:AddLine(F.Groups.L.UNREAD_WHISPERS:format(unread), r, g, b)
	end
	GameTooltip:AddLine(" ")
	GameTooltip:AddLine(hint, 0.7, 0.7, 0.7, true)
	GameTooltip:Show()
end


--[[ The minimap button ]]--

local function UpdatePosition()
	local angle = math.rad(settings.angle or 205)
	local x, y = math.cos(angle), math.sin(angle)
	local shape = GetMinimapShape and GetMinimapShape() or "ROUND"
	if shape == "SQUARE" then
		-- out to the corners of a square minimap
		x = math.max(-1, math.min(1, x * 1.414))
		y = math.max(-1, math.min(1, y * 1.414))
	end
	button:ClearAllPoints()
	button:SetPoint("CENTER", Minimap, "CENTER", x * (Minimap:GetWidth() / 2 + 5), y * (Minimap:GetHeight() / 2 + 5))
end

local function OnDragUpdate()
	local mx, my = Minimap:GetCenter()
	local px, py = GetCursorPosition()
	local scale = Minimap:GetEffectiveScale()
	settings.angle = math.deg(math.atan2(py / scale - my, px / scale - mx)) % 360
	UpdatePosition()
end

function Launcher:Refresh()
	if not button then return end
	local errors, unread = ErrorCount(), UnreadCount()
	button.Errors:SetText(errors > 0 and (errors > 99 and "99+" or errors) or "")
	button.Unread:SetText(unread > 0 and (unread > 99 and "99+" or unread) or "")
end

local function Create()
	button = CreateFrame("Button", "ForeverUIMinimapButton", Minimap)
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
	icon:SetTexture(ICON)
	icon:SetPoint("TOPLEFT", 6, -5)
	button.Icon = icon
	-- the addon's own painted art (a thin margin of its own): the Map's square minimap does
	-- not crop it like a game icon
	button.paintedIcon = true
	local border = button:CreateTexture(nil, "OVERLAY")
	border:SetSize(53, 53)
	border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
	border:SetPoint("TOPLEFT")

	local errors = button:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
	errors:SetPoint("TOPRIGHT", -2, -2)
	errors:SetTextColor(T.RGBA("danger"))
	button.Errors = errors
	local unread = button:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
	unread:SetPoint("BOTTOMRIGHT", -3, 4)
	unread:SetTextColor(T.RGBA("gold"))
	button.Unread = unread

	button:SetScript("OnClick", function(self, mouse) Launcher:Click(mouse, self) end)
	button:SetScript("OnEnter", function(self) Launcher:Tooltip(self, L.LAUNCHER_HINT) end)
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
	-- a little darker while held
	button:SetScript("OnMouseDown", function() icon:SetVertexColor(0.7, 0.7, 0.7) end)
	button:SetScript("OnMouseUp", function() icon:SetVertexColor(1, 1, 1) end)

	UpdatePosition()
	-- again once every part has logged in: the Map part may make the minimap square
	C_Timer.After(0, UpdatePosition)
	Launcher:Refresh()
end

function Launcher:SetShown(shown)
	settings.hide = not shown
	if shown and not button then Create() end
	if button then button:SetShown(shown) end
	if F.Settings.RefreshShown then F.Settings:RefreshShown() end
end

function Launcher:IsShown()
	return button ~= nil and button:IsShown()
end


--[[ The game's addon menu (AddonCompartmentFunc in the TOC) ]]--

function ForeverUI_OnCompartmentClick(_, mouse, menuButton)
	Launcher:Click(mouse, menuButton)
end

function ForeverUI_OnCompartmentEnter(_, frame)
	Launcher:Tooltip(frame, L.COMPARTMENT_HINT)
end

function ForeverUI_OnCompartmentLeave()
	GameTooltip:Hide()
end


--[[ Start ]]--

F:RegisterEventOnce("PLAYER_LOGIN", function()
	-- the first time: where the old error button was (the group finder's had its own place)
	if type(F.saved.launcher) ~= "table" then
		local old = F.Hub.db and F.Hub.db.minimap or {}
		F.saved.launcher = {hide = old.hide and true or false, angle = old.angle or 205}
	end
	settings = F.saved.launcher
	if not settings.hide then Create() end

	-- the counts: a frame later, once the parts (loaded after this file) have started
	C_Timer.After(0, function()
		local hub, groups = F.Hub, F.Groups
		if hub.Errors and hub.Errors.IsActive and hub.Errors:IsActive() then
			hub.Errors:RegisterListener(function() F:NextFrame("launcher-count", function() Launcher:Refresh() end) end)
		end
		for _, message in ipairs({"WhisperReceived", "WhispersRead", "WhispersChanged"}) do
			groups:On(message, function() Launcher:Refresh() end)
		end
		Launcher:Refresh()
	end)

	F:RegisterCommand("minimap", function()
		Launcher:SetShown(settings.hide)
	end, L.CMD_MINIMAP)
end)
