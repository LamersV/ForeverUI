--[[
	ForeverUI - Bestiary: the fixed rules (data written by hand, from the classic spells)

	  * Rules.typed       per class, the spells that only work on some creature types
	                      (Exorcism: undead and demons; Polymorph: humanoids, beasts, critters)
	  * Rules.control     the control spells and their effects by category (stun, fear...), for
	                      the combat log: "pure" ones (the spell is only the control) count an
	                      immunity when it misses as IMMUNE; the others (Frostbolt's slow) only
	                      count when the effect lands
	  * Rules.dispelMagic the classes that remove a Magic buff from an enemy

	Spell ids are rank 1's (a higher rank keeps the lower ones in the spellbook); names come from
	the game (C_Spell.GetSpellName), so the combat log, which gives the name of any rank, matches.
--]]

local _, F = ...
local ns = F.Bestiary
local L = ns.L

local Rules = {}
ns.Rules = Rules

local type, ipairs = type, ipairs

-- {spell id, the creature types it works on}
Rules.typed = {
	PALADIN = {
		{879, {"undead", "demon"}}, -- Exorcism
		{2812, {"undead", "demon"}}, -- Holy Wrath
		{2878, {"undead"}}, -- Turn Undead
	},
	PRIEST = {
		{9484, {"undead"}}, -- Shackle Undead
		{605, {"humanoid"}}, -- Mind Control
		{453, {"humanoid"}}, -- Mind Soothe
	},
	MAGE = {
		{118, {"humanoid", "beast", "critter"}}, -- Polymorph
	},
	WARLOCK = {
		{710, {"demon", "elemental"}}, -- Banish
		{1098, {"demon"}}, -- Enslave Demon
	},
	HUNTER = {
		{1513, {"beast"}}, -- Scare Beast
		{1462, {"beast"}}, -- Beast Lore
		{1515, {"beast"}}, -- Tame Beast
	},
	DRUID = {
		{2637, {"beast", "dragonkin"}}, -- Hibernate
		{2908, {"beast"}}, -- Soothe Animal
	},
	ROGUE = {
		{6770, {"humanoid"}}, -- Sap
		{921, {"humanoid"}}, -- Pick Pocket
	},
}

-- category -> {spell id, pure}: the spells and the effects they leave (auras with names of their own)
Rules.control = {
	stun = {
		{853, true}, -- Hammer of Justice
		{408, true}, -- Kidney Shot
		{1833, true}, -- Cheap Shot
		{5211, true}, -- Bash
		{7922, true}, -- Charge Stun
		{20253, true}, -- Intercept Stun
		{12809, true}, -- Concussion Blow
		{9005, false}, -- Pounce
		{20549, true}, -- War Stomp
	},
	fear = {
		{5782, true}, -- Fear
		{8122, true}, -- Psychic Scream
		{5246, true}, -- Intimidating Shout
		{5484, true}, -- Howl of Terror
		{2878, true}, -- Turn Undead
		{1513, true}, -- Scare Beast
		{6789, false}, -- Death Coil
	},
	root = {
		{339, true}, -- Entangling Roots
		{122, false}, -- Frost Nova
	},
	slow = {
		{2974, false}, -- Wing Clip
		{1715, false}, -- Hamstring
		{116, false}, -- Frostbolt
		{5116, false}, -- Concussive Shot
		{8056, false}, -- Frost Shock
		{18223, true}, -- Curse of Exhaustion
		{3409, true}, -- Crippling Poison
	},
	silence = {
		{15487, true}, -- Silence
		{18469, true}, -- Counterspell - Silenced
	},
	incapacitate = {
		{118, true}, -- Polymorph
		{6770, true}, -- Sap
		{1776, false}, -- Gouge
		{2637, true}, -- Hibernate
		{9484, true}, -- Shackle Undead
		{3355, true}, -- Freezing Trap Effect
		{2094, true}, -- Blind
		{710, true}, -- Banish
	},
	disarm = {
		{676, true}, -- Disarm
	},
}

-- the order the categories show in
Rules.controlOrder = {"stun", "fear", "root", "slow", "silence", "incapacitate", "disarm"}

-- the classes that remove a Magic buff from an enemy (WARLOCK: through the felhunter)
Rules.dispelMagic = {"PRIEST", "SHAMAN", "WARLOCK"}

-- the magic schools, by bit, in the order they show
Rules.schools = {1, 2, 4, 8, 16, 32, 64}


--[[ Lookups ]]--

local controlByName -- spell name -> {category, pure}; built when first needed (names load late)
local buildTries = 0

local function SpellName(id)
	local name = C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(id)
	if name == nil and GetSpellInfo then name = GetSpellInfo(id) end
	return F.ReadableText(name)
end

local function BuildControl()
	local built, missing = {}, false
	for category, list in pairs(Rules.control) do
		for _, spell in ipairs(list) do
			local spellName = SpellName(spell[1])
			if spellName then
				local known = built[spellName]
				-- (a pure use wins: Polymorph is incapacitate, and only that)
				if not known or (spell[2] and not known[2]) then built[spellName] = {category, spell[2]} end
			else
				missing = true
			end
		end
	end
	controlByName = built
	-- a name the client had not loaded yet: built again a while later (a few times at most: a
	-- spell this client does not have stays missing)
	if missing and buildTries < 3 then
		buildTries = buildTries + 1
		ns:Defer("controlNames", BuildControl, 30)
	end
end

-- The control category of a spell (or effect) name, and whether the spell is only that control.
function Rules.Control(name)
	if not controlByName then BuildControl() end
	local found = controlByName[name]
	if found then return found[1], found[2] end
end

-- A type key's name for a text ("Morto-vivo").
function Rules.TypeName(key)
	return L["BES_TYPE_" .. key] or key
end

-- A list of names joined ("Morto-vivo e Demônio", "Humanoide, Fera e Bicho").
function Rules.Join(names)
	if #names <= 1 then return names[1] or "" end
	return L.BES_AND:format(table.concat(names, ", ", 1, #names - 1), names[#names])
end

-- Whether the player knows a spell (rank 1's id, or any rank by name).
local function Knows(id)
	if IsPlayerSpell and IsPlayerSpell(id) then return true end
	if IsSpellKnown and IsSpellKnown(id) then return true end
	local name = SpellName(id)
	-- (a spell looked up by name answers only when it is in the player's spellbook)
	if name and C_Spell and C_Spell.GetSpellInfo then
		local ok, info = pcall(C_Spell.GetSpellInfo, name)
		return ok and type(info) == "table"
	end
	return false
end
Rules.Knows = Knows

-- The player's spells with a type rule, for a creature type key: {id, name, icon, works,
-- types (names, joined)}; works first. nil type: every rule shown as unknown.
function Rules.Typed(typeKey)
	local _, class = UnitClass("player")
	local list = {}
	for _, rule in ipairs(Rules.typed[class] or {}) do
		local id = rule[1]
		if Knows(id) then
			local works = false
			local names = {}
			for _, key in ipairs(rule[2]) do
				if key == typeKey then works = true end
				names[#names + 1] = Rules.TypeName(key)
			end
			list[#list + 1] = {
				id = id, name = SpellName(id) or ("#" .. id),
				icon = C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(id),
				works = works, types = Rules.Join(names),
			}
		end
	end
	table.sort(list, function(a, b)
		if a.works ~= b.works then return a.works end
		return a.name < b.name
	end)
	return list
end

-- The player's pure control spells of a category (for the weaknesses: "Hammer of Justice:
-- does not take"): {id, name, icon}.
function Rules.KnownControl(category)
	local list = {}
	for _, spell in ipairs(Rules.control[category] or {}) do
		if spell[2] and Knows(spell[1]) then
			list[#list + 1] = {id = spell[1], name = SpellName(spell[1]) or ("#" .. spell[1]),
				icon = C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(spell[1])}
		end
	end
	return list
end

-- The names of the classes that remove a Magic buff, and whether the player's is one of them.
function Rules.MagicRemovers()
	local _, mine = UnitClass("player")
	local names, yours = {}, false
	for _, class in ipairs(Rules.dispelMagic) do
		local name = LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[class] or class
		if class == "WARLOCK" then name = L.BES_DISPEL_FELHUNTER:format(name) end
		names[#names + 1] = name
		if class == mine then yours = true end
	end
	return Rules.Join(names), yours
end
