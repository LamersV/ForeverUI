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
local W = ns.Widgets

local Restock = ns:NewModule("Restock")

local GetItemInfo = C_Item and C_Item.GetItemInfo or GetItemInfo
local GetItemCount = C_Item and C_Item.GetItemCount or GetItemCount
local GetItemIcon = C_Item and C_Item.GetItemIconByID or GetItemIcon

local ROW_HEIGHT, WIDTH = 26, 340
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
	if not self.itemID then return end
	GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
	GameTooltip:SetItemByID(self.itemID)
	GameTooltip:Show()
end

local function GetRow(index)
	local row = rows[index]
	if row then return row end
	row = CreateFrame("Frame", nil, frame.Content)
	row:SetSize(WIDTH - 50, ROW_HEIGHT)
	row:SetPoint("TOPLEFT", 0, -(index - 1) * ROW_HEIGHT)
	row:EnableMouse(true)
	row:SetScript("OnEnter", RowOnEnter)
	row:SetScript("OnLeave", GameTooltip_Hide)

	row.Icon = row:CreateTexture(nil, "ARTWORK")
	row.Icon:SetSize(22, 22)
	row.Icon:SetPoint("LEFT", 2, 0)
	row.Icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)

	row.Remove = CreateFrame("Button", nil, row, "UIPanelCloseButton")
	row.Remove:SetSize(24, 24)
	row.Remove:SetPoint("RIGHT", 0, 0)
	row.Remove:SetScript("OnClick", function()
		Merchant():SetRestock(row.itemID, 0)
		Restock:Refresh()
	end)
	W.AttachTooltip(row.Remove, L.RESTOCK_REMOVE)

	row.Have = row:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
	row.Have:SetPoint("RIGHT", row.Remove, "LEFT", -4, 0)
	row.Have:SetWidth(46)
	row.Have:SetJustifyH("RIGHT")

	row.Amount = CreateFrame("EditBox", nil, row, "InputBoxTemplate")
	row.Amount:SetSize(48, 20)
	row.Amount:SetPoint("RIGHT", row.Have, "LEFT", -8, 0)
	row.Amount:SetAutoFocus(false)
	row.Amount:SetNumeric(true)
	row.Amount:SetMaxLetters(5)
	row.Amount:SetJustifyH("RIGHT")
	row.Amount:SetScript("OnEnterPressed", function(self)
		self:ClearFocus() -- (applied by OnEditFocusLost)
	end)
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
	W.AttachTooltip(row.Amount, L.RESTOCK_AMOUNT_TIP)

	row.Name = row:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	row.Name:SetPoint("LEFT", row.Icon, "RIGHT", 6, 0)
	row.Name:SetPoint("RIGHT", row.Amount, "LEFT", -10, 0)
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
		row.Name:SetTextColor(color and color.r or 1, color and color.g or 1, color and color.b or 1)
		if not row.Amount:HasFocus() then
			row.Amount:SetText(tostring(list[itemID]))
		end
		local have = GetItemCount(itemID) or 0
		local short = have < list[itemID]
		row.Have:SetText((short and "|cffff6060%d|r" or "|cff60ff60%d|r"):format(have))
		row:Show()
	end
	for index = #items + 1, #rows do
		rows[index]:Hide()
		rows[index].itemID = nil
	end
	frame.Content:SetHeight(math.max(1, #items * ROW_HEIGHT))
	frame.Empty:SetShown(#items == 0)
	frame.Buy:SetEnabled(Merchant().atMerchant and #items > 0 and not awaitingBags)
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

local function Build()
	frame = W.CreateWindow("ForeverHubRestock", UIParent, ns.db.positions, true)
	frame:SetSize(WIDTH, 420)
	frame:RestorePosition("CENTER", 260, 40)
	W.SetTitle(frame, ("%s%s|r %s"):format(ns.color, ns.name, L.RESTOCK_TITLE))

	local drop = W.CreateIconButton(frame, "Interface\\PaperDoll\\UI-Backpack-EmptySlot", 36)
	drop:SetPoint("TOPLEFT", 16, -34)
	drop:RegisterForClicks("LeftButtonUp")
	drop:SetScript("OnReceiveDrag", AddFromCursor)
	drop:SetScript("OnClick", AddFromCursor)
	W.AttachTooltip(drop, L.RESTOCK_DROP_TIP, L.RESTOCK_DROP)

	local hint = frame:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	hint:SetPoint("LEFT", drop, "RIGHT", 10, 0)
	hint:SetPoint("RIGHT", -16, 0)
	hint:SetJustifyH("LEFT")
	hint:SetText(L.RESTOCK_DROP_HINT)

	local header = frame:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
	header:SetPoint("TOPRIGHT", -46, -80)
	header:SetText(L.RESTOCK_HEADER)

	local scroll, content = W.CreateScrollFrame(frame)
	scroll:SetPoint("TOPLEFT", 16, -96)
	scroll:SetPoint("BOTTOMRIGHT", -32, 72)
	frame.Content = content

	frame.Empty = frame:CreateFontString(nil, "ARTWORK", "GameFontDisable")
	frame.Empty:SetPoint("TOP", scroll, "TOP", 0, -20)
	frame.Empty:SetWidth(WIDTH - 60)
	frame.Empty:SetText(L.RESTOCK_EMPTY_LIST)

	local auto = W.CreateCheck(frame, L.OPT_RESTOCK,
		function() return ns.db.merchant.restockEnabled end,
		function(value) ns.db.merchant.restockEnabled = value end)
	auto:SetPoint("BOTTOMLEFT", 14, 36)

	frame.Buy = W.CreateButton(frame, L.RESTOCK_BUY, 120, function()
		-- what is missing is counted from the bags: no second purchase before they update
		if Merchant():RestockNow() == 0 then
			ns:Print(L.RESTOCK_NOTHING)
		else
			awaitingBags = true
		end
		Restock:Refresh()
	end)
	frame.Buy:SetPoint("BOTTOMRIGHT", -14, 12)
	W.AttachTooltip(frame.Buy, L.RESTOCK_BUY_TIP)

	frame:SetScript("OnShow", function() Restock:Refresh() end)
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
