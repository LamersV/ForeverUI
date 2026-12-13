--[[
	ForeverUI - Auction: the Sell page (docs/interfaces/leilao.html)

	  * left: what the bags hold that the auction house takes (a commodity once, all its stacks
	    together; an item per slot), with a search; a click (or an item dropped on the list or on
	    the slot, or right-clicked in the bags) picks it
	  * right: the item (its slot, name, what we saw of it), the form (quantity and "Max",
	    price per unit, total, duration, the deposit the game asks) and "Post"; under it what is
	    on sale now (a click takes that price, minus 1)
	  * picking an item asks the server for its price (one search, from the click: the game's own
	    when it came from the bags) and suggests the lowest minus 1 copper (1 silver where copper
	    is not taken), or the last learned price when nothing is on sale

	The bags are read while the page shows, once per burst of BAG_UPDATE_DELAYED.
--]]

local _, F = ...
local ns = F.Auction
local L = ns.L
local T = F.Theme
local Skin = T.Skin
local UI = F.UI

local ipairs, pcall, type, tonumber = ipairs, pcall, type, tonumber
local floor, max, min = math.floor, math.max, math.min
local sort, wipe = table.sort, wipe
local ReadableNumber, ReadableText, Readable = F.ReadableNumber, F.ReadableText, F.Readable
local Prices = ns.Prices

F.AddStrings({
	AHX_SELL_SEARCH = "Search the bags",
	AHX_SELL_EMPTY = "Nothing in the bags can go to the auction house.",
	AHX_SELL_PICK = "Pick an item on the left, drop one here or right-click it in the bags.",
	AHX_COMMODITY = "Sold by quantity (commodity)",
	AHX_ITEM = "Sold one auction at a time",
	AHX_UNIT_PRICE = "Price per unit",
	AHX_ITEM_PRICE = "Price per item",
	AHX_TOTAL = "Total",
	AHX_DURATION = "Duration",
	AHX_DEPOSIT = "Deposit",
	AHX_OF = "of %d",
	AHX_ON_SALE = "On sale now",
	AHX_ON_SALE_NONE = "None on sale: the price is yours to choose.",
	AHX_SUGGESTED = "Suggested: the lowest on sale minus 1.",
	AHX_SUGGESTED_LEARNED = "Suggested: the price seen %s.",
	AHX_SUGGESTED_SAME = "Suggested: the lowest on sale.",
	AHX_NO_MONEY = "Not enough money for the deposit.",
	AHX_DURATION_1 = "12 hours",
	AHX_DURATION_2 = "24 hours",
	AHX_DURATION_3 = "48 hours",
}, {
	AHX_SELL_SEARCH = "Buscar nas bolsas",
	AHX_SELL_EMPTY = "Nada nas bolsas pode ir para a casa de leilões.",
	AHX_SELL_PICK = "Escolha um item à esquerda, solte um aqui ou clique com o botão direito nele nas bolsas.",
	AHX_COMMODITY = "Vendido por quantidade (mercadoria)",
	AHX_ITEM = "Vendido um leilão de cada vez",
	AHX_UNIT_PRICE = "Preço por unidade",
	AHX_ITEM_PRICE = "Preço por item",
	AHX_TOTAL = "Total",
	AHX_DURATION = "Duração",
	AHX_DEPOSIT = "Depósito",
	AHX_OF = "de %d",
	AHX_ON_SALE = "À venda agora",
	AHX_ON_SALE_NONE = "Nenhum à venda: o preço é você quem escolhe.",
	AHX_SUGGESTED = "Sugerido: o menor à venda menos 1.",
	AHX_SUGGESTED_LEARNED = "Sugerido: o preço visto %s.",
	AHX_SUGGESTED_SAME = "Sugerido: o menor à venda.",
	AHX_NO_MONEY = "Dinheiro insuficiente para o depósito.",
	AHX_DURATION_1 = "12 horas",
	AHX_DURATION_2 = "24 horas",
	AHX_DURATION_3 = "48 horas",
})

