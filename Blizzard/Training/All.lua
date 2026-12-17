--[[
	ForeverUI - All spells: a page of ours in the spellbook, every spell in one list
	(docs/PLANO-JANELAS.md 5a, docs/interfaces/grimorio.html)

	A tab after "What to train" (Blizzard/Training/Tab.lua: Training.AddBookPage) opens a page over
	the book's pages: every spell of every skill line (the class, General, professions...) and the
	pet's, without pages, under a header each. Each spell a row: its icon in our box (greyed for a
	passive one or one not learned yet), the name and rank, the level it was learned at, "Passive",
	its cost (C_Spell.GetSpellPowerCost) and, for an active spell no action bar holds, "Not on the
	bars" in amber (C_ActionBar.FindSpellActionButtons on its base spell; a macro of the spell does
	not count). The book's own search box filters it while this page shows (name or rank; no
	accents, any case: Tab.lua hands its text to spec.search), and three
	filters: Not on the bars, Hide passives, Highest rank only (of the spells of one name in a skill
	line, the highest rank learned, by the number in the rank, then the level, then the book's
	order; none learned yet: the next one to learn). Highest rank only is kept for the account
	(F.Skins:DB().spellsBestOnly); the other two start off.

	No click casts: a drag puts the spell on the cursor for the bars (C_SpellBook.PickupSpellBookItem,
	not protected), Shift-click links it, the tooltip is the game's (SetSpellBookItem). Flyouts,
	pet autocast and the talents stay on the book's own pages.

	Read when the page shows, and again after SPELLS_CHANGED, LEARNED_SPELL_IN_TAB or
	ACTIONBAR_SLOT_CHANGED (once per burst) while it shows: those events are listened to only
	then, and a page that hides is marked to read the next time it shows.
	Frames of ours only (children of the book's card: Tab.lua's page frame).
--]]

local _, F = ...
local T = F.Theme
local Skin = T.Skin
local UI = F.UI
local Training = F.Training
local L = F.L

local ipairs = ipairs
local wipe, concat = wipe, table.concat

F.AddStrings({
	SPA_TAB = "All spells",
	SPA_TAB_TIP = "Every spell in one list: search, the ones not on the bars, drag to a bar.",
	SPA_TITLE = "All spells",
	SPA_COUNT = "%d spells",
	SPA_F_OFFBARS = "Not on the bars",
	SPA_F_OFFBARS_TIP = "Only the active spells no action bar slot holds (a macro of the spell does not count).",
	SPA_F_PASSIVE = "Hide passives",
	SPA_F_PASSIVE_TIP = "Leaves out the passive spells.",
	SPA_F_BEST = "Highest rank only",
	SPA_F_BEST_TIP = "Of each spell with ranks, only the highest one learned (or the next one to learn, if none is).",
	SPA_PET = "Pet",
	SPA_LEVEL = "Level %d",
	SPA_PASSIVE = "Passive",
	SPA_FUTURE = "Not learned yet",
	SPA_OFF_BARS = "Not on the bars",
	SPA_HINT = "Drag to an action bar. Shift-click: link in the chat.",
	SPA_EMPTY = "No spell matches.",
}, {
	SPA_TAB = "Todas as magias",
	SPA_TAB_TIP = "Todas as magias numa lista: busca, as que estão fora das barras, arrastar para uma barra.",
	SPA_TITLE = "Todas as magias",
	SPA_COUNT = "%d magias",
	SPA_F_OFFBARS = "Fora das barras",
	SPA_F_OFFBARS_TIP = "Só as magias ativas que nenhum espaço das barras de ação tem (uma macro da magia não conta).",
	SPA_F_PASSIVE = "Sem passivas",
	SPA_F_PASSIVE_TIP = "Tira as magias passivas.",
	SPA_F_BEST = "Só o grau mais alto",
	SPA_F_BEST_TIP = "De cada magia com graus, só o mais alto aprendido (ou o próximo a aprender, se nenhum foi).",
	SPA_PET = "Ajudante",
	SPA_LEVEL = "Nível %d",
	SPA_PASSIVE = "Passiva",
	SPA_FUTURE = "Ainda não aprendida",
	SPA_OFF_BARS = "Fora das barras",
	SPA_HINT = "Arraste para uma barra de ações. Shift+clique: link no chat.",
	SPA_EMPTY = "Nenhuma magia com essa busca.",
})

