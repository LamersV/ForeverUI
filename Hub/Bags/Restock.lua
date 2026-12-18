--[[
	Restock window: the items this character keeps stocked at merchants (Bags/Merchant.lua
	buys what is missing when a merchant opens), edited without commands.
	  - drop an item on the slot at the top (or click the slot holding one) to add it, with a
	    stack as the amount;
	  - each row: the item, how many to keep (Enter applies, 0 removes), how many the bags
	    hold now, and a button to remove it;
	  - at the bottom: the automatic restock on or off, and "Buy now" at a merchant.
	/foui restock opens it; /foui restock [item] [amount] still works.
--]]

local _, F = ...
local ns = F.Hub
local L = ns.L

F.AddStrings({
	-- merchant
	RESTOCK_TITLE = "Restock",
	RESTOCK_DROP = "Add an item",
	RESTOCK_DROP_TIP = "Drop an item from the bags here (or click here holding one). It starts with a stack; type the amount to keep.",
	RESTOCK_DROP_HINT = "Drop an item here to keep it stocked. At a merchant that sells it, what is missing is bought.",
	RESTOCK_KEEP = "Keep",
	RESTOCK_HAVE = "Have",
	RESTOCK_AMOUNT_TIP = "How many to keep in the bags. Enter applies; 0 removes the item.",
	RESTOCK_REMOVE = "Remove from the list",
	RESTOCK_EMPTY_LIST = "No items yet.",
	RESTOCK_BUY = "Buy now",
	RESTOCK_BUY_TIP = "At a merchant: buys what is missing now, also with the automatic restock off.",
	RESTOCK_NOTHING = "nothing to buy here: the bags already hold it, or this merchant does not sell it.",
}, {
	RESTOCK_TITLE = "Reabastecer",
	RESTOCK_DROP = "Adicionar um item",
	RESTOCK_DROP_TIP = "Solte aqui um item das bolsas (ou clique aqui segurando um). Começa com uma pilha; digite a quantidade a manter.",
	RESTOCK_DROP_HINT = "Solte um item aqui para mantê-lo abastecido. No mercador que o vende, o que falta é comprado.",
	RESTOCK_KEEP = "Manter",
	RESTOCK_HAVE = "Tem",
	RESTOCK_AMOUNT_TIP = "Quantos manter nas bolsas. Enter aplica; 0 remove o item.",
	RESTOCK_REMOVE = "Tirar da lista",
	RESTOCK_EMPTY_LIST = "Nenhum item ainda.",
	RESTOCK_BUY = "Comprar agora",
	RESTOCK_BUY_TIP = "No mercador: compra agora o que falta, mesmo com o reabastecimento automático desligado.",
	RESTOCK_NOTHING = "nada para comprar aqui: as bolsas já têm, ou este mercador não vende.",
})

local T = F.Theme
local Skin = T.Skin
local UI = F.UI

local Restock = ns:NewModule("Restock")

local GetItemInfo = C_Item and C_Item.GetItemInfo or GetItemInfo
local GetItemCount = C_Item and C_Item.GetItemCount or GetItemCount
local GetItemIcon = C_Item and C_Item.GetItemIconByID or GetItemIcon

