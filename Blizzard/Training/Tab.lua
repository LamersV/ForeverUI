--[[
	ForeverUI - Training tab: the spellbook's "what to train" page (Blizzard/SpellBook.lua attaches it)

	A tab of ours at the end of the spellbook's category tabs (Kit.TabBox, our painted icon) opens
	a page of ours over the book's pages: what the player's class trainer teaches
	(Blizzard/Training/Core.lua), in groups as What's Training sorts it (available now, a rank
	missing, the next 2 levels, a talent needed, later levels, known: closed at first), each group
	a header (+/-, its count, its total price) and each spell a row: its icon in our box, name and
	rank, the level in its difficulty colour and what it still needs, the price on the right (red
	beyond the player's money; "Quest" for a spell a quest teaches). The tooltip is the spell's,
	with its level, price and needs; shift-click links it in the chat. Above the list, the totals
	of what can be learned now and in the next levels, and the reputation discount when there is
	one.

	The book's own tabs: clicking one closes our page (TabSystemMixin:SetTab is what a click runs;
	the book's own updates select through SetTabVisuallySelected, followed only to move our cover
	below). The tab the game keeps selected is disabled (TabSystemButtonArtMixin:SetTabSelected),
	so while our page shows a button of ours covers it (only read: its place, its tooltip): it
	lights up as our tabs do and a click on it closes our page too. Typing in the search box
	closes our page as well, unless the page takes the search (spec.search: All.lua's list is
	filtered by the box's text instead, typed or set, and by what it holds when the page opens).
	While our page shows, the book's tabs are painted unselected (SpellBook.lua asks
	Training.IsOpen). The search box is narrowed when it would run under our tab (the book sizes
	it from its tabs' right edge, ours not counted); a resize in combat is redone after it.

	More pages of ours (14/12): Training.AddBookPage({key, icon, tip(owner), build(page), refresh(),
	search(text) optional}) before the book is dressed puts another tab after this one, with its
	page over the book's pages on the same card (Blizzard/Training/All.lua: every spell in one
	list). One of ours is open at a time; Training.IsOpen() says whether any is (the book's tabs
	are painted unselected then), and the search box is kept clear of the last of our tabs.

	Taint: all of it is frames of ours (children of the book, so they go with it); on the game's
	frames only hooksecurefunc (the tab system's SetTab and SetTabVisuallySelected, the book's
	ResizeSearchBox and SetMinimized) and HookScript (the search box's text, the tab system's
	size), reads (the selected tab, its tooltip, the search box's text) and the search box's
	width (geometry, out of combat).
--]]

local _, F = ...
local T = F.Theme
local Kit = F.SkinKit
local Training = F.Training
local L = F.L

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
	TRAINING_LINK = "Shift-click: link in the chat.",
	TRAINING_LOADING = "Loading spells...",
	TRAINING_DATA = "Data: What's Training? (Sveng, MIT)",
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
	TRAINING_LINK = "Shift+clique: link no chat.",
	TRAINING_LOADING = "Carregando magias...",
	TRAINING_DATA = "Dados: What's Training? (Sveng, MIT)",
})

local LABELS = {
	available = "TRAINING_AVAILABLE", missing = "TRAINING_MISSING", next = "TRAINING_NEXT",
	talent = "TRAINING_TALENT", future = "TRAINING_FUTURE", known = "TRAINING_KNOWN",
}
-- the groups whose price counts (and shows in red beyond the money)
local PRICED = {available = true, missing = true, next = true, talent = true, future = true}
local collapsed = {known = true} -- a group closed by the player (this session)

