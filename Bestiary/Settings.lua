--[[
	ForeverUI - Bestiary: the options page (Game > Inspect and bestiary), declared for the options
	window (Settings/Registry.lua explains the rows). Saved in ForeverUIDB.bestiary; everything
	applies at once.
--]]

local _, F = ...
local ns = F.Bestiary
local L = ns.L
local S = F.Settings

S:AddPage({key = "bestiary", title = L.PAGE_BESTIARY, icon = F.media .. ns.icon:gsub("/", "\\"), group = "game",
	order = 50, domain = "bestiary", desc = L.BES_SET_DESC,
	db = function() return ns.db end, defaults = ns.defaults},
	function(P)
		P:Check{"learn", L.BES_SET_LEARN, tip = L.BES_SET_LEARN_TIP, apply = function() ns.Learn.Apply() end}
		P:Check{"friendly", L.BES_SET_FRIENDLY, tip = L.BES_SET_FRIENDLY_TIP}
		P:Check{"menu", L.BES_SET_MENU, tip = L.BES_SET_MENU_TIP}
		P:Check{"follow", L.BES_FOLLOW, tip = L.BES_FOLLOW_TIP}
		P:Check{"playerGear", L.BES_SET_GEAR, tip = L.BES_SET_GEAR_TIP, apply = function() ns.SyncPlayerGear() end}
		P:Button{L.BES_SET_RESET_WINDOW, onClick = function() ns:ResetWindow() end}
		P:Button{L.BES_SET_FORGET, onClick = function() ns:ConfirmForgetAll() end}
		P:Note(L.BES_SET_KEYBIND)
	end)