local PAD, GAP, SMALL = T.space.md, T.space.sm, T.space.xs
local LEFT_W = 280 -- the bags' column
local BAG_ROW = 26
local SLOT = 40 -- the chosen item's slot
local LABEL_W = 120 -- the form's labels
local FIELD_H = T.size.control
local SALE_ROW = 20
local GOLD_W, COIN_W = 76, 38 -- the price's boxes
local COIN = 12
local COINS = {"Interface\\MoneyFrame\\UI-GoldIcon", "Interface\\MoneyFrame\\UI-SilverIcon",
	"Interface\\MoneyFrame\\UI-CopperIcon"}

local page
local S = {bags = {}, sale = {}} -- the bags' items, the item chosen (S.item), what is on sale


--[[ Money input: gold, silver, copper ]]--

local function MoneyInput(parent, onChange)
	local box = CreateFrame("Frame", nil, parent)
	box:SetHeight(FIELD_H)
	box.fields = {}
	local x = 0
	for i, width in ipairs({GOLD_W, COIN_W, COIN_W}) do
		local field = UI.Input(box, {width = width, numeric = true, maxLetters = i == 1 and 7 or 2,
			onChange = function() onChange() end})
		field:SetPoint("LEFT", x, 0)
		field:SetJustifyH("RIGHT")
		local coin = box:CreateTexture(nil, "ARTWORK")
		coin:SetSize(COIN, COIN)
		coin:SetTexture(COINS[i])
		coin:SetPoint("LEFT", field, "RIGHT", 3, 0)
		field.coin = coin
		box.fields[i] = field
		x = x + width + 3 + COIN + GAP
	end
	box:SetWidth(x)
	function box.Get()
		local g = tonumber(box.fields[1]:GetText()) or 0
		local s = tonumber(box.fields[2]:GetText()) or 0
		local c = box.fields[3]:IsShown() and tonumber(box.fields[3]:GetText()) or 0
		return g * 10000 + min(s, 99) * 100 + min(c, 99)
	end
	function box.Set(amount)
		amount = max(floor(amount or 0), 0)
		local g, s, c = floor(amount / 10000), floor(amount / 100) % 100, amount % 100
		box.fields[1]:SetValue(g > 0 and g or "", true)
		box.fields[2]:SetValue((g > 0 or s > 0) and s or "", true)
		box.fields[3]:SetValue(amount > 0 and c or "", true)
	end
	-- (an auction house without copper: the copper box goes)
	function box.Copper(on)
		box.fields[3]:SetShown(on)
		box.fields[3].coin:SetShown(on)
	end
	return box
end


--[[ The bags ]]--

local function NameOf(link)
	return type(link) == "string" and link:match("%[(.-)%]") or nil
end

