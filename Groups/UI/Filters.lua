--[[
	ForeverGroups: filter panel (right side of the window)

	A card of the window. Top: category, activities, Search; text filter, Role Check,
	settings. Tabs (UI.Tabs): "Filters" (groups, players, classes, more) and "Whispers".

	Ticking a box changes nothing until Search, except the text box, which
	narrows the current list as you type. The filters of the last search are
	saved and restored next session.
--]]

local _, F = ...
local ns = F.Groups

F.AddStrings({
	-- general
	SETTINGS = "Settings",
	-- search row
	CATEGORY = "Category",
	ALL_ACTIVITIES = "All activities",
	ACTIVITIES_SELECTED = "%d activities",
	NO_CATEGORIES = "No category available",
	TEXT_FILTER = "Filter results",
	TEXT_FILTER_TIP = "Narrows the current list as you type: leader, comment, activity and zone. No new search needed.",
	ROLE_CHECK = "Role check",
	ROLE_CHECK_LEADER = "Only the group leader or an assistant can start a role check.",
	-- filters
	FILTERS = "Filters",
	SECTION_CHANGED = "Changed filters in this folded section still apply.",
	SECTION_GROUPS = "Groups",
	GROUP_TANK_AVAILABLE = "Needs tank",
	GROUP_HEALER_AVAILABLE = "Needs healer",
	GROUP_DAMAGE_AVAILABLE = "Needs damage",
	GROUP_HAS_TANK = "Has tank",
	GROUP_HAS_HEALER = "Has healer",
	HIDE_GROUPS_WITH = "Hide groups with:",
	SECTION_PLAYERS = "Players",
	ROLE_TANK = "Tank",
	ROLE_HEALER = "Healer",
	ROLE_DAMAGE = "Damage",
	LEVEL = "Level",
	SECTION_CLASSES = "Player classes",
	SECTION_MORE = "More",
	PLAYSTYLE = "Playstyle",
	LANGUAGES = "Languages",
	NONE = "None",
	ALL = "All",
	DEFAULT = "Default",
	SELECTED_COUNT = "%d selected",
	CLASSES_SELECTED = "%d classes",
	SELECT_ALL = "All",
	UNSELECT_ALL = "None",
	NO_LANGUAGES = "No languages available",
	RESET = "Reset",
	MY_FILTERS = "My filters",
	SAVE_FILTER = "Save",
	DELETE = "Delete",
	MY_FILTER_PROMPT = "Name for these filters:",
	MY_FILTER_SAVED = "filters saved as \"%s\".",
	MY_FILTER_APPLIED = "filters \"%s\" applied. Click Search.",
}, {
	SETTINGS = "Opções",
	CATEGORY = "Categoria",
	ALL_ACTIVITIES = "Todas as atividades",
	ACTIVITIES_SELECTED = "%d atividades",
	NO_CATEGORIES = "Nenhuma categoria disponível",
	TEXT_FILTER = "Filtrar resultados",
	TEXT_FILTER_TIP = "Filtra a lista atual enquanto você digita: líder, comentário, atividade e zona. Não precisa buscar de novo.",
	ROLE_CHECK = "Verificar funções",
	ROLE_CHECK_LEADER = "Só o líder do grupo ou um assistente pode verificar funções.",
	FILTERS = "Filtros",
	SECTION_CHANGED = "Os filtros alterados nesta seção recolhida continuam valendo.",
	SECTION_GROUPS = "Grupos",
	GROUP_TANK_AVAILABLE = "Falta tanque",
	GROUP_HEALER_AVAILABLE = "Falta cura",
	GROUP_DAMAGE_AVAILABLE = "Falta dano",
	GROUP_HAS_TANK = "Tem tanque",
	GROUP_HAS_HEALER = "Tem cura",
	HIDE_GROUPS_WITH = "Esconder grupos com:",
	SECTION_PLAYERS = "Jogadores",
	ROLE_TANK = "Tanque",
	ROLE_HEALER = "Cura",
	ROLE_DAMAGE = "Dano",
	LEVEL = "Nível",
	SECTION_CLASSES = "Classes dos jogadores",
	SECTION_MORE = "Mais",
	PLAYSTYLE = "Estilo de jogo",
	LANGUAGES = "Idiomas",
	NONE = "Nenhuma",
	ALL = "Todos",
	DEFAULT = "Padrão",
	SELECTED_COUNT = "%d selecionados",
	CLASSES_SELECTED = "%d classes",
	SELECT_ALL = "Todas",
	UNSELECT_ALL = "Nenhuma",
	NO_LANGUAGES = "Nenhum idioma disponível",
	RESET = "Restaurar",
	MY_FILTERS = "Meus filtros",
	SAVE_FILTER = "Salvar",
	DELETE = "Excluir",
	MY_FILTER_PROMPT = "Nome para estes filtros:",
	MY_FILTER_SAVED = "filtros salvos como \"%s\".",
	MY_FILTER_APPLIED = "filtros \"%s\" aplicados. Clique em Buscar.",
})

