--[[
	ForeverUI - All spells: every spell in one list (docs/PLANO-JANELAS.md 5a and 5b,
	docs/interfaces/grimorio.html)

	The page (Training.NewSpellsPage(frame, opts)): a tab of ours on the game's spellbook (after
	"What to train": Blizzard/Training/Tab.lua's Training.AddBookPage) and the "Spells" page of our
	spellbook window (Spellbook/). Every spell of every skill line (the class, General,
	professions...) and the pet's, without pages, under a header each (a click folds it). A flyout
	(a group of spells the game opens as a popup: portals, pets...) is a row with its known spells
	right under it, each a row of its own. Each row (Blizzard/Training/Rows.lua, as "What to train"):
	its icon in our box (greyed for a passive one or one not learned yet), the name and rank, the
	level it is learned at, its cost (C_Spell.GetSpellPowerCost), the cooldown left (once a second
	while the page shows) and a tag: New (learned since the page last closed, cyan), Not learned yet,
	Passive, the pet's autocast (Auto / Manual), Not on the bars (amber: an active spell no action
	bar slot holds, C_ActionBar.FindSpellActionButtons on its base spell; a macro of the spell does
	not count).

	A search (the book's own box, Tab.lua hands its text to Search; or the page's own,
	opts.ownSearch) keeps the spells whose name or rank holds it (no accents, any case); "Show"
	keeps all of them, the active ones, the passive ones, the new ones or those not on the bars;
	"Highest rank only" keeps of the spells of one name in a skill line the highest rank learned (by
	the number in the rank, then the level, then the book's order; none learned yet: the next one to
	learn). Both kept for the account in opts.store() (spellsShow, spellsBestOnly).

	A drag puts the spell on the cursor for the bars (C_SpellBook.PickupSpellBookItem; a flyout's
	spell, C_Spell.PickupSpell: neither protected), Shift-click links it, the tooltip is the game's
	(SetSpellBookItem). No click casts here: our window lays its own secure buttons over the rows
	(Spellbook/Cast.lua, through opts.onRow and Training.CastSpec).

	"New": the spells known when a page of this list last hid are kept for the character
	(ForeverUICharDB.spellsSeen, one list of IDs); those known now and not in it are new. The first
	time, nothing is.

	Read when the page shows, and again after SPELLS_CHANGED, LEARNED_SPELL_IN_SKILL_LINE,
	ACTIONBAR_SLOT_CHANGED or PET_BAR_UPDATE (once per burst) while it shows: those events are
	listened to only then, and a page that hides reads again the next time it shows.
	Frames of ours only.
--]]

local _, F = ...
local T = F.Theme
local UI = F.UI
local Training = F.Training
local L = F.L

local ipairs, pairs, pcall, type, wipe = ipairs, pairs, pcall, type, wipe
local floor, ceil = math.floor, math.ceil
local ReadableText, ReadableNumber, Readable = F.ReadableText, F.ReadableNumber, F.Readable

