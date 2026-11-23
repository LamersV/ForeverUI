--[[
	ForeverUI - Bestiary: inspect an NPC (its 3D model, what the game says about it, its
	weaknesses) and keep what was learned about every NPC seen, for the whole account.

	Files:
	  Core.lua      this one: the domain, its strings and saved data, reading a unit, the NPCs
	                seen (target, mouseover, nameplates), the command, the key and the menu entry
	  Rules.lua     fixed rules: the spells that only work on some creature types, the control
	                spells by category, who removes a Magic buff
	  Learn.lua     the combat log: schools resisted or immune, control that took, its spells
	  Window.lua    the window (Overview, Weaknesses, Bestiary)
	  Settings.lua  the options page

	Saved: ForeverUIDB.bestiary (settings, a page of the options) and ForeverUIDB.bestiaryNpcs
	(npcID -> what is known of it; a reset of the options never touches it). Every value read
	from the game passes F.Readable first: in dungeons many come back secret and are skipped.
--]]

local _, F = ...
local ns = F:NewDomain("Bestiary", {defer = "timer"})
ns.L = F.L
local L = ns.L

F.AddStrings({
	CMD_INSPECT = "Inspect an NPC: the target's sheet, or the bestiary; /foui inspect [search | forget]",
	BINDING_INSPECT = "Inspect the target (or the bestiary)",
	INSPECT = "Inspect",
	INSPECT_TITLE = "Inspect",
	BES_TAB_OVERVIEW = "Overview",
	BES_TAB_WEAKNESS = "Weaknesses",
	BES_TAB_BESTIARY = "Bestiary",
	BES_LIVE = "Live",
	BES_LIVE_TIP = "The NPC is in range: health, auras and casts update as they change.",
	BES_SAVED = "From the bestiary",
	BES_SAVED_TIP = "What was saved when it was seen: no health, auras or casts.",
	BES_FOLLOW = "Follow the target",
	BES_FOLLOW_TIP = "On: the window shows your new target when you change it. Off: it stays on this NPC.",
	BES_NO_NPC = "Target an NPC, or pick one in the bestiary.",
	BES_LOADING = "loading the model...",
	BES_WHERE = "%s · ID %s",
	BES_SEC_HEALTH = "Health and resources",
	BES_HEALTH = "Health",
	BES_POWER = "Power",
	BES_SEC_SHEET = "Sheet",
	BES_LEVEL = "Level",
	BES_RANK = "Rank",
	BES_TYPE = "Type",
	BES_FAMILY = "Family",
	BES_CLASS = "Class",
	BES_REACTION = "Reaction",
	BES_SPEED = "Speed",
	BES_THREAT = "Threat",
	BES_THREAT_YOU = "you %d%%",
	BES_RANK_NORMAL = "Normal",
	BES_RANK_ELITE = "Elite",
	BES_RANK_RARE = "Rare",
	BES_RANK_RAREELITE = "Rare elite",
	BES_RANK_WORLDBOSS = "Boss",
	BES_RANK_MINUS = "Minion",
	BES_RANK_TRIVIAL = "Trivial",
	BES_HOSTILE = "Hostile",
	BES_NEUTRAL = "Neutral",
	BES_FRIENDLY = "Friendly",
	BES_SEC_AURAS = "Auras",
	BES_AURAS_NONE = "No auras.",
	BES_AURAS_MAGIC = "Magic buffs: %d · removed by %s",
	BES_AURAS_MAGIC_NONE = "No Magic buff to remove.",
	BES_AURAS_MINE = "%d of them yours",
	BES_DISPEL_FELHUNTER = "%s (felhunter)",
	BES_SEC_CAST = "Casting",
	BES_CAST_NONE = "Not casting.",
	BES_CAST_KICK = "can be interrupted",
	BES_CAST_LOCKED = "cannot be interrupted",
	BES_SEC_COMBAT = "In combat",
	BES_ALL_CHARS = "all your characters",
	BES_COMBAT_SEEN = "Seen %d× · killed %d× · last seen %s",
	BES_COMBAT_HIT = "Its biggest hit: %s (%s) · average %s",
	BES_COMBAT_NONE = "Nothing learned in combat yet.",
	BES_TODAY = "today, %s",
	BES_MELEE = "melee",
	BES_SEC_SPELLBOOK = "From your spellbook",
	BES_SPELLBOOK_NOTE = "%s against %s",
	BES_WORKS = "works",
	BES_NO_WORK = "does not work",
	BES_NOT_TAKEN = "does not take",
	BES_ONLY_ON = "only on %s",
	BES_IMMUNE_SEEN = "immune to %s (%d×)",
	BES_TOOK = "took %d of %d",
	BES_SPELLBOOK_NONE = "None of your spells has a rule for this creature type.",
	BES_TYPE_UNKNOWN = "This NPC's type is not known yet: target it once.",
	BES_SEC_SCHOOLS = "Magic schools",
	BES_LEARNED = "learned in combat",
	BES_COL_SCHOOL = "School",
	BES_COL_HITS = "Hits",
	BES_COL_RESISTED = "Resisted",
	BES_COL_STATE = "State",
	BES_ST_NORMAL = "normal",
	BES_ST_NO_RESIST = "no resistance",
	BES_ST_PARTIAL = "resists in part",
	BES_ST_IMMUNE = "immune",
	BES_ST_UNTESTED = "not tested",
	BES_ST_FEW = "few hits",
	BES_SCHOOL_1 = "Physical",
	BES_SCHOOL_2 = "Holy",
	BES_SCHOOL_4 = "Fire",
	BES_SCHOOL_8 = "Nature",
	BES_SCHOOL_16 = "Frost",
	BES_SCHOOL_32 = "Shadow",
	BES_SCHOOL_64 = "Arcane",
	BES_SEC_CONTROL = "Control",
	BES_CC_stun = "Stun",
	BES_CC_fear = "Fear",
	BES_CC_root = "Root",
	BES_CC_slow = "Slow",
	BES_CC_silence = "Silence",
	BES_CC_incapacitate = "Incapacitate",
	BES_CC_disarm = "Disarm",
	BES_CC_TIP = "Took %d time(s), immune %d time(s).",
	BES_CC_UNTESTED = "Not tried yet.",
	BES_SEC_ABILITIES = "Abilities seen",
	BES_AB_UPTO = "up to %s",
	BES_AB_NONE = "None seen yet.",
	BES_SEARCH = "Name or zone",
	BES_TYPE_ALL = "Type: all",
	BES_TYPE_FILTER = "Type: %s",
	BES_TYPE_RARES = "Only elites and rares",
	BES_COUNT = "%d of %d NPCs",
	BES_FORGET = "Forget this one",
	BES_FORGET_Q = "Forget %s? What was learned about it is lost.",
	BES_FORGET_ALL_Q = "Forget the whole bestiary (%d NPCs)? What was learned is lost.",
	BES_FORGOTTEN = "Bestiary cleared.",
	BES_VIEW = "View sheet",
	BES_EMPTY = "No NPC seen yet: target one.",
	BES_EMPTY_SEARCH = "No NPC matches.",
	BES_TYPE_beast = "Beast",
	BES_TYPE_undead = "Undead",
	BES_TYPE_humanoid = "Humanoid",
	BES_TYPE_elemental = "Elemental",
	BES_TYPE_demon = "Demon",
	BES_TYPE_dragonkin = "Dragonkin",
	BES_TYPE_giant = "Giant",
	BES_TYPE_mechanical = "Mechanical",
	BES_TYPE_critter = "Critter",
	BES_TYPE_totem = "Totem",
	BES_AND = "%s and %s",
	PAGE_BESTIARY = "Inspect and bestiary",
	BES_SET_DESC = "The Inspect window (/foui inspect, the key, or the target's menu) and what is learned about the NPCs.",
	BES_SET_LEARN = "Learn in combat",
	BES_SET_LEARN_TIP = "Reads the combat log: schools resisted or immune, control that took and the spells each NPC uses. Off, nothing is read.",
	BES_SET_FRIENDLY = "Keep friendly NPCs",
	BES_SET_FRIENDLY_TIP = "Vendors, guards and quest givers enter the bestiary too.",
	BES_SET_MENU = "“Inspect” in the target's menu",
	BES_SET_MENU_TIP = "Right-clicking an NPC's target or focus frame shows “Inspect”.",
	BES_SET_RESET_WINDOW = "Reset the window's place",
	BES_SET_FORGET = "Forget the bestiary",
	BES_SET_KEYBIND = "The key is in the game's Options > Keybindings > ForeverUI.",
}, {
	CMD_INSPECT = "Inspecionar NPC: a ficha do alvo, ou o bestiário; /foui inspect [busca | forget]",
	BINDING_INSPECT = "Inspecionar o alvo (ou o bestiário)",
	INSPECT = "Inspecionar",
	INSPECT_TITLE = "Inspecionar",
	BES_TAB_OVERVIEW = "Visão geral",
	BES_TAB_WEAKNESS = "Fraquezas",
	BES_TAB_BESTIARY = "Bestiário",
	BES_LIVE = "Ao vivo",
	BES_LIVE_TIP = "O NPC está no alcance: vida, auras e conjurações atualizam quando mudam.",
	BES_SAVED = "Do bestiário",
	BES_SAVED_TIP = "O que foi guardado quando ele foi visto: sem vida, auras ou conjurações.",
	BES_FOLLOW = "Seguir o alvo",
	BES_FOLLOW_TIP = "Ligado: a janela mostra o novo alvo quando você troca. Desligado: fica neste NPC.",
	BES_NO_NPC = "Escolha um NPC como alvo, ou um no bestiário.",
	BES_LOADING = "carregando o modelo...",
	BES_WHERE = "%s · ID %s",
	BES_SEC_HEALTH = "Vida e recursos",
	BES_HEALTH = "Vida",
	BES_POWER = "Recurso",
	BES_SEC_SHEET = "Ficha",
	BES_LEVEL = "Nível",
	BES_RANK = "Classificação",
	BES_TYPE = "Tipo",
	BES_FAMILY = "Família",
	BES_CLASS = "Classe",
	BES_REACTION = "Reação",
	BES_SPEED = "Velocidade",
	BES_THREAT = "Ameaça",
	BES_THREAT_YOU = "você %d%%",
	BES_RANK_NORMAL = "Normal",
	BES_RANK_ELITE = "Elite",
	BES_RANK_RARE = "Raro",
	BES_RANK_RAREELITE = "Raro elite",
	BES_RANK_WORLDBOSS = "Chefe",
	BES_RANK_MINUS = "Lacaio",
	BES_RANK_TRIVIAL = "Trivial",
	BES_HOSTILE = "Hostil",
	BES_NEUTRAL = "Neutro",
	BES_FRIENDLY = "Amistoso",
	BES_SEC_AURAS = "Auras",
	BES_AURAS_NONE = "Sem auras.",
	BES_AURAS_MAGIC = "Bônus de Magia: %d · removem: %s",
	BES_AURAS_MAGIC_NONE = "Nenhum bônus de Magia para remover.",
	BES_AURAS_MINE = "%d delas suas",
	BES_DISPEL_FELHUNTER = "%s (caçador vil)",
	BES_SEC_CAST = "Conjurando",
	BES_CAST_NONE = "Não está conjurando.",
	BES_CAST_KICK = "pode ser interrompida",
	BES_CAST_LOCKED = "não pode ser interrompida",
	BES_SEC_COMBAT = "Em combate",
	BES_ALL_CHARS = "todos os seus personagens",
	BES_COMBAT_SEEN = "Visto %d× · morto %d× · última vez %s",
	BES_COMBAT_HIT = "Maior golpe dele: %s (%s) · média %s",
	BES_COMBAT_NONE = "Nada aprendido em combate ainda.",
	BES_TODAY = "hoje, %s",
	BES_MELEE = "corpo a corpo",
	BES_SEC_SPELLBOOK = "Pelo seu grimório",
	BES_SPELLBOOK_NOTE = "%s contra %s",
	BES_WORKS = "funciona",
	BES_NO_WORK = "não funciona",
	BES_NOT_TAKEN = "não pega",
	BES_ONLY_ON = "só em %s",
	BES_IMMUNE_SEEN = "imune a %s (%d×)",
	BES_TOOK = "pegou %d de %d",
	BES_SPELLBOOK_NONE = "Nenhuma magia sua tem regra para este tipo de criatura.",
	BES_TYPE_UNKNOWN = "O tipo deste NPC ainda não é conhecido: tenha-o como alvo uma vez.",
	BES_SEC_SCHOOLS = "Escolas de magia",
	BES_LEARNED = "aprendido em combate",
	BES_COL_SCHOOL = "Escola",
	BES_COL_HITS = "Golpes",
	BES_COL_RESISTED = "Resistido",
	BES_COL_STATE = "Estado",
	BES_ST_NORMAL = "normal",
	BES_ST_NO_RESIST = "sem resistência",
	BES_ST_PARTIAL = "resiste em parte",
	BES_ST_IMMUNE = "imune",
	BES_ST_UNTESTED = "não testado",
	BES_ST_FEW = "poucos golpes",
	BES_SCHOOL_1 = "Físico",
	BES_SCHOOL_2 = "Sagrado",
	BES_SCHOOL_4 = "Fogo",
	BES_SCHOOL_8 = "Natureza",
	BES_SCHOOL_16 = "Gelo",
	BES_SCHOOL_32 = "Sombra",
	BES_SCHOOL_64 = "Arcano",
	BES_SEC_CONTROL = "Controle",
	BES_CC_stun = "Atordoar",
	BES_CC_fear = "Medo",
	BES_CC_root = "Enraizar",
	BES_CC_slow = "Lentidão",
	BES_CC_silence = "Silêncio",
	BES_CC_incapacitate = "Incapacitar",
	BES_CC_disarm = "Desarmar",
	BES_CC_TIP = "Pegou %d vez(es), imune %d vez(es).",
	BES_CC_UNTESTED = "Ainda não testado.",
	BES_SEC_ABILITIES = "Habilidades vistas",
	BES_AB_UPTO = "até %s",
	BES_AB_NONE = "Nenhuma vista ainda.",
	BES_SEARCH = "Nome ou zona",
	BES_TYPE_ALL = "Tipo: todos",
	BES_TYPE_FILTER = "Tipo: %s",
	BES_TYPE_RARES = "Só elites e raros",
	BES_COUNT = "%d de %d NPCs",
	BES_FORGET = "Esquecer este",
	BES_FORGET_Q = "Esquecer %s? O que foi aprendido sobre ele se perde.",
	BES_FORGET_ALL_Q = "Esquecer o bestiário inteiro (%d NPCs)? O que foi aprendido se perde.",
	BES_FORGOTTEN = "Bestiário apagado.",
	BES_VIEW = "Ver ficha",
	BES_EMPTY = "Nenhum NPC visto ainda: escolha um como alvo.",
	BES_EMPTY_SEARCH = "Nenhum NPC encontrado.",
	BES_TYPE_beast = "Fera",
	BES_TYPE_undead = "Morto-vivo",
	BES_TYPE_humanoid = "Humanoide",
	BES_TYPE_elemental = "Elemental",
	BES_TYPE_demon = "Demônio",
	BES_TYPE_dragonkin = "Dracônico",
	BES_TYPE_giant = "Gigante",
	BES_TYPE_mechanical = "Mecânico",
	BES_TYPE_critter = "Bicho",
	BES_TYPE_totem = "Totem",
	BES_AND = "%s e %s",
	PAGE_BESTIARY = "Inspecionar e bestiário",
	BES_SET_DESC = "A janela Inspecionar (/foui inspect, a tecla ou o menu do alvo) e o que se aprende sobre os NPCs.",
	BES_SET_LEARN = "Aprender em combate",
	BES_SET_LEARN_TIP = "Lê o registro de combate: escolas resistidas ou imunes, o controle que pegou e as magias de cada NPC. Desligado, nada é lido.",
	BES_SET_FRIENDLY = "Guardar NPCs amistosos",
	BES_SET_FRIENDLY_TIP = "Vendedores, guardas e quem dá missão também entram no bestiário.",
	BES_SET_MENU = "“Inspecionar” no menu do alvo",
	BES_SET_MENU_TIP = "O clique direito no quadro do alvo ou do foco de um NPC mostra “Inspecionar”.",
	BES_SET_RESET_WINDOW = "Restaurar o lugar da janela",
	BES_SET_FORGET = "Esquecer o bestiário",
	BES_SET_KEYBIND = "A tecla fica nas Opções do jogo > Atalhos > ForeverUI.",
})

