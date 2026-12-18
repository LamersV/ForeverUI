--[[
	Glow: what the targeted object is. Its kind (ore, herb, quest, chest, bobber, loot or
	other), read from its interaction cursor, its GUID, the quest log, its tooltip and its
	name; whether this character can gather it; and its state (in reach, far, refused).
--]]

local _, F = ...
local ns = F.Hub
local G = ns.Glow.shared
local Ask, Fold, state = G.Ask, G.Fold, G.state
local IsSecret = F.IsSecret

local db
G.OnData(function(data) db = data end)

local CURSORS = "Interface\\Cursor\\"
local FISHING_ICON = 136245
local BOBBERS = {[35591] = true} -- object ID of the fishing bobber, read from its GUID

-- Cursor files of the game (Interface\Cursor\*) -> category. "service": the cursor tells
-- what the thing is (mailbox, vendor...), never a quest object by its name alone.
local CURSOR_CATEGORY = {
	Mine = "ore", GatherHerbs = "herb",
	Quest = "quest", QuestRepeatable = "quest", QuestTurnIn = "quest", QuestInteract = "quest",
	PickLock = "chest", LootAll = "chest", Pickup = "chest",
	Fishing = "bobber",
	Interact = "other", Inspect = "other", GamepadInteract = "other",
	Mail = "service", Speak = "service", Buy = "service", Trainer = "service", Taxi = "service", Innkeeper = "service",
	Repair = "service", RepairNPC = "service", Stablemaster = "service",
}
-- the client may answer with a path or an atlas name instead: keywords, first match wins
local CURSOR_WORDS = {
	{"gather", "herb"}, {"mine", "ore"}, {"quest", "quest"}, {"lootall", "chest"}, {"pickup", "chest"},
	{"picklock", "chest"}, {"fishing", "bobber"}, {"mail", "service"}, {"speak", "service"}, {"buy", "service"},
	{"trainer", "service"}, {"taxi", "service"}, {"innkeeper", "service"}, {"repair", "service"}, {"stable", "service"},
	{"interact", "other"}, {"inspect", "other"},
}

local cursorFiles = {} -- file ID -> {category, unable}
local probe

local function BuildCursorFiles()
	if not GetFileIDFromPath then return end
	for name, category in pairs(CURSOR_CATEGORY) do
		for _, prefix in ipairs({"", "Unable"}) do
			local id = Ask(GetFileIDFromPath, CURSORS .. prefix .. name)
			if id then cursorFiles[id] = {category, prefix ~= ""} end
		end
	end
end

local function CursorWords(name)
	if type(name) ~= "string" then return end
	name = name:lower()
	local unable = name:find("unable", 1, true) ~= nil
	for _, entry in ipairs(CURSOR_WORDS) do
		if name:find(entry[1], 1, true) then return entry[2], unable end
	end
	return nil, unable
end

-- Whether the object has a cursor, its category, whether it is greyed out ("Unable"),
-- and the raw cursor (debug).
local function ReadCursor(unit)
	if not (SetUnitCursorTexture and Ask(SetUnitCursorTexture, probe, unit, nil, true)) then return false end
	local texture, atlas = probe:GetTexture(), probe.GetAtlas and probe:GetAtlas()
	if IsSecret(texture) then texture = nil end
	if IsSecret(atlas) then atlas = nil end
	local key = texture or atlas
	local known = key and cursorFiles[key]
	if not known then
		-- a path or an atlas name: read once, then remembered like a file ID
		local category, unable = CursorWords(texture)
		if not category then
			local fromAtlas, atlasUnable = CursorWords(atlas)
			category, unable = fromAtlas, unable or atlasUnable
		end
		known = {category, unable or false}
		if key then cursorFiles[key] = known end
	end
	return true, known[1], known[2], atlas or texture
end

-- Object ID, the same for every object of a kind, read from its GUID.
local function ObjectID(guid)
	return type(guid) == "string" and tonumber(guid:match("^GameObject%-%d+%-%d+%-%d+%-%d+%-(%d+)")) or nil
end

-- Quest objectives not done yet, matched against object names.
-- titles: normalized title -> true; raw: title as the game writes it -> normalized (tooltips)
local quests = {dirty = true, objectives = {}, titles = {}, raw = {}, count = 0}

