--[[
	ForeverUI - widget gallery (/foui ui)

	Every widget of the library in every state, built only when first opened, to check the
	look and the behaviour in the game. The line at the bottom shows each change a widget
	reports (onChange, onCommit, onSelect, clicks).
--]]

local _, F = ...
local T = F.Theme
local UI = F.UI

local G = {
	title = "ForeverUI · Widgets",
	tabControls = "Controls", tabType = "Text and colours", tabLists = "Lists and navigation",
	buttons = "Buttons", default = "Default", primary = "Main action", ghost = "Discreet", disabled = "Disabled",
	icons = "Icon buttons", checks = "Check boxes", checkOn = "Option on", checkOff = "Option off",
	checkDisabled = "Disabled (fixed)", checkChild = "Sub-option (follows the one above)",
	checkIcon = "With an icon", link = "Text link", section = "Collapsible section",
	sectionChanged = "Folded with changes: they still apply",
	radio = "Radio group", small = "Small", medium = "Medium", large = "Large",
	values = "Values", scale = "Scale", columns = "Columns", opacity = "Opacity (disabled)",
	text = "Text", namePlaceholder = "Type a name...", numberPlaceholder = "Digits only",
	choices = "Choices", choose = "Choose...", first = "First option", second = "Second option", third = "Third option",
	color = "Colour", colorLabel = "Highlight colour", colorAlpha = "With opacity",
	progress = "Progress", dialogs = "Dialogs", confirm = "Confirm...", prompt = "Ask a name...", delete = "Delete...",
	confirmText = "Apply the changes to every character?", promptText = "Name of the new profile:",
	deleteText = "Delete this item for good? It cannot be undone.", deleteButton = "Delete",
	fonts = "Fonts", colors = "Colour tokens", sample = "The quick fox jumps over the lazy dog 1234567890",
	nav = "Side navigation", list = "List (200 rows, recycled)", row = "Row %d", ready = "Ready.",
	tooltipTitle = "Tooltip", tooltipText = "Every widget can explain itself on hover.",
	tab = "Tab", accepted = "accepted", cancelled = "cancelled", search = "Search",
	navBags = "Bags", navChat = "Chat", navMap = "Map", navGroups = "Groups", navPlain = "No icon",
}
if GetLocale() == "ptBR" then
	G = {
		title = "ForeverUI · Widgets",
		tabControls = "Controles", tabType = "Texto e cores", tabLists = "Listas e navegação",
		buttons = "Botões", default = "Padrão", primary = "Ação principal", ghost = "Discreto", disabled = "Desligado",
		icons = "Botões de ícone", checks = "Caixas de marcar", checkOn = "Opção ligada", checkOff = "Opção desligada",
		checkDisabled = "Desligada (fixa)", checkChild = "Sub-opção (segue a de cima)",
		checkIcon = "Com ícone", link = "Link de texto", section = "Seção recolhível",
		sectionChanged = "Recolhida com mudanças: elas continuam valendo",
		radio = "Grupo de opções", small = "Pequeno", medium = "Médio", large = "Grande",
		values = "Valores", scale = "Escala", columns = "Colunas", opacity = "Opacidade (desligado)",
		text = "Texto", namePlaceholder = "Digite um nome...", numberPlaceholder = "Só números",
		choices = "Escolhas", choose = "Escolha...", first = "Primeira opção", second = "Segunda opção", third = "Terceira opção",
		color = "Cor", colorLabel = "Cor de destaque", colorAlpha = "Com opacidade",
		progress = "Progresso", dialogs = "Diálogos", confirm = "Confirmar...", prompt = "Pedir nome...", delete = "Apagar...",
		confirmText = "Aplicar as mudanças em todos os personagens?", promptText = "Nome do novo perfil:",
		deleteText = "Apagar este item de vez? Não dá para desfazer.", deleteButton = "Apagar",
		fonts = "Fontes", colors = "Cores do tema", sample = "Zebras caolhas de Java querem passar fax 1234567890",
		nav = "Navegação lateral", list = "Lista (200 linhas, recicladas)", row = "Linha %d", ready = "Pronto.",
		tooltipTitle = "Dica", tooltipText = "Todo widget pode se explicar ao passar o mouse.",
		tab = "Aba", accepted = "aceito", cancelled = "cancelado", search = "Procurar",
		navBags = "Bolsas", navChat = "Chat", navMap = "Mapa", navGroups = "Grupos", navPlain = "Sem ícone",
	}
