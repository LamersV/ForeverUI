--[[
	ForeverMap: options, in the game's Options > AddOns. The first page has the commands
	and the credit; "World map" and "Minimap" are pages below it.

	Each page is built the first time it is shown. Options that only take effect after
	/reload show a bar with the Reload button at the bottom of the pages once one of them
	changes. A sub-option is greyed out while the option it depends on is off.
--]]

local _, ns = ...
local L = ns.L

local LEFT, COLUMN, INDENT = 16, 300, 28
local ROW, BAR_HEIGHT = 28, 34

local category
local pages = {}
local reloadBars = {}
local reloadNeeded = false

local function NeedReload()
	reloadNeeded = true
	for _, bar in ipairs(reloadBars) do bar:Show() end
end

local function Percent(value)
	return ("%d%%"):format(value * 100 + 0.5)
end


--[[ Dependencies: a sub-option follows the option above it ]]--

local function SetActive(widget, active)
	if widget.Slider then
		widget.Slider:EnableMouse(active)
		widget.Slider:EnableMouseWheel(active)
		widget:SetAlpha(active and 1 or 0.45)
	elseif widget:IsObjectType("CheckButton") then
		widget:SetEnabled(active)
		widget.Text:SetFontObject(active and GameFontHighlight or GameFontDisable)
	elseif widget.SetEnabled then
		widget:SetEnabled(active)
	else -- (color squares)
		widget:SetAlpha(active and 1 or 0.45)
	end
end

local function UpdateChildren(parent)
	if not parent.children then return end
	local active = parent:GetChecked() and parent:IsEnabled()
	for _, child in ipairs(parent.children) do
		SetActive(child, active and true or false)
		if child.children then UpdateChildren(child) end
	end
end

local function Depend(widget, parent)
	if not parent then return end
	parent.children = parent.children or {}
	table.insert(parent.children, widget)
end


--[[ Page builder ]]--

local Page = {}
Page.__index = Page

function Page:Space(height)
	self.y = self.y - (height or 8)
end

function Page:Header(text)
	self:Space(10)
	local title = self.content:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
	title:SetPoint("TOPLEFT", LEFT, self.y)
	title:SetText(text)
	local line = self.content:CreateTexture(nil, "ARTWORK")
	line:SetColorTexture(1, 0.82, 0, 0.25)
	line:SetHeight(1)
	line:SetPoint("TOPLEFT", LEFT, self.y - 22)
	line:SetPoint("RIGHT", -LEFT, 0)
	self.y = self.y - 32
end

function Page:Note(text, indent)
	local x = LEFT + (indent and INDENT + 4 or 0)
	local note = self.content:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	note:SetPoint("TOPLEFT", x, self.y)
	note:SetWidth(560 - x)
	note:SetJustifyH("LEFT")
	note:SetTextColor(0.75, 0.75, 0.75)
	note:SetText(text)
	self.y = self.y - math.ceil(note:GetStringHeight()) - 8
	return note
end

