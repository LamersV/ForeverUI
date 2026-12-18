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
		S:WindowOptions(P, {
			-- (turned off at a merchant: the game's window takes over, the merchant stays open)
			enabled = {L.VND_SET_ENABLED, L.VND_SET_ENABLED_TIP,
				function(value) if not value and ns.IsShown() then ns.OpenGameWindow() end end},
			apply = function() ns.ApplyScale() end,
			reset = function() ns:ResetWindow() end,
		})
	end)