local TAB_ICON = "spell_training" -- Media/Tabs (temp/prompts/icons/56-training-icon.md)
local TAB_W, TAB_H, TAB_GAP = 44, 32, 1 -- as the book's icon tabs, 1 apart as they are
local SEARCH_ROOM, SEARCH_MIN = 10, 80 -- the search box kept clear of our tab (the game's 10)
local PAD = 12 -- the page's padding
local LINE_GAP, LIST_GAP = 4, 10 -- between the lines above the list; from them to the list
local HEADER_H, ROW_H = 28, 40
local ICON, ICON_LEFT = 28, 10
local LEVEL_ABOVE = 50 -- the page over the book's pages and paging controls

local book, tabs, card, repaint
local page, scrollBox, title, totals, note -- the training page's
local openKey -- the key of our page shown over the book (nil: the book's own pages)
local pages = {} -- our pages, in their tabs' order: {key, icon, tip, build, refresh, button, box, frame, dirty}

-- another page of ours in the book (see the header); before the book is dressed
function Training.AddBookPage(spec)
	spec.dirty = true
	pages[#pages + 1] = spec
end


--[[ The list's frames (one kind of button for headers and rows: regions made on first use) ]]--

local function Header(frame)
	local refs = frame.forever
	if refs.header then return refs.header end
	local h = {}
	h.line = T.Skin.Line(frame, "rimSoft", false, "BORDER")
	h.line:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 0, 2)
	h.line:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 2)
	h.hover = Kit.Sliced(frame, "fill", "HIGHLIGHT", 0, "goldSoft")
	h.hover:SetAllPoints(frame)
	h.sign = Kit.Glyph(frame, "minus", 10, "OVERLAY", 0, "textMuted")
	h.sign:SetPoint("LEFT", frame, "LEFT", 4, 0)
	h.text = frame:CreateFontString(nil, "OVERLAY")
	h.text:SetFontObject(T.font.Heading)
	h.text:SetPoint("LEFT", h.sign, "RIGHT", 8, 0)
	h.total = frame:CreateFontString(nil, "OVERLAY")
	h.total:SetFontObject(T.font.Body)
	h.total:SetPoint("RIGHT", frame, "RIGHT", -8, 0)
	refs.header = h
	return h
end

local function Row(frame)
	local refs = frame.forever
	if refs.row then return refs.row end
	local r = {}
	r.fill = Kit.Sliced(frame, "fill", "BACKGROUND", -8, "surface")
	r.fill:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -1)
	r.fill:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 1)
	r.rim = Kit.Sliced(frame, "rim", "BORDER", -8, "edge")
	r.rim:SetAllPoints(r.fill)
	r.hoverWash, r.hoverRim = Kit.RowHover(frame, r.fill)
	r.icon = frame:CreateTexture(nil, "ARTWORK")
	r.icon:SetSize(ICON, ICON)
	r.icon:SetPoint("LEFT", frame, "LEFT", ICON_LEFT, 0)
	r.icon:SetTexCoord(Kit.CROP, 1 - Kit.CROP, Kit.CROP, 1 - Kit.CROP)
	r.iconFill = Kit.Around(Kit.Sliced(frame, "fill", "BACKGROUND", -6, "control"), r.icon, 1)
	r.iconRim = Kit.Around(Kit.Sliced(frame, "rim", "BORDER", -6, "rimSoft"), r.icon, 1)
	r.price = frame:CreateFontString(nil, "OVERLAY")
	r.price:SetFontObject(T.font.Body)
	r.price:SetPoint("RIGHT", frame, "RIGHT", -10, 0)
	r.name = frame:CreateFontString(nil, "OVERLAY")
	r.name:SetFontObject(T.font.Body)
	r.name:SetJustifyH("LEFT")
	r.name:SetWordWrap(false)
	r.name:SetPoint("TOPLEFT", r.icon, "TOPRIGHT", 10, 0)
	r.name:SetPoint("RIGHT", r.price, "LEFT", -10, 0)
	r.detail = frame:CreateFontString(nil, "OVERLAY")
	r.detail:SetFontObject(T.font.Small)
	r.detail:SetJustifyH("LEFT")
	r.detail:SetWordWrap(false)
	r.detail:SetPoint("BOTTOMLEFT", r.icon, "BOTTOMRIGHT", 10, 0)
	r.detail:SetPoint("RIGHT", r.price, "LEFT", -10, 0)
	refs.row = r
	return r
end

local function ShowParts(refs, header)
	local function Set(group, shown)
		if not group then return end
		for _, region in pairs(group) do
			if type(region) == "table" and region.SetShown then region:SetShown(shown) end
		end
	end
	Set(refs.header, header)
	Set(refs.row, not header)
end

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

local function LevelText(level)
	local text = L.TRAINING_LEVEL:format(level)
	local color = GetQuestDifficultyColor and GetQuestDifficultyColor(level)
	if color then return ("|cff%02x%02x%02x%s|r"):format(color.r * 255, color.g * 255, color.b * 255, text) end
	return text
end

local function PriceText(entry)
	if entry.quest then return T.Paint("gold", L.TRAINING_QUEST) end
	if entry.status == "known" or entry.price <= 0 then return "" end
	local coins = Kit.Coins(entry.price)
	if (GetMoney() or 0) < entry.price then return T.Paint("danger", coins) end
	return coins
end

local function InitHeader(frame, data)
	local h = Header(frame)
	ShowParts(frame.forever, true)
	h.sign:SetTexture(T.Texture(collapsed[data.status] and "plus" or "minus"))
	h.text:SetText(L[LABELS[data.status]] .. "  " .. T.Paint("textMuted", ("(%d)"):format(data.count)))
	h.text:SetTextColor(T.RGBA("title"))
	h.total:SetText(PRICED[data.status] and data.total > 0 and Kit.Coins(data.total) or "")
end

local function InitRow(frame, data)
	local r = Row(frame)
	ShowParts(frame.forever, false)
	local entry = data.entry
	r.icon:SetTexture(entry.icon or 134400)
	local known = entry.status == "known"
	r.icon:SetDesaturated(known)
	r.icon:SetAlpha(known and 0.6 or 1)
	local name = entry.name
	if entry.rank then name = name .. "  " .. T.Paint("textMuted", entry.rank) end
	r.name:SetText(name)
	r.name:SetTextColor(T.RGBA(known and "textMuted" or "text"))
	local detail = LevelText(entry.level)
	local needs = Needs(entry)
	if needs then detail = detail .. "  ·  " .. T.Paint("danger", needs) end
	r.detail:SetText(detail)
	r.price:SetText(PriceText(entry))
end

local Refresh -- (below)

local function OnClick(frame)
	local data = frame.forever.data
	if not data then return end
	if data.header then
		collapsed[data.status] = not collapsed[data.status] or nil
		Refresh()
		return
	end
	if IsModifiedClick("CHATLINK") then
		local link = C_Spell and C_Spell.GetSpellLink and C_Spell.GetSpellLink(data.entry.id)
		if link and ChatEdit_InsertLink then ChatEdit_InsertLink(link) end
	end
end

-- a tooltip line in a token's colour
local function TipLine(text, token, wrap)
	local r, g, b = T.RGBA(token)
	GameTooltip:AddLine(text, r, g, b, wrap)
end

local function OnEnter(frame)
	local data = frame.forever.data
	if not data or data.header then return end
	local entry = data.entry
	GameTooltip:SetOwner(frame, "ANCHOR_RIGHT")
	GameTooltip:SetSpellByID(entry.id)
	GameTooltip:AddLine(" ")
	GameTooltip:AddLine(LevelText(entry.level))
	if entry.quest then
		TipLine(L.TRAINING_QUEST_TIP, "gold", true)
	elseif entry.price > 0 and entry.status ~= "known" then
		TipLine(Kit.Coins(entry.price), "text")
		if entry.price ~= entry.cost then
			TipLine(Kit.Coins(entry.cost), "textMuted")
		end
	end
	local needs = Needs(entry)
	if needs then TipLine(needs, "danger", true) end
	TipLine(L.TRAINING_LINK, "textMuted")
	GameTooltip:Show()
end

local function Init(frame, data)
	if not frame.forever then
		frame.forever = {}
		frame:RegisterForClicks("LeftButtonUp")
		frame:SetScript("OnClick", function(self) F.Call(OnClick, self) end)
		frame:SetScript("OnEnter", function(self) F.Call(OnEnter, self) end)
		frame:SetScript("OnLeave", function() GameTooltip:Hide() end)
	end
	frame.forever.data = data
	if data.header then InitHeader(frame, data) else InitRow(frame, data) end
end


--[[ The page ]]--

local function Totals(groups, pct, where)
	local now, soon = 0, 0
	for _, entry in ipairs(groups.available) do now = now + entry.price end
	for _, entry in ipairs(groups.next) do soon = soon + entry.price end
	local parts = {}
	if now > 0 then parts[#parts + 1] = L.TRAINING_NOW:format(Kit.Coins(now)) end
	if soon > 0 then parts[#parts + 1] = L.TRAINING_SOON:format(Training.NEXT_LEVELS or 2, Kit.Coins(soon)) end
	totals:SetText(table.concat(parts, "  " .. T.Paint("textMuted", "·") .. "  "))
	note:SetText(pct > 0 and where and L.TRAINING_DISCOUNT:format(pct, where) or "")
end

-- The lines under the title (totals, discount) stacked one below the other, the empty ones left
-- out, and the list right below the last: side by side they ran into the title on a narrow book.
local function Stack()
	local above = title
	for _, line in ipairs({totals, note}) do
		local shown = (line:GetText() or "") ~= ""
		line:SetShown(shown)
		if shown then
			line:ClearAllPoints()
			line:SetPoint("TOPLEFT", above, "BOTTOMLEFT", 0, -LINE_GAP)
			line:SetPoint("RIGHT", page, "RIGHT", -PAD, 0)
			above = line
		end
	end
	scrollBox:ClearAllPoints()
	scrollBox:SetPoint("TOPLEFT", above, "BOTTOMLEFT", 0, -LIST_GAP)
	scrollBox:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", -(PAD + 14), PAD)
end

function Refresh()
	if not page then return end
	local groups, pct, where, waiting = Training.Build()
	local provider = CreateDataProvider()
	local any = false
	for _, status in ipairs(Training.STATUS) do
		local list = groups[status]
		if #list > 0 then
			local total = 0
			for _, entry in ipairs(list) do
				entry.status = status
				if not entry.quest then total = total + entry.price end
			end
			provider:Insert({header = true, status = status, count = #list, total = total})
			if status ~= "known" then any = true end
			if not collapsed[status] then
				for _, entry in ipairs(list) do provider:Insert({entry = entry}) end
			end
		end
	end
	scrollBox:SetDataProvider(provider, ScrollBoxConstants and ScrollBoxConstants.RetainScrollPosition)
	Totals(groups, pct or 0, where)
	if not any then
		totals:SetText(waiting and L.TRAINING_LOADING or L.TRAINING_NOTHING)
	end
	Stack()
end

-- the training page's contents, on our page frame (MakeFrame)
local function BuildTraining(frame)
	page = frame

	title = page:CreateFontString(nil, "OVERLAY")
	title:SetFontObject(T.font.Title)
	title:SetTextColor(T.RGBA("title"))
	title:SetPoint("TOPLEFT", page, "TOPLEFT", PAD, -PAD)
	title:SetPoint("RIGHT", page, "RIGHT", -PAD, 0)
	title:SetJustifyH("LEFT")
	title:SetText(L.TRAINING_TITLE)
	-- (placed by Stack, under the title)
	totals = page:CreateFontString(nil, "OVERLAY")
	totals:SetFontObject(T.font.Body)
	totals:SetJustifyH("LEFT")
	note = page:CreateFontString(nil, "OVERLAY")
	note:SetFontObject(T.font.Small)
	note:SetJustifyH("LEFT")
	note:SetTextColor(T.RGBA("textMuted"))
	-- the data's credit is in our tab's tooltip

	scrollBox = CreateFrame("Frame", nil, page, "WowScrollBoxList")
	Stack()
	local bar = CreateFrame("EventFrame", nil, page, "MinimalScrollBar")
	bar:SetPoint("TOPLEFT", scrollBox, "TOPRIGHT", 6, 0)
	bar:SetPoint("BOTTOMLEFT", scrollBox, "BOTTOMRIGHT", 6, 0)
	local view = CreateScrollBoxListLinearView()
	view:SetElementExtentCalculator(function(_, data) return data.header and HEADER_H or ROW_H end)
	view:SetElementInitializer("Button", function(frame, data) F.Call(Init, frame, data) end)
	ScrollUtil.InitScrollBoxListWithScrollBar(scrollBox, bar, view)
	Kit.ScrollBar(bar)
end

local trainingPage = {key = "training", icon = TAB_ICON,
	tip = function(owner)
		GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
		GameTooltip:SetText(L.TRAINING_TAB)
		TipLine(L.TRAINING_DATA, "textMuted")
		GameTooltip:Show()
	end,
	build = BuildTraining, refresh = function() Refresh() end}
Training.AddBookPage(trainingPage)
Training.OnChange(function()
	trainingPage.dirty = true
	if page and page:IsShown() then
		trainingPage.dirty = false
		Refresh()
	end
end)


--[[ Our pages' frames: over the book's pages, on our card ]]--

local function MakeFrame(spec)
	local frame = CreateFrame("Frame", nil, book)
	frame:SetAllPoints(card)
	local paged = book.PagedSpellsFrame
	frame:SetFrameLevel((Kit.IsFrame(paged) and paged:GetFrameLevel() or book:GetFrameLevel()) + LEVEL_ABOVE)
	frame:EnableMouse(true)
	frame:EnableMouseWheel(true)
	-- opaque under our card: the book's spells must not show through
	local base = frame:CreateTexture(nil, "BACKGROUND", nil, -8)
	base:SetPoint("TOPLEFT", 1, -1)
	base:SetPoint("BOTTOMRIGHT", -1, 1)
	local r, g, b = T.RGBA("window")
	base:SetColorTexture(r, g, b, 1)
	T.Skin.Box(frame, "card")
	frame:Hide()
	frame:SetScript("OnShow", function()
		if spec.dirty then
			spec.dirty = false
			F.Call(spec.refresh)
		end
	end)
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

-- a page of ours asks to be refreshed (shown now: at once; else the next time it shows)
function Training.PageChanged(key)
	for _, spec in ipairs(pages) do
		if spec.key == key then
			spec.dirty = true
			if spec.frame and spec.frame:IsShown() then
				spec.dirty = false
				F.Call(spec.refresh)
			end
		end
	end
end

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
	-- the search box: a page that takes the search is filtered by any change of its text (typed,
	-- or set: the clear button, the game's suggestions); typing over another page closes it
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
