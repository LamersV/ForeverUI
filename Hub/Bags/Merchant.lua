--[[
	Merchant helpers

	Junk: gray items plus items the player marked (Alt+click in the bags), minus gray
	items the player chose to keep. Sold from the "sell junk" button, or on its own
	when a merchant opens (option), in small batches so the server accepts every sale.

	Lock (ns.ItemLock): an item locked with Alt+right-click in the bags (by item ID, for the
	whole account) is never junk, never sold by the addon and never marked as worth
	disenchanting; a padlock shows on it and a line in its tooltip. The game's own actions (a
	right-click at a merchant, Disenchant) are not blocked: they are the player's clicks.

	Repair: when a merchant that repairs opens, guild funds first (if allowed and
	enough), then the player's money.

	On opening a merchant the steps run in order: sell, repair, restock, so the money
	from the junk pays the repair. Holding Shift while opening skips all of them.

	Restock: per character list of item -> amount to keep in the bags. When a
	merchant that sells one of them opens, the missing amount is bought.

	Known: a recipe, book or anything else the vendor sells that this character already knows
	(its tooltip says "Already known", ITEM_SPELL_KNOWN) shows greyed out in the vendor window:
	icon desaturated, name grey. After each of the game's page updates
	(MerchantFrame_UpdateMerchantInfo, followed: it runs inside MerchantFrame_Update, so the
	vendor skin, which follows the latter, already sees our grey and no red wash), only through
	the widgets' own methods; the game sets them all again on the next update.
--]]

local _, F = ...
local ns = F.Hub
local L = ns.L

F.AddStrings({
	-- /foui commands (the help of each in the command list)
	CMD_JUNK = "Sell junk (at a merchant)",
	CMD_RESTOCK = "Items to keep stocked: the window, or /foui restock [item link] [amount]",
	-- merchant
	ITEM_LOCKED = "%s locked: never sold as junk nor marked to disenchant.",
	ITEM_UNLOCKED = "%s unlocked.",
	ITEM_LOCKED_JUNK = "%s is locked: unlock it first (Alt+right-click).",
	JUNK_NONE = "no junk to sell.",
	JUNK_SOLD = "sold %d junk items for %s.",
	JUNK_SOLD_ONE = "sold %d junk item for %s.",
	JUNK_MARKED = "%s will be sold as junk.",
	JUNK_UNMARKED = "%s is no longer junk.",
	JUNK_KEEP = "%s will be kept (not sold).",
	JUNK_UNKEEP = "%s will be sold as junk again.",
	RESTOCK_EMPTY = "no items to restock.",
	RESTOCK_SET = "%s: keeping %d in the bags.",
	RESTOCK_REMOVED = "%s removed from restock.",
	RESTOCKED = "bought %s.",
	-- merchant: automatic
	REPAIRED = "equipment repaired for %s.",
	REPAIRED_GUILD = "equipment repaired for %s from guild funds.",
	REPAIR_NO_MONEY = "not enough money to repair (%s).",
}, {
	CMD_JUNK = "Vende o lixo (no vendedor)",
	CMD_RESTOCK = "Itens para reabastecer: a janela, ou /foui restock [link do item] [quantidade]",
	ITEM_LOCKED = "%s travado: nunca será vendido como lixo nem marcado para desencantar.",
	ITEM_UNLOCKED = "%s destravado.",
	ITEM_LOCKED_JUNK = "%s está travado: destrave antes (Alt+clique direito).",
	JUNK_NONE = "nenhum lixo para vender.",
	JUNK_SOLD = "%d itens de lixo vendidos por %s.",
	JUNK_SOLD_ONE = "%d item de lixo vendido por %s.",
	JUNK_MARKED = "%s será vendido como lixo.",
	JUNK_UNMARKED = "%s não é mais lixo.",
	JUNK_KEEP = "%s será guardado (não será vendido).",
	JUNK_UNKEEP = "%s volta a ser vendido como lixo.",
	RESTOCK_EMPTY = "nenhum item para reabastecer.",
	RESTOCK_SET = "%s: manter %d nas bolsas.",
	RESTOCK_REMOVED = "%s removido do reabastecimento.",
	RESTOCKED = "comprado: %s.",
	REPAIRED = "equipamento reparado por %s.",
	REPAIRED_GUILD = "equipamento reparado por %s com fundos da guilda.",
	REPAIR_NO_MONEY = "dinheiro insuficiente para reparar (%s).",
})

