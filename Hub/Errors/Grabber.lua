--[[
	Errors - capture
	Core/Errors.lua catches errors from the start of ForeverUI's load; this handler takes over
	when this file loads and stores those first (with the stack and locals read then), so
	load-time errors of ForeverUI's own files and of other addons are caught too.
--]]

local _, F = ...
local ns = F.Hub
local L = ns.L

F.AddStrings({
	-- errors
	ERROR_BLOCKED = "[%s] AddOn '%s' tried to call the protected function '%s'.",
	ERRORS_THROTTLED = "too many errors, capture paused for a moment.",
}, {
	ERROR_BLOCKED = "[%s] O AddOn '%s' tentou chamar a função protegida '%s'.",
	ERRORS_THROTTLED = "erros demais, captura pausada por um instante.",
})

local Errors = ns:NewModule("Errors")

local MAX_ERRORS = 300
local RATE = 10 -- errors per second allowed before capture pauses
local LOCALS_LIMIT = 4000

local tostring, time, GetTime, min = tostring, time, GetTime, math.min
local tremove = table.remove
local debugstack, debuglocals = debugstack, debuglocals
local GetCallstackHeight, GetErrorCallstackHeight = GetCallstackHeight, GetErrorCallstackHeight
local IsSecret = F.IsSecret

local log = {} -- ordered oldest -> newest; becomes the saved table after login
local byMessage = {} -- message -> error, makes duplicate detection O(1)
local session = 0
local listeners = {}
local installed, previousHandler
local realSetErrorHandler = seterrorhandler


--[[ Storage ]]--

local function Remove(err)
	for i = #log, 1, -1 do
		if log[i] == err then
			tremove(log, i)
			return
		end
	end
end

