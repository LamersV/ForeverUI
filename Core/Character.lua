--[[
	ForeverUI - who is playing, and the key of each character's saved data

	On the WoW Forever server characters have surnames, but UnitName("player") gives only the
	first name. Data kept per character under the first name ("Name" or "Name-Realm") mixed up
	two characters with the same first name on one realm. The key is now the character's GUID
	("Player-<server>-<id>"), which never repeats and never changes.

	F.me = {guid, name (first name), realm, class (file name, "WARRIOR"), level}
		filled while the files load when the game already answers, again when the saved data
		opens (ADDON_LOADED) and at PLAYER_LOGIN; level follows PLAYER_LEVEL_UP.
	F.saved.characters[guid] = {name, realm, class, level, seen = time(), legacy = {realm, name}}
		the directory of every character that logged in with this version: how a GUID key is
		shown as a name in lists and tooltips. legacy: the old name whose data it adopted.
	F.saved.legacyClaims[realm][name] = guid
		who adopted the data of an old name: from then on that name's leftovers (in tables read
		later, or by parts that were turned off) go to that character and to no other.

	Helpers:
		F:CharKey()            this character's key: the GUID, or nil while the game does not give
		                       it. There is no placeholder key: nothing is saved without the GUID.
		F:LegacyCharKeys()     the old keys of this character: "Name-Realm", "Name".
		F:AdoptCharData(tbl, ...)
		                       entry, key: this character's entry in tbl (key -> entry) and the key
		                       it is under. From PLAYER_LOGIN on, when the GUID key is empty, the
		                       first old key among ... (all of F:LegacyCharKeys() when none is
		                       given) that belongs to this character is MOVED to the GUID key.
		                       Never overwrites: when both exist, the GUID one is used and the old
		                       one stays where it is, untouched. Before PLAYER_LOGIN nothing moves.
		F:CharData(tbl[, make])
		                       entry, key: the same, and an entry is created (make() or {}) when
		                       there is none. nil before PLAYER_LOGIN or without a GUID: the caller
		                       then keeps a table of the session, saved nowhere.
		F:CharName(key)        name, class (or nil), isLegacy for a key: GUID -> the directory's
		                       name; "Name-Realm" -> Name; "Name" -> itself.
		F:ForgetChar(guid)     another character's data out of the account's (Profiles > Characters)
		F:OnForgetChar(fn)     fn(guid) -> count, run first: a part's records that name the
		                       character in a field (a dungeon run) go with it

	Whose is an old entry (decided once, at PLAYER_LOGIN, before any part reads its data):
	  * an entry that names its GUID (entry.guid) is its owner's, whatever else says;
	  * an entry of another class (entry.class) is not this character's;
	  * otherwise the old name decides: a claim (legacyClaims) gives it to the GUID that claimed
	    it; without a claim, the bags' snapshot under the old name (hub.realms[realm][Name], the
	    last one written by the old versions) must be of this class and, when its money is not
	    this character's money, have most of this character's equipped items. Without a snapshot
	    the first of two characters with that name to log in takes the old data.
	What is not this character's stays where it is (shown under the old name until its owner
	logs in). Nothing is deleted.

	Secret values: UnitGUID/UnitName may come back secret in some contexts; a secret value is
	never stored or used as a key (it is treated as "not known yet").
--]]

local _, F = ...

local type, select, pairs, tonumber = type, select, pairs, tonumber

local me = {}
F.me = me

local loggedIn, ready -- PLAYER_LOGIN came; the verdict on the old keys is known
local legacyMine -- the old name's entries (without an owner of their own) are this character's

local Readable = F.Readable -- (value when it can be read, else nil)

local function IsGuid(key)
	return type(key) == "string" and key:find("^Player%-") ~= nil
end

-- Reads what the game knows about the player now; unknown parts are kept as they were.
local function Refresh()
	local guid = Readable(UnitGUID("player"))
	if type(guid) == "string" and IsGuid(guid) then me.guid = guid end
	local name = Readable(UnitName("player"))
	if type(name) == "string" and name ~= "" and name ~= UNKNOWNOBJECT then me.name = name end
	local realm = Readable(GetRealmName())
	if type(realm) == "string" and realm ~= "" then me.realm = realm end
	local class = Readable(select(2, UnitClass("player")))
	if type(class) == "string" and class ~= "" then me.class = class end
	local level = Readable(UnitLevel("player"))
	if type(level) == "number" and level > 0 then me.level = level end
