--[[
	ForeverMap: options page in the game's Settings window (built when first shown).
--]]

local _, ns = ...
local L = ns.L

local category

local function Header(parent, text, y)
	local title = parent:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
	title:SetPoint("TOPLEFT", 16, y)
	title:SetText(text)
	local line = parent:CreateTexture(nil, "ARTWORK")
	line:SetColorTexture(1, 0.82, 0, 0.25)
	line:SetHeight(1)
	line:SetPoint("TOPLEFT", 16, y - 22)
	line:SetPoint("RIGHT", -16, 0)
	return y - 32
end

local function Note(parent, text, y, x)
	local note = parent:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	note:SetPoint("TOPLEFT", x or 16, y)
	note:SetPoint("RIGHT", -16, 0)
	note:SetJustifyH("LEFT")
	note:SetTextColor(0.75, 0.75, 0.75)
	note:SetText(text)
	return note
end

local function Check(parent, label, key, onChange, tooltip)
	local check = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
	check.Text:SetText(label)
	check.Text:SetFontObject(GameFontHighlight)
	check:SetChecked(ns.db[key])
	check:SetScript("OnClick", function(self)
		PlaySound(self:GetChecked() and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_OFF)
		ns.db[key] = self:GetChecked()
		if onChange then onChange() end
	end)
	if tooltip then
		check:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:SetText(label, 1, 1, 1)
			GameTooltip:AddLine(tooltip, nil, nil, nil, true)
			GameTooltip:Show()
		end)
		check:SetScript("OnLeave", GameTooltip_Hide)
	end
	return check
end

local function Slider(parent, label, low, high, step, key, onChange, format)
	local holder = CreateFrame("Frame", nil, parent)
	holder:SetSize(260, 40)
	local title = holder:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	title:SetPoint("TOPLEFT")
	local slider = CreateFrame("Slider", nil, holder, "MinimalSliderTemplate")
	slider:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6)
	slider:SetSize(200, 16)
	slider:SetMinMaxValues(low, high)
	slider:SetValueStep(step)
	slider:SetObeyStepOnDrag(true)
	local function Label(value)
		title:SetText(label .. ": |cffffffff" .. format(value) .. "|r")
	end
	slider:SetValue(ns.db[key])
	Label(ns.db[key])
	slider:SetScript("OnValueChanged", function(_, value)
		value = math.floor(value / step + 0.5) * step
		Label(value)
		ns.db[key] = value
		if onChange then onChange() end
	end)
	holder.Slider = slider
	return holder
end

local function Percent(value)
	return ("%d%%"):format(value * 100 + 0.5)
end

