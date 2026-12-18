--[[
	ForeverUI - core

	The root namespace (F) and the services every part of the addon shares: one event
	dispatcher (plus unit-filtered events and our own ADDON_LOADED), a combat queue, timers,
	domains, slash commands and the profile (memory and time per handler: /foui mem, /foui cpu rec).

	Domains: the parts that were separate addons (Hub, Map, Groups) each get a table of their
	own (F.Hub, F.Map, F.Groups) that reads every core service through F. A domain keeps its
	own settings (db, char), strings (L), messages (On/Fire) and deferred calls, so the files
	that came from each addon run unchanged on top of one core.
--]]

local ADDON, F = ...

F.name = "ForeverUI"
F.title = "|cff4fc3f7Forever|rUI"
F.color = "|cff4fc3f7"
F.version = C_AddOns.GetAddOnMetadata(ADDON, "Version") or "dev"
F.addon = ADDON -- folder name, for media paths and ADDON_LOADED
F.media = "Interface\\AddOns\\" .. ADDON .. "\\"

local pairs, type, next, select, pcall = pairs, type, next, select, pcall

-- Calls func(...) and returns its results; an error is reported (to the error window) and the
-- caller goes on, so one handler's failure does not stop the others.
local Call = securecallfunction or function(func, ...)
	return select(2, xpcall(func, geterrorhandler(), ...))
end
F.Call = Call


--[[ Secret values ]]--

-- In dungeons, raids and encounters many values come back "secret": they can be shown but
-- never compared, concatenated, saved or used as table keys.
local issecretvalue = issecretvalue or function() return false end
local canaccessvalue = canaccessvalue or function() return true end

F.IsSecret = issecretvalue

-- value when it can be read, else fallback. (access is asked first: comparing a secret value,
-- even with nil, is not allowed to addon code)
function F.Readable(value, fallback)
	if not canaccessvalue(value) or value == nil then
		return fallback
	end
	return value
end

-- A number that can be read (not secret), else nil.
function F.ReadableNumber(value)
	if type(value) == "number" and not issecretvalue(value) then return value end
end

-- A text that can be read and is not empty, else nil.
function F.ReadableText(value)
	if type(value) == "string" and not issecretvalue(value) and value ~= "" then return value end
end

-- A text lower case and without accents (the Portuguese ones and the other Latin ones: è, ä, î,
-- ñ...), for a search that ignores both ("" for anything not a string). The windows' searches
-- and the options' (Settings/Registry.lua) fold the query and what they look in alike.
local ACCENTS = {
	["á"] = "a", ["â"] = "a", ["ã"] = "a", ["à"] = "a", ["é"] = "e", ["ê"] = "e", ["í"] = "i",
	["ó"] = "o", ["ô"] = "o", ["õ"] = "o", ["ú"] = "u", ["ü"] = "u", ["ç"] = "c",
	["Á"] = "a", ["Â"] = "a", ["Ã"] = "a", ["À"] = "a", ["É"] = "e", ["Ê"] = "e", ["Í"] = "i",
	["Ó"] = "o", ["Ô"] = "o", ["Õ"] = "o", ["Ú"] = "u", ["Ü"] = "u", ["Ç"] = "c",
	["ä"] = "a", ["è"] = "e", ["ë"] = "e", ["ì"] = "i", ["î"] = "i", ["ï"] = "i",
	["ò"] = "o", ["ö"] = "o", ["ù"] = "u", ["û"] = "u", ["ñ"] = "n",
	["Ä"] = "a", ["È"] = "e", ["Ë"] = "e", ["Ì"] = "i", ["Î"] = "i", ["Ï"] = "i",
	["Ò"] = "o", ["Ö"] = "o", ["Ù"] = "u", ["Û"] = "u", ["Ñ"] = "n",
}
function F.Fold(text)
	if type(text) ~= "string" or issecretvalue(text) then return "" end
	return (text:gsub("[\192-\223][\128-\191]", ACCENTS):lower())
end

-- A usable widget: a frame, texture or font string that is not forbidden (the game's frames we
-- dress may be missing, renamed or forbidden on this client). The one check every part uses.
function F.IsFrame(value)
	return type(value) == "table" and type(value.GetObjectType) == "function"
		and not (value.IsForbidden and value:IsForbidden())
end


--[[ Our painted class and role icons (Media/Classes) ]]--

