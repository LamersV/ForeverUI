--[[
	ForeverUI - Spellbook: the options page (Game > Spellbook), declared for the options window
	(Settings/Registry.lua explains the rows). Saved in ForeverUIDB.spellbook; everything applies at
	once.
--]]

local _, F = ...
local ns = F.Spellbook
local L = ns.L
local S = F.Settings

S:AddPage({key = "spellbook", title = L.SPB_PAGE, icon = F.media .. ns.icon:gsub("/", "\\"), group = "game",
	order = 34, domain = "spellbook", desc = L.SPB_SET_DESC,
	db = function() return ns.db end, defaults = ns.defaults},
	function(P)
		S:WindowOptions(P, {
			-- (off: ours closes and the skin dresses the game's book at once, if it is on)
			enabled = {L.SPB_SET_ENABLED, L.SPB_SET_ENABLED_TIP, function(value) ns.SetEnabled(value) end},
			apply = function() ns.ApplyScale() end,
			reset = function() ns:ResetWindow() end,
		})
	end)
