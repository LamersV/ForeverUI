--[[
	ForeverUI - Vendor: the Buy page (docs/interfaces/vendedor.html)

	The bar: search (name or type; no accents, any case) and three filters that stay on between
	merchants: Usable (what this character can use), Hide known (recipes and books already
	learned: Hub/Bags/Merchant.lua reads the tooltip) and Upgrades (gear better than what is worn:
	Hub/Upgrade.lua's estimate, as in the item tooltips).

	Every item in one list (no pages of 10), in the merchant's order: the icon in our box with the
	lot's size, the name in its quality colour and a tag (already known, cannot use, the upgrade's
	percentage), the type and the stock under it, the price on the right (coins, and the items or
	currencies it costs; red when it cannot be paid). A known item is dimmed. A click selects it,
	a right click buys one lot at once (as the game's), Shift-click links it, Ctrl-click tries it on.

	The foot of the page: the selected item, the quantity (- and +, typed, Max: the money, the
	stock and the room in the bags), the total and Buy. Buying asks first when the game would
	(Core.lua: ns.Buy). While a Buy of several calls goes on (Core.lua's queue), its progress
	("Buying 40 / 100", our bar) takes the place of the selected item and the quantity.
--]]

local _, F = ...
local ns = F.Vendor
local L = ns.L
local T = F.Theme
local Skin = T.Skin
local Bars = T.Bars
local UI = F.UI
local Stock = ns.Stock
local Queue = ns.Queue

local ipairs, pairs = ipairs, pairs
local floor, max, min = math.floor, math.max, math.min
local wipe, concat = wipe, table.concat

local PAD, GAP, SMALL = T.space.md, T.space.sm, T.space.xs
local ROW = 40
local ICON = 32
local SEARCH_W = 180
local QTY_W = 52
local STEP = 20 -- the - and + buttons
local DIM = 0.55 -- a known item
local PROGRESS_H = 14 -- the queue's bar (as the crafting's)

-- the filters: key in ns.db, string, test
local FILTERS = {
	{"usable", "VND_F_USABLE", function(e) return e.usable end},
	{"hideKnown", "VND_F_KNOWN", function(e) return not e.known end},
	{"upgrades", "VND_F_UPGRADE", function(e) return e.upgrade == "new" or (type(e.upgrade) == "number" and e.upgrade > 0.5) end},
}

local R = {view = {}, checks = {}, qty = 1}
local page


--[[ Small pieces ]]--

-- r, g, b of an item's quality (the text colour without one); Buyback.lua's too
local function QualityRGB(quality)
	if quality and C_Item and C_Item.GetItemQualityColor then
		local r, g, b = C_Item.GetItemQualityColor(quality)
		if r then return r, g, b end
	end
	return T.RGBA("text")
end
ns.QualityRGB = QualityRGB

local function Selected()
	if not R.sel then return nil end
	for _, entry in ipairs(Stock.list) do
		if entry.link == R.sel then return entry end
	end
end

-- the price on the right: coins, then each item or currency (its icon and amount)
local function PriceText(entry)
	local parts = {}
	if entry.price > 0 then parts[#parts + 1] = ns.Coins(entry.price) end
	for _, cost in ipairs(entry.costs) do
		parts[#parts + 1] = ("%d |T%s:0:0:0:-1|t"):format(cost.value, tostring(cost.texture))
	end
	local text = concat(parts, "  ")
	if text ~= "" and not ns.Affordable(entry) then return T.Paint("danger", text) end
	return text
end

local function Tag(entry)
	if entry.known then return T.Paint("textMuted", L.VND_KNOWN) end
	if not entry.usable then return T.Paint("danger", L.VND_CANT_USE) end
	local upgrade = F.Hub and F.Hub.Upgrade
	if entry.upgrade ~= nil and upgrade and upgrade.Format then
		local text, r, g, b = upgrade:Format(entry.upgrade)
		if text then return ("|cff%02x%02x%02x%s|r"):format(r * 255, g * 255, b * 255, text) end
	end
	return ""
end

local function Detail(entry)
	local parts = {}
	if entry.kind then parts[#parts + 1] = entry.kind end
	if entry.available == 0 then
		parts[#parts + 1] = T.Paint("danger", L.VND_SOLD_OUT)
	elseif entry.available > 0 then
		parts[#parts + 1] = L.VND_STOCK:format(entry.available)
	end
	return concat(parts, "  ·  ")
end


--[[ The list ]]--

local PaintBuy

local function Fill()
	if not (page and page:IsShown()) then return end
	local view, query = R.view, R.query
	wipe(view)
	for _, entry in ipairs(Stock.list) do
		local keep = not query or query == "" or ns.SearchText(entry):find(query, 1, true) ~= nil
		for _, spec in ipairs(FILTERS) do
			if keep and ns.db[spec[1]] and not spec[3](entry) then keep = false end
		end
		if keep then view[#view + 1] = entry end
	end
	if R.sel and not Selected() then R.sel = nil end
	R.list:SetData(view)
	R.list.fuiEmpty:SetText(#Stock.list == 0 and L.VND_EMPTY or L.VND_NO_MATCH)
	PaintBuy()
end

local function ItemTip(row, entry)
	if not entry then return end
	GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
	GameTooltip:SetMerchantItem(entry.index)
	if GameTooltip_ShowCompareItem then GameTooltip_ShowCompareItem(GameTooltip) end
	GameTooltip:AddLine(L.VND_ITEM_TIP, T.RGBA("textMuted"))
	GameTooltip:Show()
end

local function BuildRow(row)
	row.iconBox = CreateFrame("Frame", nil, row)
	row.iconBox:SetSize(ICON, ICON)
	row.iconBox:SetPoint("LEFT", SMALL, 0)
	row.icon = row.iconBox:CreateTexture(nil, "ARTWORK")
	row.icon:SetAllPoints()
	row.icon:SetTexCoord(Skin.CROP, 1 - Skin.CROP, Skin.CROP, 1 - Skin.CROP)
	row.rim = Skin.IconBox(row.iconBox, row.icon, 1)
	row.count = UI.Label(row.iconBox, nil, "Number", "OVERLAY")
	row.count:SetPoint("BOTTOMRIGHT", -1, 2)

	row.price = UI.Label(row, nil, "Body")
	row.price:SetPoint("RIGHT", -GAP, 0)
	row.price:SetJustifyH("RIGHT")
	row.tag = UI.Label(row, nil, "Small")
	row.tag:SetPoint("TOPRIGHT", row.price, "TOPLEFT", -GAP, 0)
	row.tag:SetPoint("TOP", row, "TOP", 0, -5)
	row.name = UI.Label(row, nil, "Body")
	row.name:SetPoint("TOPLEFT", row.iconBox, "TOPRIGHT", GAP, -1)
	row.name:SetPoint("RIGHT", row.tag, "LEFT", -GAP, 0)
	row.name:SetJustifyH("LEFT")
	row.name:SetWordWrap(false)
	row.detail = UI.Label(row, nil, "SmallText")
	row.detail:SetPoint("BOTTOMLEFT", row.iconBox, "BOTTOMRIGHT", GAP, 1)
	row.detail:SetPoint("RIGHT", row.price, "LEFT", -GAP, 0)
	row.detail:SetJustifyH("LEFT")
	row.detail:SetWordWrap(false)

	row.sel = Skin.Sliced(row, "fill", "BACKGROUND", -5, "accentSoft")
	row.sel:SetAllPoints()
	row:HookScript("OnEnter", function(self) F.Call(ItemTip, self, self.fuiData) end)
	row:HookScript("OnLeave", UI.HideTooltip)
end

local function UpdateRow(row, entry)
	local dim = entry.known or entry.available == 0
	row.icon:SetTexture(entry.icon or 134400)
	row.icon:SetDesaturated(dim)
	row.icon:SetAlpha(dim and DIM or 1)
	if entry.usable then row.icon:SetVertexColor(1, 1, 1) else row.icon:SetVertexColor(T.RGBA("danger")) end
	F.SkinKit.PaintQualityRim(row.rim, QualityRGB(entry.quality))
	row.count:SetText(entry.stack > 1 and entry.stack or "")
	row.name:SetText(entry.name)
	local r, g, b = QualityRGB(entry.quality)
	row.name:SetTextColor(r, g, b, dim and DIM or 1)
	row.tag:SetText(Tag(entry))
	row.detail:SetText(Detail(entry))
	row.detail:SetAlpha(dim and DIM or 1)
	row.price:SetText(PriceText(entry))
	row.price:SetAlpha(dim and DIM or 1)
	row.sel:SetShown(R.sel ~= nil and entry.link == R.sel)
end

local SetQty

local function Select(entry)
	R.sel = entry and entry.link or nil
	R.qty = entry and entry.stack or 1
	R.list:Refresh()
	PaintBuy()
end

local function ClickRow(_, entry, button)
	if not entry then return end
	if HandleModifiedItemClick and entry.link and IsModifiedClick() and HandleModifiedItemClick(entry.link) then return end
	if button == "RightButton" then
		ns.Buy(entry, entry.stack)
		return
	end
	if R.sel == entry.link then return end
	T.Play("click")
	Select(entry)
end


--[[ The foot: quantity, total, Buy ]]--

SetQty = function(value)
	local entry = Selected()
	local step = entry and entry.stack or 1
	local top = entry and max(ns.MaxQuantity(entry), step) or 1
	value = floor(tonumber(value) or step)
	value = floor(value / step + 0.5) * step -- (whole lots)
	R.qty = max(step, min(value, top))
	if R.qtyBox then R.qtyBox:SetValue(R.qty, true) end
end

-- the queue's progress (Core.lua) while it goes on: true then
local function PaintQueue()
	local busy = Queue.active
	R.progress:SetShown(busy)
	if not busy then return false end
	R.progress.text:SetText(L.VND_PROGRESS:format(min(Queue.done + Queue.asked, Queue.total), Queue.total))
	R.progress:SetValue(Queue.total > 0 and Queue.done / Queue.total or 0)
	return true
end

PaintBuy = function()
	if not R.progress then return end -- (the foot not built yet)
	local busy = PaintQueue()
	local entry = Selected()
	local shown = entry ~= nil and not busy
	for _, part in ipairs({R.selIconBox, R.selName, R.minus, R.qtyBox, R.plus, R.max, R.total}) do part:SetShown(shown) end
	R.hint:SetShown(entry == nil and not busy)
	if not shown then
		R.buy:SetEnabled(false)
		return
	end
	R.selIcon:SetTexture(entry.icon or 134400)
	R.selName:SetText(entry.name)
	R.selName:SetTextColor(QualityRGB(entry.quality))
	SetQty(R.qty)
	local lots = R.qty / entry.stack
	R.total:SetText(L.VND_TOTAL:format(ns.CostText(entry, lots)))
	R.buy:SetEnabled((ns.CanBuy(entry)))
end

local function BuyTip(self)
	local can, why = ns.CanBuy(Selected())
	UI.ShowTooltip(self, L.VND_BUY, can and L.VND_BUY_TIP or T.Paint("danger", why), "ANCHOR_TOP")
end

local function BuildFoot()
	local bar = CreateFrame("Frame", nil, page)
	bar:SetPoint("BOTTOMLEFT")
	bar:SetPoint("BOTTOMRIGHT")
	bar:SetHeight(T.size.control)
	R.buy = UI.Button(bar, {text = L.VND_BUY, style = "primary", width = 110,
		onClick = function() ns.Buy(Selected(), R.qty) end})
	R.buy:SetPoint("RIGHT")
	R.buy:SetMotionScriptsWhileDisabled(true)
	R.buy:HookScript("OnEnter", BuyTip)
	R.buy:HookScript("OnLeave", UI.HideTooltip)

	R.selIconBox = CreateFrame("Frame", nil, bar)
	R.selIconBox:SetSize(T.size.control, T.size.control)
	R.selIconBox:SetPoint("LEFT")
	R.selIcon = R.selIconBox:CreateTexture(nil, "ARTWORK")
	R.selIcon:SetAllPoints()
	R.selIcon:SetTexCoord(Skin.CROP, 1 - Skin.CROP, Skin.CROP, 1 - Skin.CROP)
	Skin.IconBox(R.selIconBox, R.selIcon, 1)

	R.minus = UI.IconButton(bar, {icon = "minus", size = STEP, iconSize = 12,
		onClick = function()
			local entry = Selected()
			SetQty(R.qty - (entry and entry.stack or 1))
			PaintBuy()
		end})
	R.qtyBox = UI.Input(bar, {width = QTY_W, numeric = true, maxLetters = 4, value = 1,
		onCommit = function(text)
			SetQty(text)
			PaintBuy()
		end})
	R.qtyBox:SetJustifyH("CENTER")
	R.plus = UI.IconButton(bar, {icon = "plus", size = STEP, iconSize = 12,
		onClick = function()
			local entry = Selected()
			SetQty(R.qty + (entry and entry.stack or 1))
			PaintBuy()
		end})
	R.max = UI.Link(bar, {text = L.VND_MAX, onClick = function()
		local entry = Selected()
		if entry then SetQty(ns.MaxQuantity(entry)) end
		PaintBuy()
	end})
	UI.AttachTooltip(R.max, L.VND_MAX_TIP)
	R.total = UI.Label(bar, nil, "Body")
	R.total:SetJustifyH("RIGHT")
	R.total:SetWordWrap(false)

	-- right to left from Buy: total, Max, +, quantity, -; the name takes what is left
	R.total:SetPoint("RIGHT", R.buy, "LEFT", -PAD, 0)
	R.max:SetPoint("RIGHT", R.total, "LEFT", -PAD, 0)
	R.plus:SetPoint("RIGHT", R.max, "LEFT", -GAP, 0)
	R.qtyBox:SetPoint("RIGHT", R.plus, "LEFT", -SMALL, 0)
	R.minus:SetPoint("RIGHT", R.qtyBox, "LEFT", -SMALL, 0)
	R.selName = UI.Label(bar, nil, "Body")
	R.selName:SetPoint("LEFT", R.selIconBox, "RIGHT", GAP, 0)
	R.selName:SetPoint("RIGHT", R.minus, "LEFT", -GAP, 0)
	R.selName:SetJustifyH("LEFT")
	R.selName:SetWordWrap(false)
	R.hint = UI.Label(bar, L.VND_PICK, "Small")
	R.hint:SetPoint("LEFT")
	R.hint:SetPoint("RIGHT", R.buy, "LEFT", -GAP, 0)
	R.hint:SetJustifyH("LEFT")
	R.selIconBox:Hide()

	-- the queue's progress, in place of the selected item and the quantity while it goes on (the
	-- crafting's "Crafting 3 / 10" bar)
	local progress = CreateFrame("StatusBar", nil, bar)
	progress:SetHeight(PROGRESS_H)
	progress:SetPoint("LEFT", 2, 0)
	progress:SetPoint("RIGHT", R.buy, "LEFT", -(PAD + 2), 0)
	progress:SetStatusBarTexture("Interface\\Buttons\\WHITE8x8")
	progress:SetMinMaxValues(0, 1)
	Bars.Track(progress, progress, 2, 2, "OVERLAY", 2) -- (on the bar itself: hidden with it)
	progress.round = Bars.RoundFill(progress, "ARTWORK", 1)
	Bars.RoundFillOn(progress.round, progress:GetStatusBarTexture())
	Bars.PaintRoundFill(progress.round, T.RGBA("accent"))
	progress.text = UI.Label(progress, nil, "Small", "OVERLAY")
	progress.text:SetPoint("CENTER")
	progress.text:SetTextColor(T.RGBA("text"))
	progress.text:SetShadowOffset(1, -1)
	progress:Hide()
	R.progress = progress
	return bar
end


--[[ The page ]]--

local function Build(p)
	page = p
	R.search = UI.SearchBox(page, {width = SEARCH_W, placeholder = L.VND_SEARCH,
		onChange = function(text)
			R.query = F.Fold(text)
			Fill()
		end})
	R.search:SetPoint("TOPLEFT")
	local anchor = R.search
	for _, spec in ipairs(FILTERS) do
		local key = spec[1]
		local check = UI.Check(page, {label = L[spec[2]], tooltip = {L[spec[2]], L[spec[2] .. "_TIP"]},
			value = ns.db[key],
			onChange = function(value)
				ns.db[key] = value and true or false
				Fill()
			end})
		check:SetPoint("LEFT", anchor, "RIGHT", PAD, 0)
		R.checks[key] = check
		anchor = check
	end

	local bar = BuildFoot()
	R.list = UI.List(page, {rowHeight = ROW, spacing = 2, empty = L.VND_EMPTY,
		build = BuildRow, update = UpdateRow, onClick = ClickRow})
	R.list:SetPoint("TOPLEFT", R.search, "BOTTOMLEFT", 0, -GAP)
	R.list:SetPoint("BOTTOMRIGHT", bar, "TOPRIGHT", 0, GAP)

	page:SetScript("OnShow", function() F.Call(Fill) end)
end

ns.Page("buy", Build)

ns:On("Stock", function() F.Call(Fill) end)

ns:On("Money", function()
	if not (page and page:IsShown()) then return end
	R.list:Refresh()
	F.Call(PaintBuy)
end)

-- the queue of purchases went on or ended (Core.lua)
ns:On("Buying", function()
	if page and page:IsShown() then F.Call(PaintBuy) end
end)

-- a new merchant: nothing selected, the search empty (the filters stay)
ns:On("Opening", function()
	R.sel, R.qty, R.query = nil, 1, nil
	if R.search then R.search:SetValue("", true) end
	for key, check in pairs(R.checks) do check:SetValue(ns.db[key] and true or false, true) end
end)
