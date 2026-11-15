--[[
	ForeverUI - the last file of the TOC

	Its PLAYER_LOGIN handler is registered after every other one, so it runs once all parts
	have added their option pages: the options are published to Options > AddOns here.
	It also leaves the mark the load check looks for (Core/Core.lua).
--]]

local _, F = ...

F.loadComplete = true

F:RegisterEventOnce("PLAYER_LOGIN", function()
	F:PublishSettings()
	F.Call(F.Launcher.AfterLogin, F.Launcher)
end)
