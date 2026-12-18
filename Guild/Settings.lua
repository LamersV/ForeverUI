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
		S:WindowOptions(P, {
			enabled = {L.GLD_SET_ENABLED, L.GLD_SET_ENABLED_TIP, function(value) if not value then ns:Close() end end},
			apply = function() ns.ApplyScale() end,
			reset = function() ns:ResetWindow() end,
		})
	end)
