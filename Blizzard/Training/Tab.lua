--[[
	ForeverUI - Training tab: the "what to train" page, and our pages' tabs on the game's spellbook
	(Blizzard/SpellBook.lua attaches them)

	The page (Training.NewTrainingPage(frame, opts): the book's tab below, and our spellbook window,
	Spellbook/): what the player's class trainer teaches (Blizzard/Training/Core.lua), in groups as
	What's Training sorts it (available now, a rank missing, the next 2 levels, a talent needed,
	later levels, known: closed at first), each group a header of the list (its count, its total
	price; a click folds it) and each spell a row (Blizzard/Training/Rows.lua, the same as "All
	spells"): its icon and name with the rank, the level in its difficulty's colour (T.difficulty,
	the bands of the quests' levels: F.Dialogue.Difficulty), the price (red beyond the player's
	money; "Quest" for a spell a quest teaches) and what it still needs. The tooltip is the spell's,
	with its level, price and needs; shift-click links it in the chat. Above the list, the totals of
	what can be learned now and in the next levels, and the reputation discount when there is one.
	A search (the book's box, or the page's own: opts.ownSearch) keeps the spells whose name or rank
	holds it (no accents, any case), every group open.
	opts.pad: the page's content inset (PAD; 0 in our window, already padded).

	The book's tabs (Training.AddBookPage({key, icon, tip(owner), build(page frame), search(text)})
	before the book is dressed): a tab of ours after the book's category tabs (Kit.TabBox, our
	painted icon) opens our page over the book's pages, on the same card. One of ours is open at a
	time; Training.IsOpen() says whether any is (the book's tabs are painted unselected then).
	Clicking one of the book's tabs closes it (TabSystemMixin:SetTab is what a click runs; the book's
	own updates select through SetTabVisuallySelected, followed only to move our cover below). The
	tab the game keeps selected is disabled (TabSystemButtonArtMixin:SetTabSelected), so while our
	page shows a button of ours covers it (only read: its place, its tooltip): it lights up as our
	tabs do and a click on it closes our page too. The book's search box hands its text to the open
	page (spec.search: typed or set, and what it holds when the page opens); with a page that takes
	no search, typing closes it. The search box is narrowed when it would run under our last tab
	(the book sizes it from its tabs' right edge, ours not counted); a resize in combat is redone
	after it.

	Taint: all of it is frames of ours (children of the book, so they go with it); on the game's
	frames only hooksecurefunc (the tab system's SetTab and SetTabVisuallySelected, the book's
	ResizeSearchBox and SetMinimized) and HookScript (the search box's text, the tab system's
	size), reads (the selected tab, its tooltip, the search box's text) and the search box's
	width (geometry, out of combat).
--]]

local _, F = ...
local T = F.Theme
local UI = F.UI
local Kit = F.SkinKit
local Training = F.Training
local L = F.L

local ipairs = ipairs

