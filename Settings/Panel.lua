--[[
	ForeverUI - the options window (/foui, the minimap button, a key)

	Navigation on the left (search box on top, pages by group), the page on the right, built
	from the registry (Settings/Registry.lua) the first time it is shown. Every value takes
	effect at once; one that only works after a reload shows the bar at the bottom, with a
	Reload button, until it goes back to its value of the session's start.

	In combat the page is covered and does not take clicks: some options touch frames or
	console variables the game protects in a fight. The window itself opens, moves and closes
	in combat (it is not protected).

	S:Open(page, row)  opens on a page ("bags", "worldmap", "groups"...), optionally showing
	                   and lighting up a row; S:Toggle(); F:OpenOptions(page)
--]]

local _, F = ...
local T = F.Theme
local Skin = T.Skin
local UI = F.UI
local S = F.Settings
local L = F.L

local WIDTH, HEIGHT = 940, 660
local NAV_WIDTH = 210
local BAR_SPACE = 16 -- scroll bar and its gap, right of the rows
local ROW_GAP = 10
local HALF_GAP = 24
local INDENT = 26
local FOOTER = 40
local CHOICE_WIDTH = 200
local OWNER = "settings" -- our questions (UI.Confirm's owner): the combat closes only these

local window, navHolder, nav, search, pageArea, title, desc, body, footer, reloadButton, combat
local HiddenSignature
local resultsView
local views = {} -- page key -> view
local layouts = {} -- page key -> {signature -> a view built for that set of hidden rows}
local current

-- (the page's width as laid out; before that, what the constants make it)
local function RowWidth()
	local width = pageArea:GetWidth()
	if not width or width < 200 then width = WIDTH - 2 * T.space.md - NAV_WIDTH - T.space.lg - 2 end
	return math.floor(width - BAR_SPACE - 4)
end


--[[ Tooltips: the tip, the reload note and the default ]]--

local function ValueText(row, value)
	if row.kind == "check" then
		return value and L.ON or L.OFF
	elseif row.kind == "slider" then
		return row.format and row.format(value) or tostring(value)
	elseif row.kind == "choice" then
		local options = type(row.options) == "function" and row.options() or row.options or {}
		for _, option in ipairs(options) do
			if option[1] == value then return option[2] end
		end
	elseif row.kind == "input" then
		return value ~= "" and value or nil
	end
	return value ~= nil and tostring(value) or nil
end

local function TooltipText(row)
	local lines = {}
	if row.tip then lines[#lines + 1] = row.tip end
	if row.reload then lines[#lines + 1] = T.Paint("warning", L.RELOAD_TIP) end
	if S:IsValue(row) then
		local default = ValueText(row, S:Default(row))
		if default then lines[#lines + 1] = T.Paint("textMuted", L.DEFAULT_VALUE:format(default)) end
	end
	return #lines > 0 and table.concat(lines, "\n") or nil
end

local function Tooltip(row)
	local text = TooltipText(row)
	return text and {row.label, text} or nil
end


--[[ Rows: one builder per kind ]]--

local build = {}

function build.check(parent, row, width)
	return UI.Check(parent, {label = row.label, width = width, tooltip = Tooltip(row),
		onChange = function(value) S:Set(row, value) end})
end

function build.slider(parent, row, width)
	return UI.Slider(parent, {label = row.label, min = row.min, max = row.max, step = row.step,
		width = math.min(width, 420), format = row.format, parse = row.parse, tooltip = Tooltip(row),
		onChange = row.live and function(value) S:Set(row, value) end or nil,
		onCommit = function(value) S:Set(row, value) end})
end

function build.choice(parent, row, width)
	local holder = CreateFrame("Frame", nil, parent)
	holder:SetSize(math.min(width, 460), T.size.control)
	-- (at most half the row: a narrow holder, the Edit Mode's options, keeps room for the label)
	local choiceWidth = row.width or math.min(CHOICE_WIDTH, math.floor(width / 2))
	local label = UI.Label(holder, row.label, "Body")
	label:SetPoint("LEFT")
	label:SetPoint("RIGHT", -choiceWidth - T.space.md, 0)
	label:SetJustifyH("LEFT")
	local dropdown = UI.Dropdown(holder, {width = choiceWidth, options = row.options,
		tooltip = Tooltip(row), onChange = function(value) S:Set(row, value) end})
	dropdown:SetPoint("RIGHT")
	holder.SetValue = function(_, value, silent) dropdown:SetValue(value, silent) end
	holder.GetValue = function() return dropdown:GetValue() end
	holder.SetEnabled = function(_, enabled)
		dropdown:SetEnabled(enabled)
		label:SetTextColor(T.RGBA(enabled and "text" or "textDisabled"))
	end
	holder.IsEnabled = function() return dropdown:IsEnabled() end
	return holder
end

function build.input(parent, row, width)
	local holder = CreateFrame("Frame", nil, parent)
	local inputWidth = math.min(width, row.width or 460)
	holder:SetSize(inputWidth, T.size.label + T.space.xs + T.size.control)
	local label = UI.Label(holder, row.label, "Body")
	label:SetPoint("TOPLEFT")
	local input = UI.Input(holder, {width = inputWidth, maxLetters = row.maxLetters or 255,
		placeholder = row.placeholder, tooltip = Tooltip(row),
		onCommit = function(text) S:Set(row, text) end})
	input:SetPoint("BOTTOMLEFT")
	holder.SetValue = function(_, value)
		if not input:HasFocus() then input:SetValue(value or "", true) end
	end
	holder.GetValue = function() return input:GetValue() end
	holder.SetEnabled = function(_, enabled)
		input:SetEnabled(enabled)
		label:SetTextColor(T.RGBA(enabled and "text" or "textDisabled"))
	end
	holder.IsEnabled = function() return input:IsEnabled() end
	return holder
end

function build.button(parent, row)
	return UI.Button(parent, {text = row.label, style = row.style, width = row.width,
		tooltip = row.tip and {row.label, row.tip} or nil,
		onClick = function() if row.onClick then F.Call(row.onClick, row) end end})
end

function build.note(parent, row, width)
	local text = type(row.text) == "function" and row.text() or row.text
	local note = UI.Note(parent, text, width)
	note.Refresh = type(row.text) == "function" and function(self) self:SetLabel(row.text()) end or nil
	return note
end

function build.custom(parent, row, width)
	return row.build(parent, width, row)
end

-- A section's title (UI.Header) with its "Reset" link (on while something in it differs from the
-- default).
local function SectionHeader(parent, row, width)
	local header = UI.Header(parent, row.label, width)
	header:SetHeight(T.size.control) -- (the page's rhythm: a section header is a control high)

	local resettable = false
	for _, child in ipairs(row.rows) do
		if S:IsValue(child) then resettable = true break end
	end
	if resettable and row.reset ~= false then
		local reset = UI.Link(header, {text = L.RESET_SECTION, tooltip = {L.RESET_SECTION, L.RESET_SECTION_TIP},
			onClick = function()
				UI.Confirm({title = row.label, text = L.RESET_SECTION_CONFIRM:format(row.label), accept = L.RESET_SECTION,
					owner = OWNER, onAccept = function() S:Reset(row.rows) end})
			end})
		reset:SetPoint("RIGHT")
		header.fuiLine:SetPoint("RIGHT", reset, "LEFT", -T.space.sm, 0)
		header.Refresh = function()
			local changed = false
			for _, child in ipairs(row.rows) do
				if S:IsValue(child) and not S:IsDefault(child) and not (child.hidden and child.hidden()) then
					changed = true
					break
				end
			end
			reset:SetEnabled(changed)
		end
	end
	return header
end


--[[ Page views ]]--

-- A row left off the page now: hidden, or not the group the page shows (row.panel).
local function Off(row)
	return (row.hidden and row.hidden()) or (row.panel and not row.panel()) or false
end

-- Which rows of page hide now (a view is drawn for one such state).
function HiddenSignature(page)
	local marks = {}
	for index, row in ipairs(page.rows) do
		if row.hidden or row.panel then marks[#marks + 1] = Off(row) and index or -index end
	end
	return table.concat(marks, ",")
end

-- How far right a row goes: one step per parent in the same section (a sub-option).
local function Indent(row)
	local depth, parent = 0, row.parent
	while parent and parent.section == row.section and parent.page == row.page do
		depth = depth + 1
		parent = parent.parent
	end
	return depth * INDENT
end

local function Active(row, cache)
	local known = cache[row]
	if known ~= nil then return known end
	local active = true
	if row.parent then active = Active(row.parent, cache) and S:Get(row.parent) and true or false end
	if active and row.disabled and row.disabled() then active = false end
	cache[row] = active
	return active
end

local function RefreshStates(view)
	local cache = {}
	for _, item in ipairs(view.items) do
		local widget = item.widget
		if item.row.kind == "section" then
			if widget.Refresh then widget:Refresh() end
		elseif widget.SetEnabled and (item.row.parent or item.row.disabled) then
			widget:SetEnabled(Active(item.row, cache))
		end
	end
end

local function RefreshView(view)
	for _, item in ipairs(view.items) do
		local row, widget = item.row, item.widget
		if (row.kind == "check" or row.kind == "slider" or row.kind == "choice" or row.kind == "input") and widget.SetValue then
			widget:SetValue(S:Get(row), true)
		elseif row.kind ~= "section" and widget.Refresh then
			widget:Refresh()
		end
	end
	RefreshStates(view)
end

local function BuildView(page)
	local holder = CreateFrame("Frame", nil, body)
	holder:SetAllPoints()
	local area, content = UI.ScrollArea(holder)
	area:SetPoint("TOPLEFT")
	area:SetPoint("BOTTOMRIGHT", -BAR_SPACE, 0)
	local view = {page = page, holder = holder, area = area, content = content, items = {}, byRow = {}}

	local width = RowWidth()
	local halfWidth
	local y, first, open = 0, true, nil -- open: the left half of a line waiting for its right half
	local function Flush()
		if open then
			y = y - open.height - ROW_GAP
			open = nil
		end
	end
	local function Place(row, widget, x)
		widget:SetPoint("TOPLEFT", content, "TOPLEFT", x, y)
		local item = {row = row, widget = widget, x = x, y = y}
		view.items[#view.items + 1] = item
		view.byRow[row] = item
		return item
	end

	for _, row in ipairs(page.rows) do
		if not Off(row) then
			if row.kind == "section" then
				Flush()
				if not first then y = y - T.space.md end
				local header = SectionHeader(content, row, width)
				Place(row, header, 0)
				y = y - header:GetHeight() - T.space.sm
				if row.note then
					local note = UI.Note(content, row.note, width)
					note:SetPoint("TOPLEFT", content, "TOPLEFT", 0, y)
					y = y - note:GetHeight() - ROW_GAP
				end
			else
				local indent = Indent(row)
				local maker = build[row.kind]
				if maker then
					if row.half then
						halfWidth = math.floor((width - indent - HALF_GAP) / 2)
						if open and open.indent == indent then
							local widget = maker(content, row, halfWidth)
							Place(row, widget, indent + halfWidth + HALF_GAP)
							open.height = math.max(open.height, widget:GetHeight())
							Flush()
						else
							Flush()
							local widget = maker(content, row, halfWidth)
							Place(row, widget, indent)
							open = {height = widget:GetHeight(), indent = indent}
						end
					else
						Flush()
						local widget = maker(content, row, width - indent)
						Place(row, widget, indent)
						y = y - widget:GetHeight() - ROW_GAP
					end
				end
			end
			first = false
		end
	end
	Flush()
	content:SetHeight(math.max(1, -y + T.space.md))

	-- the gold light a search result leaves on its row
	local flash = content:CreateTexture(nil, "BACKGROUND", nil, -7)
	flash:SetColorTexture(T.RGBA("gold", 0.18))
	flash:Hide()
	local fade = flash:CreateAnimationGroup()
	local fadeIn = fade:CreateAnimation("Alpha")
	fadeIn:SetFromAlpha(0)
	fadeIn:SetToAlpha(1)
	fadeIn:SetDuration(0.15)
	local fadeOut = fade:CreateAnimation("Alpha")
	fadeOut:SetFromAlpha(1)
	fadeOut:SetToAlpha(0)
	fadeOut:SetStartDelay(1.2)
	fadeOut:SetDuration(0.8)
	fadeOut:SetOrder(2)
	fade:SetScript("OnFinished", function() flash:Hide() end)
	view.flash, view.fade = flash, fade

	view.signature = HiddenSignature(page)
	views[page.key] = view
	return view
end

-- Rows of any page drawn on a frame elsewhere (the Edit Mode's options of a HUD frame,
-- Layout/EditMode.lua): the same widgets, values, sub-option greying and tooltips, one under the
-- other (half rows too), a small heading where the rows change section. Returns the view:
-- view.height, view:Refresh() (values and states again; it also follows every change made
-- anywhere while its holder is shown).
function S:BuildRows(parent, rows, width)
	local view = {items = {}, byRow = {}}
	local y, section, first = 0, nil, true
	for _, row in ipairs(rows) do
		local maker = build[row.kind]
		if maker and not (row.hidden and row.hidden()) then
			if row.section ~= section then
				section = row.section
				if section and section.label then
					if not first then y = y - T.space.sm end
					local heading = UI.Label(parent, section.label, "Heading")
					heading:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, y)
					y = y - heading:GetStringHeight() - T.space.sm
				end
			end
			local indent = Indent(row)
			local widget = maker(parent, row, width - indent)
			widget:SetPoint("TOPLEFT", parent, "TOPLEFT", indent, y)
			local item = {row = row, widget = widget}
			view.items[#view.items + 1] = item
			view.byRow[row] = item
			y = y - widget:GetHeight() - ROW_GAP
			first = false
		end
	end
	view.height = math.max(1, -y)
	view.Refresh = function() RefreshView(view) end
	RefreshView(view)
	S:On("Changed", function()
		if parent:IsVisible() then RefreshView(view) end
	end)
	return view
end

-- Scrolls a row of the shown page into sight and lights it up.
local function Flash(view, row)
	local item = view.byRow[row]
	if not item then return end
	local area = view.area
	local range = area:GetVerticalScrollRange() or 0
	area:SetVerticalScroll(math.max(0, math.min(range, -item.y - 48)))
	local flash = view.flash
	flash:ClearAllPoints()
	flash:SetPoint("TOPLEFT", view.content, "TOPLEFT", item.x - 6, item.y + 4)
	flash:SetPoint("BOTTOMRIGHT", view.content, "TOPRIGHT", -2, item.y - item.widget:GetHeight() - 4)
	flash:Show()
	view.fade:Stop()
	view.fade:Play()
end


--[[ Search results ]]--

local function BuildResults()
	local view = {holder = CreateFrame("Frame", nil, body)}
	view.holder:SetAllPoints()
	view.list = UI.List(view.holder, {rowHeight = 40, empty = "",
		build = function(line)
			line.label = UI.Label(line, nil, "Body")
			line.label:SetPoint("TOPLEFT", T.space.md, -5)
			line.label:SetPoint("RIGHT", -T.space.md, 0)
			line.label:SetJustifyH("LEFT")
			line.path = UI.Label(line, nil, "Small")
			line.path:SetPoint("BOTTOMLEFT", T.space.md, 5)
			line.path:SetPoint("RIGHT", -T.space.md, 0)
			line.path:SetJustifyH("LEFT")
		end,
		update = function(line, result)
			line.label:SetText(result.row.label)
			local path = result.page.title
			if result.section and result.section ~= result.row then
				path = path .. "  ›  " .. result.section.label
			end
			line.path:SetText(path)
		end,
		onClick = function(_, result)
			T.Play("tab")
			search:SetValue("", true)
			search:ClearFocus()
			S:Open(result.page.key, result.row)
		end,
	})
	view.list:SetAllPoints()
	return view
end

local ShowPage

local function ShowResults(text)
	resultsView = resultsView or BuildResults()
	for _, view in pairs(views) do view.holder:Hide() end
	local results = S:Search(text)
	resultsView.list:SetData(results)
	resultsView.list.fuiEmpty:SetText(L.SEARCH_NONE:format(text))
	resultsView.holder:Show()
	title:SetText(L.SEARCH_TITLE)
	desc:SetLabel(#results == 1 and L.SEARCH_ONE:format(text) or L.SEARCH_MANY:format(#results, text))
end

local function OnSearch(text)
	text = (text or ""):match("^%s*(.-)%s*$")
	if text == "" then
		ShowPage(current)
	else
		ShowResults(text)
	end
end


--[[ Pages ]]--

function ShowPage(key)
	local page = S.pages[key] or S.pages.general
	if not page then return end
	current = page.key
	F.saved.ui.optionsPage = current
	if resultsView then resultsView.holder:Hide() end
	for pageKey, view in pairs(views) do
		if pageKey ~= current then view.holder:Hide() end
	end
	local view = views[current]
	-- a page with rows that hide (the map's window and zoom) is laid out per set of hidden rows:
	-- each built once and kept (frames are never freed), the one for the rows hidden now shown
	local signature = HiddenSignature(page)
	if view and view.signature ~= signature then
		view.holder:Hide()
		local kept = layouts[current] or {}
		layouts[current] = kept
		kept[view.signature] = view
		view = kept[signature]
		views[current] = view
	end
	view = view or BuildView(page)
	view.holder:Show()
	RefreshView(view)
	title:SetText(page.title)
	desc:SetLabel(page.desc or "")
	nav:Select(current, true)
	return view
end


--[[ Reload bar and combat cover ]]--

local function UpdateFooter()
	local pending = S:ReloadPending()
	footer:SetShown(pending)
	footer:SetHeight(pending and FOOTER or 1)
	if not pending then F:PlaceReload(nil) end
end

-- (from the event: InCombatLockdown() still says no while PLAYER_REGEN_DISABLED runs)
local function UpdateCombat(event)
	local fighting
	if event == "PLAYER_REGEN_DISABLED" then
		fighting = true
	elseif event == "PLAYER_REGEN_ENABLED" then
		fighting = false
	else
		fighting = InCombatLockdown() and true or false
	end
	combat:SetShown(fighting)
	-- (a question of ours asked before the fight is not answered in it: only ours, only while the
	-- window is up; another part's question stays)
	if fighting and window:IsShown() then UI.CloseConfirm(OWNER) end
end


--[[ The window ]]--

local function NavItems()
	local items = {}
	for _, group in ipairs(S:Ordered()) do
		local heading = L["NAV_" .. group.group:upper()]
		if heading and group.group ~= "general" then items[#items + 1] = {heading = heading} end
		for _, page in ipairs(group.pages) do
			items[#items + 1] = {page.key, page.title, page.icon}
		end
	end
	return items
end

local function Build()
	S:Declare()
	F.saved.ui = type(F.saved.ui) == "table" and F.saved.ui or {}
	window = UI.Window({name = "ForeverUIOptions", width = WIDTH, height = HEIGHT,
		title = F.title .. "  " .. T.Paint("textMuted", F.version),
		medallion = "Hub/Media/icon", store = F.saved.ui, key = "options",
		onClose = function() F:PlaceReload(nil) end})
	local content = window.content

	-- navigation: the search box and the pages
	navHolder = CreateFrame("Frame", nil, content)
	navHolder:SetPoint("TOPLEFT")
	navHolder:SetPoint("BOTTOMLEFT")
	navHolder:SetWidth(NAV_WIDTH)
	search = UI.SearchBox(navHolder, {width = NAV_WIDTH, placeholder = L.SEARCH_PLACEHOLDER, onChange = OnSearch})
	search:SetPoint("TOPLEFT")
	local navArea, navContent = UI.ScrollArea(navHolder)
	navArea:SetPoint("TOPLEFT", search, "BOTTOMLEFT", 0, -T.space.md)
	navArea:SetPoint("BOTTOMRIGHT", -BAR_SPACE + 6, 0)
	nav = UI.SideNav(navContent, {width = NAV_WIDTH - 10, items = NavItems(), onSelect = function(key)
		if search:GetText() ~= "" then search:SetValue("", true) end
		ShowPage(key)
	end})
	nav:SetPoint("TOPLEFT")
	navContent:SetHeight(nav:GetHeight())

	local divider = Skin.Line(content, "line", true)
	divider:SetPoint("TOPLEFT", navHolder, "TOPRIGHT", T.space.sm, 0)
	divider:SetPoint("BOTTOMLEFT", navHolder, "BOTTOMRIGHT", T.space.sm, 0)

	-- the page: title, its line, the rows and the reload bar
	pageArea = CreateFrame("Frame", nil, content)
	pageArea:SetPoint("TOPLEFT", navHolder, "TOPRIGHT", T.space.lg + 2, 0)
	pageArea:SetPoint("BOTTOMRIGHT")
	title = UI.Label(pageArea, nil, "Title")
	title:SetPoint("TOPLEFT", 0, -2)
	title:SetPoint("RIGHT", -BAR_SPACE, 0)
	title:SetJustifyH("LEFT")
	desc = UI.Note(pageArea, "", WIDTH - NAV_WIDTH - 60)
	desc:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -T.space.xs)

	footer = CreateFrame("Frame", nil, pageArea)
	footer:SetPoint("BOTTOMLEFT")
	footer:SetPoint("BOTTOMRIGHT", -BAR_SPACE, 0)
	footer:SetHeight(1)
	footer:Hide()
	local tint = footer:CreateTexture(nil, "BACKGROUND")
	tint:SetAllPoints()
	tint:SetColorTexture(T.RGBA("warning", 0.10))
	local edge = Skin.Line(footer, "warning")
	edge:SetPoint("TOPLEFT")
	edge:SetPoint("TOPRIGHT")
	edge:SetAlpha(0.5)
	reloadButton = UI.Button(footer, {text = L.RELOAD, style = "primary", width = 130,
		onClick = function() F:Reload() end}) -- (in combat or when the secure one is not over it)
	-- the secure button that reloads comes over it while the mouse is on it (Core/Reload.lua)
	reloadButton:HookScript("OnEnter", function(self) F:ArmReload(self) end)
	reloadButton:SetPoint("RIGHT", -T.space.sm, 0)
	local notice = UI.Label(footer, L.RELOAD_PENDING, "Body")
	notice:SetTextColor(T.RGBA("warning"))
	notice:SetPoint("LEFT", T.space.md, 0)
	notice:SetPoint("RIGHT", reloadButton, "LEFT", -T.space.md, 0)
	notice:SetJustifyH("LEFT")

	body = CreateFrame("Frame", nil, pageArea)
	body:SetPoint("TOPLEFT", desc, "BOTTOMLEFT", 0, -T.space.md)
	body:SetPoint("RIGHT")
	body:SetPoint("BOTTOM", footer, "TOP", 0, T.space.sm)

	combat = CreateFrame("Frame", nil, pageArea)
	combat:SetPoint("TOPLEFT", body)
	combat:SetPoint("BOTTOMRIGHT")
	combat:SetFrameLevel(pageArea:GetFrameLevel() + 50)
	combat:EnableMouse(true)
	combat:EnableMouseWheel(true)
	combat:SetScript("OnMouseWheel", function() end)
	local shade = combat:CreateTexture(nil, "BACKGROUND")
	shade:SetAllPoints()
	shade:SetColorTexture(T.RGBA("overlay"))
	local combatText = UI.Label(combat, L.COMBAT_LOCK, "Heading")
	combatText:SetPoint("CENTER")
	combatText:SetWidth(360)
	combatText:SetWordWrap(true)
	combat:Hide()

	window:HookScript("OnShow", function()
		UpdateCombat(nil)
		UpdateFooter()
	end)

	S:On("Changed", function()
		local view = current and views[current]
		if not (view and view.holder:IsShown()) then return end
		-- a change that hides or shows rows (a picker): the page laid out for the rows now
		if view.signature ~= HiddenSignature(view.page) then
			ShowPage(current)
		else
			RefreshStates(view)
		end
	end)
	S:On("Reset", function()
		for _, view in pairs(views) do RefreshView(view) end
	end)
	S:On("ReloadChanged", function()
		if window:IsShown() then UpdateFooter() end
	end)
	F:RegisterEvent("PLAYER_REGEN_DISABLED", UpdateCombat)
	F:RegisterEvent("PLAYER_REGEN_ENABLED", UpdateCombat)
end

function S:Open(key, row)
	if not window then Build() end
	window:Show()
	window:Raise()
	if search:GetText() ~= "" then search:SetValue("", true) end
	local view = ShowPage(key or current or F.saved.ui.optionsPage or "general")
	if view and row then
		-- (a frame later: the scroll range is known once the page is laid out)
		C_Timer.After(0, function() Flash(view, row) end)
	end
end

function S:Close()
	if window then window:Hide() end
end

function S:Toggle()
	if window and window:IsShown() then
		window:Hide()
	else
		self:Open()
	end
end

-- Redraws the values of the page on show (an option changed from somewhere else).
function S:RefreshShown()
	local view = window and window:IsShown() and current and views[current]
	if view then RefreshView(view) end
end

function F:OpenOptions(page)
	S:Open(page)
end

-- The key binding (Bindings.xml)
function ForeverUI_ToggleOptions()
	S:Toggle()
end
