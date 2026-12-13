--[[
	ForeverUI - Mailbox: the options page (Social > Mailbox), declared for the options window
	(Settings/Registry.lua explains the rows). Saved in ForeverUIDB.mailbox; everything applies at
	once.
--]]

local _, F = ...
local ns = F.Mailbox
local L = ns.L
local S = F.Settings

S:AddPage({key = "mailbox", title = L.MBX_PAGE, icon = F.media .. ns.icon:gsub("/", "\\"), group = "social",
	order = 30, domain = "mailbox", desc = L.MBX_SET_DESC,
	db = function() return ns.db end, defaults = ns.defaults},
	function(P)
		-- (turned off at a mailbox: the game's window takes over, the mail stays open)
		P:Check{"enabled", L.MBX_SET_ENABLED, tip = L.MBX_SET_ENABLED_TIP,
			apply = function(value) if not value and ns.IsShown() then ns.OpenGameWindow() end end}
		P:Check{"summary", L.MBX_SET_SUMMARY, tip = L.MBX_SET_SUMMARY_TIP}
		P:Slider{"scale", L.MBX_SET_SCALE, 0.8, 1.4, 0.05, percent = true, live = true, tip = L.MBX_SET_SCALE_TIP,
			apply = function() ns.ApplyScale() end}
		P:Button{L.MBX_SET_RESET, onClick = function() ns:ResetWindow() end}
	end)