F.AddStrings({
	TRAINING_TAB = "What to train",
	TRAINING_TITLE = "What to learn from your trainer",
	TRAINING_AVAILABLE = "Available now",
	TRAINING_MISSING = "A previous rank missing",
	TRAINING_NEXT = "Next levels",
	TRAINING_TALENT = "Needs a talent",
	TRAINING_FUTURE = "Later levels",
	TRAINING_KNOWN = "Known",
	TRAINING_LEVEL = "Level %d",
	TRAINING_QUEST = "Quest",
	TRAINING_QUEST_TIP = "Taught by a quest, not by the trainer.",
	TRAINING_NEEDS = "Needs %s",
	TRAINING_TALENT_NEEDS = "Talent: %s",
	TRAINING_NOW = "To learn now: %s",
	TRAINING_SOON = "In the next %d levels: %s",
	TRAINING_DISCOUNT = "%d%% off for your reputation with %s",
	TRAINING_NOTHING = "Nothing to train for now.",
	TRAINING_NO_MATCH = "No spell matches.",
	TRAINING_LINK = "Shift-click: link in the chat.",
	TRAINING_LOADING = "Loading spells...",
	TRAINING_DATA = "Data: What's Training? (Sveng, MIT)",
	TRAINING_SEARCH = "Spell or rank",
	TRAINING_COL_NAME = "Spell",
	TRAINING_COL_LEVEL = "Level",
	TRAINING_COL_PRICE = "Price",
	TRAINING_COL_NEEDS = "Needs",
}, {
	TRAINING_TAB = "O que treinar",
	TRAINING_TITLE = "O que aprender no treinador",
	TRAINING_AVAILABLE = "Disponível agora",
	TRAINING_MISSING = "Falta um grau anterior",
	TRAINING_NEXT = "Próximos níveis",
	TRAINING_TALENT = "Precisa de talento",
	TRAINING_FUTURE = "Mais adiante",
	TRAINING_KNOWN = "Já aprendidas",
	TRAINING_LEVEL = "Nível %d",
	TRAINING_QUEST = "Missão",
	TRAINING_QUEST_TIP = "Ensinada por uma missão, não pelo treinador.",
	TRAINING_NEEDS = "Requer %s",
	TRAINING_TALENT_NEEDS = "Talento: %s",
	TRAINING_NOW = "Para aprender agora: %s",
	TRAINING_SOON = "Nos próximos %d níveis: %s",
	TRAINING_DISCOUNT = "%d%% de desconto pela reputação com %s",
	TRAINING_NOTHING = "Nada para treinar por enquanto.",
	TRAINING_NO_MATCH = "Nenhuma magia com essa busca.",
	TRAINING_LINK = "Shift+clique: link no chat.",
	TRAINING_LOADING = "Carregando magias...",
	TRAINING_DATA = "Dados: What's Training? (Sveng, MIT)",
	TRAINING_SEARCH = "Magia ou grau",
	TRAINING_COL_NAME = "Magia",
	TRAINING_COL_LEVEL = "Nível",
	TRAINING_COL_PRICE = "Preço",
	TRAINING_COL_NEEDS = "Requer",
})

local LABELS = {
	available = "TRAINING_AVAILABLE", missing = "TRAINING_MISSING", next = "TRAINING_NEXT",
	talent = "TRAINING_TALENT", future = "TRAINING_FUTURE", known = "TRAINING_KNOWN",
}
-- the groups whose price counts (and shows in red beyond the money)
local PRICED = {available = true, missing = true, next = true, talent = true, future = true}

