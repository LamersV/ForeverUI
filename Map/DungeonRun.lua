--[[
	ForeverMap: the dungeon run. What this character's group has done in the dungeon it is in: the
	time, the bosses and rares defeated, the enemies killed (and on which floor), the deaths, the
	experience from mobs and the loot's worth. Read by the dungeon tracker (DungeonTracker.lua) and
	the map of the dungeon (DungeonMap.lua): one run for both.

	Inside a dungeon this client hides who died (secret GUIDs) and sends no "dies" chat lines, and
	addons get no combat log. What it does give, and what this counts from:
	  * PARTY_KILL: the group landed a killing blow. One enemy killed, unless (a moment later) a
	    critter lies dead among the group's targets, or the GUID can be read and is a boss's or a
	    rare's (Data\DungeonMaps.lua: id = NPC ID);
	  * ENCOUNTER_END (and BOSS_KILL): a boss defeated, by its encounter ID or name. Its own killing
	    blow, counted a moment before or after, is taken back off the enemies;
	  * the units in sight (target, mouseover, the group's targets, nameplates): a rare seen, or a
	    boss or rare lying dead, by the NPC ID in their GUID when it can be read;
	  * the experience gained (PLAYER_XP_UPDATE) less the quests' (QUEST_TURNED_IN), the money
	    looted (PLAYER_MONEY, not at a vendor, the mail or a trade, less the quests') and the
	    vendor price of the items looted (CHAT_MSG_LOOT);
	  * the group's deaths, looked at once a second while inside.
	Nothing here can say where an enemy died (no position inside an instance): the kills are kept
	by the sub-zone you are in, which the dungeon's map turns into its floors.

	A run is one visit: leaving and coming back within RESUME_OPEN (RESUME_DONE once every boss
	is down) carries on the same run; later, another dungeon, "<dungeon> has been reset." or the
	tracker's Reset start a new one. Kept per character (ns.char.dungeonRun), so a /reload inside
	picks it up. The enemies a full run kills are learned per account (ns.db.dungeonTrash), so
	the next run shows how far along it is.

	History (ns.db.dungeonHistory, per account, newest first, HISTORY_MAX kept): a line per run
	that ended, written when the run is left (out of the dungeon), done (the last boss), replaced
	by another or reset; a run carried on (back inside in time) takes its own line's place. Read
	by the tracker (the best time, the history window) and the dungeon entrances' pins. A
	character forgotten in Profiles > Characters takes its runs with it (F:OnForgetChar).
--]]

local _, F = ...
local ns = F.Map

local Run = {}
ns.DungeonRun = Run

-- (shared with the dungeon's map, DungeonMap.lua)
F.AddStrings({
	RUN_FLOOR_KILLS = "%d killed here",
	RUN_SUMMARY_BOSSES = "bosses %d/%d",
	RUN_SUMMARY_KILLS = "%d enemies",
	RUN_SUMMARY_KILLS_OF = "enemies %d/%d",
}, {
	RUN_FLOOR_KILLS = "%d mortos aqui",
	RUN_SUMMARY_BOSSES = "chefes %d/%d",
	RUN_SUMMARY_KILLS = "%d inimigos",
	RUN_SUMMARY_KILLS_OF = "inimigos %d/%d",
})

local RESUME_OPEN = 90 * 60 -- back inside within this: the same run
local RESUME_DONE = 20 * 60 -- ...once every boss is down
local MERGE = 3 -- seconds: a boss's killing blow and its ENCOUNTER_END, the same death
local CRITTER_WAIT = 0.3 -- seconds after a kill: its corpse is dead by then among the targets
local LOOT_TRIES = 3 -- an item's price asked again (not cached yet) this many times, a second apart

local issecret = ns.issecret
local Number = F.ReadableNumber

local here -- the dungeon you are in: {key, data, name}
local index = {} -- key -> {[npcID] = {boss, rare}}
local recentKill -- the last enemy counted: {at, sub}, until a boss's death takes it back
local recentBoss -- GetTime() of the last boss down, until its killing blow comes
local lastXP, lastMax, lastLevel, lastMoney
local busy = {} -- a vendor, the mail or a trade open: money that is not loot
local groupDead = {} -- unit -> dead at the last look
local ticker

local function Plain(v)
	if issecret(v) then return nil end
	return v
end

local function Changed()
	ns:Fire("DungeonRunChanged")
end


--[[ The dungeon you are in ]]--

-- Its key in DungeonMaps (its map ID, or a name for one with no known ID), its data, its name.
function Run:Current()
	if not (IsInInstance and IsInInstance()) then return end
	local name, kind, _, _, _, _, _, id = GetInstanceInfo()
	if issecret(kind) or issecret(id) or (kind ~= "party" and kind ~= "raid") then return end
	if issecret(name) then name = nil end
	local data = ns.DungeonMaps[id]
	if data then return id, data, name end
	for key, d in pairs(ns.DungeonMaps) do
		for _, known in ipairs(d.names or {}) do
			if known == name then return key, d, name end
		end
	end
	return id, nil, name
end

-- The NPC IDs of a dungeon's bosses and rares.
local function Index(key, data)
	if not data then return {} end
	local found = index[key]
	if found then return found end
	found = {}
	for _, boss in ipairs(data.bosses or {}) do
		if boss.id then found[boss.id] = {boss = boss} end
	end
	for _, rare in ipairs(data.rares or {}) do
		if rare.id then found[rare.id] = {rare = rare} end
	end
	-- (a one-of group's fighters: the one seen is the one the tracker shows)
	for _, slot in ipairs(Run:Slots(data)) do
		for _, boss in ipairs(slot.one and slot.members or {}) do
			if boss.id and found[boss.id] then found[boss.id].group = slot end
		end
	end
	index[key] = found
	return found
end

local function NpcOf(guid)
	guid = Plain(guid)
	if type(guid) ~= "string" then return end
	local kind, _, _, _, _, npc = strsplit("-", guid)
	if kind ~= "Creature" and kind ~= "Vehicle" then return end
	return tonumber(npc)
end

local function SubZone()
	return F.ReadableText(GetSubZoneText())
end


--[[ History ]]--

local HISTORY_MAX = 100

-- Not one faction's only (the journal's "fa": the Alliance's friend only the Horde kills), or yours.
local function Mine(entry)
	if not entry.fa then return true end
	local faction = Plain(UnitFactionGroup("player"))
	return not faction or entry.fa == faction
end

-- The bosses a run is done with: those with an encounter (the game's own bosses), else all. (The
-- others, as the Sunken Temple's altar trolls, are often left alone.)
local function Needed(bosses)
	local needed = {}
	for _, boss in ipairs(bosses) do
		if boss.e and Mine(boss) then needed[#needed + 1] = boss end
	end
	return #needed > 0 and needed or bosses
end

-- How many of the bosses a run counts (Needed: the tracker's, the map's and the history's) are
-- down, of how many.
function Run:BossCount(run, data)
	local needed = data and data.bosses and Needed(data.bosses) or {}
	local dead = 0
	for _, boss in ipairs(needed) do
		if run and run.dead and run.dead[boss.n] then dead = dead + 1 end
	end
	return dead, #needed
end


--[[ The tracker's portraits ]]--

local slotCache = {} -- data -> its slots

-- A dungeon's portraits (its data's panel: the journal's order; else its bosses), each a slot:
-- {n, pt, p, boss = its own entry, opt, fa} or a group as one {n, pt, p, boss (the Ring of Law's
-- encounter), one = down with any member (else with all), members, with = bosses ending it too}.
function Run:Slots(data)
	if not data then return {} end
	local slots = slotCache[data]
	if slots then return slots end
	local byName = {}
	for _, boss in ipairs(data.bosses or {}) do byName[boss.n] = boss end
	slots = {}
	for _, item in ipairs(data.panel or data.bosses or {}) do
		if type(item) == "table" and item.m then
			local slot = {n = item.n, pt = item.pt, p = item.p, boss = byName[item.n], one = item.one, members = {}, with = {}}
			for _, name in ipairs(item.m) do slot.members[#slot.members + 1] = byName[name] end
			for _, name in ipairs(item.with or {}) do slot.with[#slot.with + 1] = byName[name] end
			slots[#slots + 1] = slot
		else
			local boss = type(item) == "table" and item or byName[item]
			if boss then
				slots[#slots + 1] = {n = boss.n, pt = boss.pt, p = boss.p, boss = boss, opt = boss.opt, fa = boss.fa}
			end
		end
	end
	slotCache[data] = slots
	return slots
end

-- A slot down: itself (its encounter, or marked by hand), a boss ending it, or its members (any
-- of a one-of group, else all).
function Run:SlotDead(run, slot)
	local dead = run and run.dead
	if not dead then return false end
	if dead[slot.n] then return true end
	for _, boss in ipairs(slot.with or {}) do
		if dead[boss.n] then return true end
	end
	local members = slot.members
	if not members or #members == 0 then return false end
	local down = 0
	for _, boss in ipairs(members) do
		if dead[boss.n] then down = down + 1 end
	end
	if slot.one then return down > 0 end
	return down == #members
end

-- Whose portrait a slot shows: a one-of group's fighter once seen or dead (nil before); else its own.
function Run:SlotFace(run, slot)
	if not slot.one then return slot end
	local dead = run and run.dead or {}
	local pick = run and run.picks and run.picks[slot.n]
	for _, boss in ipairs(slot.members) do
		if dead[boss.n] then return boss end
	end
	for _, boss in ipairs(slot.members) do
		if boss.n == pick then return boss end
	end
end

-- The portraits of a run: the other faction's left out, the optional ones (opt) only once down.
function Run:Visible(run, data)
	local list = {}
	for _, slot in ipairs(self:Slots(data)) do
		if Mine(slot) and (not slot.opt or self:SlotDead(run, slot)) then list[#list + 1] = slot end
	end
	return list
end

-- The rares shown: not the journal's hidden ones (a quest event's), not the other faction's.
function Run:Rares(data)
	local list = {}
	for _, rare in ipairs(data and data.rares or {}) do
		if not rare.hide and Mine(rare) then list[#list + 1] = rare end
	end
	return list
end

local function DataOf(key)
	return ns.DungeonMaps[tonumber(key) or key] or ns.DungeonMaps[key]
end

-- A run into the history: {key, name, id (the run's), char, who, class, level, at (first written),
-- time (seconds), done, bosses (defeated of the needed ones), of, kills, deaths, xp (mobs'), loot}.
-- Its time ends with its last boss, else when it was left (run.left), else when it was last seen
-- in (run.at: a logout inside); current: the run you are in (its Reset), to now. A run written
-- again (left, then replaced by another or reset) keeps its line's place and first date.
local function Archive(run, current)
	if type(run) ~= "table" or not run.start then return end
	local data = DataOf(run.key)
	local needed = data and data.bosses and Needed(data.bosses) or {}
	local dead = 0
	if #needed > 0 then
		for _, boss in ipairs(needed) do
			if run.dead and run.dead[boss.n] then dead = dead + 1 end
		end
	else
		for _ in pairs(run.dead or {}) do dead = dead + 1 end
	end
	if (run.kills or 0) == 0 and dead == 0 then return end
	local money, items = Run:Loot(run)
	local stop = run.finish or (current and time()) or run.left or run.at or time()
	local entry = {key = run.key, name = run.name, id = run.id or run.start, char = F:CharKey(), who = F.me.name,
		class = F.me.class, level = F.me.level, at = time(), time = math.max(0, stop - run.start),
		done = run.finish and true or nil, bosses = dead, of = #needed, kills = run.kills or 0, deaths = run.deaths or 0,
		xp = Run:MobXP(run), loot = money + items}
	local list = ns.db.dungeonHistory
	for i = #list, 1, -1 do
		if type(list[i]) ~= "table" then table.remove(list, i) end
	end
	local place = 1
	for i = #list, 1, -1 do
		local old = list[i]
		if old.id == entry.id and old.key == entry.key and old.char == entry.char then
			entry.at, place = old.at or entry.at, i
			table.remove(list, i)
		end
	end
	table.insert(list, place, entry)
	for i = #list, HISTORY_MAX + 1, -1 do list[i] = nil end
	ns:Fire("DungeonHistoryChanged")
end

local function SameDungeon(entry, key, name)
	if key ~= nil and entry.key == tostring(key) then return true end
	return type(name) == "string" and type(entry.name) == "string" and entry.name:lower() == name:lower()
end

-- The runs of a dungeon (its key, or its name: an entrance's pin knows only that), newest first;
-- every run with neither.
function Run:History(key, name)
	local list = {}
	for _, entry in ipairs(ns.db.dungeonHistory) do
		if type(entry) == "table" and ((key == nil and name == nil) or SameDungeon(entry, key, name)) then
			list[#list + 1] = entry
		end
	end
	return list
end

-- A character forgotten (Profiles > Characters) takes its runs out of the history (each names
-- it in entry.char; the purge alone would leave them without an owner).
F:OnForgetChar(function(guid)
	local list = ns.db and ns.db.dungeonHistory
	if type(list) ~= "table" then return 0 end
	local gone = 0
	for i = #list, 1, -1 do
		if type(list[i]) == "table" and list[i].char == guid then
			table.remove(list, i)
			gone = gone + 1
		end
	end
	if gone > 0 then ns:Fire("DungeonHistoryChanged") end
	return gone
end)

-- The best done run of a dungeon (the shortest with every boss down), the last run and how many.
function Run:Summary(key, name)
	local runs = self:History(key, name)
	local best
	for _, entry in ipairs(runs) do
		if entry.done and (not best or entry.time < best.time) then best = entry end
	end
	return best, runs[1], #runs
end

-- Experience per hour of a run (0 for a run too short to tell).
function Run:XPPerHour(entry)
	local seconds = entry and entry.time or 0
	if seconds < 60 then return 0 end
	return math.floor((entry.xp or 0) * 3600 / seconds + 0.5)
end


--[[ The run ]]--

local function Fresh(run, key, now)
	if type(run) ~= "table" or run.key ~= tostring(key) then return false end
	return now - (run.at or 0) <= (run.finish and RESUME_DONE or RESUME_OPEN)
end

-- The run of the dungeon you are in, made or carried on.
local function Ensure()
	if not here then return end
	local now = time()
	local run = ns.char.dungeonRun
	if not Fresh(run, here.key, now) then
		Archive(run)
		run = {key = tostring(here.key), id = now}
		ns.char.dungeonRun = run
	end
	run.left = nil -- (back inside in time: the same run goes on)
	run.name = here.name or run.name
	run.dead = run.dead or {}
	run.rares = run.rares or {}
	run.floors = run.floors or {}
	run.kills = run.kills or 0
	run.deaths = run.deaths or 0
	run.xp, run.questXP = run.xp or 0, run.questXP or 0
	run.money, run.questMoney, run.loot = run.money or 0, run.questMoney or 0, run.loot or 0
	run.at = now
	return run
end

-- The run shown: the one of the dungeon you are in (nil outside one).
function Run:Get()
	if not here then return end
	local run = ns.char.dungeonRun
	if type(run) == "table" and run.key == tostring(here.key) then return run end
end

function Run:Here()
	if here then return here.key, here.data, here.name end
end

-- 8:05, 1:02:09
function Run:Clock(seconds)
	seconds = math.max(0, math.floor(seconds or 0))
	local h, m, sec = math.floor(seconds / 3600), math.floor(seconds % 3600 / 60), seconds % 60
	if h > 0 then return ("%d:%02d:%02d"):format(h, m, sec) end
	return ("%d:%02d"):format(m, sec)
end

function Run:Money(copper)
	return GetMoneyString(math.max(0, math.floor(copper or 0)), true)
end

function Run:Elapsed(run)
	if not (run and run.start) then return 0 end
	return math.max(0, (run.finish or time()) - run.start)
end

function Run:MobXP(run)
	return run and math.max(0, (run.xp or 0) - (run.questXP or 0)) or 0
end

-- The money looted (less the quests') and the vendor price of the items looted.
function Run:Loot(run)
	if not run then return 0, 0 end
	return math.max(0, (run.money or 0) - (run.questMoney or 0)), run.loot or 0
end

-- The enemies a full run of the dungeon killed (learned), or nil.
function Run:TrashTotal(key)
	local total = key and ns.db.dungeonTrash[tostring(key)]
	return type(total) == "number" and total > 0 and total or nil
end

-- The enemies killed on a sub-zone's floor: floorOf(sub) -> floor index.
function Run:FloorKills(run, floorOf)
	local byFloor = {}
	for sub, n in pairs(run and run.floors or {}) do
		local floor = floorOf(sub)
		if floor then byFloor[floor] = (byFloor[floor] or 0) + n end
	end
	return byFloor
end

local function Started(run)
	if not run.start then run.start = time() end
end

local function AllDown(run)
	local bosses = here and here.data and here.data.bosses
	if not bosses or #bosses == 0 then return false end
	for _, boss in ipairs(Needed(bosses)) do
		if not run.dead[boss.n] then return false end
	end
	return true
end

-- The enemies a done run killed: the dungeon's (at least), learned for the next runs.
local function Learn(run)
	local key = tostring(here.key)
	if run.finish and run.kills > (ns.db.dungeonTrash[key] or 0) then ns.db.dungeonTrash[key] = run.kills end
end

-- Every boss down: the time stops.
local function CheckDone(run)
	if run.finish or not AllDown(run) then return end
	run.finish = time()
	Learn(run)
	Archive(run)
end

function Run:IsDead(key, boss)
	local run = ns.char.dungeonRun
	return type(run) == "table" and run.key == tostring(key) and run.dead and run.dead[boss.n] and true or false
end

-- When the boss fell (seconds into the run), or nil.
function Run:DeadAt(run, boss)
	local at = run and run.dead and run.dead[boss.n]
	return type(at) == "number" and at or nil
end

-- Marked by hand (the map's right-click, the tracker's): no time of death, no enemies moved. A
-- tracker's group (a slot) unmarked takes its members with it.
function Run:SetDead(key, boss, dead)
	if not here or tostring(here.key) ~= tostring(key) then return end
	local run = Ensure()
	run.dead[boss.n] = dead and true or nil
	if not dead then
		for _, member in ipairs(boss.members or {}) do run.dead[member.n] = nil end
	end
	if dead then CheckDone(run) else run.finish = nil end
	Changed()
end

-- A boss down (its encounter ended, or seen dead).
local function BossDown(boss)
	local run = Ensure()
	if not run or run.dead[boss.n] then return end
	Started(run)
	run.dead[boss.n] = time() - run.start
	-- its killing blow, counted as an enemy a moment ago: taken back (else: when it comes)
	if recentKill and GetTime() - recentKill.at <= MERGE then
		run.kills = math.max(0, run.kills - 1)
		local sub = recentKill.sub
		if sub and run.floors[sub] then run.floors[sub] = math.max(0, run.floors[sub] - 1) end
		recentKill = nil
	else
		recentBoss = GetTime()
	end
	CheckDone(run)
	Changed()
end

local function RareSeen(rare, dead)
	local run = Ensure()
	if not run then return end
	local was = run.rares[rare.n]
	if was == "dead" or (was == "seen" and not dead) then return end
	run.rares[rare.n] = dead and "dead" or "seen"
	Changed()
end

-- A one-of group's fighter seen (the Ring of Law's): its portrait on the tracker.
local function Picked(slot, boss)
	local run = Ensure()
	if not run then return end
	run.picks = run.picks or {}
	if run.picks[slot.n] == boss.n then return end
	run.picks[slot.n] = boss.n
	Changed()
end

-- A unit in sight: a rare (seen, or dead), a one-of group's fighter, a boss lying dead.
local function Observe(unit)
	if not (here and UnitExists(unit)) then return end
	local npc = NpcOf(UnitGUID(unit))
	local known = npc and Index(here.key, here.data)[npc]
	if not known then return end
	local dead = F.Readable(UnitIsDead(unit), false) == true
	if known.rare then
		RareSeen(known.rare, dead)
		return
	end
	if known.group then Picked(known.group, known.boss) end
	if dead then BossDown(known.boss) end
end

local GROUP_TARGETS = {"target", "focus", "mouseover", "party1target", "party2target", "party3target", "party4target"}

local function ObserveAll()
	for _, unit in ipairs(GROUP_TARGETS) do
		Observe(unit)
	end
	if C_NamePlate and C_NamePlate.GetNamePlates then
		for _, plate in ipairs(C_NamePlate.GetNamePlates() or {}) do
			local unit = plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
			if unit then Observe(unit) end
		end
	end
end

-- A critter lying dead among the group's targets (level 1, or 100 health or less): the kill
-- that was just made, not an enemy.
local function DeadCritter()
	for _, unit in ipairs(GROUP_TARGETS) do
		if UnitExists(unit) and F.Readable(UnitIsDead(unit), false) == true then
			local level, health = Number(UnitLevel(unit)), Number(UnitHealthMax(unit))
			if level == 1 or (health and health <= 100) then return true end
		end
	end
	return false
end

local function CountKill()
	local run = Ensure()
	if not run then return end
	-- a boss's killing blow, its ENCOUNTER_END already in
	if recentBoss and GetTime() - recentBoss <= MERGE then
		recentBoss = nil
		return
	end
	Started(run)
	run.kills = run.kills + 1
	local sub = SubZone()
	if sub then run.floors[sub] = (run.floors[sub] or 0) + 1 end
	recentKill = {at = GetTime(), sub = sub}
	Learn(run) -- (the trash cleared after the last boss counts too)
	Changed()
end

local function OnPartyKill(_, _, target)
	if not here then return end
	local npc = NpcOf(target)
	C_Timer.After(CRITTER_WAIT, function()
		if not here then return end
		local known = npc and Index(here.key, here.data)[npc]
		if known and known.boss then
			BossDown(known.boss)
		elseif known and known.rare then
			RareSeen(known.rare, true)
		elseif npc or not DeadCritter() then
			CountKill()
		end
		ObserveAll()
	end)
end

-- A boss defeated: by its encounter ID (the same in every language), else its name.
local function OnEncounter(encounterID, encounterName, success)
	if not (here and here.data) then return end
	if issecret(encounterID) or issecret(success) or (success ~= 1 and success ~= true) then return end
	if issecret(encounterName) then encounterName = nil end
	for _, boss in ipairs(here.data.bosses or {}) do
		local match = encounterName and (boss.n == encounterName or boss.pt == encounterName)
		for _, id in ipairs(boss.e or {}) do
			if id == encounterID then match = true end
		end
		if match then
			BossDown(boss)
			return
		end
	end
end


--[[ Experience, money and loot ]]--

local function ReadXP()
	return Number(UnitXP("player")), Number(UnitXPMax("player")), Number(UnitLevel("player"))
end

local function OnXP(_, unit)
	if unit and unit ~= "player" then return end
	local xp, maxXP, level = ReadXP()
	if not (xp and maxXP and level) then return end
	-- (less than before on the same level: the new level is on its way; counted when it comes)
	if lastXP and level == lastLevel and xp < lastXP then return end
	if lastXP and here then
		local gain = level > lastLevel and (lastMax - lastXP + xp) or (xp - lastXP)
		local run = gain > 0 and Ensure()
		if run then
			run.xp = run.xp + gain
			Changed()
		end
	end
	lastXP, lastMax, lastLevel = xp, maxXP, level
end

local function OnQuestTurnedIn(_, _, xp, money)
	local run = here and Ensure()
	if not run then return end
	run.questXP = run.questXP + (Number(xp) or 0)
	run.questMoney = run.questMoney + (Number(money) or 0)
	Changed()
end

local function OnMoney()
	local money = Number(GetMoney())
	if not money then return end
	local gain = lastMoney and money - lastMoney or 0
	lastMoney = money
	if gain <= 0 or not here or next(busy) then return end
	local run = Ensure()
	run.money = run.money + gain
	Changed()
end

-- "You receive loot: %s." -> a Lua pattern catching the item (and the count).
local function Pattern(format)
	if type(format) ~= "string" then return end
	local pattern = format:gsub("([%(%)%.%%%+%-%*%?%[%]%^%$])", "%%%1")
	pattern = pattern:gsub("%%%%s", "(.+)"):gsub("%%%%d", "(%%d+)")
	return "^" .. pattern .. "$"
end

local lootPatterns

local function AddItemWorth(link, count, tries)
	local price = select(11, (C_Item and C_Item.GetItemInfo or GetItemInfo)(link))
	if price == nil then
		if tries < LOOT_TRIES then C_Timer.After(1, function() AddItemWorth(link, count, tries + 1) end) end
		return
	end
	local run = Number(price) and price > 0 and Run:Get()
	if not run then return end
	run.loot = run.loot + price * count
	Changed()
end

local function OnLootChat(_, text)
	text = F.ReadableText(text)
	if not (text and here) then return end
	if not lootPatterns then -- ("...: %sx%d." first: the other would take its "x3" for the item)
		lootPatterns = {}
		for _, format in ipairs({LOOT_ITEM_SELF_MULTIPLE or false, LOOT_ITEM_SELF or false}) do
			lootPatterns[#lootPatterns + 1] = Pattern(format or nil)
		end
	end
	for _, pattern in ipairs(lootPatterns) do
		local link, count = text:match(pattern)
		if link and link:find("|Hitem:") then
			AddItemWorth(link, tonumber(count) or 1, 0)
			return
		end
	end
end

local resetPattern

local function OnSystem(_, text)
	text = F.ReadableText(text)
	if not text or here then return end
	resetPattern = resetPattern or Pattern(INSTANCE_RESET_SUCCESS or "%s has been reset.")
	local name = resetPattern and text:match(resetPattern)
	local run = ns.char.dungeonRun
	if name and type(run) == "table" and run.name == name then
		Archive(run)
		ns.char.dungeonRun = nil
		Changed()
	end
end


--[[ The group's deaths ]]--

local seen = {} -- the members looked at this time (one table, wiped at each look)

local function LookAt(run, unit)
	if not UnitExists(unit) then return end
	local dead = F.Readable(UnitIsDeadOrGhost(unit), false) == true
	local guid = Plain(UnitGUID(unit)) or unit
	seen[guid] = true
	if dead and groupDead[guid] == false then
		run.deaths = run.deaths + 1
		Changed()
	end
	groupDead[guid] = dead
end

local function LookAtGroup()
	local run = Run:Get()
	if not run then return end
	wipe(seen)
	local count = GetNumGroupMembers and GetNumGroupMembers() or 0
	if IsInRaid and IsInRaid() then
		-- (you are one of the raid units: "player" too would count your death twice when the
		-- GUIDs are secret, the unit then the key)
		for i = 1, math.min(count, #ns.RAID_UNITS) do LookAt(run, ns.RAID_UNITS[i]) end
	else
		LookAt(run, "player")
		for i = 1, math.min(count - 1, #ns.PARTY_UNITS) do LookAt(run, ns.PARTY_UNITS[i]) end
	end
	for guid in pairs(groupDead) do
		if not seen[guid] then groupDead[guid] = nil end
	end
end


--[[ Entering and leaving ]]--

-- Listened to only inside (outside, the cities' mouse-overs and nameplates would wake this for
-- nothing): the kills, the units in sight, the loot and the money, whose base is taken again on
-- the way in. (The experience keeps its base everywhere: PLAYER_XP_UPDATE stays.)
local function OnTarget() Observe("target") end
local function OnMouseover() Observe("mouseover") end
local function OnPlate(_, unit) if here and unit then Observe(unit) end end
local INSIDE = {
	PARTY_KILL = OnPartyKill, PLAYER_TARGET_CHANGED = OnTarget, UPDATE_MOUSEOVER_UNIT = OnMouseover,
	NAME_PLATE_UNIT_ADDED = OnPlate, CHAT_MSG_LOOT = OnLootChat, PLAYER_MONEY = OnMoney,
}
local listening = false

local function Listen(on)
	if on == listening then return end
	listening = on
	if on then lastMoney = Number(GetMoney()) end
	for event, func in pairs(INSIDE) do
		if on then ns:RegisterEvent(event, func) else ns:UnregisterEvent(event, func) end
	end
end

local function Place()
	local key, data, name = Run:Current()
	local was = here
	here = key and {key = key, data = data, name = name} or nil
	Listen(here ~= nil)
	if here then
		Ensure()
		if not ticker then ticker = C_Timer.NewTicker(1, LookAtGroup) end
	else
		if ticker then ticker:Cancel() end
		ticker = nil
		wipe(groupDead)
		if was then -- (out of the dungeon: the run so far, until now)
			local run = ns.char.dungeonRun
			if type(run) == "table" then run.left = time() end
			Archive(run)
		end
	end
	if (was and was.key) ~= (here and here.key) then
		ns:Fire("DungeonRunPlace")
	end
	Changed()
end

-- The tracker's Reset: a new run of the dungeon you are in.
function Run:Reset()
	if not here then return end
	Archive(ns.char.dungeonRun, true)
	ns.char.dungeonRun = nil
	recentKill, recentBoss = nil, nil
	Ensure()
	Changed()
end

-- The tracker closed: hidden for this run (a new one shows it again).
function Run:SetHidden(hidden)
	local run = self:Get()
	if not run then return end
	run.hidden = hidden or nil
	Changed()
end

ns:On("Login", function()
	lastXP, lastMax, lastLevel = ReadXP()
	lastMoney = Number(GetMoney())
	ns:RegisterEvent("PLAYER_ENTERING_WORLD", Place)
	ns:RegisterEvent("ZONE_CHANGED_NEW_AREA", Place)
	ns:RegisterEvent("ENCOUNTER_END", function(_, id, name, _, _, success) OnEncounter(id, name, success) end)
	ns:RegisterEvent("BOSS_KILL", function(_, id, name) OnEncounter(id, name, 1) end)
	ns:RegisterEvent("PLAYER_XP_UPDATE", OnXP)
	ns:RegisterEvent("PLAYER_LEVEL_UP", function() C_Timer.After(0, function() OnXP() end) end)
	ns:RegisterEvent("QUEST_TURNED_IN", OnQuestTurnedIn)
	ns:RegisterEvent("CHAT_MSG_SYSTEM", OnSystem) -- (outside too: "<dungeon> has been reset.")
	for open, close in pairs({MERCHANT_SHOW = "MERCHANT_CLOSED", MAIL_SHOW = "MAIL_CLOSED", TRADE_SHOW = "TRADE_CLOSED"}) do
		ns:RegisterEvent(open, function() busy[open] = true end)
		ns:RegisterEvent(close, function() busy[open] = nil end)
	end
	Place()
end)
