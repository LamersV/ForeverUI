--[[
	ForeverUI - Auction: the learned price on item tooltips

	"Auction: 12g 34s (2 d ago)": the lowest price seen of the item in your searches on this
	realm (Core.lua's Prices), on GameTooltip and ItemRefTooltip, the way the addon's other item
	lines are added (TooltipDataProcessor's post call for items). Option: Game > Auction house.
	Nothing is added for an item never seen, nor while the option is off.
--]]

local _, F = ...
local ns = F.Auction
local L = ns.L
local T = F.Theme

local Prices = ns.Prices

local function AddPrice(tooltip, data)
	if not (ns.db and ns.db.tooltip) or (tooltip ~= GameTooltip and tooltip ~= ItemRefTooltip) then return end
	local itemID = data and F.ReadableNumber(data.id)
	if not itemID then return end
	local price, days = Prices.Last(itemID)
	if not price then return end
	local r, g, b = T.RGBA("title")
	local tr, tg, tb = T.RGBA("text")
	tooltip:AddDoubleLine(L.AHX_TIP, L.AHX_TIP_AGO:format(ns.Money(price), ns.Ago(days)), r, g, b, tr, tg, tb)
end

F:RegisterEventOnce("PLAYER_LOGIN", function()
	if not (TooltipDataProcessor and Enum.TooltipDataType and Enum.TooltipDataType.Item) then return end
	TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, F:Track("tooltip:auction-price", AddPrice))
end)
