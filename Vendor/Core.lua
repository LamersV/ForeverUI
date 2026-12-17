--[[
	ForeverUI - Vendor: our own vendor window, in place of the game's at a merchant
	(docs/PLANO-JANELAS.md 2, docs/interfaces/vendedor.html).

	Files:
	  Core.lua      this one: the domain, its strings and saved data, the merchant's stock and the
	                buyback read (once per burst of updates while open), buying (the game's
	                questions asked by us), standing in for the game's window, the command
	  Window.lua    the window: title bar, side tabs (Buy, Buyback), the foot (money, sell junk,
	                repair), open / close
	  Buy.lua       the Buy page: search, filters, every item in one list, quantity and Buy
	  Buyback.lua   the Buyback page: what was sold here, a click buys it back
	  Settings.lua  the options page (Game > Vendor)

	Standing in for the game's window. MerchantFrame's OnHide calls CloseMerchant, and the bags
	sell on a right click only while MerchantFrame:IsShown() (and its first tab is the one
	selected): it stays shown, invisible and deaf (Kit.Conceal), while ours is open; its tab is
	never changed here. The junk, repair and "already known" come from Hub/Bags/Merchant.lua (the
	same sale and repair as on opening a merchant), the upgrade estimate from Hub/Upgrade.lua.
	  * MerchantFrame shows and the option is on: concealed at once, ours opens the next frame.
	  * Escape, walking away, MERCHANT_CLOSED: the game's window hides and ours closes.
	  * Ours closed (its X, Escape): the game's window is hidden (HideUIPanel): the session ends.
	  * "Game window" (title bar, /foui vendor game): ours closes without ending the session, the
	    game's comes back (dressed by Blizzard/Merchant.lua) until it closes; /foui vendor brings
	    ours back.

	Buying asks first as the game's window does (MerchantFrame_ConfirmExtendedItemCost and
	MerchantFrame_ConfirmHighCostItem, which work on its own item buttons): an item paid with
	other items or a currency (always: the cost in the question), and one of MERCHANT_HIGH_PRICE_COST
	or more. Buying back an item still refundable: the game asks itself (its MerchantFrame hears
	MERCHANT_CONFIRM_TRADE_TIMER_REMOVAL; it is shown, only invisible).
	The most that can be bought: the money, the items and currencies it costs, the merchant's
	stock and the room in the bags. One call of the merchant's largest lot goes at once, as the
	game's click; more go one at a time (Queue): the next once the bags have the last, a stop on
	the game's error, "Buying 40 / 100" in the foot and a line in the chat at the end.

	Performance: closed, nothing runs but two hooks on MerchantFrame and MERCHANT_CLOSED. Open,
	the stock is read once per burst of MERCHANT_UPDATE / BAG_UPDATE (READ_DELAY later), each
	item's "known" and upgrade cached by link; an item the game has not loaded yet is read
	again only when it comes (GET_ITEM_INFO_RECEIVED, listened to only while one is awaited).
	Values from the game pass F.Readable* first.
--]]

local _, F = ...
local ns = F:NewDomain("Vendor", {defer = "timer"})
ns.L = F.L
local L = ns.L
local Kit = F.SkinKit

local type, ipairs, pcall, tostring = type, ipairs, pcall, tostring
local floor, max, min = math.floor, math.max, math.min
local ReadableText, ReadableNumber, Readable = F.ReadableText, F.ReadableNumber, F.Readable

