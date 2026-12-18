--[[
	ForeverMap: quest givers with quests this character can take now, and where
	completed quests are handed in.

	Data (Data\QuestGivers.lua):
	  ns.questGivers[mapID] = {{name, {coords}, {quests started}, side, {quests ended}}, ...}
	    coord = x * 1000000 + y * 1000 (thousandths of the map)
	  ns.questInfo[questID] = {level, minLevel, title, side, category, maxLevel, raceMask,
	    classMask, allDone, anyDone, noneTaken, notTakenOrDone, {skill, rank},
	    {faction, minStanding}, {faction, maxStanding}, spell (negative: must not know), inLog}
	The tables are built the first time givers are shown (for the minimap, not before 5 s
	after login nor in combat). Availability is kept until something that changes it happens.
--]]

local _, F = ...
local ns = F.Map
local L = ns.L

F.AddStrings({
	-- pins
	TURN_IN = "Turn in: %s",
	IN_PROGRESS = "In progress: %s",
	MORE_GIVERS = "+%d more",
}, {
	TURN_IN = "Entregar: %s",
	IN_PROGRESS = "Em andamento: %s",
	MORE_GIVERS = "+%d outros",
})

local Pins = ns.Pins
local ZONE = ns.MAP_ZONE
local TOOLTIP_GIVERS = 8

local GIVERS, INFO

-- Our painted marks; under the mouse and on the waypoint they get the selection ring (Pins.lua).
local ICON = ns.PIN_MEDIA .. "quest_available"
local TURNIN = ns.PIN_MEDIA .. "quest_turnin"
local PENDING = ns.PIN_MEDIA .. "quest_turnin_incomplete"
-- blue: repeatable quests (dailies, bounties, reputation turn-ins)
local DAILY = ns.PIN_MEDIA .. "quest_daily_available"
local DAILY_TURNIN = ns.PIN_MEDIA .. "quest_daily_turnin"

-- Category of the data's repeatable quests (bounties, reputation turn-ins); the other
-- categories (events and the like) stay off the map.
local REPEATABLE = 3

local Quests = {}
ns.Quests = Quests

-- Profession skill lines by the spell that teaches them (for clients without GetProfessions).
local SKILL_SPELLS = {[129] = 3273, [164] = 2018, [165] = 2108, [171] = 2259, [182] = 2366, [185] = 2550,
	[186] = 2575, [197] = 3908, [202] = 4036, [333] = 7411, [356] = 7620, [393] = 8613}

local player = {}
local inLog, complete, skills, available = {}, {}, {}, {}
local repeatable = {} -- questID in the log -> true: daily, weekly or repeatable
local giverQuests = {} -- giver -> its available quests (false: none), until the next state change
local stale = true -- level, skills, reputation or done quests changed: availability is read again
local logRead = false -- inLog/complete follow the quest log events once read

-- The data is about 480 KB of code: it waits for the login to settle and for the end of combat,
-- unless the world map asks for it.
local readyAt = GetTime() + 5
local loadPending

local function CanLoadNow()
	if WorldMapFrame and WorldMapFrame:IsShown() then return true end
	if GetTime() < readyAt then
		if not loadPending then
			loadPending = true
			C_Timer.After(readyAt - GetTime(), function()
				loadPending = nil
				Pins:MarkDirty(Quests)
			end)
		end
		return false
	end
	if InCombatLockdown() then
		loadPending = loadPending or "combat"
		return false
	end
	return true
end

ns:RegisterEvent("PLAYER_REGEN_ENABLED", function()
	if loadPending == "combat" then
		loadPending = nil
		Pins:MarkDirty(Quests)
	end
end)

local function Load()
	if GIVERS then return true end
	if not CanLoadNow() then return false end
	if ns.LoadQuestData then
		-- what the tables take, for /foui cpu (approximate: a collection step during the build
		-- hides part of it)
		local before = collectgarbage("count")
		ns.LoadQuestData()
		F.questDataKB = math.max(collectgarbage("count") - before, 0)
	end
	GIVERS, INFO = ns.questGivers, ns.questInfo
	return GIVERS ~= nil
end

function Quests:IsEnabled()
	return (ns.db.quests or ns.db.turnins) and not C_AddOns.IsAddOnLoaded("Questie")
end


--[[ Character state, read again only when it changes ]]--