local function Normalize(text)
	text = Fold(text)
	text = text:gsub("%d+%s*/%s*%d+", ""):gsub("^[%s:%-]+", ""):gsub("[%s:%-]+$", "")
	return text
end

-- words too common to link an object to an objective on their own
local COMMON = {}
for word in ("small little large great giant ancient old pequeno pequena grande grandes velho velha antigo antiga"):gmatch("%S+") do
	COMMON[word] = true
end

local function RebuildQuests()
	quests.dirty = false
	wipe(quests.objectives)
	wipe(quests.titles)
	wipe(quests.raw)
	quests.count = 0
	local log = C_QuestLog
	if not (log and log.GetNumQuestLogEntries and log.GetInfo and log.GetQuestObjectives) then return end
	for i = 1, Ask(log.GetNumQuestLogEntries) or 0 do
		local info = Ask(log.GetInfo, i)
		if type(info) == "table" and not info.isHeader and info.questID then
			if type(info.title) == "string" and not IsSecret(info.title) then
				local title = Normalize(info.title)
				quests.titles[title], quests.raw[info.title] = true, title
				quests.count = quests.count + 1
			end
			for _, objective in ipairs(Ask(log.GetQuestObjectives, info.questID) or {}) do
				local text = objective.text
				if not objective.finished and type(text) == "string" and not IsSecret(text) then
					local progress = text:match("(%d+%s*/%s*%d+)")
					text = Normalize(text)
					if #text >= 4 then
						local kind = objective.type
						quests.objectives[#quests.objectives + 1] = {text = text, progress = progress and progress:gsub("%s", ""),
							pickable = kind == nil or kind == "item" or kind == "object"}
					end
				end
			end
		end
	end
end

-- a telling word of source that also starts a word of target
local function SharedWord(source, target)
	target = " " .. target:gsub("%p", " ")
	for word in source:gmatch("[^%s%p]+") do
		if #word >= 5 and not COMMON[word] and target:find(" " .. word, 1, true) then return word end
	end
end

