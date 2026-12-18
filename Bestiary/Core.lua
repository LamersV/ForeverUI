--[[
	ForeverUI - Bestiary: inspect an NPC (its 3D model, what the game says about it) and keep
	every NPC seen, for the whole account.

	Files:
	  Core.lua      this one: the domain, its strings and saved data, reading a unit, the NPCs
	                seen (target, mouseover, nameplates), the command, the key and the menu entry
	  Rules.lua     fixed rules: who removes a Magic buff
	  Window.lua    the window (Overview, Bestiary)
	  Settings.lua  the options page

	Saved: ForeverUIDB.bestiary (settings, a page of the options) and ForeverUIDB.bestiaryNpcs
	(npcID -> what is known of it; a reset of the options never touches it; at most 1000 common NPCs,
elites and rares always kept: see "The NPCs seen" below). An entry's p: the
	places it was seen (see "Where an NPC was seen" below). Every value read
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
	BES_SEC_COMBAT = "Seen",
	BES_ALL_CHARS = "all your characters",
	BES_COMBAT_SEEN = "Seen %d× · last seen %s",
	BES_COMBAT_NONE = "Not seen yet.",
	BES_TODAY = "today, %s",
	BES_SCHOOL_1 = "Physical",
	BES_SCHOOL_2 = "Holy",
	BES_SCHOOL_4 = "Fire",
	BES_SCHOOL_8 = "Nature",
	BES_SCHOOL_16 = "Frost",
	BES_SCHOOL_32 = "Shadow",
	BES_SCHOOL_64 = "Arcane",
	BES_SEARCH = "Name or zone",
	BES_TYPE_ALL = "Type: all",
	BES_TYPE_FILTER = "Type: %s",
	BES_TYPE_RARES = "Only elites and rares",
	BES_COUNT = "%d of %d NPCs",
	BES_FORGET = "Forget this one",
	BES_FORGET_Q = "Forget %s? What was saved about it is lost.",
	BES_FORGET_ALL_Q = "Forget the whole bestiary (%d NPCs)? What was saved is lost.",
	BES_FORGOTTEN = "Bestiary cleared.",
	BES_VIEW = "View sheet",
	BES_EMPTY = "No NPC seen yet: target one.",
	BES_EMPTY_SEARCH = "No NPC matches.",
	BES_AND = "%s and %s",
	PAGE_BESTIARY = "Inspect and bestiary",
	BES_SET_DESC = "The Inspect window (/foui inspect, the key, or the target's menu) and the NPCs it keeps.",
	BES_SET_FRIENDLY = "Keep friendly NPCs",
	BES_SET_FRIENDLY_TIP = "Vendors, guards and quest givers enter the bestiary too.",
	BES_SET_MENU = "“Inspect” in the target's menu",
	BES_SET_MENU_TIP = "Right-clicking an NPC's target or focus frame shows “Inspect”.",
	BES_SET_RESET_WINDOW = "Reset the window's place",
	BES_SET_FORGET = "Forget the bestiary",
	BES_SET_KEYBIND = "The key is in the game's Options > Keybindings > ForeverUI.",
	BES_SEC_SPOTS = "Where it was seen",
	BES_SPOTS_NONE = "No place yet: one is kept when it is your target, your focus or under the mouse, outside instances.",
	BES_SPOT_TIP_TITLE = "Show on the map",
	BES_SPOT_TIP = "Opens the map there and sets the waypoint. It is where you stood when you saw it: near, not exact.",
}, {
	CMD_INSPECT = "Inspecionar NPC: a ficha do alvo, ou o bestiário; /foui inspect [busca | forget]",
	BINDING_INSPECT = "Inspecionar o alvo (ou o bestiário)",
	INSPECT = "Inspecionar",
	INSPECT_TITLE = "Inspecionar",
	BES_TAB_OVERVIEW = "Visão geral",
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
	BES_SEC_COMBAT = "Encontros",
	BES_ALL_CHARS = "todos os seus personagens",
	BES_COMBAT_SEEN = "Visto %d× · última vez %s",
	BES_COMBAT_NONE = "Ainda não visto.",
	BES_TODAY = "hoje, %s",
	BES_SCHOOL_1 = "Físico",
	BES_SCHOOL_2 = "Sagrado",
	BES_SCHOOL_4 = "Fogo",
	BES_SCHOOL_8 = "Natureza",
	BES_SCHOOL_16 = "Gelo",
	BES_SCHOOL_32 = "Sombra",
	BES_SCHOOL_64 = "Arcano",
	BES_SEARCH = "Nome ou zona",
	BES_TYPE_ALL = "Tipo: todos",
	BES_TYPE_FILTER = "Tipo: %s",
	BES_TYPE_RARES = "Só elites e raros",
	BES_COUNT = "%d de %d NPCs",
	BES_FORGET = "Esquecer este",
	BES_FORGET_Q = "Esquecer %s? O que foi guardado sobre ele se perde.",
	BES_FORGET_ALL_Q = "Esquecer o bestiário inteiro (%d NPCs)? O que foi guardado se perde.",
	BES_FORGOTTEN = "Bestiário apagado.",
	BES_VIEW = "Ver ficha",
	BES_EMPTY = "Nenhum NPC visto ainda: escolha um como alvo.",
	BES_EMPTY_SEARCH = "Nenhum NPC encontrado.",
	BES_AND = "%s e %s",
	PAGE_BESTIARY = "Inspecionar e bestiário",
	BES_SET_DESC = "A janela Inspecionar (/foui inspect, a tecla ou o menu do alvo) e os NPCs que ela guarda.",
	BES_SET_FRIENDLY = "Guardar NPCs amistosos",
	BES_SET_FRIENDLY_TIP = "Vendedores, guardas e quem dá missão também entram no bestiário.",
	BES_SET_MENU = "“Inspecionar” no menu do alvo",
	BES_SET_MENU_TIP = "O clique direito no quadro do alvo ou do foco de um NPC mostra “Inspecionar”.",
	BES_SET_RESET_WINDOW = "Restaurar o lugar da janela",
	BES_SET_FORGET = "Esquecer o bestiário",
	BES_SET_KEYBIND = "A tecla fica nas Opções do jogo > Atalhos > ForeverUI.",
	BES_SEC_SPOTS = "Onde foi visto",
	BES_SPOTS_NONE = "Ainda sem lugar: ele entra quando é o seu alvo, o foco ou fica sob o mouse, fora de instâncias.",
	BES_SPOT_TIP_TITLE = "Mostrar no mapa",
	BES_SPOT_TIP = "Abre o mapa nesse lugar e marca o destino. É onde você estava ao vê-lo: perto, não exato.",
})

