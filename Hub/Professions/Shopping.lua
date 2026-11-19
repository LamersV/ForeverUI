--[[
	Professions - shopping list

	Recipes and how many times to craft them, per character. A small window that
	is always visible lists the materials: what the character has (bags + bank)
	out of what is needed, which ones a vendor sells and which ones the character
	can craft. Crafting one of the recipes takes one off the list.

	At a merchant that sells missing materials, a button buys them.
--]]

local _, F = ...
local ns = F.Hub
local L = ns.L
local Prof = ns.Professions
local T = F.Theme
local Skin = T.Skin
local UI = F.UI

local Shopping = ns:NewModule("Shopping")

local POSITION = "ForeverHubShopping"
local ROW_HEIGHT, WIDTH, MAX_ROWS = 18, 250, 24
local PAD, HEADER_HEIGHT, HEADER_GAP = T.space.sm, 22, T.space.xs -- the title row and the line under it
local GREEN, RED, GRAY, GOLD = T.Hex("success"), T.Hex("danger"), T.Hex("textMuted"), T.Hex("gold")

local settings, list
local frame, rows = nil, {}
local buyButton
local needs, order = {}, {} -- itemID -> amount; item IDs sorted by name

local function Enabled()
	return settings.shopping
end


--[[ The list ]]--

function Shopping:Add(recipeID, amount)
	local recipe = Prof:GetRecipe(recipeID)
	if not recipe then
		ns:Print(L.PROF_LIST_UNKNOWN)
		return
	end
	local count = (list[recipeID] or 0) + (amount or 1)
	list[recipeID] = count > 0 and count or nil
	ns:Print(L.PROF_LIST_ADDED:format(recipe.n or recipeID, count))
	self:Update()
end

function Shopping:Remove(recipeID, amount)
	local count = (list[recipeID] or 0) - (amount or math.huge)
	list[recipeID] = count > 0 and count or nil
	self:Update()
end

function Shopping:Clear()
	wipe(list)
	self:Update()
end

function Shopping:IsEmpty()
	return next(list) == nil
end

-- Materials of every recipe on the list.
local function SortByName(a, b)
	local nameA, nameB = Prof:ItemName(a) or "", Prof:ItemName(b) or ""
	if nameA == nameB then return a < b end
	return nameA < nameB
end

