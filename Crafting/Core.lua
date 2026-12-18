--[[
	ForeverUI - Crafting: our own professions window, in place of the recipes page of the game's
	(ProfessionsFrame, Blizzard_Professions) while it shows one of the character's own
	professions (docs/interfaces/profissoes.html).

	Files:
	  Core.lua      this one: the domain, its strings and saved data, the open profession's
	                recipes (read once per burst of TRADE_SKILL_LIST_UPDATE while the window is
	                open), the character's professions, crafting and its progress, taking the
	                game's window over, the command
	  Window.lua    the window: the professions and the skill bar on top, the recipes (list and
	                the selected one), the pages as bookmarks on the right edge
	  Level.lua     the "Level up" page: the Hub's leveling guide inside the window
	  Settings.lua  the options page (Game > Crafting)

	Taking over, and why the game's window stays open: a trade skill lives as long as the game's
	window is shown (its OnHide calls C_TradeSkillUI.CloseTradeSkill: the recipes, crafting and
	CraftRecipe need it open). So when it opens on the recipes of one of our professions (not
	the "Professions" overview page, not a linked, guild or NPC profession) and the option is
	on, the game's window is parked: alpha 0 at once, then (two frames later, once the Hub's
	window mover has taken its place) scaled to PARK_SCALE (a speck under a pixel: no click
	can land on it). The panel manager sets the scale again whenever it lays the panels out
	(checkFit): ShowUIPanel, HideUIPanel, UpdateUIPanelPositions and
	UpdateScaleForFitForOpenPanels are followed (hooksecurefunc) and the speck made again.
	Nothing is written on the game's frames: alpha and scale are set, the old scale is kept
	here. Why not Kit.Conceal (Kit.StandIn's session, as the trainer, vendor and mail windows):
	ProfessionsFrame is a "left" panel 750 wide (+35 xoffset); concealed at its full scale it
	keeps that width in the panel manager's layout (GetUIPanelWidth is the width times the
	scale), so a panel opened over ours (the character window, the spellbook) would be placed
	beyond an invisible 785 px gap, and when it does not fit there the manager hides the left
	panel (UpdateUIPanelPositions), which closes the trade skill. The speck weighs nothing there.
	  * ours closed (its X, Escape, the command): the game's window is hidden (HideUIPanel; in
	    combat, where addons may not hide panels, Hide), which closes the trade skill; its scale
	    and alpha come back once it is hidden
	  * the game's closed (Escape reaches its own handler too, the profession unlearned, the
	    micro button toggling it): ours closes with it
	  * "Game window" in our title bar, or a linked or guild profession opened while ours is
	    open: ours closes and the game's window comes back as it is (scale, alpha, laid out
	    again), the trade skill kept open; it is left alone ("Game window") until it closes.
	  * the game's "Professions" page (its book page) shown: our overview in its place
	    (TakeBook). The game's window goes away when no profession of ours is open behind it,
	    or stays parked under ours when one is; a second ask while ours shows the overview
	    closes ours, as the game's toggles. In combat (no panel may be hidden from here then)
	    the game's page stays, and ours, if parked over it, hands over.

	Performance: closed, nothing runs but TRADE_SKILL_SHOW and TRADE_SKILL_DATA_SOURCE_CHANGED
	(rare; a flag test), PLAYER_REGEN_DISABLED / ENABLED (Overview.lua: its few secure buttons
	handed to their holder; placed again only while its page shows) and the four panel hooks
	above, global for the whole session (a flag test each). Open, a burst of
	TRADE_SKILL_LIST_UPDATE is read once (READ_DELAY after the last) into entry tables reused
	from one read to the next; how many of each recipe the bags allow is counted again only on
	BAG_UPDATE_DELAYED; the crafting events are listened to only while a craft runs.

	Every craft starts from a click (docs/hub/REGRAS-BLIZZARD.md): Craft, Craft all. Moving
	stops a run of crafts (the game interrupts the cast and drops the rest); the progress says
	so.
--]]

local _, F = ...
local ns = F:NewDomain("Crafting", {defer = "timer"})
ns.L = F.L
local L = ns.L

local type, ipairs, pcall, tonumber, select = type, ipairs, pcall, tonumber, select
local floor, min, huge = math.floor, math.min, math.huge
local wipe, concat = wipe, table.concat
local ReadableText, ReadableNumber, Readable = F.ReadableText, F.ReadableNumber, F.Readable