-- our painted tab icon: provisional (temp/prompts/icons/81-spellbook-all.md asks for one of its own)
local TAB_ICON = "char_skills"
local KEY = "all"
local PAD, GAP, SMALL = T.space.md, T.space.sm, T.space.xs
local ROW = 36
local ICON = 28
local DIM = 0.55
-- the game's own suggestions in the book's search box: no name to look for in the list
local SUGGESTIONS = {"SPELLBOOK_SEARCH_NOT_ON_ACTIONBAR", "SPELLBOOK_SEARCH_ASSISTED_COMBAT"}

local page, list, count, spec

-- the one filter kept between sessions (account): F.Skins:DB(), the skins' table
if F.Skins and F.Skins.defaults then F.Skins.defaults.spellsBestOnly = false end
local function Saved()
	return F.Skins and F.Skins.DB and F.Skins:DB() or nil
end
local R = {all = {}, view = {}, offBars = false, noPassive = false, bestOnly = false}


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
	local first = ok and type(costs) == "table" and costs[1]
	local amount, name = first and F.ReadableNumber(first.cost), first and F.ReadableText(first.name)
	if amount and amount > 0 and name then return amount .. " " .. (_G[name] or name) end
end

-- one spellbook item as a row's entry (nil: an empty slot)
local function Entry(slot, bank)
	local book = C_SpellBook
	local info = book.GetSpellBookItemInfo(slot, bank)
	if not info or info.itemType == ItemType("None") then return nil end
	local name = F.ReadableText(info.name)
	if not name then return nil end
	local future = info.itemType == ItemType("FutureSpell")
	local flyout = info.itemType == ItemType("Flyout")
	local passive = F.Readable(info.isPassive) and true or false
	local entry = {slot = slot, bank = bank, name = name, sub = F.ReadableText(info.subName),
		icon = F.Readable(info.iconID), passive = passive, future = future, flyout = flyout,
		spellID = F.ReadableNumber(info.spellID), actionID = F.ReadableNumber(info.actionID)}
	if book.GetSpellBookItemLevelLearned then
		entry.level = F.ReadableNumber(book.GetSpellBookItemLevelLearned(slot, bank))
	end
	if not (future or flyout or passive) then
		entry.onBars = OnBars(entry.actionID or entry.spellID)
		entry.cost = Cost(entry.spellID)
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
	return a.slot > b.slot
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
	for _, entry in ipairs(items) do entry.best = best[entry.name] == entry end
end

