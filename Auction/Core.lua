--[[
	ForeverUI - Auction: our own auction house window, in place of the game's while an
	auctioneer is open (docs/interfaces/leilao.html).

	Files:
	  Core.lua      this one: the domain, its strings and saved data, the learned prices, the
	                queries and actions (each from a click), the events while the window is open,
	                taking the game's window over, the command
	  Window.lua    the window: title bar (status, money, "Game window"), the side tabs
	  Buy.lua       Buy: search (recent, favourites), the categories, the results, buying
	  Sell.lua      Sell: the items in the bags, the price asked of the server, posting
	  Mine.lua      My auctions: your auctions (cancel) and your bids
	  Tooltip.lua   "Auction: X (2 d ago)" on item tooltips, from the learned prices
	  Settings.lua  the options page (Game > Auction house)

	This client has the modern auction house (Blizzard_AuctionHouseUI, C_AuctionHouse: browse
	by item, commodities bought by quantity in two steps, items one auction at a time); its
	Camelot part only changes the categories.

	Taking over. AuctionHouseFrame's OnHide ends the interaction (C_AuctionHouse.
	CloseAuctionHouse), so it cannot be hidden while we work: it stays shown, made invisible at
	once when it opens (alpha 0 and a scale of TINY, so its rows neither show nor take the mouse)
	and ours opens. Its scale is held by a hook on SetScale (the frame mover puts its own back),
	and both come back when it closes or when "Game window" in our title bar shows it as it is
	(dressed by Blizzard/AuctionHouse.lua). Walking away, Escape or the game closing it (its
	OnHide, AUCTION_HOUSE_CLOSED) closes ours; closing ours closes it (the next frame: never
	inside Escape's own pass). A "ForeverUI" link on the game's window comes back to ours. Nothing
	is written on the game's frames: our state lives here.

	Every action is a click: a search, buying (a commodity: StartCommoditiesPurchase, then our
	dialog with the price the server quoted, then ConfirmCommoditiesPurchase; an item: handed over
	to the game's window, PlaceBid being protected here: ns.BuyItem), posting (PostItem / PostCommodity; when the game asks to confirm, our dialog
	in place of its popup) and cancelling (our dialog with the cost). Nothing scans by itself;
	a query waits for the server's limit (IsThrottledMessageSystemReady).

	Performance: closed, nothing runs. The auction events are registered when the window opens
	and dropped when it closes; the pages read the results once per burst.

	Learned prices: the lowest price seen of each item in each search you make, one per day,
	at most DAYS days, by realm and item ID, as a short string ("day:price day:price") in
	ForeverUIDB.auction.prices; entries older than that leave at login, once a day.
--]]

local _, F = ...
local ns = F:NewDomain("Auction", {defer = "timer"})
ns.L = F.L
local L = ns.L
local T = F.Theme

local type, ipairs, pairs, pcall, tonumber, next = type, ipairs, pairs, pcall, tonumber, next
local floor, max, abs = math.floor, math.max, math.abs
local tinsert, tremove, concat = table.insert, table.remove, table.concat
local ReadableNumber, ReadableText, Readable = F.ReadableNumber, F.ReadableText, F.Readable