end

local function Directory()
	local saved = F.saved
	if not saved then return end
	if type(saved.characters) ~= "table" then saved.characters = {} end
	return saved.characters
end

-- This character's line in the directory (only with a GUID and the saved data open).
local function Record()
	local directory = Directory()
	if not (directory and me.guid) then return end
	local entry = directory[me.guid]
	if type(entry) ~= "table" then
		entry = {}
		directory[me.guid] = entry
	end
	entry.name = me.name or entry.name
	entry.realm = me.realm or entry.realm
	entry.class = me.class or entry.class
	entry.level = me.level or entry.level
	entry.seen = time()
	return entry
end

-- The claims of this realm: old name -> the GUID that adopted its data.
local function Claims()
	local saved = F.saved
	if not (saved and me.realm) then return end
	if type(saved.legacyClaims) ~= "table" then saved.legacyClaims = {} end
	local realm = saved.legacyClaims[me.realm]
	if type(realm) ~= "table" then
		realm = {}
		saved.legacyClaims[me.realm] = realm
	end
	return realm
end

local function Claim()
	local claims = Claims()
	if not (claims and me.name and me.guid) then return end
	if claims[me.name] == nil then
		claims[me.name] = me.guid
	end
	local entry = Record()
	if entry then
		entry.legacy = {realm = me.realm, name = me.name}
	end
end


--[[ Whose are the old entries ]]--

local function ItemID(link)
	return type(link) == "string" and tonumber(link:match("item:(%d+)")) or nil
end

-- How many equipped items the snapshot lists, and how many of them this character wears now.
local function SameEquipment(old)
	local listed, same = 0, 0
	if type(old.equip) ~= "table" then return listed, same end
	for slot, link in pairs(old.equip) do
		local id = type(slot) == "number" and ItemID(link)
		if id then
			listed = listed + 1
			if ItemID(Readable(GetInventoryItemLink("player", slot))) == id then
				same = same + 1
			end
		end
	end
	return listed, same
end

-- The verdict on the old name (see the header). Runs at PLAYER_LOGIN: money and equipment are known.
local function Decide()
	if not (me.guid and me.name and me.realm) then return false end
	local claims = Claims()
	local claim = claims and claims[me.name]
	if claim ~= nil then return claim == me.guid end

	local hub = F.saved and F.saved.hub
	local realms = type(hub) == "table" and hub.realms
	local chars = type(realms) == "table" and realms[me.realm]
	local old = type(chars) == "table" and chars[me.name]
	if type(old) ~= "table" then return true end
	if type(old.guid) == "string" then return old.guid == me.guid end
	if type(old.class) == "string" and me.class and old.class ~= me.class then return false end

	-- same class: the snapshot must look like this character (twins of one class)
	local money = Readable(GetMoney())
	if type(old.money) ~= "number" or type(money) ~= "number" or old.money == money then return true end
	local listed, same = SameEquipment(old)
	return listed > 0 and same * 2 >= listed
end

local function EnsureReady()
	if ready then return true end
	if not (loggedIn and F.saved) then return false end
	Refresh()
	if not me.guid then return false end
	legacyMine = Decide()
	ready = true
	Record()
	return true
end

-- true: this character's; false: another's; nil: the entry does not say.
local function Owner(entry)
	if type(entry) ~= "table" then return nil end
	if type(entry.guid) == "string" then return entry.guid == me.guid end
	if type(entry.class) == "string" and me.class and entry.class ~= me.class then return false end
	return nil
end


--[[ Events ]]--

Refresh()

-- after Core/Data.lua opened the saved data (its handler was registered first)
F:OnLoad(function()
	Refresh()
	Record()
end)

