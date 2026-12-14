--[[
	ForeverUI - Trainer: the options page (Game > Trainer), declared for the options window
	(Settings/Registry.lua explains the rows). Saved in ForeverUIDB.trainer; everything applies at
	once.
--]]

local _, F = ...
local ns = F.Trainer
local L = ns.L
local S = F.Settings

S:AddPage({key = "trainer", title = L.TRN_PAGE, icon = F.media .. ns.icon:gsub("/", "\\"), group = "game",
	order = 35, domain = "trainer", desc = L.TRN_SET_DESC,
	db = function() return ns.db end, defaults = ns.defaults},
	function(P)
		-- (turned off at a trainer: the game's window takes over, the trainer stays open)
		P:Check{"enabled", L.TRN_SET_ENABLED, tip = L.TRN_SET_ENABLED_TIP,
			apply = function(value) if not value and ns.IsShown() then ns.OpenGameWindow() end end}
		P:Slider{"scale", L.TRN_SET_SCALE, 0.8, 1.4, 0.05, percent = true, live = true, tip = L.TRN_SET_SCALE_TIP,
			apply = function() ns.ApplyScale() end}
		P:Button{L.TRN_SET_RESET, onClick = function() ns:ResetWindow() end}
	end)