local function Store(err)
	log[#log + 1] = err
	while #log > MAX_ERRORS do
		local old = tremove(log, 1)
		if byMessage[old.message] == old then
			byMessage[old.message] = nil
		end
	end
end


--[[ Stack inspection ]]--

-- Mirrors how the default handler finds the frame where the error happened.
-- Must be called directly from Grab so the computed level stays correct.
local function GetStack()
	local level = 3
	local current, errorHeight = GetCallstackHeight and GetCallstackHeight(), GetErrorCallstackHeight and GetErrorCallstackHeight()
	if current and errorHeight then
		level = current - (errorHeight - 1)
	end

	local stack = debugstack(level)
	if stack == nil then
		return "debugstack() returned nil", level
	elseif IsSecret(stack) then
		return "debugstack() returned a secret value", level
	end
	return stack, level
end

local function GetLocals(level)
	local locals = debuglocals(level)
	if locals == nil or IsSecret(locals) then
		return nil
	elseif #locals > LOCALS_LIMIT then
		return locals:sub(1, LOCALS_LIMIT) .. "\n..."
	end
	return locals
end


--[[ Capture ]]--

-- The text an error is kept by (a secret message can't be read, nor be a table key).
local function MessageText(message)
	if IsSecret(message) then return "<error message is a secret value>" end
	return tostring(message)
end

local failures = {} -- text of each listener failure kept (Fire)

-- Each listener on its own (they run inside the game's error handler): one that fails does not
-- stop the others, and its failure is kept on the next frame, outside the handler. A failure
-- while telling of one of those is not kept again: a listener that always fails would feed itself.
local function Fire(err, isNew)
	for i = 1, #listeners do
		local ok, failure = pcall(listeners[i], err, isNew)
		if not ok and not (err and failures[err.message]) then
			failure = MessageText(failure)
			failures[failure] = true
			C_Timer.After(0, function() Errors:Report(failure) end)
		end
	end
end

local tokens, lastGrab, throttled, throttledAt = RATE, GetTime(), false, 0
local lastFired = setmetatable({}, {__mode = "k"}) -- error -> when its listeners were told last
local REPEAT_NOTIFY = 0.5 -- seconds between two notices of the same repeating error
local trailing = setmetatable({}, {__mode = "k"}) -- error -> a later notice is planned

-- The same error as text without the memory addresses, which change at each /reload
-- ("table: 0x1a2b", or on Windows "table: 000001D8A4F3E2B0"): what an ignored error is
-- remembered by.
local function IgnoreKey(message)
	message = message:gsub("0x%x+", "0x")
	return (message:gsub("(%a+: )%x%x%x%x%x%x%x%x+", "%1?"))
end

-- captured: an error Core/Errors.lua caught before this file loaded ({stack, locals})
local function Grab(message, simple, captured)
	message = MessageText(message)
	-- ignored for good (before the saved variables load, nothing is ignored yet)
	local ignored = ns.db and ns.db.errors.ignored
	if ignored and next(ignored) and ignored[IgnoreKey(message)] then return end

	-- a repeat of this session is only counted (cheap, never throttled): an error repeating
	-- every frame keeps its true count and leaves room for new ones
	local now = GetTime()
	local err = byMessage[message]
	if err and err.session == session then
		err.count = err.count + 1
		err.time = time()
		if now - (lastFired[err] or 0) >= REPEAT_NOTIFY then
			lastFired[err] = now
			Fire(err, false)
		elseif not trailing[err] then
			-- one notice a moment later, so the last count of a burst is shown
			trailing[err] = true
			C_Timer.After(REPEAT_NOTIFY, function()
				trailing[err] = nil
				lastFired[err] = GetTime()
				Fire(err, false)
			end)
		end
		return
	end

	-- new errors read the stack and locals (costly): limited (the early ones were read already)
	if not captured then
		tokens = min(RATE, tokens + (now - lastGrab) * RATE)
		lastGrab = now
		if tokens < 1 then
			if not throttled then
				throttled = true
				print(ns.color .. ns.name .. "|r:", L.ERRORS_THROTTLED)
			end
			throttledAt = now
			return
		end
		tokens = tokens - 1
		if throttled and now - throttledAt > 5 then
			throttled = false -- told once per flood
		end
	end

	if err then
		Remove(err) -- seen in an older session: move it to the end
	else
		err = {message = message}
		byMessage[message] = err
	end

	err.session, err.count, err.time = session, 1, time()
	err.stack, err.locals = nil, nil
	Store(err) -- store first, in case inspecting the stack fails

	if captured then
		err.stack, err.locals = captured.stack, captured.locals
	elseif not simple then
		local stack, level = GetStack()
		err.stack = stack
		err.locals = GetLocals(level)
	end

	Fire(err, true)
end

local function Handler(message)
	Grab(message, false)
end

-- Respect a BugGrabber that already took over; the module stays off in that case.
if not BugGrabber then
	local early = F.earlyErrors
	-- (the handler before Core/Errors.lua's: the one to give back)
	previousHandler = early and early.previous or geterrorhandler()
	realSetErrorHandler(Handler)
	seterrorhandler = function() end -- keep other addons from stealing the handler
	installed = true
	if early then
		F.earlyErrors = nil
		for _, caught in ipairs(early.list) do Grab(caught.message, false, caught) end
	end
end

local function Uninstall()
	if installed then
		realSetErrorHandler(previousHandler)
		seterrorhandler = realSetErrorHandler
		installed = false
	end
end


--[[ Game events ]]--

-- The game fires these inside the blocked call: the stack then shows which line of ours made
-- it (a protected function called through pcall is named only "UNKNOWN()").
local function OnBlocked(event, addon, func)
	local stack = debugstack(2)
	if stack ~= nil and IsSecret(stack) then stack = nil end
	Grab(L.ERROR_BLOCKED:format(event, addon or "?", func or "?"), true, stack and {stack = stack} or nil)
end

local function OnWarning(_, text)
	Grab("LUA_WARNING: " .. tostring(text or ""), true)
end

if installed then
	ns:RegisterEvent("ADDON_ACTION_BLOCKED", OnBlocked)
	ns:RegisterEvent("ADDON_ACTION_FORBIDDEN", OnBlocked)
	ns:RegisterEvent("LUA_WARNING", OnWarning)
end


--[[ Module ]]--

function Errors:OnInitialize()
	local db = ns.db
	if not installed or not db.modules.errors then
		if installed then
			Uninstall()
			-- nobody shows them now: what was caught while loading goes to the handler before
			-- ours, as when this file never loads (Core/Errors.lua)
			if F.GiveErrorsBack then F.GiveErrorsBack(previousHandler, log) end
		end
		ns:UnregisterEvent("ADDON_ACTION_BLOCKED", OnBlocked)
		ns:UnregisterEvent("ADDON_ACTION_FORBIDDEN", OnBlocked)
		ns:UnregisterEvent("LUA_WARNING", OnWarning)
		return
	end

	db.errorSession = (db.errorSession or 0) + 1
	session = db.errorSession

	-- Merge errors caught before saved variables were available.
	local early = log
	log = type(db.errorLog) == "table" and db.errorLog or {}
	wipe(byMessage)
	for i = 1, #log do
		byMessage[log[i].message] = log[i]
	end
	for i = 1, #early do
		local err = early[i]
		-- (caught before the ignore list could be read)
		if not db.errors.ignored[IgnoreKey(err.message)] then
			local old = byMessage[err.message]
			if old then
				Remove(old)
			end
			err.session = session
			byMessage[err.message] = err
			Store(err)
		end
	end
	db.errorLog = log

	if ScriptErrorsFrame then
		ScriptErrorsFrame:UnregisterEvent("LUA_WARNING")
	end
	if db.errors.suppressBlizzard then
		UIParent:UnregisterEvent("ADDON_ACTION_FORBIDDEN")
		UIParent:UnregisterEvent("ADDON_ACTION_BLOCKED")
		if GameEvent and GameEvent.UnregisterInternalEvent then
			GameEvent.UnregisterInternalEvent("ADDON_ACTION_BLOCKED")
			GameEvent.UnregisterInternalEvent("ADDON_ACTION_FORBIDDEN")
		end
	end
end

function Errors:IsActive()
	return installed
end

function Errors:RegisterListener(func)
	listeners[#listeners + 1] = func
end

function Errors:GetSession()
	return session
end

-- The addon an error belongs to: the one a blocked call names, else the first AddOns\<name>\
-- of the message or the stack. nil for the game's own code (its Blizzard_* folders too) or
-- when it cannot be told.
local addonOf = setmetatable({}, {__mode = "k"})
function Errors:AddonOf(err)
	local name = addonOf[err]
	if name == nil then
		local text = err.message or ""
		name = text:match("AddOn '([^']+)'") or text:match("AddOns[/\\]([^/\\]+)[/\\]")
			or (type(err.stack) == "string" and err.stack:match("AddOns[/\\]([^/\\]+)[/\\]")) or false
		if name and name:find("^Blizzard_") then name = false end
		addonOf[err] = name
	end
	return name or nil
end

-- Returns a new list of errors for a session filter ("current", "previous" or "all") and,
-- when given, of one addon (false: the game's own code).
function Errors:GetErrors(filter, addon)
	local result = {}
	local target = filter == "previous" and session - 1 or session
	for i = 1, #log do
		local err = log[i]
		if (filter == "all" or err.session == target)
			and (addon == nil or (self:AddonOf(err) or false) == addon) then
			result[#result + 1] = err
		end
	end
	return result
end

-- Never caught again: this error and the ones already kept with the same text go.
function Errors:Ignore(err)
	local key = IgnoreKey(err.message)
	ns.db.errors.ignored[key] = true
	for i = #log, 1, -1 do
		local other = log[i]
		if IgnoreKey(other.message) == key then
			tremove(log, i)
			if byMessage[other.message] == other then byMessage[other.message] = nil end
		end
	end
	Fire(nil, false)
end

-- Every ignored error is caught again. Returns how many there were.
function Errors:Unignore()
	local count = 0
	for _ in pairs(ns.db.errors.ignored) do count = count + 1 end
	wipe(ns.db.errors.ignored)
	return count
end

function Errors:CountIgnored()
	local count = 0
	for _ in pairs(ns.db.errors.ignored) do count = count + 1 end
	return count
end

function Errors:CountAll()
	return #log
end

function Errors:CountSession()
	local count = 0
	for i = #log, 1, -1 do
		if log[i].session == session then
			count = count + 1
		end
	end
	return count
end

function Errors:Clear()
	wipe(log)
	wipe(byMessage)
	Fire(nil, false)
end

-- Allows other code (and /foui test) to push an error manually.
function Errors:Report(message)
	Grab(message, true)
end
