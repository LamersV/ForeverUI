--[[
	ForeverUI - early error capture

	Loaded right after Core/Core.lua, so a load error of any later ForeverUI file (the
	skins, the unit frames...) is kept with its stack and locals. The error window's own
	handler (Hub/Errors/Grabber.lua) loads much later: it takes the handler over then and
	stores what was caught here (F.earlyErrors). A BugGrabber already in charge is left alone,
	as the Grabber does.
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

F.earlyErrors = {list = list, previous = geterrorhandler()}
seterrorhandler(Capture)