local CLASS_ICONS = {
	WARRIOR = "class_warrior", PALADIN = "class_paladin", HUNTER = "class_hunter",
	ROGUE = "class_rogue", PRIEST = "class_priest", SHAMAN = "class_shaman",
	MAGE = "class_mage", WARLOCK = "class_warlock", DRUID = "class_druid",
}
local ROLE_ICONS = {
	TANK = "role_tank", HEALER = "role_healer", DAMAGER = "role_damage",
	tank = "role_tank", healer = "role_healer", dps = "role_damage", damager = "role_damage",
}

-- The file of our icon for a class file name ("MAGE"), or nil (unknown or secret class).
function F.ClassIcon(class)
	if type(class) ~= "string" or not canaccessvalue(class) then return nil end
	local name = CLASS_ICONS[class:upper()]
	return name and F.media .. "Media\\Classes\\" .. name or nil
end

-- The file of our icon for a role ("TANK" / "HEALER" / "DAMAGER", or tank / healer / dps).
function F.RoleIcon(role)
	if type(role) ~= "string" or not canaccessvalue(role) then return nil end
	local name = ROLE_ICONS[role]
	return name and F.media .. "Media\\Classes\\" .. name or nil
end

-- Our icon for one of the game's class or role atlases ("classicon-mage",
-- "groupfinder-icon-class-mage", "UI-LFG-RoleIcon-Tank-Micro", "roleicon-tiny-healer"...),
-- or nil. The second value is true for a "disabled" role atlas (shown grey).
function F.IconForAtlas(atlas)
	if type(atlas) ~= "string" or not canaccessvalue(atlas) then return nil end
	local lower = atlas:lower()
	local class = lower:match("classicon%-(%a+)$") or lower:match("icon%-class%-(%a+)$")
	if class then return F.ClassIcon(class) end
	if not lower:find("role", 1, true) or lower:find("leader", 1, true) or lower:find("guide", 1, true)
		or lower:find("background", 1, true) then
		return nil
	end
	local role = lower:find("tank", 1, true) and "TANK" or lower:find("heal", 1, true) and "HEALER"
		or (lower:find("dps", 1, true) or lower:find("damage", 1, true)) and "DAMAGER"
	return role and F.RoleIcon(role), lower:find("disabled", 1, true) ~= nil
end


