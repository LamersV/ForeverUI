--[[
	ForeverUI - Auction: the learned prices outside our window

	  * learned from the game's window too: while an auctioneer is open and ours is not shown,
	    the results of the game's own searches (the browse list's lowest price per item, an
	    item's or a commodity's auctions) are kept as ours keeps them (Core.lua's Prices). Only
	    read: the game's events, C_AuctionHouse getters
	  * on item tooltips: "Auction: 12g 34s (2 d ago)", the lowest price seen of the item on this
	    realm, on GameTooltip and ItemRefTooltip (TooltipDataProcessor's post call for items).
	    Nothing for an item never seen, nor while the option is off
	  * in the game's sell pane (ItemSellFrame / CommoditiesSellFrame), under its Post button:
	    "Seen: 12g 34s (today)" for the item set to sell, to compare with the price set there.
	    A font string of ours on a frame of ours (a child of AuctionHouseFrame, not of the sell
	    pane: a layout frame that measures its children); the item followed with hooksecurefunc
	    on each pane's SetItem; nothing written on the game's frames or inputs

	Options: Game > Auction house (tooltip, sellHint).
--]]

local _, F = ...
local ns = F.Auction
local L = ns.L
local T = F.Theme

local Prices = ns.Prices
local ReadableNumber = F.ReadableNumber
local floor, min, max = math.floor, math.min, math.max

local function AddPrice(tooltip, data)
	if not (ns.db and ns.db.tooltip) or (tooltip ~= GameTooltip and tooltip ~= ItemRefTooltip) then return end
	local itemID = data and ReadableNumber(data.id)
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


--[[ The sell panes' line ]]--

local hints = {} -- sell pane -> {frame, text}

local function PaneItemID(pane)
	local location = type(pane.GetItem) == "function" and pane:GetItem()
	if not (location and C_Item and C_Item.DoesItemExist and C_Item.DoesItemExist(location)) then return nil end
	return ReadableNumber(C_Item.GetItemID(location))
end

local function PaintHint(pane)
	local hint = hints[pane]
	if not hint then return end
	local itemID = ns.db and ns.db.sellHint and pane:IsShown() and PaneItemID(pane)
	if not itemID then
		hint.frame:Hide()
		return
	end
	local price, days = Prices.Last(itemID)
	if price then
		hint.text:SetText(L.AHX_SELL_HINT:format(ns.Money(price), ns.Ago(days)))
		hint.text:SetTextColor(T.RGBA("text"))
	else
		hint.text:SetText(L.AHX_SELL_HINT_NONE)
		hint.text:SetTextColor(T.RGBA("textMuted"))
	end
	hint.frame:Show()
end

function ns.PaintSellHints()
	for pane in pairs(hints) do F.Call(PaintHint, pane) end
end

local function HintFor(game, pane)
	if not (F.IsFrame(pane) and F.IsFrame(pane.PostButton)) or hints[pane] then return end
	local frame = CreateFrame("Frame", nil, game)
	frame:SetFrameLevel(pane.PostButton:GetFrameLevel() + 1)
	frame:SetSize(1, 1)
	frame:SetPoint("TOP", pane.PostButton, "BOTTOM", 0, -T.space.sm)
	local text = frame:CreateFontString(nil, "OVERLAY")
	text:SetFontObject(T.font.Small)
	text:SetPoint("TOP")
	frame:Hide()
	hints[pane] = {frame = frame, text = text}
	if type(pane.SetItem) == "function" then
		hooksecurefunc(pane, "SetItem", function(self) F.Call(PaintHint, self) end)
	end
	pane:HookScript("OnShow", function(self) F.Call(PaintHint, self) end)
	pane:HookScript("OnHide", function() frame:Hide() end)
end


--[[ Learning from the game's window ]]--

local AH = C_AuctionHouse

local function Learning()
	return not (ns.IsShown and ns.IsShown())
end

local function LearnBrowse()
	if not Learning() then return end
	local ok, results = pcall(AH.GetBrowseResults)
	if not (ok and type(results) == "table") then return end
	for _, result in ipairs(results) do
		local key = result.itemKey
		if type(key) == "table" then Prices.Record(key.itemID, result.minPrice) end
	end
	ns.PaintSellHints()
end

local function LearnCommodity(_, itemID)
	itemID = ReadableNumber(itemID)
	if not (itemID and Learning()) then return end
	local count = ReadableNumber(AH.GetNumCommoditySearchResults(itemID)) or 0
	local lowest
	for i = 1, count do
		local r = AH.GetCommoditySearchResultInfo(itemID, i)
		local unit = r and ReadableNumber(r.unitPrice)
		if unit then lowest = min(lowest or unit, unit) end
	end
	if lowest then
		Prices.Record(itemID, lowest)
		ns.PaintSellHints()
	end
end

local function LearnItem(_, itemKey)
	if not (type(itemKey) == "table" and Learning()) then return end
	local count = ReadableNumber(AH.GetNumItemSearchResults and AH.GetNumItemSearchResults(itemKey)) or 0
	local lowest
	for i = 1, count do
		local r = AH.GetItemSearchResultInfo(itemKey, i)
		local buyout = r and ReadableNumber(r.buyoutAmount)
		if buyout then
			local unit = floor(buyout / max(ReadableNumber(r.quantity) or 1, 1))
			lowest = min(lowest or unit, unit)
		end
	end
	if lowest then
		Prices.Record(itemKey.itemID, lowest)
		ns.PaintSellHints()
	end
end

-- (a burst of browse pages read once)
local function BrowseSoon()
	ns:Defer("learnBrowse", function() F.Call(LearnBrowse) end, 0.3)
end

local LEARN = {
	AUCTION_HOUSE_BROWSE_RESULTS_UPDATED = BrowseSoon,
	AUCTION_HOUSE_BROWSE_RESULTS_ADDED = BrowseSoon,
	COMMODITY_SEARCH_RESULTS_UPDATED = LearnCommodity,
	ITEM_SEARCH_RESULTS_UPDATED = LearnItem,
}

local learning = false

local function Listen(on)
	if on == learning or not AH then return end
	learning = on
	for event, handler in pairs(LEARN) do
		if on then F:RegisterEvent(event, handler) else F:UnregisterEvent(event, handler) end
	end
end

F:RegisterEvent("AUCTION_HOUSE_SHOW", function() Listen(true) end)
F:RegisterEvent("AUCTION_HOUSE_CLOSED", function() Listen(false) end)

ns:On("Loaded", function()
	F.SkinKit.WhenLoaded("Blizzard_AuctionHouseUI", function()
		local game = _G.AuctionHouseFrame
		if not F.IsFrame(game) then return end
		HintFor(game, game.ItemSellFrame)
		HintFor(game, game.CommoditiesSellFrame)
	end)
end)