-- (registered before every part's: the verdict is known when their OnLogin runs)
F:RegisterEventOnce("PLAYER_LOGIN", function()
	loggedIn = true
	Refresh()
	Record()
	EnsureReady()
end)

F:RegisterEvent("PLAYER_LEVEL_UP", function(_, level)
	level = Readable(level)
	if type(level) == "number" and level > 0 then
		me.level = level
	else
		Refresh()
	end
	Record()
end)


--[[ Keys ]]--

function F:CharKey()
	if not me.guid then Refresh() end
	return me.guid
end

function F:LegacyCharKeys()
	if not (me.name and me.realm) then Refresh() end
	if not me.name then return end
	if not me.realm then return me.name end
	return me.name .. "-" .. me.realm, me.name
end

local function Adopt(tbl, key, ...)
	for i = 1, select("#", ...) do
		local old = select(i, ...)
		if old ~= nil and old ~= key then
			local entry = tbl[old]
			local owner = Owner(entry)
			if entry ~= nil and (owner == true or (owner == nil and legacyMine)) then
				tbl[key] = entry
				tbl[old] = nil
				Claim()
				return entry
			end
		end
	end
end

function F:AdoptCharData(tbl, ...)
	if type(tbl) ~= "table" then return end
	local key = F:CharKey()
	if key == nil then return end
	local current = tbl[key]
	if current ~= nil or not EnsureReady() then return current, key end
	if select("#", ...) > 0 then
		return Adopt(tbl, key, ...), key
	end
	return Adopt(tbl, key, F:LegacyCharKeys()), key
end

function F:CharData(tbl, make)
	if type(tbl) ~= "table" or not EnsureReady() then return end
	local entry, key = F:AdoptCharData(tbl)
	if key == nil then return end
	if entry == nil then
		entry = make and make() or {}
		tbl[key] = entry
	elseif type(entry) ~= "table" then
		return -- not ours to replace
	end
	return entry, key
end

-- name, class (nil when not known), isLegacy (an old key, not a GUID)
function F:CharName(key)
	if type(key) ~= "string" then return "?", nil, false end
	if IsGuid(key) then
		local directory = Directory()
		local entry = directory and directory[key]
		if type(entry) == "table" and type(entry.name) == "string" then
			return entry.name, entry.class, false
		end
		-- not in the directory (logged in before it existed): the game may know the GUID
		if GetPlayerInfoByGUID then
			local ok, _, class, _, _, _, name = pcall(GetPlayerInfoByGUID, key)
			name, class = Readable(name), Readable(class)
			if ok and type(name) == "string" and name ~= "" then
				return name, type(class) == "string" and class or nil, false
			end
		end
		return key, nil, false
	end
	return key:match("^([^%-]+)%-.") or key, nil, true
end


--[[ Forgetting a character ]]--

-- The characters of the directory besides this one, newest seen first: {guid, name, realm,
-- class, level, seen}.
function F:OtherChars()
	local list = {}
	for guid, entry in pairs(Directory() or {}) do
		if guid ~= me.guid and type(entry) == "table" then
			list[#list + 1] = {guid = guid, name = entry.name or guid, realm = entry.realm, class = entry.class,
				level = entry.level, seen = entry.seen}
		end
	end
	table.sort(list, function(a, b) return (a.seen or 0) > (b.seen or 0) end)
	return list
end

-- Every key equal to the GUID and every value equal to it, at any depth down to 6 levels, taken
-- out of the account's saved data: the bags, bank, gold, chat history and tabs, restock,
-- professions, reminders and the directory key a character by its GUID (the whole entry goes),
-- and a claim of legacyClaims names it as a value. A record that only names the character in one
-- of its fields would lose just that field: the part that keeps such records takes them out first
-- (F:OnForgetChar; the dungeon history's runs, Map/DungeonRun.lua). Returns how many went.
local function Purge(tbl, guid, depth, seen)
	if depth > 6 or seen[tbl] then return 0 end
	seen[tbl] = true
	local count = 0
	if tbl[guid] ~= nil then
		tbl[guid] = nil
		count = count + 1
	end
	for key, value in pairs(tbl) do
		if value == guid then
			tbl[key] = nil
			count = count + 1
		elseif type(value) == "table" then
			count = count + Purge(value, guid, depth + 1, seen)
		end
	end
	return count
end

-- fn(guid) -> how many records went: run by F:ForgetChar before the purge, for the records that
-- name a character in a field (not under its key)
local forgetters = {}
function F:OnForgetChar(fn)
	forgetters[#forgetters + 1] = fn
end

-- Never this character. Returns how many records went.
function F:ForgetChar(guid)
	if not (IsGuid(guid) and guid ~= me.guid and F.saved) then return 0 end
	local count = 0
	for _, fn in ipairs(forgetters) do
		local gone = F.Call(fn, guid)
		if type(gone) == "number" then count = count + gone end
	end
	return count + Purge(F.saved, guid, 1, {})
end