local type, pairs, time = type, pairs, time
local Readable, ReadableText, ReadableNumber = F.Readable, F.ReadableText, F.ReadableNumber

-- our painted icon of the window (and of the menu entry)
ns.icon = "Media/Creatures/bestiary"


--[[ Saved data ]]--

ns.defaults = {
	learn = true, -- the combat log is read (Learn.lua)
	friendly = false, -- friendly NPCs enter the bestiary too
	menu = true, -- "Inspect" in the target's and focus' menu
	follow = true, -- the window follows the target
	playerGear = true, -- the equipment drawer beside the game's inspect window (PlayerGear.lua)
	tab = "overview", -- the window's last tab
	positions = {},
}

ns:OnLoad(function()
	local saved = F.saved
	saved.bestiary = F.MergeDefaults(type(saved.bestiary) == "table" and saved.bestiary or {}, ns.defaults)
	saved.bestiaryNpcs = type(saved.bestiaryNpcs) == "table" and saved.bestiaryNpcs or {}
	ns.db, ns.npcs = saved.bestiary, saved.bestiaryNpcs
	ns:Fire("Loaded")
end)

-- (an options reset may leave the table without some keys: merged with the defaults again)
F.Settings:On("Reset", function()
	if ns.db then F.MergeDefaults(ns.db, ns.defaults) end
end)