F.AddStrings({
	SPA_TAB = "All spells",
	SPA_TAB_TIP = "Every spell in one list: search, the ones not on the bars, drag to a bar.",
	SPA_TITLE = "All spells",
	SPA_COUNT = "%d spells",
	SPA_SHOW = "Show",
	SPA_SHOW_TIP = "Which spells the list keeps.",
	SPA_SHOW_ALL = "All spells",
	SPA_SHOW_ACTIVE = "Active",
	SPA_SHOW_PASSIVE = "Passive",
	SPA_SHOW_NEW = "New",
	SPA_SHOW_OFFBARS = "Not on the bars",
	SPA_F_BEST = "Highest rank only",
	SPA_F_BEST_TIP = "Of each spell with ranks, only the highest one learned (or the next one to learn, if none is).",
	SPA_PET = "Pet",
	SPA_PASSIVE = "Passive",
	SPA_FUTURE = "Not learned yet",
	SPA_NEW = "New",
	SPA_NEW_TIP = "Learned since you last opened this list.",
	SPA_OFF_BARS = "Not on the bars",
	SPA_AUTO_ON = "Auto",
	SPA_AUTO_OFF = "Manual",
	SPA_FLYOUT = "%d spells",
	SPA_FLYOUT_TIP = "A group of spells: they are listed right under it.",
	SPA_HINT = "Drag to an action bar. Shift-click: link in the chat.",
	SPA_EMPTY = "No spell matches.",
	SPA_SEARCH = "Spell or rank",
	SPA_COL_NAME = "Spell",
	SPA_COL_LEVEL = "Level",
	SPA_COL_COST = "Cost",
	SPA_COL_CD = "Cooldown",
}, {
	SPA_TAB = "Todas as magias",
	SPA_TAB_TIP = "Todas as magias numa lista: busca, as que estão fora das barras, arrastar para uma barra.",
	SPA_TITLE = "Todas as magias",
	SPA_COUNT = "%d magias",
	SPA_SHOW = "Mostrar",
	SPA_SHOW_TIP = "Quais magias a lista mostra.",
	SPA_SHOW_ALL = "Todas as magias",
	SPA_SHOW_ACTIVE = "Ativas",
	SPA_SHOW_PASSIVE = "Passivas",
	SPA_SHOW_NEW = "Novas",
	SPA_SHOW_OFFBARS = "Fora das barras",
	SPA_F_BEST = "Só o grau mais alto",
	SPA_F_BEST_TIP = "De cada magia com graus, só o mais alto aprendido (ou o próximo a aprender, se nenhum foi).",
	SPA_PET = "Ajudante",
	SPA_PASSIVE = "Passiva",
	SPA_FUTURE = "Ainda não aprendida",
	SPA_NEW = "Nova",
	SPA_NEW_TIP = "Aprendida desde a última vez que você abriu esta lista.",
	SPA_OFF_BARS = "Fora das barras",
	SPA_AUTO_ON = "Automático",
	SPA_AUTO_OFF = "Manual",
	SPA_FLYOUT = "%d magias",
	SPA_FLYOUT_TIP = "Um grupo de magias: elas vêm logo abaixo.",
	SPA_HINT = "Arraste para uma barra de ações. Shift+clique: link no chat.",
	SPA_EMPTY = "Nenhuma magia com essa busca.",
	SPA_SEARCH = "Magia ou grau",
	SPA_COL_NAME = "Magia",
	SPA_COL_LEVEL = "Nível",
	SPA_COL_COST = "Custo",
	SPA_COL_CD = "Recarga",
})

-- our painted tab icon: provisional (temp/prompts/icons/81-spellbook-all.md asks for one of its own)
local TAB_ICON = "char_skills"
local PAD, GAP = T.space.md, T.space.sm
local SEARCH_W, SHOW_W = 200, 150
local CHILD_INDENT = T.space.lg -- a flyout's spell under it
local GCD = 1.5 -- a cooldown no longer than this is the global one: not shown
local READ_DELAY = 0.2
-- the row's columns (Blizzard/Training/Rows.lua): on a narrow book the cooldown goes first
local COLUMNS = {{"name", 0, 1, 150}, {"level", 48, 2}, {"cost", 96, 4}, {"cd", 64, 5}, {"tag", 116, 3}}
local SHOW = {"all", "active", "passive", "new", "offbars"}
local SHOW_TEXT = {all = "SPA_SHOW_ALL", active = "SPA_SHOW_ACTIVE", passive = "SPA_SHOW_PASSIVE",
	new = "SPA_SHOW_NEW", offbars = "SPA_SHOW_OFFBARS"}

-- the book's filters, kept for the account in the skins' table (F.Skins:DB())
if F.Skins and F.Skins.defaults then
	F.Skins.defaults.spellsBestOnly = false
	F.Skins.defaults.spellsShow = "all"
end


--[[ The spells ]]--

local function Bank(name)
	return Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank[name]
end

local function ItemType(name)
	return Enum and Enum.SpellBookItemType and Enum.SpellBookItemType[name]
end

local function OnBars(spellID)
	local bars = C_ActionBar and C_ActionBar.FindSpellActionButtons
	if not (bars and spellID) then return nil end
	local ok, slots = pcall(bars, spellID)
	return ok and type(slots) == "table" and #slots > 0
end

local function Cost(spellID)
	local spell = C_Spell
	if not (spellID and spell and spell.GetSpellPowerCost) then return nil end
	local ok, costs = pcall(spell.GetSpellPowerCost, spellID)
	local first = ok and type(costs) == "table" and not F.IsSecret(costs) and costs[1]
	local amount, name = first and ReadableNumber(first.cost), first and ReadableText(first.name)
	if amount and amount > 0 and name then return amount .. " " .. (_G[name] or name) end