F.AddStrings({
	CRF_CMD = "your professions window (recipes, level up); /foui craft game opens the game's",
	CRF_TITLE = "Professions",
	CRF_GAME_WINDOW_TIP = "The game's professions window, as it is: specializations, the guild's crafters, its own filters. ForeverUI's comes back the next time a profession opens.",
	CRF_NO_PROFESSION = "Open one of your professions first (its spell, or the Professions window).",
	CRF_SWITCH_FAILED = "The game did not open that profession from here: use its spell.",
	CRF_SKILL = "%s  %d / %d",
	CRF_TRAIN = "Train the next rank",
	CRF_TAB_TIP = "Skill %d / %d. A click opens this profession.",
	-- pages
	CRF_TAB_OVERVIEW = "Professions",
	CRF_TAB_LEVEL = "Level up",
	-- the overview
	CRF_OV_NONE = "No profession",
	CRF_OV_NONE_TIP = "A trainer in a city teaches one.",
	CRF_OV_SKILL = "%d / %d",
	CRF_OV_SKILL_MOD = "%d (+%d) / %d",
	CRF_OV_OPEN = "Click: open its recipes here.",
	CRF_OV_SPELL = "Click: use it. Drag it to an action bar.",
	CRF_OV_COMBAT = "Not in combat.",
	CRF_OV_UNLEARN = "Unlearn",
	CRF_OV_UNLEARN_Q = "Unlearn %s? Its skill and every recipe of it are lost.",
	-- recipes
	CRF_SEARCH = "Name, product or reagent",
	CRF_F_MAKE = "Can make",
	CRF_F_MAKE_TIP = "Only the recipes your bags have every reagent for.",
	CRF_F_SKILL = "Gives points",
	CRF_F_SKILL_TIP = "Only the orange, yellow and green recipes: those that can still raise your skill.",
	CRF_F_LIST = "On the list",
	CRF_F_LIST_TIP = "Only the recipes on your shopping list.",
	CRF_SHOWING = "%d of %d",
	CRF_LOADING = "Reading the recipes...",
	CRF_NO_MATCH = "No recipe matches the search and the filters.",
	CRF_OTHER = "Other",
	CRF_ROW_TIP = "Shift-click: link the recipe in the chat.",
	CRF_ON_LIST = "On your shopping list: %d",
	-- the selected recipe
	CRF_PICK = "Pick a recipe on the left.",
	CRF_MAKES = "Makes %s",
	CRF_DIFF_0 = "Always gives a point",
	CRF_DIFF_1 = "Usually gives a point",
	CRF_DIFF_2 = "Seldom gives a point",
	CRF_DIFF_3 = "Gives no more points",
	CRF_SKILL_UPS = "%d points",
	CRF_REQUIRES = "Requires: %s",
	CRF_COOLDOWN = "Cooldown: %s",
	CRF_REAGENTS = "Reagents",
	CRF_IN_BANK = "+%d in the bank",
	CRF_HAVE_TIP = "In your bags: %d\nIn the bank: %d\nNeeded: %d",
	CRF_ADD_LIST = "Add to the shopping list",
	CRF_ADD_LIST_TIP = "Adds the quantity chosen below to the Hub's shopping list (its window lists the reagents still missing).",
	CRF_CRAFT = "Craft",
	CRF_CRAFT_ALL = "Craft all (%d)",
	CRF_MAX_TIP = "As many as your bags allow.",
	CRF_ENCHANT_NOTE = "After the click, pick the item to enchant.",
	CRF_PROGRESS = "Crafting %d / %d",
	CRF_DONE = "Done: %d",
	CRF_STOPPED = "Stopped at %d / %d",
	CRF_MOVED = "You moved: stopped at %d / %d",
	-- level up
	CRF_LEVEL_HEAD = "What to craft next to raise %s",
	CRF_LEVEL_NONE = "No known recipe still gives points: learn new ones from a trainer or a recipe.",
	CRF_LEVEL_CAN = "Can make %d",
	CRF_LEVEL_BANK = "(with the bank)",
	CRF_LEVEL_MISSING = "Missing %d x %s",
	CRF_LEVEL_HINT = "Click: open the recipe. Shift-click: 1 to the shopping list; Ctrl-click: 5. Cheapest per point first, those you can make now on top.",
	CRF_LEVEL_NO_HUB = "The leveling guide is part of the Hub's professions (Options > Professions).",
	-- options
	CRF_PAGE = "Crafting",
	CRF_SET_DESC = "ForeverUI's own professions window, in place of the recipes page of the game's when one of your professions opens.",
	CRF_SET_ENABLED = "Our professions window",
	CRF_SET_ENABLED_TIP = "Your professions and the Professions page (the overview) open in ForeverUI's window. Off: the game's window (dressed by the skin, if on). Other players' and the guild's professions always open in the game's.",
}, {
	CRF_CMD = "a janela das suas profissões (receitas, subir nível); /foui craft game abre a do jogo",
	CRF_TITLE = "Profissões",
	CRF_GAME_WINDOW_TIP = "A janela de profissões do jogo, como ela é: especializações, os artesãos da guilda, os filtros dela. A do ForeverUI volta na próxima vez que uma profissão abrir.",
	CRF_NO_PROFESSION = "Abra uma das suas profissões primeiro (a magia dela ou a janela Profissões).",
	CRF_SWITCH_FAILED = "O jogo não abriu essa profissão daqui: use a magia dela.",
	CRF_SKILL = "%s  %d / %d",
	CRF_TRAIN = "Treine o próximo nível",
	CRF_TAB_TIP = "Perícia %d / %d. Um clique abre esta profissão.",
	CRF_TAB_OVERVIEW = "Profissões",
	CRF_TAB_LEVEL = "Subir nível",
	CRF_OV_NONE = "Nenhuma profissão",
	CRF_OV_NONE_TIP = "Um instrutor numa cidade ensina.",
	CRF_OV_SKILL = "%d / %d",
	CRF_OV_SKILL_MOD = "%d (+%d) / %d",
	CRF_OV_OPEN = "Clique: abrir as receitas aqui.",
	CRF_OV_SPELL = "Clique: usar. Arraste para uma barra de ações.",
	CRF_OV_COMBAT = "Fora de combate.",
	CRF_OV_UNLEARN = "Esquecer",
	CRF_OV_UNLEARN_Q = "Esquecer %s? A perícia e todas as receitas dela se perdem.",
	CRF_SEARCH = "Nome, produto ou reagente",
	CRF_F_MAKE = "Dá para fazer",
	CRF_F_MAKE_TIP = "Só as receitas com todos os reagentes nas bolsas.",
	CRF_F_SKILL = "Dá ponto",
	CRF_F_SKILL_TIP = "Só as receitas laranja, amarelas e verdes: as que ainda podem subir a perícia.",
	CRF_F_LIST = "Na lista",
	CRF_F_LIST_TIP = "Só as receitas da sua lista de compras.",
	CRF_SHOWING = "%d de %d",
	CRF_LOADING = "Lendo as receitas...",
	CRF_NO_MATCH = "Nenhuma receita com essa busca e esses filtros.",
	CRF_OTHER = "Outras",
	CRF_ROW_TIP = "Shift+clique: põe o link da receita no chat.",
	CRF_ON_LIST = "Na sua lista de compras: %d",
	CRF_PICK = "Escolha uma receita à esquerda.",
	CRF_MAKES = "Faz %s",
	CRF_DIFF_0 = "Sempre dá ponto",
	CRF_DIFF_1 = "Quase sempre dá ponto",
	CRF_DIFF_2 = "Raramente dá ponto",
	CRF_DIFF_3 = "Não dá mais ponto",
	CRF_SKILL_UPS = "%d pontos",
	CRF_REQUIRES = "Requer: %s",
	CRF_COOLDOWN = "Recarga: %s",
	CRF_REAGENTS = "Reagentes",
	CRF_IN_BANK = "+%d no banco",
	CRF_HAVE_TIP = "Nas bolsas: %d\nNo banco: %d\nPrecisa: %d",
	CRF_ADD_LIST = "Adicionar à lista de compras",
	CRF_ADD_LIST_TIP = "Põe a quantidade escolhida abaixo na lista de compras do Hub (a janela dela mostra os reagentes que ainda faltam).",
	CRF_CRAFT = "Fabricar",
	CRF_CRAFT_ALL = "Fabricar tudo (%d)",
	CRF_MAX_TIP = "Quantos as suas bolsas permitem.",
	CRF_ENCHANT_NOTE = "Depois do clique, escolha o item a encantar.",
	CRF_PROGRESS = "Fabricando %d / %d",
	CRF_DONE = "Pronto: %d",
	CRF_STOPPED = "Parou em %d / %d",
	CRF_MOVED = "Você se mexeu: parou em %d / %d",
	CRF_LEVEL_HEAD = "O que fabricar para subir %s",
	CRF_LEVEL_NONE = "Nenhuma receita conhecida ainda dá ponto: aprenda novas com um instrutor ou uma receita.",
	CRF_LEVEL_CAN = "Dá para fazer %d",
	CRF_LEVEL_BANK = "(com o banco)",
	CRF_LEVEL_MISSING = "Faltam %d x %s",
	CRF_LEVEL_HINT = "Clique: abre a receita. Shift+clique: 1 na lista de compras; Ctrl+clique: 5. O mais barato por ponto primeiro, os que dá para fazer agora no topo.",
	CRF_LEVEL_NO_HUB = "O guia para subir nível é parte das profissões do Hub (Opções > Profissões).",
	CRF_PAGE = "Fabricação",
	CRF_SET_DESC = "A janela de profissões própria do ForeverUI, no lugar da página de receitas da janela do jogo quando uma das suas profissões abre.",
	CRF_SET_ENABLED = "Nossa janela de profissões",
	CRF_SET_ENABLED_TIP = "As suas profissões e a página Profissões (visão geral) abrem na janela do ForeverUI. Desligado: a janela do jogo (com a skin, se ligada). As profissões de outros jogadores ou da guilda sempre abrem na do jogo.",
})

