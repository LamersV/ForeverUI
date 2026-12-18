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
		S:WindowOptions(P, {
			-- (turned off at a mailbox: the game's window takes over, the mail stays open)
			enabled = {L.MBX_SET_ENABLED, L.MBX_SET_ENABLED_TIP,
				function(value) if not value and ns.IsShown() then ns.OpenGameWindow() end end},
			rows = function()
				P:Check{"summary", L.MBX_SET_SUMMARY, tip = L.MBX_SET_SUMMARY_TIP}
			end,
			apply = function() ns.ApplyScale() end,
			reset = function() ns:ResetWindow() end,
		})
	end)