F.AddStrings({
	VND_CMD = "your vendor window (at a merchant): every item in one list, search, filters, quantity, buyback; /foui vendor game opens the game's",
	VND_TITLE = "Vendor",
	VND_TAB_BUY = "Buy",
	VND_TAB_BUYBACK = "Buyback",
	VND_GAME_WINDOW = "Game window",
	VND_GAME_WINDOW_TIP = "The game's vendor window as it is (dressed by the skin, if on). /foui vendor brings this one back.",
	VND_NOT_AT_MERCHANT = "Talk to a merchant first.",
	VND_FAILED = "The game did not allow it now.",
	VND_COUNT = "%d items",
	VND_SEARCH = "Item or type",
	VND_F_USABLE = "Usable",
	VND_F_USABLE_TIP = "Only what this character can use (the game shows the others in red).",
	VND_F_KNOWN = "Hide known",
	VND_F_KNOWN_TIP = "Leaves out the recipes, books and the like this character already knows.",
	VND_F_UPGRADE = "Upgrades",
	VND_F_UPGRADE_TIP = "Only gear better than what you wear (the estimate of the item tooltips: Hub > Upgrade).",
	VND_KNOWN = "Already known",
	VND_CANT_USE = "Cannot use",
	VND_STOCK = "%d left",
	VND_SOLD_OUT = "Sold out",
	VND_STACK = "x%d",
	VND_EMPTY = "This merchant sells nothing.",
	VND_NO_MATCH = "Nothing matches.",
	VND_PICK = "Click an item to buy it. Right-click buys one at once.",
	VND_BUY = "Buy",
	VND_BUY_TIP = "Buy the quantity chosen.",
	VND_MAX = "Max",
	VND_MAX_TIP = "As many as your money, the merchant's stock and the room in your bags allow.",
	VND_TOTAL = "Total: %s",
	VND_POOR = "Not enough to buy it.",
	VND_FULL = "Your bags have no room for it.",
	VND_BUSY = "Still buying: wait for it to end.",
	VND_BUY_Q = "Buy %s for %s?",
	VND_PROGRESS = "Buying %d / %d",
	VND_SUM = "Bought %s for %s.",
	VND_SUM_STOP = "Bought %s for %s; stopped at %d of %d. %s",
	VND_SUM_NONE = "Bought nothing. %s",
	VND_STOP_CLOSED = "The vendor window closed.",
	VND_STOP_SILENT = "No answer from the server.",
	VND_STOP_GONE = "The merchant no longer sells it.",
	VND_ITEM_TIP = "Click: select. Right-click: buy one. Shift-click: link. Ctrl-click: try on.",
	VND_BUYBACK_EMPTY = "Nothing sold here yet.",
	VND_BUYBACK_TIP = "Click: buy it back.",
	VND_BUYBACK_HINT = "What you sold to merchants this session, the latest first. Click one to buy it back.",
	VND_MONEY = "You have %s",
	VND_JUNK = "Sell junk",
	VND_JUNK_N = "Sell junk (%d)",
	VND_JUNK_TIP = "The grey items and those marked as junk in the bags (Alt-click), never a locked one: %s.",
	VND_JUNK_NONE = "No junk in the bags.",
	VND_REPAIR = "Repair",
	VND_REPAIR_TIP = "Everything you wear and carry, with your money.",
	VND_REPAIR_GUILD = "Guild",
	VND_REPAIR_GUILD_TIP = "Everything, with the guild's funds.",
	VND_REPAIR_NONE = "Nothing to repair.",
	VND_PAGE = "Vendor",
	VND_SET_DESC = "ForeverUI's own vendor window, in place of the game's at a merchant: every item in one list, search, filters (usable, known, upgrades), a quantity to buy, the buyback, sell junk and repair.",
	VND_SET_ENABLED = "Our vendor window",
	VND_SET_ENABLED_TIP = "A merchant opens ForeverUI's window. Off: the game's window (dressed by the skin, if on).",
	VND_SET_SCALE = "Window size",
	VND_SET_SCALE_TIP = "The whole window, texts and rows included, larger or smaller.",
	VND_SET_RESET = "Reset the window's place and size",
}, {
	VND_CMD = "a sua janela de vendedor (no vendedor): todos os itens numa lista, busca, filtros, quantidade, recompra; /foui vendor game abre a do jogo",
	VND_TITLE = "Vendedor",
	VND_TAB_BUY = "Comprar",
	VND_TAB_BUYBACK = "Recompra",
	VND_GAME_WINDOW = "Janela do jogo",
	VND_GAME_WINDOW_TIP = "A janela de vendedor do jogo como ela é (com a skin, se ligada). /foui vendor volta para esta.",
	VND_NOT_AT_MERCHANT = "Fale com um vendedor primeiro.",
	VND_FAILED = "O jogo não deixou agora.",
	VND_COUNT = "%d itens",
	VND_SEARCH = "Item ou tipo",
	VND_F_USABLE = "Posso usar",
	VND_F_USABLE_TIP = "Só o que este personagem pode usar (o jogo mostra os outros em vermelho).",
	VND_F_KNOWN = "Sem as conhecidas",
	VND_F_KNOWN_TIP = "Tira as receitas, livros e afins que este personagem já conhece.",
	VND_F_UPGRADE = "Melhorias",
	VND_F_UPGRADE_TIP = "Só o equipamento melhor que o que você usa (a estimativa das dicas dos itens: Hub > Melhoria).",
	VND_KNOWN = "Já conhecida",
	VND_CANT_USE = "Não pode usar",
	VND_STOCK = "%d em estoque",
	VND_SOLD_OUT = "Esgotado",
	VND_STACK = "x%d",
	VND_EMPTY = "Este vendedor não vende nada.",
	VND_NO_MATCH = "Nada com essa busca.",
	VND_PICK = "Clique num item para comprar. Botão direito compra um na hora.",
	VND_BUY = "Comprar",
	VND_BUY_TIP = "Compra a quantidade escolhida.",
	VND_MAX = "Máx",
	VND_MAX_TIP = "Quantos o seu dinheiro, o estoque do vendedor e o espaço nas bolsas permitirem.",
	VND_TOTAL = "Total: %s",
	VND_POOR = "Não dá para comprar.",
	VND_FULL = "Não cabe nas bolsas.",
	VND_BUSY = "Ainda comprando: espere terminar.",
	VND_BUY_Q = "Comprar %s por %s?",
	VND_PROGRESS = "Comprando %d / %d",
	VND_SUM = "Comprou %s por %s.",
	VND_SUM_STOP = "Comprou %s por %s; parou em %d de %d. %s",
	VND_SUM_NONE = "Nada comprado. %s",
	VND_STOP_CLOSED = "A janela do vendedor fechou.",
	VND_STOP_SILENT = "O servidor não respondeu.",
	VND_STOP_GONE = "O vendedor não vende mais o item.",
	VND_ITEM_TIP = "Clique: seleciona. Botão direito: compra um. Shift+clique: link. Ctrl+clique: provar.",
	VND_BUYBACK_EMPTY = "Nada vendido aqui ainda.",
	VND_BUYBACK_TIP = "Clique: compra de volta.",
	VND_BUYBACK_HINT = "O que você vendeu aos vendedores nesta sessão, o último primeiro. Clique num item para comprar de volta.",
	VND_MONEY = "Você tem %s",
	VND_JUNK = "Vender lixo",
	VND_JUNK_N = "Vender lixo (%d)",
	VND_JUNK_TIP = "Os itens cinza e os marcados como lixo nas bolsas (Alt+clique), nunca um travado: %s.",
	VND_JUNK_NONE = "Nenhum lixo nas bolsas.",
	VND_REPAIR = "Consertar",
	VND_REPAIR_TIP = "Tudo o que você veste e carrega, com o seu dinheiro.",
	VND_REPAIR_GUILD = "Guilda",
	VND_REPAIR_GUILD_TIP = "Tudo, com o dinheiro da guilda.",
	VND_REPAIR_NONE = "Nada para consertar.",
	VND_PAGE = "Vendedor",
	VND_SET_DESC = "A janela de vendedor própria do ForeverUI, no lugar da do jogo no vendedor: todos os itens numa lista, busca, filtros (posso usar, conhecidas, melhorias), quantidade para comprar, a recompra, vender lixo e consertar.",
	VND_SET_ENABLED = "Nossa janela de vendedor",
	VND_SET_ENABLED_TIP = "O vendedor abre a janela do ForeverUI. Desligado: a janela do jogo (com a skin, se ligada).",
	VND_SET_SCALE = "Tamanho da janela",
	VND_SET_SCALE_TIP = "A janela inteira, com textos e linhas, maior ou menor.",
	VND_SET_RESET = "Voltar a janela ao lugar e tamanho iniciais",
})