F.AddStrings({
	AHX_CMD = "your auction house window (at an auctioneer); /foui ah game shows the game's",
	AHX_TITLE = "Auction House",
	AHX_TAB_BUY = "Buy",
	AHX_TAB_SELL = "Sell",
	AHX_TAB_MINE = "My auctions",
	AHX_GAME_WINDOW = "Game window",
	AHX_GAME_WINDOW_TIP = "The game's auction house window as it is (the WoW Token, the game's filters). Back to ours: the \"ForeverUI\" link on it, or /foui ah.",
	AHX_BACK_TO_OURS = "ForeverUI",
	AHX_BACK_TO_OURS_TIP = "Back to ForeverUI's auction house window.",
	AHX_NOT_OPEN = "Talk to an auctioneer to open the auction house.",
	AHX_BUSY = "The auction house is busy with your last request: try again in a moment.",
	AHX_SEARCHING = "Searching...",
	AHX_WAITING = "Waiting for the server...",
	AHX_FAILED = "The game did not allow it now.",
	AHX_BLOCKED = "The game does not let an addon do that here.",
	AHX_BLOCKED_TITLE = "Blocked by the game",
	AHX_ITEM_GAME_TITLE = "Buy in the game window",
	AHX_BLOCKED_Q = "The game does not let an addon do that here (%s).\n\nOpen the game's auction house window to finish it there?",
	-- time left
	AHX_TIME_SHORT = "< 30 min",
	AHX_TIME_MEDIUM = "30 min - 2 h",
	AHX_TIME_LONG = "2 - 12 h",
	AHX_TIME_VERY_LONG = "> 12 h",
	AHX_HOURS = "%d h",
	AHX_MINUTES = "%d min",
	AHX_DAYS_AGO = "%d d ago",
	AHX_TODAY = "today",
	-- buying
	AHX_BUY_Q = "Buy %s for %s?",
	AHX_BID_Q = "Bid %s on %s?",
	AHX_BUY = "Buy",
	AHX_ITEM_GAME_Q = "The game does not let an addon buy or bid on an item.\n\nOpen the game's auction house with %s in its search? There: Enter, the item, then Buyout or Bid.",
	AHX_BID = "Bid",
	AHX_PRICE_UP = "The price went up since the search: %s more in all.",
	AHX_PRICE_GONE = "Those auctions are gone or the price changed too much: search again.",
	AHX_BOUGHT = "Bought.",
	AHX_BUY_FAILED = "The purchase failed: search again.",
	AHX_QUOTE = "Asking the server for the price...",
	-- selling
	AHX_POST_Q = "The game asks you to confirm this auction (its price is far from the usual one). Post it?",
	AHX_POST = "Post",
	AHX_POSTED = "Auction posted.",
	-- cancelling
	AHX_CANCEL_Q = "Cancel the auction of %s?",
	AHX_CANCEL_COST_Q = "Cancel the auction of %s? It costs %s.",
	AHX_CANCEL = "Cancel auction",
	AHX_CANCELLED = "Auction cancelled.",
	-- tooltip
	AHX_TIP = "Auction",
	AHX_TIP_AGO = "%s (%s)",
	-- options
	AHX_PAGE = "Auction house",
	AHX_SET_DESC = "The prices learned from your searches in the auction house (the game's window or ours), on item tooltips and when selling; and ForeverUI's own window, off unless turned on.",
	AHX_SET_ENABLED = "Our auction house window",
	AHX_SET_ENABLED_TIP = "Talking to an auctioneer opens ForeverUI's window instead of the game's. The game does not let an addon buy an item there: that goes back to the game's window. Off (the default): the game's window, dressed by the skin if on.",
	AHX_SET_SELL_HINT = "Learned price when selling",
	AHX_SET_SELL_HINT_TIP = "In the game's sell pane, under the Post button: the lowest price seen of the item and when, to compare with the price set.",
	AHX_SELL_HINT = "Seen: %s (%s)",
	AHX_SELL_HINT_NONE = "Not seen in your searches yet",
	AHX_SET_TOOLTIP = "Learned price on item tooltips",
	AHX_SET_TOOLTIP_TIP = "\"Auction: price (when)\": the lowest price seen of the item in your searches on this realm, kept 14 days.",
	AHX_SET_UNDERCUT = "Suggest the lowest price minus 1",
	AHX_SET_UNDERCUT_TIP = "Selling, the price starts 1 copper (1 silver where copper is not taken) under the cheapest auction found. Off: the same price.",
	AHX_SET_SCALE = "Window size",
	AHX_SET_SCALE_TIP = "The whole window, texts and rows included, larger or smaller.",
	AHX_SET_RESET = "Reset the window's place and size",
	AHX_SET_FORGET = "Forget the learned prices",
	AHX_SET_FORGET_Q = "Forget every learned auction price (all realms)?",
}, {
	AHX_CMD = "a janela da casa de leilões (num leiloeiro); /foui ah jogo mostra a do jogo",
	AHX_TITLE = "Casa de Leilões",
	AHX_TAB_BUY = "Comprar",
	AHX_TAB_SELL = "Vender",
	AHX_TAB_MINE = "Meus leilões",
	AHX_GAME_WINDOW = "Janela do jogo",
	AHX_GAME_WINDOW_TIP = "A janela da casa de leilões do jogo como ela é (a Ficha de WoW, os filtros do jogo). Para voltar à nossa: o link \"ForeverUI\" nela, ou /foui ah.",
	AHX_BACK_TO_OURS = "ForeverUI",
	AHX_BACK_TO_OURS_TIP = "Volta para a janela de leilões do ForeverUI.",
	AHX_NOT_OPEN = "Fale com um leiloeiro para abrir a casa de leilões.",
	AHX_BUSY = "A casa de leilões ainda está atendendo o seu último pedido: tente de novo daqui a pouco.",
	AHX_SEARCHING = "Buscando...",
	AHX_WAITING = "Esperando o servidor...",
	AHX_FAILED = "O jogo não deixou agora.",
	AHX_BLOCKED = "O jogo não deixa um addon fazer isso aqui.",
	AHX_BLOCKED_TITLE = "Bloqueado pelo jogo",
	AHX_ITEM_GAME_TITLE = "Comprar na janela do jogo",
	AHX_BLOCKED_Q = "O jogo não deixa um addon fazer isso aqui (%s).\n\nAbrir a janela da casa de leilões do jogo para terminar por lá?",
	AHX_TIME_SHORT = "< 30 min",
	AHX_TIME_MEDIUM = "30 min - 2 h",
	AHX_TIME_LONG = "2 - 12 h",
	AHX_TIME_VERY_LONG = "> 12 h",
	AHX_HOURS = "%d h",
	AHX_MINUTES = "%d min",
	AHX_DAYS_AGO = "há %d d",
	AHX_TODAY = "hoje",
	AHX_BUY_Q = "Comprar %s por %s?",
	AHX_BID_Q = "Dar um lance de %s em %s?",
	AHX_BUY = "Comprar",
	AHX_ITEM_GAME_Q = "O jogo não deixa um addon comprar nem dar lance num item.\n\nAbrir a casa de leilões do jogo com %s na busca? Lá: Enter, o item e Arrematar ou Dar lance.",
	AHX_BID = "Dar lance",
	AHX_PRICE_UP = "O preço subiu desde a busca: %s a mais no total.",
	AHX_PRICE_GONE = "Esses leilões acabaram ou o preço mudou demais: busque de novo.",
	AHX_BOUGHT = "Comprado.",
	AHX_BUY_FAILED = "A compra falhou: busque de novo.",
	AHX_QUOTE = "Pedindo o preço ao servidor...",
	AHX_POST_Q = "O jogo pede para confirmar este leilão (o preço está longe do normal). Pôr à venda?",
	AHX_POST = "Pôr à venda",
	AHX_POSTED = "Leilão posto à venda.",
	AHX_CANCEL_Q = "Cancelar o leilão de %s?",
	AHX_CANCEL_COST_Q = "Cancelar o leilão de %s? Custa %s.",
	AHX_CANCEL = "Cancelar leilão",
	AHX_CANCELLED = "Leilão cancelado.",
	AHX_TIP = "Leilão",
	AHX_TIP_AGO = "%s (%s)",
	AHX_PAGE = "Casa de leilões",
	AHX_SET_DESC = "Os preços aprendidos nas suas buscas na casa de leilões (na janela do jogo ou na nossa), na dica dos itens e na hora de vender; e a janela própria do ForeverUI, desligada a menos que você ligue.",
	AHX_SET_ENABLED = "Nossa janela de leilões",
	AHX_SET_ENABLED_TIP = "Falar com um leiloeiro abre a janela do ForeverUI no lugar da do jogo. O jogo não deixa um addon comprar um item por ela: isso volta para a janela do jogo. Desligado (o padrão): a janela do jogo, com a skin se ligada.",
	AHX_SET_SELL_HINT = "Preço aprendido ao vender",
	AHX_SET_SELL_HINT_TIP = "Na venda da janela do jogo, sob o botão Anunciar: o menor preço visto do item e quando, para comparar com o preço posto.",
	AHX_SELL_HINT = "Visto: %s (%s)",
	AHX_SELL_HINT_NONE = "Ainda não visto nas suas buscas",
	AHX_SET_TOOLTIP = "Preço aprendido na dica dos itens",
	AHX_SET_TOOLTIP_TIP = "\"Leilão: preço (quando)\": o menor preço visto do item nas suas buscas neste reino, guardado por 14 dias.",
	AHX_SET_UNDERCUT = "Sugerir o menor preço menos 1",
	AHX_SET_UNDERCUT_TIP = "Ao vender, o preço começa 1 cobre (1 prata onde o cobre não vale) abaixo do leilão mais barato achado. Desligado: o mesmo preço.",
	AHX_SET_SCALE = "Tamanho da janela",
	AHX_SET_SCALE_TIP = "A janela inteira, com textos e linhas, maior ou menor.",
	AHX_SET_RESET = "Voltar a janela ao lugar e tamanho iniciais",
	AHX_SET_FORGET = "Esquecer os preços aprendidos",
	AHX_SET_FORGET_Q = "Esquecer todos os preços de leilão aprendidos (todos os reinos)?",
})