local type, pairs, time = type, pairs, time
local Readable, ReadableText, ReadableNumber = F.Readable, F.ReadableText, F.ReadableNumber

-- our painted icon of the window (and of the menu entry)
ns.icon = "Media/Creatures/bestiary"


--[[ Saved data ]]--

ns.defaults = {
	friendly = false, -- friendly NPCs enter the bestiary too
	menu = true, -- "Inspect" in the target's and focus' menu
	follow = true, -- the window follows the target
	playerGear = true, -- the equipment drawer beside the game's inspect window (PlayerGear.lua)
	tab = "overview", -- the window's last tab
	positions = {},
}

-- what the old combat log reading kept in an NPC's entry
local LEARNED_KEYS = {"sch", "cc", "sp", "mh", "ms", "mn", "big", "bigS", "ds", "dn", "k"}

ns:OnLoad(function()
	local saved = F.saved
	saved.bestiary = F.MergeDefaults(type(saved.bestiary) == "table" and saved.bestiary or {}, ns.defaults)
	saved.bestiaryNpcs = type(saved.bestiaryNpcs) == "table" and saved.bestiaryNpcs or {}
	ns.db, ns.npcs = saved.bestiary, saved.bestiaryNpcs
	-- (24/11/2026) the weaknesses learned in combat are gone: this client gives addons no combat
	-- log, so those fields were always empty; what an old version left is dropped once
	if not ns.db.learnDropped then
		ns.db.learn = nil
		if ns.db.tab == "weakness" then ns.db.tab = "overview" end
		for _, entry in pairs(ns.npcs) do
			if type(entry) == "table" then
				for _, key in ipairs(LEARNED_KEYS) do entry[key] = nil end
			end
		end
		ns.db.learnDropped = true
	end
	ns:Fire("Loaded")
end)

-- (an options reset may leave the table without some keys: merged with the defaults again)
F.Settings:On("Reset", function()
	if ns.db then F.MergeDefaults(ns.db, ns.defaults) end
end)


--[[ Creature types ]]--

-- UnitCreatureType gives the type in the client's language: known by the start of its name
-- (English and Portuguese, accents dropped). The icons use these keys.
local TYPE_WORDS = {
	{"beast", "beast", "fera"}, {"undead", "undead", "morto"}, {"humanoid", "humanoid", "humanoide"},
	{"elemental", "elemental"}, {"demon", "demon", "demonio"}, {"dragonkin", "dragon", "draco"},
	{"giant", "giant", "gigante"}, {"mechanical", "mechanical", "mecanico"},
	{"critter", "critter", "bicho"}, {"totem", "totem"},
}

