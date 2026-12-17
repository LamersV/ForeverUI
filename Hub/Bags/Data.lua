--[[
	Bags - data
	Single source of item data: live slot info for the current character (read once
	per change and shared by the windows), plus a saved snapshot of every character
	used for offline viewing and tooltip counts.

	Snapshots: db.realms[realm][key] = {name, realm, class, level, faction, money, bags, equip,
	currencies, mail, mailAt}. key is the character's GUID (F:CharKey); snapshots written before
	are under the first name and are moved to the GUID at that character's next login. Until then
	both kinds are listed side by side (Data:GetCharacterName gives the name to show).

	Mail: mail = {[itemID] = count} of the letters in the character's mailbox, read each time it
	opens (only the letters the game lists: up to 50) and kept until the next visit; mailAt = when.
	A letter one of our characters sends to another (matched by the first name) adds its items to
	the other's mail at once, until that one opens its own mailbox.
--]]

local _, F = ...
local ns = F.Hub
local Data = ns:NewModule("BagData")

local C_Container = C_Container
local GetContainerNumSlots, GetContainerItemInfo = C_Container.GetContainerNumSlots, C_Container.GetContainerItemInfo
local GetContainerNumFreeSlots = C_Container.GetContainerNumFreeSlots
local pairs, ipairs, tonumber, wipe = pairs, ipairs, tonumber, wipe

local BANK_CONTAINER = BANK_CONTAINER
local KEYRING_CONTAINER = KEYRING_CONTAINER or -2
local NUM_BAGS = NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4

Data.numBags = NUM_BAGS
Data.live = {} -- bag -> {size = n, [slot] = containerInfo}
Data.ids = {} -- bag -> {[itemID] = true}: what is in each live bag
Data.atBank = false

local dirty = {}
local listeners = {}
local player, realmChars
local countsCache = {} -- character key -> {[itemID] = {bags, bank, equip}}
Data.countsVersion = 0 -- grows each time a character's counts change (tooltips keep their lines until then)

local function ClearCounts(name)
	countsCache[name] = nil
	Data.countsVersion = Data.countsVersion + 1
end


--[[ Bag lists ]]--