local T = F.Theme

local Merchant = ns:NewModule("Merchant")
Merchant.atMerchant = false

local C_Container = C_Container
local GetContainerNumSlots, GetContainerItemInfo = C_Container.GetContainerNumSlots, C_Container.GetContainerItemInfo
local GetItemInfo = C_Item and C_Item.GetItemInfo or GetItemInfo
local GetItemCount = C_Item and C_Item.GetItemCount or GetItemCount
local NUM_BAGS = NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4
local SELL_BATCH, SELL_DELAY = 8, 0.25

local settings, restock -- ns.db.bags, this character's restock list


--[[ Lock ]]--

local ItemLock = {}
ns.ItemLock = ItemLock

local function ItemIDOf(item)
	if type(item) == "number" then return item end
	if type(item) == "string" and not F.IsSecret(item) then return tonumber(item:match("item:(%d+)")) end
end

-- item: an item ID or a link.
function ItemLock:IsLocked(item)
	local id = settings and ItemIDOf(item)
	return id ~= nil and settings.locked[id] == true
end

function ItemLock:Toggle(bag, slot)
	local info = GetContainerItemInfo(bag, slot)
	if not info or not info.itemID then return end
	local id = info.itemID
	settings.locked[id] = not settings.locked[id] or nil
	ns:Print((settings.locked[id] and L.ITEM_LOCKED or L.ITEM_UNLOCKED):format(info.hyperlink or ""))
	T.Play(settings.locked[id] and "checkOn" or "checkOff")
	if ns.Bags and ns.Bags.active then
		ns.Bags:UpdateItems()
	end
end


--[[ Junk ]]--

function Merchant:IsJunk(info)
	if not info or not info.itemID or info.hasNoValue then return false end
	local id = info.itemID
	if settings.locked[id] then return false end
	if settings.junkMarked[id] then return true end
	return info.quality == 0 and not settings.junkKeep[id]
end

local function SellPrice(info)
	local price = select(11, GetItemInfo(info.hyperlink or info.itemID))
	return (price or 0) * (info.stackCount or 1)
end