-- our painted icon (the window's medallion, the options page): the skin's buy tab
ns.icon = "Media/Tabs/merchant_buy"

local READ_DELAY = 0.15 -- a burst of updates read once, this long after the last
local MAX_COSTS = MAX_ITEM_COST or 3 -- items and currencies one purchase may cost
local HIGH_PRICE = MERCHANT_HIGH_PRICE_COST or 1500000 -- the game asks first from this price (150 gold)
local CHUNKS = 10 -- at most this many of the merchant's largest lots in one Buy
local NEXT_DELAY = 0.1 -- a queued purchase this long after the bags got the one before
local STEP_TIMEOUT = 3 -- a queued purchase the bags have not got by then: the queue stops
local AWAIT_TRIES = 2 -- an item not loaded yet: the stock read again at most this many times for it
local NUM_BAGS = NUM_BAG_SLOTS or 4 -- the backpack and the bags (0..NUM_BAGS); the reagent bag apart
local REAGENT_BAG = Enum.BagIndex and Enum.BagIndex.ReagentBag


--[[ Saved data ]]--

ns.defaults = {
	enabled = true, -- our window in place of the game's at a merchant
	scale = 1,
	positions = {},
	usable = false, -- the Buy page's filters
	hideKnown = false,
	upgrades = false,
}

ns:OnLoad(function()
	local saved = F.saved
	saved.vendor = F.MergeDefaults(type(saved.vendor) == "table" and saved.vendor or {}, ns.defaults)
	ns.db = saved.vendor
	ns:Fire("Loaded")
end)

F.Settings:On("Reset", function()
	if ns.db then F.MergeDefaults(ns.db, ns.defaults) end
end)


--[[ Small helpers ]]--

function ns.Coins(amount)
	return Kit.Coins(amount)
end

function ns.Money()
	return ReadableNumber(GetMoney()) or 0
end

-- a call of the game's that may be refused: false and a line in the chat when it was
local function Try(func, ...)
	if type(func) ~= "function" then return false end
	local ok = pcall(func, ...)
	if not ok then F:Print(L.VND_FAILED) end
	return ok
end
ns.Try = Try

local function HubMerchant()
	return F.Hub and F.Hub.Merchant
end

local function HubUpgrade()
	return F.Hub and F.Hub.Upgrade
end

local function ItemIDOf(link)
	return link and tonumber(link:match("item:(%d+)")) or nil
end

-- the costs of one lot in other items or currencies: {{texture, value, link, currency}}
local function CostsOf(index)
	local costs = {}
	if not (GetMerchantItemCostInfo and GetMerchantItemCostItem) then return costs end
	if (ReadableNumber(GetMerchantItemCostInfo(index)) or 0) <= 0 then return costs end
	for i = 1, MAX_COSTS do
		local texture, value, link, currency = GetMerchantItemCostItem(index, i)
		texture, value = Readable(texture), ReadableNumber(value)
		if texture and value then
			costs[#costs + 1] = {texture = texture, value = value, link = ReadableText(link), currency = ReadableText(currency)}
		end
	end
	return costs
end

-- the costs as text, for lots lots ("|T..|t 3 Mark of Honor, 2 [Item]")
function ns.CostText(entry, lots)
	local parts = {}
	lots = lots or 1
	for _, cost in ipairs(entry.costs) do
		local amount = cost.value * lots
		local name = cost.currency or cost.link or ""
		parts[#parts + 1] = ("|T%s:0:0:0:-1|t %d %s"):format(tostring(cost.texture), amount, name)
	end
	if entry.price > 0 then parts[#parts + 1] = ns.Coins(entry.price * lots) end
	return table.concat(parts, ", ")
end


--[[ The stock and the buyback ]]--

-- Stock.list: every item the merchant sells (tables made again on each read), in its order:
--   index, name, icon, link, itemID, currency (a currency sold: its ID), quality, price (one
--   lot), stack (items in a lot), available (lots left; -1: no limit), usable, purchasable,
--   extended (paid with items / currencies), costs (CostsOf), known, upgrade (Hub/Upgrade.lua's
--   percentage, "new" or nil), kind (item type and subtype), quest (it starts a quest), fold
--   (the search, built when needed)
-- Stock.buyback: what was sold, the latest first: index, name, icon, link, quality, price, count, usable
local Stock = {list = {}, buyback = {}, version = 0}
ns.Stock = Stock

-- The stock's items the game had not loaded at the last read (no name, link or quality): asked
-- for, and the stock read again when one of them comes (GET_ITEM_INFO_RECEIVED with success,
-- listened to only while one is awaited; another item's data, a chat link or a tooltip, reads
-- nothing). An item that comes and is still not readable reads again AWAIT_TRIES times at most.
local awaited, tries = {}, {}
local itemData = CreateFrame("Frame")

itemData:SetScript("OnEvent", function(_, _, itemID, success)
	itemID = ReadableNumber(itemID)
	if not (itemID and awaited[itemID]) then return end
	awaited[itemID] = nil
	if next(awaited) == nil then itemData:UnregisterEvent("GET_ITEM_INFO_RECEIVED") end
	if not Readable(success) then return end
	tries[itemID] = (tries[itemID] or 0) + 1
	if tries[itemID] <= AWAIT_TRIES then ns.ReadSoon() end
end)

-- the window closed: nothing awaited any more
local function ForgetAwaited()
	wipe(awaited)
	wipe(tries)
	itemData:UnregisterEvent("GET_ITEM_INFO_RECEIVED")
end

local function Quality(link)
	if not (link and C_Item and C_Item.GetItemInfo) then return nil end
	return ReadableNumber(select(3, C_Item.GetItemInfo(link)))
end

local function Kind(link)
	if not (link and C_Item and C_Item.GetItemInfoInstant) then return nil end
	local _, itemType, subType = C_Item.GetItemInfoInstant(link)
	itemType, subType = ReadableText(itemType), ReadableText(subType)
	if itemType and subType and subType ~= itemType then return itemType .. " · " .. subType end
	return itemType
end

local function Upgrade(link)
	local upgrade = HubUpgrade()
	if not (upgrade and upgrade.Compare and link) then return nil end
	if C_Item and C_Item.IsEquippableItem and not C_Item.IsEquippableItem(link) then return nil end
	local ok, result = pcall(upgrade.Compare, upgrade, link)
	return ok and result or nil
end

function Stock:Read()
	local list = {}
	local hub = HubMerchant()
	local before = awaited
	awaited = {}
	for index = 1, ReadableNumber(GetMerchantNumItems()) or 0 do
		local info = C_MerchantFrame and C_MerchantFrame.GetItemInfo and C_MerchantFrame.GetItemInfo(index)
		if info then
			local link = ReadableText(GetMerchantItemLink(index))
			local name, icon, available = ReadableText(info.name), Readable(info.texture), ReadableNumber(info.numAvailable)
			if info.currencyID and CurrencyContainerUtil and CurrencyContainerUtil.GetCurrencyContainerInfo then
				local ok, cname, ctexture, cavailable = pcall(CurrencyContainerUtil.GetCurrencyContainerInfo,
					info.currencyID, info.numAvailable, info.name, info.texture, nil)
				if ok then
					name, icon, available = ReadableText(cname) or name, Readable(ctexture) or icon, ReadableNumber(cavailable) or available
				end
			end
			local entry = {
				index = index, name = name or "?", icon = icon, link = link,
				itemID = ReadableNumber(GetMerchantItemID and GetMerchantItemID(index)) or ItemIDOf(link),
				currency = ReadableNumber(info.currencyID),
				quality = Quality(link), price = ReadableNumber(info.price) or 0,
				stack = max(ReadableNumber(info.stackCount) or 1, 1), available = available or -1,
				usable = Readable(info.isUsable) and true or false, purchasable = Readable(info.isPurchasable) ~= false,
				extended = Readable(info.hasExtendedCost) and true or false, quest = Readable(info.isQuestStartItem) and true or false,
				kind = Kind(link),
			}
			entry.costs = entry.extended and CostsOf(index) or {}
			entry.known = link ~= nil and hub ~= nil and hub.IsKnown ~= nil and hub:IsKnown(index, link) or false
			entry.upgrade = Upgrade(link)
			list[#list + 1] = entry
			local itemID = entry.itemID
			if itemID and not entry.currency and not (name and link and entry.quality) then
				awaited[itemID] = true
				if not before[itemID] and C_Item and C_Item.RequestLoadItemDataByID then
					pcall(C_Item.RequestLoadItemDataByID, itemID)
				end
			end
		end
	end
	self.list = list
	if next(awaited) then
		itemData:RegisterEvent("GET_ITEM_INFO_RECEIVED")
	else
		itemData:UnregisterEvent("GET_ITEM_INFO_RECEIVED")
	end

	local buyback = {}
	for index = ReadableNumber(GetNumBuybackItems()) or 0, 1, -1 do
		local name, icon, price, count, _, usable = GetBuybackItemInfo(index)
		local link = ReadableText(GetBuybackItemLink(index))
		buyback[#buyback + 1] = {index = index, name = ReadableText(name) or "?", icon = Readable(icon), link = link,
			quality = Quality(link), price = ReadableNumber(price) or 0, count = ReadableNumber(count) or 1,
			usable = Readable(usable) ~= false}
	end
	self.buyback = buyback
	self.name = ReadableText(UnitName("npc")) or L.VND_TITLE
	self.version = self.version + 1
	ns:Fire("Stock")
end

function ns.ReadSoon()
	ns:Defer("read", function() F.Call(Stock.Read, Stock) end, READ_DELAY)
end

-- the folded text a search looks in: the name and the type
function ns.SearchText(entry)
	if not entry.fold then entry.fold = F.Fold(entry.name .. " " .. (entry.kind or "")) end
	return entry.fold
end

-- the item's index now (the same link: at its old index, else the first such), or nil
local function Locate(entry)
	if not (entry and entry.index) then return nil end
	local count = ReadableNumber(GetMerchantNumItems()) or 0
	local function Same(i) return ReadableText(GetMerchantItemLink(i)) == entry.link end
	if entry.index <= count and Same(entry.index) then return entry.index end
	for i = 1, count do
		if Same(i) then return i end
	end
end


--[[ Buying ]]--

-- Queue: a Buy of more than one call of the merchant's largest lot, one call at a time: the next
-- NEXT_DELAY after the bags have the last (BAG_UPDATE_DELAYED, the item's count checked); a stop
-- on the game's error (UI_ERROR_MESSAGE), on no answer (STEP_TIMEOUT) or when the window closes;
-- a line in the chat at the end. Fields: active, entry, total and done (items), chunk (items in
-- a call), asked (items of the call waiting; 0: none), before (the count before it), step.
local Queue = {active = false, total = 0, done = 0, asked = 0, step = 0}
ns.Queue = Queue
local watcher = CreateFrame("Frame")

-- can this be paid now (the game's own answer when it has one)
function ns.Affordable(entry)
	if CanAffordMerchantItem and Readable(CanAffordMerchantItem(entry.index)) == false then return false end
	return entry.price <= ns.Money()
end

-- how many of a cost the player has (an item, or a currency by its link), or nil when unknown
local function Owned(cost)
	if not cost.link then return nil end
	if cost.currency then
		local api = C_CurrencyInfo
		if not (api and api.GetCurrencyInfoFromLink) then return nil end
		local ok, info = pcall(api.GetCurrencyInfoFromLink, cost.link)
		return ok and type(info) == "table" and ReadableNumber(info.quantity) or nil
	end
	if C_Item and C_Item.GetItemCount then
		return ReadableNumber(C_Item.GetItemCount(cost.link, false, false, true)) or 0
	end
end

-- The items of entry the bags can still take: a stack in each free slot of a bag that may hold it
-- (a quiver only arrows; the reagent bag only reagents) and what its stacks there still hold.
-- nil: no limit known (a currency, an item the game has not loaded yet).
local function Room(entry)
	local itemID, container = entry.itemID, C_Container
	if entry.currency or not (itemID and container and container.GetContainerNumFreeSlots
		and C_Item and C_Item.GetItemMaxStackSizeByID) then return nil end
	local stack = ReadableNumber(C_Item.GetItemMaxStackSizeByID(itemID))
	if not stack or stack < 1 then return nil end
	local family = C_Item.GetItemFamily and ReadableNumber(C_Item.GetItemFamily(itemID)) or 0
	local room = 0
	local function Count(bag, any)
		local free, bagFamily = container.GetContainerNumFreeSlots(bag)
		bagFamily = ReadableNumber(bagFamily) or 0
		if not any and bagFamily ~= 0 and bit.band(bagFamily, family) == 0 then return end
		room = room + (ReadableNumber(free) or 0) * stack
		if stack == 1 then return end
		for slot = 1, ReadableNumber(container.GetContainerNumSlots(bag)) or 0 do
			local info = container.GetContainerItemInfo(bag, slot)
			if type(info) == "table" and ReadableNumber(info.itemID) == itemID then
				room = room + max(stack - (ReadableNumber(info.stackCount) or stack), 0)
			end
		end
	end
	for bag = 0, NUM_BAGS do Count(bag) end
	if REAGENT_BAG and REAGENT_BAG > NUM_BAGS and C_Item.GetItemInfo
		and Readable(select(17, C_Item.GetItemInfo(itemID))) then
		Count(REAGENT_BAG, true)
	end
	return room
end

-- How many items (not lots) of entry can be bought now, in whole lots: the money, the costs in
-- items and currencies, the merchant's stock, the room in the bags and CHUNKS of its largest lot
-- (one lot only for what other items pay). Second: the bags' room (nil: no limit known).
function ns.MaxQuantity(entry)
	if not (entry and entry.purchasable) then return 0 end
	local lots = math.huge
	if entry.price > 0 then lots = floor(ns.Money() / entry.price) end
	for _, cost in ipairs(entry.costs) do
		local have = Owned(cost)
		if have then lots = min(lots, floor(have / max(cost.value, 1))) end
	end
	if entry.available >= 0 then lots = min(lots, entry.available) end
	local room = Room(entry)
	if room then lots = min(lots, floor(room / entry.stack)) end
	local index = Locate(entry)
	local largest = index and ReadableNumber(GetMerchantItemMaxStack(index)) or entry.stack
	largest = max(largest, entry.stack)
	local most = entry.extended and largest or largest * CHUNKS
	if lots ~= math.huge then most = min(lots * entry.stack, most) end
	return floor(most / entry.stack) * entry.stack, room
end

-- can it be bought now: true, or false and why
function ns.CanBuy(entry)
	if not entry then return false, L.VND_PICK end
	if Queue.active then return false, L.VND_BUSY end
	if not ns.Affordable(entry) then return false, L.VND_POOR end
	local most, room = ns.MaxQuantity(entry)
	if most < entry.stack then return false, room and room < entry.stack and L.VND_FULL or L.VND_POOR end
	return true
end

-- "20x [Arrow]"
local function What(entry, quantity)
	return (quantity > 1 and (quantity .. "x ") or "") .. (entry.link or entry.name)
end

-- how many of the item the bags hold (nil: it cannot be counted, a currency)
local function Held(entry)
	if entry.currency or not (entry.itemID and C_Item and C_Item.GetItemCount) then return nil end
	return ReadableNumber(C_Item.GetItemCount(entry.itemID))
end

-- the queue ended: the line in the chat (what came, for how much, why it stopped), the foot again
local function Finish(reason)
	if not Queue.active then return end
	Queue.active, Queue.asked = false, 0
	watcher:UnregisterAllEvents()
	local entry, done = Queue.entry, Queue.done
	if done <= 0 then
		F:Print(L.VND_SUM_NONE:format(reason or ""))
	elseif reason then
		F:Print(L.VND_SUM_STOP:format(What(entry, done), ns.CostText(entry, done / entry.stack), done, Queue.total, reason))
	else
		F:Print(L.VND_SUM:format(What(entry, done), ns.CostText(entry, done / entry.stack)))
	end
	ns:Fire("Buying")
end

local Step

-- the call waiting came: the next one a moment later
local function Settle()
	Queue.done = Queue.done + Queue.asked
	Queue.asked = 0
	if Queue.done >= Queue.total then return Finish() end
	ns:Fire("Buying")
	ns:Defer("buyNext", function() F.Call(Step) end, NEXT_DELAY)
end

Step = function()
	if not Queue.active or Queue.asked > 0 then return end
	local entry = Queue.entry
	local index = Locate(entry)
	if not index then return Finish(L.VND_STOP_GONE) end
	local amount = min(Queue.total - Queue.done, Queue.chunk)
	Queue.asked, Queue.before, Queue.step = amount, Held(entry), Queue.step + 1
	if not pcall(BuyMerchantItem, index, amount) then return Finish(L.VND_FAILED) end
	ns:Fire("Buying")
	local step = Queue.step
	ns:Defer("buyWait", function()
		if Queue.active and Queue.asked > 0 and Queue.step == step then Finish(L.VND_STOP_SILENT) end
	end, STEP_TIMEOUT)
end

watcher:SetScript("OnEvent", function(_, event, _, message)
	if not Queue.active then return end
	if event == "UI_ERROR_MESSAGE" then
		Finish(ReadableText(message) or L.VND_FAILED)
	elseif Queue.asked > 0 then
		-- (BAG_UPDATE_DELAYED, CURRENCY_DISPLAY_UPDATE: the call waiting came when the count grew)
		local before, now = Queue.before, Held(Queue.entry)
		if not (before and now) or now > before then Settle() end
	end
end)

-- quantity items of entry (whole lots): one call of the merchant's largest lot at once, as the
-- game's click; more in the queue
local function Start(entry, quantity)
	if Queue.active then return end
	local index = Locate(entry)
	if not index then return end
	local largest = max(ReadableNumber(GetMerchantItemMaxStack(index)) or entry.stack, entry.stack)
	local chunk = max(floor(largest / entry.stack) * entry.stack, entry.stack)
	if quantity <= chunk then
		Try(BuyMerchantItem, index, quantity)
		return
	end
	Queue.entry, Queue.total, Queue.done, Queue.chunk = entry, quantity, 0, chunk
	Queue.asked, Queue.before, Queue.active = 0, nil, true
	for _, event in ipairs({"BAG_UPDATE_DELAYED", "CURRENCY_DISPLAY_UPDATE", "UI_ERROR_MESSAGE"}) do
		pcall(watcher.RegisterEvent, watcher, event)
	end
	Step()
end

-- From a click: quantity items (a whole number of lots; nil: one lot). Asks first as the game
-- does: paid with items or a currency, or from HIGH_PRICE.
function ns.Buy(entry, quantity)
	if not entry then return end
	local can, why = ns.CanBuy(entry)
	if not can then
		if not Queue.active then F:Print(why) end -- (a queue going on: the foot shows it)
		return
	end
	quantity = max(quantity or entry.stack, entry.stack)
	quantity = floor(min(quantity, (ns.MaxQuantity(entry))) / entry.stack) * entry.stack
	if quantity < entry.stack then
		F:Print(L.VND_POOR)
		return
	end
	local lots = quantity / entry.stack
	if #entry.costs > 0 or entry.price * lots >= HIGH_PRICE then
		F.UI.Confirm({text = L.VND_BUY_Q:format(What(entry, quantity), ns.CostText(entry, lots)), accept = L.VND_BUY,
			onAccept = function() Start(entry, quantity) end})
		return
	end
	Start(entry, quantity)
end

function ns.Buyback(entry)
	if not entry then return end
	local count = ReadableNumber(GetNumBuybackItems()) or 0
	local index = entry.index
	if not (index <= count and ReadableText(GetBuybackItemLink(index)) == entry.link) then
		index = nil
		for i = 1, count do
			if ReadableText(GetBuybackItemLink(i)) == entry.link then index = i end
		end
	end
	-- (an item still refundable: the game asks itself, from its MerchantFrame)
	if index then Try(BuybackItem, index) end
end


--[[ Junk and repair (Hub/Bags/Merchant.lua's) ]]--

-- how many junk slots and their value
function ns.Junk()
	local hub = HubMerchant()
	if not (hub and hub.GetJunk) then return 0, 0 end
	local ok, slots, value = pcall(hub.GetJunk, hub)
	if not ok then return 0, 0 end
	return #slots, value or 0
end

function ns.SellJunk()
	local hub = HubMerchant()
	if hub and hub.SellJunk then hub:SellJunk() end
end

-- the repair's cost now (0: nothing to repair or a merchant that does not repair), and whether
-- the guild may pay it
function ns.RepairCost()
	if not (CanMerchantRepair and CanMerchantRepair()) then return 0, false end
	local cost, needed = GetRepairAllCost()
	cost = ReadableNumber(cost) or 0
	if not Readable(needed) then cost = 0 end
	local guild = cost > 0 and IsInGuild() and CanGuildBankRepair ~= nil and CanGuildBankRepair() and true or false
	return cost, guild
end

function ns.Repair(guild)
	local hub = HubMerchant()
	if hub and hub.RepairNow then hub:RepairNow(guild) end
end


--[[ Standing in for the game's window ]]--

local passthrough = false -- the game's window was asked for (Game window): left alone until it closes
local switching = false -- ours closes for the game's: the session goes on

local function GameFrame()
	local frame = _G.MerchantFrame
	return F.IsFrame(frame) and frame or nil
end

-- at a merchant now (the game's window up, visible or not)
function ns.AtMerchant()
	local frame = GameFrame()
	return frame ~= nil and frame:IsShown()
end

-- the game's window out of sight again (an update may make frames of its own: deaf too)
function ns.KeepConcealed()
	local frame = GameFrame()
	if frame and Kit.IsConcealed(frame) then Kit.Conceal(frame) end
end

local function Take(frame)
	if passthrough or not (ns.db and ns.db.enabled) then return end
	Kit.Conceal(frame)
	-- (the next frame: MerchantFrame_MerchantShow goes on after ShowUIPanel with its first update)
	C_Timer.After(0, function()
		if passthrough or not frame:IsShown() then return end
		Kit.Conceal(frame)
		ns:Open()
	end)
end

local function Hook()
	local frame = GameFrame()
	if not frame then return end
	frame:HookScript("OnShow", function(self) F.Call(Take, self) end)
	frame:HookScript("OnHide", function(self)
		passthrough = false
		Kit.Reveal(self)
		if ns.IsShown and ns.IsShown() then ns:Close() end
	end)
end

-- Ours closed (Window.lua's onClose): the session ends with it, unless the game's window takes over.
-- A queue of purchases stops either way, and no item is awaited any more.
function ns.Closed()
	Finish(L.VND_STOP_CLOSED)
	ForgetAwaited()
	if switching then return end
	local frame = GameFrame()
	if frame and frame:IsShown() and HideUIPanel then
		pcall(HideUIPanel, frame)
	elseif CloseMerchant then
		pcall(CloseMerchant)
	end
end

-- The game's window as it is, until it closes (ours closes, the session goes on).
function ns.OpenGameWindow()
	local frame = GameFrame()
	if not (frame and frame:IsShown()) then
		F:Print(L.VND_NOT_AT_MERCHANT)
		return
	end
	passthrough = true
	switching = true
	ns:Close()
	switching = false
	Kit.Reveal(frame)
end

-- Ours again, over the game's window (/foui vendor while the game's shows, or the option was off).
function ns.TakeBack()
	local frame = GameFrame()
	if not (frame and frame:IsShown()) then
		F:Print(L.VND_NOT_AT_MERCHANT)
		return
	end
	passthrough = false
	Kit.Conceal(frame)
	ns:Open()
end

ns:RegisterEvent("MERCHANT_CLOSED", function()
	if ns.IsShown and ns.IsShown() then ns:Close() end
end)

ns:On("Loaded", function()
	-- (MerchantFrame is made at startup, as Blizzard/Merchant.lua expects too)
	if GameFrame() then Hook() else Kit.WhenLoaded("Blizzard_UIPanels_Game", Hook) end
end)


--[[ The command ]]--

-- (ns:Open, ns:Close, ns.IsShown are the window's: Window.lua)

ns:RegisterCommand("vendor", function(rest)
	rest = (rest or ""):lower():match("^%s*(.-)%s*$")
	if rest == "game" or rest == "jogo" then
		ns.OpenGameWindow()
	elseif not ns.AtMerchant() then
		F:Print(L.VND_NOT_AT_MERCHANT)
	elseif ns.IsShown() then
		ns:Close()
	else
		ns.TakeBack()
	end
end, function() return L.VND_CMD end)
