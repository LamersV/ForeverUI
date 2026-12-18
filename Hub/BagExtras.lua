--[[
	In the bag window's footer:
	  - a button that opens the next container in the bags (clams, boxes, sacks...),
	    one per click, with how many are left;
	  - ammo (the equipped kind) and soul shards, with a warning when they run low.
--]]

local _, F = ...
local ns = F.Hub
local L = ns.L

F.AddStrings({
	-- automation
	OPEN_BOXES = "Open",
	OPEN_BOXES_TIP = "Opens the next box, clam or sack in the bags. One per click.",
	AMMO_LOW = "ammo running low: %d left.",
	SHARDS_LOW = "soul shards running low: %d left.",
}, {
	OPEN_BOXES = "Abrir",
	OPEN_BOXES_TIP = "Abre a próxima caixa, marisco ou saco das bolsas. Um por clique.",
	AMMO_LOW = "munição acabando: restam %d.",
	SHARDS_LOW = "fragmentos de alma acabando: restam %d.",
})

local T = F.Theme
local UI = F.UI

local BagExtras = ns:NewModule("BagExtras")

local SOUL_SHARD = 6265
local GetItemCount = C_Item and C_Item.GetItemCount or GetItemCount
local GetItemIcon = C_Item and C_Item.GetItemIconByID or GetItemIcon

local settings
local frame, openButton, counter
local openable = {} -- {bag, slot} of each container that can be opened
local warned = {}


--[[ Containers ]]--

local function IsLocked(bag, slot)
	if not (C_TooltipInfo and C_TooltipInfo.GetBagItem) then return false end
	local data = C_TooltipInfo.GetBagItem(bag, slot)
	for _, line in ipairs(data and data.lines or {}) do
		if line.leftText == LOCKED then return true end
	end
	return false
end