end

local window, status
local COL = 384 -- column width: two columns and the 28 px gutter fill the 796 px of content

local function Report(what, value)
	if status then
		local shown = type(value) == "table" and ("{%.2f, %.2f, %.2f, %.2f}"):format(value[1], value[2], value[3], value[4]) or tostring(value)
		status:SetText(T.Paint("textMuted", what .. ": ") .. T.Paint("accent", shown))
	end
end

local function Row(parent, widgets, gap)
	local holder = CreateFrame("Frame", nil, parent)
	local x, height = 0, 0
	for _, widget in ipairs(widgets) do
		widget:SetParent(holder)
		widget:ClearAllPoints()
		widget:SetPoint("LEFT", x, 0)
		x = x + widget:GetWidth() + (gap or T.space.sm)
		height = math.max(height, widget:GetHeight())
	end
	holder:SetSize(math.max(1, x), height)
	return holder
end


--[[ Controls ]]--

local function BuildControls(page)
	local left = UI.Stack(page, 0, 0, T.space.md)
	left:Add(UI.Header(page, G.buttons, COL))
	local off = UI.Button(page, {text = G.disabled})
	off:SetEnabled(false)
	left:Add(Row(page, {
		UI.Button(page, {text = G.default, tooltip = {G.tooltipTitle, G.tooltipText}, onClick = function() Report(G.buttons, G.default) end}),
		UI.Button(page, {text = G.primary, style = "primary", onClick = function() Report(G.buttons, G.primary) end}),
		UI.Button(page, {text = G.ghost, style = "ghost", onClick = function() Report(G.buttons, G.ghost) end}),
		off,
	}))
	local icons = {}
	for _, name in ipairs({"close", "plus", "minus", "search", "chevron", "check"}) do
		icons[#icons + 1] = UI.IconButton(page, {icon = name, tooltip = name, onClick = function() Report(G.icons, name) end})
	end
	left:Add(Row(page, icons, T.space.xs))

	left:Add(UI.Header(page, G.checks, COL), T.space.lg)
	local child
	local parentCheck = UI.Check(page, {label = G.checkOn, value = true, onChange = function(value)
		Report(G.checkOn, value)
		child:SetEnabled(value)
	end})
	left:Add(parentCheck)
	child = UI.Check(page, {label = G.checkChild, value = true, onChange = function(value) Report(G.checkChild, value) end})
	left:Add(child, T.space.sm, 26)
	left:Add(UI.Check(page, {label = G.checkOff, onChange = function(value) Report(G.checkOff, value) end}))
	local fixed = UI.Check(page, {label = G.checkDisabled, value = true})
	fixed:SetEnabled(false)
	left:Add(fixed)
	left:Add(UI.Check(page, {label = G.checkIcon, icon = F.RoleIcon("tank"), value = true,
		onChange = function(value) Report(G.checkIcon, value) end}))
	local section = UI.Section(page, {title = G.section, height = 20, changedTip = G.sectionChanged,
		onToggle = function(self) Report(G.section, self.collapsed and "-" or "+") end})
	section:SetWidth(COL)
	section.IsChanged = function() return true end
	local link = UI.Link(section.Header, {text = G.link, onClick = function() Report(G.link, true) end})
	link:SetPoint("RIGHT", section.Header, "RIGHT")
	UI.Label(section.Content, G.sectionChanged, "Small"):SetPoint("TOPLEFT")
	left:Add(section)
	left:Add(UI.RadioGroup(page, {value = "m", onChange = function(value) Report(G.radio, value) end,
		options = {{"s", G.small}, {"m", G.medium}, {"l", G.large}}}), T.space.md)

	left:Add(UI.Header(page, G.values, COL), T.space.lg)
	left:Add(UI.Slider(page, {label = G.scale, min = 0.5, max = 2, step = 0.05, value = 1, width = COL,
		onChange = function(value) Report(G.scale, value) end,
		onCommit = function(value) Report(G.scale .. " (commit)", value) end}))
	left:Add(UI.Slider(page, {label = G.columns, min = 6, max = 24, step = 1, value = 12, width = COL,
		onChange = function(value) Report(G.columns, value) end}))
	local opacity = UI.Slider(page, {label = G.opacity, min = 0, max = 1, step = 0.1, value = 0.6, width = COL})
	opacity:SetEnabled(false)
	left:Add(opacity)

	local right = UI.Stack(page, COL + 28, 0, T.space.md)
	right:Add(UI.Header(page, G.text, COL))
	right:Add(UI.Input(page, {width = COL, placeholder = G.namePlaceholder,
		onChange = function(text) Report(G.text, text) end, onCommit = function(text) Report(G.text .. " (commit)", text) end}))
	right:Add(UI.SearchBox(page, {width = COL, onChange = function(text) Report(G.search, text) end}))
	right:Add(UI.Input(page, {width = 120, numeric = true, placeholder = G.numberPlaceholder,
		onCommit = function(text) Report(G.numberPlaceholder, text) end}))

	right:Add(UI.Header(page, G.choices, COL), T.space.lg)
	local options = {{1, G.first}, {2, G.second}, {3, G.third}}
	local offDropdown = UI.Dropdown(page, {width = 176, options = options, value = 2})
	offDropdown:SetEnabled(false)
	right:Add(Row(page, {
		UI.Dropdown(page, {width = 176, options = options, placeholder = G.choose,
			onChange = function(value) Report(G.choices, value) end}),
		offDropdown,
	}, T.space.md))

	right:Add(UI.Header(page, G.color, COL), T.space.lg)
	right:Add(Row(page, {
		UI.ColorSwatch(page, {label = G.colorLabel, color = {T.RGBA("accent")}, onChange = function(c) Report(G.colorLabel, c) end}),
		UI.ColorSwatch(page, {label = G.colorAlpha, color = {1, 0.5, 0.2, 0.6}, hasAlpha = true,
			onChange = function(c) Report(G.colorAlpha, c) end}),
	}, T.space.xl))

	right:Add(UI.Header(page, G.progress, COL), T.space.lg)
	local bars = {}
	for _, spec in ipairs({{"accent", 0.65}, {"success", 1}, {"warning", 0.35}, {"danger", 0.12}}) do
		bars[#bars + 1] = UI.ProgressBar(page, {width = 84, color = spec[1], value = spec[2]})
	end
	right:Add(Row(page, bars, T.space.sm))

	right:Add(UI.Header(page, G.dialogs, COL), T.space.lg)
	right:Add(Row(page, {
		UI.Button(page, {text = G.confirm, onClick = function()
			UI.Confirm({title = G.dialogs, text = G.confirmText,
				onAccept = function() Report(G.confirm, G.accepted) end, onCancel = function() Report(G.confirm, G.cancelled) end})
		end}),
		UI.Button(page, {text = G.prompt, onClick = function()
			UI.Confirm({text = G.promptText, input = true, placeholder = G.namePlaceholder,
				onAccept = function(text) Report(G.prompt, text) end})
		end}),
		UI.Button(page, {text = G.delete, onClick = function()
			UI.Confirm({text = G.deleteText, accept = G.deleteButton, danger = true,
				onAccept = function() Report(G.delete, G.accepted) end})
		end}),
	}))
end


--[[ Text and colours ]]--

local FONT_KEYS = {"Title", "Heading", "Body", "BodyMuted", "Small", "SmallText", "Number", "Disabled"}
local COLOR_KEYS = {
	"window", "surface", "control", "raised", "hover", "primary",
	"rim", "rimSoft", "rimStrong", "line", "edge", "edgeHover",
	"title", "text", "textMuted", "textDisabled", "accent", "accentSoft",
	"gold", "goldSoft", "success", "warning", "danger", "overlay",
}

local function BuildType(page)
	local stack = UI.Stack(page, 0, 0, T.space.sm)
	stack:Add(UI.Header(page, G.fonts, COL * 2 + 28))
	for _, key in ipairs(FONT_KEYS) do
		local holder = CreateFrame("Frame", nil, page)
		holder:SetSize(COL * 2, 20)
		local name = UI.Label(holder, key, "Small")
		name:SetPoint("LEFT")
		name:SetWidth(90)
		local sample = UI.Label(holder, G.sample, key)
		sample:SetPoint("LEFT", 96, 0)
		stack:Add(holder, T.space.xs)
	end

	stack:Add(UI.Header(page, G.colors, COL * 2 + 28), T.space.lg)
	local grid = CreateFrame("Frame", nil, page)
	local perRow, cellW, cellH = 4, 190, 30
	for index, key in ipairs(COLOR_KEYS) do
		local cell = CreateFrame("Frame", nil, grid)
		cell:SetSize(cellW - 8, cellH - 6)
		cell:SetPoint("TOPLEFT", ((index - 1) % perRow) * cellW, -math.floor((index - 1) / perRow) * cellH)
		local box = CreateFrame("Frame", nil, cell)
		box:SetSize(22, 22)
		box:SetPoint("LEFT")
		T.Skin.Box(box, "control")
		local swatch = box:CreateTexture(nil, "ARTWORK")
		swatch:SetPoint("TOPLEFT", 3, -3)
		swatch:SetPoint("BOTTOMRIGHT", -3, 3)
		swatch:SetColorTexture(T.RGBA(key))
		local label = UI.Label(cell, key, "SmallText")
		label:SetPoint("LEFT", box, "RIGHT", T.space.sm, 0)
	end
	grid:SetSize(perRow * cellW, math.ceil(#COLOR_KEYS / perRow) * cellH)
	stack:Add(grid, T.space.sm)
end


--[[ Lists and navigation ]]--

local function BuildLists(page)
	local header = UI.Header(page, G.nav, 200)
	header:SetPoint("TOPLEFT")
	local items = {
		{"bags", G.navBags, "Interface\\Icons\\INV_Misc_Bag_08"},
		{"chat", G.navChat, "Interface\\Icons\\INV_Letter_15"},
		{"map", G.navMap, "Interface\\Icons\\INV_Misc_Map_01"},
		{"groups", G.navGroups, "Interface\\Icons\\Achievement_Dungeon_Gloryofthehero"},
		{"plain", G.navPlain},
	}
	local nav = UI.SideNav(page, {width = 200, items = items, onSelect = function(key)
		for _, item in ipairs(items) do
			if item[1] == key then Report(G.nav, item[2]) end
		end
	end})
	nav:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 0, -T.space.sm)

	local listHeader = UI.Header(page, G.list)
	listHeader:SetPoint("TOPLEFT", 228, 0)
	listHeader:SetPoint("TOPRIGHT") -- (the line runs to the list's right edge)
	local list = UI.List(page, {rowHeight = 24,
		build = function(row)
			row.name = UI.Label(row, nil, "Body")
			row.name:SetPoint("LEFT", T.space.sm, 0)
			row.value = UI.Label(row, nil, "Number")
			row.value:SetPoint("RIGHT", -T.space.sm, 0)
		end,
		update = function(row, data)
			row.name:SetText(G.row:format(data.index))
			row.value:SetText(BreakUpLargeNumbers and BreakUpLargeNumbers(data.value) or data.value)
		end,
		onClick = function(_, data, mouse) Report(G.list, G.row:format(data.index) .. " · " .. mouse) end,
	})
	list:SetPoint("TOPLEFT", listHeader, "BOTTOMLEFT", 0, -T.space.sm)
	list:SetPoint("BOTTOMRIGHT", 0, 0)
	local rows = {}
	for i = 1, 200 do rows[i] = {index = i, value = i * 137} end
	list:SetData(rows)
end


--[[ Window ]]--

local function Build()
	F.saved.ui = type(F.saved.ui) == "table" and F.saved.ui or {}
	window = UI.Window({name = "ForeverUIGallery", title = G.title, width = 820, height = 690,
		store = F.saved.ui, key = "gallery", medallion = "Media/Micro/micro_collections"})

	local pages = {}
	local function Show(key)
		for name, page in pairs(pages) do page:SetShown(name == key) end
	end
	local tabList = {{"controls", G.tabControls}, {"type", G.tabType}, {"lists", G.tabLists}}
	local tabs = UI.Tabs(window.content, {tabs = tabList, onSelect = function(key)
		Show(key)
		for _, tab in ipairs(tabList) do
			if tab[1] == key then Report(G.tab, tab[2]) end
		end
	end})
	tabs:SetPoint("TOPLEFT")
	tabs:SetPoint("TOPRIGHT")

	status = UI.Label(window.content, G.ready, "Small")
	status:SetPoint("BOTTOMLEFT", 0, 0)
	status:SetPoint("BOTTOMRIGHT", -20, 0)

	for key, build in pairs({controls = BuildControls, type = BuildType, lists = BuildLists}) do
		local page = CreateFrame("Frame", nil, window.content)
		page:SetPoint("TOPLEFT", tabs, "BOTTOMLEFT", 0, -T.space.lg)
		page:SetPoint("BOTTOMRIGHT", 0, 24)
		build(page)
		pages[key] = page
	end
	Show("controls")
end

F:RegisterCommand("ui", function()
	if not window then Build() end
	window:Toggle()
end, F.L.CMD_UI)
