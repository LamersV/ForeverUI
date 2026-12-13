--[[
	ForeverUI - Guild: the options page (Social > Guild), declared for the options window
	(Settings/Registry.lua explains the rows). Saved in ForeverUIDB.guild; everything applies at
	once.
--]]

local _, F = ...
local ns = F.Guild
local L = ns.L
local S = F.Settings

S:AddPage({key = "guild", title = L.PAGE_GUILD, icon = F.media .. ns.icon:gsub("/", "\\"), group = "social",
	order = 20, domain = "guild", desc = L.GLD_SET_DESC,
	db = function() return ns.db end, defaults = ns.defaults},
	function(P)
		P:Check{"enabled", L.GLD_SET_ENABLED, tip = L.GLD_SET_ENABLED_TIP,
			apply = function(value) if not value then ns:Close() end end}
		P:Slider{"scale", L.GLD_SET_SCALE, 0.8, 1.4, 0.05, percent = true, live = true, tip = L.GLD_SET_SCALE_TIP,
			apply = function() ns.ApplyScale() end}
		P:Button{L.GLD_SET_RESET, onClick = function() ns:ResetWindow() end}
	end)
