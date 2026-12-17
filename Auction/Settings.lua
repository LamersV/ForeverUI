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
		P:Button{L.AHX_SET_FORGET, onClick = function()
			F.UI.Confirm({text = L.AHX_SET_FORGET_Q, accept = L.AHX_SET_FORGET, danger = true,
				onAccept = function() ns.Prices.Forget() end})
		end}
	end)
