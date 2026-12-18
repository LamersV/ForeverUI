--[[
	ForeverUI - Auction: the prices learned at the auction house, which is the game's window
	(dressed by Blizzard/AuctionHouse.lua).

	Files:
	  Core.lua      this one: the domain, its strings and saved data, the learned prices
	  Tooltip.lua   learning from the game's searches, "Auction: X (2 d ago)" on item tooltips and
	                "Seen: X" under the game's Post button
	  Settings.lua  the options page (Game > Auction house)

	Our own window (buy, sell, my auctions, in place of the game's) was off since 15/12/2026 and
	left on 16/12/2026: Window.lua, Buy.lua, Sell.lua, Mine.lua and the taking over of the game's
	window are in git's history (docs/interfaces/leilao.html).

	Learned prices: the lowest price seen of each item in each search you make, one per day,
	at most DAYS days, by realm and item ID, as a short string ("day:price day:price") in
	ForeverUIDB.auction.prices; entries older than that leave at login, once a day.
--]]

local _, F = ...
local ns = F:NewDomain("Auction", {defer = "timer"})
ns.L = F.L
local L = ns.L

local type, pairs, tonumber, next = type, pairs, tonumber, next
local floor, max = math.floor, math.max
local concat = table.concat
local ReadableNumber, ReadableText = F.ReadableNumber, F.ReadableText

F.AddStrings({
	AHX_DAYS_AGO = "%d d ago",
	AHX_TODAY = "today",
	-- tooltip
	AHX_TIP = "Auction",
	AHX_TIP_AGO = "%s (%s)",
	-- options
	AHX_PAGE = "Auction house",
	AHX_SET_DESC = "The prices learned from your searches in the game's auction house window, on item tooltips and when selling.",
	AHX_SET_SELL_HINT = "Learned price when selling",
	AHX_SET_SELL_HINT_TIP = "In the game's sell pane, under the Post button: the lowest price seen of the item and when, to compare with the price set.",
	AHX_SELL_HINT = "Seen: %s (%s)",
	AHX_SELL_HINT_NONE = "Not seen in your searches yet",
	AHX_SET_TOOLTIP = "Learned price on item tooltips",
	AHX_SET_TOOLTIP_TIP = "\"Auction: price (when)\": the lowest price seen of the item in your searches on this realm, kept 14 days.",
	AHX_SET_FORGET = "Forget the learned prices",
	AHX_SET_FORGET_Q = "Forget every learned auction price (all realms)?",
}, {
	AHX_DAYS_AGO = "há %d d",
	AHX_TODAY = "hoje",
	AHX_TIP = "Leilão",
	AHX_TIP_AGO = "%s (%s)",
	AHX_PAGE = "Casa de leilões",
	AHX_SET_DESC = "Os preços aprendidos nas suas buscas na janela da casa de leilões do jogo, na dica dos itens e na hora de vender.",
	AHX_SET_SELL_HINT = "Preço aprendido ao vender",
	AHX_SET_SELL_HINT_TIP = "Na venda da janela do jogo, sob o botão Anunciar: o menor preço visto do item e quando, para comparar com o preço posto.",
	AHX_SELL_HINT = "Visto: %s (%s)",
	AHX_SELL_HINT_NONE = "Ainda não visto nas suas buscas",
	AHX_SET_TOOLTIP = "Preço aprendido na dica dos itens",
	AHX_SET_TOOLTIP_TIP = "\"Leilão: preço (quando)\": o menor preço visto do item nas suas buscas neste reino, guardado por 14 dias.",
	AHX_SET_FORGET = "Esquecer os preços aprendidos",
	AHX_SET_FORGET_Q = "Esquecer todos os preços de leilão aprendidos (todos os reinos)?",
})

-- our painted icon (the options page): the Buy tab's, as the skin puts it on the game's window, for now
-- (its own painted icon: sheet 79, temp/prompts/icons/79-auction-house.md)
ns.icon = "Media/Micro/micro_auction"

local DAYS = 14 -- the learned prices kept, in days


--[[ Saved data ]]--

ns.defaults = {
	tooltip = true, -- the learned price on item tooltips
	sellHint = true, -- the learned price under the game's sell pane
}

local Prices = {} -- the learned prices of this realm: [itemID] = "day:price day:price"
ns.Prices = Prices

local function Today()
	return floor((GetServerTime and GetServerTime() or time()) / 86400)
end

-- the realm's table of learned prices
local function RealmPrices()
	local realm = ReadableText(GetRealmName and GetRealmName()) or "?"
	local all = ns.db.prices
	local mine = all[realm]
	if type(mine) ~= "table" then
		mine = {}
		all[realm] = mine
	end
	return mine
end

-- Entries older than DAYS leave (each item's oldest day is its first: most are kept untouched).
local function Prune()
	local oldest = Today() - DAYS + 1
	for realm, items in pairs(ns.db.prices) do
		if type(items) ~= "table" then
			ns.db.prices[realm] = nil
		else
			for itemID, text in pairs(items) do
				local first = type(text) == "string" and tonumber(text:match("^(%d+)"))
				if not first then
					items[itemID] = nil
				elseif first < oldest then
					local kept = {}
					for day, price in text:gmatch("(%d+):(%d+)") do
						if tonumber(day) >= oldest then kept[#kept + 1] = day .. ":" .. price end
					end
					items[itemID] = #kept > 0 and concat(kept, " ") or nil
				end
			end
			if next(items) == nil then ns.db.prices[realm] = nil end
		end
	end
	ns.db.pruned = Today()
end

ns:OnLoad(function()
	local saved = F.saved
	saved.auction = F.MergeDefaults(type(saved.auction) == "table" and saved.auction or {}, ns.defaults)
	ns.db = saved.auction
	if type(ns.db.prices) ~= "table" then ns.db.prices = {} end
	if ns.db.pruned ~= Today() then F.Call(Prune) end
	ns:Fire("Loaded")
end)

F.Settings:On("Reset", function()
	if ns.db then F.MergeDefaults(ns.db, ns.defaults) end
end)

-- The lowest price seen of an item today, kept (a lower one of the same day replaces it).
function Prices.Record(itemID, price)
	itemID, price = ReadableNumber(itemID), ReadableNumber(price)
	if not (ns.db and itemID and price and price > 0) then return end
	local items = RealmPrices()
	local today = Today()
	local text = items[itemID]
	if type(text) ~= "string" or text == "" then
		items[itemID] = today .. ":" .. price
		return
	end
	local head, day, last = text:match("^(.-)(%d+):(%d+)$")
	day, last = tonumber(day), tonumber(last)
	if day == today then
		if price < last then items[itemID] = head .. today .. ":" .. price end
		return
	end
	-- a new day: the oldest days beyond DAYS go now
	local entries = {}
	for d, p in text:gmatch("(%d+):(%d+)") do
		if tonumber(d) > today - DAYS then entries[#entries + 1] = d .. ":" .. p end
	end
	entries[#entries + 1] = today .. ":" .. price
	items[itemID] = concat(entries, " ")
end

-- price, days since it was seen (nil when never) of an item on this realm
function Prices.Last(itemID)
	if not (ns.db and type(itemID) == "number") then return nil end
	local realm = ReadableText(GetRealmName and GetRealmName()) or "?"
	local items = ns.db.prices[realm]
	local text = items and items[itemID]
	if type(text) ~= "string" then return nil end
	local day, price = text:match("(%d+):(%d+)$")
	if not day then return nil end
	return tonumber(price), max(0, Today() - tonumber(day))
end

function Prices.Forget()
	if ns.db then ns.db.prices = {} end
end


--[[ Small helpers ]]--

-- money as the game writes it (coins), "" when unknown
function ns.Money(amount)
	amount = ReadableNumber(amount)
	if not amount then return "" end
	return GetMoneyString(amount, true)
end

-- "3 d ago" / "today"
function ns.Ago(days)
	if not days or days < 1 then return L.AHX_TODAY end
	return L.AHX_DAYS_AGO:format(days)
end
