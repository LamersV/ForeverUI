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
		S:WindowOptions(P, {
			-- (turned off at a trainer: the game's window takes over, the trainer stays open)
			enabled = {L.TRN_SET_ENABLED, L.TRN_SET_ENABLED_TIP,
				function(value) if not value and ns.IsShown() then ns.OpenGameWindow() end end},
			apply = function() ns.ApplyScale() end,
			reset = function() ns:ResetWindow() end,
		})
	end)
