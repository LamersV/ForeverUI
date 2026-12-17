--[[
	ForeverUI - Trainer: our own trainer window, in place of the game's at a class or profession
	trainer (docs/PLANO-JANELAS.md 1, docs/interfaces/treinador.html).

	Files:
	  Core.lua      this one: the domain, its strings and saved data, the trainer's services read
	                into groups, learning one (a new profession asks first), Train all (shared with
	                the trainer skin: Blizzard/Training/Core.lua), standing in for the game's
	                window, the command
	  Window.lua    the window: search, the rank bar, the list in groups, Learn / Train all
	  Settings.lua  the options page (Game > Trainer)

	The groups, as the spellbook's "What to train" sorts a class's spells (Blizzard/Training/):
	  available  the trainer can teach it now (red price: not enough money)
	  missing    a requirement not met: a rank before it, a profession skill, a profession slot
	  next       for a level up to Training.NEXT_LEVELS above the player's
	  future     for a level further on
	  quest      a class trainer only: the class's spells a quest teaches (What's Training's data),
	             not known yet; this trainer does not teach them
	  known      learned (closed at first)
	The trainer's own list is the source (GetTrainerServiceInfo): it works for every trainer, a
	profession's too. The game filters that list (available / unavailable / used, its filter
	menu); while ours shows, every filter is on, and the player's choice comes back after.

	Standing in for the game's window. ClassTrainerFrame's OnHide calls CloseTrainer: it stays
	shown, invisible and deaf (Kit.Conceal), while ours is open.
	  * ClassTrainerFrame shows and the option is on: concealed at once, ours opens the next frame.
	    The pet trainer (training points) stays the game's.
	  * Escape, walking away, TRAINER_CLOSED: the game's window hides and ours closes.
	  * Ours closed (its X, Escape): the game's window is hidden (HideUIPanel): the session ends.
	  * "Game window" (title bar, /foui trainer game): ours closes without ending the session, the
	    game's comes back (dressed by Blizzard/Trainer.lua) until it closes; /foui trainer brings
	    ours back.

	Performance: closed, nothing runs but two hooks on ClassTrainerFrame and TRAINER_CLOSED. Open,
	the services are read once per burst of TRAINER_UPDATE (READ_DELAY later), the class's plan
	(Training.Build) not at a profession's trainer; the foot's Train all total comes from that
	reading. Values from the game pass F.Readable* first.
--]]

local _, F = ...
local ns = F:NewDomain("Trainer", {defer = "timer"})
ns.L = F.L
local L = ns.L
local Kit = F.SkinKit
local Training = F.Training

local type, ipairs, pairs, pcall = type, ipairs, pairs, pcall
local ReadableText, ReadableNumber, Readable = F.ReadableText, F.ReadableNumber, F.Readable

