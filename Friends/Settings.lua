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
		P:Check{"enabled", L.FRN_SET_ENABLED, tip = L.FRN_SET_ENABLED_TIP,
			apply = function(value) if not value then ns:Close() end end}
		P:Slider{"scale", L.FRN_SET_SCALE, 0.8, 1.4, 0.05, percent = true, live = true, tip = L.FRN_SET_SCALE_TIP,
			apply = function() ns.ApplyScale() end}
		P:Button{L.FRN_SET_RESET, onClick = function() ns:ResetWindow() end}
	end)
