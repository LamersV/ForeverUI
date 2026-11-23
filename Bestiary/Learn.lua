--[[
	ForeverUI - Bestiary: what the combat log teaches about each NPC

	From the players' side (any player or player's pet hitting an NPC):
	  * per magic school: hits, how much was resisted (partial resists), full resists, immunities
	  * per control category (Rules.lua): how often it took (the debuff landed) and how often the
	    NPC was immune (a pure control spell missed as IMMUNE). A pure control spell's IMMUNE is
	    the NPC's immunity to that control, never to the spell's school (Hammer of Justice is Holy)
	From the NPC's side: its spells (casts and the biggest hit of each), its melee, its kills.

	Saved in the NPC's entry (Core.lua): sch[bit] = {h hits, tot amount + resisted, rs resisted,
	fr full resists, im immune}, cc[category] = {ok, no}, sp[spellID] = {n casts, m biggest hit},
	mh / ms / mn (melee: biggest, sum, count), k (kills). Only NPCs already in the bestiary, or a
	hostile / neutral one the players fight (made from the log's name). Nothing while the option is
	off, and nothing from a secret value (dungeons).
--]]

local _, F = ...
local ns = F.Bestiary
local Rules = ns.Rules

local Learn = {}
ns.Learn = Learn

local type, band = type, bit.band
local IsSecret, ReadableNumber = F.IsSecret, F.ReadableNumber
local GetLogInfo = CombatLogGetCurrentEventInfo

-- the combat log's unit flags (COMBATLOG_OBJECT_CONTROL_PLAYER, COMBATLOG_OBJECT_REACTION_FRIENDLY)
local CONTROL_PLAYER = 0x100
local REACTION_FRIENDLY = 0x10
local MAX_SPELLS = 24 -- spells kept per NPC

local DAMAGE = {SPELL_DAMAGE = true, SPELL_PERIODIC_DAMAGE = true, RANGE_DAMAGE = true, DAMAGE_SHIELD = true}
local MISSED = {SPELL_MISSED = true, SPELL_PERIODIC_MISSED = true, RANGE_MISSED = true}

local engaged = {} -- GUID of an NPC the players hit this session -> true (its death counts)


--[[ The entry ]]--

-- The entry of the NPC behind a GUID: the bestiary's, or a new one for a hostile or neutral NPC
-- the players fight (make: a fight event; a cast alone never adds one).
local function EntryOf(guid, name, flags, make)
	local id = ns.NpcID(guid)
	if not id or not ns.npcs then return nil end
	local entry = ns.npcs[id]
	if entry or not make then return entry, id end
	if type(name) ~= "string" or IsSecret(name) or name == "" then return nil end
	if type(flags) == "number" and band(flags, REACTION_FRIENDLY) ~= 0 and not ns.db.friendly then return nil end
	return ns.Entry(id, name), id
end

local function Sub(entry, key)
	local t = entry[key]
	if not t then
		t = {}
		entry[key] = t
	end
	return t
end

local function School(entry, bitValue)
	local schools = Sub(entry, "sch")
	local s = schools[bitValue]
	if not s then
		s = {h = 0, tot = 0, rs = 0, fr = 0, im = 0}
		schools[bitValue] = s
	end
	return s
end

-- each school of a school mask (Frostfire is Fire and Frost)
local function EachSchool(mask, func)
	if type(mask) ~= "number" then return end
	for _, bitValue in ipairs(Rules.schools) do
		if band(mask, bitValue) ~= 0 then func(bitValue) end
	end
end


--[[ The players hit the NPC ]]--

local function Hit(entry, mask, amount, resisted)
	amount = ReadableNumber(amount)
	if not amount then return end
	resisted = ReadableNumber(resisted) or 0
	EachSchool(ReadableNumber(mask), function(bitValue)
		local s = School(entry, bitValue)
		s.h = s.h + 1
		s.tot = s.tot + amount + resisted
		s.rs = s.rs + resisted
	end)
end

local function Control(entry, name, took)
	if type(name) ~= "string" or IsSecret(name) then return false end
	local category, pure = Rules.Control(name)
	if not category or (not took and not pure) then return category ~= nil end
	local cc = Sub(entry, "cc")
	local c = cc[category]
	if not c then
		c = {ok = 0, no = 0}
		cc[category] = c
	end
	if took then c.ok = c.ok + 1 else c.no = c.no + 1 end
	return true
end