-- Turned in this session: the game may flag a quest completed only a moment after the
-- event, and the availability is worked out at once.
local turnedIn = {}

local function IsDone(questID)
	return turnedIn[questID] or C_QuestLog.IsQuestFlaggedCompleted(questID) == true
end

-- Whether a quest of the log comes back: the game tells dailies and weeklies (frequency)
-- and, when it can, other repeatables; the data knows its repeatables too.
local function IsRepeatable(info, questID)
	if info.frequency and info.frequency ~= 0 then return true end
	if C_QuestLog.IsRepeatableQuest then
		local ok, yes = pcall(C_QuestLog.IsRepeatableQuest, questID)
		if ok and yes == true then return true end
	end
	local quest = INFO and INFO[questID]
	return quest ~= nil and quest[5] == REPEATABLE
end

-- Quest log, read in place. Returns whether anything changed, and whether the set of quests did
-- (that changes availability; a quest only turning complete does not).
local seenInLog = {}
local function ReadLog()
	local changed, setChanged = false, false
	wipe(seenInLog)
	-- (the log is read at each of its updates: the full entry, a new table, only for a new quest)
	local idAt = C_QuestLog.GetQuestIDForLogIndex
	for index = 1, C_QuestLog.GetNumQuestLogEntries() do
		local questID, info
		if idAt then
			questID = idAt(index)
			if questID == 0 then questID = nil end
		else
			info = C_QuestLog.GetInfo(index)
			questID = info and not info.isHeader and info.questID
		end
		if questID then
			seenInLog[questID] = true
			if not inLog[questID] then
				info = info or C_QuestLog.GetInfo(index)
				inLog[questID] = true
				repeatable[questID] = info and IsRepeatable(info, questID) or nil
				setChanged = true
			end
			local done = C_QuestLog.IsComplete(questID) and true or nil
			if complete[questID] ~= done then
				complete[questID] = done
				changed = true
			end
		end
	end
	for questID in pairs(inLog) do
		-- (not listed: maybe only under a closed header of the log; still there if the game says so)
		if not seenInLog[questID] and not (C_QuestLog.IsOnQuest and C_QuestLog.IsOnQuest(questID)) then
			inLog[questID] = nil
			complete[questID] = nil
			repeatable[questID] = nil
			setChanged = true
		end
	end
	logRead = true
	return changed or setChanged, setChanged
end

-- Profession names don't change in a session: looked up once.
local skillByName
local function SkillByName()
	if not skillByName then
		skillByName = {}
		for skillID, spellID in pairs(SKILL_SPELLS) do
			local name = C_Spell.GetSpellName(spellID)
			if name then skillByName[name] = skillID end
		end
	end
	return skillByName
end

-- Level, side and skills; clears what was worked out from them.
local function ReadPlayer()
	player.level = UnitLevel("player")
	local faction = UnitFactionGroup("player")
	player.side = faction == "Alliance" and 1 or faction == "Horde" and 2 or 0
	player.race = player.race or select(3, UnitRace("player"))
	player.class = player.class or select(3, UnitClass("player"))
	local range = GetQuestGreenRange and GetQuestGreenRange("player")
	if type(range) ~= "number" then
		local level = player.level
		range = level <= 5 and 5 or level <= 39 and (math.floor(level / 10) + 5) or (math.floor(level / 5) + 1)
	end
	player.green = range

	wipe(skills)
	if GetProfessions and GetProfessionInfo then
		for _, index in pairs({GetProfessions()}) do
			local _, _, rank, _, _, _, skillLine = GetProfessionInfo(index)
			if skillLine then
				skills[skillLine] = rank or 0
			end
		end
	end
	if GetNumSkillLines and GetSkillLineInfo then
		local byName = SkillByName()
		for index = 1, GetNumSkillLines() do
			local name, isHeader, _, rank = GetSkillLineInfo(index)
			local skillID = name and byName[name]
			if skillID and not isHeader then
				skills[skillID] = math.max(skills[skillID] or 0, rank or 0)
			end
		end
	end
	wipe(available)
	wipe(giverQuests)
	stale = false
end

-- Brings the state up to date before a collect.
local function Refresh()
	if not logRead then
		ReadLog()
		stale = true
	end
	if stale or UnitLevel("player") ~= player.level then
		ReadPlayer()
	end
end

local function HasBit(mask, bit)
	return math.floor(mask / 2 ^ (bit - 1)) % 2 == 1