-- a text lower case and without accents (types, the bestiary's search): the core's
ns.Fold = F.Fold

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

-- "hostile", "neutral" or "friendly" (nil when the game hides it), read as the unit frames read
-- it (UnitFrames/Elements.lua UF.ReactionKind), so the label and the frame's colour agree: an
-- unfriendly creature, which does not attack on sight, is neutral.
function ns.Reaction(unit)
	local UF = F.UnitFrames
	return UF and UF.ReactionKind and UF.ReactionKind(unit) or nil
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


--[[ Where an NPC was seen ]]--

-- entry.p: up to SPOTS places the NPC was seen, the latest first: {mapID, x, y, time} (x, y 0-1
-- on that map, three decimals). The player's own place when the NPC is the target, the focus or
-- under the mouse (a nameplate can be far): near enough for "seen around here". Never inside an
-- instance (the client gives no position there), at most once every SPOT_EVERY seconds for one
-- NPC; a place near one kept (SPOT_NEAR of the map) takes that one's place at the front.
local SPOTS, SPOT_NEAR, SPOT_EVERY = 5, 0.03, 20
local SPOT_UNITS = {target = true, focus = true, mouseover = true}
local spotAt = {} -- npc id -> GetTime() of its last place taken

local function Round(value)
	return math.floor(value * 1000 + 0.5) / 1000
end

local function TakeSpot(id, entry)
	local now = GetTime()
	if spotAt[id] and now - spotAt[id] < SPOT_EVERY then return end
	spotAt[id] = now
	if Readable(IsInInstance(), true) then return end
	local map = F.Map
	local mapID = ReadableNumber(C_Map.GetBestMapForUnit("player"))
	local x, y
	if mapID and map and map.PlayerPosition then x, y = map.PlayerPosition(mapID) end
	if not (x and y) then return end
	x, y = Round(x), Round(y)
	local spots = type(entry.p) == "table" and entry.p or {}
	entry.p = spots
	for i = 1, #spots do
		local spot = spots[i]
		if type(spot) ~= "table" or (spot[1] == mapID and math.abs(spot[2] - x) < SPOT_NEAR and math.abs(spot[3] - y) < SPOT_NEAR) then
			table.remove(spots, i)
			break
		end
	end
	table.insert(spots, 1, {mapID, x, y, time()})
	for i = #spots, SPOTS + 1, -1 do spots[i] = nil end
	ns:Fire("SpotsChanged", id)
end

-- Our map opened on a place an NPC was seen, with the waypoint on it: by the map's own way
-- (F.Map.OpenMapAt: out of combat, the game's map never set by our code), else, on a version
-- without it, the game's map opened on it as before. name: the NPC's (shown by the marker in the world).
function ns.ShowSpot(spot, name)
	local map = F.Map
	if type(spot) ~= "table" or type(spot[1]) ~= "number" or not map then return end
	if map.SetWaypoint then map:SetWaypoint(spot[1], spot[2], spot[3], type(name) == "string" and name or nil) end
	if type(map.OpenMapAt) == "function" then
		map.OpenMapAt(spot[1])
	elseif OpenWorldMap then
		pcall(OpenWorldMap, spot[1])
	end
end

-- A place's text: the map's name and the coordinates as the game shows them ("Elwynn (42.1, 65.3)").
function ns.SpotText(spot)
	local name = F.Map and F.Map.MapName and F.Map.MapName(spot[1]) or ("#" .. tostring(spot[1]))
	return ("%s (%.1f, %.1f)"):format(name, spot[2] * 100, spot[3] * 100)
end

--[[ The NPCs seen ]]--

local seenGUIDs = {} -- GUIDs already counted this session (one spawn counts once)

-- At most NPC_CAP common NPCs are kept: past it, those seen longest ago (entry.last) leave.
-- Elites, rares and bosses (ns.IsSpecial) never leave nor count. The pruning runs on login and
-- then only when the commons pass the cap by NPC_SLACK, so nothing is sorted per new NPC.
local NPC_CAP, NPC_SLACK = 1000, 50
local commons = 0 -- common NPCs kept: counted by the last pruning, plus every entry made since

-- The oldest common NPCs out, down to NPC_CAP (keep: an id that stays, the one being recorded).
local function Prune(keep)
	if not ns.npcs then return end
	local list, last, kept = {}, {}, 0
	for id, entry in pairs(ns.npcs) do
		if not (type(entry) == "table" and ns.IsSpecial(entry.c)) then
			if id == keep then
				kept = 1
			else
				list[#list + 1] = id
				last[id] = type(entry) == "table" and tonumber(entry.last) or 0
			end
		end
	end
	local extra = #list + kept - NPC_CAP
	if extra > 0 then
		table.sort(list, function(a, b) return last[a] < last[b] end)
		for i = 1, extra do ns.npcs[list[i]] = nil end
		ns:Fire("NpcRemoved")
	end
	commons = #list + kept - math.max(extra, 0)
end

ns:On("Loaded", function() Prune() end)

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
		commons = commons + 1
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
	if SPOT_UNITS[unit] then TakeSpot(id, entry) end
	if commons > NPC_CAP + NPC_SLACK then Prune(id) end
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
	commons = 0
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
-- (a nameplate of a spawn already counted this session: nothing new to read, only "last" and the
-- zone would change; nameplates come and go all the time, so the whole reading is skipped)
ns:RegisterEvent("NAME_PLATE_UNIT_ADDED", function(_, unit)
	local guid = unit and ReadableText(UnitGUID(unit))
	if guid and seenGUIDs[guid] then return end
	ns.Record(unit)
end)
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
