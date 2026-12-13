--[[
	ForeverUI - Auction: the Buy page (docs/interfaces/leilao.html)

	  * the bar: the categories' switch, the search box (Enter or "Search"), "Usable", the recent
	    searches (a menu) and the favourites (the game's, kept by the server)
	  * the categories (the game's AuctionCategories, read only) in a column that folds away: a
	    click picks one and searches it (again: the whole house), its sub-categories under it
	  * the results of the house (one row per item: the item, how many, the lowest price), sorted
	    by a click on a header (the lowest price first by default); "More" when the server sent
	    them in parts
	  * a click on a result: that item's auctions (the item, quantity, unit price, total, time
	    left), its header with "Back" and the favourite; a commodity is bought by quantity (a
	    click on a row: up to it; the total walks the cheapest first), an item one auction at a
	    time. Buying asks first (Core.lua: ns.BuyCommodity, ns.BuyItem).

	The results are read once per burst of the server's events, while the page shows; each one
	feeds the learned prices (the lowest of each item).
--]]

local _, F = ...
local ns = F.Auction
local L = ns.L
local T = F.Theme
local Skin = T.Skin
local UI = F.UI

local ipairs, pcall, type = ipairs, pcall, type
local floor, max, min = math.floor, math.max, math.min
local sort, wipe = table.sort, wipe
local ReadableNumber, ReadableText, Readable = F.ReadableNumber, F.ReadableText, F.Readable
local Prices = ns.Prices

F.AddStrings({
	AHX_SEARCH = "Item name",
	AHX_SEARCH_GO = "Search",
	AHX_USABLE = "Usable",
	AHX_USABLE_TIP = "Only what this character can use.",
	AHX_RECENT = "Recent",
	AHX_RECENT_NONE = "No searches yet.",
	AHX_FAVORITES = "Favorites",
	AHX_FAVORITES_TIP = "Your favourite items (the game's list, kept by the server).",
	AHX_CATEGORIES = "Categories",
	AHX_CATEGORIES_TIP = "Show or hide the categories.",
	AHX_COL_NAME = "Item",
	AHX_COL_QTY = "Qty",
	AHX_COL_PRICE = "Lowest price",
	AHX_COL_UNIT = "Unit price",
	AHX_COL_TOTAL = "Total",
	AHX_COL_TIME = "Time left",
	AHX_BROWSE_EMPTY = "Search for an item or pick a category.",
	AHX_NO_RESULTS = "Nothing on sale matches.",
	AHX_RESULTS = "%d items",
	AHX_AUCTIONS = "%d auctions",
	AHX_MORE = "More",
	AHX_BACK = "Back",
	AHX_FAV_ADD = "Add to favorites",
	AHX_FAV_REMOVE = "Remove from favorites",
	AHX_QUANTITY = "Quantity",
	AHX_MAX = "Max",
	AHX_TOTAL_IS = "Total: %s",
	AHX_TOTAL_NONE = "Not enough on sale.",
	AHX_PICK = "Pick an auction.",
	AHX_YOURS = "yours",
	AHX_LEARNED = "Seen: %s (%s)",
	AHX_SEARCH_FAILED = "The search failed: try again.",
}, {
	AHX_SEARCH = "Nome do item",
	AHX_SEARCH_GO = "Buscar",
	AHX_USABLE = "Usáveis",
	AHX_USABLE_TIP = "Só o que este personagem pode usar.",
	AHX_RECENT = "Recentes",
	AHX_RECENT_NONE = "Nenhuma busca ainda.",
	AHX_FAVORITES = "Favoritos",
	AHX_FAVORITES_TIP = "Os seus itens favoritos (a lista do jogo, guardada no servidor).",
	AHX_CATEGORIES = "Categorias",
	AHX_CATEGORIES_TIP = "Mostra ou esconde as categorias.",
	AHX_COL_NAME = "Item",
	AHX_COL_QTY = "Qtd",
	AHX_COL_PRICE = "Menor preço",
	AHX_COL_UNIT = "Preço unitário",
	AHX_COL_TOTAL = "Total",
	AHX_COL_TIME = "Tempo",
	AHX_BROWSE_EMPTY = "Busque um item ou escolha uma categoria.",
	AHX_NO_RESULTS = "Nada à venda com essa busca.",
	AHX_RESULTS = "%d itens",
	AHX_AUCTIONS = "%d leilões",
	AHX_MORE = "Mais",
	AHX_BACK = "Voltar",
	AHX_FAV_ADD = "Pôr nos favoritos",
	AHX_FAV_REMOVE = "Tirar dos favoritos",
	AHX_QUANTITY = "Quantidade",
	AHX_MAX = "Máx",
	AHX_TOTAL_IS = "Total: %s",
	AHX_TOTAL_NONE = "Não há tanto à venda.",
	AHX_PICK = "Escolha um leilão.",
	AHX_YOURS = "seu",
	AHX_LEARNED = "Visto: %s (%s)",
	AHX_SEARCH_FAILED = "A busca falhou: tente de novo.",
})

local PAD, GAP, SMALL = T.space.md, T.space.sm, T.space.xs
local CAT_W = 190 -- the categories' column
local CAT_ROW = 20
local CAT_INDENT = 12 -- a sub-category's step in
local ITEM_HEAD_H = 40 -- an item's header (its auctions)
local ITEM_ICON = 28
local FOOT_H = T.size.control -- the strip under a list
local ROW = ns.ROW

-- the house's results: {key, width, keep, least}
local BROWSE_COLS = UI.Columns({{"name", 0, 1, 160}, {"qty", 70, 3}, {"price", 130, 2}})
local BROWSE_KEYS = {name = {L.AHX_COL_NAME}, qty = {L.AHX_COL_QTY, true}, price = {L.AHX_COL_PRICE}}
-- an item's auctions
local ITEM_COLS = UI.Columns({{"name", 0, 1, 140}, {"qty", 56, 2}, {"unit", 120, 3}, {"total", 120, 4}, {"time", 96, 5}})
local ITEM_KEYS = {name = {L.AHX_COL_NAME}, qty = {L.AHX_COL_QTY, true}, unit = {L.AHX_COL_UNIT},
	total = {L.AHX_COL_TOTAL}, time = {L.AHX_COL_TIME}}
local RIGHT = {qty = true, price = true, unit = true, total = true, time = true}

local page
local Bar = {}
local Cats = {open = {}, rows = {}} -- the categories: open[cat], selected, rows (shown)
local B = {items = {}, state = {sort = "price", desc = false}} -- the house's results
local I = {rows = {}, state = {sort = "unit", desc = false}} -- one item's auctions


--[[ Categories ]]--

local function CatHidden(cat)
	return type(cat) ~= "table" or (type(cat.flags) == "table" and cat.flags.WOW_TOKEN_FLAG)
end

local function FillCats()
	local rows = Cats.rows
	wipe(rows)
	local function Add(list, depth)
		if type(list) ~= "table" then return end
		for _, cat in ipairs(list) do
			if not CatHidden(cat) then
				rows[#rows + 1] = {cat = cat, depth = depth}
				if Cats.open[cat] and depth < 2 then Add(cat.subCategories, depth + 1) end
			end
		end
	end
	Add(_G.AuctionCategories, 0)
	Cats.list:SetData(rows)
end

local function BuildCatRow(row)
	row.text = UI.Label(row, nil, "SmallText")
	row.text:SetPoint("RIGHT", -SMALL, 0)
	row.text:SetWordWrap(false)
	ns.Selection(row)
end

local function UpdateCatRow(row, data)
	row.text:SetPoint("LEFT", GAP + data.depth * CAT_INDENT, 0)
	row.text:SetText(data.cat.name or "")
	row.text:SetTextColor(T.RGBA(data.depth == 0 and "title" or "text"))
	row.sel:SetShown(Cats.selected == data.cat)
end

local Search

local function ClickCat(_, data)
	if not data then return end
	local cat = data.cat
	T.Play("click")
	if Cats.selected == cat then
		Cats.selected = nil
		Cats.open[cat] = nil
	else
		Cats.selected = cat
		Cats.open[cat] = true
	end
	FillCats()
	Search()
end

local function ShowCats(on)
	Cats.frame:SetShown(on)
	Bar.cats:SetIcon(on and "minus" or "plus")
	page.right:SetPoint("TOPLEFT", on and Cats.frame or page, on and "TOPRIGHT" or "TOPLEFT", on and GAP or 0,
		on and 0 or -(T.size.control + GAP))
end


--[[ The house's results ]]--

local ShowItem

-- the results as rows (sorted by the chosen column, then the name)
local function SortBrowse()
	local state = B.state
	local function Value(r)
		if state.sort == "name" then return r.name or "" end
		if state.sort == "qty" then return r.qty end
		return r.price
	end
	sort(B.items, function(a, b)
		local va, vb = Value(a), Value(b)
		if va ~= vb then
			if state.desc then return va > vb end
			return va < vb
		end
		return (a.name or "") < (b.name or "")
	end)
end

local function FillBrowse()
	if not (page and page:IsShown()) then return end
	local items = B.items
	wipe(items)
	local ok, results = pcall(C_AuctionHouse.GetBrowseResults)
	if ok and type(results) == "table" then
		for _, result in ipairs(results) do
			local key = result.itemKey
			local price = ReadableNumber(result.minPrice)
			if type(key) == "table" and price then
				local info = ns.KeyInfo(key)
				items[#items + 1] = {key = key, price = price, qty = ReadableNumber(result.totalQuantity) or 0,
					name = info and info.name, icon = info and info.icon, quality = info and info.quality,
					mine = Readable(result.containsOwnerItem) == true}
				Prices.Record(key.itemID, price)
			end
		end
	end
	SortBrowse()
	B.list:SetData(items)
	B.list.fuiEmpty:SetText(B.asked and L.AHX_NO_RESULTS or L.AHX_BROWSE_EMPTY)
	B.count:SetText(B.asked and L.AHX_RESULTS:format(#items) or "")
	B.more:SetShown(B.asked and C_AuctionHouse.HasFullBrowseResults and not C_AuctionHouse.HasFullBrowseResults() or false)
	if B.asked then ns.Status(nil) end
end

local function BuildBrowseRow(row)
	row.name = ns.ItemCell(row)
	ns.NumberCell(row, "qty")
	ns.NumberCell(row, "price")
	row:HookScript("OnEnter", function(self)
		local data = self.fuiData
		if data then ns.ItemTip(self, nil, data.key) end
	end)
	row:HookScript("OnLeave", UI.HideTooltip)
end

local function UpdateBrowseRow(row, data)
	BROWSE_COLS:Place(row)
	ns.PaintItemCell(row.name, data.icon, data.name, data.quality,
		data.mine and ("  " .. T.Paint("accent", L.AHX_YOURS)) or nil)
	row.qty:SetText(data.qty)
	row.price:SetText(ns.Money(data.price))
end

local function ClickBrowse(row, data, button)
	if not data then return end
	if IsModifiedClick and IsModifiedClick() and HandleModifiedItemClick then
		local link = C_AuctionHouse.GetItemKeySampleLink and C_AuctionHouse.GetItemKeySampleLink(data.key)
		if link and HandleModifiedItemClick(link) then return end
	end
	if button == "RightButton" then
		ns.ToggleFavorite(data.key)
		return
	end
	T.Play("click")
	ShowItem(data)
end

-- names that came late (ITEM_KEY_ITEM_INFO_RECEIVED): filled in, without asking again
local function NamesArrived()
	if not (page and page:IsShown()) then return end
	local changed = false
	for _, item in ipairs(B.items) do
		if not item.name then
			local info = ns.KeyInfo(item.key)
			if info then
				item.name, item.icon, item.quality = info.name, info.icon, info.quality
				changed = true
			end
		end
	end
	if changed then
		SortBrowse()
		B.list:SetData(B.items)
	end
	if I.item and not I.item.name then
		local info = ns.KeyInfo(I.item.key)
		if info then
			I.item.name, I.item.icon, I.item.quality = info.name, info.icon, info.quality
			ShowItem(I.item, true)
		end
	end
end

-- a search of the house from the bar (and the category picked)
Search = function()
	if ns.Browse(Bar.search:GetText(), Cats.selected) then
		B.asked = true
		if I.item then ShowItem(nil) end
	end
end


--[[ One item's auctions ]]--

-- the item's auctions as rows: {qty, unit, total, time, order, mine, link, result}
local function ReadItem()
	local item = I.item
	local rows = I.rows
	wipe(rows)
	if not item then return end
	local lowest
	if item.commodity then
		local id = item.key.itemID
		local count = ReadableNumber(C_AuctionHouse.GetNumCommoditySearchResults(id)) or 0
		for i = 1, count do
			local r = C_AuctionHouse.GetCommoditySearchResultInfo(id, i)
			local unit, qty = r and ReadableNumber(r.unitPrice), r and ReadableNumber(r.quantity)
			if unit and qty then
				rows[#rows + 1] = {qty = qty, unit = unit, total = unit * qty, time = ns.TimeLeft(nil, r.timeLeftSeconds),
					order = ns.TimeOrder(nil, r.timeLeftSeconds), mine = (ReadableNumber(r.numOwnerItems) or 0) > 0}
				lowest = min(lowest or unit, unit)
			end
		end
	else
		local count = ReadableNumber(C_AuctionHouse.GetNumItemSearchResults(item.key)) or 0
		for i = 1, count do
			local r = C_AuctionHouse.GetItemSearchResultInfo(item.key, i)
			if r then
				local qty = max(ReadableNumber(r.quantity) or 1, 1)
				local buyout, bid = ReadableNumber(r.buyoutAmount), ReadableNumber(r.bidAmount) or ReadableNumber(r.minBid)
				local total = buyout or bid or 0
				rows[#rows + 1] = {qty = qty, unit = floor(total / qty), total = total, buyout = buyout,
					time = ns.TimeLeft(r.timeLeft, r.timeLeftSeconds), order = ns.TimeOrder(r.timeLeft, r.timeLeftSeconds),
					mine = Readable(r.containsOwnerItem) == true, link = ReadableText(r.itemLink), result = r}
				if buyout then lowest = min(lowest or floor(buyout / qty), floor(buyout / qty)) end
			end
		end
	end
	if lowest then Prices.Record(item.key.itemID, lowest) end
end

local function SortItem()
	local state = I.state
	local function Value(r)
		if state.sort == "time" then return r.order end
		if state.sort == "name" then return r.link or "" end
		return r[state.sort] or 0
	end
	sort(I.rows, function(a, b)
		local va, vb = Value(a), Value(b)
		if va ~= vb then
			if state.desc then return va > vb end
			return va < vb
		end
		return a.unit < b.unit
	end)
end

-- a commodity's total for quantity: the cheapest auctions first (the server's own order);
-- nil when not that many are on sale
local function CommodityTotal(quantity)
	local list = {}
	for i, r in ipairs(I.rows) do list[i] = r end
	sort(list, function(a, b) return a.unit < b.unit end)
	local left, total = quantity, 0
	for _, r in ipairs(list) do
		if not r.mine then
			local take = min(left, r.qty)
			total = total + take * r.unit
			left = left - take
			if left <= 0 then return total end
		end
	end
	return nil
end

local function Available()
	local count = 0
	for _, r in ipairs(I.rows) do
		if not r.mine then count = count + r.qty end
	end
	return count
end

-- the foot: a commodity's quantity, total and Buy; an item's chosen auction and Buy
local function UpdateFoot()
	local item = I.item
	if not item then return end
	local foot = I.foot
	foot.qtyLabel:SetShown(item.commodity)
	foot.qty:SetShown(item.commodity)
	foot.max:SetShown(item.commodity)
	if item.commodity then
		local quantity = tonumber(foot.qty:GetText()) or 0
		local total = quantity > 0 and CommodityTotal(quantity)
		foot.total:SetText(total and L.AHX_TOTAL_IS:format(ns.Money(total)) or (quantity > 0 and L.AHX_TOTAL_NONE or ""))
		foot.total:SetTextColor(T.RGBA(total and "text" or "warning"))
		foot.buy:SetText(L.AHX_BUY)
		foot.buy:SetEnabled(total and true or false)
		I.total = total
	else
		local r = I.selected
		if r then
			foot.total:SetText(L.AHX_TOTAL_IS:format(ns.Money(r.buyout or r.total)))
			foot.total:SetTextColor(T.RGBA("text"))
		else
			foot.total:SetText(L.AHX_PICK)
			foot.total:SetTextColor(T.RGBA("textMuted"))
		end
		foot.buy:SetText(r and not r.buyout and L.AHX_BID or L.AHX_BUY)
		foot.buy:SetEnabled(r ~= nil and not r.mine)
	end
end

local function FillItem()
	if not (page and page:IsShown() and I.item) then return end
	ReadItem()
	SortItem()
	-- the chosen auction (an item) stays chosen when it is still there
	if I.selected then
		local kept
		for _, r in ipairs(I.rows) do
			if r.result and I.selected.result and r.result.auctionID == I.selected.result.auctionID then kept = r end
		end
		I.selected = kept
	end
	I.list:SetData(I.rows)
	I.list.fuiEmpty:SetText(L.AHX_NO_RESULTS)
	I.count:SetText(L.AHX_AUCTIONS:format(#I.rows))
	local item = I.item
	local full
	if item.commodity then
		full = not C_AuctionHouse.HasFullCommoditySearchResults or C_AuctionHouse.HasFullCommoditySearchResults(item.key.itemID)
	else
		full = not C_AuctionHouse.HasFullItemSearchResults or C_AuctionHouse.HasFullItemSearchResults(item.key)
	end
	I.more:SetShown(not full)
	ns.Status(nil)
	UpdateFoot()
end

local function BuildItemRow(row)
	row.name = ns.ItemCell(row)
	ns.NumberCell(row, "qty")
	ns.NumberCell(row, "unit")
	ns.NumberCell(row, "total")
	local time = UI.Label(row, nil, "Small")
	time:SetJustifyH("RIGHT")
	time:SetWordWrap(false)
	row.time = time
	ns.Selection(row)
	row:HookScript("OnEnter", function(self)
		local data = self.fuiData
		if data and I.item then ns.ItemTip(self, data.link, I.item.key) end
	end)
	row:HookScript("OnLeave", UI.HideTooltip)
end

local function UpdateItemRow(row, data)
	ITEM_COLS:Place(row)
	local item = I.item or {}
	ns.PaintItemCell(row.name, item.icon, item.name, item.quality,
		data.mine and ("  " .. T.Paint("accent", L.AHX_YOURS)) or nil)
	row.qty:SetText(data.qty)
	row.unit:SetText(ns.Money(data.unit))
	row.total:SetText(ns.Money(data.total))
	row.time:SetText(data.time)
	row.sel:SetShown(I.selected == data)
end

local function ClickItemRow(_, data)
	if not (data and I.item) then return end
	T.Play("click")
	if I.item.commodity then
		-- up to this row, the cheapest first: how many that is
		local count = 0
		for _, r in ipairs(I.rows) do
			if not r.mine and r.unit <= data.unit then count = count + r.qty end
		end
		I.foot.qty:SetText(max(count, 1))
		I.selected = data
	else
		I.selected = I.selected ~= data and data or nil
	end
	I.list:Refresh()
	UpdateFoot()
end

local function PaintItemHead()
	local item, head = I.item, I.head
	if not item then return end
	head.icon:SetTexture(item.icon or 134400)
	head.name:SetText(ns.QualityHex(item.quality) .. (item.name or "...") .. "|r")
	local price, days = Prices.Last(item.key.itemID)
	head.learned:SetText(price and L.AHX_LEARNED:format(ns.Money(price), ns.Ago(days)) or "")
	local fav = C_AuctionHouse.IsFavoriteItem and C_AuctionHouse.IsFavoriteItem(item.key)
	head.fav:SetText(fav and L.AHX_FAV_REMOVE or L.AHX_FAV_ADD)
	head.fav:SetShown(not (C_AuctionHouse.FavoritesAreAvailable and not C_AuctionHouse.FavoritesAreAvailable()))
end

-- Shows an item's auctions (data: a result of the house), or the house's results again (nil).
-- again: only its header (a name that came late)
ShowItem = function(data, again)
	if again then
		PaintItemHead()
		I.list:Refresh()
		return
	end
	I.item, I.selected = data, nil
	B.view:SetShown(data == nil)
	I.view:SetShown(data ~= nil)
	if not data then return end
	local info = ns.KeyInfo(data.key)
	data.commodity = info and info.commodity or false
	wipe(I.rows)
	I.list:SetData(I.rows)
	I.list.fuiEmpty:SetText(L.AHX_SEARCHING)
	I.count:SetText("")
	I.more:Hide()
	I.foot.qty:SetText(1)
	I.state.sort, I.state.desc = "unit", false
	I.headers.Paint()
	PaintItemHead()
	UpdateFoot()
	F.Call(I.headers.Fit)
	ns.SearchItem(data.key)
end

local function Buy()
	local item = I.item
	if not item then return end
	if item.commodity then
		local quantity = tonumber(I.foot.qty:GetText()) or 0
		if quantity > 0 and I.total then ns.BuyCommodity(item.key.itemID, quantity, I.total, item.name) end
	elseif I.selected and I.selected.result then
		ns.BuyItem(I.selected.result, ns.QualityHex(item.quality) .. (item.name or "") .. "|r")
	end
end

-- after a purchase, the item's auctions again (when the server takes it now)
ns:On("Bought", function()
	if I.item and page and page:IsShown() and ns.Ready(true) then ns.SearchItem(I.item.key) end
end)


--[[ Building ]]--

local function RecentMenu(owner)
	if not (MenuUtil and MenuUtil.CreateContextMenu) then return end
	MenuUtil.CreateContextMenu(owner, function(_, root)
		root:CreateTitle(L.AHX_RECENT)
		if #ns.db.recent == 0 then
			root:CreateButton(L.AHX_RECENT_NONE, function() end):SetEnabled(false)
		end
		for _, text in ipairs(ns.db.recent) do
			root:CreateButton(text, function()
				Bar.search:SetValue(text, true)
				Search()
			end)
		end
	end)
end

local function BuildBar()
	Bar.cats = UI.IconButton(page, {icon = ns.db.categories and "minus" or "plus", tooltip = L.AHX_CATEGORIES_TIP,
		onClick = function()
			ns.db.categories = not ns.db.categories
			ShowCats(ns.db.categories)
		end})
	Bar.cats:SetPoint("TOPLEFT")
	Bar.search = UI.SearchBox(page, {width = 260, placeholder = L.AHX_SEARCH})
	Bar.search:SetPoint("LEFT", Bar.cats, "RIGHT", GAP, 0)
	Bar.search:SetScript("OnEnterPressed", function(self)
		self:ClearFocus()
		Search()
	end)
	Bar.go = UI.Button(page, {text = L.AHX_SEARCH_GO, style = "primary", onClick = function() Search() end})
	Bar.go:SetPoint("LEFT", Bar.search, "RIGHT", GAP, 0)
	Bar.usable = UI.Check(page, {label = L.AHX_USABLE, tooltip = {L.AHX_USABLE, L.AHX_USABLE_TIP},
		get = function() return ns.db.usable end,
		onChange = function(value) ns.db.usable = value end})
	Bar.usable:SetPoint("LEFT", Bar.go, "RIGHT", PAD, 0)
	Bar.favorites = UI.Link(page, {text = L.AHX_FAVORITES, onClick = function()
		if ns.SearchFavorites() then
			B.asked = true
			if I.item then ShowItem(nil) end
		end
	end})
	Bar.favorites:SetPoint("TOPRIGHT", 0, -4)
	UI.AttachTooltip(Bar.favorites, {L.AHX_FAVORITES, L.AHX_FAVORITES_TIP}, "ANCHOR_BOTTOM")
	Bar.recent = UI.Link(page, {text = L.AHX_RECENT, onClick = function(self) RecentMenu(self) end})
	Bar.recent:SetPoint("RIGHT", Bar.favorites, "LEFT", -PAD, 0)
end

local function BuildCats()
	local frame = CreateFrame("Frame", nil, page)
	frame:SetPoint("TOPLEFT", 0, -(T.size.control + GAP))
	frame:SetPoint("BOTTOMLEFT")
	frame:SetWidth(CAT_W)
	Cats.frame = frame
	Cats.list = UI.List(frame, {rowHeight = CAT_ROW, spacing = 0, build = BuildCatRow, update = UpdateCatRow,
		onClick = ClickCat})
	Cats.list:SetAllPoints()
end

local function BuildBrowse(right)
	local view = CreateFrame("Frame", nil, right)
	view:SetAllPoints()
	B.view = view
	B.list = UI.List(view, {rowHeight = ROW, spacing = 0, empty = L.AHX_BROWSE_EMPTY,
		build = BuildBrowseRow, update = UpdateBrowseRow, onClick = ClickBrowse})
	B.list:SetPoint("TOPLEFT", 0, -(ns.HEAD_H + 2))
	B.list:SetPoint("BOTTOMRIGHT", 0, FOOT_H + GAP)
	B.headers = ns.Headers(view, B.list, BROWSE_COLS, BROWSE_KEYS, B.state, function()
		SortBrowse()
		B.list:SetData(B.items)
	end, RIGHT)
	B.count = UI.Label(view, nil, "Small")
	B.count:SetPoint("BOTTOMLEFT", SMALL, SMALL)
	B.more = UI.Link(view, {text = L.AHX_MORE, onClick = function() ns.More("browse") end})
	B.more:SetPoint("BOTTOMRIGHT", -SMALL, SMALL)
	B.more:Hide()
end

local function BuildItem(right)
	local view = CreateFrame("Frame", nil, right)
	view:SetAllPoints()
	view:Hide()
	I.view = view

	-- the header: back, the item, what we saw of it, the favourite
	local head = CreateFrame("Frame", nil, view)
	head:SetPoint("TOPLEFT")
	head:SetPoint("TOPRIGHT")
	head:SetHeight(ITEM_HEAD_H)
	Skin.Box(head, "card")
	head.back = UI.Link(head, {text = L.AHX_BACK, onClick = function() ShowItem(nil) end})
	head.back:SetPoint("LEFT", PAD, 0)
	head.icon = head:CreateTexture(nil, "ARTWORK")
	head.icon:SetSize(ITEM_ICON, ITEM_ICON)
	head.icon:SetPoint("LEFT", head.back, "RIGHT", PAD, 0)
	head.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	head.fav = UI.Link(head, {text = L.AHX_FAV_ADD, onClick = function()
		if I.item then
			ns.ToggleFavorite(I.item.key)
			PaintItemHead()
		end
	end})
	head.fav:SetPoint("RIGHT", -PAD, 0)
	head.learned = UI.Label(head, nil, "Small")
	head.learned:SetPoint("RIGHT", head.fav, "LEFT", -PAD, 0)
	head.name = UI.Label(head, nil, "Heading")
	head.name:SetPoint("LEFT", head.icon, "RIGHT", GAP, 0)
	head.name:SetPoint("RIGHT", head.learned, "LEFT", -GAP, 0)
	head.name:SetWordWrap(false)
	head:EnableMouse(true)
	head:SetScript("OnEnter", function(self) if I.item then ns.ItemTip(self, nil, I.item.key) end end)
	head:SetScript("OnLeave", UI.HideTooltip)
	I.head = head

	-- the foot: quantity (a commodity), the total, Buy
	local foot = CreateFrame("Frame", nil, view)
	foot:SetPoint("BOTTOMLEFT")
	foot:SetPoint("BOTTOMRIGHT")
	foot:SetHeight(FOOT_H)
	foot.buy = UI.Button(foot, {text = L.AHX_BUY, style = "primary", width = 120, onClick = Buy})
	foot.buy:SetPoint("RIGHT")
	foot.total = UI.Label(foot, nil, "Body")
	foot.total:SetPoint("RIGHT", foot.buy, "LEFT", -PAD, 0)
	foot.qtyLabel = UI.Label(foot, L.AHX_QUANTITY, "Small")
	foot.qtyLabel:SetPoint("LEFT", SMALL, 0)
	foot.qty = UI.Input(foot, {width = 72, numeric = true, maxLetters = 6,
		onChange = function() UpdateFoot() end})
	foot.qty:SetPoint("LEFT", foot.qtyLabel, "RIGHT", GAP, 0)
	foot.max = UI.Link(foot, {text = L.AHX_MAX, onClick = function()
		foot.qty:SetText(max(Available(), 1))
		UpdateFoot()
	end})
	foot.max:SetPoint("LEFT", foot.qty, "RIGHT", GAP, 0)
	I.foot = foot

	I.list = UI.List(view, {rowHeight = ROW, spacing = 0, empty = L.AHX_SEARCHING,
		build = BuildItemRow, update = UpdateItemRow, onClick = ClickItemRow})
	I.list:SetPoint("TOPLEFT", head, "BOTTOMLEFT", 0, -(GAP + ns.HEAD_H + 2))
	I.list:SetPoint("BOTTOMRIGHT", foot, "TOPRIGHT", 0, GAP + 16)
	I.headers = ns.Headers(view, I.list, ITEM_COLS, ITEM_KEYS, I.state, function()
		SortItem()
		I.list:SetData(I.rows)
	end, RIGHT)
	I.count = UI.Label(view, nil, "Small")
	I.count:SetPoint("TOPLEFT", I.list, "BOTTOMLEFT", SMALL, -2)
	I.more = UI.Link(view, {text = L.AHX_MORE, onClick = function()
		if not I.item then return end
		if I.item.commodity then ns.More("commodity", I.item.key.itemID) else ns.More("item", I.item.key) end
	end})
	I.more:SetPoint("TOPRIGHT", I.list, "BOTTOMRIGHT", -SMALL, 0)
	I.more:Hide()
end

local function Build(frame)
	page = frame
	BuildBar()
	BuildCats()
	local right = CreateFrame("Frame", nil, page)
	right:SetPoint("BOTTOMRIGHT")
	page.right = right
	BuildBrowse(right)
	BuildItem(right)
	ShowCats(ns.db.categories)
end

local function Show()
	FillCats()
	F.Call(B.headers.Fit)
	F.Call(I.headers.Fit)
	B.headers.Paint()
	I.headers.Paint()
	if I.item then FillItem() else FillBrowse() end
end

ns.Pages.buy = {build = Build, show = Show}


--[[ The server's answers (while the window is open: Core.lua's ns.Listen) ]]--

local function Soon(key, func)
	ns:Defer(key, function() F.Call(func) end, 0.05)
end

ns:On("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED", function() Soon("browse", FillBrowse) end)
ns:On("AUCTION_HOUSE_BROWSE_RESULTS_ADDED", function() Soon("browse", FillBrowse) end)
ns:On("AUCTION_HOUSE_BROWSE_FAILURE", function() ns.Status(L.AHX_SEARCH_FAILED, "danger") end)

local function SameKey(a, b)
	return type(a) == "table" and type(b) == "table" and a.itemID == b.itemID and a.itemLevel == b.itemLevel
		and a.itemSuffix == b.itemSuffix and a.battlePetSpeciesID == b.battlePetSpeciesID
end

local function OnCommodity(itemID)
	if I.item and I.item.commodity and not F.IsSecret(itemID) and itemID == I.item.key.itemID then Soon("item", FillItem) end
end
ns:On("COMMODITY_SEARCH_RESULTS_UPDATED", OnCommodity)
ns:On("COMMODITY_SEARCH_RESULTS_ADDED", OnCommodity)

local function OnItems(itemKey)
	if I.item and not I.item.commodity and SameKey(itemKey, I.item.key) then Soon("item", FillItem) end
end
ns:On("ITEM_SEARCH_RESULTS_UPDATED", OnItems)
ns:On("ITEM_SEARCH_RESULTS_ADDED", OnItems)

ns:On("ITEM_KEY_ITEM_INFO_RECEIVED", function() Soon("names", NamesArrived) end)
ns:On("AUCTION_HOUSE_FAVORITES_UPDATED", function() if I.item then PaintItemHead() end end)
ns:On("Favorites", function() if I.item then PaintItemHead() end end)