local function Compute()
	wipe(needs)
	wipe(order)
	for recipeID, count in pairs(list) do
		local recipe = Prof:GetRecipe(recipeID)
		local reagents = recipe and recipe.r or {}
		for i = 1, #reagents, 2 do
			local id = reagents[i]
			if not needs[id] then
				order[#order + 1] = id
			end
			needs[id] = (needs[id] or 0) + reagents[i + 1] * count
		end
	end
	table.sort(order, SortByName)
end

-- How many of an item the list needs in all, or nil.
function Shopping:GetNeed(itemID)
	return Enabled() and needs[itemID] or nil
end

function Shopping:GetMissing(itemID)
	local need = needs[itemID]
	if not need then return 0 end
	return math.max(0, need - Prof:Count(itemID))
end


--[[ Window ]]--

local function RowEnter(row)
	if row.fuiFill then Skin.SetState(row, "hover") end
	if row.itemID then
		GameTooltip:SetOwner(row, "ANCHOR_LEFT")
		GameTooltip:SetItemByID(row.itemID)
		GameTooltip:Show()
	elseif row.recipeID then
		UI.ShowTooltip(row, row.Text:GetText(), L.PROF_LIST_RECIPE_HINT, "ANCHOR_LEFT")
	else
		UI.ShowTooltip(row, L.PROF_LIST_TITLE, L.PROF_LIST_HINT, "ANCHOR_LEFT")
	end
end

local function RowLeave(row)
	if row.fuiFill then Skin.SetState(row, "normal") end
	GameTooltip_Hide()
end

local function RowClick(row, button)
	if row.recipeID and button == "RightButton" then
		Shopping:Remove(row.recipeID, IsShiftKeyDown() and math.huge or 1)
	elseif row.itemID and IsModifiedClick("CHATLINK") then
		local _, link = (C_Item and C_Item.GetItemInfo or GetItemInfo)(row.itemID)
		if link then
			ChatEdit_InsertLink(link)
		end
	end
end

-- Row 1 is the title (the heading font, no highlight); the others are recipes and materials.
local function GetRow(i)
	local row = rows[i]
	if row then return row end
	local header = i == 1
	row = CreateFrame("Button", nil, frame)
	row:SetHeight(header and HEADER_HEIGHT or ROW_HEIGHT)
	row:SetPoint("LEFT", PAD, 0)
	row:SetPoint("RIGHT", -PAD, 0)
	row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	if not header then
		Skin.Box(row, "row") -- gold under the mouse, like every clickable row
	end
	row.Icon = row:CreateTexture(nil, "ARTWORK")
	row.Icon:SetSize(ROW_HEIGHT - 2, ROW_HEIGHT - 2)
	row.Icon:SetPoint("LEFT", 2, 0)
	row.Icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	row.Count = T.Text(row, "Number")
	row.Count:SetPoint("RIGHT", -2, 0)
	row.Count:SetJustifyH("RIGHT")
	row.Text = T.Text(row, header and "Heading" or "SmallText")
	row.Text:SetPoint("RIGHT", row.Count, "LEFT", -4, 0)
	row.Text:SetJustifyH("LEFT")
	row:SetScript("OnEnter", RowEnter)
	row:SetScript("OnLeave", RowLeave)
	row:SetScript("OnClick", RowClick)
	-- dragging a row moves the window
	row:RegisterForDrag("LeftButton")
	row:SetScript("OnDragStart", function() frame:GetScript("OnDragStart")(frame) end)
	row:SetScript("OnDragStop", function() frame:GetScript("OnDragStop")(frame) end)
	rows[i] = row
	return row
end

-- y of row i from the window's top
local function RowTop(i)
	if i == 1 then return -PAD end
	return -(PAD + HEADER_HEIGHT + HEADER_GAP + (i - 2) * ROW_HEIGHT)
end

local function SetRow(i, text, count, icon, recipeID, itemID)
	local row = GetRow(i)
	row:SetPoint("TOP", frame, "TOP", 0, RowTop(i))
	row.recipeID, row.itemID = recipeID, itemID
	row.Icon:SetShown(icon ~= nil)
	row.Icon:SetTexture(icon)
	row.Text:ClearAllPoints()
	row.Text:SetPoint("LEFT", icon and row.Icon or row, icon and "RIGHT" or "LEFT", icon and 4 or 2, 0)
	row.Text:SetPoint("RIGHT", row.Count, "LEFT", -4, 0)
	row.Text:SetText(text)
	row.Count:SetText(count or "")
	row:Show()
end

local function DefaultPoint()
	frame:ClearAllPoints()
	frame:SetPoint("RIGHT", UIParent, "RIGHT", -60, 120)
end

local function Create()
	frame = CreateFrame("Frame", "ForeverHubShopping", UIParent)
	frame:SetFrameStrata("MEDIUM")
	frame:SetClampedToScreen(true)
	frame:SetMovable(true)
	frame:EnableMouse(true)
	frame:RegisterForDrag("LeftButton")
	Skin.Box(frame, "card")
	frame:SetWidth(WIDTH)
	if not F.ApplyPoint(ns.db.positions, POSITION, frame) then
		DefaultPoint()
	end
	frame:SetScript("OnDragStart", function(self)
		GameTooltip_Hide()
		self:StartMoving()
	end)
	frame:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		self:SetUserPlaced(false)
		F.SavePoint(ns.db.positions, POSITION, self)
	end)

	-- the title row's gold line
	local line = Skin.Line(frame, "rimSoft")
	line:SetPoint("TOPLEFT", PAD, -(PAD + HEADER_HEIGHT + HEADER_GAP / 2))
	line:SetPoint("TOPRIGHT", -PAD, -(PAD + HEADER_HEIGHT + HEADER_GAP / 2))

	local clear = UI.IconButton(frame, {icon = "close", size = 20, iconSize = 12, tooltip = L.PROF_LIST_CLEAR,
		tooltipAnchor = "ANCHOR_RIGHT", onClick = function()
			if IsShiftKeyDown() then
				Shopping:Clear()
			else
				ns:Print(L.PROF_LIST_CLEAR_HINT)
			end
		end})
	clear:SetPoint("TOPRIGHT", -(PAD - 2), -(PAD + 1))
	clear:SetFrameLevel(frame:GetFrameLevel() + 5)
	frame.Clear = clear