end

local function Standing(factionID)
	local data = C_Reputation and C_Reputation.GetFactionDataByID and C_Reputation.GetFactionDataByID(factionID)
	return data and data.currentStanding
end

local function AllDone(list)
	for _, questID in ipairs(list) do
		if not IsDone(questID) then return false end
	end
	return true
end

local function AnyDone(list)
	for _, questID in ipairs(list) do
		if IsDone(questID) then return true end
	end
	return false
end

local function AnyTaken(list)
	for _, questID in ipairs(list) do
		if inLog[questID] or IsDone(questID) then return true end
	end
	return false
end

local function QuestLevel(quest)
	return quest[1] > 0 and quest[1] or player.level
end

-- Cheapest checks first; the "done" lookups are the costly ones.
local function IsAvailable(questID, quest, giverSide)
	if inLog[questID] or quest[2] > player.level then return false end
	if player.level - QuestLevel(quest) > player.green then return false end
	if quest[6] and player.level > quest[6] then return false end
	if player.side ~= 0 and ((quest[4] and quest[4] ~= player.side) or (giverSide and giverSide ~= player.side)) then return false end
	-- events and the like stay off the map; repeatables (in blue) by option
	if quest[5] and not (quest[5] == REPEATABLE and ns.db.repeatables) then return false end
	if quest[7] and player.race and not HasBit(quest[7], player.race) then return false end
	if quest[8] and player.class and not HasBit(quest[8], player.class) then return false end
	if IsDone(questID) then return false end
	if quest[9] and not AllDone(quest[9]) then return false end
	if quest[10] and not AnyDone(quest[10]) then return false end
	if quest[11] and AnyTaken(quest[11]) then return false end
	if quest[12] and (inLog[quest[12]] or IsDone(quest[12])) then return false end
	if quest[13] and (skills[quest[13][1]] or -1) < quest[13][2] then return false end
	if quest[14] and (Standing(quest[14][1]) or -math.huge) < quest[14][2] then return false end
	if quest[15] and (Standing(quest[15][1]) or -math.huge) >= quest[15][2] then return false end
	if quest[16] and IsPlayerSpell(math.abs(quest[16])) ~= (quest[16] > 0) then return false end
	if quest[17] and not inLog[quest[17]] then return false end
	return true
end

