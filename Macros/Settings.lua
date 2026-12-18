--[[
	ForeverUI - Macros: the options page (Game > Macros), declared for the options window
	(Settings/Registry.lua explains the rows). Saved in ForeverUIDB.macros; everything applies at once.
--]]

local _, F = ...
local ns = F.Macros
local L = ns.L
local S = F.Settings

S:AddPage({key = "macros", title = L.MAC_PAGE, icon = F.media .. ns.icon:gsub("/", "\\"), group = "game",
	order = 39, domain = "macros", desc = L.MAC_SET_DESC,
	db = function() return ns.db end, defaults = ns.defaults},
	function(P)
		S:WindowOptions(P, {
			enabled = {L.MAC_SET_ENABLED, L.MAC_SET_ENABLED_TIP},
			apply = function() ns.ApplyScale() end,
			reset = function() ns:ResetWindow() end,
		})
	end)
