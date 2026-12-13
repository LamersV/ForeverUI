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
		P:Check{"enabled", L.CRF_SET_ENABLED, tip = L.CRF_SET_ENABLED_TIP,
			apply = function(value) if not value and ns.IsShown and ns.IsShown() then ns.OpenGameWindow() end end}
		P:Slider{"scale", L.CRF_SET_SCALE, 0.8, 1.4, 0.05, percent = true, live = true, tip = L.CRF_SET_SCALE_TIP,
			apply = function() ns.ApplyScale() end}
		P:Button{L.CRF_SET_RESET, onClick = function() ns:ResetWindow() end}
	end)
