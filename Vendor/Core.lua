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

	Performance: closed, nothing runs but two hooks on MerchantFrame and MERCHANT_CLOSED. Open,
	the stock is read once per burst of MERCHANT_UPDATE / BAG_UPDATE (READ_DELAY later), each
	item's "known" and upgrade cached by link. Values from the game pass F.Readable* first.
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
	VND_MAX_TIP = "As many as your money (and the merchant's stock) allows.",
	VND_TOTAL = "Total: %s",
	VND_POOR = "Not enough to buy it.",
	VND_BUY_Q = "Buy %s for %s?",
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
	VND_MAX_TIP = "Quantos o seu dinheiro (e o estoque do vendedor) permitir.",
	VND_TOTAL = "Total: %s",
	VND_POOR = "Não dá para comprar.",
	VND_BUY_Q = "Comprar %s por %s?",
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
--   index, name, icon, link, itemID, quality, price (one lot), stack (items in a lot), available
--   (lots left; -1: no limit), usable, purchasable, extended (paid with items / currencies),
--   costs (CostsOf), known, upgrade (Hub/Upgrade.lua's percentage, "new" or nil), kind (item
--   type and subtype), quest (it starts a quest), fold (the search, built when needed)
-- Stock.buyback: what was sold, the latest first: index, name, icon, link, quality, price, count, usable
local Stock = {list = {}, buyback = {}, version = 0}
ns.Stock = Stock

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
		end
	end
	self.list = list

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

-- How many items (not lots) of entry can be bought now: the money, the costs in items, the
-- merchant's stock and CHUNKS of its largest lot (one lot only for what other items pay).
function ns.MaxQuantity(entry)
	if not (entry and entry.purchasable) then return 0 end
	local lots = math.huge
	if entry.price > 0 then lots = floor(ns.Money() / entry.price) end
	for _, cost in ipairs(entry.costs) do
		if cost.link and not cost.currency and C_Item and C_Item.GetItemCount then
			local have = ReadableNumber(C_Item.GetItemCount(cost.link, false, false, true)) or 0
			lots = min(lots, floor(have / max(cost.value, 1)))
		end
	end
	if entry.available >= 0 then lots = min(lots, entry.available) end
	local index = Locate(entry)
	local largest = index and ReadableNumber(GetMerchantItemMaxStack(index)) or entry.stack
	largest = max(largest, entry.stack)
	local cap = entry.extended and largest or largest * CHUNKS
	if lots == math.huge then return cap end
	return min(lots * entry.stack, cap)
end

-- can it be bought now: true, or false and why
function ns.CanBuy(entry)
	if not entry then return false, L.VND_PICK end
	if ns.MaxQuantity(entry) < entry.stack then return false, L.VND_POOR end
	return true
end

-- quantity items in calls of the merchant's largest lot
local function BuyNow(entry, quantity)
	local index = Locate(entry)
	if not index then return end
	local largest = max(ReadableNumber(GetMerchantItemMaxStack(index)) or entry.stack, entry.stack)
	local chunk = max(floor(largest / entry.stack) * entry.stack, entry.stack)
	local left = quantity
	while left > 0 do
		local amount = min(left, chunk)
		if not Try(BuyMerchantItem, index, amount) then return end
		left = left - amount
	end
end

-- From a click: quantity items (a whole number of lots; nil: one lot). Asks first as the game
-- does: paid with items or a currency, or from HIGH_PRICE.
function ns.Buy(entry, quantity)
	if not entry then return end
	quantity = max(quantity or entry.stack, entry.stack)
	quantity = floor(quantity / entry.stack) * entry.stack
	quantity = min(quantity, ns.MaxQuantity(entry))
	if quantity < entry.stack then
		F:Print(L.VND_POOR)
		return
	end
	local lots = quantity / entry.stack
	local what = (quantity > 1 and (quantity .. "x ") or "") .. (entry.link or entry.name)
	if #entry.costs > 0 or entry.price * lots >= HIGH_PRICE then
		F.UI.Confirm({text = L.VND_BUY_Q:format(what, ns.CostText(entry, lots)), accept = L.VND_BUY,
			onAccept = function() BuyNow(entry, quantity) end})
		return
	end
	BuyNow(entry, quantity)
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
function ns.Closed()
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
