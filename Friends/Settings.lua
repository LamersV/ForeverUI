--[[
	ForeverUI - Friends: the options page (Social > Friends), declared for the options window
	(Settings/Registry.lua explains the rows). Saved in ForeverUIDB.friends; everything applies at
	once.
--]]

local _, F = ...
local ns = F.Friends
local L = ns.L
local S = F.Settings

S:AddPage({key = "friends", title = L.FRN_PAGE, icon = F.media .. ns.icon:gsub("/", "\\"), group = "social",
	order = 10, domain = "friends", desc = L.FRN_SET_DESC,
	db = function() return ns.db end, defaults = ns.defaults},
	function(P)
		S:WindowOptions(P, {
			enabled = {L.FRN_SET_ENABLED, L.FRN_SET_ENABLED_TIP, function(value) if not value then ns:Close() end end},
			apply = function() ns.ApplyScale() end,
			reset = function() ns:ResetWindow() end,
		})
	end)