-- what the bags hold that the auction house takes: a commodity once (its stacks summed),
-- an item per slot
local function ReadBags()
	local list = S.bags
	wipe(list)
	local byID = {}
	local last = NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4
	local commodity = Enum.ItemCommodityStatus and Enum.ItemCommodityStatus.Commodity
	for bag = 0, last do
		for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
			local info = C_Container.GetContainerItemInfo(bag, slot)
			local itemID = info and ReadableNumber(info.itemID)
			if itemID then
				local location = ItemLocation:CreateFromBagAndSlot(bag, slot)
				local ok, valid = pcall(C_AuctionHouse.IsSellItemValid, location, false)
				if ok and valid then
					local count = ReadableNumber(info.stackCount) or 1
					local isCommodity = C_AuctionHouse.GetItemCommodityStatus(location) == commodity
					local entry = isCommodity and byID[itemID]
					if entry then
						entry.count = entry.count + count
					else
						local link = ReadableText(info.hyperlink)
						entry = {location = location, itemID = itemID, link = link, name = NameOf(link) or "",
							icon = ReadableNumber(info.iconFileID), quality = ReadableNumber(info.quality),
							count = count, commodity = isCommodity, bag = bag, slot = slot}
						list[#list + 1] = entry
						if isCommodity then byID[itemID] = entry end
					end
				end
			end
		end
	end
	sort(list, function(a, b)
		if a.name ~= b.name then return a.name < b.name end
		return a.count > b.count
	end)
end

local function FillBags()
	if not (page and page:IsShown()) then return end
	ReadBags()
	local query = S.query
	local shown = S.shown or {}
	S.shown = shown
	wipe(shown)
	for _, entry in ipairs(S.bags) do
		if not query or query == "" or entry.name:lower():find(query, 1, true) then shown[#shown + 1] = entry end
	end
	S.list:SetData(shown)
end

local Choose

local function Drop()
	local location = C_Cursor and C_Cursor.GetCursorItem and C_Cursor.GetCursorItem()
	if location then
		ClearCursor()
		Choose(location)
		return true
	end
	return false
end

local function BuildBagRow(row)
	row.name = ns.ItemCell(row)
	row.name:SetPoint("LEFT", GAP, 0)
	row.name:SetPoint("RIGHT", -52, 0)
	row.count = ns.NumberCell(row, "count")
	row.count:SetPoint("RIGHT", -GAP, 0)
	row.count:SetWidth(44)
	ns.Selection(row)
	row:SetScript("OnReceiveDrag", Drop)
	row:HookScript("OnEnter", function(self)
		local data = self.fuiData
		if data then ns.ItemTip(self, data.link) end
	end)
	row:HookScript("OnLeave", UI.HideTooltip)
end

local function UpdateBagRow(row, data)
	ns.PaintItemCell(row.name, data.icon, data.name, data.quality)
	row.count:SetText(data.count > 1 and data.count or "")
	local item = S.item
	row.sel:SetShown(item ~= nil and item.itemID == data.itemID and (data.commodity or (item.bag == data.bag and item.slot == data.slot)))
end

local function ClickBag(_, data)
	if Drop() or not data then return end
	T.Play("click")
	Choose(data.location)
end


--[[ The item chosen ]]--

local function Duration()
	return ns.db.duration
end

local function Quantity()
	return max(tonumber(S.form.qty:GetText()) or 0, 0)
end

local function Deposit()
	local item = S.item
	if not item then return 0 end
	local ok, deposit
	if item.commodity then
		ok, deposit = pcall(C_AuctionHouse.CalculateCommodityDeposit, item.itemID, Duration(), max(Quantity(), 1))
	else
		ok, deposit = pcall(C_AuctionHouse.CalculateItemDeposit, item.location, Duration(), max(Quantity(), 1))
	end
	return ok and ReadableNumber(deposit) or 0
end

-- the form's total, deposit and Post, from what it holds now
local function UpdateForm()
	local item, form = S.item, S.form
	if not item then return end
	local quantity, price = Quantity(), form.price.Get()
	form.total:SetText(price > 0 and quantity > 0 and ns.Money(price * quantity) or "")
	local deposit = Deposit()
	form.deposit:SetText(ns.Money(deposit))
	local afford = GetMoney() >= deposit
	form.deposit:SetTextColor(T.RGBA(afford and "text" or "danger"))
	form.post:SetEnabled(item.location:IsValid() and quantity > 0 and quantity <= item.max and price > 0 and afford)
	form.note:SetText(not afford and L.AHX_NO_MONEY or (S.suggested or ""))
	form.note:SetTextColor(T.RGBA(afford and "textMuted" or "danger"))
end

-- the price under the cheapest on sale (not under your own: the same), or the last learned
local function Suggest()
	if S.typed or not S.item then return end
	local lowest, mine
	for _, r in ipairs(S.sale) do
		if not lowest or r.unit < lowest then lowest, mine = r.unit, r.mine end
	end
	local price
	if lowest then
		if mine or not ns.db.undercut then
			price, S.suggested = lowest, L.AHX_SUGGESTED_SAME
		else
			local step = ns.Copper() and 1 or 100
			price = lowest - step
			if step == 100 then price = floor(price / 100) * 100 end
			price = max(price, step)
			S.suggested = L.AHX_SUGGESTED
		end
	else
		local learned, days = Prices.Last(S.item.itemID)
		if learned then price, S.suggested = learned, L.AHX_SUGGESTED_LEARNED:format(ns.Ago(days)) end
	end
	if price then S.form.price.Set(price) end
end

-- the item's search key: a commodity by its ID; equipment of any item level, as the game's sell
-- page asks (so the game's own query, from a bag click, answers ours too)
local function SellKey(location, isCommodity, itemID)
	if isCommodity then return C_AuctionHouse.MakeItemKey(itemID) end
	local key = C_AuctionHouse.GetItemKeyFromItem(location)
	local info = ns.KeyInfo(key)
	if info and info.equipment then
		key = {itemID = key.itemID, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = key.battlePetSpeciesID}
		return key, true
	end
	return key, false
end

local function PaintItem()
	local item, head = S.item, S.head
	S.empty:SetShown(item == nil)
	S.form:SetShown(item ~= nil)
	S.saleBox:SetShown(item ~= nil)
	if not item then
		head.icon:SetTexture(nil)
		head.name:SetText("")
		head.kind:SetText("")
		head.learned:SetText("")
		return
	end
	head.icon:SetTexture(item.icon or 134400)
	head.name:SetText(ns.QualityHex(item.quality) .. (item.name or "") .. "|r")
	head.kind:SetText(item.commodity and L.AHX_COMMODITY or L.AHX_ITEM)
	local price, days = Prices.Last(item.itemID)
	head.learned:SetText(price and L.AHX_LEARNED:format(ns.Money(price), ns.Ago(days)) or "")
	S.form.priceLabel:SetText(item.commodity and L.AHX_UNIT_PRICE or L.AHX_ITEM_PRICE)
	S.form.of:SetText(L.AHX_OF:format(item.max))
end

-- Picks the item at location. ask: send the price search (false: the game's own query, from
-- a bag click, is on its way).
Choose = function(location, ask)
	if not (location and location.IsValid and location:IsValid()) then return end
	local ok, valid = pcall(C_AuctionHouse.IsSellItemValid, location, true)
	if not (ok and valid) then return end
	local itemID = C_Item.GetItemID(location)
	local isCommodity = C_AuctionHouse.GetItemCommodityStatus(location) == (Enum.ItemCommodityStatus and Enum.ItemCommodityStatus.Commodity)
	local link = C_Item.GetItemLink(location)
	local key, bySell = SellKey(location, isCommodity, itemID)
	local bag, slot = location:GetBagAndSlot()
	S.item = {location = location, itemID = itemID, commodity = isCommodity, key = key, link = link,
		name = NameOf(link) or "", icon = C_Item.GetItemIcon(location), quality = C_Item.GetItemQuality(location),
		max = max(ReadableNumber(C_AuctionHouse.GetAvailablePostCount(location)) or 1, 1), bag = bag, slot = slot}
	S.typed, S.suggested = false, nil
	wipe(S.sale)
	S.saleList:SetData(S.sale)
	S.saleList.fuiEmpty:SetText(L.AHX_SEARCHING)
	S.form.qty:SetValue(S.item.max, true)
	S.form.price.Set(0)
	S.form.price.Copper(ns.Copper())
	PaintItem()
	Suggest()
	UpdateForm()
	S.list:Refresh()
	if ask ~= false then ns.SearchItem(key, bySell) end
end

-- what is on sale of the chosen item: {qty, unit, time, mine}
local function ReadSale()
	local item = S.item
	local rows = S.sale
	wipe(rows)
	if not item then return end
	local lowest
	if item.commodity then
		local count = ReadableNumber(C_AuctionHouse.GetNumCommoditySearchResults(item.itemID)) or 0
		for i = 1, count do
			local r = C_AuctionHouse.GetCommoditySearchResultInfo(item.itemID, i)
			local unit, qty = r and ReadableNumber(r.unitPrice), r and ReadableNumber(r.quantity)
			if unit and qty then
				rows[#rows + 1] = {qty = qty, unit = unit, time = ns.TimeLeft(nil, r.timeLeftSeconds),
					mine = (ReadableNumber(r.numOwnerItems) or 0) > 0}
				lowest = min(lowest or unit, unit)
			end
		end
	else
		local count = ReadableNumber(C_AuctionHouse.GetNumItemSearchResults(item.key)) or 0
		for i = 1, count do
			local r = C_AuctionHouse.GetItemSearchResultInfo(item.key, i)
			local buyout = r and ReadableNumber(r.buyoutAmount)
			if buyout then
				local qty = max(ReadableNumber(r.quantity) or 1, 1)
				local unit = floor(buyout / qty)
				rows[#rows + 1] = {qty = qty, unit = unit, time = ns.TimeLeft(r.timeLeft, r.timeLeftSeconds),
					mine = Readable(r.containsOwnerItem) == true}
				lowest = min(lowest or unit, unit)
			end
		end
	end
	sort(rows, function(a, b) return a.unit < b.unit end)
	if lowest then Prices.Record(item.itemID, lowest) end
end

local function FillSale()
	if not (page and page:IsShown() and S.item) then return end
	ReadSale()
	S.saleList:SetData(S.sale)
	S.saleList.fuiEmpty:SetText(L.AHX_ON_SALE_NONE)
	ns.Status(nil)
	Suggest()
	UpdateForm()
end

local function BuildSaleRow(row)
	row.unit = UI.Label(row, nil, "Number")
	row.unit:SetPoint("LEFT", GAP, 0)
	row.time = UI.Label(row, nil, "Small")
	row.time:SetPoint("RIGHT", -GAP, 0)
	row.time:SetWidth(90)
	row.time:SetJustifyH("RIGHT")
	row.qty = ns.NumberCell(row, "qty")
	row.qty:SetPoint("RIGHT", row.time, "LEFT", -GAP, 0)
	row.qty:SetWidth(60)
	row.mine = UI.Label(row, L.AHX_YOURS, "Small")
	row.mine:SetPoint("LEFT", row.unit, "RIGHT", GAP, 0)
	row.mine:SetTextColor(T.RGBA("accent"))
end

local function UpdateSaleRow(row, data)
	row.unit:SetText(ns.Money(data.unit))
	row.qty:SetText(data.qty)
	row.time:SetText(data.time)
	row.mine:SetShown(data.mine)
end

-- a row's price for ours: the same when it is yours, else 1 under (the option)
local function ClickSaleRow(_, data)
	if not (data and S.item) then return end
	T.Play("click")
	local price = data.unit
	if not data.mine and ns.db.undercut then
		local step = ns.Copper() and 1 or 100
		price = max(floor((price - step) / step) * step, step)
	end
	S.typed = true
	S.form.price.Set(price)
	UpdateForm()
end

local function Post()
	local item = S.item
	if not item then return end
	ns.Post({commodity = item.commodity, location = item.location, duration = Duration(), quantity = Quantity(),
		price = S.form.price.Get()})
end


--[[ Building ]]--

local function DurationOptions()
	return {
		{1, AUCTION_DURATION_ONE or L.AHX_DURATION_1},
		{2, AUCTION_DURATION_TWO or L.AHX_DURATION_2},
		{3, AUCTION_DURATION_THREE or L.AHX_DURATION_3},
	}
end

-- a row of the form: its label at the left, the field after it
local function FormRow(form, above, text)
	local label = UI.Label(form, text, "Small")
	label:SetTextColor(T.RGBA("title"))
	label:SetWidth(LABEL_W)
	label:SetJustifyH("RIGHT")
	if above then
		label:SetPoint("TOPLEFT", above, "BOTTOMLEFT", 0, -GAP)
	else
		label:SetPoint("TOPLEFT", 0, 0)
	end
	label:SetHeight(FIELD_H)
	return label
end

local function BuildLeft()
	local left = CreateFrame("Frame", nil, page)
	left:SetPoint("TOPLEFT")
	left:SetPoint("BOTTOMLEFT")
	left:SetWidth(LEFT_W)
	S.search = UI.SearchBox(left, {width = LEFT_W, placeholder = L.AHX_SELL_SEARCH,
		onChange = function(text)
			S.query = (text or ""):lower()
			FillBags()
		end})
	S.search:SetPoint("TOPLEFT")
	S.list = UI.List(left, {rowHeight = BAG_ROW, spacing = 0, empty = L.AHX_SELL_EMPTY,
		build = BuildBagRow, update = UpdateBagRow, onClick = ClickBag})
	S.list:SetPoint("TOPLEFT", S.search, "BOTTOMLEFT", 0, -GAP)
	S.list:SetPoint("BOTTOMRIGHT")
	S.list:SetScript("OnReceiveDrag", Drop)
	S.list:SetScript("OnMouseUp", Drop)
	S.left = left
end

local function BuildRight()
	local right = CreateFrame("Frame", nil, page)
	right:SetPoint("TOPLEFT", S.left, "TOPRIGHT", GAP, 0)
	right:SetPoint("BOTTOMRIGHT")
	Skin.Box(right, "card")
	right:SetScript("OnReceiveDrag", Drop)
	right:SetScript("OnMouseUp", Drop)

	-- the item: its slot (a drop target too), name, kind, what we saw
	local head = CreateFrame("Frame", nil, right)
	head:SetPoint("TOPLEFT", PAD, -PAD)
	head:SetPoint("TOPRIGHT", -PAD, -PAD)
	head:SetHeight(SLOT)
	local slot = CreateFrame("Button", nil, head)
	slot:SetSize(SLOT, SLOT)
	slot:SetPoint("LEFT")
	head.icon = slot:CreateTexture(nil, "ARTWORK")
	head.icon:SetPoint("TOPLEFT", 2, -2)
	head.icon:SetPoint("BOTTOMRIGHT", -2, 2)
	head.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	Skin.IconBox(slot, head.icon, 2)
	slot:SetScript("OnReceiveDrag", Drop)
	slot:SetScript("OnClick", Drop)
	slot:SetScript("OnEnter", function(self) if S.item then ns.ItemTip(self, S.item.link) end end)
	slot:SetScript("OnLeave", UI.HideTooltip)
	head.name = UI.Label(head, nil, "Heading")
	head.name:SetPoint("TOPLEFT", slot, "TOPRIGHT", GAP, -2)
	head.name:SetPoint("RIGHT")
	head.name:SetWordWrap(false)
	head.kind = UI.Label(head, nil, "Small")
	head.kind:SetPoint("TOPLEFT", head.name, "BOTTOMLEFT", 0, -SMALL)
	head.learned = UI.Label(head, nil, "Small")
	head.learned:SetPoint("LEFT", head.kind, "RIGHT", PAD, 0)
	S.head = head

	S.empty = UI.Label(right, L.AHX_SELL_PICK, "Small")
	S.empty:SetPoint("TOPLEFT", head, "BOTTOMLEFT", 0, -PAD)
	S.empty:SetPoint("RIGHT", -PAD, 0)
	S.empty:SetJustifyH("LEFT")
	S.empty:SetWordWrap(true)

	-- the form
	local form = CreateFrame("Frame", nil, right)
	form:SetPoint("TOPLEFT", head, "BOTTOMLEFT", 0, -PAD)
	form:SetPoint("RIGHT", -PAD, 0)
	form:SetHeight(5 * FIELD_H + 5 * GAP + FIELD_H)
	local qtyLabel = FormRow(form, nil, L.AHX_QUANTITY)
	form.qty = UI.Input(form, {width = 80, numeric = true, maxLetters = 6, onChange = function() UpdateForm() end})
	form.qty:SetPoint("LEFT", qtyLabel, "RIGHT", GAP, 0)
	form.max = UI.Link(form, {text = L.AHX_MAX, onClick = function()
		if S.item then
			form.qty:SetValue(S.item.max, true)
			UpdateForm()
		end
	end})
	form.max:SetPoint("LEFT", form.qty, "RIGHT", GAP, 0)
	form.of = UI.Label(form, nil, "Small")
	form.of:SetPoint("LEFT", form.max, "RIGHT", SMALL, 0)

	form.priceLabel = FormRow(form, qtyLabel, L.AHX_UNIT_PRICE)
	form.price = MoneyInput(form, function()
		S.typed = true
		UpdateForm()
	end)
	form.price:SetPoint("LEFT", form.priceLabel, "RIGHT", GAP, 0)

	local totalLabel = FormRow(form, form.priceLabel, L.AHX_TOTAL)
	form.total = UI.Label(form, nil, "Number")
	form.total:SetPoint("LEFT", totalLabel, "RIGHT", GAP, 0)

	local durationLabel = FormRow(form, totalLabel, L.AHX_DURATION)
	form.duration = UI.Dropdown(form, {width = 160, options = DurationOptions, value = ns.db.duration,
		onChange = function(value)
			ns.db.duration = value
			UpdateForm()
		end})
	form.duration:SetPoint("LEFT", durationLabel, "RIGHT", GAP, 0)

	local depositLabel = FormRow(form, durationLabel, L.AHX_DEPOSIT)
	form.deposit = UI.Label(form, nil, "Number")
	form.deposit:SetPoint("LEFT", depositLabel, "RIGHT", GAP, 0)

	form.post = UI.Button(form, {text = L.AHX_POST, style = "primary", width = 140, onClick = Post})
	form.post:SetPoint("TOPLEFT", depositLabel, "BOTTOMRIGHT", GAP, -PAD)
	form.note = UI.Label(form, nil, "Small")
	form.note:SetPoint("LEFT", form.post, "RIGHT", PAD, 0)
	form.note:SetPoint("RIGHT")
	form.note:SetJustifyH("LEFT")
	form.note:SetWordWrap(false)
	S.form = form

	-- on sale now
	local sale = CreateFrame("Frame", nil, right)
	sale:SetPoint("TOPLEFT", form, "BOTTOMLEFT", 0, -PAD)
	sale:SetPoint("BOTTOMRIGHT", -PAD, PAD)
	local title = UI.Label(sale, L.AHX_ON_SALE, "Small")
	title:SetTextColor(T.RGBA("title"))
	title:SetPoint("TOPLEFT")
	S.saleList = UI.List(sale, {rowHeight = SALE_ROW, spacing = 0, empty = L.AHX_SEARCHING,
		build = BuildSaleRow, update = UpdateSaleRow, onClick = ClickSaleRow})
	S.saleList:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -SMALL)
	S.saleList:SetPoint("BOTTOMRIGHT")
	S.saleBox = sale
end

local function Build(frame)
	page = frame
	BuildLeft()
	BuildRight()
	PaintItem()
end

local function Show()
	FillBags()
	if S.item and not S.item.location:IsValid() then S.item = nil end
	PaintItem()
	if S.item then
		S.form.duration:SetValue(ns.db.duration, true)
		UpdateForm()
	end
end

ns.Pages.sell = {build = Build, show = Show}


--[[ Events (while the window is open: Core.lua's ns.Listen) ]]--

local function Soon(key, func)
	ns:Defer(key, function() F.Call(func) end, 0.05)
end

ns:On("BAG_UPDATE_DELAYED", function()
	Soon("bags", function()
		FillBags()
		if S.item and not S.item.location:IsValid() then
			S.item = nil
			PaintItem()
		elseif S.item and page and page:IsShown() then
			S.item.max = max(ReadableNumber(C_AuctionHouse.GetAvailablePostCount(S.item.location)) or 1, 1)
			S.form.of:SetText(L.AHX_OF:format(S.item.max))
			UpdateForm()
		end
	end)
end)

ns:On("PLAYER_MONEY", function() if S.item and page and page:IsShown() then UpdateForm() end end)

ns:On("COMMODITY_SEARCH_RESULTS_UPDATED", function(itemID)
	if S.item and S.item.commodity and not F.IsSecret(itemID) and itemID == S.item.itemID then Soon("sale", FillSale) end
end)

ns:On("ITEM_SEARCH_RESULTS_UPDATED", function(itemKey)
	local item = S.item
	if item and not item.commodity and type(itemKey) == "table" and itemKey.itemID == item.itemID then
		Soon("sale", FillSale)
	end
end)

-- right-clicked in the bags (the game's sell page got it, and asked the price: Core.lua)
ns:On("BagItem", function(location)
	if page then Choose(location, false) end
end)

-- posted: the bags change (BAG_UPDATE_DELAYED); what is on sale too, when the server takes it now
ns:On("Posted", function()
	if S.item and page and page:IsShown() and ns.Ready(true) then
		S.typed = true -- (the price chosen stays for the next stack)
		ns.SearchItem(S.item.key, not S.item.commodity and S.item.key.itemLevel == 0)
	end
end)