local ROW_HEIGHT, WIDTH, HEIGHT = T.size.row, 360, 440
local PAD = T.space.md -- (the window's padding)
local DROP_SIZE = 40
local AMOUNT_WIDTH, HAVE_WIDTH, REMOVE_SIZE = 56, 44, 20
local LIST_INSET = 4 -- the list's rows inside its card
local BAR_SPACE = 16 -- the scroll bar and its gap, right of the rows
local frame
local rows = {}
local awaitingBags = false -- "Buy now" bought, the bags not yet updated (or the merchant's
-- automatic restock still running): the button waits, so nothing is bought twice
local autoPending = false


--[[ Rows ]]--

local function Merchant()
	return ns.Merchant
end

local function Sorted()
	local list = {}
	for itemID in pairs(Merchant():GetRestockList()) do
		list[#list + 1] = itemID
	end
	table.sort(list, function(a, b)
		local nameA, nameB = GetItemInfo(a) or "", GetItemInfo(b) or ""
		if nameA ~= nameB then return nameA < nameB end
		return a < b
	end)
	return list
end

-- The item the amount was typed for (the rows may have been sorted again meanwhile).
local function Apply(row)
	local amount = tonumber(row.Amount:GetText())
	local itemID = row.Amount.editID or row.itemID
	row.Amount.editID = nil
	if itemID and amount then
		Merchant():SetRestock(itemID, amount)
	end
	Restock:Refresh()
end

local function RowOnEnter(self)
	Skin.SetState(self, "hover")
	if not self.itemID then return end
	GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
	GameTooltip:SetItemByID(self.itemID)
	GameTooltip:Show()
end

local function RowOnLeave(self)
	Skin.SetState(self, "normal")
	GameTooltip:Hide()
end

-- One line of the list: icon and name, the amount to keep (a number box), how many the bags
-- hold and the remove button. Lights up gold under the mouse, as every row of the interface.
local function GetRow(index)
	local row = rows[index]
	if row then return row end
	row = CreateFrame("Frame", nil, frame.Content)
	row:SetHeight(ROW_HEIGHT)
	row:SetPoint("TOPLEFT", 0, -(index - 1) * ROW_HEIGHT)
	row:SetPoint("TOPRIGHT", 0, -(index - 1) * ROW_HEIGHT)
	Skin.Box(row, "row")
	row:EnableMouse(true)
	row:SetScript("OnEnter", RowOnEnter)
	row:SetScript("OnLeave", RowOnLeave)

	row.Icon = row:CreateTexture(nil, "ARTWORK")
	row.Icon:SetSize(20, 20)
	row.Icon:SetPoint("LEFT", T.space.xs, 0)
	row.Icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)

	row.Remove = UI.IconButton(row, {icon = "close", size = REMOVE_SIZE, iconSize = 12, tooltip = L.RESTOCK_REMOVE,
		tooltipAnchor = "ANCHOR_TOP", onClick = function()
			Merchant():SetRestock(row.itemID, 0)
			Restock:Refresh()
		end})
	row.Remove:SetPoint("RIGHT", -T.space.xs, 0)

	row.Have = T.Text(row, "Number", "ARTWORK")
	row.Have:SetPoint("RIGHT", row.Remove, "LEFT", -T.space.xs, 0)
	row.Have:SetWidth(HAVE_WIDTH)
	row.Have:SetJustifyH("RIGHT")

	-- Enter (or a click elsewhere) applies; Escape puts the amount back
	row.Amount = UI.Input(row, {width = AMOUNT_WIDTH, height = T.size.controlSmall, numeric = true, maxLetters = 5,
		font = "Number"})
	row.Amount:SetPoint("RIGHT", row.Have, "LEFT", -T.space.sm, 0)
	row.Amount:SetJustifyH("RIGHT")
	row.Amount:SetScript("OnEscapePressed", function(self)
		self.cancel = true
		self:ClearFocus()
	end)
	row.Amount:HookScript("OnEditFocusGained", function(self)
		self.editID = row.itemID
	end)
	row.Amount:HookScript("OnEditFocusLost", function(self)
		if self.cancel then
			self.cancel = nil
			self.editID = nil
			Restock:Refresh()
		else
			Apply(row)
		end
	end)
	UI.AttachTooltip(row.Amount, L.RESTOCK_AMOUNT_TIP, "ANCHOR_TOP")

	row.Name = T.Text(row, "Body", "ARTWORK")
	row.Name:SetPoint("LEFT", row.Icon, "RIGHT", T.space.sm, 0)
	row.Name:SetPoint("RIGHT", row.Amount, "LEFT", -T.space.sm, 0)
	row.Name:SetJustifyH("LEFT")
	row.Name:SetWordWrap(false)

	rows[index] = row
	return row
end

function Restock:Refresh()
	if not (frame and frame:IsShown()) then return end
	local list = Merchant():GetRestockList()
	local items = Sorted()
	for index, itemID in ipairs(items) do
		local row = GetRow(index)
		row.itemID = itemID
		local name, _, quality = GetItemInfo(itemID)
		if not name and C_Item and C_Item.RequestLoadItemDataByID then
			C_Item.RequestLoadItemDataByID(itemID) -- shown on GET_ITEM_INFO_RECEIVED
		end
		local color = quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
		row.Icon:SetTexture(GetItemIcon(itemID) or 134400)
		row.Name:SetText(name or ("item " .. itemID))
		if color then
			row.Name:SetTextColor(color.r, color.g, color.b)
		else
			row.Name:SetTextColor(T.RGBA("text"))
		end
		if not row.Amount:HasFocus() then
			row.Amount:SetText(tostring(list[itemID]))
		end
		local have = GetItemCount(itemID) or 0
		local short = have < list[itemID]
		row.Have:SetText(T.Paint(short and "danger" or "success", have))
		row:Show()
	end
	for index = #items + 1, #rows do
		rows[index]:Hide()
		rows[index].itemID = nil
	end
	frame.Content:SetHeight(math.max(1, #items * ROW_HEIGHT))
	frame.Empty:SetShown(#items == 0)
	-- (a boolean: the theme's SetEnabled takes nil for "on")
	frame.Buy:SetEnabled((Merchant().atMerchant and #items > 0 and not awaitingBags) and true or false)
end


--[[ Adding: an item dropped on the slot ]]--

local function AddFromCursor()
	local kind, itemID = GetCursorInfo()
	if kind ~= "item" or type(itemID) ~= "number" then return end
	ClearCursor()
	local list = Merchant():GetRestockList()
	if not list[itemID] then
		-- a stack (ammo: a full quiver's worth is up to the player, so one stack too)
		local stack = select(8, GetItemInfo(itemID))
		Merchant():SetRestock(itemID, math.max(1, tonumber(stack) or 1))
	end
	Restock:Refresh()
	-- the new row's amount, ready to type
	for _, row in ipairs(rows) do
		if row:IsShown() and row.itemID == itemID then
			row.Amount:SetFocus()
			row.Amount:HighlightText()
			break
		end
	end
end


--[[ Window ]]--

--[[
	Layout (design-system window, no portrait; our medallion with the reagent bag):
	  the drop slot and its hint
	  the column labels, then the list (a card that scrolls)
	  a line, the automatic restock check box and "Buy now" (the window's main action)
--]]
local function Build()
	frame = UI.Window({name = "ForeverHubRestock", store = ns.db.positions, medallion = "Media/Bags/bag_reagent",
		title = ("%s%s|r %s"):format(ns.color, ns.name, L.RESTOCK_TITLE),
		width = WIDTH, height = HEIGHT, point = {"CENTER", 260, 40}})

	-- the drop slot: a well with a plus; an item dropped (or clicked while held) is added
	local drop = UI.IconButton(frame, {icon = "plus", size = DROP_SIZE, iconSize = 18, style = "control", sound = false,
		tooltip = {L.RESTOCK_DROP, L.RESTOCK_DROP_TIP}, tooltipAnchor = "ANCHOR_TOP", onClick = AddFromCursor})
	drop:SetPoint("TOPLEFT", PAD, frame.contentTop)
	drop:RegisterForClicks("LeftButtonUp")
	drop:SetScript("OnReceiveDrag", AddFromCursor)

	local hint = UI.Label(frame, L.RESTOCK_DROP_HINT, "Small")
	hint:SetPoint("LEFT", drop, "RIGHT", T.space.md, 0)
	hint:SetPoint("RIGHT", -PAD, 0)
	hint:SetJustifyH("LEFT")
	hint:SetWordWrap(true)

	-- the list: a card with the rows, scrolling when they do not fit
	local footerTop = PAD + T.size.control + T.space.sm + 20 + T.space.md -- Buy, gap, check, gap
	local list = CreateFrame("Frame", nil, frame)
	list:SetPoint("TOPLEFT", PAD, frame.contentTop - DROP_SIZE - T.space.lg - 16)
	list:SetPoint("BOTTOMRIGHT", -PAD, footerTop)
	Skin.Box(list, "card")

	local scroll, content = UI.ScrollArea(list)
	scroll:SetPoint("TOPLEFT", LIST_INSET, -LIST_INSET)
	scroll:SetPoint("BOTTOMRIGHT", -(LIST_INSET + BAR_SPACE), LIST_INSET)
	frame.Content = content

	-- column labels over the amount and the count (right edges matched with the rows')
	local right = LIST_INSET + BAR_SPACE + T.space.xs + REMOVE_SIZE + T.space.xs
	local have = UI.Label(frame, L.RESTOCK_HAVE, "Small")
	have:SetPoint("BOTTOMRIGHT", list, "TOPRIGHT", -right, T.space.xs)
	have:SetWidth(HAVE_WIDTH)
	have:SetJustifyH("RIGHT")
	local keep = UI.Label(frame, L.RESTOCK_KEEP, "Small")
	keep:SetPoint("BOTTOMRIGHT", have, "BOTTOMLEFT", -T.space.sm, 0)
	keep:SetWidth(AMOUNT_WIDTH)
	keep:SetJustifyH("RIGHT")

	frame.Empty = UI.Label(list, L.RESTOCK_EMPTY_LIST, "Small")
	frame.Empty:SetPoint("TOP", list, "TOP", 0, -24)

	-- footer
	local line = Skin.Line(frame, "line")
	line:SetPoint("BOTTOMLEFT", PAD, footerTop - T.space.md / 2)
	line:SetPoint("BOTTOMRIGHT", -PAD, footerTop - T.space.md / 2)

	local auto = UI.Check(frame, {label = L.OPT_RESTOCK,
		get = function() return ns.db.merchant.restockEnabled end,
		onChange = function(value) ns.db.merchant.restockEnabled = value end})
	auto:SetPoint("BOTTOMLEFT", PAD, PAD + T.size.control + T.space.sm)

	frame.Buy = UI.Button(frame, {text = L.RESTOCK_BUY, width = 120, style = "primary", onClick = function()
		-- what is missing is counted from the bags: no second purchase before they update
		if Merchant():RestockNow() == 0 then
			ns:Print(L.RESTOCK_NOTHING)
		else
			awaitingBags = true
		end
		Restock:Refresh()
	end})
	frame.Buy:SetPoint("BOTTOMRIGHT", -PAD, PAD)
	UI.AttachTooltip(frame.Buy, L.RESTOCK_BUY_TIP, "ANCHOR_TOP")

	-- (hooked: the window's own open sound stays)
	frame:HookScript("OnShow", function() Restock:Refresh() end)
end

function Restock:Open()
	if not frame then Build() end
	frame:Show()
	self:Refresh()
end

function Restock:Toggle()
	if frame and frame:IsShown() then
		frame:Hide()
	else
		self:Open()
	end
end

function Restock:OnLogin()
	local function Later()
		if frame and frame:IsShown() then ns:Defer("restock-window", function() Restock:Refresh() end) end
	end
	ns:RegisterEvent("BAG_UPDATE_DELAYED", function()
		awaitingBags = autoPending -- (the automatic restock's own purchase still to come)
		Later()
	end)
	-- the merchant's automatic restock runs after the junk is sold (a moment later): until
	-- then "Buy now" would buy the same items
	ns:RegisterEvent("MERCHANT_SHOW", function()
		autoPending = ns.db.merchant.restockEnabled and next(Merchant():GetRestockList()) ~= nil
		awaitingBags = autoPending
		if autoPending then
			C_Timer.After(3, function()
				autoPending = false
				awaitingBags = false
				Later()
			end)
		end
		Later()
	end)
	ns:RegisterEvent("MERCHANT_CLOSED", function()
		awaitingBags, autoPending = false, false
		Later()
	end)
	ns:RegisterEvent("GET_ITEM_INFO_RECEIVED", Later)
end