F.AddStrings({
	TRN_CMD = "your trainer window (at a trainer): what to learn now, next and later, Train all; /foui trainer game opens the game's",
	TRN_TITLE = "Trainer",
	TRN_GAME_WINDOW = "Game window",
	TRN_GAME_WINDOW_TIP = "The game's trainer window as it is (dressed by the skin, if on). /foui trainer brings this one back.",
	TRN_NOT_AT_TRAINER = "Talk to a trainer first.",
	TRN_FAILED = "The game did not allow it now.",
	TRN_SEARCH = "Skill or rank",
	TRN_G_AVAILABLE = "Available now",
	TRN_G_MISSING = "A requirement missing",
	TRN_G_NEXT = "Next levels",
	TRN_G_FUTURE = "Later levels",
	TRN_G_QUEST = "Taught by a quest",
	TRN_G_QUEST_TIP = "Your class's spells a quest teaches, not this trainer (What's Training's data).",
	TRN_G_KNOWN = "Known",
	TRN_LEVEL = "Level %d",
	TRN_NEEDS = "Needs %s",
	TRN_QUEST = "Quest",
	TRN_QUEST_TIP = "Taught by a quest, not by the trainer.",
	TRN_TO_LEARN = "%d to learn",
	TRN_NOW = "Now: %s",
	TRN_SOON = "Next %d levels: %s",
	TRN_LEARN = "Learn",
	TRN_LEARN_TIP = "Learn the selected skill.",
	TRN_PICK = "Select a skill the trainer can teach now.",
	TRN_POOR = "Not enough money.",
	TRN_LEARN_Q = "Learn %s?",
	TRN_MONEY = "You have %s",
	TRN_POINTS = "Skill: %d / %d",
	TRN_EMPTY = "This trainer has nothing to teach.",
	TRN_NO_MATCH = "Nothing matches the search.",
	TRN_LINK = "Shift-click: link in the chat.",
	TRN_PAGE = "Trainer",
	TRN_SET_DESC = "ForeverUI's own trainer window, in place of the game's at a class or profession trainer: what to learn now, what misses a requirement, the next levels and later, the spells a quest teaches, Train all with the total.",
	TRN_SET_ENABLED = "Our trainer window",
	TRN_SET_ENABLED_TIP = "A trainer opens ForeverUI's window. Off: the game's window (dressed by the skin, if on). The pet trainer always opens the game's.",
	TRN_SET_SCALE = "Window size",
	TRN_SET_SCALE_TIP = "The whole window, texts and rows included, larger or smaller.",
	TRN_SET_RESET = "Reset the window's place and size",
}, {
	TRN_CMD = "a sua janela de treinador (no treinador): o que aprender agora, a seguir e depois, Treinar tudo; /foui trainer game abre a do jogo",
	TRN_TITLE = "Treinador",
	TRN_GAME_WINDOW = "Janela do jogo",
	TRN_GAME_WINDOW_TIP = "A janela de treinador do jogo como ela é (com a skin, se ligada). /foui trainer volta para esta.",
	TRN_NOT_AT_TRAINER = "Fale com um treinador primeiro.",
	TRN_FAILED = "O jogo não deixou agora.",
	TRN_SEARCH = "Habilidade ou grau",
	TRN_G_AVAILABLE = "Disponível agora",
	TRN_G_MISSING = "Falta um requisito",
	TRN_G_NEXT = "Próximos níveis",
	TRN_G_FUTURE = "Mais adiante",
	TRN_G_QUEST = "Ensinadas por missão",
	TRN_G_QUEST_TIP = "Magias da sua classe que uma missão ensina, não este treinador (dados do What's Training).",
	TRN_G_KNOWN = "Já aprendidas",
	TRN_LEVEL = "Nível %d",
	TRN_NEEDS = "Requer %s",
	TRN_QUEST = "Missão",
	TRN_QUEST_TIP = "Ensinada por uma missão, não pelo treinador.",
	TRN_TO_LEARN = "%d para aprender",
	TRN_NOW = "Agora: %s",
	TRN_SOON = "Próximos %d níveis: %s",
	TRN_LEARN = "Aprender",
	TRN_LEARN_TIP = "Aprende a habilidade selecionada.",
	TRN_PICK = "Selecione uma habilidade que o treinador possa ensinar agora.",
	TRN_POOR = "Dinheiro insuficiente.",
	TRN_LEARN_Q = "Aprender %s?",
	TRN_MONEY = "Você tem %s",
	TRN_POINTS = "Perícia: %d / %d",
	TRN_EMPTY = "Este treinador não tem nada para ensinar.",
	TRN_NO_MATCH = "Nada com essa busca.",
	TRN_LINK = "Shift+clique: link no chat.",
	TRN_PAGE = "Treinador",
	TRN_SET_DESC = "A janela de treinador própria do ForeverUI, no lugar da do jogo no treinador de classe ou de profissão: o que aprender agora, o que falta um requisito, os próximos níveis e mais adiante, as magias ensinadas por missão, Treinar tudo com o total.",
	TRN_SET_ENABLED = "Nossa janela de treinador",
	TRN_SET_ENABLED_TIP = "O treinador abre a janela do ForeverUI. Desligado: a janela do jogo (com a skin, se ligada). O treinador de ajudante sempre abre a do jogo.",
	TRN_SET_SCALE = "Tamanho da janela",
	TRN_SET_SCALE_TIP = "A janela inteira, com textos e linhas, maior ou menor.",
	TRN_SET_RESET = "Voltar a janela ao lugar e tamanho iniciais",
})

