--[[
	ForeverUI - Training: what the player's class trainer teaches, level by level (the model of the
	spellbook's training tab, Blizzard/Training/Tab.lua)

	The data (Blizzard/Training/Data/, copied from What's Training? by tools/convert_whatstraining.py):
	per class, spellsByLevel[level] = {{id, cost, requiredIds, requiredTalentId, faction, race,
	races}...} and overriddenGroups (ranks that replace the one before in the spellbook: warrior,
	rogue, druid, paladin); QuestSpells[class][id] = {{races, level, area(s), quests}...} (spells a
	quest teaches, by race); Factions (the reputations whose trainers give a discount, by class and
	side). Only the player's class is built: ForClass gives the other classes' files nil and they
	stop at once; SetQuestSpells keeps only the player's class.

	Each spell's status, as What's Training sorts them:
	  known      in the spellbook (or a later rank of an overridden group is)
	  talent     needs a talent the player has not learned
	  next       for a level up to 2 above the player's
	  future     for a level further on
	  available  for the player's level or below, the ranks it needs known
	  missing    for the player's level or below, a rank it needs not known yet
	The price: the cost less the best reputation discount among the class's trainer factions on
	the player's side (10% from Honored, Forever 1.60), rounded as the game does.

	Names, ranks and icons come from the game (C_Spell): a spell not cached yet is asked for and
	Training.OnChange's listeners hear when it arrives. Nothing here touches a game frame.
--]]

local _, F = ...

local Training = {}
F.Training = Training

local classes = {} -- class token -> its data table (only the player's is kept)
local playerClass = select(2, UnitClass("player"))

-- The data file's table for token: the player's class only (nil for the others).
function Training.ForClass(token)
	if token ~= playerClass then return nil end
	classes[token] = classes[token] or {}
	return classes[token]
end

-- Data/QuestSpells.lua: keeps the player's class (the others' tables go with the garbage).
function Training.SetQuestSpells(all)
	Training.QuestSpells = {[playerClass] = type(all) == "table" and all[playerClass] or nil}
end

Training.STATUS = {"available", "missing", "next", "talent", "future", "known"}
local DISCOUNT_STANDING, DISCOUNT_PCT = 6, 10 -- Honored and up: 10% (Forever 1.60)
local NEXT_LEVELS = 2
Training.NEXT_LEVELS = NEXT_LEVELS -- (the page's totals say it)

local listeners = {}
function Training.OnChange(fn) listeners[#listeners + 1] = fn end
local function Changed()
	for _, fn in ipairs(listeners) do F.Call(fn) end
end


--[[ The game's spell data ]]--

local BANK = Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player

-- in the spellbook (any rank the game shows), or known
local function InBook(id)
	local book = C_SpellBook
	if book and BANK then
		if book.IsSpellInSpellBook and book.IsSpellInSpellBook(id, BANK, false) then return true end
		if book.IsSpellKnown and book.IsSpellKnown(id, BANK) then return true end
		return false
	end
	return (IsSpellKnown and IsSpellKnown(id)) or (IsPlayerSpell and IsPlayerSpell(id)) or false
end

local overridden = {} -- spell id -> its group (ranks in order), for the player's class

local function Known(id)
	if InBook(id) then return true end
	local group = overridden[id]
	if not group then return false end
	-- a later rank of the group in the book: this one was learned before it
	local mine, best = 0, 0
	for index, other in ipairs(group) do
		if other == id then mine = index end
		if InBook(other) then best = index end
	end
	return mine > 0 and mine <= best
end

local ROMAN = {I = 1, V = 5, X = 10}
local function RomanValue(numeral)
	local total, previous = 0, 0
	for i = #numeral, 1, -1 do
		local value = ROMAN[numeral:sub(i, i)]
		total = value < previous and total - value or total + value
		previous = value
	end
	return total
end

-- "Veneno Instantâneo II" with "Grau 2": the numeral goes (What's Training's stripRankNumeral)
local function StripNumeral(name, rank)
	local base, numeral = name:match("^(.-)%s+([IVX]+)$")
	local number = rank and rank:match("%d+")
	if base and number and RomanValue(numeral) == tonumber(number) then return base end
	return name
end

local info = {} -- spell id -> {name, rank, icon}, once the game has it
local asked = {}

local function SpellInfo(id)
	local cached = info[id]
	if cached then return cached end
	local spell = C_Spell
	local name = spell and spell.GetSpellName and spell.GetSpellName(id)
	if not name and GetSpellInfo then name = GetSpellInfo(id) end
	if not name then
		if not asked[id] and spell and spell.RequestLoadSpellData then
			asked[id] = true
			spell.RequestLoadSpellData(id)
		end
		return nil
	end
	local rank = spell and spell.GetSpellSubtext and spell.GetSpellSubtext(id)
	if rank == "" then rank = nil end
	if not rank and not asked[id] and spell and spell.RequestLoadSpellData then
		asked[id] = true
		spell.RequestLoadSpellData(id)
	end
	local icon = spell and spell.GetSpellTexture and spell.GetSpellTexture(id)
	cached = {name = StripNumeral(name, rank), rank = rank, icon = icon}
	-- (the rank comes a little after the name: kept only once it is there, or the spell is
	-- named without one, as a first rank may be)
	if rank or asked[id] == "done" then info[id] = cached end
	return cached
end

-- Changed() once per burst (a moment after the first of a run of events: a level of spells
-- learned, a loot's money): each listener builds its whole list again
local pending = false
local function ChangedSoon()
	if pending then return end
	pending = true
	C_Timer.After(0.2, function()
		pending = false
		Changed()
	end)
end

-- the game answered for a spell we asked about: the lists are built again (once per moment)
local function OnSpellData(_, id)
	if asked[id] == nil then return end
	asked[id] = "done"
	ChangedSoon()
end


--[[ Prices ]]--

local function Discount()
	local data = Training.Factions
	local side = UnitFactionGroup("player")
	local role = data and data.roles and data.roles[playerClass]
	local keys = role and side and role[side]
	if not keys then return 0 end
	local best, where = 0, nil
	local reputation = C_Reputation
	for _, key in ipairs(keys) do
		local faction = reputation and reputation.GetFactionDataByID and reputation.GetFactionDataByID(key)
		local standing = faction and faction.reaction
		if type(standing) == "number" and standing >= DISCOUNT_STANDING and DISCOUNT_PCT > best then
			best, where = DISCOUNT_PCT, faction.name
		end
	end
	return best, where
end

local function Price(cost, pct)
	if pct <= 0 then return cost end
	return math.floor((cost * (100 - pct) + 50) / 100)
end


--[[ The list ]]--

local function ForPlayer(spell, side, race)
	if spell.faction and spell.faction ~= side then return false end
	if spell.races then return spell.races[1] == race or spell.races[2] == race end
	if spell.race then return spell.race == race end
	return true
end

-- the quest spells for the player's race: {id, level, cost 0, quest = true}
local function QuestEntries(race)
	local out = {}
	local all = Training.QuestSpells
	local mine = all and all[playerClass]
	if type(mine) ~= "table" then return out end
	for id, entries in pairs(mine) do
		for _, entry in ipairs(entries) do
			local found = false
			for _, r in ipairs(entry.races or {}) do
				if r == race then found = true end
			end
			if found then
				out[#out + 1] = {id = id, level = entry.level, cost = 0, quest = true}
				break
			end
		end
	end
	return out
end

local function StatusOf(spell, level, playerLevel)
	if Known(spell.id) then return "known" end
	if spell.requiredTalentId and not Known(spell.requiredTalentId) then return "talent" end
	if level > playerLevel then return level <= playerLevel + NEXT_LEVELS and "next" or "future" end
	for _, required in ipairs(spell.requiredIds or {}) do
		if not Known(required) then return "missing" end
	end
	return "available"
end

-- The player's class spells by status: {status = {entries sorted by level then name}}, each entry
-- {id, level, cost (base), price (discounted), name, rank, icon, quest, requiredIds,
-- requiredTalentId}; also the discount (pct, the faction giving it) and whether any name is
-- still missing (asked for: OnChange tells when it comes).
function Training.Build()
	local class = classes[playerClass]
	local groups = {}
	for _, status in ipairs(Training.STATUS) do groups[status] = {} end
	if not class then return groups, 0 end
	overridden = {}
	for _, group in ipairs(class.overriddenGroups or {}) do
		for _, id in ipairs(group) do overridden[id] = group end
	end
	local side = UnitFactionGroup("player")
	local race = select(3, UnitRace("player"))
	local playerLevel = UnitLevel("player") or 1
	local pct, where = Discount()
	local waiting = false
	local function Add(spell, level)
		local data = SpellInfo(spell.id)
		if not data then
			waiting = true
			return
		end
		local status = StatusOf(spell, level, playerLevel)
		local cost = spell.cost or 0
		local list = groups[status]
		list[#list + 1] = {
			id = spell.id, level = level, cost = cost, price = Price(cost, pct), quest = spell.quest,
			name = data.name, rank = data.rank, icon = data.icon,
			requiredIds = spell.requiredIds, requiredTalentId = spell.requiredTalentId,
		}
	end
	for level, spells in pairs(class.spellsByLevel or {}) do
		for _, spell in ipairs(spells) do
			if ForPlayer(spell, side, race) then Add(spell, level) end
		end
	end
	for _, entry in ipairs(QuestEntries(race)) do Add(entry, entry.level) end
	for _, list in pairs(groups) do
		table.sort(list, function(a, b)
			if a.level ~= b.level then return a.level < b.level end
			if a.name ~= b.name then return a.name < b.name end
			return a.id < b.id
		end)
	end
	return groups, pct, where, waiting
end

-- a spell's name with its rank, for the tooltip's requirement lines
function Training.NameOf(id)
	local data = SpellInfo(id)
	if not data then return "#" .. id end
	return data.rank and (data.name .. " (" .. data.rank .. ")") or data.name
end

function Training.IsKnown(id) return Known(id) end


--[[ The open trainer: Train all (the trainer skin's button and Trainer/, our trainer window) ]]--

-- The services the open trainer can teach now (the list as the game filters it) and their total
-- cost: {{index, cost}...}, total, skipped. Those the game confirms first (a new profession:
-- GetTrainerServiceCost's second value) are left out (skipped true), as is the pet trainer (its
-- costs are training points).
function Training.Learnable()
	local list, total, skipped = {}, 0, false
	if not (GetNumTrainerServices and GetTrainerServiceInfo and GetTrainerServiceCost) then return list, total, skipped end
	local trainer = C_Trainer
	if trainer and trainer.GetTrainerType and Enum.TrainerType and trainer.GetTrainerType() == Enum.TrainerType.Pet then
		return list, total, skipped
	end
	for index = 1, GetNumTrainerServices() or 0 do
		local _, kind = GetTrainerServiceInfo(index)
		if kind == "available" then
			local cost, isProfession = GetTrainerServiceCost(index)
			if isProfession then
				skipped = true
			elseif type(cost) == "number" then
				list[#list + 1] = {index = index, cost = cost}
				total = total + cost
			end
		end
	end
	return list, total, skipped
end

-- Every service at once, the cheapest first while the money lasts; bought from the last index
-- down, so a service learned (and dropped from a filtered list) moves none of those still to buy.
-- Returns how many were asked for. (BuyTrainerService is not protected; a skill that opens only
-- after the one before needs a second click.)
function Training.TrainAll()
	local list = Training.Learnable()
	if #list == 0 then return 0 end
	local money = GetMoney() or 0
	table.sort(list, function(a, b) return a.cost < b.cost end)
	local buy = {}
	for _, service in ipairs(list) do
		if service.cost <= money then
			money = money - service.cost
			buy[#buy + 1] = service.index
		end
	end
	table.sort(buy, function(a, b) return a > b end)
	for _, index in ipairs(buy) do BuyTrainerService(index) end
	return #buy
end


--[[ Events: what changes the list ]]--

local events = CreateFrame("Frame")
for _, event in ipairs({"SPELL_DATA_LOAD_RESULT", "SPELLS_CHANGED", "LEARNED_SPELL_IN_SKILL_LINE", "LEARNED_SPELL_IN_TAB", "PLAYER_LEVEL_UP",
	"UPDATE_FACTION", "PLAYER_MONEY"}) do
	pcall(events.RegisterEvent, events, event)
end
events:SetScript("OnEvent", function(_, event, ...)
	if event == "SPELL_DATA_LOAD_RESULT" then
		OnSpellData(event, ...)
	elseif event == "PLAYER_LEVEL_UP" then
		-- (UnitLevel answers the new level only a moment later)
		C_Timer.After(0.5, Changed)
	else
		ChangedSoon()
	end
end)
