--[[
	ForeverUI - saved data and the migration from the old addons

	ForeverUIDB (account) and ForeverUICharDB (character) hold one table per part:
		ForeverUIDB.hub / .map / .groups         settings and data shared by the account
		ForeverUICharDB.map / .groups            what belongs to one character
	plus .migrated: what was already brought over from the old addons.

	Migration: the game keeps an addon's saved data in a file named after its folder, so the
	old files (!ForeverHub.lua, ForeverMap.lua, ForeverGroups.lua, and each character's) are
	only read when an addon with that folder name loads. The old folders stay as "bridges":
	a TOC with LoadOnDemand and the old SavedVariables lines, without code. The first time a
	part has nothing brought over yet, its bridge is loaded, its tables are COPIED here, and
	the old tables are never touched (the old files stay as they were, as a backup). Each
	character's data comes over on that character's first login. A part that already has its
	own data here (it ran while its bridge was missing, then the bridge came back) keeps it:
	nothing is copied over it, and the login says so.
--]]

local _, F = ...
local L = F.L

local type, pairs = type, pairs

local SCHEMA = 1

-- part key -> the old addon (bridge folder) and its saved variables
local SOURCES = {
	{key = "hub", addon = "!ForeverHub", title = "ForeverHub", account = "ForeverHubDB"},
	{key = "map", addon = "ForeverMap", title = "ForeverMap", account = "ForeverMapDB", char = "ForeverMapCharDB"},
	{key = "groups", addon = "ForeverGroups", title = "ForeverGroups", account = "ForeverGroupsDB", char = "ForeverGroupsCharDB"},
}

local function DeepCopy(value)
	if type(value) ~= "table" then return value end
	local copy = {}
	for k, v in pairs(value) do
		copy[DeepCopy(k)] = DeepCopy(v)
	end
	return copy
end

local function IsEmpty(t)
	return type(t) ~= "table" or next(t) == nil
end

-- Loads the bridge of an old addon; true when its saved variables can be read now.
-- A bridge turned off in the addon list is turned on first (it holds no code).
local function OpenBridge(source)
	if C_AddOns.IsAddOnLoaded(source.addon) then return true end
	if not C_AddOns.DoesAddOnExist(source.addon) then return false, "MISSING" end
	local loaded, reason = C_AddOns.LoadAddOn(source.addon)
	if not loaded and reason == "DISABLED" then
		C_AddOns.EnableAddOn(source.addon)
		loaded, reason = C_AddOns.LoadAddOn(source.addon)
	end
	return loaded, reason
end

local report = {} -- titles brought over this session (printed at login)

local function Migrate(db, char)
	for _, source in ipairs(SOURCES) do
		local needAccount = not db.migrated[source.key]
		local needChar = source.char and not char.migrated[source.key]
		if needAccount or needChar then
			local ok, reason = OpenBridge(source)
			if ok then
				local stamp = {at = time(), from = source.addon, version = F.version}
				if needAccount then
					local old = _G[source.account]
					if IsEmpty(old) then
						stamp.empty = true
					elseif not IsEmpty(db[source.key]) then
						stamp.kept = true
						report.kept = report.kept or {}
						report.kept[#report.kept + 1] = source.title
					else
						db[source.key] = DeepCopy(old)
						report[#report + 1] = source.title
					end
					db.migrated[source.key] = stamp
				end
				if needChar then
					local old = _G[source.char]
					local charStamp = {at = stamp.at, from = source.addon, version = F.version}
					if IsEmpty(old) then
						charStamp.empty = true
					elseif not IsEmpty(char[source.key]) then
						charStamp.kept = true
					else
						char[source.key] = DeepCopy(old)
					end
					char.migrated[source.key] = charStamp
				end
			elseif reason ~= "MISSING" then
				-- a bridge that exists but cannot load: say so, try again next login
				report.failed = report.failed or {}
				report.failed[#report.failed + 1] = L.MIGRATE_FAILED:format(source.title, tostring(reason))
			end
		end
	end
end

-- Runs before every part's own load handler (F:OnLoad: this file's is registered first).
F:OnLoad(function()
	ForeverUIDB = type(ForeverUIDB) == "table" and ForeverUIDB or {}
	ForeverUICharDB = type(ForeverUICharDB) == "table" and ForeverUICharDB or {}
	local db, char = ForeverUIDB, ForeverUICharDB
	db.migrated = type(db.migrated) == "table" and db.migrated or {}
	char.migrated = type(char.migrated) == "table" and char.migrated or {}
	Migrate(db, char)
	db.mapExport = nil -- (24/11/2026) left by a dev tool that is gone: nothing reads it (30 KB)
	db.schema = SCHEMA
	-- (not F.db/F.char: a part reading its own ns.db before it is set must get nil, not these)
	F.saved, F.savedChar = db, char
end)

-- The account and character tables of a part, created when missing.
function F:DomainData(key)
	local db, char = F.saved, F.savedChar
	if type(db[key]) ~= "table" then db[key] = {} end
	if type(char[key]) ~= "table" then char[key] = {} end
	return db[key], char[key]
end

F:RegisterEventOnce("PLAYER_LOGIN", function()
	for _, title in ipairs(report) do
		F:Print(L.MIGRATE_DONE:format(title))
	end
	for _, title in ipairs(report.kept or {}) do
		F:Print(L.MIGRATE_KEPT_NOTE:format(title))
	end
	for _, message in ipairs(report.failed or {}) do
		F:Print(message)
	end
end)


--[[ /foui migrate ]]--

local function Stamp(stamp)
	if not stamp then return L.MIGRATE_NO end
	if stamp.empty then return L.MIGRATE_EMPTY end
	if stamp.kept then return L.MIGRATE_KEPT end
	return L.MIGRATE_YES:format(date("%d/%m/%Y %H:%M", stamp.at or 0))
end

F:RegisterCommand("migrate", function()
	F:Print(L.MIGRATE_HEADER)
	for _, source in ipairs(SOURCES) do
		local line = ("  |cffffd200%s|r  %s: %s"):format(source.title, L.MIGRATE_ACCOUNT, Stamp(F.saved.migrated[source.key]))
		if source.char then
			line = line .. ("  ·  %s: %s"):format(L.MIGRATE_CHARACTER, Stamp(F.savedChar.migrated[source.key]))
		end
		print(line)
		local exists = C_AddOns.DoesAddOnExist(source.addon)
		print("    " .. L.MIGRATE_BRIDGE:format(source.addon, exists and L.MIGRATE_BRIDGE_OK or L.MIGRATE_BRIDGE_MISSING))
	end
	print("  " .. L.MIGRATE_HINT)
end, L.CMD_MIGRATE)