end

local function Render()
	local n = 1
	local ready = true
	for _, id in ipairs(order) do
		if Prof:Count(id) < needs[id] then
			ready = false
			break
		end
	end
	SetRow(n, L.PROF_LIST_TITLE .. (ready and ("  " .. GREEN .. L.PROF_LIST_READY .. "|r") or ""), nil)
	rows[n].Text:SetPoint("RIGHT", frame.Clear, "LEFT", -4, 0) -- (room for the clear button)

	local recipes = {}
	for recipeID in pairs(list) do
		if Prof:GetRecipe(recipeID) then
			recipes[#recipes + 1] = recipeID
		end
	end
	table.sort(recipes, function(a, b)
		return (Prof:GetRecipe(a).n or "") < (Prof:GetRecipe(b).n or "")
	end)
	-- the recipes take at most half the rows: the materials are what the list is for
	for i, recipeID in ipairs(recipes) do
		local recipe = Prof:GetRecipe(recipeID)
		if n >= MAX_ROWS / 2 then
			n = n + 1
			SetRow(n, GRAY .. ns:Plural("PROF_LIST_MORE_RECIPES", #recipes - i + 1) .. "|r")
			break
		end
		n = n + 1
		SetRow(n, ("%dx %s"):format(list[recipeID], recipe.n or "?"), nil, recipe.i, recipeID)
	end

	for i, id in ipairs(order) do
		if n >= MAX_ROWS then
			n = n + 1
			SetRow(n, GRAY .. ns:Plural("PROF_LIST_MORE", #order - i + 1) .. "|r")
			break
		end
		local need = needs[id]
		local have, inBags = Prof:Count(id)
		local name = Prof:ItemName(id) or ("item " .. id)
		local color = have >= need and GREEN or RED
		local note = ""
		if have < need then
			if Prof:IsVendorItem(id) then
				note = " " .. GRAY .. L.PROF_LIST_VENDOR .. "|r"
			elseif Prof:GetProducer(id) then
				note = " " .. GOLD .. L.PROF_LIST_CRAFT .. "|r"
			end
		elseif inBags < need then
			note = " " .. GRAY .. L.PROF_LIST_IN_BANK .. "|r"
		end
		n = n + 1
		SetRow(n, "  " .. name .. note, ("%s%d|r/%d"):format(color, math.min(have, need), need), Prof:ItemIcon(id), nil, id)
	end

	for i = n + 1, #rows do
		rows[i]:Hide()
	end
	frame:SetHeight(PAD + HEADER_HEIGHT + HEADER_GAP + (n - 1) * ROW_HEIGHT + PAD)
end

function Shopping:Update()
	ns:Defer("shopping", function() Shopping:Refresh() end)
end

function Shopping:Refresh()
	Compute()
	local show = Enabled() and not self:IsEmpty()
	if show and not frame then
		Create()
	end
	if frame then
		frame:SetShown(show)
		if show then
			Render()
		end
	end
	self:UpdateBuyButton()
	Prof:Fire("ListChanged")
end

function Shopping:ResetPosition()
	ns.db.positions[POSITION] = nil
	if frame then
		DefaultPoint()
	end
end


--[[ Merchant ]]--

local function Missing(itemID)
	return Shopping:GetMissing(itemID)
end

local awaitingBags = false -- a purchase made, the bags not yet updated

function Shopping:UpdateBuyButton()
	local merchant = ns.Merchant
	if not (merchant and merchant.atMerchant and MerchantFrame) then
		if buyButton then buyButton:Hide() end
		return
	end
	local plan, total = {}, 0
	if Enabled() and not self:IsEmpty() then
		plan, total = merchant:PlanPurchase(Missing)
	end
	if #plan == 0 then
		if buyButton then buyButton:Hide() end
		return
	end
	if not buyButton then
		buyButton = F.UI.Button(MerchantFrame, {text = "", width = 200, style = "primary", onClick = function(button)
			-- what is missing is counted from the bags: no second purchase before they update
			awaitingBags = true
			button:SetEnabled(false)
			local bought = ns.Merchant:Buy(Missing)
			if #bought > 0 then
				ns:Print(L.PROF_LIST_BOUGHT:format(table.concat(bought, ", ")))
			else
				-- nothing bought: no bag update will come to turn it back on
				awaitingBags = false
				button:SetEnabled(true)
				ns:Print(ERR_NOT_ENOUGH_MONEY or L.PROF_LIST_BUY)
			end
		end})
		buyButton:SetPoint("BOTTOMRIGHT", MerchantFrame, "TOPRIGHT", 0, 2)
		-- (hooked: the button's own scripts keep its hover look)
		buyButton:HookScript("OnEnter", function(button)
			GameTooltip:SetOwner(button, "ANCHOR_TOP")
			GameTooltip:SetText(L.PROF_LIST_BUY)
			local r, g, b = T.RGBA("text")
			for _, entry in ipairs(button.plan or {}) do
				GameTooltip:AddDoubleLine(("%dx %s"):format(entry.amount, Prof:ItemName(entry.id) or entry.id),
					GetMoneyString(entry.cost, true), r, g, b, r, g, b)
			end
			GameTooltip:Show()
		end)
		buyButton:HookScript("OnLeave", GameTooltip_Hide)
	end
	buyButton.plan = plan
	-- short of money it still buys what it can, in the list's order (the text turns red)
	buyButton.fuiLabelColor = GetMoney() >= total and "title" or "danger"
	buyButton:SetEnabled(not awaitingBags) -- (repaints the label too)
	buyButton:SetText(L.PROF_LIST_BUY_COST:format(GetMoneyString(total, true)))
	local width = math.max(160, math.ceil(buyButton.fuiLabel:GetUnboundedStringWidth()) + 24)
	buyButton:SetWidth(width)
	buyButton.fuiLabel:SetWidth(width - 12)
	buyButton:Show()
end

-- Remember the vendor price of every material sold here.
local function ReadMerchant()
	local merchant = ns.Merchant
	if not merchant then return end
	for i = 1, GetMerchantNumItems() do
		local id = merchant:GetItemID(i)
		if id and Prof:GetRecipesUsing(id) then
			local price = merchant:GetUnitPrice(i)
			if price then
				Prof:SetVendorPrice(id, price)
			end
		end
	end
end


--[[ Module ]]--

function Shopping:OnInitialize()
	settings = ns.db.professions
	list = Prof.list
end

function Shopping:OnLogin()
	list = Prof.list -- this character's list (Professions/Data.lua opens it at login, just before)
	-- one craft of a recipe on the list takes it down by one
	local casts = CreateFrame("Frame")
	casts:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
	casts:SetScript("OnEvent", function(_, _, _, _, spellID)
		if not Enabled() or not spellID or (issecretvalue and issecretvalue(spellID)) or not list[spellID] then return end
		local recipe = Prof:GetRecipe(spellID)
		Shopping:Remove(spellID, 1)
		if not list[spellID] and recipe then
			ns:Print(L.PROF_LIST_DONE:format(recipe.n or spellID))
		end
	end)

	local function Changed()
		if frame and frame:IsShown() or buyButton and buyButton:IsShown() or ns.Merchant and ns.Merchant.atMerchant then
			Shopping:Update()
		end
	end
	ns:RegisterEvent("BAG_UPDATE_DELAYED", function()
		awaitingBags = false
		Changed()
	end)
	ns:RegisterEvent("MERCHANT_CLOSED", function() awaitingBags = false end)
	ns:RegisterEvent("BANKFRAME_OPENED", Changed)
	ns:RegisterEvent("PLAYER_MONEY", Changed)
	ns:RegisterEvent("GET_ITEM_INFO_RECEIVED", function(_, itemID)
		if needs[itemID] then Changed() end
	end)
	ns:RegisterEvent("MERCHANT_SHOW", function()
		ReadMerchant()
		-- after the junk sale and the restock
		C_Timer.After(0.5, function() Shopping:Update() end)
	end)
	ns:RegisterEvent("MERCHANT_CLOSED", function()
		if buyButton then buyButton:Hide() end
	end)
	Prof:On("RecipesChanged", Changed)

	ns:RegisterCommand("lista", function(rest)
		if rest == "limpar" or rest == "clear" then
			Shopping:Clear()
		else
			settings.shopping = not settings.shopping
			Shopping:Refresh()
		end
	end, L.PROF_LIST_COMMAND)

	self:Refresh()
end