local function Scan()
	wipe(openable)
	for bag = 0, NUM_BAG_SLOTS or 4 do
		for slot = 1, C_Container.GetContainerNumSlots(bag) do
			local info = C_Container.GetContainerItemInfo(bag, slot)
			if info and info.hasLoot and not IsLocked(bag, slot) then
				openable[#openable + 1] = {bag, slot, info.iconFileID}
			end
		end
	end
end

-- With these windows open, using an item does not open it: it sells it (merchant), puts it in
-- the bank, attaches it to the mail or puts it in the trade.
local function Busy()
	return (ns.Merchant and ns.Merchant.atMerchant) or (ns.BagData and ns.BagData.atBank)
		or (MerchantFrame and MerchantFrame:IsShown()) or (BankFrame and BankFrame:IsShown())
		or (MailFrame and MailFrame:IsShown()) or (TradeFrame and TradeFrame:IsShown())
		or (AuctionFrame and AuctionFrame:IsShown()) or (AuctionHouseFrame and AuctionHouseFrame:IsShown())
		or false
end

local function UpdateOpen()
	if not openButton then return end
	local first = openable[1]
	if settings.openBoxes and first and not Busy() then
		openButton:SetIcon(first[3])
		openButton.fuiIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		openButton.Count:SetText(#openable > 1 and #openable or "")
		openButton:Show()
	else
		openButton:Hide()
	end
end

local function OpenNext()
	if InCombatLockdown() or Busy() then return end
	local first = openable[1]
	if first then
		C_Container.UseContainerItem(first[1], first[2])
	end
end


--[[ Ammo and shards ]]--

-- Ranged weapons that shoot ammo: bows, guns and crossbows (not wands or thrown).
local SHOOTS_AMMO = {[2] = true, [3] = true, [18] = true}
local RANGED_SLOT = 18

local function UsesAmmo()
	local weapon = GetInventoryItemID("player", RANGED_SLOT)
	if not weapon then return false end
	local _, _, _, _, _, classID, subclassID = C_Item.GetItemInfoInstant(weapon)
	return classID == 2 and SHOOTS_AMMO[subclassID] or false
end

-- The equipped ammo and how much is left, only with a weapon that shoots it.
local function Ammo()
	if not UsesAmmo() then return end
	local ok, itemID = pcall(GetInventoryItemID, "player", 0)
	if not ok then return end
	if not itemID then return nil, 0 end -- shoots ammo, none left in the slot
	return itemID, GetInventoryItemCount("player", 0) or 0
end

local function Warn(key, low, text)
	if low and not warned[key] then
		warned[key] = true
		local r, g, b = T.RGBA("warning")
		UIErrorsFrame:AddMessage(text, r, g, b)
		ns:Print(text)
	elseif not low then
		warned[key] = nil
	end
end

-- The counter in the footer and the warning are separate options.
local function UpdateCounter()
	if not (settings.ammo or settings.ammoWarn) then
		if counter then counter:Hide() end
		return
	end
	local parts = {}
	local ammoID, ammo = Ammo()
	if ammoID then
		parts[#parts + 1] = ("|T%s:14|t %d"):format(GetItemIcon(ammoID) or "", ammo)
		Warn("ammo", settings.ammoWarn and ammo < settings.ammoLow, L.AMMO_LOW:format(ammo))
	elseif ammo == 0 then
		Warn("ammo", settings.ammoWarn, L.AMMO_LOW:format(0))
	else
		Warn("ammo", false)
	end
	if select(2, UnitClass("player")) == "WARLOCK" then
		local shards = GetItemCount(SOUL_SHARD) or 0
		parts[#parts + 1] = ("|T%s:14|t %d"):format(GetItemIcon(SOUL_SHARD) or "", shards)
		Warn("shards", settings.ammoWarn and shards < 3, L.SHARDS_LOW:format(shards))
	end
	if not settings.ammo then
		wipe(parts) -- warning only
	end
	if counter then
		counter:SetText(table.concat(parts, "   "))
		counter:SetShown(#parts > 0)
	end
end


--[[ Bag window ]]--

local function Attach()
	if frame then return end
	frame = ns.Bags and ns.Bags.frames and ns.Bags.frames.inventory
	if not frame then return end

	-- a toolbar-style button (the theme's raised box) with the next container's icon
	local size = 22
	openButton = UI.IconButton(frame.Footer or frame, {icon = "Interface\\Icons\\INV_Misc_Bag_10", size = size,
		iconSize = size - 6, style = "button", color = "text", tooltip = {L.OPEN_BOXES, L.OPEN_BOXES_TIP},
		tooltipAnchor = "ANCHOR_TOP", onClick = OpenNext})
	openButton.fuiIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	openButton:RegisterForClicks("LeftButtonUp")
	if frame.Currencies then
		openButton:SetPoint("RIGHT", frame.Currencies, "LEFT", -10, 0)
	else
		openButton:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -150, 4)
	end
	-- (the theme's number over an icon, as the item marks: Bags/Item.lua)
	openButton.Count = T.IconText(openButton:CreateFontString(nil, "OVERLAY"), ns.Item.overlaySize)
	openButton.Count:SetTextColor(T.RGBA("text"))
	openButton.Count:SetPoint("BOTTOMRIGHT", -1, 1)

	counter = T.Text(frame.Footer or frame, "SmallText", "ARTWORK")
	frame:HookScript("OnShow", function() ns:Defer("bag-extras", function() BagExtras:Refresh() end) end)

	UpdateOpen()
	UpdateCounter()
end

-- Left of the currencies: the button, then the counter. The width they take is told to the
-- bag window, which leaves it out of the room for the currencies.
local function Place()
	if not (frame and openButton) then return end
	local extra = 0
	counter:ClearAllPoints()
	if openButton:IsShown() then
		extra = extra + openButton:GetWidth() + 10
		counter:SetPoint("RIGHT", openButton, "LEFT", -10, 0)
	else
		counter:SetPoint("RIGHT", frame.Currencies or openButton, "LEFT", -10, 0)
	end
	if counter:IsShown() then
		extra = extra + counter:GetStringWidth() + 10
	end
	extra = math.ceil(extra)
	if frame.footerExtra ~= extra then
		frame.footerExtra = extra
		if frame.Currencies and frame.UpdateCurrencies then frame:UpdateCurrencies() end
	end
end

-- The bags are read only while the window is open: the button and the counter live
-- there. Closed, only the cheap ammo and shard counts run, for the warnings.
local function Update()
	Attach()
	if frame and frame:IsShown() then
		Scan()
		UpdateOpen()
	end
	UpdateCounter()
	Place()
end

function BagExtras:Refresh()
	Update()
end

function BagExtras:OnInitialize()
	settings = ns.db.qol
end

function BagExtras:OnLogin()
	local function Later() ns:Defer("bag-extras", Update) end
	ns:RegisterEvent("BAG_UPDATE_DELAYED", Later)
	ns:RegisterEvent("PLAYER_ENTERING_WORLD", Later)
	-- the windows that turn a use into something else (Busy)
	for _, event in ipairs({"MERCHANT_SHOW", "MERCHANT_CLOSED", "BANKFRAME_OPENED", "BANKFRAME_CLOSED",
		"MAIL_SHOW", "MAIL_CLOSED", "TRADE_SHOW", "TRADE_CLOSED", "AUCTION_HOUSE_SHOW", "AUCTION_HOUSE_CLOSED"}) do
		ns:RegisterEvent(event, Later)
	end
	-- the equipped ammo can change without a bag update; only the player's own inventory
	local inventory = CreateFrame("Frame")
	inventory:RegisterUnitEvent("UNIT_INVENTORY_CHANGED", "player")
	inventory:SetScript("OnEvent", Later)
	if ns.Bags then
		for _, method in ipairs({"Show", "Toggle"}) do
			if ns.Bags[method] then hooksecurefunc(ns.Bags, method, Later) end
		end
	end
end