local function Build(frame)
	-- the page scrolls: the minimap section made it taller than the window
	local scroll
	for _, template in ipairs({"ScrollFrameTemplate", "UIPanelScrollFrameTemplate"}) do
		local ok, created = pcall(CreateFrame, "ScrollFrame", nil, frame, template)
		if ok then
			scroll = created
			break
		end
	end
	scroll:SetPoint("TOPLEFT", 0, -4)
	scroll:SetPoint("BOTTOMRIGHT", -28, 4)
	local panel = CreateFrame("Frame", nil, scroll)
	panel:SetSize(1, 1)
	scroll:SetScrollChild(panel)
	scroll:SetScript("OnSizeChanged", function(_, width) panel:SetWidth(width) end)

	local y = -12
	local title = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightHuge")
	title:SetPoint("TOPLEFT", 16, y)
	title:SetText(ns.title .. "  |cff888888" .. ns.version .. "|r")
	y = y - 40

	local function Pins() ns.Pins:MarkDirty() end

	y = Header(panel, L.SECTION_PINS, y)
	Note(panel, L.PINS_DESC, y)
	y = y - 24
	local checks = {
		{L.OPT_DUNGEONS, "dungeons"},
		{L.OPT_PIERS, "piers"},
		{L.OPT_FLIGHTS, "flights", L.OPT_FLIGHTS_DESC},
		{L.OPT_QUESTS, "quests", L.OPT_QUESTS_DESC},
		{L.OPT_TURNINS, "turnins", L.OPT_TURNINS_DESC},
	}
	for i, info in ipairs(checks) do
		Check(panel, info[1], info[2], Pins, info[3]):SetPoint("TOPLEFT", i % 2 == 1 and 16 or 300, y)
		if i % 2 == 0 or i == #checks then
			y = y - 30
		end
	end
	Slider(panel, L.OPT_PIN_SCALE, 0.6, 1.6, 0.1, "pinScale", function() ns.Pins:Layout() end, Percent)
		:SetPoint("TOPLEFT", 20, y - 4)
	y = y - 60

	y = Header(panel, L.SECTION_COORDS, y)
	Check(panel, L.OPT_COORDS_MAP, "coordsMap", function() ns.Coords:Refresh() end):SetPoint("TOPLEFT", 16, y)
	Check(panel, L.OPT_COORDS_MINIMAP, "coordsMinimap", function() ns.Coords:Refresh() end):SetPoint("TOPLEFT", 300, y)
	y = y - 30
	Note(panel, L.WAY_HELP, y - 4)
	y = y - 36

	y = Header(panel, L.SECTION_MAP, y)
	Check(panel, L.OPT_FADE, "fade"):SetPoint("TOPLEFT", 16, y)
	Check(panel, L.OPT_ZONE_LEVELS, "zoneLevels", function() ns.ZoneLevels:Refresh() end):SetPoint("TOPLEFT", 300, y)
	y = y - 34
	Slider(panel, L.OPT_FADE_ALPHA, 0.1, 0.9, 0.05, "fadeAlpha", nil, Percent):SetPoint("TOPLEFT", 20, y)
	y = y - 56
	if ns.MapFrame:HubMovesMap() then
		Note(panel, L.MAP_BY_HUB, y)
		y = y - 30
	else
		Note(panel, L.DRAG_MAP, y)
		y = y - 26
		Slider(panel, L.OPT_SCALE, 0.5, 1.5, 0.05, "scale", function() ns.MapFrame:ApplySettings() end, Percent)
			:SetPoint("TOPLEFT", 20, y)
		local reset = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
		reset:SetSize(200, 22)
		reset:SetText(L.RESET_MAP)
		reset:SetPoint("TOPLEFT", 300, y - 14)
		reset:SetScript("OnClick", function() ns.MapFrame:ResetPosition() end)
		y = y - 56
	end

	local Mini = ns.Minimap
	local function Reload() Mini:NeedsReload() end
	y = Header(panel, L.SECTION_MINIMAP, y)
	Note(panel, L.MINI_RELOAD_NOTE, y)
	y = y - 24
	local miniChecks = {
		{L.OPT_MINI_SQUARE, "miniSquare", Reload},
		{L.OPT_MINI_CLUTTER, "miniClutter", Reload},
		{L.OPT_MINI_BUTTONS, "miniButtons", Reload},
		{L.OPT_MINI_WHEEL, "miniWheel", Reload},
		{L.OPT_MINI_TRACKING, "miniTracking"},
		{L.OPT_MINI_PINS, "miniPins", function() Mini:RefreshPins() end},
		{L.OPT_MINI_PING, "miniPing"},
	}
	for _, info in ipairs(miniChecks) do
		Check(panel, info[1], info[2], info[3]):SetPoint("TOPLEFT", 16, y)
		y = y - 30
	end
	Slider(panel, L.OPT_MINI_SCALE, 0.7, 1.6, 0.05, "miniScale", function() Mini:ApplyScale() end, Percent)
		:SetPoint("TOPLEFT", 20, y - 4)
	Slider(panel, L.OPT_MINI_ZOOM_RESET, 0, 60, 5, "miniZoomReset", nil, function(value)
		return value == 0 and L.MINI_NEVER or L.MINI_SECONDS:format(value)
	end):SetPoint("TOPLEFT", 300, y - 4)
	y = y - 64

	Note(panel, L.DATA_CREDIT, y - 6)
	panel:SetHeight(-y + 30)
end

ns:On("Login", function()
	local panel = CreateFrame("Frame")
	panel:Hide()
	panel:SetScript("OnShow", function(self)
		self:SetScript("OnShow", nil)
		Build(self)
	end)
	if Settings and Settings.RegisterCanvasLayoutCategory then
		category = Settings.RegisterCanvasLayoutCategory(panel, ns.name)
		Settings.RegisterAddOnCategory(category)
	end
end)

function ns:OpenSettings()
	if category and Settings.OpenToCategory then
		Settings.OpenToCategory(category:GetID())
	end
end