local T = F.Theme
local Skin = T.Skin
local UI = F.UI
local L, Data

local Filters = {}
ns.Filters = Filters

local PADDING = T.space.md
local PANEL_WIDTH = 440
local COLUMN = 138
local ROW = 26
local SECTION_GAP = 10
local LEVEL_BOX = 40

local ROLE_ICON = {
	tank = F.RoleIcon("tank"),
	healer = F.RoleIcon("healer"),
	dps = F.RoleIcon("dps"),
}

local panel
local categoriesStale = false -- the finder's availability changed while the window was closed


--[[ Activities ]]--

local function UpdateActivityText()
	local selected = panel.activities
	local text
	if #selected == 0 then
		text = L.ALL_ACTIVITIES
	elseif #selected == 1 then
		text = Data:ActivityName(C_LFGList.GetActivityInfoTable(selected[1]))
	else
		text = L.ACTIVITIES_SELECTED:format(#selected)
	end
	panel.Activity:OverrideText(text)
end

local function ToggleActivity(id)
	local index = tIndexOf(panel.activities, id)
	if index then
		table.remove(panel.activities, index)
	else
		table.insert(panel.activities, id)
	end
	UpdateActivityText()
end

local function AnyInGroup(group)
	for _, id in ipairs(Data:Activities(panel.category, group)) do
		if tContains(panel.activities, id) then return true end
	end
	return false
end

local function SetGroup(group, selected)
	for _, id in ipairs(Data:Activities(panel.category, group)) do
		local index = tIndexOf(panel.activities, id)
		if selected and not index then
			table.insert(panel.activities, id)
		elseif not selected and index then
			table.remove(panel.activities, index)
		end
	end
	UpdateActivityText()
end

local function SetupActivityMenu()
	panel.Activity:SetupMenu(function(dropdown, root)
		root:SetTag("MENU_FOREVERGROUPS_ACTIVITY")
		if (panel.category or 0) <= 0 then
			dropdown:SetEnabled(false)
			return
		end
		dropdown:SetEnabled(true)
		local function IsSelected(id) return tContains(panel.activities, id) end
		local activities = Data:Activities(panel.category)
		if #activities == 0 then return end
		local organized, infos, groups = Data:OrganizeActivities(activities)
		for _, group in ipairs(groups) do
			local ids = organized[group]
			if group == 0 then
				for _, id in ipairs(ids) do
					root:CreateCheckbox(Data:ActivityMenuText(infos[id]), IsSelected, ToggleActivity, id)
				end
			else
				local parent = root:CreateCheckbox(C_LFGList.GetActivityGroupInfo(group) or "?",
					function() return AnyInGroup(group) end,
					function() SetGroup(group, not AnyInGroup(group)) end, group)
				local nest = #groups > 1
				for _, id in ipairs(ids) do
					local text = Data:ActivityMenuText(infos[id])
					if nest then
						parent:CreateCheckbox(text, IsSelected, ToggleActivity, id)
					else
						root:CreateCheckbox("   " .. text, IsSelected, ToggleActivity, id)
					end
				end
			end
		end
	end)
	UpdateActivityText()
end


--[[ Categories ]]--

local SelectCategory

local function SetupCategoryMenu()
	panel.Category:SetupMenu(function(_, root)
		root:SetTag("MENU_FOREVERGROUPS_CATEGORY")
		local categories = Data:Categories()
		if #categories == 0 then
			root:CreateTitle(L.NO_CATEGORIES)
			return
		end
		for _, category in ipairs(categories) do
			root:CreateRadio(category.name, function(id) return panel.category == id end, SelectCategory, category.id)
		end
	end)
end

-- The chosen category's name on the dropdown (or "Category" while there is none).
local function UpdateCategoryText()
	for _, category in ipairs(Data:Categories()) do
		if category.id == panel.category then
			panel.Category:OverrideText(category.name)
			return
		end
	end
	panel.Category:OverrideText(L.CATEGORY)
end

function SelectCategory(id)
	if panel.category ~= id then
		panel.activities = {}
	end
	panel.category = id
	SetupCategoryMenu()
	UpdateCategoryText()
	SetupActivityMenu()
	Filters:UpdateSearchButton()
end

-- Picks the saved (or first) category so the first click can already be Search.
local function SelectDefaultCategory()
	local categories = Data:Categories()
	local wanted = panel.category or ns.db.category
	for _, category in ipairs(categories) do
		if category.id == wanted then
			return SelectCategory(wanted)
		end
	end
	SelectCategory(categories[1] and categories[1].id or 0)
end


--[[ Reading and writing the boxes ]]--

local function Snapshot()
	local filters = Data:DefaultFilters()
	for key, check in pairs(panel.groupChecks) do filters.group[key] = check:GetChecked() or nil end
	for key, check in pairs(panel.roleChecks) do filters.roles[key] = check:GetChecked() and true or false end
	for class, check in pairs(panel.classChecks) do filters.classes[class] = check:GetChecked() and true or false end
	filters.hideClasses = CopyTable(panel.hideClasses)
	filters.playstyles = CopyTable(panel.playstyles)
	filters.languages = CopyTable(panel.languages)
	panel.Level:FixLevelRange()
	local low, high = panel.Level:GetLevelRange()
	filters.levelMin, filters.levelMax = low or 0, high or 0
	return filters
end

local function SetLevelBox(box, value)
	if value and value > 0 then box:SetNumber(value) else box:SetText("") end
end

local UpdateDropdownTexts, RefreshSections

local function Apply(filters)
	filters = Data:CleanFilters(filters)
	for key, check in pairs(panel.groupChecks) do check:SetChecked(filters.group[key] == true) end
	for key, check in pairs(panel.roleChecks) do check:SetChecked(filters.roles[key] == true) end
	for class, check in pairs(panel.classChecks) do check:SetChecked(filters.classes[class] == true) end
	panel.hideClasses = filters.hideClasses
	panel.playstyles = filters.playstyles
	panel.languages = filters.languages
	SetLevelBox(panel.Level.MinLevel, filters.levelMin)
	SetLevelBox(panel.Level.MaxLevel, filters.levelMax)
	UpdateDropdownTexts()
	RefreshSections()
end

function Filters:Reset()
	Apply(nil)
end


--[[ Multi-choice dropdowns: hidden classes, playstyles, languages ]]--

local function CountSet(set)
	local count, last = 0, nil
	for key, value in pairs(set) do
		if value then count, last = count + 1, key end
	end
	return count, last
end

function UpdateDropdownTexts()
	local count, only = CountSet(panel.hideClasses)
	if count == 0 or count == #ns.classes then
		panel.HideClasses:OverrideText(L.NONE)
	elseif count == 1 then
		panel.HideClasses:OverrideText(ns.ClassName(only))
	else
		panel.HideClasses:OverrideText(L.CLASSES_SELECTED:format(count))
	end

	count, only = CountSet(panel.playstyles)
	if count == 0 or count == #Data.playstyles then
		panel.Playstyle:OverrideText(L.ALL)
	elseif count == 1 then
		for _, style in ipairs(Data.playstyles) do
			if style.key == only then panel.Playstyle:OverrideText(Data:PlaystyleName(style.value)) end
		end
	else
		panel.Playstyle:OverrideText(L.SELECTED_COUNT:format(count))
	end

	local offered, locked = Data:Languages()
	local names = {}
	for _, code in ipairs(offered) do
		if locked[code] or panel.languages[code] then names[#names + 1] = Data:LanguageName(code) end
	end
	panel.Languages:OverrideText(#names == 0 and L.DEFAULT or #names <= 2 and table.concat(names, ", ")
		or L.SELECTED_COUNT:format(#names))
end

local function SetupMultiMenus()
	local function Toggle(set)
		return function(key)
			panel[set][key] = not panel[set][key] or nil
			UpdateDropdownTexts()
			RefreshSections()
		end
	end

	panel.HideClasses:SetupMenu(function(_, root)
		root:SetTag("MENU_FOREVERGROUPS_HIDE_CLASSES")
		root:CreateButton(L.UNSELECT_ALL, function()
			wipe(panel.hideClasses)
			UpdateDropdownTexts()
			RefreshSections()
			return MenuResponse and MenuResponse.Refresh
		end)
		for _, class in ipairs(ns.classes) do
			local color = RAID_CLASS_COLORS[class]
			local text = color and color:WrapTextInColorCode(ns.ClassName(class)) or ns.ClassName(class)
			local entry = root:CreateCheckbox(text, function(key) return panel.hideClasses[key] == true end,
				Toggle("hideClasses"), class)
			local icon = ns.ClassIcon(class)
			entry:AddInitializer(function(button) F.SkinKit.MenuEntryIcon(button, icon, 16) end)
		end
	end)

	panel.Playstyle:SetupMenu(function(_, root)
		root:SetTag("MENU_FOREVERGROUPS_PLAYSTYLE")
		for _, style in ipairs(Data.playstyles) do
			if style.value then
				root:CreateCheckbox(Data:PlaystyleName(style.value),
					function(key) return panel.playstyles[key] == true end, Toggle("playstyles"), style.key)
			end
		end
	end)

	panel.Languages:SetupMenu(function(_, root)
		root:SetTag("MENU_FOREVERGROUPS_LANGUAGES")
		local offered, locked = Data:Languages()
		if #offered == 0 then
			root:CreateTitle(L.NO_LANGUAGES)
			return
		end
		for _, code in ipairs(offered) do
			local box = root:CreateCheckbox(Data:LanguageName(code),
				function(key) return locked[key] or panel.languages[key] == true end,
				function(key)
					if not locked[key] then Toggle("languages")(key) end
				end, code)
			if locked[code] then box:SetEnabled(false) end
		end
	end)
end


--[[ Sections ]]--

local function ChecksChanged(checks, default)
	for key, check in pairs(checks) do
		if (check:GetChecked() and true or false) ~= default(key) then return true end
	end
	return false
end

local function LayOutSections()
	local above = panel.SectionsTop
	for _, section in ipairs(panel.sections) do
		section:ClearAllPoints()
		section:SetPoint("TOPLEFT", above, "BOTTOMLEFT", 0, above == panel.SectionsTop and 0 or -SECTION_GAP)
		section:SetPoint("RIGHT", panel, "RIGHT", -PADDING, 0)
		above = section
	end
end

function RefreshSections()
	for _, section in ipairs(panel.sections) do section:Refresh() end
end

local function NewSection(key, title, rows)
	local section = UI.Section(panel, {title = title, height = rows * ROW + 2, changedTip = L.SECTION_CHANGED,
		onToggle = function(self)
			ns.db.collapsed[key] = self.collapsed or nil
			LayOutSections()
		end})
	section.key = key
	table.insert(panel.sections, section)
	return section
end

-- (a check is 20 high: centred in its 26-pixel row)
local function Cell(section, column, row)
	return (column - 1) * COLUMN, -(row - 1) * ROW - (ROW - 20) / 2
end

local function HeaderLinks(section, links)
	local right
	for index = #links, 1, -1 do
		local link = links[index]
		if right then
			local separator = UI.Divider(section.Header)
			separator:SetPoint("RIGHT", right, "LEFT", -4, 0)
			link:SetPoint("RIGHT", separator, "LEFT", -4, 0)
			link.Separator = separator
		else
			link:SetPoint("RIGHT", section.Header, "RIGHT", 0, 0)
		end
		link:SetFrameLevel(section.Header:GetFrameLevel() + 2)
		right = link
	end
end


--[[ My filters ]]--

-- The name of the filters to save, in the ForeverUI dialog (Enter saves, Escape cancels).
-- A name that cannot be used is reported and asked again, with the text typed.
local function AskFilterName(value)
	UI.Confirm({title = L.MY_FILTERS, text = L.MY_FILTER_PROMPT, accept = SAVE or OKAY,
		input = true, value = value or "", maxLetters = Data.MY_FILTER_NAME_MAX,
		onAccept = function(name)
			name = name or ""
			local problem = Data:MyFilterProblem(name)
			if problem then
				ns:Print(problem)
				AskFilterName(name)
				return
			end
			Data:SaveMyFilter(name, Snapshot())
			ns:Print(L.MY_FILTER_SAVED:format(strtrim(name)))
			Filters:UpdateMyFilters()
		end})
end

function Filters:UpdateMyFilters()
	local count = #ns.db.myFilters
	panel.MyFilters:SetShown(count > 0)
	if panel.MyFilters.Separator then panel.MyFilters.Separator:SetShown(count > 0) end
	panel.SaveFilter:SetEnabled(count < Data.MY_FILTERS_MAX)
end

local function SetupMyFiltersMenu()
	panel.MyFilters:SetupMenu(function(_, root)
		root:SetTag("MENU_FOREVERGROUPS_MY_FILTERS")
		for _, entry in ipairs(ns.db.myFilters) do
			root:CreateButton(entry.name, function()
				Apply(entry.filters)
				ns:Print(L.MY_FILTER_APPLIED:format(entry.name))
			end)
		end
		root:CreateDivider()
		local delete = root:CreateButton(DELETE or L.DELETE)
		for _, entry in ipairs(ns.db.myFilters) do
			delete:CreateButton(entry.name, function()
				Data:DeleteMyFilter(entry.name)
				Filters:UpdateMyFilters()
			end)
		end
	end)
end


--[[ Search row ]]--

function Filters:UpdateSearchButton()
	if not panel then return end
	panel.Search:SetEnabled(not Data.searching and (panel.category or 0) > 0)
end

local function CanRoleCheck()
	local inGroup = IsInGroup()
	if not ns.canaccess(inGroup) then return true end
	if not inGroup then return false end
	local leader, assistant = UnitIsGroupLeader("player"), UnitIsGroupAssistant("player")
	if not ns.canaccess(leader) or not ns.canaccess(assistant) then return true end
	return leader or assistant
end

local function UpdateRoleCheck()
	-- (a boolean: the widget's SetEnabled takes nil as "on")
	panel.RoleCheck:SetEnabled((not panel.RoleCheck.cooling and CanRoleCheck()) and true or false)
end


--[[ Build ]]--

local function BuildSearchRow()
	panel.Category = UI.Dropdown(panel, {width = 128, placeholder = L.CATEGORY})
	panel.Category:SetPoint("TOPLEFT", PADDING, -PADDING)
	panel.Activity = UI.Dropdown(panel, {width = 180, placeholder = L.ALL_ACTIVITIES})
	panel.Activity:SetPoint("LEFT", panel.Category, "RIGHT", 6, 0)

	-- the window's main action
	local search = UI.Button(panel, {text = SEARCH or L.SEARCH, style = "primary", width = 96,
		onClick = function()
			Data:Search(panel.category, CopyTable(panel.activities), Snapshot())
			Filters:UpdateSearchButton()
		end})
	search:RegisterForClicks("LeftButtonUp")
	search:SetPoint("LEFT", panel.Activity, "RIGHT", 6, 0)
	panel.Search = search

	local gear = UI.IconButton(panel, {icon = "cog", size = T.size.iconButton, -- (the theme's gear)
		iconSize = T.size.icon, tooltip = L.SETTINGS, onClick = function() ns:OpenSettings() end})
	gear:RegisterForClicks("LeftButtonUp")
	gear:SetPoint("TOPRIGHT", search, "BOTTOMRIGHT", 0, -8)

	local roleCheck = UI.Button(panel, {text = L.ROLE_CHECK, width = 130, sound = false,
		onClick = function(self)
			if self.cooling or not CanRoleCheck() then return end
			T.Play("click")
			InitiateRolePoll()
			self.cooling = true
			UpdateRoleCheck()
			C_Timer.After(2, function()
				self.cooling = false
				UpdateRoleCheck()
			end)
		end})
	roleCheck:RegisterForClicks("LeftButtonUp")
	roleCheck:SetPoint("RIGHT", gear, "LEFT", -8, 0)
	roleCheck:SetMotionScriptsWhileDisabled(true)
	roleCheck:HookScript("OnEnter", function(self)
		if not CanRoleCheck() then UI.ShowTooltip(self, L.ROLE_CHECK, L.ROLE_CHECK_LEADER) end
	end)
	roleCheck:HookScript("OnLeave", GameTooltip_Hide)
	panel.RoleCheck = roleCheck
	-- (only while the window shows: its OnShow reads them again)
	for _, event in ipairs({"GROUP_ROSTER_UPDATE", "PARTY_LEADER_CHANGED", "PLAYER_ROLES_ASSIGNED"}) do
		ns:RegisterEvent(event, function() if panel and panel:IsVisible() then UpdateRoleCheck() end end)
	end

	-- narrows the current list as the player types (no new search)
	local text = UI.SearchBox(panel, {placeholder = L.TEXT_FILTER, tooltip = {L.TEXT_FILTER, L.TEXT_FILTER_TIP},
		onChange = function(value) ns.List:SetQuery(value) end})
	text:SetPoint("TOPLEFT", panel.Category, "BOTTOMLEFT", 0, -8)
	text:SetPoint("RIGHT", roleCheck, "LEFT", -8, 0)
	panel.Text = text
end

local function BuildGroupSection()
	local section = NewSection("groups", L.SECTION_GROUPS, 3)
	local content = section.Content
	panel.groupChecks = {}
	local cells = {
		{"tankAvailable", "tank", L.GROUP_TANK_AVAILABLE, 1, 1},
		{"healerAvailable", "healer", L.GROUP_HEALER_AVAILABLE, 2, 1},
		{"damageAvailable", "dps", L.GROUP_DAMAGE_AVAILABLE, 3, 1},
		{"hasTank", "tank", L.GROUP_HAS_TANK, 1, 2},
		{"hasHealer", "healer", L.GROUP_HAS_HEALER, 2, 2},
	}
	for _, cell in ipairs(cells) do
		local check = UI.Check(content, {icon = ROLE_ICON[cell[2]], label = cell[3], width = COLUMN - 6, onChange = function() section:Refresh() end})
		check:SetPoint("TOPLEFT", Cell(section, cell[4], cell[5]))
		panel.groupChecks[cell[1]] = check
	end
	local label = UI.Label(content, L.HIDE_GROUPS_WITH, "Body")
	label:SetPoint("TOPLEFT", 4, -2 * ROW - 6)
	panel.HideClasses = UI.Dropdown(content, {width = 170})
	panel.HideClasses:SetPoint("LEFT", label, "RIGHT", 8, 0)

	section.IsChanged = function()
		return ChecksChanged(panel.groupChecks, function() return false end) or next(panel.hideClasses) ~= nil
	end

	-- header: My filters v | Save | Reset
	local my = CreateFrame("DropdownButton", nil, section.Header)
	Skin.Box(my, "ghost")
	local myLabel = UI.Label(my, L.MY_FILTERS, "Small")
	myLabel:SetPoint("LEFT", T.space.sm, 0)
	local chevron = Skin.Glyph(my, "chevron", 10, "OVERLAY", nil, "textMuted")
	chevron:SetPoint("LEFT", myLabel, "RIGHT", 3, 0)
	my:SetSize(math.ceil(myLabel:GetUnboundedStringWidth()) + 3 + 10 + T.space.sm * 2, 16)
	local function PaintMy(hover)
		local token = hover and "text" or "textMuted"
		myLabel:SetTextColor(T.RGBA(token))
		chevron:SetVertexColor(T.RGBA(token))
		Skin.SetState(my, hover and "hover" or "normal")
	end
	my:HookScript("OnEnter", function() PaintMy(true) end)
	my:HookScript("OnLeave", function() PaintMy(false) end)
	PaintMy(false)
	panel.MyFilters = my
	panel.SaveFilter = UI.Link(section.Header, {text = L.SAVE_FILTER, onClick = function() AskFilterName() end})
	local reset = UI.Link(section.Header, {text = L.RESET, onClick = function() Filters:Reset() end})
	HeaderLinks(section, {panel.MyFilters, panel.SaveFilter, reset})
end

-- Two level boxes, "from" and "to" (empty: no limit), with the calls the filters read.
local function LevelRange(parent, onChange)
	local range = CreateFrame("Frame", nil, parent)
	range:SetSize(LEVEL_BOX * 2 + 20, T.size.control)
	local function Box()
		local box = UI.Input(range, {width = LEVEL_BOX, numeric = true, maxLetters = 2, onChange = onChange})
		box:SetJustifyH("CENTER")
		box:SetTextInsets(4, 4, 0, 0)
		return box
	end
	range.MinLevel = Box()
	range.MinLevel:SetPoint("LEFT")
	local dash = UI.Label(range, "-", "Body")
	dash:SetPoint("LEFT", range.MinLevel, "RIGHT", 6, 0)
	range.MaxLevel = Box()
	range.MaxLevel:SetPoint("LEFT", dash, "RIGHT", 6, 0)
	range.MinLevel:SetScript("OnTabPressed", function() range.MaxLevel:SetFocus() end)
	range.MaxLevel:SetScript("OnTabPressed", function() range.MinLevel:SetFocus() end)

	-- nil for an empty box
	function range:GetLevelRange()
		return tonumber(self.MinLevel:GetText()), tonumber(self.MaxLevel:GetText())
	end

	-- "30 - 20" becomes "20 - 30"
	function range:FixLevelRange()
		local low, high = self:GetLevelRange()
		if low and high and low > 0 and high > 0 and low > high then
			self.MinLevel:SetNumber(high)
			self.MaxLevel:SetNumber(low)
		end
	end
	return range
end

local function BuildPlayerSection()
	local section = NewSection("roles", L.SECTION_PLAYERS, 2)
	local content = section.Content
	panel.roleChecks = {}
	local roles = {{"tank", L.ROLE_TANK}, {"healer", L.ROLE_HEALER}, {"dps", L.ROLE_DAMAGE}}
	for index, role in ipairs(roles) do
		local check = UI.Check(content, {icon = ROLE_ICON[role[1]], label = role[2], width = COLUMN - 6, onChange = function() section:Refresh() end})
		check:SetPoint("TOPLEFT", Cell(section, index, 1))
		panel.roleChecks[role[1]] = check
	end
	local label = UI.Label(content, L.LEVEL, "Body")
	label:SetPoint("TOPLEFT", 4, -ROW - 6)
	local range = LevelRange(content, function() section:Refresh() end)
	range:SetPoint("LEFT", label, "RIGHT", 8, 0)
	panel.Level = range

	section.IsChanged = function()
		local low, high = range:GetLevelRange()
		return ChecksChanged(panel.roleChecks, function() return true end) or (low or 0) > 0 or (high or 0) > 0
	end
end

local function BuildClassSection()
	-- (three to a row, as many rows as the client's classes need)
	local section = NewSection("classes", L.SECTION_CLASSES, math.ceil(#ns.classes / 3))
	local content = section.Content
	panel.classChecks = {}
	for index, class in ipairs(ns.classes) do
		local color = RAID_CLASS_COLORS[class]
		local check = UI.Check(content, {icon = ns.ClassIcon(class), label = ns.ClassName(class), width = COLUMN - 6, onChange = function() section:Refresh() end})
		if color then check.fuiLabel:SetTextColor(color.r, color.g, color.b) end
		check:SetPoint("TOPLEFT", Cell(section, (index - 1) % 3 + 1, math.floor((index - 1) / 3) + 1))
		panel.classChecks[class] = check
	end
	local function SetAll(value)
		for _, check in pairs(panel.classChecks) do check:SetChecked(value) end
		section:Refresh()
	end
	HeaderLinks(section, {
		UI.Link(section.Header, {text = L.SELECT_ALL, onClick = function() SetAll(true) end}),
		UI.Link(section.Header, {text = L.UNSELECT_ALL, onClick = function() SetAll(false) end}),
	})
	section.IsChanged = function()
		return ChecksChanged(panel.classChecks, function() return true end)
	end
end

local function BuildMoreSection()
	local section = NewSection("more", L.SECTION_MORE, 2)
	local content = section.Content
	local function Row(index, text, width)
		local label = UI.Label(content, text, "Body")
		label:SetPoint("TOPLEFT", 4, -(index - 1) * ROW - 6)
		label:SetWidth(90)
		label:SetJustifyH("LEFT")
		local dropdown = UI.Dropdown(content, {width = width})
		dropdown:SetPoint("LEFT", label, "RIGHT", 4, 0)
		return dropdown
	end
	panel.Playstyle = Row(1, L.PLAYSTYLE, 220)
	panel.Languages = Row(2, L.LANGUAGES, 220)
	section.IsChanged = function()
		return next(panel.playstyles) ~= nil or next(panel.languages) ~= nil
	end
end

-- Shows the sections of a tab ("filters" or "whispers").
local function SetTab(key)
	panel.currentTab = key
	local filters = key == panel.filtersTab
	for _, section in ipairs(panel.sections) do section:SetShown(filters) end
	panel.WhispersHeader:SetShown(not filters)
	panel.Log:SetShown(not filters)
	if key == panel.whispersTab then ns.Whispers:MarkRead() end
	Filters:UpdateBadge()
end

local function BuildTabs(log)
	panel.filtersTab, panel.whispersTab = "filters", "whispers"
	local tabs = UI.Tabs(panel, {tabs = {{panel.filtersTab, L.FILTERS}, {panel.whispersTab, L.WHISPERS}},
		selected = panel.filtersTab, onSelect = SetTab})
	tabs:SetPoint("TOPLEFT", panel.Text, "BOTTOMLEFT", 0, -8)
	tabs:SetPoint("RIGHT", panel, "RIGHT", -PADDING, 0)
	panel.TabSystem = tabs

	local top = CreateFrame("Frame", nil, panel)
	top:SetPoint("TOPLEFT", tabs, "BOTTOMLEFT", 0, -8)
	top:SetSize(1, 1)
	panel.SectionsTop = top

	local whispers = UI.Section(panel, {title = L.WHISPERS, static = true})
	whispers:SetPoint("TOPLEFT", top, "BOTTOMLEFT")
	whispers:SetPoint("RIGHT", panel, "RIGHT", -PADDING, 0)
	HeaderLinks(whispers, {UI.Link(whispers.Header, {text = L.CLEAR, onClick = function() ns.Whispers:Clear() end})})
	log:SetPoint("TOPLEFT", whispers.Rule, "BOTTOMLEFT", 0, -6)
	log:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -PADDING + 4, PADDING)
	panel.WhispersHeader, panel.Log = whispers, log

	-- unread whispers: a small counter on the Whispers tab (a state: cyan)
	for _, button in ipairs(tabs.fuiTabs) do
		if button.fuiKey == panel.whispersTab then
			local badge = T.Text(button, "Small", "OVERLAY")
			badge:SetPoint("TOPRIGHT", -4, -3)
			badge:SetTextColor(T.RGBA("accent"))
			panel.Badge = badge
		end
	end
end

function Filters:UpdateBadge()
	if not panel or not panel.Badge then return end
	local unread = ns.Whispers.unread
	panel.Badge:SetText(unread > 0 and unread or "")
end

function Filters:Create(parent)
	L, Data = ns.L, ns.Data
	panel = CreateFrame("Frame", nil, parent)
	Skin.Box(panel, "card")
	panel:SetWidth(PANEL_WIDTH)
	panel.activities = {}
	panel.sections = {}
	panel.hideClasses, panel.playstyles, panel.languages = {}, {}, {}

	BuildSearchRow()
	BuildTabs(ns.WhisperLog:Create(panel))
	BuildGroupSection()
	BuildPlayerSection()
	BuildClassSection()
	BuildMoreSection()
	for _, section in ipairs(panel.sections) do
		section:SetCollapsed(ns.db.collapsed[section.key])
	end
	LayOutSections()
	SetTab(panel.filtersTab)

	SetupMultiMenus()
	SetupMyFiltersMenu()
	SetupCategoryMenu()
	Apply(ns.db.filters)
	SelectDefaultCategory()
	self:UpdateMyFilters()
	self:UpdateBadge()
	UpdateRoleCheck()

	Data.selectedActivities = function() return CopyTable(panel.activities) end

	ns:On("SearchStarted", function() Filters:UpdateSearchButton() end)
	ns:On("SearchFinished", function() Filters:UpdateSearchButton() end)
	-- (with the window closed the categories are only marked: its OnShow picks them again)
	ns:On("Availability", function()
		if panel:IsVisible() then SelectDefaultCategory() else categoriesStale = true end
	end)
	ns:On("LevelsChanged", function()
		panel.activities = {}
		SelectDefaultCategory()
	end)
	ns:On("WhisperReceived", function()
		if panel:IsVisible() and panel.currentTab == panel.whispersTab then
			ns.Whispers:MarkRead()
		end
		Filters:UpdateBadge()
	end)
	ns:On("WhispersRead", function() Filters:UpdateBadge() end)
	ns:On("WhispersChanged", function() Filters:UpdateBadge() end)
	panel:HookScript("OnShow", function()
		-- the finder may have loaded since the panel was built, or its availability changed
		if categoriesStale or (panel.category or 0) <= 0 then
			categoriesStale = false
			SelectDefaultCategory()
		end
		UpdateRoleCheck()
		if panel.currentTab == panel.whispersTab then ns.Whispers:MarkRead() end
		Filters:UpdateBadge()
	end)
	return panel
end
