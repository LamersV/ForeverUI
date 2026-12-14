--[[
	ForeverUI - Vendor: the options page (Game > Vendor), declared for the options window
	(Settings/Registry.lua explains the rows). Saved in ForeverUIDB.vendor; everything applies at
	once. (Selling junk, repairing and greying what is known are the Hub's options: Bags > Merchant.)
--]]

local _, F = ...
local ns = F.Vendor
local L = ns.L
local S = F.Settings

S:AddPage({key = "vendor", title = L.VND_PAGE, icon = F.media .. ns.icon:gsub("/", "\\"), group = "game",
	order = 37, domain = "vendor", desc = L.VND_SET_DESC,
	db = function() return ns.db end, defaults = ns.defaults},
	function(P)
		-- (turned off at a merchant: the game's window takes over, the merchant stays open)
		P:Check{"enabled", L.VND_SET_ENABLED, tip = L.VND_SET_ENABLED_TIP,
			apply = function(value) if not value and ns.IsShown() then ns.OpenGameWindow() end end}
		P:Slider{"scale", L.VND_SET_SCALE, 0.8, 1.4, 0.05, percent = true, live = true, tip = L.VND_SET_SCALE_TIP,
			apply = function() ns.ApplyScale() end}
		P:Button{L.VND_SET_RESET, onClick = function() ns:ResetWindow() end}
	end)