local TAB_ICON = "spell_training" -- Media/Tabs (temp/prompts/icons/56-training-icon.md)
local TAB_W, TAB_H, TAB_GAP = 44, 32, 1 -- as the book's icon tabs, 1 apart as they are
local SEARCH_ROOM, SEARCH_MIN = 10, 80 -- the search box kept clear of our tab (the game's 10)
local PAD, GAP, SMALL = T.space.md, T.space.sm, T.space.xs
local SEARCH_W = 220 -- a page's own search box
local LEVEL_ABOVE = 50 -- the page over the book's pages and paging controls
-- the row's columns (Blizzard/Training/Rows.lua): the price before what it needs on a narrow book
local COLUMNS = {{"name", 0, 1, 150}, {"level", 52, 2}, {"price", 100, 3}, {"tag", 128, 4}}

-- a tooltip line in a token's colour
local function TipLine(text, token, wrap)
	local r, g, b = T.RGBA(token)
	GameTooltip:AddLine(text, r, g, b, wrap)
end


--[[ The page: what to train ]]--

local function Needs(entry)
	if entry.status == "talent" and entry.requiredTalentId then
		return L.TRAINING_TALENT_NEEDS:format(Training.NameOf(entry.requiredTalentId))
	end
	if entry.status == "missing" then
		local missing = {}
		for _, id in ipairs(entry.requiredIds or {}) do
			if not Training.IsKnown(id) then missing[#missing + 1] = Training.NameOf(id) end
		end
		if #missing > 0 then return L.TRAINING_NEEDS:format(table.concat(missing, ", ")) end
	end
end

-- a level's colour against the player's (the quests' bands: F.Dialogue.Difficulty -> T.difficulty)
local function LevelToken(level)
	local dialogue = F.Dialogue
	local band = dialogue and dialogue.Difficulty and dialogue.Difficulty(level)
	return band and T.difficulty and T.difficulty[band] or "text"
end

local function PriceText(entry)
	if entry.quest then return T.Paint("gold", L.TRAINING_QUEST) end
	if entry.status == "known" or entry.price <= 0 then return "" end
	local coins = Kit.Coins(entry.price)
	if (GetMoney() or 0) < entry.price then return T.Paint("danger", coins) end
	return coins
end

local function UpdateRow(row, entry)
	local known = entry.status == "known"
	local name = entry.name
	if entry.rank then name = name .. "  " .. T.Paint("textMuted", entry.rank) end
	Training.PaintName(row, entry.icon, name, {dim = known, grey = known})
	Training.SetCell(row, "level", tostring(entry.level), LevelToken(entry.level), known)
	Training.SetCell(row, "price", PriceText(entry), "text", known)
	if entry.quest then
		Training.SetCell(row, "tag", L.TRAINING_QUEST, "gold", known)
	else
		Training.SetCell(row, "tag", Needs(entry), "danger", known)
	end
end

local function Tip(row, item)
	if item.header then return end
	GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
	GameTooltip:SetSpellByID(item.id)
	GameTooltip:AddLine(" ")
	TipLine(L.TRAINING_LEVEL:format(item.level), LevelToken(item.level))
	if item.quest then
		TipLine(L.TRAINING_QUEST_TIP, "gold", true)
	elseif item.price > 0 and item.status ~= "known" then
		TipLine(Kit.Coins(item.price), "text")
		if item.price ~= item.cost then TipLine(Kit.Coins(item.cost), "textMuted") end
	end
	local needs = Needs(item)
	if needs then TipLine(needs, "danger", true) end
	TipLine(L.TRAINING_LINK, "textMuted")
	GameTooltip:Show()
end

local function LinkSpell(id)
	local link = id and C_Spell and C_Spell.GetSpellLink and C_Spell.GetSpellLink(id)
	if link and ChatEdit_InsertLink then ChatEdit_InsertLink(link) end
end

-- The page on frame (a page of the book's, or of our window's): see the header.
function Training.NewTrainingPage(frame, opts)
	opts = opts or {}
	local pad = opts.pad or PAD
	local P = {frame = frame, collapsed = {known = true}, dirty = true}

	local title = UI.Label(frame, L.TRAINING_TITLE, "Title")
	title:SetPoint("TOPLEFT", pad, -pad)
	title:SetPoint("RIGHT", -pad, 0)
	title:SetJustifyH("LEFT")
	-- (placed by Stack, under the title)
	local totals = UI.Label(frame, nil, "Body")
	totals:SetJustifyH("LEFT")
	local note = UI.Label(frame, nil, "Small")
	note:SetJustifyH("LEFT")
	local search
	if opts.ownSearch then
		search = UI.SearchBox(frame, {width = SEARCH_W, placeholder = L.TRAINING_SEARCH,
			onChange = function(text) P:Search(text) end})
	end

	local list
	list = Training.NewList(frame, {columns = COLUMNS, empty = L.TRAINING_NOTHING,
		labels = {name = L.TRAINING_COL_NAME, level = L.TRAINING_COL_LEVEL, price = L.TRAINING_COL_PRICE,
			tag = L.TRAINING_COL_NEEDS},
		fonts = {level = "Number", price = "SmallText", tag = "Small"},
		update = UpdateRow, onEnter = Tip,
		onClick = function(_, item)
			if not item then return end
			if item.header then
				if item.folded == nil then return end
				T.Play("click")
				P.collapsed[item.status] = not P.collapsed[item.status] or nil
				P:Fill()
				return
			end
			if IsModifiedClick and IsModifiedClick("CHATLINK") then LinkSpell(item.id) end
		end})
	P.list = list

	-- The lines under the title (totals, discount, the search) stacked one below the other, the
	-- empty ones left out, and the list (with the strip of the columns' names) right below the
	-- last: side by side they ran into the title on a narrow book.
	local function Stack()
		local above = title
		for _, line in ipairs({totals, note}) do
			local shown = (line:GetText() or "") ~= ""
			line:SetShown(shown)
			if shown then
				line:ClearAllPoints()
				line:SetPoint("TOPLEFT", above, "BOTTOMLEFT", 0, -SMALL)
				line:SetPoint("RIGHT", frame, "RIGHT", -pad, 0)
				above = line
			end
		end
		if search then
			search:ClearAllPoints()
			search:SetPoint("TOPLEFT", above, "BOTTOMLEFT", 0, -GAP)
			above = search
		end
		list:ClearAllPoints()
		list:SetPoint("TOPLEFT", above, "BOTTOMLEFT", 0, -(GAP + Training.HEAD_H + 2))
		list:SetPoint("BOTTOMRIGHT", -pad, pad)
	end

	local function Totals()
		local groups = P.groups
		local now, soon = 0, 0
		for _, entry in ipairs(groups.available) do now = now + entry.price end
		for _, entry in ipairs(groups.next) do soon = soon + entry.price end
		local parts = {}
		if now > 0 then parts[#parts + 1] = L.TRAINING_NOW:format(Kit.Coins(now)) end
		if soon > 0 then parts[#parts + 1] = L.TRAINING_SOON:format(Training.NEXT_LEVELS or 2, Kit.Coins(soon)) end
		totals:SetText(table.concat(parts, "  " .. T.Paint("textMuted", "·") .. "  "))
		local pct, where = P.pct or 0, P.where
		note:SetText(pct > 0 and where and L.TRAINING_DISCOUNT:format(pct, where) or "")
	end

	local function Matches(entry, query)
		if not query then return true end
		entry.fold = entry.fold or F.Fold(entry.name .. " " .. (entry.rank or ""))
		return entry.fold:find(query, 1, true) ~= nil
	end

	function P:Fill()
		local groups = self.groups
		if not groups then return end
		local query = self.query
		local view, any = {}, false
		for _, status in ipairs(Training.STATUS) do
			local total, matched = 0, {}
			for _, entry in ipairs(groups[status]) do
				entry.status = status
				if not entry.quest then total = total + entry.price end
				if Matches(entry, query) then matched[#matched + 1] = entry end
			end
			if #matched > 0 then
				if status ~= "known" then any = true end
				-- (a search shows every group open: no fold then)
				local folded = nil
				if not query then folded = self.collapsed[status] and true or false end
				view[#view + 1] = Training.Header(L[LABELS[status]], #matched,
					PRICED[status] and total > 0 and Kit.Coins(total) or nil, folded, {status = status})
				if not folded then
					for _, entry in ipairs(matched) do view[#view + 1] = entry end
				end
			end
		end
		list:SetData(view)
		list:SetEmptyText(query and L.TRAINING_NO_MATCH or (self.waiting and L.TRAINING_LOADING or L.TRAINING_NOTHING))
		Totals()
		if not any and not query then totals:SetText(self.waiting and L.TRAINING_LOADING or L.TRAINING_NOTHING) end
		Stack()
	end

	function P:Refresh()
		self.dirty = false
		local groups, pct, where, waiting = Training.Build()
		self.groups, self.pct, self.where, self.waiting = groups, pct or 0, where, waiting
		self:Fill()
	end

	function P:Search(text)
		self.query = Training.Query(text)
		if self.groups then self:Fill() end
	end

	Stack()
	frame:HookScript("OnShow", function() if P.dirty then F.Call(P.Refresh, P) end end)
	-- (the game's names come in a moment after asked; a level, money, reputation change the groups)
	Training.OnChange(function()
		if frame:IsVisible() then F.Call(P.Refresh, P) else P.dirty = true end
	end)
	return P
end


--[[ The book: our pages' tabs and frames ]]--

local book, tabs, card, repaint
local openKey -- the key of our page shown over the book (nil: the book's own pages)
local pages = {} -- our pages, in their tabs' order: {key, icon, tip, build, search, button, box, frame}

-- another page of ours in the book (see the header); before the book is dressed
function Training.AddBookPage(spec)
	pages[#pages + 1] = spec
end

local trainingPage -- (the book's: made with its frame)
Training.AddBookPage({key = "training", icon = TAB_ICON,
	tip = function(owner)
		GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
		GameTooltip:SetText(L.TRAINING_TAB, T.RGBA("title"))
		TipLine(L.TRAINING_DATA, "textMuted")
		GameTooltip:Show()
	end,
	build = function(frame) trainingPage = Training.NewTrainingPage(frame) end,
	search = function(text) if trainingPage then trainingPage:Search(text) end end})

-- over the book's pages, on our card: opaque (the book's spells must not show through)
local function MakeFrame(spec)
	local frame = CreateFrame("Frame", nil, book)
	frame:SetAllPoints(card)
	local paged = book.PagedSpellsFrame
	frame:SetFrameLevel((Kit.IsFrame(paged) and paged:GetFrameLevel() or book:GetFrameLevel()) + LEVEL_ABOVE)
	frame:EnableMouse(true)
	frame:EnableMouseWheel(true)
	local base = frame:CreateTexture(nil, "BACKGROUND", nil, -8)
	base:SetPoint("TOPLEFT", 1, -1)
	base:SetPoint("BOTTOMRIGHT", -1, 1)
	local r, g, b = T.RGBA("window")
	base:SetColorTexture(r, g, b, 1)
	T.Skin.Box(frame, "card")
	frame:Hide()
	spec.frame = frame
	F.Call(spec.build, frame)
end


--[[ Our tabs; the book's search box clear of the last ]]--

-- The game sizes the box again on many calls (ResizeSearchBox: the tab system's right edge to the
-- box's, less 70 on Camelot; from UpdateAttic, SetMinimized, the tabs' OnSizeChanged...), which our
-- tabs outgrow from the second on: each of those is followed here. (The box is the game's: in
-- combat, sized once combat ends.)
local function FitSearch()
	if InCombatLockdown() then
		F:RunOutOfCombat("ForeverUI.Training.FitSearch", FitSearch)
		return
	end
	local box = book.SearchBox
	local last = pages[#pages] and pages[#pages].button
	if not (Kit.IsFrame(box) and last and last:IsShown()) then return end
	local mine, right, width = last:GetRight(), box:GetRight(), box:GetWidth()
	if not (mine and right and width) or right - width >= mine + SEARCH_ROOM then return end
	box:SetWidth(math.max(SEARCH_MIN, right - mine - SEARCH_ROOM))
end

-- the page of ours shown (nil: the book's own pages)
local function OpenSpec()
	for _, spec in ipairs(pages) do
		if spec.key == openKey then return spec end
	end
end


--[[ The book's selected tab while a page of ours shows ]]--

-- A selected tab is disabled (TabSystemButtonArtMixin:SetTabSelected), so the one the game keeps
-- selected under our page would neither light up nor answer. A button of ours over it (a child of
-- the book, a level above the tab, which is only read) lights up as our tab boxes do, shows the
-- tab's tooltip and closes our page (MakeCover, after SetOpen).
local cover, covered -- our button; the game's tab under it

local function SelectedTab()
	if type(tabs.tabs) ~= "table" then return end
	for _, tab in ipairs(tabs.tabs) do
		if Kit.IsFrame(tab) and tab:IsShown() and Kit.TabSelected(tab) then return tab end
	end
end

local function PlaceCover()
	if not cover then return end
	covered = openKey and SelectedTab() or nil
	cover:ClearAllPoints()
	if not covered then
		cover:Hide()
		return
	end
	cover:SetAllPoints(covered)
	cover:SetFrameLevel(covered:GetFrameLevel() + 1)
	cover:Show()
end

-- our page key shown over the book (nil: none, the book's own pages)
local function SetOpen(key)
	openKey = key
	for _, spec in ipairs(pages) do
		local shown = spec.key == key
		if spec.frame then spec.frame:SetShown(shown) end
		if spec.box then Kit.PaintTabBox(spec.box, shown) end
	end
	-- a page that takes the book's search: filtered by what the box holds now
	local open, box = OpenSpec(), book.SearchBox
	if open and open.search and Kit.IsFrame(box) then F.Call(open.search, box:GetText()) end
	if repaint then F.Call(repaint) end
	PlaceCover()
end

local function CoverEnter(self)
	local tip = covered and type(covered.GetTooltipText) == "function" and F.ReadableText(covered:GetTooltipText())
	if not tip then return end
	GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
	GameTooltip:SetText(tip)
	GameTooltip:Show()
end

local function MakeCover()
	cover = CreateFrame("Button", nil, book)
	cover:Hide()
	-- (the gold rim of our tab boxes under the mouse: Kit.TabBox's, as large)
	local hover = Kit.Sliced(cover, "rim", "HIGHLIGHT", 0, "rimStrong")
	hover:SetSize(Kit.TAB_SIZE, Kit.TAB_SIZE)
	hover:SetPoint("CENTER")
	cover:SetScript("OnClick", function()
		T.Play("tab")
		SetOpen(nil)
	end)
	cover:SetScript("OnEnter", function(self) F.Call(CoverEnter, self) end)
	cover:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

function Training.IsOpen() return openKey ~= nil end

local function MakeTab(spec, after)
	local button = CreateFrame("Button", nil, book)
	button:SetSize(TAB_W, TAB_H)
	button:SetPoint("LEFT", after, "RIGHT", TAB_GAP, 0)
	local box = Kit.TabBox(button, nil, nil, 0, 0, true)
	Kit.SetTabIcon(box, spec.icon)
	Kit.PaintTabBox(box, false)
	button:SetScript("OnClick", function()
		T.Play("tab")
		SetOpen(openKey ~= spec.key and spec.key or nil)
	end)
	button:SetScript("OnEnter", function(self) F.Call(spec.tip, self) end)
	button:SetScript("OnLeave", function() GameTooltip:Hide() end)
	button:SetScript("OnShow", function() F.Call(FitSearch) end)
	spec.button, spec.box = button, box
	return button
end

-- From SpellBook.lua's Setup: book (SpellBookFrame), its card (our panel frame), and a function
-- that paints the book's tabs again (they show unselected while our page is open).
function Training.Attach(theBook, theCard, repaintTabs)
	if book or not (Kit.IsFrame(theBook) and Kit.IsFrame(theCard)) then return end
	tabs = theBook.CategoryTabSystem
	if not Kit.IsFrame(tabs) then return end
	book, card, repaint = theBook, theCard, repaintTabs
	local after = tabs
	for _, spec in ipairs(pages) do
		F.Call(MakeFrame, spec)
		after = MakeTab(spec, after)
	end
	F.Call(MakeCover)
	-- a click on one of the book's tabs (TabSystemMixin:SetTab), or a search: back to the book
	if type(tabs.SetTab) == "function" then
		hooksecurefunc(tabs, "SetTab", function() if openKey then SetOpen(nil) end end)
	end
	-- the tab the game selects (a click, its own updates): our cover over it follows
	if type(tabs.SetTabVisuallySelected) == "function" then
		hooksecurefunc(tabs, "SetTabVisuallySelected", function() F.Call(PlaceCover) end)
	end
	-- the search box: the open page is filtered by any change of its text (typed, or set: the
	-- clear button, the game's suggestions); typing over a page that takes no search closes it
	local search = book.SearchBox
	if Kit.IsFrame(search) then
		search:HookScript("OnTextChanged", function(box, userInput)
			local open = OpenSpec()
			if open and open.search then
				F.Call(open.search, box:GetText())
			elseif userInput and openKey then
				SetOpen(nil)
			end
		end)
	end
	-- (the tabs' OnSizeChanged calls a closure of the game's ResizeSearchBox made at OnLoad: the
	-- hook below misses it)
	tabs:HookScript("OnSizeChanged", function() F.Call(FitSearch) end)
	for _, method in ipairs({"ResizeSearchBox", "SetMinimized"}) do
		if type(book[method]) == "function" then
			hooksecurefunc(book, method, function() F.Call(FitSearch) end)
		end
	end
	FitSearch()
end