local function AvailableQuests(giver)
	local cached = giverQuests[giver]
	if cached ~= nil then
		return cached or nil
	end
	local quests
	for _, questID in ipairs(giver[3]) do
		local quest = INFO[questID]
		local key = questID * 4 + (giver[4] or 0)
		local ok = available[key]
		if ok == nil then
			ok = quest ~= nil and IsAvailable(questID, quest, giver[4])
			available[key] = ok
		end
		if ok then
			quests = quests or {}
			quests[#quests + 1] = questID
		end
	end
	giverQuests[giver] = quests or false
	return quests
end

local function TurnIns(giver, shownByGame)
	if not giver[5] then return end
	local quests
	for _, questID in ipairs(giver[5]) do
		if complete[questID] and not shownByGame[questID] then
			quests = quests or {}
			quests[#quests + 1] = questID
		end
	end
	return quests
end

-- Whether every quest of the list comes back (the pin is then blue): known from the log
-- for quests in it, from the data for quests to take.
local function AllRepeatable(list)
	for _, questID in ipairs(list) do
		if not repeatable[questID] then
			local quest = INFO[questID]
			if inLog[questID] or not (quest and quest[5] == REPEATABLE) then return false end
		end
	end
	return true
end

-- Option or data changed: availability is read again.
function Quests:Reset()
	stale = true
	wipe(available)
	wipe(giverQuests)
	Pins:MarkDirty(Quests)
end

-- Quests in the log, not complete yet, that this giver takes back.
local function Pending(giver)
	if not giver[5] then return end
	local quests
	for _, questID in ipairs(giver[5]) do
		if inLog[questID] and not complete[questID] then
			quests = quests or {}
			quests[#quests + 1] = questID
		end
	end
	return quests
end


--[[ Provider ]]--

local sources = {} -- mapID -> {{sourceMapID, left, right, top, bottom}, ...}

local function Sources(mapID)
	local list = sources[mapID]
	if list then return list end
	list = {}
	if GIVERS[mapID] then
		list[1] = {mapID, 0, 1, 0, 1}
	end
	for _, child in ipairs(C_Map.GetMapChildrenInfo(mapID, nil, true) or {}) do
		local rect = GIVERS[child.mapID] and ns.ChildRect(child.mapID, mapID)
		if rect then
			list[#list + 1] = {child.mapID, rect[1], rect[2], rect[3], rect[4]}
		end
	end
	sources[mapID] = list
	return list
end

-- Completed quests whose turn-in the game itself already marks on this map.
local shown = {}
local function ShownByGame(mapID)
	wipe(shown)
	local quests = ns.QuestAreas.QuestsOn(mapID)
	if quests then
		for _, quest in ipairs(quests) do
			if quest.questID then
				shown[quest.questID] = true
			end
		end
	end
	return shown
end

local byPass = {{}, {}, {}} -- givers found, by the order they are added in (reused)

-- context.neighbor: a zone beside yours on the minimap (Minimap/Pins.lua). The game marks the
-- turn-ins of your zone only (its data is held there): all of the neighbor's are ours to show, and
-- reading what it marks there would point its data at the neighbor and back.
local NONE = {}
function Quests:Collect(mapID, info, add, context)
	if info.mapType < ZONE or not Load() then return end
	local list = Sources(mapID)
	if #list == 0 then return end
	Refresh()
	local shownByGame = ns.db.turnins and (context and context.neighbor and NONE or ShownByGame(mapID))
	local showPending = ns.db.turnins and ns.db.turninsPending

	-- each giver looked at once, then added in this order: turn-ins, quests to take, quests
	-- still in progress (a cluster takes the icon of its first entry)
	wipe(byPass[1])
	wipe(byPass[2])
	wipe(byPass[3])
	for _, source in ipairs(list) do
		local sourceID = source[1]
		for _, giver in ipairs(GIVERS[sourceID]) do
			local turnins = shownByGame and TurnIns(giver, shownByGame)
			local quests = ns.db.quests and AvailableQuests(giver)
			local pending = showPending and Pending(giver) -- (also listed in the tooltip of the others)
			local pass, icon
			if turnins then
				pass, icon = 1, AllRepeatable(turnins) and DAILY_TURNIN or TURNIN
			elseif quests then
				pass, icon = 2, AllRepeatable(quests) and DAILY or ICON
			elseif pending then
				pass, icon = 3, PENDING
			end
			if pass then
				local bucket = byPass[pass]
				bucket[#bucket + 1] = {source, giver, icon, quests, turnins, pending}
			end
		end
	end
	for pass = 1, 3 do
		for _, found in ipairs(byPass[pass]) do
			local source, giver, icon = found[1], found[2], found[3]
			local sourceID, left, right, top, bottom = source[1], source[2], source[3], source[4], source[5]
			for _, coord in ipairs(giver[2]) do
				local localX, localY = math.floor(coord / 1000) / 1000, (coord % 1000) / 1000
				local x, y = left + localX * (right - left), top + localY * (bottom - top)
				-- a child map can reach past the shown one: only what falls on it (as MapUtils)
				if x >= 0 and x <= 1 and y >= 0 and y <= 1 then
					add({
						x = x, y = y,
						wmap = sourceID, wx = localX, wy = localY,
						icon = icon, ring = pass ~= 3,
						cluster = true, level = pass == 3 and 1 or 2, miniScale = 0.9,
						giver = giver, quests = found[4], turnins = found[5], pending = found[6],
					})
				end
			end
		end
	end
end

local function Title(questID)
	local title = C_QuestLog.GetTitleForQuestID(questID)
	if type(title) == "string" and title ~= "" and not ns.issecret(title) then
		return title
	end
	if C_QuestLog.RequestLoadQuestByID then
		C_QuestLog.RequestLoadQuestByID(questID) -- translated name next time
	end
	local quest = INFO[questID]
	return quest and quest[3] or tostring(questID)
end

-- For others (the dungeon map's quests): the name in the client's language, else the data's or
-- the ID; whether the character turned it in.
function Quests:Title(questID)
	return Title(questID)
end

function Quests:IsDone(questID)
	return IsDone(questID) and true or false
end

-- "[31] Title" in the color of its difficulty (as in the quest log): the level the log gives
-- (turn-ins and quests in progress are in it), else the quest data's.
local function TitleText(questID)
	local quest = INFO[questID]
	return ns.QuestTitleText(Title(questID), ns.LogQuestLevel(questID) or (quest and QuestLevel(quest)))
end

function Quests:Tooltip(_, list)
	local seen, shown, hidden = {}, 0, 0
	for _, entry in ipairs(list) do
		local giver = entry.giver
		if not seen[giver] then
			seen[giver] = true
			if shown >= TOOLTIP_GIVERS then
				hidden = hidden + 1
			else
				shown = shown + 1
				if shown > 1 then GameTooltip:AddLine(" ") end
				ns.TipLine(giver[1], "title")
				for _, questID in ipairs(entry.turnins or {}) do
					ns.TipLine(L.TURN_IN:format(TitleText(questID)), "success", true)
				end
				for _, questID in ipairs(entry.pending or {}) do
					ns.TipLine(L.IN_PROGRESS:format(TitleText(questID)), "textMuted", true)
				end
				for _, questID in ipairs(entry.quests or {}) do
					ns.TipLine(TitleText(questID), "text", true)
				end
			end
		end
	end
	if hidden > 0 then
		ns.TipLine(L.MORE_GIVERS:format(hidden), "textMuted")
	end
end

Pins:Register(Quests)

-- Kept by map (Pins:Remember) until the character's state changes (each Pins:MarkDirty(Quests) above
-- and below), told apart by the turn-ins the game marks there itself (left to it: ShownByGame): none
-- for a zone beside yours on the minimap, else by the quests the game shows on the map. Not kept
-- before the data is loaded, nor on a continent (nothing there).
local marks = {}
Pins:Remember(Quests, function(_, mapID, info, context)
	if not GIVERS or info.mapType < ZONE then return nil end
	if not ns.db.turnins then return "" end
	if context and context.neighbor then return "n" end
	wipe(marks)
	for _, quest in ipairs(ns.QuestAreas.QuestsOn(mapID) or NONE) do
		local questID = quest.questID
		if type(questID) == "number" and not ns.issecret(questID) then marks[#marks + 1] = questID end
	end
	return table.concat(marks, ",")
end)

-- The quest log changes often, in bursts (every objective, every loot): read once, LOG_SETTLE after
-- the first update of a burst (the later ones do not put it off). Only a change in what is in it, or
-- in what is complete, redraws, and only a change in what is in it reads availability again.
local LOG_SETTLE = 0.2
local logQueued = false

local function LogSettled()
	logQueued = false
	if not GIVERS or not logRead then return end
	local changed, setChanged = ReadLog()
	if setChanged then
		stale = true
	end
	if changed then
		Pins:MarkDirty(Quests)
	end
end

ns:RegisterEvent("QUEST_LOG_UPDATE", function()
	if logQueued or not GIVERS or not logRead then return end
	logQueued = true
	ns:Defer("questsLog", LogSettled, LOG_SETTLE)
end)

-- These change what can be taken: availability is read again.
local function Changed()
	if GIVERS then
		stale = true
		Pins:MarkDirty(Quests)
	end
end

ns:RegisterEvent("QUEST_TURNED_IN", function(_, questID)
	if type(questID) == "number" then
		turnedIn[questID] = true
		-- a repeatable (turn-ins, bounties) can be taken again at once: not done for long
		local quest = INFO and INFO[questID]
		if repeatable[questID] or (quest and quest[5] == REPEATABLE) then
			C_Timer.After(5, function()
				turnedIn[questID] = nil
				Changed()
			end)
		end
	end
	Changed()
end)
-- (LEARNED_SPELL_IN_SKILL_LINE is the newer name of LEARNED_SPELL_IN_TAB: both, the client has one)
for _, event in ipairs({"QUEST_ACCEPTED", "QUEST_REMOVED", "PLAYER_LEVEL_UP", "LEARNED_SPELL_IN_TAB",
	"LEARNED_SPELL_IN_SKILL_LINE"}) do
	ns:RegisterEvent(event, Changed)
end

-- Weapon skills go up every few hits and reputation with every kill in some zones, while only
-- a few quests depend on them: their effect is read at most once every 10 seconds.
local throttled = false
local function ChangedLater()
	if throttled then return end
	throttled = true
	C_Timer.After(10, function()
		throttled = false
		Changed()
	end)
end
ns:RegisterEvent("SKILL_LINES_CHANGED", ChangedLater)
ns:RegisterEvent("UPDATE_FACTION", ChangedLater)