end

-- a flyout's known spells, as rows of their own under it
local function FlyoutSpells(entry)
	local flyout, spell = C_Flyout, C_Spell
	entry.children = {}
	if not (flyout and flyout.GetFlyoutInfo and flyout.GetFlyoutSlotInfo and spell and entry.actionID) then return end
	local ok, info = pcall(flyout.GetFlyoutInfo, entry.actionID)
	if not (ok and type(info) == "table") or F.IsSecret(info) then return end
	for i = 1, ReadableNumber(info.numSlots) or 0 do
		local got, slot = pcall(flyout.GetFlyoutSlotInfo, entry.actionID, i)
		if got and type(slot) == "table" and not F.IsSecret(slot) and Readable(slot.isKnown) then
			local id = ReadableNumber(slot.spellID)
			local shown = ReadableNumber(slot.overrideSpellID) or id
			local name = ReadableText(slot.name) or (shown and spell.GetSpellName and ReadableText(spell.GetSpellName(shown)))
			if id and name then
				local sub = spell.GetSpellSubtext and ReadableText(spell.GetSpellSubtext(shown))
				local child = {child = true, parent = entry, spellID = id, name = name, sub = sub ~= "" and sub or nil,
					icon = spell.GetSpellTexture and Readable(spell.GetSpellTexture(shown)),
					level = spell.GetSpellLevelLearned and ReadableNumber(spell.GetSpellLevelLearned(id)),
					onBars = OnBars(id), cost = Cost(shown), slot = entry.slot}
				child.fold = F.Fold(name .. " " .. (child.sub or ""))
				entry.children[#entry.children + 1] = child
			end
		end
	end
end

-- one spellbook item as a row's entry (nil: an empty slot)
local function Entry(slot, bank)
	local book = C_SpellBook
	local ok, info = pcall(book.GetSpellBookItemInfo, slot, bank)
	if not (ok and type(info) == "table") or F.IsSecret(info) or info.itemType == ItemType("None") then return nil end
	local name = ReadableText(info.name)
	if not name then return nil end
	local sub = ReadableText(info.subName)
	local entry = {slot = slot, bank = bank, name = name, sub = sub ~= "" and sub or nil,
		icon = Readable(info.iconID), passive = Readable(info.isPassive) and true or false,
		future = info.itemType == ItemType("FutureSpell"), flyout = info.itemType == ItemType("Flyout"),
		offSpec = Readable(info.isOffSpec) and true or false, pet = bank == Bank("Pet"),
		spellID = ReadableNumber(info.spellID), actionID = ReadableNumber(info.actionID)}
	if book.GetSpellBookItemLevelLearned then
		entry.level = ReadableNumber(book.GetSpellBookItemLevelLearned(slot, bank))
	end
	if entry.flyout then
		FlyoutSpells(entry)
	elseif not (entry.future or entry.passive) then
		if not entry.pet then entry.onBars = OnBars(entry.actionID or entry.spellID) end
		entry.cost = Cost(entry.spellID)
	end
	if entry.pet and entry.spellID and book.GetSpellBookItemAutoCast then
		local got, allowed, enabled = pcall(book.GetSpellBookItemAutoCast, slot, bank)
		if got and Readable(allowed) then entry.autocast = Readable(enabled) and true or false end
	end
	entry.fold = F.Fold(name .. " " .. (entry.sub or ""))
	return entry
end

-- the rank as a number ("Rank 3": 3), to compare the ranks of one spell
local function RankOf(entry)
	return entry.sub and tonumber(entry.sub:match("%d+")) or 0
end

local function Stronger(a, b)
	local ra, rb = RankOf(a), RankOf(b)
	if ra ~= rb then return ra > rb end
	local la, lb = a.level or 0, b.level or 0
	if la ~= lb then return la > lb end
	return (a.slot or 0) > (b.slot or 0)
end

-- marks entry.best on one spell per name in a group: the highest rank learned, else the next one
-- to learn (the weakest not learned)
local function MarkBest(items)
	local best = {}
	for _, entry in ipairs(items) do
		local held = best[entry.name]
		if not held then
			best[entry.name] = entry
		elseif held.future ~= entry.future then
			if held.future then best[entry.name] = entry end
		elseif entry.future then
			if Stronger(held, entry) then best[entry.name] = entry end
		elseif Stronger(entry, held) then
			best[entry.name] = entry
		end
	end
	for _, entry in ipairs(items) do
		entry.best = best[entry.name] == entry
		if entry.children then MarkBest(entry.children) end
	end
end

-- every skill line's spells, then the pet's: {{key, text, items}...}
local function Read()
	local all = {}
	local book = C_SpellBook
	local player, pet = Bank("Player"), Bank("Pet")
	if not (book and book.GetNumSpellBookSkillLines and book.GetSpellBookSkillLineInfo and book.GetSpellBookItemInfo and player) then return all end
	for line = 1, book.GetNumSpellBookSkillLines() or 0 do
		local info = book.GetSpellBookSkillLineInfo(line)
		if info and not Readable(info.shouldHide) and info.itemIndexOffset and info.numSpellBookItems then
			local group = {key = "line" .. line, text = ReadableText(info.name) or "?", items = {}}
			for slot = info.itemIndexOffset + 1, info.itemIndexOffset + info.numSpellBookItems do
				local entry = Entry(slot, player)
				if entry then group.items[#group.items + 1] = entry end
			end
			MarkBest(group.items)
			if #group.items > 0 then all[#all + 1] = group end
		end
	end
	if pet and book.HasPetSpells then
		local numPet = ReadableNumber(book.HasPetSpells())
		if numPet and numPet > 0 then
			local group = {key = "pet", text = L.SPA_PET, items = {}}
			for slot = 1, numPet do
				local entry = Entry(slot, pet)
				if entry then group.items[#group.items + 1] = entry end
			end
			MarkBest(group.items)
			if #group.items > 0 then all[#all + 1] = group end
		end
	end
	return all
end

-- every known spell (and a flyout's) of a read, as {id = true}
local function KnownSet(all)
	local set = {}
	for _, group in ipairs(all) do
		for _, entry in ipairs(group.items) do
			if entry.spellID and not entry.future then set[entry.spellID] = true end
			for _, child in ipairs(entry.children or {}) do set[child.spellID] = true end
		end
	end
	return set
end

-- the spells known when a page last hid (the character's), or nil when none were kept yet
local function Seen()
	local char = F.savedChar
	local list = char and char.spellsSeen
	if type(list) ~= "table" then return nil end
	local set = {}
	for _, id in ipairs(list) do set[id] = true end
	return set
end

local function Remember(all)
	local char = F.savedChar
	if not (char and all) then return end
	local list = {}
	for id in pairs(KnownSet(all)) do list[#list + 1] = id end
	table.sort(list)
	char.spellsSeen = list
end

local function MarkNew(all, seen)
	for _, group in ipairs(all) do
		for _, entry in ipairs(group.items) do
			entry.new = seen ~= nil and entry.spellID ~= nil and not entry.future and not seen[entry.spellID]
			for _, child in ipairs(entry.children or {}) do child.new = seen ~= nil and not seen[child.spellID] end
		end
	end
end


--[[ What a row says ]]--

-- the seconds left of a spell's cooldown (nil: none, the global one, or not readable now)
local function Remaining(entry)
	local ok, info
	if entry.child then
		if not (C_Spell and C_Spell.GetSpellCooldown) then return nil end
		ok, info = pcall(C_Spell.GetSpellCooldown, entry.spellID)
	else
		if not (C_SpellBook and C_SpellBook.GetSpellBookItemCooldown) or entry.future or entry.passive then return nil end
		ok, info = pcall(C_SpellBook.GetSpellBookItemCooldown, entry.slot, entry.bank)
	end
	if not (ok and type(info) == "table") or F.IsSecret(info) then return nil end
	local start, duration = ReadableNumber(info.startTime), ReadableNumber(info.duration)
	if not (start and duration) or duration <= GCD then return nil end
	local left = start + duration - GetTime()
	return left > 0 and left or nil
end

local function CooldownText(left)
	if not left then return "" end
	if left >= 60 then return ("%d:%02d"):format(floor(left / 60), floor(left % 60)) end
	return ("%d s"):format(ceil(left))
end

-- the row's tag and its colour (state in cyan, the amber of a spell not on the bars)
local function Tag(entry)
	if entry.flyout then return L.SPA_FLYOUT:format(#(entry.children or {})), "textMuted" end
	if entry.new then return L.SPA_NEW, "accent" end
	if entry.future then return L.SPA_FUTURE, "textMuted" end
	if entry.passive then return L.SPA_PASSIVE, "textMuted" end
	if entry.autocast ~= nil then
		return entry.autocast and L.SPA_AUTO_ON or L.SPA_AUTO_OFF, entry.autocast and "accent" or "textMuted"
	end
	if entry.onBars == false then return L.SPA_OFF_BARS, "warning" end
end

-- What a secure button of ours casts for this row (Spellbook/Cast.lua): the spell (an ID, or the
-- pet's spell by name) and, for a pet's spell the pet may cast by itself, its name for the
-- autocast toggle. nil: not castable here (a header, passive, not learned, another spec's, a
-- flyout's row, a pet command with no spell).
function Training.CastSpec(item)
	if type(item) ~= "table" or item.header or item.passive or item.future or item.flyout or item.offSpec then return nil end
	if item.child then return item.spellID end
	if item.pet then
		if not item.spellID then return nil end
		return item.name, item.autocast ~= nil and item.name or nil
	end
	return item.actionID or item.spellID
end


--[[ The page ]]--

-- The page on frame (a page of the book's, or of our window's): see the header.
--   opts.store()      the table its filters are kept in (spellsShow, spellsBestOnly)
--   opts.ownSearch    a search box of its own (else the house calls page:Search(text))
--   opts.pad          the content's inset (PAD; 0 in our window, already padded)
--   opts.onRow(row, item, page)   after each row is drawn (not a header's): our window's casting
--   opts.hint(item)   the tooltip's last line (default: drag and link)
function Training.NewSpellsPage(frame, opts)
	opts = opts or {}
	local pad = opts.pad or PAD
	local P = {frame = frame, collapsed = {}, dirty = true}

	local function Store()
		return opts.store and opts.store() or nil
	end
	local store = Store()
	P.show = store and store.spellsShow or "all"
	P.bestOnly = store and store.spellsBestOnly and true or false

	local title = UI.Label(frame, opts.title or L.SPA_TITLE, "Title")
	title:SetPoint("TOPLEFT", pad, -pad)
	local count = UI.Label(frame, nil, "Small")
	count:SetPoint("BOTTOMLEFT", title, "BOTTOMRIGHT", GAP, 1)

	-- the bar: the search (when the page has its own), Show, Highest rank only
	local anchor
	if opts.ownSearch then
		P.search = UI.SearchBox(frame, {width = SEARCH_W, placeholder = L.SPA_SEARCH,
			onChange = function(text) P:Search(text) end})
		P.search:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -GAP)
		anchor = P.search
	end
	local options = {}
	for _, key in ipairs(SHOW) do options[#options + 1] = {key, L[SHOW_TEXT[key]]} end
	local show = UI.Dropdown(frame, {width = SHOW_W, options = options, value = P.show,
		tooltip = {L.SPA_SHOW, L.SPA_SHOW_TIP},
		onChange = function(value)
			P.show = value
			local db = Store()
			if db then db.spellsShow = value end
			P:Fill()
		end})
	if anchor then
		show:SetPoint("LEFT", anchor, "RIGHT", GAP, 0)
	else
		show:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -GAP)
	end
	local best = UI.Check(frame, {label = L.SPA_F_BEST, tooltip = {L.SPA_F_BEST, L.SPA_F_BEST_TIP},
		onChange = function(value)
			P.bestOnly = value and true or false
			local db = Store()
			if db then db.spellsBestOnly = P.bestOnly end
			P:Fill()
		end})
	best:SetChecked(P.bestOnly)
	best:SetPoint("LEFT", show, "RIGHT", GAP, 0)

	local list
	local function UpdateRow(row, item)
		local dim = item.future or item.offSpec
		local name = item.name
		if item.sub then name = name .. "  " .. T.Paint("textMuted", item.sub) end
		Training.PaintName(row, item.icon, name, {dim = dim, grey = item.passive or item.future,
			indent = item.child and CHILD_INDENT or 0})
		Training.SetCell(row, "level", item.level and item.level > 0 and tostring(item.level) or "", "text", dim)
		Training.SetCell(row, "cost", item.cost, "textMuted", dim)
		Training.SetCell(row, "cd", CooldownText(Remaining(item)), "warning", dim)
		local tag, token = Tag(item)
		Training.SetCell(row, "tag", tag, token, dim and not item.new)
		if opts.onRow then opts.onRow(row, item, P) end
	end

	list = Training.NewList(frame, {columns = COLUMNS, empty = L.SPA_EMPTY,
		labels = {name = L.SPA_COL_NAME, level = L.SPA_COL_LEVEL, cost = L.SPA_COL_COST, cd = L.SPA_COL_CD},
		fonts = {level = "Number", cost = "SmallText", cd = "Number", tag = "Small"},
		update = UpdateRow,
		onEnter = function(row, item) P:Tip(row, item) end,
		onDrag = function(_, item) P:Drag(item) end,
		onClick = function(_, item, button)
			if not item then return end
			if item.header then
				if item.folded == nil then return end
				T.Play("click")
				P.collapsed[item.key] = not P.collapsed[item.key] or nil
				P:Fill()
				return
			end
			if button == "LeftButton" then P:Link(item) end
		end,
		selected = function(item)
			local focus = P.focus
			return focus ~= nil and (item.spellID == focus or item.actionID == focus)
		end})
	list:SetPoint("TOPLEFT", anchor or show, "BOTTOMLEFT", 0, -(GAP + Training.HEAD_H + 2))
	list:SetPoint("BOTTOMRIGHT", -pad, pad)
	P.list = list

	local function Keep(entry, ignoreQuery)
		local kind = P.show
		if kind == "active" and (entry.passive or entry.future) then return false end
		if kind == "passive" and not entry.passive then return false end
		if kind == "new" and not entry.new then return false end
		if kind == "offbars" and entry.onBars ~= false then return false end
		if P.bestOnly and entry.best == false then return false end
		local query = P.query
		return ignoreQuery or not query or entry.fold:find(query, 1, true) ~= nil
	end

	function P:Fill()
		local all = self.all
		if not all then return end
		local view, total = {}, 0
		for _, group in ipairs(all) do
			local rows = {}
			for _, entry in ipairs(group.items) do
				total = total + 1
				if entry.flyout then
					-- (the flyout's name found: all its spells; else the spells that match)
					local mine, kids = Keep(entry), {}
					for _, child in ipairs(entry.children) do
						if Keep(child) or (mine and Keep(child, true)) then kids[#kids + 1] = child end
					end
					if mine or #kids > 0 then
						rows[#rows + 1] = entry
						for _, child in ipairs(kids) do rows[#rows + 1] = child end
					end
				elseif Keep(entry) then
					rows[#rows + 1] = entry
				end
			end
			if #rows > 0 then
				local folded = nil
				if not self.query then folded = self.collapsed[group.key] and true or false end
				view[#view + 1] = Training.Header(group.text, #rows, nil, folded, {key = group.key})
				if not folded then
					for _, row in ipairs(rows) do view[#view + 1] = row end
				end
			end
		end
		self.view = view
		list:SetData(view)
		count:SetText(L.SPA_COUNT:format(total))
	end

	function P:Refresh()
		self.dirty = false
		local all = Read()
		if self.seen == nil then
			self.seen = Seen()
			-- (nothing kept yet: what is known now is the start, nothing new)
			if self.seen == nil then
				Remember(all)
				self.seen = KnownSet(all)
			end
		end
		MarkNew(all, self.seen)
		self.all = all
		self:Fill()
	end

	function P:Search(text)
		self.query = Training.Query(text)
		if self.all then self:Fill() end
	end

	-- the spell the game asked to show (a new spell's alert): selected and scrolled to, the
	-- search and Show let go of when they hide it
	function P:Focus(spellID)
		self.focus = spellID
		if not spellID then
			list:Refresh()
			return
		end
		if self.dirty or not self.all then self:Refresh() end
		local function Find()
			for _, item in ipairs(self.view or {}) do
				if not item.header and (item.spellID == spellID or item.actionID == spellID) then return item end
			end
		end
		local item = Find()
		if not item and (self.query or self.show ~= "all" or self.bestOnly) then
			self.query, self.show, self.bestOnly = nil, "all", false
			if self.search then self.search:SetText("") end
			show:SetValue("all", true)
			best:SetChecked(false)
			wipe(self.collapsed)
			self:Fill()
			item = Find()
		end
		list:Refresh()
		local box = list.ScrollBox
		if item and box.ScrollToElementData then
			pcall(box.ScrollToElementData, box, item, ScrollBoxConstants and ScrollBoxConstants.AlignCenter)
		end
	end

	function P:Tip(owner, item)
		if item.header then return end
		GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
		if item.child then
			GameTooltip:SetSpellByID(item.spellID)
		else
			GameTooltip:SetSpellBookItem(item.slot, item.bank)
		end
		local r, g, b = T.RGBA("textMuted")
		if item.flyout then GameTooltip:AddLine(L.SPA_FLYOUT_TIP, r, g, b, true) end
		if item.new then GameTooltip:AddLine(L.SPA_NEW_TIP, T.RGBA("accent")) end
		local extra = opts.hint and opts.hint(item)
		GameTooltip:AddLine(extra or L.SPA_HINT, r, g, b, true)
		GameTooltip:Show()
	end

	function P:Drag(item)
		if item.header or item.future then return end
		if item.child then
			if C_Spell and C_Spell.PickupSpell then pcall(C_Spell.PickupSpell, item.spellID) end
		elseif C_SpellBook and C_SpellBook.PickupSpellBookItem then
			pcall(C_SpellBook.PickupSpellBookItem, item.slot, item.bank)
		end
	end

	-- Shift-click: the spell's link in the chat
	function P:Link(item)
		if item.header or not (IsModifiedClick and IsModifiedClick("CHATLINK")) then return end
		local link
		if item.child then
			link = C_Spell and C_Spell.GetSpellLink and ReadableText(C_Spell.GetSpellLink(item.spellID))
		else
			local book = C_SpellBook
			link = book and book.GetSpellBookItemLink and ReadableText(book.GetSpellBookItemLink(item.slot, item.bank))
		end
		if link and ChatEdit_InsertLink then ChatEdit_InsertLink(link) end
	end

	-- the cooldowns left of the rows shown (once a second while the page shows)
	function P:Tick()
		local box = list.ScrollBox
		box:ForEachFrame(function(row)
			local item = row.fuiData
			if item and not item.header and row.cd then
				Training.SetCell(row, "cd", CooldownText(Remaining(item)), "warning", item.future or item.offSpec)
			end
		end)
	end

	-- what changes the list: read again (once per burst) while the page shows
	local events = CreateFrame("Frame")
	local waiting = false
	events:SetScript("OnEvent", function()
		if waiting then return end
		waiting = true
		C_Timer.After(READ_DELAY, function()
			waiting = false
			if frame:IsVisible() then F.Call(P.Refresh, P) else P.dirty = true end
		end)
	end)
	local ticker
	frame:HookScript("OnShow", function()
		for _, event in ipairs({"SPELLS_CHANGED", "LEARNED_SPELL_IN_SKILL_LINE", "LEARNED_SPELL_IN_TAB",
			"ACTIONBAR_SLOT_CHANGED", "PET_BAR_UPDATE"}) do
			pcall(events.RegisterEvent, events, event)
		end
		if P.dirty then F.Call(P.Refresh, P) end
		if not ticker then ticker = C_Timer.NewTicker(1, function() F.Call(P.Tick, P) end) end
	end)
	frame:HookScript("OnHide", function()
		events:UnregisterAllEvents()
		if ticker then
			ticker:Cancel()
			ticker = nil
		end
		-- (what is known now is no longer new the next time)
		if P.all then
			Remember(P.all)
			P.seen = nil
		end
		P.focus = nil
		P.dirty = true
	end)
	return P
end


--[[ The book's tab ]]--

local bookPage -- (the book's: made with its frame)
if Training and Training.AddBookPage then
	Training.AddBookPage({key = "all", icon = TAB_ICON,
		tip = function(owner) UI.ShowTooltip(owner, L.SPA_TAB, L.SPA_TAB_TIP, "ANCHOR_RIGHT") end,
		build = function(frame)
			bookPage = Training.NewSpellsPage(frame, {store = function() return F.Skins and F.Skins:DB() end})
		end,
		search = function(text) if bookPage then bookPage:Search(text) end end})
end