--[[ Small helpers every part shares (the windows' own copies moved here: R65) ]]--

-- The class file name ("MAGE") of a class given by its file name or by its name in the client's
-- language ("Maga", "Mago": what the friend lists give), or nil (unknown or secret).
local classByName -- localized name -> file name, made the first time
function F.ClassFile(class)
	if type(class) ~= "string" or issecretvalue(class) or class == "" then return nil end
	local colors = RAID_CLASS_COLORS
	if colors and colors[class] then return class end
	if not classByName then
		classByName = {}
		for _, names in ipairs({LOCALIZED_CLASS_NAMES_MALE or {}, LOCALIZED_CLASS_NAMES_FEMALE or {}}) do
			for file, name in pairs(names) do classByName[name] = file end
		end
	end
	return classByName[class]
end

-- r, g, b of a class (file name or localized name): the game's class colours (data, as
-- T.reaction); the colour token fallback (default "textMuted") when unknown.
function F.ClassColor(class, fallback)
	local file = F.ClassFile(class)
	local color = file and RAID_CLASS_COLORS and RAID_CLASS_COLORS[file]
	if color then return color.r, color.g, color.b end
	local r, g, b = F.Theme.RGBA(fallback or "textMuted")
	return r, g, b
end

-- the class's name in the client's language ("Mago"), the given text when unknown
function F.ClassName(class)
	local file = F.ClassFile(class)
	local names = LOCALIZED_CLASS_NAMES_MALE
	return file and names and names[file] or (type(class) == "string" and not issecretvalue(class) and class) or ""
end

-- "< 1 h", "5 h", "3 d", "2 mo", "1 y" from a number of hours ("" when not a number). The texts
-- (WIN_AGO_*, and F.Try's WIN_FAILED) are in Core/Locale.lua, which loads right after this file.
function F.Ago(hours)
	if type(hours) ~= "number" or issecretvalue(hours) then return "" end
	local L = F.L
	if hours < 1 then return L.WIN_AGO_NOW end
	if hours < 24 then return L.WIN_AGO_HOURS:format(hours) end
	local days = math.floor(hours / 24)
	if days < 30 then return L.WIN_AGO_DAYS:format(days) end
	local months = math.floor(days / 30)
	if months < 12 then return L.WIN_AGO_MONTHS:format(months) end
	return L.WIN_AGO_YEARS:format(math.floor(months / 12))
end

local function Tried(message, ok, ...)
	if not ok then
		F:Print(message or F.L.WIN_FAILED)
		return false
	end
	return true, ...
end

-- A call of the game's that may be refused (restricted in combat, in an instance...): true and
-- its results, or false and a line in the chat (message, default "The game did not allow it
-- now."). Not a function: false, quietly.
function F.Try(func, message, ...)
	if type(func) ~= "function" then return false end
	return Tried(message, pcall(func, ...))
end


--[[ Profile (/foui mem, /foui cpu rec) ]]--

-- While on, every event handler, deferred call, timer and tracked function adds up the Lua
-- memory it allocates (KB) and the time it takes (ms, debugprofilestop), to find what fills
-- the addon's memory with garbage or what costs the most CPU. Off it costs one test.
-- Approximate: a garbage collection step inside a call hides part of what it allocated, and a
-- tracked function called from a handler counts under both keys.
local gcCount = collectgarbage
local Clock = debugprofilestop or function() return GetTime() * 1000 end
local profile -- {at = start time, kb = {key -> KB}, ms = {key -> ms}, peak = {key -> ms}, calls = {key -> count}}

local function Finish(key, before, started, ...)
	local ms = Clock() - started
	local delta = gcCount("count") - before
	local p = profile
	if not p then return ... end -- (stopped from inside the call)
	if delta > 0 then p.kb[key] = (p.kb[key] or 0) + delta end
	p.ms[key] = (p.ms[key] or 0) + ms
	if ms > (p.peak[key] or 0) then p.peak[key] = ms end
	p.calls[key] = (p.calls[key] or 0) + 1
	return ...
end

-- Wraps func so its allocations and time are counted under key while the profile runs.
function F:Track(key, func)
	return function(...)
		if not profile then return func(...) end
		local before, started = gcCount("count"), Clock()
		return Finish(key, before, started, func(...))
	end
end

-- Call(func, ...) counted under key.
local function Measured(key, func, ...)
	local before, started = gcCount("count"), Clock()
	return Finish(key, before, started, Call(func, ...))
end

function F:StartProfile()
	profile = {at = GetTime(), kb = {}, ms = {}, peak = {}, calls = {}}
end

function F:IsProfiling()
	return profile ~= nil
end

-- Stops the profile and returns what it measured (nil when it was not running).
function F:StopProfile()
	local result = profile
	profile = nil
	return result
end

-- Where a handler was registered ("Hub/QuestGlow.lua:456"), to tell apart the modules that
-- listen to the same event.
local origins = setmetatable({}, {__mode = "k"})
local ORIGIN_PATTERN = "AddOns[/\\]" .. ADDON:gsub("%p", "%%%0") .. "[/\\]([^:]+:%d+)"

local function Origin()
	local stack = debugstack and debugstack(3, 4, 0)
	for file in (stack or ""):gmatch(ORIGIN_PATTERN) do
		file = file:gsub("[\"%]]", "")
		if not file:find("^Core[/\\]") then return file end
	end
	return "?"
end


--[[ Events ]]--

-- One dispatcher frame for the whole addon. Handlers receive (event, ...).
local dispatcher = CreateFrame("Frame")
local handlers = {}

dispatcher:SetScript("OnEvent", function(_, event, ...)
	local list = handlers[event]
	if profile then
		for i = 1, #list do
			local func = list[i]
			Measured(event .. " @" .. (origins[func] or "?"), func, event, ...)
		end
		return
	end
	for i = 1, #list do
		Call(list[i], event, ...)
	end
end)

-- Returns false when this client has no such event (it is then skipped quietly).
function F:RegisterEvent(event, func)
	origins[func] = origins[func] or Origin()
	local list = handlers[event]
	if not list then
		if not pcall(dispatcher.RegisterEvent, dispatcher, event) then return false end
		list = {}
		handlers[event] = list
	end
	list[#list + 1] = func
	return true
end

-- Copy-on-write so that unregistering from inside a handler is safe.
function F:UnregisterEvent(event, func)
	local list = handlers[event]
	if not list then return end

	local copy = {}
	for i = 1, #list do
		if list[i] ~= func then
			copy[#copy + 1] = list[i]
		end
	end

	if #copy == 0 then
		handlers[event] = nil
		dispatcher:UnregisterEvent(event)
	else
		handlers[event] = copy
	end
end

-- Runs func once when event fires, then unregisters it.
function F:RegisterEventOnce(event, func)
	local function once(...)
		F:UnregisterEvent(event, once)
		func(...)
	end
	F:RegisterEvent(event, once)
end

-- func(event, ...) for event fired for unit1 (or unit2) only: the game filters, so an event
-- that fires for every unit around (UNIT_*) does not wake the addon for the others. One frame
-- per registration. Returns false when this client has no such event.
function F:RegisterUnitEvent(event, func, unit1, unit2)
	local frame = CreateFrame("Frame")
	-- (unit2 only when given: some of the game's functions take a nil for a wrong argument)
	local ok
	if unit2 then
		ok = pcall(frame.RegisterUnitEvent, frame, event, unit1, unit2)
	else
		ok = pcall(frame.RegisterUnitEvent, frame, event, unit1)
	end
	if not ok then return false end
	local key = event .. " @" .. Origin()
	frame:SetScript("OnEvent", function(_, ...)
		if profile then
			Measured(key, func, ...)
		else
			Call(func, ...)
		end
	end)
	return true
end

-- func() once, when the game loads this addon's saved data (our ADDON_LOADED); the handler then
-- goes away instead of looking at every addon that loads later in the session. Run in the order
-- registered (Core/Data.lua's first).
function F:OnLoad(func)
	local function loaded(_, name)
		if name ~= ADDON then return end
		F:UnregisterEvent("ADDON_LOADED", loaded)
		func()
	end
	origins[loaded] = Origin()
	F:RegisterEvent("ADDON_LOADED", loaded)
end


--[[ Combat queue ]]--

-- Protected frame operations requested during combat are replayed afterwards; a newer
-- request with the same key replaces the older one. "In combat" starts at PLAYER_REGEN_DISABLED:
-- in the handlers of that event InCombatLockdown() can still be false, while the lockdown is
-- about to start.
local combatQueue = {}
local combat = InCombatLockdown()

function F:InCombat()
	return combat or InCombatLockdown()
end

function F:RunOutOfCombat(key, func)
	if combat or InCombatLockdown() then
		combatQueue[key] = func
	else
		return Call(func)
	end
end

F:RegisterEvent("PLAYER_REGEN_DISABLED", function() combat = true end)
F:RegisterEvent("PLAYER_REGEN_ENABLED", function()
	combat = false
	local key, func = next(combatQueue)
	while key do
		combatQueue[key] = nil
		Call(func)
		key, func = next(combatQueue)
	end
end)


--[[ Timers ]]--

-- F:NextFrame(key, func): func on the next frame; repeated requests with the same key
-- coalesce. What a call asks for while the batch runs goes to the following frame.
do
	local pending, spare = {}, {}
	local runner = CreateFrame("Frame")
	runner:Hide()
	runner:SetScript("OnUpdate", function(self)
		self:Hide()
		local batch = pending
		pending = spare
		for key, func in pairs(batch) do
			if profile then
				Measured("defer:" .. tostring(key), func)
			else
				Call(func)
			end
		end
		wipe(batch)
		spare = batch
	end)

	function F:NextFrame(key, func)
		pending[key] = func
		runner:Show()
	end
end

-- F:After(key, func, delay): func after delay seconds; asking again with the same key
-- restarts the wait. One frame checks the deadlines and is shown only while something waits;
-- until the earliest deadline it only compares one number (a 30 s wait that sets itself again
-- keeps the frame shown the whole session).
do
	local due, funcs, ready = {}, {}, {}
	local nextDue = math.huge
	local frame = CreateFrame("Frame")
	frame:Hide()
	frame:SetScript("OnUpdate", function(self)
		local now = GetTime()
		if now < nextDue then return end
		local count = 0
		for key, time in pairs(due) do
			if now >= time then
				count = count + 1
				ready[count] = key
			end
		end
		for i = 1, count do
			local key = ready[i]
			ready[i] = nil
			-- (an earlier call of this batch may have cancelled this key or set it again for later)
			local time = due[key]
			if time and now >= time then
				local func = funcs[key]
				due[key], funcs[key] = nil, nil
				if profile then
					Measured("after:" .. tostring(key), func)
				else
					Call(func)
				end
			end
		end
		nextDue = math.huge
		for _, time in pairs(due) do
			if time < nextDue then nextDue = time end
		end
		if nextDue == math.huge then
			self:Hide()
		end
	end)

	function F:After(key, func, delay)
		local time = GetTime() + (delay or 0)
		due[key] = time
		funcs[key] = func
		if time < nextDue then nextDue = time end
		frame:Show()
	end

	function F:CancelAfter(key)
		due[key], funcs[key] = nil, nil
	end
end


--[[ Saved places of frames ]]--

-- A frame's place is saved as {point, relPoint, x, y} on UIParent (and its width and height
-- after them with withSize): our windows (UI.Window), the Hub's movable pieces and the HUD
-- (Layout/EditMode.lua). Only a complete entry is saved and applied: a bad one (saved while the
-- frame had no anchor) used to break the frame's creation, so it is dropped and the caller's
-- default place is used instead.
function F.SavePoint(store, key, frame, withSize)
	local point, _, relPoint, x, y = frame:GetPoint(1)
	if type(point) ~= "string" or type(relPoint) ~= "string" or type(x) ~= "number" or type(y) ~= "number" then return end
	local entry = {point, relPoint, x, y}
	if withSize then entry[5], entry[6] = frame:GetWidth(), frame:GetHeight() end
	store[key] = entry
end

-- The saved place applied (not cleared first: the caller decides); false when there is none.
function F.ApplyPoint(store, key, frame, withSize)
	local entry = store and store[key]
	if type(entry) == "table" and type(entry[1]) == "string" and type(entry[3]) == "number" and type(entry[4]) == "number" then
		frame:SetPoint(entry[1], UIParent, type(entry[2]) == "string" and entry[2] or entry[1], entry[3], entry[4])
		if withSize and type(entry[5]) == "number" and type(entry[6]) == "number" then
			frame:SetSize(entry[5], entry[6])
		end
		return true
	end
	if store then store[key] = nil end
	return false
end


--[[ Domains ]]--

local defaultsOf = setmetatable({}, {__mode = "k"}) -- a merged table -> its defaults (top level)

local function Merge(target, defaults)
	for key, value in pairs(defaults) do
		if type(value) == "table" then
			if type(target[key]) ~= "table" then
				target[key] = {}
			end
			Merge(target[key], value)
		elseif target[key] == nil then
			target[key] = value
		end
	end
end

-- Missing keys are filled from defaults; a table in the defaults replaces a non-table value.
-- The table is remembered: at logout its values equal to the defaults are taken out (Strip).
function F.MergeDefaults(target, defaults)
	Merge(target, defaults)
	defaultsOf[target] = defaults
	return target
end

-- At logout every value equal to its default leaves the saved table, so the file keeps only
-- what the player changed and a default changed in the code reaches everyone at the next
-- login (MergeDefaults puts the new one back). Tables stay (emptied of those values), lists
-- are kept whole, and reads still find the default (__index): a logout handler that runs after
-- this one reads the same values as before. The game saves raw keys, never the metatable.
local function Strip(target, defaults)
	for key, value in pairs(defaults) do
		local mine = rawget(target, key)
		if type(value) == "table" then
			if type(mine) == "table" and value[1] == nil and mine[1] == nil then Strip(mine, value) end
		elseif mine == value then
			target[key] = nil
		end
	end
	if getmetatable(target) == nil then setmetatable(target, {__index = defaults}) end
end

F:RegisterEvent("PLAYER_LOGOUT", function()
	for target, defaults in pairs(defaultsOf) do
		if type(target) == "table" and getmetatable(target) == nil then Strip(target, defaults) end
	end
end)

local domainMeta = {__index = F}

-- opts.defer: "frame" (ns:Defer(key, func) runs on the next frame, as ForeverHub's did) or
-- "timer" (ns:Defer(key, func, delay) waits delay seconds, as ForeverMap's and ForeverGroups'
-- did). Keys are kept apart per domain.
function F:NewDomain(key, opts)
	opts = opts or {}
	local domain = setmetatable({key = key}, domainMeta)
	local prefix = key .. ":"

	if opts.defer == "frame" then
		function domain:Defer(name, func)
			F:NextFrame(prefix .. name, func)
		end
	else
		function domain:Defer(name, func, delay)
			F:After(prefix .. name, func, delay)
		end
	end

	-- messages between the domain's files, each listener on its own
	local listeners = {}
	function domain:On(message, func)
		local list = listeners[message]
		if not list then
			list = {}
			listeners[message] = list
		end
		list[#list + 1] = func
	end
	function domain:Fire(message, ...)
		local list = listeners[message]
		if not list then return end
		for i = 1, #list do
			Call(list[i], ...)
		end
	end

	F[key] = domain
	return domain
end


--[[ Output ]]--

function F:Print(...)
	print(F.title .. ":", ...)
end


--[[ Slash commands: /foui ]]--

local commands = {}

-- name: the word after /foui; help: one line for the command list (localized by the caller).
-- help: the line for /foui, or a function giving it (a string declared in a file that loads
-- after the one that registers the command)
function F:RegisterCommand(name, func, help)
	commands[name:lower()] = {func = func, help = help}
end

local function ListCommands()
	F:Print(F.L.COMMANDS)
	local names = {}
	for name in pairs(commands) do
		names[#names + 1] = name
	end
	table.sort(names)
	for _, name in ipairs(names) do
		local help = commands[name].help
		if type(help) == "function" then help = help() end
		print(("  |cffffd200/foui %s|r - %s"):format(name, help or ""))
	end
end

SLASH_FOREVERUI1 = "/foui"
SLASH_FOREVERUI2 = "/foreverui"
SlashCmdList.FOREVERUI = function(msg)
	local cmd, rest = (msg or ""):match("^%s*(%S*)%s*(.-)%s*$")
	cmd = cmd:lower()

	local entry = commands[cmd]
	if entry then
		entry.func(rest)
	elseif cmd == "" or cmd == "config" or cmd == "options" then
		F:OpenOptions()
	else
		ListCommands()
	end
end


--[[ Options: our own window (Settings/), and one page for it in the game's Options > AddOns ]]--

local settingsRoot

-- The page in the game's list (Settings/Bridge.lua makes it at login).
function F:SetSettingsRoot(frame, name)
	if not (Settings and Settings.RegisterCanvasLayoutCategory) then return end
	settingsRoot = Settings.RegisterCanvasLayoutCategory(frame, name)
	return settingsRoot
end

-- Called once, at the end of login (Core/Finish.lua).
function F:PublishSettings()
	if settingsRoot and Settings.RegisterAddOnCategory then
		Settings.RegisterAddOnCategory(settingsRoot)
	end
end

-- F:OpenOptions(page) opens our window (Settings/Panel.lua).


--[[ Load check ]]--

-- A /reload after an update that added or renamed files loads only part of the addon (the
-- game reads the TOC again only when it restarts). Each part and the last file leave a mark;
-- a missing one is reported once, a frame after login, instead of failing in odd ways later.
local REQUIRED = {
	function() return F.loadComplete end, -- Core/Finish.lua, the last file
	function() return F.Settings and F.Settings.Open and F.Launcher and F.OpenOptions end,
	function() return F.Hub and F.Hub.Options and F.Hub.ErrorWindow end,
	function() return F.Map and F.Map.OwnMap and F.Map.OpenSettings end,
	function() return F.Groups and F.Groups.ToggleWindow and F.Groups.OpenSettings end,
	function() return F.Bestiary and F.Bestiary.Open and F.Bestiary.Rules end,
	function() return F.Guild and F.Guild.Open and F.Guild.ApplyScale end,
	function() return F.Friends and F.Friends.Open and F.Friends.ApplyScale end,
	function() return F.Mailbox and F.Mailbox.Open and F.Mailbox.Run and F.Mailbox.ApplyScale end,
	function() return F.Crafting and F.Crafting.Open and F.Crafting.ApplyScale and F.Crafting.BuildLevel end,
	function() return F.Auction and F.Auction.Prices and F.Auction.PaintSellHints end,
	function() return F.Trainer and F.Trainer.Open and F.Trainer.ApplyScale end,
	function() return F.Vendor and F.Vendor.Open and F.Vendor.ApplyScale end,
	function() return F.Macros and F.Macros.Open and F.Macros.ApplyScale end,
}

F:RegisterEventOnce("PLAYER_LOGIN", function()
	C_Timer.After(0, function()
		for _, check in ipairs(REQUIRED) do
			if not check() then
				F:Print(F.L.LOAD_INCOMPLETE)
				return
			end
		end
	end)
end)
