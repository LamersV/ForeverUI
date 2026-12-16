--[[
	ForeverUI - Auction: the options page (Game > Auction house), declared for the options
	window (Settings/Registry.lua explains the rows). Saved in ForeverUIDB.auction; everything
	applies at once. The learned prices are data, not options: "Forget" clears them.
--]]

local _, F = ...
local ns = F.Auction
local L = ns.L
local S = F.Settings

S:AddPage({key = "auction", title = L.AHX_PAGE, icon = F.media .. ns.icon:gsub("/", "\\"), group = "game",
	order = 60, domain = "auction", desc = L.AHX_SET_DESC,
	db = function() return ns.db end, defaults = ns.defaults},
	function(P)
		P:Check{"tooltip", L.AHX_SET_TOOLTIP, tip = L.AHX_SET_TOOLTIP_TIP}
		P:Check{"sellHint", L.AHX_SET_SELL_HINT, tip = L.AHX_SET_SELL_HINT_TIP, apply = function() ns.PaintSellHints() end}
		local own = P:Check{"enabled", L.AHX_SET_ENABLED, tip = L.AHX_SET_ENABLED_TIP,
			apply = function(value) if not value then ns.Disable() end end}
		P:Check{"undercut", L.AHX_SET_UNDERCUT, tip = L.AHX_SET_UNDERCUT_TIP, parent = own}
		P:Slider{"scale", L.AHX_SET_SCALE, 0.8, 1.4, 0.05, percent = true, live = true, tip = L.AHX_SET_SCALE_TIP,
			apply = function() ns.ApplyScale() end}
		P:Button{L.AHX_SET_RESET, onClick = function() ns:ResetWindow() end}
		P:Button{L.AHX_SET_FORGET, onClick = function()
			F.UI.Confirm({text = L.AHX_SET_FORGET_Q, accept = L.AHX_SET_FORGET, danger = true,
				onAccept = function() ns.Prices.Forget() end})
		end}
	end)
