--[[
	ForeverUI - /foui debug: what the addon found in this client, in one text to copy and send
	with an error.

	The game's version and language, the character, whether every file loaded, the parts on and
	off, the skins dressed, the client's facts the addon depends on (secret values, the bank's
	kind, the keyring, the tooltip data, positions outside instances), how much each part keeps in
	the saved data, the errors caught this session and the other addons loaded. Only reads; opens
	in the copy window (Hub/Chat.lua), or in the chat when the Hub's window is not there.
--]]

local _, F = ...

F.AddStrings({
	CMD_DEBUG = "what the addon found in this client: a text to copy and send with an error",
	DEBUG_TITLE = "ForeverUI: diagnostics",
}, {
	CMD_DEBUG = "o que o addon encontrou neste cliente: um texto para copiar e mandar junto de um erro",
	DEBUG_TITLE = "ForeverUI: diagnóstico",
})

local function Yes(value)
	return value and "yes" or "no"
end

local function Count(tbl)
	local count = 0
	if type(tbl) == "table" then
		for _ in pairs(tbl) do count = count + 1 end
	end
	return count
end

local function Exists(path)
	local value = _G
	for part in path:gmatch("[^%.]+") do
		if type(value) ~= "table" then return false end
		value = value[part]
	end
	return value ~= nil
end

local function Report()
	local lines = {}
	local function Add(text, ...)
		lines[#lines + 1] = select("#", ...) > 0 and text:format(...) or text
	end

	-- the game and the character
	local version, build, built, toc = GetBuildInfo()
	Add("ForeverUI %s  ·  game %s (%s, %s, toc %s)  ·  %s", tostring(F.version), tostring(version), tostring(build),
		tostring(built), tostring(toc), tostring(GetLocale()))
	local me = F.me or {}
	Add("Character: %s (%s %s) on %s  ·  key %s  ·  %s", tostring(me.name), tostring(me.class), tostring(me.level),
		tostring(me.realm), F:CharKey() and "GUID" or "none", F:InCombat() and "in combat" or "out of combat")
	local inInstance, kind = IsInInstance()
	Add("Where: %s  ·  instance %s (%s)", tostring(F.ReadableText(GetRealZoneText()) or "?"), Yes(F.Readable(inInstance, false)),
		tostring(F.Readable(kind, "?")))

	-- the load
	Add("")
	Add("Loaded: last file %s  ·  settings %s  ·  hub %s  ·  map %s  ·  groups %s  ·  bestiary %s",
		Yes(F.loadComplete), Yes(F.Settings and F.OpenOptions), Yes(F.Hub and F.Hub.Options),
		Yes(F.Map and F.Map.OwnMap), Yes(F.Groups and F.Groups.ToggleWindow), Yes(F.Bestiary and F.Bestiary.Open))

	-- the parts
	local hub, map = F.Hub, F.Map
	if hub and hub.db then
		local modules = {}
		for name, on in pairs(hub.db.modules or {}) do modules[#modules + 1] = name .. "=" .. (on and "on" or "off") end
		table.sort(modules)
		Add("Hub modules: %s", table.concat(modules, ", "))
		Add("Bags: active %s  ·  bank tabs %s  ·  keyring %s", Yes(hub.BagData and hub.BagData.active),
			Yes(C_Bank and C_Bank.FetchPurchasedBankTabIDs), Yes(HasKey and HasKey()))
	end
	if map and map.db then
		Add("Map: own map %s  ·  own minimap %s  ·  dungeon maps %d", Yes(map.OwnMap and map.OwnMap:IsActive()),
			Yes(map.OwnMinimap and map.OwnMinimap:IsCovering()), Count(map.DungeonMaps))
	end
	local skins = F.Skins
	if skins then
		local applied = {}
		for key, on in pairs(skins.applied or {}) do
			if on then applied[#applied + 1] = key end
		end
		table.sort(applied)
		Add("Skins dressed (%d): %s", #applied, table.concat(applied, ", "))
	end

	-- the client's facts
	Add("")
	Add("Client: secret values %s  ·  C_Secrets %s  ·  tooltip data %s  ·  user waypoints %s  ·  C_DamageMeter %s",
		Yes(issecretvalue), Yes(Exists("C_Secrets")), Yes(Exists("TooltipDataProcessor")),
		Yes(Exists("C_Map.SetUserWaypoint")), Yes(Exists("C_DamageMeter")))
	local x = UnitPosition("player")
	-- (secret first: comparing a secret value, even with nil, is not allowed)
	Add("Position now: %s", F.IsSecret(x) and "secret" or (x == nil and "none (inside an instance?)" or "readable"))

	-- the saved data
	Add("")
	local saved = F.saved or {}
	local realmChars = 0
	for _, chars in pairs(hub and hub.db and hub.db.realms or {}) do realmChars = realmChars + Count(chars) end
	local gather = 0
	for _, list in pairs(map and map.db and map.db.gatherNodes or {}) do gather = gather + #list end
	local enemies = 0
	for _, list in pairs(hub and hub.db and hub.db.pvp or {}) do enemies = enemies + Count(list) end
	Add("Saved: characters %d  ·  bag snapshots %d  ·  character lines %d  ·  bestiary %d  ·  rares %d",
		Count(saved.characters), realmChars, Count(hub and hub.db and hub.db.alts), Count(saved.bestiaryNpcs),
		Count(map and map.db and map.db.rareSeen))
	Add("Saved: dungeon runs %d  ·  gathering places %d  ·  pvp enemies %d  ·  locked items %d  ·  chat history %s",
		map and map.db and #(map.db.dungeonHistory or {}) or 0, gather, enemies,
		Count(hub and hub.db and hub.db.bags and hub.db.bags.locked), Yes(hub and hub.db and hub.db.chatHistory))

	-- errors and the other addons
	Add("")
	local errors = hub and hub.Errors and hub.Errors.CountSession and hub.Errors:CountSession() or 0
	Add("Errors this session: %d", errors)
	local others = {}
	for i = 1, C_AddOns.GetNumAddOns() do
		local name = C_AddOns.GetAddOnInfo(i)
		if name and name ~= F.addon and C_AddOns.IsAddOnLoaded(i) and not name:find("^Blizzard_") then
			others[#others + 1] = name
		end
	end
	table.sort(others)
	Add("Other addons loaded (%d): %s", #others, #others > 0 and table.concat(others, ", ") or "none")
	return table.concat(lines, "\n")
end

F:RegisterCommand("debug", function()
	local text = Report()
	local chat = F.Hub and F.Hub.Chat
	if chat and chat.OpenCopy then
		chat:OpenCopy(F.L.DEBUG_TITLE, text)
	else
		for line in text:gmatch("[^\n]+") do print(line) end
	end
end, function() return F.L.CMD_DEBUG end)