-- our painted icon (the window's medallion, the options page): the Buy tab's for now
-- (temp/prompts/icons/79-auction-house.md asks for one of its own)
ns.icon = "Media/Tabs/auction_buy"

local DAYS = 14 -- the learned prices kept, in days
local TINY = 0.001 -- the game's window while ours is open: no size, so its rows take no mouse
local RECENT = 10 -- searches remembered

ns.Sorts = {} -- the server's sort orders, made when the auction house loads (Enum)


--[[ Saved data ]]--

ns.defaults = {
	enabled = false, -- our window in place of the game's at an auctioneer (off since 15/12: the game's is used)
	tab = "buy", -- the last page: buy, sell or mine
	categories = true, -- the categories' column shown
	usable = false, -- searches: only what you can use
	tooltip = true, -- the learned price on item tooltips
	sellHint = true, -- the learned price under the game's sell pane
	undercut = true, -- selling: the cheapest price minus 1
	duration = 2, -- selling: 1, 2 or 3 (the game's durations)
	sort = "price", -- the results' column
	desc = false,
	recent = {}, -- the last searches, newest first
	scale = 1,
	positions = {},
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

-- the time an auction has left: its band (Enum.AuctionHouseTimeLeftBand) or its seconds
function ns.TimeLeft(band, seconds)
	seconds = ReadableNumber(seconds)
	if seconds and seconds > 0 then
		if seconds >= 3600 then return L.AHX_HOURS:format(floor(seconds / 3600 + 0.5)) end
		return L.AHX_MINUTES:format(max(1, floor(seconds / 60 + 0.5)))
	end
	local bands = Enum.AuctionHouseTimeLeftBand
	band = Readable(band)
	if not (bands and band) then return "" end
	if band == bands.Short then return T.Paint("danger", L.AHX_TIME_SHORT) end
	if band == bands.Medium then return L.AHX_TIME_MEDIUM end
	if band == bands.Long then return L.AHX_TIME_LONG end
	if band == bands.VeryLong then return L.AHX_TIME_VERY_LONG end
	return ""
end

-- a sort key for a time left (seconds or band)
function ns.TimeOrder(band, seconds)
	seconds = ReadableNumber(seconds)
	if seconds then return seconds end
	return (ReadableNumber(band) or 9) * 100000
end

-- the name, icon, quality, commodity flag of an item key (asked of the server when unknown:
-- ITEM_KEY_ITEM_INFO_RECEIVED follows); nil while it is not known
local keyInfo = setmetatable({}, {__mode = "k"})
function ns.KeyInfo(itemKey)
	if type(itemKey) ~= "table" then return nil end
	local info = keyInfo[itemKey]
	if info then return info end
	local ok, got = pcall(C_AuctionHouse.GetItemKeyInfo, itemKey)
	if not ok or type(got) ~= "table" then return nil end
	info = {
		name = ReadableText(got.itemName),
		icon = ReadableNumber(got.iconFileID),
		quality = ReadableNumber(got.quality),
		commodity = Readable(got.isCommodity) == true,
		equipment = Readable(got.isEquipment) == true,
	}
	if not info.name then return nil end
	keyInfo[itemKey] = info
	return info
end

-- a quality's colour as "|cffxxxxxx"
function ns.QualityHex(quality)
	local color = quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
	return color and color.hex or T.Hex("text")
end

-- the item's tooltip on a row (a link when there is one, else by its key)
function ns.ItemTip(owner, link, itemKey)
	GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
	if type(link) == "string" and not F.IsSecret(link) then
		GameTooltip:SetHyperlink(link)
	elseif type(itemKey) == "table" and GameTooltip.SetItemKey then
		pcall(GameTooltip.SetItemKey, GameTooltip, itemKey.itemID, itemKey.itemLevel, itemKey.itemSuffix)
	elseif type(itemKey) == "table" then
		GameTooltip:SetItemByID(itemKey.itemID)
	end
	GameTooltip:Show()
end

-- a short status line in the window's title bar (Window.lua), token: its colour
function ns.Status(text, token)
	ns:Fire("Status", text, token)
end

-- copper is taken by this auction house (else prices go in silver)
function ns.Copper()
	return not (C_AuctionHouse.SupportsCopperValues and not C_AuctionHouse.SupportsCopperValues())
end


--[[ The auction house's state ]]--

local open = false -- an auctioneer is open (AUCTION_HOUSE_SHOW .. AUCTION_HOUSE_CLOSED)

function ns.IsAtAuctioneer()
	return open
end

-- the server takes a request now (it answers one at a time); when not, a line says so
function ns.Ready(quiet)
	if not open then
		if not quiet then ns.Status(L.AHX_NOT_OPEN, "warning") end
		return false
	end
	if C_AuctionHouse.IsThrottledMessageSystemReady and not C_AuctionHouse.IsThrottledMessageSystemReady() then
		if not quiet then ns.Status(L.AHX_BUSY, "warning") end
		return false
	end
	return true
end

local function MakeSorts()
	local order = Enum.AuctionHouseSortOrder
	if not order or ns.Sorts.browse then return end
	ns.Sorts.browse = {{sortOrder = order.Price, reverseSort = false}, {sortOrder = order.Name, reverseSort = false}}
	ns.Sorts.items = {{sortOrder = order.Buyout, reverseSort = false}, {sortOrder = order.Bid, reverseSort = false}}
	ns.Sorts.owned = {{sortOrder = order.Name, reverseSort = false}, {sortOrder = order.Price, reverseSort = false}}
end

-- the quality filters (all of them), and "usable only" when asked
local function Filters()
	local list = {}
	local enum = Enum.AuctionHouseFilter
	if not enum then return list end
	for _, key in ipairs({"PoorQuality", "CommonQuality", "UncommonQuality", "RareQuality", "EpicQuality",
		"LegendaryQuality", "ArtifactQuality"}) do
		if enum[key] then list[#list + 1] = enum[key] end
	end
	if ns.db.usable and enum.UsableOnly then list[#list + 1] = enum.UsableOnly end
	return list
end

local function Remember(text)
	if text == "" then return end
	local recent = ns.db.recent
	for i = #recent, 1, -1 do
		if recent[i] == text then tremove(recent, i) end
	end
	tinsert(recent, 1, text)
	for i = #recent, RECENT + 1, -1 do recent[i] = nil end
end

-- A search of the whole house (text and a category of AuctionCategories, both optional):
-- AUCTION_HOUSE_BROWSE_RESULTS_UPDATED follows. false when the server cannot take it now.
function ns.Browse(text, category)
	if not ns.Ready() then return false end
	MakeSorts()
	text = (text or ""):match("^%s*(.-)%s*$")
	local filters = Filters()
	if category and category.implicitFilter then filters[#filters + 1] = category.implicitFilter end
	local query = {searchString = text, sorts = ns.Sorts.browse, minLevel = 0, maxLevel = 0, filters = filters,
		itemClassFilters = category and category.filters or nil}
	local ok = pcall(C_AuctionHouse.SendBrowseQuery, query)
	if not ok then
		ns.Status(L.AHX_FAILED, "danger")
		return false
	end
	Remember(text)
	ns.Status(L.AHX_SEARCHING)
	return true
end

function ns.SearchFavorites()
	if not ns.Ready() then return false end
	MakeSorts()
	if not pcall(C_AuctionHouse.SearchForFavorites, ns.Sorts.browse) then return false end
	ns.Status(L.AHX_SEARCHING)
	return true
end

-- the auctions of one item: COMMODITY_SEARCH_RESULTS_UPDATED or ITEM_SEARCH_RESULTS_UPDATED
-- follows. bySell: the sell search (equipment of any item level, as the game's sell page asks)
function ns.SearchItem(itemKey, bySell)
	if not ns.Ready() then return false end
	MakeSorts()
	local ok
	if bySell then
		ok = pcall(C_AuctionHouse.SendSellSearchQuery, itemKey, ns.Sorts.items, false)
	else
		ok = pcall(C_AuctionHouse.SendSearchQuery, itemKey, ns.Sorts.items, false)
	end
	if not ok then return false end
	ns.Status(L.AHX_SEARCHING)
	return true
end

-- your auctions and your bids (OWNED_AUCTIONS_UPDATED, BIDS_UPDATED follow)
function ns.QueryMine()
	if not ns.Ready(true) then return false end
	MakeSorts()
	pcall(C_AuctionHouse.QueryOwnedAuctions, ns.Sorts.owned)
	-- (the auctions you bid on: the game's list, kept by its own code)
	local bids = type(_G.g_activeBidAuctionIDs) == "table" and _G.g_activeBidAuctionIDs or {}
	pcall(C_AuctionHouse.QueryBids, ns.Sorts.owned, bids)
	return true
end

-- the next page of a result the server sent in parts (a click on "More")
function ns.More(kind, key)
	if not ns.Ready() then return end
	if kind == "browse" then
		pcall(C_AuctionHouse.RequestMoreBrowseResults)
	elseif kind == "commodity" then
		pcall(C_AuctionHouse.RequestMoreCommoditySearchResults, key)
	elseif kind == "item" then
		pcall(C_AuctionHouse.RequestMoreItemSearchResults, key)
	end
	ns.Status(L.AHX_SEARCHING)
end

function ns.ToggleFavorite(itemKey)
	if type(itemKey) ~= "table" then return end
	local on = C_AuctionHouse.IsFavoriteItem(itemKey)
	if not on and C_AuctionHouse.HasMaxFavorites and C_AuctionHouse.HasMaxFavorites() then return end
	pcall(C_AuctionHouse.SetFavoriteItem, itemKey, not on)
	ns:Fire("Favorites")
end


--[[ The game's actions ]]--

-- Buying, posting and cancelling call the game by name inside a closure: a protected function
-- called through pcall itself is reported only as "UNKNOWN()". The game fires
-- ADDON_ACTION_BLOCKED inside the refused call (handled below): Act then returns false, "blocked".
local acting -- the action being called, while Act runs
local refusedBy -- the function the game refused during it
local lastAction, lastActionAt -- in case the event comes after the call

local function Act(name, call)
	acting, refusedBy = name, nil
	lastAction, lastActionAt = name, GetTime()
	local ok, a, b = pcall(call)
	acting = nil
	if refusedBy then return false, "blocked" end
	return ok, a, b
end

-- The game refused one: our dialog offers its own window, where the purchase works.
local function Refused(name)
	F.UI.Confirm({title = L.AHX_BLOCKED_TITLE, text = L.AHX_BLOCKED_Q:format(name or "?"), accept = L.AHX_GAME_WINDOW,
		medallion = ns.icon, onAccept = function() ns.OpenGameWindow() end})
end

local function Failed(why, name)
	if why == "blocked" then
		ns.Status(L.AHX_BLOCKED, "danger")
		Refused(refusedBy or name)
	else
		ns.Status(L.AHX_FAILED, "danger")
	end
end


--[[ Buying ]]--

local buying -- the commodity purchase waiting for the server's price: {itemID, quantity, total, name}

-- A commodity, quantity of it, total: the preview from the results. Asks the server for the
-- real price (StartCommoditiesPurchase); our dialog shows it (COMMODITY_PRICE_UPDATED).
function ns.BuyCommodity(itemID, quantity, total, name)
	if not (itemID and quantity and quantity > 0) or not ns.Ready() then return end
	buying = {itemID = itemID, quantity = quantity, total = total or 0, name = name or ""}
	local unit = total and floor(total / quantity) or nil
	local ok, why = Act("StartCommoditiesPurchase", function() C_AuctionHouse.StartCommoditiesPurchase(itemID, quantity, unit) end)
	if not ok then
		buying = nil
		Failed(why, "StartCommoditiesPurchase")
		return
	end
	ns.Status(L.AHX_QUOTE)
end

local function OnPriceUpdated(_, unit, total)
	local want = buying
	if not want then return end
	total = ReadableNumber(total) or want.total
	local text = L.AHX_BUY_Q:format(("%s x%d"):format(want.name, want.quantity), ns.Money(total))
	if total > want.total and want.total > 0 then
		text = text .. "\n\n" .. T.Paint("warning", L.AHX_PRICE_UP:format(ns.Money(total - want.total)))
	end
	ns.Status(nil)
	F.UI.Confirm({title = L.AHX_BUY, text = text, accept = L.AHX_BUY, medallion = ns.icon,
		onAccept = function()
			if buying ~= want then return end
			local ok, why = Act("ConfirmCommoditiesPurchase", function()
				C_AuctionHouse.ConfirmCommoditiesPurchase(want.itemID, want.quantity)
			end)
			if not ok then
				buying = nil
				pcall(C_AuctionHouse.CancelCommoditiesPurchase)
				Failed(why, "ConfirmCommoditiesPurchase")
				return
			end
			ns.Status(L.AHX_WAITING)
		end,
		onCancel = function()
			if buying == want then
				buying = nil
				pcall(C_AuctionHouse.CancelCommoditiesPurchase)
			end
		end})
end

local function PurchaseEnded(ok, text)
	if ok then T.Play("click") end
	ns.Status(text, ok and "success" or "danger")
	local itemID = buying and buying.itemID
	buying = nil
	ns:Fire("Bought", itemID)
end

-- An item's auction (a search result). PlaceBid is protected on this client: refused even from
-- a click (ADDON_ACTION_BLOCKED, R50, 15/12/2026), and so is the game's own BUYOUT_AUCTION popup
-- fed with our data (its OnAccept would read values we wrote). So ours hands over: the game's
-- window comes back with the item's name in its search box (text only: its StartSearch writes the
-- game's filter globals, which our call would taint), and the player buys there with the game's
-- own buttons.
function ns.BuyItem(result, name)
	if type(result) ~= "table" or not result.auctionID then return end
	local plain = (name or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
	F.UI.Confirm({title = L.AHX_ITEM_GAME_TITLE, text = L.AHX_ITEM_GAME_Q:format(name or ""), accept = L.AHX_GAME_WINDOW,
		medallion = ns.icon,
		onAccept = function()
			ns.OpenGameWindow()
			local frame = _G.AuctionHouseFrame
			local bar = F.IsFrame(frame) and frame.SearchBar
			local box = bar and bar.SearchBox
			if plain ~= "" and F.IsFrame(box) and box.SetText then pcall(box.SetText, box, plain) end
		end})
end


--[[ Selling ]]--

local posting -- a post the game asked to confirm: {commodity, location, duration, quantity, price}

-- Posts what Sell.lua chose (location: an ItemLocation in the bags). The game may ask to
-- confirm (AUCTION_HOUSE_POST_WARNING): our dialog then, in place of its popup.
function ns.Post(item)
	if not ns.Ready() then return false end
	local ok, confirm
	if item.commodity then
		ok, confirm = Act("PostCommodity", function()
			return C_AuctionHouse.PostCommodity(item.location, item.duration, item.quantity, item.price)
		end)
	else
		ok, confirm = Act("PostItem", function()
			return C_AuctionHouse.PostItem(item.location, item.duration, item.quantity, nil, item.price)
		end)
	end
	if not ok then
		Failed(confirm, item.commodity and "PostCommodity" or "PostItem")
		return false
	end
	posting = confirm and item or nil
	ns.Status(L.AHX_WAITING)
	return true
end

local function OnPostWarning()
	local item = posting
	if not item then return end
	-- (the game's own popup confirms only its own page's post: ours instead)
	local function HideGame()
		if StaticPopup_Hide then pcall(StaticPopup_Hide, "AUCTION_HOUSE_POST_WARNING") end
	end
	HideGame()
	C_Timer.After(0, HideGame)
	F.UI.Confirm({title = L.AHX_POST, text = L.AHX_POST_Q, accept = L.AHX_POST, medallion = ns.icon,
		onAccept = function()
			if posting ~= item then return end
			posting = nil
			local ok, why
			if item.commodity then
				ok, why = Act("ConfirmPostCommodity", function()
					C_AuctionHouse.ConfirmPostCommodity(item.location, item.duration, item.quantity, item.price)
				end)
			else
				ok, why = Act("ConfirmPostItem", function()
					C_AuctionHouse.ConfirmPostItem(item.location, item.duration, item.quantity, nil, item.price)
				end)
			end
			if not ok then Failed(why, item.commodity and "ConfirmPostCommodity" or "ConfirmPostItem") end
		end,
		onCancel = function() if posting == item then posting = nil end end})
end


--[[ Cancelling ]]--

function ns.CancelAuction(auctionID, name)
	auctionID = ReadableNumber(auctionID)
	if not auctionID then return end
	if C_AuctionHouse.CanCancelAuction and not C_AuctionHouse.CanCancelAuction(auctionID) then return end
	local cost = ReadableNumber(C_AuctionHouse.GetCancelCost and C_AuctionHouse.GetCancelCost(auctionID)) or 0
	local text = cost > 0 and L.AHX_CANCEL_COST_Q:format(name or "", ns.Money(cost)) or L.AHX_CANCEL_Q:format(name or "")
	F.UI.Confirm({title = L.AHX_CANCEL, text = text, accept = L.AHX_CANCEL, danger = true, medallion = ns.icon,
		onAccept = function()
			if not ns.Ready() then return end
			local ok, why = Act("CancelAuction", function() C_AuctionHouse.CancelAuction(auctionID) end)
			if ok then
				ns.Status(L.AHX_WAITING)
			else
				Failed(why, "CancelAuction")
			end
		end})
end


--[[ Events: only while the window is open ]]--

-- forwarded to the pages as messages of the same name (ns:On)
local FORWARDED = {
	"AUCTION_HOUSE_BROWSE_RESULTS_UPDATED", "AUCTION_HOUSE_BROWSE_RESULTS_ADDED", "AUCTION_HOUSE_BROWSE_FAILURE",
	"COMMODITY_SEARCH_RESULTS_UPDATED", "COMMODITY_SEARCH_RESULTS_ADDED",
	"ITEM_SEARCH_RESULTS_UPDATED", "ITEM_SEARCH_RESULTS_ADDED",
	"OWNED_AUCTIONS_UPDATED", "BIDS_UPDATED", "ITEM_KEY_ITEM_INFO_RECEIVED",
	"AUCTION_HOUSE_FAVORITES_UPDATED", "BAG_UPDATE_DELAYED", "PLAYER_MONEY",
	"AUCTION_HOUSE_THROTTLED_SYSTEM_READY",
}

local function Forward(event, ...)
	ns:Fire(event, ...)
end

local function OnCreated()
	ns.Status(L.AHX_POSTED, "success")
	ns:Fire("Posted")
end

local function OnCanceled()
	ns.Status(L.AHX_CANCELLED, "success")
	ns:Fire("Canceled")
end

local function OnItemBought()
	PurchaseEnded(true, L.AHX_BOUGHT)
end

local function OnShowError()
	buying, posting = nil, nil
	ns.Status(nil)
	ns:Fire("Error")
end

-- ADDON_ACTION_BLOCKED / FORBIDDEN for ForeverUI: inside Act (the usual case) it only marks the
-- call; arriving just after one, it undoes the purchase waiting and tells (once per action).
local function OnBlocked(_, addon, func)
	if addon ~= F.addon then return end
	local name = (type(func) == "string" and func ~= "UNKNOWN()") and func or nil
	if acting then
		refusedBy = name or acting
	elseif lastAction and GetTime() - (lastActionAt or 0) < 1 then
		local action = lastAction
		lastAction = nil
		buying, posting = nil, nil
		ns.Status(L.AHX_BLOCKED, "danger")
		Refused(name or action)
	end
end

local HANDLERS = {
	ADDON_ACTION_BLOCKED = OnBlocked,
	ADDON_ACTION_FORBIDDEN = OnBlocked,
	COMMODITY_PRICE_UPDATED = OnPriceUpdated,
	COMMODITY_PRICE_UNAVAILABLE = function()
		F.UI.CloseConfirm()
		PurchaseEnded(false, L.AHX_PRICE_GONE)
	end,
	COMMODITY_PURCHASE_SUCCEEDED = function() PurchaseEnded(true, L.AHX_BOUGHT) end,
	COMMODITY_PURCHASE_FAILED = function() PurchaseEnded(false, L.AHX_BUY_FAILED) end,
	AUCTION_HOUSE_PURCHASE_COMPLETED = OnItemBought,
	AUCTION_HOUSE_AUCTION_CREATED = OnCreated,
	AUCTION_CANCELED = OnCanceled,
	AUCTION_HOUSE_POST_WARNING = OnPostWarning,
	AUCTION_HOUSE_POST_ERROR = function() posting = nil end,
	AUCTION_HOUSE_SHOW_ERROR = OnShowError,
}

local listening = false

-- the window opened or closed (Window.lua): the auction events with it
function ns.Listen(on)
	if on == listening then return end
	listening = on
	local fn = on and ns.RegisterEvent or ns.UnregisterEvent
	for _, event in ipairs(FORWARDED) do fn(ns, event, Forward) end
	for event, handler in pairs(HANDLERS) do fn(ns, event, handler) end
	if not on then
		if buying then pcall(C_AuctionHouse.CancelCommoditiesPurchase) end
		buying, posting = nil, nil
	end
end


--[[ Taking the game's window over ]]--

local game -- AuctionHouseFrame, once its addon loaded
local hidden = false -- we made it invisible (alpha 0, TINY scale)
local scale = 1 -- its scale before
local passthrough = false -- "Game window": left as it is until it closes
local leaving = false -- ours closes because the game's did (no second close)

local function Conceal()
	if not game then return end
	if not hidden then scale = game:GetScale() or 1 end
	hidden = true
	game:SetAlpha(0)
	if abs((game:GetScale() or 1) - TINY) > 1e-6 then game:SetScale(TINY) end
end

local function Reveal()
	if not (game and hidden) then return end
	hidden = false
	game:SetScale(scale)
	game:SetAlpha(1)
end

-- (another addon or the frame mover set its scale back while hidden: ours again, next frame)
local function HeldScale(_, value)
	if hidden and type(value) == "number" and abs(value - TINY) > 1e-6 then
		F:NextFrame("auction:conceal", function() if hidden then Conceal() end end)
	end
end

local function Take()
	if passthrough or not (ns.db and ns.db.enabled) or not game:IsShown() then return end
	Conceal()
	C_Timer.After(0, function()
		if hidden and game:IsShown() and ns.Open then ns:Open() end
	end)
end

local function GameShown()
	open = true
	F.Call(Take)
end

local function GameHidden()
	passthrough = false
	Reveal()
	if ns.IsShown and ns.IsShown() then
		leaving = true
		ns:Close()
		leaving = false
	end
end

-- Ours closed (Window.lua's onClose): the auctioneer too, unless the game's window took over
-- or closed first. The next frame: never inside Escape's own pass over the open windows.
function ns.WindowClosed()
	if leaving or passthrough then return end
	C_Timer.After(0, function()
		if passthrough or not (game and game:IsShown()) or (ns.IsShown and ns.IsShown()) then return end
		if HideUIPanel then
			pcall(HideUIPanel, game)
		elseif C_AuctionHouse.CloseAuctionHouse then
			C_AuctionHouse.CloseAuctionHouse()
		end
	end)
end

-- The game's window as it is, until it closes.
function ns.OpenGameWindow()
	if not (game and game:IsShown()) then
		F:Print(L.AHX_NOT_OPEN)
		return
	end
	passthrough = true
	Reveal()
	if ns.IsShown and ns.IsShown() then ns:Close() end
end

-- Back to ours from the game's window.
function ns.TakeBack()
	if not (game and game:IsShown()) then return end
	passthrough = false
	Conceal()
	if ns.Open then ns:Open() end
end

local function HookGameWindow()
	game = _G.AuctionHouseFrame
	if not F.IsFrame(game) then
		game = nil
		return
	end
	game:HookScript("OnShow", function() F.Call(GameShown) end)
	game:HookScript("OnHide", function() F.Call(GameHidden) end)
	hooksecurefunc(game, "SetScale", HeldScale)
	-- a bag item sent to the game's sell page (right click): ours selects it too
	if type(game.SetPostItem) == "function" then
		hooksecurefunc(game, "SetPostItem", function(_, location)
			if hidden and ns.IsShown and ns.IsShown() then ns:Fire("BagItem", location) end
		end)
	end
	-- the way back from the game's window
	local back = F.UI.Link(game, {text = L.AHX_BACK_TO_OURS, onClick = function() ns.TakeBack() end})
	back:SetPoint("TOPRIGHT", -40, -4)
	back:SetFrameLevel(game:GetFrameLevel() + 20)
	F.UI.AttachTooltip(back, {L.AHX_BACK_TO_OURS, L.AHX_BACK_TO_OURS_TIP}, "ANCHOR_BOTTOM")
	local function ShowBack() back:SetShown(ns.db and ns.db.enabled and true or false) end
	game:HookScript("OnShow", ShowBack)
	ShowBack()
	if game:IsShown() then GameShown() end
end

ns:RegisterEvent("AUCTION_HOUSE_SHOW", function() open = true end)
ns:RegisterEvent("AUCTION_HOUSE_CLOSED", function()
	open = false
	if ns.IsShown and ns.IsShown() and not passthrough then
		leaving = true
		ns:Close()
		leaving = false
	end
end)

ns:On("Loaded", function()
	F.SkinKit.WhenLoaded("Blizzard_AuctionHouseUI", HookGameWindow)
end)

-- the option turned off with the window open: the game's back
function ns.Disable()
	if ns.IsShown and ns.IsShown() then ns.OpenGameWindow() end
end


--[[ The command ]]--

-- (ns:Open, ns:Close, ns:Toggle and ns.IsShown are the window's: Window.lua)

ns:RegisterCommand("ah", function(rest)
	rest = (rest or ""):lower():match("^%s*(.-)%s*$")
	if rest == "game" or rest == "jogo" then
		ns.OpenGameWindow()
	elseif not (open and game and game:IsShown()) then
		F:Print(L.AHX_NOT_OPEN)
	elseif passthrough then
		ns.TakeBack()
	else
		ns:Toggle()
	end
end, function() return L.AHX_CMD end)