-- Whether this object name belongs to a quest in the log, and the progress it shows.
-- Returns the reason (debug) and the progress.
local function MatchQuestName(name)
	if type(name) ~= "string" or #name < 4 then return end
	if quests.dirty then RebuildQuests() end
	name = Normalize(name)
	if quests.titles[db.questObjects[name] or ""] then return "tooltip" end
	for _, objective in ipairs(quests.objectives) do
		local text = objective.text
		if text:find(name, 1, true) or (#text >= 5 and name:find(text, 1, true)) then return "name", objective.progress end
	end
	for _, objective in ipairs(quests.objectives) do
		-- never a kill objective: a "Murloc Hut" is not a "Murloc slain"
		if objective.pickable and (SharedWord(name, objective.text) or SharedWord(objective.text, name)) then
			return "word", objective.progress
		end
	end
end

-- The saved list of quest objects stays small: past MAX_QUEST_OBJECTS the ones of quests no
-- longer in the log go, and if that is not enough, all (they are learned again on sight).
local MAX_QUEST_OBJECTS = 500
local function KeepQuestObjectsSmall()
	local count = 0
	for _ in pairs(db.questObjects) do count = count + 1 end
	if count < MAX_QUEST_OBJECTS then return end
	for key, title in pairs(db.questObjects) do
		if not quests.titles[title] then
			db.questObjects[key] = nil
			count = count - 1
		end
	end
	if count >= MAX_QUEST_OBJECTS then wipe(db.questObjects) end
end

-- The tooltip of a quest object names its quest: when the game shows one, the object's
-- name is remembered (the only sure link when the name shares nothing with the objective).
-- The event fires for everything under the mouse: units are skipped before the tooltip is
-- built, and with no quest in the log nothing is read.
local function LearnFromTooltip()
	if not (C_TooltipInfo and C_TooltipInfo.GetWorldCursor) or Ask(UnitExists, "mouseover") then return false end
	if quests.dirty then RebuildQuests() end
	if quests.count == 0 then return false end
	local data = Ask(C_TooltipInfo.GetWorldCursor)
	local lines = type(data) == "table" and data.lines
	if type(lines) ~= "table" or not lines[1] then return false end
	local name = lines[1].leftText
	if IsSecret(name) or type(name) ~= "string" then return false end
	for i = 2, #lines do
		local text = lines[i].leftText
		if type(text) == "string" and not IsSecret(text) then
			local title = quests.raw[text]
			if not title then
				title = Normalize(text) -- a title written another way (spacing, apostrophes)
				if not quests.titles[title] then title = nil end
			end
			if title then
				local key = Normalize(name)
				if db.questObjects[key] == title then return false end
				KeepQuestObjectsSmall()
				db.questObjects[key] = title
				return true
			end
		end
	end
	return false
end

-- Chest names, in English and Portuguese: a chest has no cursor of its own.
local CHEST_WORDS = {chest = 1, footlocker = 1, strongbox = 1, lockbox = 1, coffer = 1, ["bau"] = 1, cofre = 1, arca = 0,
	cofrinho = 1}

local function IsContainer(id, name)
	if id and db.containers[id] then return "looted" end
	if type(name) ~= "string" then return end
	for word in Fold(name):gmatch("[^%s%p]+") do
		local prefix = word:sub(1, 5)
		if CHEST_WORDS[word] or (#word > 5 and CHEST_WORDS[prefix] == 1) then return "name" end
	end
end

-- Object IDs of the ore and herbs met since login: never counted as chests when looted.
local gathered = {}

-- the objects classified (ClassifyObject below): GUID -> entry; name -> entry for an object
-- whose GUID cannot be read
local cache = {}
local unnamed = {}

local MAX_CONTAINERS = 500 -- the saved list stays small (it only grows otherwise)

-- the kinds a looted object is never learned as a chest from (it would glow as one everywhere)
local NOT_A_CHEST = {quest = true, ore = true, herb = true, bobber = true}

-- litCategory: the kind of the object lit when the loot opened. Only an object this module
-- classified itself, and not as one of NOT_A_CHEST, is learned: the lit object is not always
-- the one looted (nothing lit when the quest kind is off or the glow paused, or a click on
-- another object), and a quest object learned so glowed as a chest once its quest was done.
local function LearnContainers(litCategory)
	if not (GetNumLootItems and GetLootSourceInfo) then return end
	if litCategory == "quest" then return end
	for slot = 1, Ask(GetNumLootItems) or 0 do
		local guid = Ask(GetLootSourceInfo, slot)
		local entry = type(guid) == "string" and cache[guid]
		local id = entry and not NOT_A_CHEST[entry.category or ""] and ObjectID(guid)
		if id and not BOBBERS[id] and not gathered[id] and not db.containers[id] then
			local count = 0
			for _ in pairs(db.containers) do count = count + 1 end
			if count >= MAX_CONTAINERS then wipe(db.containers) end
			db.containers[id] = true
		end
	end
end

-- Whether the player is fishing (the channel of the Fishing spell).
local function Fishing()
	if not UnitChannelInfo then return false end
	local ok, name, _, icon = pcall(UnitChannelInfo, "player")
	if not ok or IsSecret(name) or IsSecret(icon) then return false end
	return icon == FISHING_ICON or (type(icon) == "string" and icon:lower():find("trade_fishing", 1, true) ~= nil)
		or (name ~= nil and name == PROFESSIONS_FISHING)
end

-- Category of a world object and how it was found; cached per object (GUID) until the
-- target or the quest log changes (the cache is declared above LearnContainers, which reads
-- it). The greyed cursor is read again on every check.

local function QuestOf(unit, name, service)
	if C_QuestLog and C_QuestLog.UnitIsRelatedToActiveQuest and Ask(C_QuestLog.UnitIsRelatedToActiveQuest, unit) == true then
		local _, progress = ns.QuestGlow.Read(unit, true)
		return "game", progress
	end
	local needed, progress = ns.QuestGlow.Read(unit, true)
	if needed then return "tooltip", progress end
	if not service then return MatchQuestName(name) end
end

local function ClassifyObject(unit, cursorCategory, hasCursor)
	local guid = Ask(UnitGUID, unit)
	local entry = guid and cache[guid]
	if entry then return entry end
	local name = Ask(UnitName, unit)
	-- (a GUID that cannot be read: kept by name until the next soft-interact target, so the
	-- checks every moment do not read its tooltip again)
	entry = not guid and type(name) == "string" and unnamed[name]
	if entry then return entry end
	entry = {id = ObjectID(guid), guid = guid, name = name, ignored = type(name) == "string" and db.ignored[Fold(name)] ~= nil}
	local category = cursorCategory
	local service = category == "service"
	if service then category = "other" end
	if entry.id and BOBBERS[entry.id] then
		category, entry.why = "bobber", "id"
	elseif category ~= "ore" and category ~= "herb" and category ~= "bobber" then
		local why, progress = QuestOf(unit, name, service)
		if why then
			category, entry.why, entry.progress = "quest", why, progress
		elseif not service and not entry.id and (category == nil or category == "other") and state.line then
			category, entry.why = "bobber", "fishing"
		elseif not service and (category == nil or category == "other") then
			local container = IsContainer(entry.id, name)
			if container then category, entry.why = "chest", container end
		end
	end
	if not category and (hasCursor or Ask(UnitIsInteractable, unit) == true) then category = "other" end
	entry.category = category
	if entry.id and (category == "ore" or category == "herb") then gathered[entry.id] = true end
	-- (read before the client gave the object its cursor: not kept, or a vein or herb found
	-- that way stayed unlit until the next quest event)
	if not hasCursor and (category == nil or category == "other") then return entry end
	if guid then
		cache[guid] = entry
	elseif type(name) == "string" then
		unnamed[name] = entry
	end
	return entry
end

-- A dead creature that still holds loot this character may take.
local function HasLoot(unit)
	if Ask(UnitIsDead, unit) ~= true or not CanLootUnit then return false end
	local guid = Ask(UnitGUID, unit)
	if not guid then return false end
	local ok, hasLoot, canLoot = pcall(CanLootUnit, guid)
	return ok and not IsSecret(hasLoot) and not IsSecret(canLoot) and hasLoot == true and canLoot ~= false
end

-- Whether this character has the profession that gathers a category: true, false, or nil
-- when the game does not say.
local PROFESSIONS = {herb = {line = 182, spells = {2383}}, ore = {line = 186, spells = {2580}}}
local TRAINED_CACHE = 5 -- seconds an answer is kept (asked on every check of a vein or herb)
local trained = {}

local function AskTrained(profession)
	local answered = false
	local known = IsPlayerSpell or (C_SpellBook and C_SpellBook.IsSpellKnown)
	if known then
		for _, spell in ipairs(profession.spells) do
			local has = Ask(known, spell)
			if has == true then return true end
			answered = answered or has == false
		end
	end
	if GetProfessions and GetProfessionInfo then
		local ok, first, second = pcall(GetProfessions)
		if ok then
			for _, index in ipairs({first or 0, second or 0}) do
				if index > 0 then
					local line = select(8, pcall(GetProfessionInfo, index)) -- after pcall's own result
					if line == profession.line then return true end
				end
			end
		end
	end
	if answered then return false end
	return nil
end

local function Trained(category)
	local profession = PROFESSIONS[category]
	if not profession then return nil end
	local entry = trained[category]
	local now = GetTime()
	if not entry or now - entry.at > TRAINED_CACHE then
		entry = entry or {}
		entry.value, entry.at = AskTrained(profession), now
		trained[category] = entry
	end
	return entry.value
end

-- "ready": can be used; "far": too far; "locked": in reach but refused (skill too low...).
local function ReadState(unit, unable)
	local inRange = UnitIsInInteractRange and Ask(UnitIsInInteractRange, unit)
	if inRange == false then return "far" end
	if unable then return inRange == true and "locked" or "far" end
	return "ready"
end

G.quests, G.cache, G.unnamed = quests, cache, unnamed
G.ReadCursor, G.ClassifyObject, G.HasLoot, G.Trained, G.ReadState = ReadCursor, ClassifyObject, HasLoot, Trained, ReadState
G.LearnFromTooltip, G.LearnContainers, G.Fishing = LearnFromTooltip, LearnContainers, Fishing

-- The probe the cursors are read with, and the game's cursor files (Glow:OnInitialize).
function G.PrepareCursors()
	probe = UIParent:CreateTexture(nil, "BACKGROUND")
	probe:Hide()
	BuildCursorFiles()
end
