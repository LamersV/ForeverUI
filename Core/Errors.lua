--[[
	ForeverUI - early error capture

	Loaded right after Core/Core.lua, so a load error of any later ForeverUI file (the
	skins, the unit frames...) is kept with its stack and locals. The error window's own
	handler (Hub/Errors/Grabber.lua) loads much later: it takes the handler over then and
	stores what was caught here (F.earlyErrors). A BugGrabber already in charge is left alone,
	as the Grabber does.

	When the Grabber does not take over, nothing is swallowed: the handler before ours comes
	back and gets each error kept until then (F.GiveErrorsBack). Its file never loaded (part of
	the addon missing after an update): here, at login. Its module is off: the Grabber does it.
--]]

local _, F = ...

if BugGrabber then return end

local MAX_EARLY = 50
local LOCALS_LIMIT = 4000
local issecretvalue = issecretvalue or function() return false end

local list = {}

-- (the same frame arithmetic as Hub/Errors/Grabber.lua's GetStack: called from the handler)
local function Capture(message)
	if #list >= MAX_EARLY then return end
	local level = 3
	local current = GetCallstackHeight and GetCallstackHeight()
	local errorHeight = GetErrorCallstackHeight and GetErrorCallstackHeight()
	if current and errorHeight then
		level = current - (errorHeight - 1)
	end
	local stack, locals = debugstack(level), debuglocals(level)
	if stack ~= nil and issecretvalue(stack) then stack = nil end
	if locals ~= nil and issecretvalue(locals) then
		locals = nil
	elseif locals ~= nil and #locals > LOCALS_LIMIT then
		locals = locals:sub(1, LOCALS_LIMIT) .. "\n..."
	end
	list[#list + 1] = {message = message, stack = stack, locals = locals}
end

-- Gives handler the errors kept (kept: a list of {message = ...}), one by one: in pcall, so
-- one that fails does not stop the rest.
function F.GiveErrorsBack(handler, kept)
	for i = 1, #kept do
		pcall(handler, kept[i].message)
	end
end

local early = {list = list, previous = geterrorhandler()}
F.earlyErrors = early
seterrorhandler(Capture)

-- Still here at login: the Grabber never loaded (it clears F.earlyErrors as it takes over). The
-- handler before ours comes back (unless another addon took it since) with what was caught.
F:RegisterEventOnce("PLAYER_LOGIN", function()
	if F.earlyErrors ~= early then return end
	F.earlyErrors = nil
	local handler = geterrorhandler()
	if handler == Capture then
		handler = early.previous
		seterrorhandler(handler)
	end
	F.GiveErrorsBack(handler, list)
end)