-- A check bound to ns.db[key]. opts: tip, reload, after, parent, column (1: keep the row, 2: right)
function Page:Check(label, key, opts)
	opts = opts or {}
	local check = CreateFrame("CheckButton", nil, self.content, "UICheckButtonTemplate")
	check.Text:SetText(label)
	check.Text:SetFontObject(GameFontHighlight)
	check:SetScript("OnShow", function(self) self:SetChecked(ns.db[key]) end)
	check:SetChecked(ns.db[key])
	check:SetScript("OnClick", function(self)
		PlaySound(self:GetChecked() and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_OFF)
		ns.db[key] = self:GetChecked()
		if opts.reload then NeedReload() end
		if opts.after then opts.after() end
		UpdateChildren(self)
	end)
	local tip = opts.tip
	if opts.reload then
		local line = "|cffff9a1f" .. L.RELOAD_TIP .. "|r"
		tip = tip and (tip .. "|n" .. line) or line
	end
	if tip then
		check:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:SetText(label, 1, 1, 1)
			GameTooltip:AddLine(tip, nil, nil, nil, true)
			GameTooltip:Show()
		end)
		check:SetScript("OnLeave", GameTooltip_Hide)
	end
	local x = opts.column == 2 and COLUMN or LEFT + (opts.parent and INDENT or 0)
	check:SetPoint("TOPLEFT", x, self.y)
	if opts.column ~= 1 then
		self.y = self.y - ROW
	end
	Depend(check, opts.parent)
	self.checks[#self.checks + 1] = check
	return check
end

-- Two per row; entries are {label, key, opts}.
function Page:Grid(entries, after)
	for i, entry in ipairs(entries) do
		local opts = entry[3] or {}
		opts.after = opts.after or after
		opts.column = i % 2 == 1 and (i < #entries and 1 or nil) or 2
		self:Check(entry[1], entry[2], opts)
	end
end

function Page:Slider(label, low, high, step, key, onChange, format, opts)
	opts = opts or {}
	local holder = CreateFrame("Frame", nil, self.content)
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
	local x = opts.column == 2 and COLUMN + 4 or LEFT + 4 + (opts.parent and INDENT or 0)
	holder:SetPoint("TOPLEFT", x, self.y - 2)
	if opts.column ~= 1 then
		self.y = self.y - 52
	end
	Depend(holder, opts.parent)
	return holder
end

-- A row of color squares; choices are {key, r, g, b, name = tooltip}. The chosen one is framed.
function Page:Swatches(label, key, choices, onChange, opts)
	opts = opts or {}
	local holder = CreateFrame("Frame", nil, self.content)
	holder:SetSize(320, 44)
	local title = holder:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	title:SetPoint("TOPLEFT")
	title:SetText(label)
	local buttons = {}
	local function Refresh()
		for _, button in ipairs(buttons) do
			button.Frame:SetShown(ns.db[key] == button.key)
		end
	end
	for i, choice in ipairs(choices) do
		local button = CreateFrame("Button", nil, holder)
		button:SetSize(22, 22)
		button:SetPoint("TOPLEFT", title, "BOTTOMLEFT", (i - 1) * 28, -6)
		button.key = choice[1]
		local back = button:CreateTexture(nil, "BACKGROUND")
		back:SetAllPoints()
		back:SetColorTexture(0, 0, 0, 0.8)
		local swatch = button:CreateTexture(nil, "ARTWORK")
		swatch:SetPoint("TOPLEFT", 3, -3)
		swatch:SetPoint("BOTTOMRIGHT", -3, 3)
		swatch:SetColorTexture(choice[2], choice[3], choice[4])
		button.Frame = button:CreateTexture(nil, "OVERLAY")
		button.Frame:SetPoint("TOPLEFT", -6, 6)
		button.Frame:SetPoint("BOTTOMRIGHT", 6, -6)
		button.Frame:SetTexture("Interface\\Buttons\\CheckButtonHilight")
		button.Frame:SetBlendMode("ADD")
		button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
		button:SetScript("OnClick", function(self)
			PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
			ns.db[key] = self.key
			Refresh()
			if onChange then onChange() end
		end)
		if choice.name then
			button:SetScript("OnEnter", function(self)
				GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
				GameTooltip:SetText(choice.name, 1, 1, 1)
				GameTooltip:Show()
			end)
			button:SetScript("OnLeave", GameTooltip_Hide)
		end
		buttons[i] = button
	end
	holder:SetScript("OnShow", Refresh)
	Refresh()
	holder:SetPoint("TOPLEFT", LEFT + 4 + (opts.parent and INDENT or 0), self.y - 2)
	self.y = self.y - 52
	Depend(holder, opts.parent)
	return holder
end

function Page:Button(label, width, onClick, opts)
	opts = opts or {}
	local button = CreateFrame("Button", nil, self.content, "UIPanelButtonTemplate")
	button:SetSize(width, 22)
	button:SetText(label)
	button:SetScript("OnClick", onClick)
	local x = opts.column == 2 and COLUMN or LEFT + 4 + (opts.parent and INDENT or 0)
	button:SetPoint("TOPLEFT", x, self.y - 2)
	if opts.column ~= 1 then
		self.y = self.y - 32
	end
	Depend(button, opts.parent)
	return button
end

function Page:Finish()
	self.content:SetHeight(-self.y + 20)
	local function Refresh()
		for _, check in ipairs(self.checks) do
			if check.children then UpdateChildren(check) end
		end
	end
	self.frame:HookScript("OnShow", function() C_Timer.After(0, Refresh) end)
	Refresh()
end

local function NewPage(frame, title)
	local bar = CreateFrame("Frame", nil, frame)
	bar:SetPoint("BOTTOMLEFT", 8, 4)
	bar:SetPoint("BOTTOMRIGHT", -8, 4)
	bar:SetHeight(BAR_HEIGHT - 6)
	local background = bar:CreateTexture(nil, "BACKGROUND")
	background:SetAllPoints()
	background:SetColorTexture(1, 0.6, 0.1, 0.12)
	local text = bar:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	text:SetPoint("LEFT", 10, 0)
	text:SetText(L.RELOAD_NEEDED)
	local button = CreateFrame("Button", nil, bar, "UIPanelButtonTemplate")
	button:SetSize(120, 22)
	button:SetText(L.RELOAD)
	button:SetPoint("RIGHT", -4, 0)
	button:SetScript("OnClick", C_UI.Reload)
	bar:SetShown(reloadNeeded)
	reloadBars[#reloadBars + 1] = bar

	local scroll
	for _, template in ipairs({"ScrollFrameTemplate", "UIPanelScrollFrameTemplate"}) do
		local ok, created = pcall(CreateFrame, "ScrollFrame", nil, frame, template)
		if ok then
			scroll = created
			break
		end
	end
	scroll:SetPoint("TOPLEFT", 0, -4)
	scroll:SetPoint("BOTTOMRIGHT", -28, BAR_HEIGHT)
	local content = CreateFrame("Frame", nil, scroll)
	content:SetSize(1, 1)
	scroll:SetScrollChild(content)
	scroll:SetScript("OnSizeChanged", function(_, width) content:SetWidth(width) end)

	local page = setmetatable({frame = frame, content = content, y = -12, checks = {}}, Page)
	local heading = content:CreateFontString(nil, "ARTWORK", "GameFontHighlightHuge")
	heading:SetPoint("TOPLEFT", LEFT, page.y)
	heading:SetText(title)
	page.y = page.y - 38
	return page
end


--[[ Pages ]]--

local function BuildGeneral(p)
	p:Note(L.GEN_INTRO)
	p:Header(L.SEC_COMMANDS)
	p:Note(L.HELP)
	p:Note(L.WAY_HELP)
	p:Space(8)
	p:Note(L.DATA_CREDIT)
end

local function BuildWorldMap(p)
	local function Pins() ns.Pins:MarkDirty() end
	p:Header(L.SEC_ICONS)
	p:Note(L.PINS_DESC)
	p:Grid({
		{L.OPT_DUNGEONS, "dungeons"},
		{L.OPT_PIERS, "piers"},
		{L.OPT_FLIGHTS, "flights", {tip = L.OPT_FLIGHTS_DESC}},
		{L.OPT_QUESTS, "quests", {tip = L.OPT_QUESTS_DESC}},
		{L.OPT_TURNINS, "turnins", {tip = L.OPT_TURNINS_DESC}},
	}, Pins)
	p:Check(L.OPT_TURNINS_PENDING, "turninsPending", {after = Pins})
	p:Check(L.OPT_REPEATABLES, "repeatables", {tip = L.OPT_REPEATABLES_DESC, after = function() ns.Quests:Reset() end})
	local convergences = p:Check(L.OPT_CONVERGENCES, "convergences", {tip = L.OPT_CONVERGENCES_DESC, after = Pins})
	p:Check(L.OPT_CONVERGENCES_ALL, "convergencesAll", {parent = convergences, after = Pins})
	p:Check(L.OPT_PLAYER_ARROW, "playerArrow", {after = function() ns.Arrow:Apply() end})
	p:Check(L.OPT_GAME_PINS, "gamePins", {tip = L.OPT_GAME_PINS_DESC, after = function() ns.GamePins:Apply() end})
	p:Slider(L.OPT_PIN_SCALE, 0.6, 1.6, 0.1, "pinScale", function() ns.Pins:Layout() end, Percent)

	p:Header(L.SEC_SERVICES)
	p:Note(L.SERVICES_DESC)
	p:Check(L.OPT_MAP_SERVICES, "mapServices", {after = Pins})
	local kinds = {}
	for _, kind in ipairs(ns.ServicePins.KINDS) do
		kinds[#kinds + 1] = {ns.ServicePins.LABELS[kind], "svc_" .. kind}
	end
	p:Grid(kinds, Pins)

	p:Header(L.SEC_RARES)
	p:Note(L.RARES_DESC)
	local rares = p:Check(L.OPT_RARES, "rares", {tip = L.OPT_RARES_TIP, after = function() ns.Rares:Apply() end})
	p:Check(L.OPT_RARES_ALERT, "raresAlert", {parent = rares})
	p:Check(L.OPT_RARES_SOUND, "raresSound", {parent = rares})
	p:Button(L.RARES_CLEAR, 200, function() ns.Rares:Clear() end, {parent = rares})

	p:Header(L.MARKERS)
	p:Note(L.MARKERS_DESC)
	local markers = p:Check(L.OPT_MARKERS, "markersShown", {after = function()
		ns.Pins:MarkDirty()
		ns.MapZoom:Apply()
	end})
	local clear
	clear = p:Button(L.MARKERS_CLEAR:format(ns.Markers:Count()), 240, function()
		ns.Markers:RemoveAll()
		clear:SetText(L.MARKERS_CLEAR:format(0))
	end, {parent = markers})
	clear:HookScript("OnShow", function(self) self:SetText(L.MARKERS_CLEAR:format(ns.Markers:Count())) end)

	p:Header(L.SEC_INFO)
	p:Check(L.OPT_COORDS_MAP, "coordsMap", {after = function() ns.Coords:Refresh() end})
	p:Check(L.OPT_ZONE_LEVELS, "zoneLevels", {after = function() ns.ZoneLevels:Refresh() end})

	p:Header(L.SEC_WINDOW)
	local fade = p:Check(L.OPT_FADE, "fade", {tip = L.OPT_FADE_TIP})
	p:Slider(L.OPT_FADE_ALPHA, 0.1, 0.9, 0.05, "fadeAlpha", nil, Percent, {parent = fade})
	if ns.MapFrame:HubMovesMap() then
		p:Note(L.MAP_BY_HUB)
	else
		p:Note(L.DRAG_MAP)
		p:Slider(L.OPT_SCALE, 0.5, 1.5, 0.05, "scale", function() ns.MapFrame:ApplySettings() end, Percent,
			{column = 1})
		p:Button(L.RESET_MAP, 200, function() ns.MapFrame:ResetPosition() end, {column = 2})
		p:Space(20) -- the slider is taller than the button
	end

	p:Header(L.OWN_MAP)
	p:Note(L.OWN_MAP_DESC)
	local own = p:Check(L.OPT_OWN_MAP, "ownMap", {after = function() ns.OwnMap:Apply() end})
	local areas = p:Check(L.OPT_QUEST_AREAS, "questAreas", {parent = own, tip = L.OPT_QUEST_AREAS_TIP, after = function()
		ns:Fire("QuestAreasChanged")
	end})
	p:Check(L.OPT_QUEST_AREA_BY_LEVEL, "questAreaByLevel", {parent = areas, tip = L.OPT_QUEST_AREA_BY_LEVEL_TIP,
		after = function() ns:Fire("QuestAreasChanged") end})
	local colors = {}
	for i, color in ipairs(ns.QuestAreas.COLORS) do
		colors[i] = {color[1], color[2], color[3], color[4], name = L["AREA_COLOR_" .. color[1]:upper()]}
	end
	p:Swatches(L.OPT_QUEST_AREA_COLOR, "questAreaColor", colors, function() ns.QuestAreas:Restyle() end, {parent = areas})
	p:Slider(L.OPT_QUEST_AREA_ALPHA, 0.15, 0.9, 0.05, "questAreaAlpha", function() ns.QuestAreas:Restyle() end, Percent,
		{parent = areas})
	p:Check(L.OPT_OWN_MAP_BUTTON, "ownMapButton", {parent = own, after = function() ns.MapZoom:RefreshButtons() end})

	p:Header(L.SEC_MAP_ZOOM)
	if ns.MapZoom:IsBlocked() then
		p:Note(L.MAP_ZOOM_OPENMAP)
		return
	end
	local function Apply() ns.MapZoom:Apply() end
	local zoom = p:Check(L.OPT_MAP_ZOOM, "mapZoom", {tip = L.OPT_MAP_ZOOM_TIP, after = Apply})
	p:Slider(L.OPT_MAP_MAX_ZOOM, 2, 8, 1, "mapMaxZoom", Apply, function(value) return ("%dx"):format(value) end,
		{parent = zoom})
	p:Check(L.OPT_MAP_BUTTONS, "mapButtons", {parent = zoom, after = Apply})
	p:Check(L.OPT_MAP_FOLLOW, "mapFollow", {parent = zoom, tip = L.OPT_MAP_FOLLOW_TIP})
	local resize = p:Check(L.OPT_MAP_RESIZE, "mapResize", {tip = L.OPT_MAP_RESIZE_TIP, after = Apply})
	p:Button(L.RESET_MAP_SIZE, 200, function() ns.MapZoom:ResetSize() end, {parent = resize})
end

local function BuildMinimap(p)
	local Mini = ns.Minimap
	p:Header(L.SEC_SHAPE)
	p:Check(L.OPT_MINI_SQUARE, "miniSquare", {reload = true})
	p:Slider(L.OPT_MINI_SCALE, 0.7, 1.6, 0.05, "miniScale", function() Mini:ApplyScale() end, Percent)
	p:Check(L.OPT_MINI_CLUTTER, "miniClutter", {reload = true, tip = L.OPT_MINI_CLUTTER_TIP})
	p:Check(L.OPT_MINI_BUTTONS, "miniButtons", {reload = true, tip = L.OPT_MINI_BUTTONS_TIP})

	p:Header(L.OWN_MINIMAP)
	p:Note(L.OWN_MINIMAP_DESC)
	local own = p:Check(L.OPT_OWN_MINIMAP, "ownMinimap", {after = function() ns.OwnMinimap:Apply() end})
	p:Check(L.OPT_OWN_MINIMAP_SERVICES, "ownMinimapServices", {parent = own, tip = L.OPT_OWN_MINIMAP_SERVICES_TIP,
		after = function() ns.Minimap:RefreshPins() end})
	p:Check(L.OPT_OWN_MINIMAP_TRACKING, "ownMinimapTracking", {parent = own, tip = L.OPT_OWN_MINIMAP_TRACKING_TIP})

	p:Header(L.SEC_ZOOM)
	local wheel = p:Check(L.OPT_MINI_WHEEL, "miniWheel", {reload = true, tip = L.OPT_MINI_WHEEL_TIP})
	p:Slider(L.OPT_MINI_ZOOM_RESET, 0, 60, 5, "miniZoomReset", nil, function(value)
		return value == 0 and L.MINI_NEVER or L.MINI_SECONDS:format(value)
	end, {parent = wheel})

	p:Header(L.SEC_MINI_EXTRAS)
	p:Check(L.OPT_MINI_PINS, "miniPins", {tip = L.OPT_MINI_PINS_TIP, after = function() Mini:RefreshPins() end})
	p:Check(L.OPT_MINI_TRACKING, "miniTracking")
	p:Check(L.OPT_MINI_OWN_FLIGHTS, "miniOwnFlights", {tip = L.OPT_MINI_OWN_FLIGHTS_TIP,
		after = function() Mini:ApplyOwnFlights() end})
	p:Check(L.OPT_MINI_PING, "miniPing")
	p:Check(L.OPT_COORDS_MINIMAP, "coordsMinimap", {tip = L.OPT_COORDS_MINIMAP_TIP,
		after = function() ns.Coords:Refresh() end})
end


--[[ Registration ]]--

local function LazyFrame(title, build)
	local frame = CreateFrame("Frame")
	frame:Hide()
	frame:SetScript("OnShow", function(self)
		self:SetScript("OnShow", nil)
		local page = NewPage(self, title)
		build(page)
		page:Finish()
	end)
	return frame
end

ns:On("Login", function()
	if not (Settings and Settings.RegisterCanvasLayoutCategory) then return end
	category = Settings.RegisterCanvasLayoutCategory(LazyFrame(ns.title .. "  |cff888888" .. ns.version .. "|r",
		BuildGeneral), ns.name)
	for _, info in ipairs({{"map", L.SECTION_MAP, BuildWorldMap}, {"minimap", L.SECTION_MINIMAP, BuildMinimap}}) do
		local sub = Settings.RegisterCanvasLayoutSubcategory
			and Settings.RegisterCanvasLayoutSubcategory(category, LazyFrame(info[2], info[3]), info[2])
		pages[info[1]] = sub
	end
	Settings.RegisterAddOnCategory(category)
end)

-- Opens the options, on a page when given ("map" or "minimap").
function ns:OpenSettings(page)
	local target = page and pages[page] or category
	if target and Settings.OpenToCategory then
		Settings.OpenToCategory(target:GetID())
	end
end