-- our painted icon (the window's medallion when the profession has none, the options page)
ns.icon = "Media/Micro/micro_professions"

-- Our painted icon per profession (Media/Tabs), by its base skill line (the same as the skin's:
-- Blizzard/Professions.lua)
ns.ICONS = {
	[171] = "prof_alchemy", [164] = "prof_blacksmithing", [333] = "prof_enchanting",
	[202] = "prof_engineering", [182] = "prof_herbalism", [165] = "prof_leatherworking",
	[186] = "prof_mining", [393] = "prof_skinning", [197] = "prof_tailoring",
	[185] = "prof_cooking", [129] = "prof_firstaid", [356] = "prof_fishing",
}

local READ_DELAY = 0.15 -- a burst of TRADE_SKILL_LIST_UPDATE read once, this long after the last
local PARK_SCALE = 0.001 -- the game's window while parked: under a pixel
local STOP_DELAY = 0.25 -- UPDATE_TRADESKILL_CAST_STOPPED weighed this long after (the last craft's success may follow it)
local RESULT_TIME = 5 -- "Done" / "Stopped" stays this long under the buttons


--[[ Saved data ]]--

ns.defaults = {
	enabled = true, -- our window in place of the game's recipes page
	tab = "recipes", -- the last page: overview, recipes or level
	lastLine = false, -- the skill line of the profession last opened here
	make = false, -- the filters: can make, gives points, on the shopping list
	skill = false,
	list = false,
	collapsed = {}, -- [category ID] = true: a category folded in the list
	last = {}, -- [skill line] = the recipe last selected
	scale = 1,
	positions = {},
}

ns:OnLoad(function()
	local saved = F.saved
	saved.crafting = F.MergeDefaults(type(saved.crafting) == "table" and saved.crafting or {}, ns.defaults)
	ns.db = saved.crafting
	ns:Fire("Loaded")
end)

F.Settings:On("Reset", function()
	if ns.db then F.MergeDefaults(ns.db, ns.defaults) end
end)


--[[ Small helpers ]]--

-- the Hub's professions (Hub/Professions: Data, Guide, Shopping), when loaded
local function Prof()
	local hub = F.Hub
	return hub and hub.Professions
end
ns.Prof = Prof

local function Hub(name)
	local hub = F.Hub
	return hub and hub[name]
end

local function Api(name)
	local api = C_TradeSkillUI
	return api and api[name]
end

-- a call of C_TradeSkillUI's that may be missing or fail: its first result, or nil
local function Ask(name, ...)
	local func = Api(name)
	if type(func) ~= "function" then return nil end
	local ok, value = pcall(func, ...)
	if ok then return value end
end

-- the trade skill open now is one of the character's own (not a linked, guild or NPC one)
function ns.OwnOpen()
	if not Api("GetAllRecipeIDs") then return false end
	local base = Ask("GetBaseProfessionInfo")
	if not (type(base) == "table" and (ReadableNumber(base.professionID) or 0) ~= 0) then return false end
	return not (Ask("IsTradeSkillLinked") or Ask("IsTradeSkillGuild") or Ask("IsNPCCrafting") or Ask("IsRuneforging"))
end

-- skill line, name, skill and maximum of the open profession (the Hub's reading)
local function OpenProfession()
	local prof = Prof()
	if prof and prof.GetOpenProfession then return prof:GetOpenProfession() end
end

-- how many crafts the reagents (flat {itemID, amount...}) allow: bags + bank, bags only
local function Possible(reagents)
	local prof = Prof()
	if not (prof and reagents and #reagents > 0) then return 0, 0 end
	local all, bags = huge, huge
	for i = 1, #reagents, 2 do
		local have, inBags = prof:Count(reagents[i])
		local amount = reagents[i + 1]
		all = min(all, floor(have / amount))
		bags = min(bags, floor(inBags / amount))
	end
	return all, bags
end


--[[ The open profession: its recipes ]]--

-- Book.list: the learned recipes of the open profession (entries reused from one read to the
-- next, by recipe ID in Book.byID):
--   id, name, icon, cat (category ID), diff (Prof.ORANGE ... Prof.GRAY), ups (skill points of
--   an orange craft), enchant, verb (the game's word for crafting it, or nil), reagents (flat
--   {itemID, amount...}), product (itemID or nil), count (how many the bags allow), fold (the
--   search text, built when needed)
-- Book.line, .name, .skill, .max: the profession; Book.version grows with each read.
local Book = {list = {}, byID = {}, cats = {}, version = 0, ready = false}
ns.Book = Book

local SKIP = {"isDummyRecipe", "isRecraft", "isSalvageRecipe", "isGatheringRecipe"}

-- {id, name, order, parent} of a category (cached for the profession), or nil
function ns.Category(id)
	if type(id) ~= "number" then return nil end
	local cat = Book.cats[id]
	if cat == nil then
		local info = Ask("GetCategoryInfo", id)
		if type(info) == "table" then
			cat = {id = id, name = ReadableText(info.name) or "", order = ReadableNumber(info.uiOrder) or 0,
				parent = ReadableNumber(info.parentCategoryID)}
		else
			cat = false
		end
		Book.cats[id] = cat
	end
	return cat or nil
end

-- the reagents and product of a recipe: the Hub's (kept for every character), else read now
local function Reagents(id)
	local prof = Prof()
	if not prof then return nil end
	local recipe = prof.GetRecipe and prof:GetRecipe(id)
	if recipe then return recipe.r, recipe.o end
	if prof.ReadReagents then return prof.ReadReagents(id) end
end

local function Skipped(info)
	if not Readable(info.learned) then return true end
	for _, key in ipairs(SKIP) do
		if Readable(info[key]) then return true end
	end
	return false
end

function Book:Count()
	local craftable = Api("GetCraftableCount")
	for _, e in ipairs(self.list) do
		local count
		if craftable then
			local ok, value = pcall(craftable, e.id)
			count = ok and ReadableNumber(value) or nil
		end
		if not count then
			local _, bags = Possible(e.reagents)
			count = bags
		end
		e.count = count or 0
	end
end

function Book:Read()
	if Ask("IsDataSourceChanging") then
		ns.ReadSoon()
		return
	end
	if not ns.OwnOpen() then return end
	local line, name, skill, maxSkill = OpenProfession()
	if line ~= self.line then
		wipe(self.cats)
		wipe(self.byID)
		self.line = line
	end
	if line and ns.db then ns.db.lastLine = line end
	self.name, self.skill, self.max = name, skill or 0, maxSkill or 0
	local list, count = self.list, 0
	local ids = Ask("GetAllRecipeIDs")
	for _, id in ipairs(type(ids) == "table" and ids or {}) do
		local info = Ask("GetRecipeInfo", id)
		if type(info) == "table" and not Skipped(info) then
			count = count + 1
			local e = self.byID[id]
			if not e then
				e = {id = id}
				self.byID[id] = e
			end
			local recipeName = ReadableText(info.name) or "?"
			if recipeName ~= e.name then e.fold = nil end
			e.name, e.icon = recipeName, info.icon
			e.cat = ReadableNumber(info.categoryID)
			e.diff = ReadableNumber(info.relativeDifficulty)
			e.ups = ReadableNumber(info.numSkillUps) or 1
			e.enchant = Readable(info.isEnchantingRecipe) and true or false
			e.verb = ReadableText(info.abilityVerb) or ReadableText(info.alternateVerb)
			if not e.reagents then e.reagents, e.product = Reagents(id) end
			list[count] = e
		end
	end
	for i = #list, count + 1, -1 do list[i] = nil end
	self:Count()
	-- (an empty list while the game has not loaded the recipes yet is not a reading)
	self.ready = count > 0 or not Api("IsTradeSkillReady") or Ask("IsTradeSkillReady") and true or false
	self.version = self.version + 1
	ns:Fire("Book")
end

function ns.ReadSoon()
	ns:Defer("read", function() F.Call(Book.Read, Book) end, READ_DELAY)
end

-- the folded text a search looks in: the name, the product's and the reagents' (cached once every
-- item name was known)
function ns.SearchText(e)
	if e.fold then return e.fold end
	local prof = Prof()
	local parts, complete = {e.name}, true
	local function Add(itemID)
		local name = prof and prof:ItemName(itemID)
		if type(name) == "string" then parts[#parts + 1] = name else complete = false end
	end
	if e.product then Add(e.product) end
	local reagents = e.reagents or {}
	for i = 1, #reagents, 2 do Add(reagents[i]) end
	local text = F.Fold(concat(parts, " "))
	if complete then e.fold = text end
	return text
end

-- in the bags + bank, in the bags (the Hub's count: the game keeps the bank's after it closes)
function ns.Count(itemID)
	local prof = Prof()
	if not prof then return 0, 0 end
	return prof:Count(itemID)
end

function ns.Possible(e)
	return Possible(e and e.reagents)
end

-- seconds left on the recipe's cooldown (nil when ready or without one)
function ns.Cooldown(id)
	local func = Api("GetRecipeCooldown")
	if not func then return nil end
	local ok, cooldown, _, charges, maxCharges = pcall(func, id)
	cooldown = ok and ReadableNumber(cooldown) or nil
	if not cooldown or cooldown <= 0 then return nil end
	if (ReadableNumber(maxCharges) or 0) > 0 and (ReadableNumber(charges) or 0) > 0 then return nil end
	return cooldown
end

-- {name, met} of what the recipe needs nearby (an anvil, a forge), or an empty list
function ns.Requirements(id)
	local list = {}
	local reqs = Ask("GetRecipeRequirements", id)
	for _, req in ipairs(type(reqs) == "table" and reqs or {}) do
		local name = ReadableText(req.name)
		if name then list[#list + 1] = {name = name, met = Readable(req.met) and true or false} end
	end
	return list
end

-- the product's link (an item), else the recipe's (an enchant's spell), or nil
function ns.Link(e)
	local output = Ask("GetRecipeOutputItemData", e.id)
	local link = type(output) == "table" and ReadableText(output.hyperlink)
	if link then return link end
	return ReadableText(Ask("GetRecipeItemLink", e.id)) or ReadableText(Ask("GetRecipeLink", e.id))
end

-- the least and most a craft makes (cached on the entry)
function ns.Quantity(e)
	if e.qmin == nil then
		local schematic = Ask("GetRecipeSchematic", e.id, false)
		e.qmin = type(schematic) == "table" and ReadableNumber(schematic.quantityMin) or 1
		e.qmax = type(schematic) == "table" and ReadableNumber(schematic.quantityMax) or e.qmin
	end
	return e.qmin, e.qmax
end


--[[ The character's professions (the tabs) ]]--

-- the profession's spell that opens its recipes (Mining's smelting, not its tracking), or nil
local function CraftSpell(offset, count)
	if not (C_SpellBook and C_SpellBook.GetSpellBookItemInfo and Enum.SpellBookSpellBank) then return nil end
	for i = 1, count or 0 do
		local ok, info = pcall(C_SpellBook.GetSpellBookItemInfo, offset + i, Enum.SpellBookSpellBank.Player)
		local spellID = ok and type(info) == "table" and ReadableNumber(info.spellID)
		if spellID then
			local canShow = Api("CanTradeSkillShowCraftingUI")
			if not canShow or Ask("CanTradeSkillShowCraftingUI", spellID) then return spellID end
		end
	end
end

-- {line, name, texture, rank, max, icon} of each profession of the character with recipes
function ns.Professions()
	local list = {}
	if not (GetProfessions and GetProfessionInfo) then return list end
	local slots = {GetProfessions()}
	for i = 1, select("#", GetProfessions()) do
		local index = slots[i]
		if index then
			local name, texture, rank, maxRank, numSpells, offset, line = GetProfessionInfo(index)
			line = ReadableNumber(line)
			if line and CraftSpell(ReadableNumber(offset) or 0, ReadableNumber(numSpells)) then
				list[#list + 1] = {line = line, name = ReadableText(name) or "", texture = texture,
					rank = ReadableNumber(rank) or 0, max = ReadableNumber(maxRank) or 0, icon = ns.ICONS[line]}
			end
		end
	end
	return list
end

local switching = 0 -- GetTime() of a profession asked from ours (the game's window closes and opens again)
local asked -- its skill line
local SWITCH_TIME = 1

-- another of the character's professions, from a click on its tab or card: true when asked
function ns.OpenProfession(line)
	if not line then return false end
	if line == Book.line and ns.OwnOpen() then return true end
	switching = GetTime()
	asked = line
	local opened = Ask("OpenTradeSkill", line)
	if not opened then
		switching = 0
		F:Print(L.CRF_SWITCH_FAILED)
		return false
	end
	return true
end

-- the profession last opened here, else the first with recipes
function ns.LastLine()
	local last = ns.db and ns.db.lastLine
	local list = ns.Professions()
	for _, info in ipairs(list) do
		if info.line == last then return last end
	end
	return list[1] and list[1].line or nil
end

local function Switching()
	return GetTime() - switching < SWITCH_TIME
end

-- the profession asked from ours whose recipes have not been read yet (its page waits for them:
-- the one open before would show a moment), or nil
function ns.Awaited()
	if asked and Switching() and Book.line ~= asked then return asked end
end


--[[ Crafting and its progress ]]--

-- Run: the crafts asked by the last click: id, name, total, done, state ("run", then "done",
-- "stopped" or "moved"; nil once the result has been shown RESULT_TIME)
local Run = {}
ns.Run = Run
local watcher = CreateFrame("Frame")

local function Watch(on)
	if on then
		watcher:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
		watcher:RegisterUnitEvent("UNIT_SPELLCAST_INTERRUPTED", "player")
		watcher:RegisterUnitEvent("UNIT_SPELLCAST_FAILED", "player")
		for _, event in ipairs({"UPDATE_TRADESKILL_CAST_STOPPED", "PLAYER_STARTED_MOVING", "TRADE_SKILL_CLOSE"}) do
			pcall(watcher.RegisterEvent, watcher, event)
		end
	else
		watcher:UnregisterAllEvents()
	end
end

local function Finish(state)
	if Run.state ~= "run" then return end
	Run.state = state
	Watch(false)
	ns:Fire("Progress")
	ns:Defer("result", function()
		if Run.state ~= "run" then
			Run.state = nil
			ns:Fire("Progress")
		end
	end, RESULT_TIME)
end

watcher:SetScript("OnEvent", function(_, event, _, _, spellID)
	if event == "UNIT_SPELLCAST_SUCCEEDED" then
		if Readable(spellID) ~= Run.id then return end
		Run.done = Run.done + 1
		if Run.done >= Run.total then Finish("done") else ns:Fire("Progress") end
	elseif event == "UNIT_SPELLCAST_INTERRUPTED" or event == "UNIT_SPELLCAST_FAILED" then
		if Readable(spellID) == Run.id then Finish("stopped") end
	elseif event == "UPDATE_TRADESKILL_CAST_STOPPED" then
		ns:Defer("stopped", function()
			if Run.state == "run" and (ReadableNumber(Ask("GetRemainingRecasts")) or 0) == 0 then Finish("stopped") end
		end, STOP_DELAY)
	elseif event == "PLAYER_STARTED_MOVING" then
		Finish("moved")
	elseif event == "TRADE_SKILL_CLOSE" then
		Finish("stopped")
	end
end)

-- count crafts of a recipe, from a click (Craft, Craft all); an enchant one at a time (its item
-- is picked after)
function ns.Craft(e, count)
	count = floor(tonumber(count) or 1)
	if e.enchant then count = 1 end
	if count < 1 or Run.state == "run" then return end
	local craft = Api("CraftRecipe")
	if not craft then return end
	if not F.Try(craft, nil, e.id, count) then return end
	Run.id, Run.name, Run.total, Run.done, Run.state = e.id, e.name, count, 0, "run"
	Watch(true)
	ns:Fire("Progress")
end


--[[ The Hub's shopping list and leveling guide ]]--

function ns.OnList(id)
	local prof = Prof()
	local list = prof and prof.list
	return type(list) == "table" and list[id] or nil
end

function ns.AddToList(id, amount)
	local prof, shopping = Prof(), Hub("Shopping")
	if not (prof and shopping and shopping.Add) then return end
	if not prof:GetRecipe(id) then prof:Scan() end
	shopping:Add(id, amount or 1)
end

-- the guide's suggestions (Hub/Professions/Guide.lua): {id, name, icon, difficulty, crafts,
-- bags, missing, missingCount, perPoint, cost, unseen, chance}, best first; nil without the
-- Hub's guide
function ns.Suggestions()
	local guide = Hub("ProfessionGuide")
	if not (guide and guide.Suggestions) then return nil end
	return guide:Suggestions()
end

-- a suggestion's costs at the prices seen: one craft, per expected point ("" without the guide)
function ns.CostTexts(entry)
	local guide = Hub("ProfessionGuide")
	if not (guide and guide.CostTexts) then return "", "" end
	return guide:CostTexts(entry)
end

-- a suggestion's costs and each material's price on a tooltip (the guide's own lines)
function ns.AddCostLines(tooltip, entry)
	local guide = Hub("ProfessionGuide")
	if guide and guide.AddCostLines then guide:AddCostLines(tooltip, entry) end
end

local function GuideUpdate()
	local guide = Hub("ProfessionGuide")
	if guide and guide.Update then guide:Update() end
end


--[[ While the window is open ]]--

local open = false

local function OnListUpdate() ns.ReadSoon() end

local function OnBags()
	if not Book.ready then return end
	Book:Count()
	ns:Fire("Bags")
end

local function OnSkills() ns:Fire("Skills") end

local function Listen(on)
	local fn = on and ns.RegisterEvent or ns.UnregisterEvent
	fn(ns, "TRADE_SKILL_LIST_UPDATE", OnListUpdate)
	fn(ns, "TRADE_SKILL_DATA_SOURCE_CHANGED", OnListUpdate)
	fn(ns, "NEW_RECIPE_LEARNED", OnListUpdate)
	fn(ns, "BAG_UPDATE_DELAYED", OnBags)
	fn(ns, "SKILL_LINES_CHANGED", OnSkills)
end

-- the window opened or closed (Window.lua tells)
function ns.SetOpen(value)
	if open == value then return end
	open = value
	Listen(value)
	if value then F.Call(Book.Read, Book) end
	GuideUpdate()
end


--[[ Taking the game's window over ]]--

local game -- ProfessionsFrame, once Blizzard_Professions is loaded
local parked = false -- the game's window is parked under ours
local passthrough = false -- the game's window was asked for (Game window): left alone until it closes
local handing = false -- ours closing without closing the trade skill (the game's comes back)
local holding = false -- alpha 0 while a profession may be opening (see Hold)
local oldScale -- the game's scale before it was parked
local TakeBook

local function Shown(frame)
	return F.IsFrame(frame) and frame:IsShown()
end

-- the game's window shows the recipes of one of our professions
local function Eligible()
	if not (ns.db and ns.db.enabled) or passthrough or not Shown(game) then return false end
	if Shown(game.BookPage) or not Shown(game.CraftingPage) then return false end
	return ns.OwnOpen()
end

-- the speck: made again after every lay-out of the panels while parked
local function Shrink()
	if not (parked and Shown(game)) then return end
	game:SetAlpha(0)
	local scale = game:GetScale()
	if scale and scale > PARK_SCALE * 10 then
		oldScale = scale
		pcall(game.SetScale, game, PARK_SCALE)
	end
end

local function Park()
	parked, holding = true, false
	game:SetAlpha(0)
	-- (two frames on: the Hub's mover keeps the place and scale it sees one frame after the show)
	C_Timer.After(0, function() C_Timer.After(0, Shrink) end)
end

-- the game's window as it was; laid out again by the panel manager when it stays shown
local function Unpark()
	if not parked then return end
	parked = false
	if oldScale then pcall(game.SetScale, game, oldScale) end
	oldScale = nil
	game:SetAlpha(1)
	if game:IsShown() and UpdateUIPanelPositions then pcall(UpdateUIPanelPositions, game) end
end

-- A profession of ours opened under ours (parked): its recipes, unless the player just asked for
-- the Professions page (the game's window, shown again, casts the profession it last showed:
-- RecastSelectedProfession; that one stays parked under our overview).
local bookAsked = 0 -- GetTime() of the player's ask for the Professions page
local BOOK_RECAST = 2

local function ShowParked()
	if not Switching() and GetTime() - bookAsked < BOOK_RECAST then
		ns:Open("overview")
	else
		ns:OpenRecipes()
	end
end

-- ours closes and the game's window comes back with the trade skill still open
local function HandOver()
	handing = true
	if ns.IsShown and ns.IsShown() then ns:Close() end
	handing = false
	Unpark()
	GuideUpdate()
end

local function Take()
	if parked then
		if not ns.OwnOpen() then
			HandOver()
		elseif Switching() and ns.IsShown and ns.IsShown() then
			-- another of ours asked from ours while one was parked: the game's window stays shown
			-- (no OnShow), so the page asked (a card of the overview: the recipes) is shown here
			ns:Open()
		end
		return
	end
	if not Eligible() then return end
	Park()
	ShowParked()
end

-- The game's window shown while no profession is open yet (its OnShow casts the last one again):
-- alpha 0 a moment, so it does not flash before ours; back to 1 if no profession of ours came.
local function Hold()
	if parked or holding or passthrough or not (ns.db and ns.db.enabled) then return end
	if Shown(game.BookPage) or not Shown(game.CraftingPage) then return end
	holding = true
	game:SetAlpha(0)
	C_Timer.After(0.5, function()
		if holding and not parked then game:SetAlpha(1) end
		holding = false
	end)
end

local function Check()
	C_Timer.After(0, function() F.Call(Take) end)
end

-- The game's Professions page (its book page): our overview in its place. Its window goes away
-- (nothing to keep: no profession of ours behind it), or stays parked when one is (then ours just
-- shows its overview). A second ask while ours shows it closes ours, as the game's toggles.
-- In combat the game's stays (hiding a panel from here is refused then).
TakeBook = function()
	if passthrough or not (ns.db and ns.db.enabled) or InCombatLockdown() then
		if parked then HandOver() end
		return
	end
	if parked then
		ns:Open("overview")
		return
	end
	local toggle = ns.IsShown and ns.IsShown() and ns.db.tab == "overview"
	if not Switching() then bookAsked = toggle and 0 or GetTime() end
	game:SetAlpha(0)
	C_Timer.After(0, function()
		-- A card of our overview asked for a profession: the game's window opens again on the page
		-- it had (this one) and moves to the profession's. Not an ask for the overview: Take parks
		-- it and ours shows the recipes (were the profession not to come, the game's comes back).
		if parked then return end
		if Switching() then
			C_Timer.After(SWITCH_TIME, function()
				if not parked and Shown(game) then game:SetAlpha(1) end
			end)
			return
		end
		if Shown(game) and Shown(game.BookPage) then
			pcall(HideUIPanel, game)
			if game:IsShown() then game:Hide() end
		end
		if not parked then game:SetAlpha(1) end
		if toggle then ns:Close() else ns:Open("overview") end
	end)
end

local function HookGameWindow()
	game = _G.ProfessionsFrame
	if not F.IsFrame(game) then
		game = nil
		return
	end
	game:HookScript("OnShow", function()
		if Eligible() then
			F.Call(Park)
			ShowParked()
		else
			F.Call(Hold)
			Check()
		end
	end)
	game:HookScript("OnHide", function()
		passthrough = false
		holding = false
		if not parked then
			game:SetAlpha(1)
			-- (shown unparked a moment, alpha 0, while a profession opened: closing it, as Escape
			-- does, closes the trade skill, so ours goes too, unless it shows the overview)
			if ns.IsShown and ns.IsShown() and ns.db.tab ~= "overview" and not Switching() then
				handing = true
				ns:Close()
				handing = false
			end
			return
		end
		Unpark()
		if not (ns.IsShown and ns.IsShown()) then return end
		if Switching() then
			-- another profession asked from ours: the game's window opens again with it; if not, the overview
			C_Timer.After(SWITCH_TIME, function()
				if not parked and ns.IsShown() then ns:Open("overview") end
			end)
			return
		end
		handing = true
		ns:Close()
		handing = false
	end)
	if F.IsFrame(game.BookPage) then
		game.BookPage:HookScript("OnShow", function() F.Call(TakeBook) end)
	end
	for _, name in ipairs({"ShowUIPanel", "HideUIPanel", "UpdateUIPanelPositions", "UpdateScaleForFitForOpenPanels"}) do
		if type(_G[name]) == "function" then
			hooksecurefunc(name, function() if parked then F.Call(Shrink) end end)
		end
	end
end

-- (always: a profession opening, or switching to a linked one under ours)
ns:RegisterEvent("TRADE_SKILL_SHOW", function()
	if game then Check() end
	if open then ns.ReadSoon() end
end)

ns:RegisterEvent("TRADE_SKILL_DATA_SOURCE_CHANGED", function()
	if parked then Check() end
end)

-- Ours closed (Window.lua's onClose): the game's window hidden too, which closes the trade skill
-- (unless ours is closing because the game's comes back).
function ns.Closed()
	ns.SetOpen(false)
	if handing or not parked then return end
	if Shown(game) then
		if InCombatLockdown() or not HideUIPanel then
			game:Hide()
		else
			pcall(HideUIPanel, game)
			if game:IsShown() then game:Hide() end
		end
	end
	Unpark()
end

-- The game's window as it is (specializations, the guild's crafters...), until it closes.
function ns.OpenGameWindow()
	if not Shown(game) then
		F:Print(L.CRF_NO_PROFESSION)
		return
	end
	passthrough = true
	HandOver()
end

-- ours again over the game's window left alone (the command)
local function TakeBack()
	passthrough = false
	if Eligible() then
		Park()
		ns:OpenRecipes()
		return true
	end
	return false
end

function ns.IsParked()
	return parked
end

ns:On("Loaded", function()
	F.SkinKit.WhenLoaded("Blizzard_Professions", HookGameWindow)
end)


--[[ The command ]]--

-- (ns:Open, ns:Close, ns:Toggle and ns.IsShown are the window's: Window.lua)

ns:RegisterCommand("craft", function(rest)
	rest = (rest or ""):lower():match("^%s*(.-)%s*$")
	if rest == "game" or rest == "jogo" then
		ns.OpenGameWindow()
	elseif ns.IsShown and ns.IsShown() then
		ns:Close()
	elseif not TakeBack() then
		if Shown(game) then
			F:Print(L.CRF_NO_PROFESSION)
		else
			ns:Open("overview") -- (our overview: a profession picked there opens in ours)
		end
	end
end, function() return L.CRF_CMD end)
