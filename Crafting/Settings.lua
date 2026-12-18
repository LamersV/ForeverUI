--[[
	ForeverUI - Crafting: the options page (Game > Crafting), declared for the options window
	(Settings/Registry.lua explains the rows). Saved in ForeverUIDB.crafting; everything applies
	at once. (The leveling guide and the shopping list are the Hub's: Interface > Professions.)
--]]

local _, F = ...
local ns = F.Crafting
local L = ns.L
local S = F.Settings

S:AddPage({key = "crafting", title = L.CRF_PAGE, icon = F.media .. ns.icon:gsub("/", "\\"), group = "game",
	order = 40, domain = "crafting", desc = L.CRF_SET_DESC,
	db = function() return ns.db end, defaults = ns.defaults},
	function(P)
		S:WindowOptions(P, {
			enabled = {L.CRF_SET_ENABLED, L.CRF_SET_ENABLED_TIP,
				function(value) if not value and ns.IsShown and ns.IsShown() then ns.OpenGameWindow() end end},
			apply = function() ns.ApplyScale() end,
			reset = function() ns:ResetWindow() end,
		})
	end)
