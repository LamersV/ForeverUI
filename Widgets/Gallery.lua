--[[
	ForeverUI - widget gallery (/foui ui)

	Every widget of the library in every state, built only when first opened, to check the
	look and the behaviour in the game. The line at the bottom shows each change a widget
	reports (onChange, onCommit, onSelect, clicks).

	UI.GalleryPage(key, title, build)   one more page, for a layer above the widgets (the Kit's
	                                    own windows' recipes: Blizzard/Window.lua); build(page,
	                                    report(what, value), G) the first time the gallery opens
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
	tabWindows = "Own windows", tabKit = "Kit",
	recipes = "List: section headers, selection, column names", empty = "Empty list", emptyText = "Nothing here.",
	card = "Detail card (click a row)", colName = "Name", colLevel = "Lvl", colZone = "Zone",
	groupOn = "Online", groupOff = "Offline", note = "Note", noteEmpty = "No note.", whisper = "Whisper",
	invite = "Invite", copy = "Copy name", remove = "Remove", textBar = "Progress with text",
	quantity = "Quantity", max = "Max", maxTip = "As many as allowed (20).", textArea = "Text of several lines",
	textHint = "Type a few lines...", titleLink = "Title link", titleLinkTip = "UI.Window's titleLink (\"Game window\").",
	sideTabs = "Kit.OwnSideTabs: an own window's pages as side bookmarks", tabA = "Members", tabB = "Chat",
	tabC = "Requests (with a count)",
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
		tabWindows = "Janelas próprias", tabKit = "Kit",
		recipes = "Lista: cabeçalhos de seção, seleção, nomes das colunas", empty = "Lista vazia", emptyText = "Nada aqui.",
		card = "Ficha lateral (clique numa linha)", colName = "Nome", colLevel = "Nv", colZone = "Zona",
		groupOn = "Online", groupOff = "Desconectados", note = "Nota", noteEmpty = "Sem nota.", whisper = "Sussurrar",
		invite = "Convidar", copy = "Copiar nome", remove = "Remover", textBar = "Progresso com texto",
		quantity = "Quantidade", max = "Máx.", maxTip = "Quantos der (20).", textArea = "Texto de várias linhas",
		textHint = "Digite algumas linhas...", titleLink = "Link do título", titleLinkTip = "O titleLink do UI.Window (\"Janela do jogo\").",
		sideTabs = "Kit.OwnSideTabs: as páginas de uma janela própria como marcadores laterais", tabA = "Membros", tabB = "Chat",
		tabC = "Pedidos (com contador)",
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

local FONT_KEYS = {"Title", "Heading", "Body", "BodyMuted", "Small", "SmallText", "SmallTitle", "Number", "Disabled"}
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


--[[ Own windows: the recipes the own windows share ]]--

local WINDOW_ROWS = {
	{"Arthas", 60, "Orgrimmar", true}, {"Jaina", 58, "Ventobravo", true}, {"Thrall", 60, "Durotar", true},
	{"Sylvanas", 55, "Undercity", false}, {"Varian", 60, "Ventobravo", false}, {"Tyrande", 42, "Darnassus", false},
}

local function BuildWindows(page)
	local holder = CreateFrame("Frame", nil, page)
	holder:SetPoint("TOPLEFT")
	holder:SetSize(COL * 2 + 28, 300)
	local header = UI.Header(holder, G.recipes)
	header:SetPoint("TOPLEFT")
	header:SetPoint("TOPRIGHT", -160, 0) -- (the "Empty list" check at its right)

	-- a list with folding headers, the selection, sortable column names and a card that narrows it
	local cols = UI.Columns({{"name", 0, 1, 120}, {"level", 44, 2}, {"zone", 140, 3}})
	local state = {sort = "name", desc = false, folded = {}, empty = false}
	local list, card
	local function Fill()
		local view = {}
		if not state.empty then
			for _, online in ipairs({true, false}) do
				local items = {}
				for _, spec in ipairs(WINDOW_ROWS) do
					if spec[4] == online then items[#items + 1] = {name = spec[1], level = spec[2], zone = spec[3]} end
				end
				table.sort(items, function(a, b)
					if state.desc then return a[state.sort] > b[state.sort] end
					return a[state.sort] < b[state.sort]
				end)
				local key = online and "on" or "off"
				view[#view + 1] = {header = true, text = online and G.groupOn or G.groupOff, count = #items,
					right = online and ("%d / %d"):format(#items, #WINDOW_ROWS) or nil, folded = state.folded[key] == true, key = key}
				if not state.folded[key] then
					for _, item in ipairs(items) do view[#view + 1] = item end
				end
			end
		end
		list:SetData(view)
		list:SetEmptyText(G.emptyText)
	end
	list = UI.List(holder, {rowHeight = T.size.row, spacing = 0, headers = true,
		selected = function(item) return state.selected == item.name end,
		build = function(row, body)
			for _, key in ipairs({"name", "level", "zone"}) do
				row[key] = UI.Label(body, nil, key == "level" and "Number" or "Body")
				row[key]:SetWordWrap(false)
			end
		end,
		update = function(row, item)
			cols:Place(row)
			row.name:SetText(item.name)
			row.level:SetText(item.level)
			row.zone:SetText(item.zone)
		end,
		onClick = function(_, item)
			if item.header then
				state.folded[item.key] = not item.folded
				Report(G.recipes, item.text .. (item.folded and " +" or " -"))
				Fill()
				return
			end
			state.selected = state.selected ~= item.name and item.name or nil
			list:Refresh()
			card:Open(state.selected ~= nil)
			if state.selected then
				card.name:SetText(item.name)
				card.sub:SetText(item.zone)
				card.line:SetText(G.colLevel .. " " .. item.level)
				card:SetBlock(card.note, "", G.noteEmpty)
				card:PlaceLinks()
			end
			Report(G.card, state.selected or "-")
		end})
	list:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 0, -(T.space.sm + T.size.controlSmall))
	list:SetPoint("BOTTOMRIGHT")
	cols:Head(list, {name = G.colName, level = G.colLevel, zone = G.colZone}, {sort = {
		get = function() return state.sort, state.desc end,
		onClick = function(key)
			if state.sort == key then state.desc = not state.desc else state.sort, state.desc = key, false end
			cols.head:Paint()
			Report(G.colName, key .. (state.desc and " (desc)" or " (asc)"))
			Fill()
		end}})
	card = UI.DetailCard(holder, {list = list, top = -(T.size.textLine + T.space.sm),
		onClose = function()
			state.selected = nil
			list:Refresh()
			card:Open(false)
		end})
	card.icon:SetTexture(F.ClassIcon("MAGE"))
	card.line = card:AddLine("Body")
	card:AddRule()
	card.note = card:AddBlock(G.note, {G.text, function() Report(G.note, G.text) end})
	card:AddLinks({{"copy", G.copy, function() Report(G.card, G.copy) end}, {"remove", G.remove, function() Report(G.card, G.remove) end}})
	card:AddButtons({G.whisper, function() Report(G.card, G.whisper) end}, {G.invite, function() Report(G.card, G.invite) end})
	local empty = UI.Check(page, {label = G.empty, onChange = function(value)
		state.empty = value
		Fill()
	end})
	empty:SetPoint("TOPRIGHT", holder, "TOPRIGHT", 0, 0)
	Fill()
	holder:SetScript("OnShow", function() cols:Refit(list) end)

	-- progress with a text, quantity, text of several lines
	local left = UI.Stack(page, 0, -(300 + T.space.lg), T.space.md)
	left:Add(UI.Header(page, G.textBar, COL))
	local bar = UI.ProgressBar(page, {width = COL, height = 16, text = true, value = 0.4})
	bar:SetText("40 / 100")
	bar:EnableMouse(true)
	bar:SetScript("OnMouseUp", function(self)
		local value = ((self:GetValue() or 0) + 0.15) % 1.05
		self:SetValue(math.min(value, 1))
		self:SetText(("%d / 100"):format(math.min(value, 1) * 100))
		self:SetColor(value >= 1 and "warning" or "accent")
		Report(G.textBar, self.text:GetText())
	end)
	left:Add(bar)
	left:Add(UI.Header(page, G.quantity, COL), T.space.lg)
	left:Add(UI.Quantity(page, {step = 5, max = function() return 20 end, maxText = G.max, maxTip = G.maxTip,
		onChange = function(value) Report(G.quantity, value) end}))

	local right = UI.Stack(page, COL + 28, -(300 + T.space.lg), T.space.md)
	right:Add(UI.Header(page, G.textArea, COL))
	local area = UI.TextArea(page, {placeholder = G.textHint, maxLetters = 255, count = true,
		onChange = function(text) Report(G.textArea, #text) end})
	area:SetSize(COL, 96)
	right:Add(area)
end


--[[ Pages of the layers above (UI.GalleryPage) ]]--

local extras = {}

function UI.GalleryPage(key, title, build)
	extras[#extras + 1] = {key, title, build}
end


--[[ Window ]]--

local function Build()
	F.saved.ui = type(F.saved.ui) == "table" and F.saved.ui or {}
	window = UI.Window({name = "ForeverUIGallery", title = G.title, width = 820, height = 690,
		store = F.saved.ui, key = "gallery", medallion = "Media/Micro/micro_collections",
		titleLink = {text = G.titleLink, tip = G.titleLinkTip, onClick = function() Report(G.titleLink, true) end}})

	local pages = {}
	local function Show(key)
		for name, page in pairs(pages) do page:SetShown(name == key) end
	end
	local tabList = {{"controls", G.tabControls}, {"type", G.tabType}, {"lists", G.tabLists}, {"windows", G.tabWindows}}
	local builders = {controls = BuildControls, type = BuildType, lists = BuildLists, windows = BuildWindows}
	for _, extra in ipairs(extras) do
		tabList[#tabList + 1] = {extra[1], extra[2]}
		builders[extra[1]] = function(page) extra[3](page, Report, G) end
	end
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

	for key, build in pairs(builders) do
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