-- our painted icon (the window's medallion, the options page): the spellbook's "What to train"
ns.icon = "Media/Tabs/spell_training"

ns.GROUPS = {"available", "missing", "next", "future", "quest", "known"}
ns.LABELS = {
	available = "TRN_G_AVAILABLE", missing = "TRN_G_MISSING", next = "TRN_G_NEXT",
	future = "TRN_G_FUTURE", quest = "TRN_G_QUEST", known = "TRN_G_KNOWN",
}

local READ_DELAY = 0.1 -- a burst of trainer events read once, this long after the last
local FILTERS = {"available", "unavailable", "used"} -- the game's filters of the list


--[[ Saved data ]]--

ns.defaults = {
	enabled = true, -- our window in place of the game's at a trainer
	scale = 1,
	positions = {},
	collapsed = {known = true}, -- a group closed by the player
}

ns:OnLoad(function()
	local saved = F.saved
	saved.trainer = F.MergeDefaults(type(saved.trainer) == "table" and saved.trainer or {}, ns.defaults)
	ns.db = saved.trainer
	ns:Fire("Loaded")
end)

F.Settings:On("Reset", function()
	if ns.db then F.MergeDefaults(ns.db, ns.defaults) end
end)


--[[ Small helpers ]]--

function ns.Coins(amount)
	return Kit.Coins(amount)
end

-- a call of the game's that may be refused: false and a line in the chat when it was
local function Try(func, ...)
	if type(func) ~= "function" then return false end
	local ok = pcall(func, ...)
	if not ok then F:Print(L.TRN_FAILED) end
	return ok
end

local function TrainerType()
	local trainer = C_Trainer
	return trainer and trainer.GetTrainerType and ReadableNumber(trainer.GetTrainerType())
end

local function IsPetTrainer()
	return Enum.TrainerType ~= nil and TrainerType() == Enum.TrainerType.Pet
end

-- a profession's trainer (no class spell to look up)
local function IsTradeskillTrainer()
	return Enum.TrainerType ~= nil and TrainerType() == Enum.TrainerType.Tradeskills
end

local function Money()
	return ReadableNumber(GetMoney()) or 0
end
ns.Money = Money


--[[ The services ]]--

-- Book.list: every service (tables made again on each read), in the game's order:
--   index, key (name and rank: finds it again after a read), name, rank, icon, kind (the game's
--   "available" / "unavailable" / "used"), level, cost, isProfession, needs (texts of what is
--   missing), group, spellID (a class spell What's Training knows: links), fold (the search)
-- Book.quest: the class's spells a quest teaches, not known (a class trainer only): {id, level,
--   name, rank, icon, group = "quest", quest = true}
-- Book.name: the trainer's name; Book.rank, Book.maxRank: a profession trainer's skill.
local Book = {list = {}, quest = {}, version = 0}
ns.Book = Book

-- a service's requirements not met, as texts (the game's own requirement names)
local function Needs(index, kind)
	local needs = {}
	if kind == "used" then return needs end
	if GetTrainerServiceSkillReq then
		local skill, rank, has = GetTrainerServiceSkillReq(index)
		skill, rank = ReadableText(skill), ReadableNumber(rank)
		if skill and not Readable(has) then needs[#needs + 1] = rank and (skill .. " " .. rank) or skill end
	end
	if GetTrainerServiceNumAbilityReq and GetTrainerServiceAbilityReq then
		for i = 1, ReadableNumber(GetTrainerServiceNumAbilityReq(index)) or 0 do
			local ability, has = GetTrainerServiceAbilityReq(index, i)
			ability = ReadableText(ability)
			if ability and not Readable(has) then needs[#needs + 1] = ability end
		end
	end
	return needs
end

-- What's Training's spells of the player's class, by name and rank ("name\001rank"), and the
-- quest ones not known yet (a class trainer only: none of its services named as one of them,
-- none listed)
local function ClassSpells()
	local byKey, quest = {}, {}
	if not (Training and Training.Build) then return byKey, quest end
	local groups = Training.Build()
	for status, list in pairs(groups) do
		for _, entry in ipairs(list) do
			byKey[entry.name .. "\001" .. (entry.rank or "")] = entry.id
			byKey[entry.name .. "\001"] = byKey[entry.name .. "\001"] or entry.id
			if entry.quest and status ~= "known" then
				quest[#quest + 1] = {id = entry.id, level = entry.level, name = entry.name, rank = entry.rank,
					icon = entry.icon, group = "quest", quest = true, key = "quest\001" .. entry.id}
			end
		end
	end
	return byKey, quest
end

local function GroupOf(kind, level, needs, playerLevel)
	if kind == "used" then return "known" end
	if kind == "available" and #needs == 0 then return "available" end
	if level and level > playerLevel then
		return level <= playerLevel + (Training and Training.NEXT_LEVELS or 2) and "next" or "future"
	end
	return "missing"
end

function Book:Read()
	local list = {}
	local playerLevel = UnitLevel("player") or 1
	-- (What's Training's plan of the class: not at a profession's trainer)
	local byKey, quest = {}, {}
	if not IsTradeskillTrainer() then byKey, quest = ClassSpells() end
	local matched = false
	-- a new profession with both slots taken: the game refuses it (TRAINER_CANNOT_EXCEED_MAX_PROFESSIONS)
	local noSlot = select(2, GetProfessions()) ~= nil
	for index = 1, ReadableNumber(GetNumTrainerServices()) or 0 do
		local name, kind, icon, level, rank = GetTrainerServiceInfo(index)
		name, kind, rank = ReadableText(name) or UNKNOWN, ReadableText(kind) or "unavailable", ReadableText(rank)
		level = ReadableNumber(level)
		local cost, isProfession = GetTrainerServiceCost(index)
		local needs = Needs(index, kind)
		isProfession = Readable(isProfession) and true or false
		if isProfession and kind == "available" and noSlot then
			needs[#needs + 1] = TRAINER_CANNOT_EXCEED_MAX_PROFESSIONS or "2"
		end
		local spellID = byKey[name .. "\001" .. (rank or "")] or byKey[name .. "\001"]
		if spellID then matched = true end
		list[#list + 1] = {
			index = index, key = name .. "\001" .. (rank or ""), name = name, rank = rank,
			icon = Readable(icon), kind = kind, level = level, cost = ReadableNumber(cost) or 0,
			isProfession = isProfession, needs = needs, spellID = spellID,
			group = GroupOf(kind, level, needs, playerLevel),
		}
	end
	self.list = list
	self.quest = matched and quest or {}
	self.name = ReadableText(UnitName("npc")) or L.TRN_TITLE
	local rank, maxRank = nil, nil
	if GetTrainerTradeskillRankValues then
		rank, maxRank = GetTrainerTradeskillRankValues()
		rank, maxRank = ReadableNumber(rank), ReadableNumber(maxRank)
	end
	self.rank = rank and rank > 0 and rank or nil
	self.maxRank = self.rank and maxRank or nil
	self.version = self.version + 1
	ns:Fire("Services")
end

function ns.ReadSoon()
	ns:Defer("read", function() F.Call(Book.Read, Book) end, READ_DELAY)
end

-- the folded text a search looks in
function ns.SearchText(entry)
	if not entry.fold then entry.fold = F.Fold(entry.name .. " " .. (entry.rank or "")) end
	return entry.fold
end

-- the service's index now (the same name and rank: at its old index, else the first such), or nil
local function Locate(entry)
	if not (entry and entry.index) then return nil end
	local function Same(i)
		local name, _, _, _, rank = GetTrainerServiceInfo(i)
		return (ReadableText(name) or UNKNOWN) .. "\001" .. (ReadableText(rank) or "") == entry.key
	end
	local count = ReadableNumber(GetNumTrainerServices()) or 0
	if entry.index <= count and Same(entry.index) then return entry.index end
	for i = 1, count do
		if Same(i) then return i end
	end
end
ns.Locate = Locate

-- can it be learned now: true, or false and why (a text)
function ns.CanLearn(entry)
	if not (entry and entry.index) then return false, L.TRN_PICK end
	if entry.group ~= "available" then return false, L.TRN_PICK end
	if entry.cost > Money() then return false, L.TRN_POOR end
	return true
end

-- One service, from a click: a new profession asks first (the game's own question, as its
-- CONFIRM_PROFESSION), the rest is learned at once.
function ns.Learn(entry)
	if not ns.CanLearn(entry) then return end
	local function Buy()
		local index = Locate(entry)
		if index then Try(BuyTrainerService, index) end
	end
	if not entry.isProfession then
		Buy()
		return
	end
	local skillLine = GetTrainerServiceSkillLine and ReadableText(GetTrainerServiceSkillLine(entry.index)) or entry.name
	local prof1, prof2 = GetProfessions()
	local text
	if prof1 and not prof2 and PROFESSION_CONFIRMATION2 then
		text = PROFESSION_CONFIRMATION2:format(skillLine)
	elseif not prof1 and PROFESSION_CONFIRMATION1 then
		text = PROFESSION_CONFIRMATION1:format(skillLine)
	else
		text = L.TRN_LEARN_Q:format(entry.name)
	end
	F.UI.Confirm({text = text, accept = L.TRN_LEARN, onAccept = Buy})
end

-- Train all (Blizzard/Training/Core.lua: the skin's button does the same)
function ns.TrainAll()
	if Training and Training.TrainAll then Training.TrainAll() end
end

-- What Train all would buy, from the services already read (as Training.Learnable reads the
-- game's list: available, a new profession left out, the game asks about it first): the
-- entries, their total cost, and whether a new profession was left out.
function ns.Learnable()
	local list, total, skipped = {}, 0, false
	for _, entry in ipairs(Book.list) do
		if entry.kind == "available" then
			if entry.isProfession then
				skipped = true
			else
				list[#list + 1] = entry
				total = total + entry.cost
			end
		end
	end
	return list, total, skipped
end


--[[ The game's filters: all on while ours shows, the player's choice back after ]]--

local savedFilters -- filter -> was it on, while ours changed them

local function ShowEveryService()
	if savedFilters or not (GetTrainerServiceTypeFilter and SetTrainerServiceTypeFilter) then return end
	savedFilters = {}
	for _, filter in ipairs(FILTERS) do
		local on = Readable(GetTrainerServiceTypeFilter(filter)) and true or false
		savedFilters[filter] = on
		if not on then pcall(SetTrainerServiceTypeFilter, filter, true) end
	end
end

local function RestoreFilters()
	if not savedFilters then return end
	for filter, on in pairs(savedFilters) do
		if not on then pcall(SetTrainerServiceTypeFilter, filter, false) end
	end
	savedFilters = nil
end


--[[ Standing in for the game's window ]]--

local passthrough = false -- the game's window was asked for (Game window): left alone until it closes
local switching = false -- ours closes for the game's: the session goes on

local function GameFrame()
	local frame = _G.ClassTrainerFrame
	return F.IsFrame(frame) and frame or nil
end

-- at a trainer now (the game's window up, visible or not)
function ns.AtTrainer()
	local frame = GameFrame()
	return frame ~= nil and frame:IsShown()
end

-- the game's window out of sight again (after an update made rows of its list: those are deafened too)
function ns.KeepConcealed()
	local frame = GameFrame()
	if frame and Kit.IsConcealed(frame) then Kit.Conceal(frame) end
end

local function Take(frame)
	if passthrough or not (ns.db and ns.db.enabled) or IsPetTrainer() then return end
	Kit.Conceal(frame)
	ShowEveryService()
	-- (the next frame: the game's OnShow goes on with its first update and selection)
	C_Timer.After(0, function()
		if passthrough or not frame:IsShown() then return end
		Kit.Conceal(frame)
		ns:Open()
	end)
end

local function Hook()
	local frame = GameFrame()
	if not frame then return end
	frame:HookScript("OnShow", function(self) F.Call(Take, self) end)
	frame:HookScript("OnHide", function(self)
		passthrough = false
		Kit.Reveal(self)
		RestoreFilters()
		if ns.IsShown and ns.IsShown() then ns:Close() end
	end)
end

-- Ours closed (Window.lua's onClose): the session ends with it, unless the game's window takes over.
function ns.Closed()
	if switching then return end
	local frame = GameFrame()
	if frame and frame:IsShown() and HideUIPanel then
		pcall(HideUIPanel, frame)
	elseif CloseTrainer then
		pcall(CloseTrainer)
	end
end

-- The game's window as it is, until it closes (ours closes, the session goes on).
function ns.OpenGameWindow()
	local frame = GameFrame()
	if not (frame and frame:IsShown()) then
		F:Print(L.TRN_NOT_AT_TRAINER)
		return
	end
	passthrough = true
	switching = true
	ns:Close()
	switching = false
	RestoreFilters()
	Kit.Reveal(frame)
end

-- Ours again, over the game's window (/foui trainer while the game's shows, or the option was off).
function ns.TakeBack()
	local frame = GameFrame()
	if not (frame and frame:IsShown()) then
		F:Print(L.TRN_NOT_AT_TRAINER)
		return
	end
	if IsPetTrainer() then return end
	passthrough = false
	Kit.Conceal(frame)
	ShowEveryService()
	ns:Open()
end

ns:RegisterEvent("TRAINER_CLOSED", function()
	if ns.IsShown and ns.IsShown() then ns:Close() end
end)

ns:On("Loaded", function()
	Kit.WhenLoaded("Blizzard_TrainerUI", Hook)
end)


--[[ The command ]]--

-- (ns:Open, ns:Close, ns.IsShown are the window's: Window.lua)

ns:RegisterCommand("trainer", function(rest)
	rest = (rest or ""):lower():match("^%s*(.-)%s*$")
	if rest == "game" or rest == "jogo" then
		ns.OpenGameWindow()
	elseif not ns.AtTrainer() then
		F:Print(L.TRN_NOT_AT_TRAINER)
	elseif ns.IsShown() then
		ns:Close()
	else
		ns.TakeBack()
	end
end, function() return L.TRN_CMD end)