local function Miss(entry, mask, missType, amount, spellName)
	if missType == "IMMUNE" then
		-- a pure control spell's immunity is to the control, not to its school
		if type(spellName) == "string" and not IsSecret(spellName) then
			local _, pure = Rules.Control(spellName)
			if pure then
				Control(entry, spellName, false)
				return
			end
		end
		EachSchool(ReadableNumber(mask), function(bitValue)
			local s = School(entry, bitValue)
			s.im = s.im + 1
		end)
	elseif missType == "RESIST" then
		amount = ReadableNumber(amount)
		EachSchool(ReadableNumber(mask), function(bitValue)
			local s = School(entry, bitValue)
			s.h = s.h + 1
			s.fr = s.fr + 1
			if amount and amount > 0 then
				s.tot = s.tot + amount
				s.rs = s.rs + amount
			end
		end)
	end
end


--[[ The NPC acts ]]--

local function Spell(entry, spellID)
	spellID = ReadableNumber(spellID)
	if not spellID then return nil end
	local spells = Sub(entry, "sp")
	local s = spells[spellID]
	if not s then
		local count = 0
		for _ in pairs(spells) do count = count + 1 end
		if count >= MAX_SPELLS then return nil end
		s = {n = 0, m = 0}
		spells[spellID] = s
	end
	return s
end

local function Dealt(entry, spellID, amount)
	amount = ReadableNumber(amount)
	if not amount then return end
	if spellID then
		local s = Spell(entry, spellID)
		if s and amount > s.m then s.m = amount end
	else
		entry.mh = math.max(entry.mh or 0, amount)
		entry.ms = (entry.ms or 0) + amount
		entry.mn = (entry.mn or 0) + 1
	end
	if amount > (entry.big or 0) then
		entry.big, entry.bigS = amount, spellID or 0
	end
	entry.ds = (entry.ds or 0) + amount
	entry.dn = (entry.dn or 0) + 1
end


--[[ The log ]]--

local function OnLog()
	local _, sub, _, src, srcName, srcFlags, _, dst, dstName, dstFlags, _, a1, a2, a3, a4, _, a6, a7 = GetLogInfo()
	if type(sub) ~= "string" or IsSecret(sub) or IsSecret(src) or IsSecret(dst)
		or IsSecret(srcFlags) or IsSecret(dstFlags) then
		return
	end

	if sub == "UNIT_DIED" then
		if dst and engaged[dst] then
			engaged[dst] = nil
			local entry, id = EntryOf(dst)
			if entry then
				entry.k = (entry.k or 0) + 1
				ns:Fire("Learned", id)
			end
		end
		return
	end

	local fromPlayers = type(srcFlags) == "number" and band(srcFlags, CONTROL_PLAYER) ~= 0
	local toPlayers = type(dstFlags) == "number" and band(dstFlags, CONTROL_PLAYER) ~= 0

	if fromPlayers and not toPlayers then
		local entry, id
		if sub == "SWING_DAMAGE" then
			entry, id = EntryOf(dst, dstName, dstFlags, true)
			if entry then Hit(entry, a3 or 1, a1, a4) end
		elseif DAMAGE[sub] then
			entry, id = EntryOf(dst, dstName, dstFlags, true)
			if entry then Hit(entry, a6 or a3, a4, a7) end
		elseif sub == "SWING_MISSED" then
			entry, id = EntryOf(dst, dstName, dstFlags, true)
			if entry then Miss(entry, 1, a1, a3) end
		elseif MISSED[sub] then
			entry, id = EntryOf(dst, dstName, dstFlags, true)
			if entry then Miss(entry, a3, a4, a6, a2) end
		elseif sub == "SPELL_AURA_APPLIED" and a4 == "DEBUFF" then
			entry, id = EntryOf(dst)
			if entry and not Control(entry, a2, true) then entry = nil end
		end
		if entry then
			engaged[dst] = true
			ns:Fire("Learned", id)
		end
	elseif not fromPlayers then
		local entry, id
		if sub == "SPELL_CAST_SUCCESS" then
			entry, id = EntryOf(src)
			local s = entry and Spell(entry, a1)
			if s then s.n = s.n + 1 end
		elseif toPlayers and sub == "SWING_DAMAGE" then
			entry, id = EntryOf(src, srcName, srcFlags, true)
			if entry then Dealt(entry, nil, a1) end
		elseif toPlayers and DAMAGE[sub] then
			entry, id = EntryOf(src, srcName, srcFlags, true)
			if entry then Dealt(entry, a1, a4) end
		end
		if entry then ns:Fire("Learned", id) end
	end
end

local listening = false

-- the log read while the option is on
function Learn.Apply()
	local on = ns.db and ns.db.learn and GetLogInfo ~= nil
	if on == listening then return end
	listening = on and true or false
	if listening then
		ns:RegisterEvent("COMBAT_LOG_EVENT_UNFILTERED", OnLog)
	else
		ns:UnregisterEvent("COMBAT_LOG_EVENT_UNFILTERED", OnLog)
	end
end

ns:On("Loaded", Learn.Apply)