-- Every junk slot in the bags, with the total vendor value. The sale asks the game, so what is
-- sold is what is in the slot now.
function Merchant:GetJunk()
	local slots, value = {}, 0
	for bag = 0, NUM_BAGS do
		for slot = 1, GetContainerNumSlots(bag) or 0 do
			local info = GetContainerItemInfo(bag, slot)
			if self:IsJunk(info) then
				slots[#slots + 1] = {bag, slot}
				value = value + SellPrice(info)
			end
		end
	end
	return slots, value
end

-- How many junk slots and their vendor value, from the bag data the Hub keeps (ns.BagData.live):
-- the bag window's footer, at every update at a merchant, so no list is made.
function Merchant:GetJunkSummary()
	local count, value = 0, 0
	local live = ns.BagData and ns.BagData.live
	if not live then return count, value end
	for bag = 0, NUM_BAGS do
		local liveBag = live[bag]
		for slot = 1, liveBag and liveBag.size or 0 do
			local info = liveBag[slot]
			if self:IsJunk(info) then
				count = count + 1
				value = value + SellPrice(info)
			end
		end
	end
	return count, value
end

local selling

-- silent: no message when there is nothing to sell. onDone: called when the sale ends.
function Merchant:SellJunk(silent, onDone)
	if selling or not self.atMerchant then return end
	local slots, value = self:GetJunk()
	if #slots == 0 then
		if not silent then
			ns:Print(L.JUNK_NONE)
		end
		if onDone then onDone() end
		return
	end

	selling = true
	local index = 1
	local function Step()
		-- outside a merchant, "using" an item would equip or consume it
		if not Merchant.atMerchant then
			selling = false
			return
		end
		-- (no item use in a fight: the rest goes on after it, if the merchant is still open)
		if F:InCombat() then
			F:RunOutOfCombat("bags-selljunk", Step)
			return
		end
		for _ = 1, SELL_BATCH do
			local entry = slots[index]
			if not entry then
				selling = false
				ns:Print(ns:Plural("JUNK_SOLD", #slots, GetMoneyString(value, true)))
				-- give the server a moment to credit the money before repairing
				if onDone then C_Timer.After(SELL_DELAY, onDone) end
				return
			end
			local info = GetContainerItemInfo(entry[1], entry[2])
			if info and not info.isLocked and Merchant:IsJunk(info) then
				C_Container.UseContainerItem(entry[1], entry[2])
			end
			index = index + 1
		end
		C_Timer.After(SELL_DELAY, Step)
	end
	Step()
end

-- Alt+click in the bags: gray items toggle "keep", others toggle "junk".
function Merchant:ToggleJunk(bag, slot)
	local info = GetContainerItemInfo(bag, slot)
	if not info or not info.itemID then return end
	local id, link = info.itemID, info.hyperlink or ""
	if settings.locked[id] then
		ns:Print(L.ITEM_LOCKED_JUNK:format(link))
		return
	end
	if info.quality == 0 then
		settings.junkKeep[id] = not settings.junkKeep[id] or nil
		ns:Print((settings.junkKeep[id] and L.JUNK_KEEP or L.JUNK_UNKEEP):format(link))
	else
		settings.junkMarked[id] = not settings.junkMarked[id] or nil
		ns:Print((settings.junkMarked[id] and L.JUNK_MARKED or L.JUNK_UNMARKED):format(link))
	end
	if ns.Bags and ns.Bags.active then
		ns.Bags:UpdateItems()
	end
end


--[[ Restock ]]--

local function MerchantItem(index)
	if C_MerchantFrame and C_MerchantFrame.GetItemInfo then
		local info = C_MerchantFrame.GetItemInfo(index)
		if info then
			return info.price, info.stackCount, info.numAvailable, info.hasExtendedCost
		end
	end
	local _, _, price, stackCount, numAvailable, _, _, extendedCost = GetMerchantItemInfo(index)
	return price, stackCount, numAvailable, extendedCost
end

function Merchant:GetItemID(index)
	local id = GetMerchantItemID and GetMerchantItemID(index)
	if not id then
		local link = GetMerchantItemLink(index)
		id = link and tonumber(link:match("item:(%d+)"))
	end
	return id
end

-- Price of one unit for gold, or nil (sold for tokens or other items).
function Merchant:GetUnitPrice(index)
	local price, stackCount, _, extendedCost = MerchantItem(index)
	if price and price > 0 and not extendedCost then
		return price / math.max(stackCount or 1, 1)
	end
end

-- What would be bought for want(itemID) -> amount missing: a list of
-- {index, amount, cost} and the total cost. Merchants sell in batches of
-- stackCount, so amounts are rounded up to whole batches.
function Merchant:PlanPurchase(want)
	local plan, total = {}, 0
	if not self.atMerchant then return plan, total end
	for index = 1, GetMerchantNumItems() do
		local id = self:GetItemID(index)
		local need = id and want(id)
		if need and need > 0 then
			local price, stackCount, numAvailable, extendedCost = MerchantItem(index)
			stackCount = math.max(stackCount or 1, 1)
			if price and price > 0 and not extendedCost then
				local amount = math.ceil(need / stackCount) * stackCount
				if numAvailable and numAvailable >= 0 then
					amount = math.min(amount, numAvailable * stackCount)
				end
				if amount > 0 then
					local cost = amount / stackCount * price
					plan[#plan + 1] = {index = index, id = id, amount = amount, stack = stackCount, cost = cost}
					total = total + cost
				end
			end
		end
	end
	return plan, total
end

-- Buys what want(itemID) asks for, as far as the money (or budget) goes. Returns the
-- "amount x link" texts of what was bought.
function Merchant:Buy(want, budget)
	local bought = {}
	local money = math.max(0, budget or GetMoney())
	for _, entry in ipairs((self:PlanPurchase(want))) do
		local unit = entry.cost / entry.amount
		local amount = math.min(entry.amount, math.floor(money / (unit * entry.stack)) * entry.stack)
		if amount > 0 then
			local maxStack = math.max(GetMerchantItemMaxStack(entry.index) or entry.stack, entry.stack)
			local chunk = math.floor(maxStack / entry.stack) * entry.stack
			local remaining = amount
			while remaining > 0 do
				local quantity = math.min(remaining, chunk)
				BuyMerchantItem(entry.index, quantity)
				remaining = remaining - quantity
			end
			money = money - amount * unit
			bought[#bought + 1] = amount .. "x " .. (GetMerchantItemLink(entry.index) or entry.id)
		end
	end
	return bought
end

-- reserved: money the repair just asked for, which GetMoney() still counts until the server
-- answers (and the guild repair may fall back to the character's own gold).
-- force: from the restock window's button (also with the automatic restock turned off).
-- Returns how many items were bought.
local function Restock(reserved, force)
	if not (force or ns.db.merchant.restockEnabled) or not next(restock) then return 0 end
	local bought = Merchant:Buy(function(id)
		local want = restock[id]
		return want and want - GetItemCount(id)
	end, GetMoney() - (reserved or 0))
	if #bought > 0 then
		ns:Print(L.RESTOCKED:format(table.concat(bought, ", ")))
	end
	return #bought
end

-- For the restock window (Bags/Restock.lua): this character's list, itemID -> amount.
function Merchant:GetRestockList()
	return restock
end

function Merchant:SetRestock(itemID, amount)
	restock[itemID] = amount and amount > 0 and amount or nil
end

-- Buys now what the list misses (at a merchant). Returns how many items were bought.
function Merchant:RestockNow()
	if not self.atMerchant then return 0 end
	return Restock(0, true)
end

-- /foui restock [item] [amount]
local function RestockCommand(rest)
	-- no arguments: the window
	if rest == "" and ns.Restock then
		ns.Restock:Toggle()
		return
	end
	local id = tonumber(rest:match("item:(%d+)") or rest:match("^(%d+)%s"))
	local amount = tonumber(rest:match("(%d+)%s*$"))
	if not id or not amount or rest:match("^%d+$") then
		ns:Print(L.RESTOCK_HELP)
		if next(restock) then
			for itemID, want in pairs(restock) do
				local link = select(2, GetItemInfo(itemID)) or ("item " .. itemID)
				print(("  %s: |cffffffff%d|r"):format(link, want))
			end
		else
			print("  " .. L.RESTOCK_EMPTY)
		end
		return
	end
	restock[id] = amount > 0 and amount or nil
	local link = select(2, GetItemInfo(id)) or ("item " .. id)
	ns:Print(amount > 0 and L.RESTOCK_SET:format(link, amount) or L.RESTOCK_REMOVED:format(link))
	if ns.Restock then ns.Restock:Refresh() end
end


--[[ Repair ]]--

-- Returns the money spent (0 when there was not enough).
local function RepairOwn(cost)
	if GetMoney() >= cost then
		RepairAllItems()
		ns:Print(L.REPAIRED:format(GetMoneyString(cost, true)))
		return cost
	else
		ns:Print(L.REPAIR_NO_MONEY:format(GetMoneyString(cost, true)))
		return 0
	end
end

-- for Vendor/ (our vendor window's button): everything repaired now, from guild funds (guild true)
-- or the character's money, with the same chat line as the automatic repair
function Merchant:RepairNow(guild)
	local cost, needed = GetRepairAllCost()
	if not needed or not cost or cost <= 0 then return end
	if guild then
		RepairAllItems(true)
		ns:Print(L.REPAIRED_GUILD:format(GetMoneyString(cost, true)))
	else
		RepairOwn(cost)
	end
end

-- Returns the money to keep for the repair (see Restock).
local function Repair()
	if not ns.db.merchant.autoRepair then return 0 end
	if not Merchant.atMerchant or not (CanMerchantRepair and CanMerchantRepair()) then return 0 end
	local cost, needed = GetRepairAllCost()
	if not needed or not cost or cost <= 0 then return 0 end

	local limit = GetGuildBankWithdrawMoney and GetGuildBankWithdrawMoney() or 0
	if ns.db.merchant.guildRepair and IsInGuild() and CanGuildBankRepair and CanGuildBankRepair()
		and (limit == -1 or limit >= cost) then -- -1: no limit (guild master)
		-- the guild bank balance is unknown until the bank is opened, so try and check
		RepairAllItems(true)
		C_Timer.After(0.5, function()
			if not Merchant.atMerchant then return end
			local left = GetRepairAllCost()
			if left and left > 0 then
				RepairOwn(left)
			else
				ns:Print(L.REPAIRED_GUILD:format(GetMoneyString(cost, true)))
			end
		end)
		return cost -- kept until the guild's answer: the fallback may need it
	end
	return RepairOwn(cost)
end


--[[ Known items at the vendor ]]--

local knownCache = {} -- link -> true / false (reset when the character learns something)

local function IsKnown(index, link)
	local known = knownCache[link]
	if known ~= nil then return known end
	local data = C_TooltipInfo and C_TooltipInfo.GetMerchantItem and C_TooltipInfo.GetMerchantItem(index)
	if not (data and data.lines) then return false end
	known = false
	for _, line in ipairs(data.lines) do
		local text = F.ReadableText(line.leftText)
		if text and text == ITEM_SPELL_KNOWN then
			known = true
			break
		end
	end
	knownCache[link] = known
	return known
end

-- for Vendor/ (our vendor window): does this character already know the item at index (its link)?
function Merchant:IsKnown(index, link)
	return link ~= nil and IsKnown(index, link) or false
end

local function GreyKnown()
	local frame = _G.MerchantFrame
	if not (ns.db.merchant.knownGray and F.IsFrame(frame) and frame:IsShown()) then return end
	if frame.selectedTab ~= 1 or not GetMerchantItemLink then return end
	local perPage = MERCHANT_ITEMS_PER_PAGE or 10
	local first = ((tonumber(frame.page) or 1) - 1) * perPage
	for i = 1, perPage do
		local row = _G["MerchantItem" .. i]
		local button = F.IsFrame(row) and row.ItemButton
		local link = F.IsFrame(button) and button:IsShown() and F.ReadableText(GetMerchantItemLink(first + i))
		if link and IsKnown(first + i, link) then
			local icon = button.icon or button.Icon
			if F.IsFrame(icon) then
				icon:SetDesaturated(true)
				icon:SetVertexColor(0.6, 0.6, 0.6)
			end
			if F.IsFrame(row.Name) then row.Name:SetTextColor(T.RGBA("textDisabled")) end
		end
	end
end


--[[ Module ]]--

-- Sell, then repair, then restock.
local function OnMerchantShow()
	if IsShiftKeyDown() then return end
	local function AfterSale()
		Restock(Repair())
	end
	if ns.db.merchant.autoSell then
		Merchant:SellJunk(true, AfterSale)
	else
		AfterSale()
	end
end

function Merchant:OnInitialize()
	settings = ns.db.bags
end

local function SetAtMerchant(value)
	if Merchant.atMerchant == value then return end
	Merchant.atMerchant = value
	if ns.Bags and ns.Bags.active then
		ns.Bags:UpdateItems()
	end
end

function Merchant:OnLogin()
	-- under this character's key (the GUID; the list under the old "Name-Realm" key moves to
	-- it); without the key, a list of this session only
	restock = F:CharData(ns.db.merchant.restock) or {}

	ns:RegisterEvent("MERCHANT_SHOW", function()
		SetAtMerchant(true)
		OnMerchantShow()
	end)
	ns:RegisterEvent("MERCHANT_CLOSED", function() SetAtMerchant(false) end)

	if type(_G.MerchantFrame_UpdateMerchantInfo) == "function" then
		hooksecurefunc("MerchantFrame_UpdateMerchantInfo", function() F.Call(GreyKnown) end)
	end
	local function Forget() wipe(knownCache) end
	ns:RegisterEvent("LEARNED_SPELL_IN_TAB", Forget)
	ns:RegisterEvent("NEW_RECIPE_LEARNED", Forget)
	ns:RegisterEvent("SKILL_LINES_CHANGED", Forget)

	ns:RegisterCommand("junk", function() Merchant:SellJunk() end, L.CMD_JUNK)
	ns:RegisterCommand("restock", RestockCommand, L.CMD_RESTOCK)
end