-- every skill line's spells, then the pet's: {{header = true, text}, entry, entry...}
local function Read()
	local all = R.all
	wipe(all)
	local book = C_SpellBook
	local player, pet = Bank("Player"), Bank("Pet")
	if not (book and book.GetNumSpellBookSkillLines and book.GetSpellBookSkillLineInfo and book.GetSpellBookItemInfo and player) then return end
	for line = 1, book.GetNumSpellBookSkillLines() or 0 do
		local info = book.GetSpellBookSkillLineInfo(line)
		if info and not F.Readable(info.shouldHide) and info.itemIndexOffset and info.numSpellBookItems then
			local group = {header = true, text = F.ReadableText(info.name) or "?", items = {}}
			for slot = info.itemIndexOffset + 1, info.itemIndexOffset + info.numSpellBookItems do
				local entry = Entry(slot, player)
				if entry then group.items[#group.items + 1] = entry end
			end
			MarkBest(group.items)
			if #group.items > 0 then all[#all + 1] = group end
		end
	end
	if pet and book.HasPetSpells then
		local numPet = F.ReadableNumber(book.HasPetSpells())
		if numPet and numPet > 0 then
			local group = {header = true, text = L.SPA_PET, items = {}}
			for slot = 1, numPet do
				local entry = Entry(slot, pet)
				if entry then group.items[#group.items + 1] = entry end
			end
			MarkBest(group.items)
			if #group.items > 0 then all[#all + 1] = group end
		end
	end
end

local function Keep(entry)
	if R.noPassive and entry.passive then return false end
	if R.bestOnly and not entry.best then return false end
	if R.offBars and entry.onBars ~= false then return false end
	local query = R.query
	return not query or query == "" or entry.fold:find(query, 1, true) ~= nil
end

local function Fill()
	if not list then return end
	local view = R.view
	wipe(view)
	local total = 0
	for _, group in ipairs(R.all) do
		local any = false
		for _, entry in ipairs(group.items) do
			total = total + 1
			if Keep(entry) then
				if not any then
					view[#view + 1] = group
					any = true
				end
				view[#view + 1] = entry
			end
		end
	end
	list:SetData(view)
	count:SetText(L.SPA_COUNT:format(total))
end

local function Refresh()
	Read()
	Fill()
end

-- the book's search box while this page shows (Tab.lua calls it on every change of its text,
-- typed or set, and when the page opens): the list filtered by that text
local function Search(text)
	text = F.ReadableText(text) or ""
	for _, key in ipairs(SUGGESTIONS) do
		if text == _G[key] then text = "" end
	end
	R.query = F.Fold(text)
	Fill()
end


--[[ The rows ]]--

local function Detail(entry)
	local parts = {}
	if entry.future then
		parts[#parts + 1] = entry.level and entry.level > 0 and (L.SPA_FUTURE .. " · " .. L.SPA_LEVEL:format(entry.level)) or L.SPA_FUTURE
	elseif entry.level and entry.level > 1 then
		parts[#parts + 1] = L.SPA_LEVEL:format(entry.level)
	end
	if entry.passive then parts[#parts + 1] = L.SPA_PASSIVE end
	if entry.cost then parts[#parts + 1] = entry.cost end
	return concat(parts, "  ·  ")
end

local function BuildRow(row)
	row.iconBox = CreateFrame("Frame", nil, row)
	row.iconBox:SetSize(ICON, ICON)
	row.iconBox:SetPoint("LEFT", SMALL, 0)
	row.icon = row.iconBox:CreateTexture(nil, "ARTWORK")
	row.icon:SetAllPoints()
	row.icon:SetTexCoord(Skin.CROP, 1 - Skin.CROP, Skin.CROP, 1 - Skin.CROP)
	Skin.IconBox(row.iconBox, row.icon, 1)
	row.tag = UI.Label(row, nil, "Small")
	row.tag:SetJustifyH("RIGHT")
	row.name = UI.Label(row, nil, "Body")
	row.name:SetJustifyH("LEFT")
	row.name:SetWordWrap(false)
	row.detail = UI.Label(row, nil, "SmallText")
	row.detail:SetJustifyH("LEFT")
	row.detail:SetWordWrap(false)
	row:RegisterForDrag("LeftButton")
	row:SetScript("OnDragStart", function(self)
		local entry = self.fuiData
		local book = C_SpellBook
		if entry and not entry.header and not entry.future and book and book.PickupSpellBookItem then
			book.PickupSpellBookItem(entry.slot, entry.bank)
		end
	end)
	row:HookScript("OnEnter", function(self)
		local entry = self.fuiData
		if not entry or entry.header then return end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetSpellBookItem(entry.slot, entry.bank)
		GameTooltip:AddLine(L.SPA_HINT, T.RGBA("textMuted"))
		GameTooltip:Show()
	end)
	row:HookScript("OnLeave", UI.HideTooltip)
end

local function UpdateRow(row, item)
	row.name:ClearAllPoints()
	row.tag:ClearAllPoints()
	if item.header then
		row.iconBox:Hide()
		row.detail:Hide()
		row.tag:SetText("")
		row.name:SetPoint("LEFT", GAP, 0)
		row.name:SetPoint("RIGHT", -GAP, 0)
		row.name:SetText(item.text)
		row.name:SetTextColor(T.RGBA("title"))
		row.name:SetAlpha(1)
		return
	end
	local dim = item.passive or item.future
	row.iconBox:Show()
	row.icon:SetTexture(item.icon or 134400)
	row.icon:SetDesaturated(dim)
	row.icon:SetAlpha(item.future and DIM or 1)
	row.tag:SetPoint("TOPRIGHT", -GAP, -5)
	row.tag:SetText(item.onBars == false and T.Paint("warning", L.SPA_OFF_BARS) or "")
	row.name:SetPoint("TOPLEFT", row.iconBox, "TOPRIGHT", GAP, 0)
	row.name:SetPoint("RIGHT", row.tag, "LEFT", -GAP, 0)
	local name = item.name
	if item.sub then name = name .. "  " .. T.Paint("textMuted", item.sub) end
	row.name:SetText(name)
	row.name:SetTextColor(T.RGBA(item.future and "textMuted" or "text"))
	row.name:SetAlpha(item.future and DIM or 1)
	row.detail:Show()
	row.detail:ClearAllPoints()
	row.detail:SetPoint("BOTTOMLEFT", row.iconBox, "BOTTOMRIGHT", GAP, 0)
	row.detail:SetPoint("RIGHT", -GAP, 0)
	row.detail:SetText(Detail(item))
end

local function ClickRow(_, item)
	if not item or item.header then return end
	if IsModifiedClick and IsModifiedClick("CHATLINK") then
		local book = C_SpellBook
		local link = book and book.GetSpellBookItemLink and F.ReadableText(book.GetSpellBookItemLink(item.slot, item.bank))
		if link and ChatEdit_InsertLink then ChatEdit_InsertLink(link) end
	end
end


--[[ What changes the list: read again (once per burst) while the page shows ]]--

local EVENTS = {"SPELLS_CHANGED", "LEARNED_SPELL_IN_TAB", "ACTIONBAR_SLOT_CHANGED"}
local events = CreateFrame("Frame")
local waiting = false
events:SetScript("OnEvent", function()
	if waiting then return end
	waiting = true
	C_Timer.After(0.2, function()
		waiting = false
		-- (hidden meanwhile: already marked to read the next time it shows)
		if page and page:IsVisible() and Training.PageChanged then Training.PageChanged(KEY) end
	end)
end)

-- the events only while the page shows; a page that hides is read again when it shows next
-- (Tab.lua's OnShow reads a page marked dirty)
local function Listen(on)
	if on then
		for _, event in ipairs(EVENTS) do pcall(events.RegisterEvent, events, event) end
		return
	end
	events:UnregisterAllEvents()
	if spec then spec.dirty = true end
end


--[[ The page ]]--

local function Build(frame)
	page = frame
	page:HookScript("OnShow", function() Listen(true) end)
	page:HookScript("OnHide", function() Listen(false) end)
	local title = UI.Label(page, L.SPA_TITLE, "Title")
	title:SetPoint("TOPLEFT", PAD, -PAD)
	count = UI.Label(page, nil, "Small")
	count:SetPoint("BOTTOMLEFT", title, "BOTTOMRIGHT", GAP, 1)
	-- (the search is the book's own box: Search)
	local offBars = UI.Check(page, {label = L.SPA_F_OFFBARS, tooltip = {L.SPA_F_OFFBARS, L.SPA_F_OFFBARS_TIP},
		onChange = function(value)
			R.offBars = value and true or false
			Fill()
		end})
	offBars:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -GAP)
	local passive = UI.Check(page, {label = L.SPA_F_PASSIVE, tooltip = {L.SPA_F_PASSIVE, L.SPA_F_PASSIVE_TIP},
		onChange = function(value)
			R.noPassive = value and true or false
			Fill()
		end})
	passive:SetPoint("LEFT", offBars, "RIGHT", GAP, 0)
	local best = UI.Check(page, {label = L.SPA_F_BEST, tooltip = {L.SPA_F_BEST, L.SPA_F_BEST_TIP},
		onChange = function(value)
			R.bestOnly = value and true or false
			local db = Saved()
			if db then db.spellsBestOnly = R.bestOnly end
			Fill()
		end})
	local db = Saved()
	R.bestOnly = db and db.spellsBestOnly and true or false
	best:SetChecked(R.bestOnly)
	best:SetPoint("LEFT", passive, "RIGHT", GAP, 0)

	list = UI.List(page, {rowHeight = ROW, spacing = 2, empty = L.SPA_EMPTY,
		build = BuildRow, update = UpdateRow, onClick = ClickRow})
	list:SetPoint("TOPLEFT", offBars, "BOTTOMLEFT", 0, -GAP)
	list:SetPoint("BOTTOMRIGHT", -PAD, PAD)
end

if Training and Training.AddBookPage then
	spec = {key = KEY, icon = TAB_ICON,
		tip = function(owner) UI.ShowTooltip(owner, L.SPA_TAB, L.SPA_TAB_TIP, "ANCHOR_RIGHT") end,
		build = Build, refresh = Refresh, search = Search}
	Training.AddBookPage(spec)
end