--[[ Creature types ]]--

-- UnitCreatureType gives the type in the client's language: known by the start of its name
-- (English and Portuguese, accents dropped). Rules.lua and the icons use these keys.
local TYPE_WORDS = {
	{"beast", "beast", "fera"}, {"undead", "undead", "morto"}, {"humanoid", "humanoid", "humanoide"},
	{"elemental", "elemental"}, {"demon", "demon", "demonio"}, {"dragonkin", "dragon", "draco"},
	{"giant", "giant", "gigante"}, {"mechanical", "mechanical", "mecanico"},
	{"critter", "critter", "bicho"}, {"totem", "totem"},
}
local ACCENTS = {
	["á"] = "a", ["â"] = "a", ["ã"] = "a", ["à"] = "a", ["é"] = "e", ["ê"] = "e", ["í"] = "i",
	["ó"] = "o", ["ô"] = "o", ["õ"] = "o", ["ú"] = "u", ["ç"] = "c",
	["Á"] = "a", ["É"] = "e", ["Í"] = "i", ["Ó"] = "o", ["Ú"] = "u", ["Ç"] = "c",
}

-- a text lower case and without accents (types, the bestiary's search)
function ns.Fold(text)
	if type(text) ~= "string" then return "" end
	return (text:gsub("[\192-\223][\128-\191]", ACCENTS):lower())
end

local typeCache = {}

-- The key of a creature type's name ("Morto-vivo" -> "undead"), or nil.
function ns.TypeKey(name)
	if type(name) ~= "string" or name == "" then return nil end
	local cached = typeCache[name]
	if cached ~= nil then return cached or nil end
	local folded = ns.Fold(name)
	for _, entry in ipairs(TYPE_WORDS) do
		for i = 2, #entry do
			if folded:find(entry[i], 1, true) == 1 then
				typeCache[name] = entry[1]
				return entry[1]
			end
		end
	end
	typeCache[name] = false
	return nil
end

-- Our painted icon of a type (Media/Creatures), for the medallion and the list.
function ns.TypeIcon(typeName)
	return "Media/Creatures/" .. (ns.TypeKey(typeName) or "unknown")
end

function ns.TypeIconFile(typeName)
	return F.media .. ns.TypeIcon(typeName):gsub("/", "\\")
end


--[[ Reading a unit ]]--

-- The NPC id in a creature's GUID ("Creature-0-...-<id>-..."), or nil (a player, a secret GUID).
function ns.NpcID(guid)
	guid = ReadableText(guid)
	if not guid then return nil end
	local kind, _, _, _, _, id = strsplit("-", guid)
	if kind == "Creature" or kind == "Vehicle" then return tonumber(id) end
end

-- The NPC behind a unit token, or nil: id and GUID.
function ns.UnitNpc(unit)
	if not unit or not UnitExists(unit) or Readable(UnitIsPlayer(unit), true) then return nil end
	local guid = ReadableText(UnitGUID(unit))
	local id = ns.NpcID(guid)
	if id then return id, guid end
end

-- "hostile", "neutral" or "friendly" (nil when the game hides it).
function ns.Reaction(unit)
	local reaction = ReadableNumber(UnitReaction(unit, "player"))
	if not reaction then return nil end
	if reaction <= 3 then return "hostile" end
	if reaction == 4 then return "neutral" end
	return "friendly"
end

-- The unit token showing an NPC with this GUID now (target, focus, mouseover, a nameplate...).
function ns.LiveUnit(guid)
	if not guid then return nil end
	for _, unit in ipairs({"target", "focus", "mouseover"}) do
		if ReadableText(UnitGUID(unit)) == guid then return unit end
	end
	if UnitTokenFromGUID then
		local ok, unit = pcall(UnitTokenFromGUID, guid)
		unit = ok and ReadableText(unit)
		if unit and UnitExists(unit) then return unit end
	end
end


--[[ The NPCs seen ]]--

local seenGUIDs = {} -- GUIDs already counted this session (one spawn counts once)

local function Zone()
	return ReadableText(GetRealZoneText and GetRealZoneText())
end
ns.Zone = Zone

-- The bestiary's entry of an NPC, made when missing (name: the one to start it with).
function ns.Entry(id, name)
	if not ns.npcs or not id then return nil end
	local entry = ns.npcs[id]
	if not entry then
		entry = {n = name, seen = 0}
		ns.npcs[id] = entry
		ns:Fire("NpcAdded", id)
	end
	return entry
end

-- Whether an NPC with this reaction enters the bestiary.
function ns.Keeps(reaction)
	return reaction ~= "friendly" or (ns.db and ns.db.friendly)
end

-- What the game says of a unit now goes into its entry (name, level range, rank, type...).
function ns.Record(unit)
	if not ns.npcs then return end
	local id, guid = ns.UnitNpc(unit)
	if not id then return end
	local reaction = ns.Reaction(unit)
	if not ns.Keeps(reaction) and not ns.npcs[id] then return end
	local name = ReadableText(UnitName(unit))
	if not name then return end
	local entry = ns.Entry(id, name)
	entry.n = name
	local level = ReadableNumber(UnitLevel(unit))
	if level and level > 0 then
		entry.lo = math.min(entry.lo or level, level)
		entry.hi = math.max(entry.hi or level, level)
	elseif level then
		entry.skull = true
	end
	entry.c = ReadableText(UnitClassification(unit)) or entry.c
	entry.t = ReadableText(UnitCreatureType(unit)) or entry.t
	entry.f = ReadableText(UnitCreatureFamily and UnitCreatureFamily(unit)) or entry.f
	local _, class = UnitClass(unit)
	entry.cl = ReadableText(class) or entry.cl
	entry.r = reaction or entry.r
	entry.z = Zone() or entry.z
	entry.last = time()
	if guid and not seenGUIDs[guid] then
		seenGUIDs[guid] = true
		entry.seen = (entry.seen or 0) + 1
	end
	return id, entry
end

-- an NPC's level range for a text: "31", "24–25", "??"
function ns.LevelText(entry)
	if not entry then return "" end
	if entry.lo and entry.hi then
		return entry.lo == entry.hi and tostring(entry.lo) or (entry.lo .. "–" .. entry.hi)
	end
	return entry.skull and "??" or "?"
end

-- the rank's name ("Elite"), from UnitClassification's word
function ns.RankText(rank)
	if not rank or rank == "" then return L.BES_RANK_NORMAL end
	return L["BES_RANK_" .. rank:upper()] or rank
end

-- elite, rare elite, rare and boss: gold in the list
function ns.IsSpecial(rank)
	return rank == "elite" or rank == "rare" or rank == "rareelite" or rank == "worldboss"
end

function ns.Forget(id)
	if ns.npcs and id then
		ns.npcs[id] = nil
		ns:Fire("NpcRemoved", id)
	end
end

function ns.ForgetAll()
	if not ns.npcs then return end
	for id in pairs(ns.npcs) do ns.npcs[id] = nil end
	ns:Fire("NpcRemoved")
	F:Print(L.BES_FORGOTTEN)
end

-- the number of NPCs kept
function ns.Count()
	local count = 0
	for _ in pairs(ns.npcs or {}) do count = count + 1 end
	return count
end

local function RecordTarget()
	ns.Record("target")
	ns:Fire("TargetChanged")
end

ns:RegisterEvent("PLAYER_TARGET_CHANGED", RecordTarget)
ns:RegisterEvent("UPDATE_MOUSEOVER_UNIT", function() ns.Record("mouseover") end)
ns:RegisterEvent("NAME_PLATE_UNIT_ADDED", function(_, unit) ns.Record(unit) end)
ns:RegisterEvent("PLAYER_FOCUS_CHANGED", function() ns.Record("focus") end)


--[[ Opening: the command, the key and the target's menu ]]--

-- (ns:Open, ns:Toggle and ns:OpenSearch are the window's: Window.lua)

function ForeverUI_Inspect()
	ns:Toggle()
end
BINDING_NAME_FOREVERUI_INSPECT = L.BINDING_INSPECT

ns:RegisterCommand("inspect", function(rest)
	rest = (rest or ""):match("^%s*(.-)%s*$")
	if rest:lower() == "forget" then
		ns:ConfirmForgetAll()
	elseif rest ~= "" then
		ns:OpenSearch(rest)
	else
		ns:Toggle()
	end
end, L.CMD_INSPECT)

-- "Inspect" in the game's unit menu of an NPC (target and focus frames, ours or the game's),
-- through Menu.ModifyMenu (the menu system's way for addons to add an entry; as in
-- Blizzard/Collections.lua). Only for an NPC, and only while the option is on.
local function AddMenuEntry(_, root, context)
	if not (ns.db and ns.db.menu) or type(root) ~= "table" or type(root.CreateButton) ~= "function" then return end
	local unit = type(context) == "table" and context.unit
	if type(unit) ~= "string" or not ns.UnitNpc(unit) then return end
	if type(root.CreateDivider) == "function" then root:CreateDivider() end
	root:CreateButton(L.INSPECT, function() ns:Open(unit) end)
end

ns:On("Loaded", function()
	if not (Menu and type(Menu.ModifyMenu) == "function") then return end
	for _, tag in ipairs({"MENU_UNIT_TARGET", "MENU_UNIT_FOCUS"}) do
		Menu.ModifyMenu(tag, function(...) F.Call(AddMenuEntry, ...) end)
	end
end)