Data.inventoryBags = {}
for bag = 0, NUM_BAGS do
	Data.inventoryBags[#Data.inventoryBags + 1] = bag
end

-- The keyring is only known after login (HasKey answers "no" while files load). True when it
-- is one of the inventory's bags (added now: read at once).
local function AddKeyring()
	if not (HasKey and HasKey()) then return false end
	for _, bag in ipairs(Data.inventoryBags) do
		if bag == KEYRING_CONTAINER then return true end
	end
	Data.inventoryBags[#Data.inventoryBags + 1] = KEYRING_CONTAINER
	if Data.ScanAll then Data:ScanAll({KEYRING_CONTAINER}) end
	return true
end

-- (the HUD's key ring button asks again: a keyring the login missed)
function Data:AddKeyring()
	return AddKeyring()
end

-- Bank layout differs between clients: tabs (modern) or the classic bank plus bag slots.
local function HasBankTabs()
	return C_Bank and C_Bank.FetchPurchasedBankTabIDs and Enum.BankType and Enum.BagIndex and Enum.BagIndex.CharacterBankTab_1
end

function Data:GetBankBags()
	if HasBankTabs() then
		local ok, ids = pcall(C_Bank.FetchPurchasedBankTabIDs, Enum.BankType.Character)
		if ok and type(ids) == "table" and #ids > 0 then
			local bags = {}
			for i, id in ipairs(ids) do
				bags[i] = id
			end
			return bags
		end
	end

	local bags = {}
	if BANK_CONTAINER then
		bags[1] = BANK_CONTAINER
	end
	local count = NUM_BANKBAGSLOTS or (Constants.InventoryConstants and Constants.InventoryConstants.NumCharacterBankSlots) or 0
	for bag = NUM_BAGS + 1, NUM_BAGS + count do
		bags[#bags + 1] = bag
	end
	return bags
end

-- On this client the bank is made of tabs: tab 1 is the bank itself, the next
-- ones are bag slots bought one at a time (a bag then goes into each).
-- Returns the next slot's {tabCost, canAfford, ...}, or nil when none is left.
function Data:GetBankSlotPurchase()
	if not (HasBankTabs() and C_Bank.FetchNextPurchasableBankTabData) then return end
	local bankType = Enum.BankType.Character
	if C_Bank.HasMaxBankTabs then
		local ok, full = pcall(C_Bank.HasMaxBankTabs, bankType)
		if not ok or full then return end
	end
	local ok, data = pcall(C_Bank.FetchNextPurchasableBankTabData, bankType)
	if ok and type(data) == "table" then
		return data
	end
end

-- A bought bag slot with no bag in it yet (live data, at the bank).
function Data:HasEmptyBankSlot()
	local first = Enum.BagIndex and Enum.BagIndex.CharacterBankTab_1
	for _, bag in ipairs(self:GetBankBags()) do
		if bag ~= first and bag ~= BANK_CONTAINER then
			local live = self.live[bag]
			if not live or (live.size or 0) == 0 then
				return true
			end
		end
	end
	return false
end

-- Money kept in the bank itself (shown at the bottom of Blizzard's bank), or nil.
function Data:GetBankMoney()
	if not (C_Bank and C_Bank.FetchDepositedMoney and Enum.BankType) then return end
	local bankType = Enum.BankType.Character
	if C_Bank.DoesBankTypeSupportMoneyTransfer then
		local ok, supported = pcall(C_Bank.DoesBankTypeSupportMoneyTransfer, bankType)
		if not ok or not supported then return end
	end
	local ok, money = pcall(C_Bank.FetchDepositedMoney, bankType)
	if ok and type(money) == "number" then
		return money
	end
end

function Data:IsBankBag(bag)
	return bag == BANK_CONTAINER or bag > NUM_BAGS
end

-- Inventory slot of the bag item itself (nil for backpack, bank and keyring).
function Data:GetBagInventorySlot(bag)
	if bag <= 0 or bag == KEYRING_CONTAINER then return end
	local ok, slot = pcall(C_Container.ContainerIDToInventoryID, bag)
	return ok and slot or nil
end


--[[ Bag types ]]--

-- Container families (bit flags) of profession and special bags, in priority order.
-- Colors tint the empty slots of those bags.
Data.bagTypes = {
	{key = "herb", bit = 0x0020, r = 0.30, g = 0.85, b = 0.30, words = {"herbor", "herb"}},
	{key = "leather", bit = 0x0008, r = 0.95, g = 0.62, b = 0.32, words = {"esfola", "skinn", "leatherwork", "coureir"}},
	{key = "enchant", bit = 0x0040, r = 0.95, g = 0.45, b = 0.85, words = {"encanta", "enchant"}},
	{key = "engineering", bit = 0x0080, r = 0.35, g = 0.80, b = 0.85, words = {"engenhar", "engineer"}},
	{key = "mining", bit = 0x0400, r = 0.70, g = 0.58, b = 0.45, words = {"minera", "mining"}},
	{key = "gems", bit = 0x0200, r = 0.95, g = 0.35, b = 0.45, words = {"joalh", "jewel", "gems"}},
	{key = "inscription", bit = 0x0010, r = 0.45, g = 0.70, b = 1.00, words = {"escriv", "inscription"}},
	{key = "fishing", bit = 0x8000, r = 0.30, g = 0.55, b = 1.00, words = {"pesca", "fishing", "tackle"}},
	{key = "cooking", bit = 0x10000, r = 1.00, g = 0.40, b = 0.30, words = {"culin", "cooking"}},
	{key = "soul", bit = 0x0004, r = 0.60, g = 0.30, b = 0.85, words = {"alma", "soul"}},
	{key = "quiver", bit = 0x0001, r = 0.85, g = 0.68, b = 0.38, words = {"aljava", "quiver"}},
	{key = "ammo", bit = 0x0002, r = 0.68, g = 0.68, b = 0.74, words = {"munição", "munic", "ammo"}},
	{key = "keys", bit = 0x0100, r = 1.00, g = 0.88, b = 0.30, words = {}},
}
local OTHER_TYPE = {key = "other", r = 0.95, g = 0.85, b = 0.50}
local bagTypeByKey = {other = OTHER_TYPE}
for _, info in ipairs(Data.bagTypes) do
	bagTypeByKey[info.key] = info
end

-- Returns the type of a bag (nil for normal bags) from its family flags, falling back
-- to the bag's name: some clients report profession bags with an unknown or zero family.
function Data:GetBagType(bag, family, link)
	if bag == KEYRING_CONTAINER then
		return bagTypeByKey.keys
	end
	family = tonumber(family) or 0
	if family ~= 0 then
		for _, info in ipairs(self.bagTypes) do
			if bit.band(family, info.bit) ~= 0 then
				return info
			end
		end
	end

	local name = link and link:match("%[(.-)%]")
	if name then
		name = name:lower()
		for _, info in ipairs(self.bagTypes) do
			for _, word in ipairs(info.words) do
				if name:find(word, 1, true) then
					return info
				end
			end
		end
	end
	return family ~= 0 and OTHER_TYPE or nil
end


--[[ Live scanning ]]--

local function Encode(info)
	return (info.quality or 1) .. ";" .. (info.stackCount or 1) .. ";" .. info.hyperlink
end

-- What a slot's button shows (Item:UpdateLive): a slot where none of it changed is not redrawn.
local function SameInfo(a, b)
	if a == nil or b == nil then return a == b end
	return a.hyperlink == b.hyperlink and a.stackCount == b.stackCount and a.isLocked == b.isLocked
		and a.quality == b.quality and a.isBound == b.isBound and a.iconFileID == b.iconFileID
		and a.hasLoot == b.hasLoot and a.isFiltered == b.isFiltered
end

local spareLive = {} -- bag -> the table of the scan before (reused: no garbage per scan)
local slotDiffs = {} -- bag -> {[slot] = true} of the last scan

-- Rereads a bag from the game and refreshes its saved snapshot. Returns the slots that
-- changed ({[slot] = true}), or true when the bag itself changed (size, first scan).
local function ScanBag(bag)
	local isBank = Data:IsBankBag(bag)
	if isBank and not Data.atBank then return end

	local size = GetContainerNumSlots(bag) or 0
	local _, family = GetContainerNumFreeSlots(bag)
	family = tonumber(family) or 0
	local old = Data.live[bag]
	local live = spareLive[bag] or {}
	wipe(live)
	live.size = size
	Data.live[bag] = live
	spareLive[bag] = old

	local diff = true
	if old and old.size == size then
		diff = slotDiffs[bag] or {}
		wipe(diff)
		slotDiffs[bag] = diff
	end

	local ids = Data.ids[bag] or {}
	wipe(ids)
	Data.ids[bag] = ids

	local saved = player.bags[bag] or {}
	wipe(saved)
	saved.size = size
	saved.family = family ~= 0 and family or nil

	for slot = 1, size do
		local info = GetContainerItemInfo(bag, slot)
		if info and info.hyperlink then
			live[slot] = info
			saved[slot] = Encode(info)
			if info.itemID then
				ids[info.itemID] = true
			end
		else
			info = nil
		end
		if diff ~= true and not SameInfo(old[slot], info) then
			diff[slot] = true
		end
	end

	local invSlot = Data:GetBagInventorySlot(bag)
	saved.link = invSlot and GetInventoryItemLink("player", invSlot) or nil
	player.bags[bag] = size > 0 and saved or nil
	ClearCounts(ns.playerKey)
	return diff
end

local function Fire(event, ...)
	for i = 1, #listeners do
		listeners[i](event, ...)
	end
end

local changed = {}

local function Flush()
	if not next(dirty) then return end
	wipe(changed)
	-- bag -> the slots that changed, or true for the whole bag
	for bag in pairs(dirty) do
		changed[bag] = ScanBag(bag) or true
	end
	wipe(dirty)
	Fire("BAGS_CHANGED", changed)
end

local function MarkDirty(bag)
	dirty[bag] = true
	ns:Defer("bagdata", Flush)
end

function Data:ScanAll(bags)
	for _, bag in ipairs(bags) do
		dirty[bag] = true
	end
	Flush()
end

function Data:RegisterListener(func)
	listeners[#listeners + 1] = func
end

-- Whether the item is in one of the live bags (bags, keyring, bank when it was read).
function Data:HasItem(itemID)
	for _, ids in pairs(self.ids) do
		if ids[itemID] then
			return true
		end
	end
	return false
end


--[[ Saved snapshot ]]--

local function ScanEquipment()
	local equip = player.equip
	wipe(equip)
	for slot = 1, 19 do
		equip[slot] = GetInventoryItemLink("player", slot)
	end
	ClearCounts(ns.playerKey)
end

-- The snapshots of this realm: character key -> snapshot. Keys are GUIDs, or first names for
-- characters that have not logged in since the change of key.
function Data:GetCharacters()
	return realmChars
end

-- key: a key of GetCharacters(); nil for this character (whose snapshot is kept even when it
-- could not be saved: no GUID).
function Data:GetCharacter(key)
	if key == nil or key == ns.playerKey then return player end
	return realmChars[key]
end

-- Name and class to show for a character key, and whether its snapshot is still under the
-- old key (first name).
function Data:GetCharacterName(key)
	local char = realmChars and realmChars[key]
	local name, class, legacy = F:CharName(key)
	if type(char) == "table" then
		if type(char.name) == "string" and char.name ~= "" then name = char.name end
		class = char.class or class
	end
	return name, class, legacy
end

function Data:DeleteCharacter(key)
	if key ~= nil and key ~= ns.playerKey and realmChars[key] ~= player then
		realmChars[key] = nil
		ClearCounts(key)
	end
end

-- Decodes a saved slot: quality, count, link.
function Data:DecodeSlot(value)
	local quality, count, link = value:match("^(%d+);(%d+);(.+)$")
	return tonumber(quality), tonumber(count), link
end

local function ItemID(link)
	return tonumber(link:match("item:(%d+)"))
end

local function BuildCounts(char)
	local counts = {}
	local function Add(id, kind, amount)
		local entry = counts[id]
		if not entry then
			entry = {0, 0, 0, 0}
			counts[id] = entry
		end
		entry[kind] = entry[kind] + amount
	end

	for bag, data in pairs(char.bags) do
		local kind = Data:IsBankBag(bag) and 2 or 1
		for slot = 1, data.size or 0 do
			local value = data[slot]
			if value then
				local _, count, link = Data:DecodeSlot(value)
				local id = link and ItemID(link)
				if id then
					Add(id, kind, count)
				end
			end
		end
	end
	for _, link in pairs(char.equip or {}) do
		local id = ItemID(link)
		if id then
			Add(id, 3, 1)
		end
	end
	if type(char.mail) == "table" then
		for id, count in pairs(char.mail) do
			if type(id) == "number" and type(count) == "number" then Add(id, 4, count) end
		end
	end
	return counts
end

-- Returns an iterator-friendly list of {key, name, class, bags, bank, equip, mail} for an item
-- (every snapshot of the realm: GUID keys and the old first-name keys alike).
function Data:GetItemCounts(itemID)
	local result
	for key, char in pairs(realmChars) do
		if type(char) == "table" and type(char.bags) == "table" then
			local counts = countsCache[key]
			if not counts then
				counts = BuildCounts(char)
				countsCache[key] = counts
			end
			local entry = counts[itemID]
			if entry then
				local name, class = self:GetCharacterName(key)
				result = result or {}
				result[#result + 1] = {key = key, name = name, class = class, bags = entry[1], bank = entry[2], equip = entry[3],
					mail = entry[4]}
			end
		end
	end
	return result
end


--[[ Mail ]]--

local atMailbox = false
local MAX_ATTACH = ATTACHMENTS_MAX_RECEIVE or 16

-- The letters the game lists now: their items, by item ID.
local function ScanMail()
	if not (atMailbox and player and GetInboxNumItems and GetInboxItem) then return end
	local mail = {}
	for index = 1, GetInboxNumItems() or 0 do
		for attach = 1, MAX_ATTACH do
			local _, itemID, _, count, _, _, isCurrency = GetInboxItem(index, attach)
			itemID, count = not isCurrency and F.ReadableNumber(itemID) or nil, F.ReadableNumber(count)
			if not itemID and GetInboxItemLink then
				local link = F.ReadableText(GetInboxItemLink(index, attach))
				itemID = link and ItemID(link)
			end
			if itemID then
				mail[itemID] = (mail[itemID] or 0) + (count or 1)
			end
		end
	end
	player.mail = next(mail) and mail or nil
	player.mailAt = time()
	ClearCounts(ns.playerKey)
end

-- Our character a letter is sent to ("Name Surname" or "Name"), and its key: only when one
-- character of the realm (besides this one) has that first name.
local function Recipient(name)
	name = F.ReadableText(name)
	local first = name and (name:match("^%s*([^%s%-]+)") or ""):lower()
	if not first or first == "" then return end
	local found, foundKey
	for key, char in pairs(realmChars) do
		if type(char) == "table" and key ~= ns.playerKey and type(char.name) == "string" and char.name:lower() == first then
			if found then return end
			found, foundKey = char, key
		end
	end
	return found, foundKey
end

local sending -- {recipient = name, items = {[itemID] = count}} between SendMail and its answer

local function OnSendMail(name)
	sending = nil
	if not GetSendMailItem then return end
	local items
	for attach = 1, ATTACHMENTS_MAX_SEND or 12 do
		local _, itemID, _, count = GetSendMailItem(attach)
		itemID = F.ReadableNumber(itemID)
		if itemID then
			items = items or {}
			items[itemID] = (items[itemID] or 0) + (F.ReadableNumber(count) or 1)
		end
	end
	if items then sending = {recipient = name, items = items} end
end

local function OnMailSent()
	local sent = sending
	sending = nil
	local char, key = Recipient(sent and sent.recipient)
	if not char then return end
	char.mail = type(char.mail) == "table" and char.mail or {}
	for itemID, count in pairs(sent.items) do
		char.mail[itemID] = (char.mail[itemID] or 0) + count
	end
	ClearCounts(key)
end


--[[ Events ]]--

local openedAt = 0

-- The same visit is told twice (BANKFRAME_OPENED and the interaction event), so only
-- a repeat within a second is ignored. Ignoring every repeat while atBank was set made
-- the bank never open again when a close went unnoticed (only /reload fixed it).
local function OnBankOpened()
	if Data.atBank and GetTime() - openedAt < 1 then return end
	openedAt = GetTime()
	Data.atBank = true
	Data:ScanAll(Data:GetBankBags())
	Fire("BANK_OPENED")
end

local function OnBankClosed()
	if not Data.atBank then return end
	Data.atBank = false
	Fire("BANK_CLOSED")
end

--[[ Currencies shown on the backpack ]]--

-- The game keeps the list of watched currencies ("Show on backpack" in the currency
-- tab). The footer shows them; its menu changes the same list Blizzard's checkbox does.
local CI = C_CurrencyInfo or {}
local MAX_SCANNED = 20

local function GetBackpackCurrency(index)
	if CI.GetBackpackCurrencyInfo then
		local info = CI.GetBackpackCurrencyInfo(index)
		if info then
			return info.currencyTypesID, info.name, info.quantity, info.iconFileID
		end
	elseif GetBackpackCurrencyInfo then
		local name, count, icon, id = GetBackpackCurrencyInfo(index)
		if name then
			return id, name, count, icon
		end
	end
end

local function ListSize()
	if CI.GetCurrencyListSize then return CI.GetCurrencyListSize() or 0 end
	return GetCurrencyListSize and GetCurrencyListSize() or 0
end

-- name, isHeader, isExpanded, watched, count, icon, currencyID
local function ListInfo(index)
	local link = CI.GetCurrencyListLink and CI.GetCurrencyListLink(index) or (GetCurrencyListLink and GetCurrencyListLink(index))
	local linkID = link and tonumber(link:match("currency:(%d+)"))
	if CI.GetCurrencyListInfo then
		local info = CI.GetCurrencyListInfo(index)
		if info then
			return info.name, info.isHeader, info.isHeaderExpanded, info.isShowInBackpack, info.quantity, info.iconFileID, info.currencyID or linkID
		end
	elseif GetCurrencyListInfo then
		local name, isHeader, isExpanded, _, isWatched, count, icon = GetCurrencyListInfo(index)
		return name, isHeader, isExpanded, isWatched, count, icon, linkID
	end
end

local function ExpandHeader(index, expand)
	if CI.ExpandCurrencyList then
		CI.ExpandCurrencyList(index, expand)
	elseif ExpandCurrencyList then
		ExpandCurrencyList(index, expand and 1 or 0)
	end
end

-- Runs func with every header of the currency list open (closed headers hide their
-- currencies from the list), then closes again the ones the player had closed.
local function WithFullList(func)
	local closed = {}
	local index = 1
	while index <= ListSize() do
		local name, isHeader, isExpanded = ListInfo(index)
		if isHeader and not isExpanded then
			closed[name] = true
			ExpandHeader(index, true)
		end
		index = index + 1
	end
	local ok, result = pcall(func)
	if next(closed) then
		for i = ListSize(), 1, -1 do -- backwards: closing a header only moves the entries after it
			local name, isHeader, isExpanded = ListInfo(i)
			if isHeader and isExpanded and closed[name] then
				ExpandHeader(i, false)
			end
		end
	end
	if not ok then error(result, 0) end
	return result
end

function Data:ScanCurrencies()
	if not player then return end
	local list = player.currencies or {}
	local count = 0
	for i = 1, MAX_SCANNED do
		local id, name, quantity, icon = GetBackpackCurrency(i)
		if not name then break end
		count = i
		local entry = list[i] or {}
		entry.id, entry.name, entry.count, entry.icon = id, name, quantity or 0, icon
		list[i] = entry
	end
	for i = #list, count + 1, -1 do
		list[i] = nil
	end
	player.currencies = list
	Fire("CURRENCY")
end

-- All currencies of the character, in the order of the currency tab:
-- {header = true, name} or {id, name, icon, count, watched}.
function Data:GetCurrencyList()
	return WithFullList(function()
		local list = {}
		for i = 1, ListSize() do
			local name, isHeader, _, watched, count, icon, id = ListInfo(i)
			if name and name ~= "" then
				if isHeader then
					list[#list + 1] = {header = true, name = name}
				else
					list[#list + 1] = {id = id, name = name, icon = icon, count = count or 0, watched = watched and true or false}
				end
			end
		end
		return list
	end)
end

function Data:IsCurrencyWatched(entry)
	for _, watched in ipairs(player and player.currencies or {}) do
		if (entry.id and watched.id == entry.id) or (not entry.id and watched.name == entry.name) then
			return true
		end
	end
	return false
end

-- How many currencies the game shows on the backpack.
function Data:GetMaxWatchedCurrencies()
	local frame = BackpackTokenFrame
	if frame and frame.GetMaxTokensWatched then
		local ok, value = pcall(frame.GetMaxTokensWatched, frame)
		if ok and type(value) == "number" and value > 0 then
			return value
		end
	end
	return MAX_WATCHED_TOKENS or 3
end

-- Shows or hides a currency on the backpack. Returns false when the game refused it.
function Data:SetCurrencyWatched(entry, watch)
	local set = CI.SetCurrencyBackpack or SetCurrencyBackpack
	if not set then return false end
	WithFullList(function()
		for i = 1, ListSize() do
			local name, isHeader, _, _, _, _, id = ListInfo(i)
			if not isHeader and ((entry.id and id == entry.id) or (not entry.id and name == entry.name)) then
				-- the old global takes 1/0, as the game's own currency tab calls it
				if CI.SetCurrencyBackpack then
					set(i, watch and true or false)
				else
					set(i, watch and 1 or 0)
				end
				return
			end
		end
	end)
	self:ScanCurrencies()
	return self:IsCurrencyWatched(entry) == (watch and true or false)
end

function Data:OnLogin()
	if not ns:IsModuleActive("bags") then return end
	self.active = true

	ns.playerName = F.me.name or ns.playerName
	ns.realm = F.me.realm or GetRealmName()
	ns.playerKey = F:CharKey()

	local db = ns.db
	db.realms = db.realms or {}
	db.realms[ns.realm] = db.realms[ns.realm] or {}
	realmChars = db.realms[ns.realm]
	-- under this character's key (the GUID): the snapshot under the first name (written before)
	-- moves to it when it is this character's. Without the key, a snapshot of this session only
	-- (never saved under a placeholder).
	player = F:CharData(realmChars) or {}
	player.bags = player.bags or {}
	player.equip = player.equip or {}
	player.name = ns.playerName
	player.realm = ns.realm
	player.class = F.me.class or select(2, UnitClass("player"))
	player.level = F.me.level or player.level
	player.faction = UnitFactionGroup("player")
	player.money = GetMoney()

	AddKeyring()

	-- bags that no longer exist on this character (e.g. after removing a bag)
	for _, bag in ipairs(self.inventoryBags) do
		dirty[bag] = true
	end
	Flush()
	ScanEquipment()

	ns:RegisterEvent("BAG_UPDATE", function(_, bag) MarkDirty(bag) end)
	ns:RegisterEvent("BAG_UPDATE_DELAYED", Flush)
	ns:RegisterEvent("BAG_CONTAINER_UPDATE", function()
		for _, bag in ipairs(Data.inventoryBags) do
			dirty[bag] = true
		end
		Flush()
	end)
	ns:RegisterEvent("PLAYERBANKSLOTS_CHANGED", function()
		if BANK_CONTAINER then
			MarkDirty(BANK_CONTAINER)
		end
		-- a bank bag may have been swapped as well
		for _, bag in ipairs(Data:GetBankBags()) do
			if bag ~= BANK_CONTAINER and (Data.live[bag] and Data.live[bag].size or 0) ~= (GetContainerNumSlots(bag) or 0) then
				MarkDirty(bag)
			end
		end
	end)
	-- (only the lock of the item kept: an item that came or went is read by its BAG_UPDATE, with
	-- Data.ids and the snapshot)
	ns:RegisterEvent("ITEM_LOCK_CHANGED", function(_, bag, slot)
		if not slot then return end
		local live = Data.live[bag]
		local info = live and slot <= (live.size or 0) and live[slot]
		if info then
			local now = GetContainerItemInfo(bag, slot)
			info.isLocked = now and now.isLocked or false
			Fire("SLOT_CHANGED", bag, slot)
		end
	end)
	-- fires many times in combat (every item cooldown, the global one on this client): once a frame
	local function Cooldowns() Fire("COOLDOWNS") end
	ns:RegisterEvent("BAG_UPDATE_COOLDOWN", function() ns:Defer("bag-cooldowns", Cooldowns) end)
	ns:RegisterEvent("QUEST_ACCEPTED", function() Fire("QUESTS") end)
	-- (filtered by the game: the party's quest logs do not wake us)
	ns:RegisterUnitEvent("UNIT_QUEST_LOG_CHANGED", function() Fire("QUESTS") end, "player")
	-- fires for items any addon asked about: the windows only redraw the slots of that item
	ns:RegisterEvent("GET_ITEM_INFO_RECEIVED", function(_, itemID, success)
		if success and itemID then
			Fire("ITEM_INFO", itemID)
		end
	end)
	-- (Core/Character.lua's handler runs first and keeps F.me.level)
	ns:RegisterEvent("PLAYER_LEVEL_UP", function()
		player.level = F.me.level or player.level
	end)
	ns:RegisterEvent("PLAYER_MONEY", function()
		player.money = GetMoney()
		Fire("MONEY")
	end)
	-- currencies: amounts change with this event; the backpack list changes when the
	-- player ticks "Show on backpack", which fires nothing, so the setter is hooked too
	local function ScanCurrencies() Data:ScanCurrencies() end
	local function DeferCurrencies() ns:Defer("bag-currencies", ScanCurrencies) end
	ns:RegisterEvent("CURRENCY_DISPLAY_UPDATE", DeferCurrencies)
	if CI.SetCurrencyBackpack then
		hooksecurefunc(CI, "SetCurrencyBackpack", DeferCurrencies)
	elseif SetCurrencyBackpack then
		hooksecurefunc("SetCurrencyBackpack", DeferCurrencies)
	end
	ScanCurrencies()
	ns:RegisterEvent("PLAYER_EQUIPMENT_CHANGED", ScanEquipment)
	ns:RegisterEvent("MAIL_SHOW", function() atMailbox = true end)
	ns:RegisterEvent("MAIL_CLOSED", function() atMailbox = false end)
	ns:RegisterEvent("MAIL_INBOX_UPDATE", function() ns:Defer("bag-mail", ScanMail) end)
	if SendMail then hooksecurefunc("SendMail", OnSendMail) end
	if C_Mail and C_Mail.SendMail then hooksecurefunc(C_Mail, "SendMail", OnSendMail) end
	ns:RegisterEvent("MAIL_SEND_SUCCESS", OnMailSent)
	ns:RegisterEvent("MAIL_FAILED", function() sending = nil end)
	ns:RegisterEvent("BANKFRAME_OPENED", OnBankOpened)
	ns:RegisterEvent("BANKFRAME_CLOSED", OnBankClosed)
	if Enum.PlayerInteractionType and Enum.PlayerInteractionType.Banker then
		-- fallback in case BANKFRAME_OPENED is not fired; wait a frame so bank data is ready
		ns:RegisterEvent("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", function(_, kind)
			if kind == Enum.PlayerInteractionType.Banker then
				C_Timer.After(0, OnBankOpened)
			end
		end)
		ns:RegisterEvent("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", function(_, kind)
			if kind == Enum.PlayerInteractionType.Banker then
				OnBankClosed()
			end
		end)
	end
end
