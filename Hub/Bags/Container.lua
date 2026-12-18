--[[
	Bags - inventory and bank windows

	Update strategy:
	  * nothing happens while a window is hidden: it is brought up to date when shown
	  * on show, the grid is rebuilt only if the bag "signature" (bags, sizes, owner,
	    columns) changed; otherwise only item contents are refreshed
	  * while shown, only the bags/slots reported as changed are touched
	  * two views (settings.byType[kind]): by bag (each bag's slots in order) and by type (the
	    items in sections, Bags/Categories.lua); the view by type is laid out again, a moment
	    later, when an item came, went or changed slot (RelayoutLater)
--]]

local _, F = ...
local ns = F.Hub
local L = ns.L
local T = F.Theme
local Skin = T.Skin
local UI = F.UI
local Data, Item, Search, Categories = ns.BagData, ns.Item, ns.Search, ns.BagCategories

F.AddStrings({
	BAGS_FORGET_CONFIRM = "Forget the bags, bank and money kept for %s? They are read again the next time that character logs in.",
	BAGS_FORGET_ACCEPT = "Forget",
	-- /foui commands (the help of each in the command list)
	CMD_BAGS = "Toggle the inventory",
	CMD_BANK = "Show your bank (offline when not at a banker)",
	CMD_DEPOSIT = "Deposit reagents into the bank (at a banker)",
	CMD_BAGTYPES = "List your bags and the type detected for each",
	-- bags
	INVENTORY = "Inventory",
	BAGS_TOGGLE = "Show or hide bags",
	SORT = "Sort items",
	SEARCH_HELP = "Search by name, type or slot (feet, finger...).|nPrefixes: |cffffd200q:|r quality (q:epic), |cffffd200t:|r type (t:armor), |cffffd200lvl:|r item level (lvl:>50).|nStates: |cffffd200bound|r, |cffffd200unusable|r, |cffffd200locked|r.|nCombine with spaces; |cffffd200!|r negates.",
	FREE_SLOTS = "%d/%d",
	CHARACTERS = "Characters",
	OFFLINE = "%s (offline)",
	USE_BLIZZARD_BANK = "Use Blizzard bank frame",
	BUY_SLOT = "Buy bag slot",
	BUY_SLOT_COST = "Cost",
	BUY_SLOT_MONEY = "Not enough money.",
	BUY_SLOT_TIP = "Adds a bag slot to the bank. The game asks you to confirm the price; then just drag a bag onto the empty slot in the bag bar, at the top of the bank.",
	BANK_MONEY = "In the bank:",
	BUY_SLOT_HOWTO = "in Blizzard's bank frame, click the first locked bag slot (or |cffffd200Buy|r) and confirm. ForeverUI's bank comes back after the purchase.",
	DELETE_CHARACTER = "Forget %s",
	CHARACTER_OLD_DATA = "%s (old data)", -- a snapshot still under the first name, beside one of the same name
	CHARACTER_LEVEL = "%s (level %d)", -- two characters with the same first name
	NOT_CACHED = "No data saved for this character yet.",
	CURRENCY_MENU = "Currencies on the bag",
	CURRENCY_AMOUNT = "Amount",
	CURRENCY_HINT = "Click: currency tab · Right-click: choose currencies",
	CURRENCY_MONEY_HINT = "Right-click: choose currencies to show on the bag",
	CURRENCY_OPEN_TAB = "Open currency tab",
	CURRENCY_NONE = "this character has no currencies yet.",
	CURRENCY_OFFLINE = "currencies can only be chosen on the character itself.",
	CURRENCY_LIMIT = "the game shows at most %d currencies on the bag. Untick one first.",
	CURRENCY_REFUSED = "the game did not accept the change.",
	-- options
	BAGS_FULL = "Bags full!",
	BAGTYPE_normal = "Normal",
	BAGTYPE_herb = "Herbalism",
	BAGTYPE_leather = "Skinning and leather",
	BAGTYPE_enchant = "Enchanting",
	BAGTYPE_engineering = "Engineering",
	BAGTYPE_mining = "Mining",
	BAGTYPE_gems = "Jewelcrafting",
	BAGTYPE_inscription = "Inscription",
	BAGTYPE_fishing = "Fishing",
	BAGTYPE_cooking = "Cooking",
	BAGTYPE_soul = "Soul shards",
	BAGTYPE_quiver = "Quiver",
	BAGTYPE_ammo = "Ammo",
	BAGTYPE_keys = "Keyring",
	BAGTYPE_other = "Special",
	OPEN_OPTIONS = "ForeverUI options",
	-- merchant
	JUNK_SELL = "Sell junk",
	JUNK_ITEMS = "%d items",
	JUNK_ITEMS_ONE = "%d item",
	-- bank
	DEPOSIT_REAGENTS = "Deposit reagents",
	DEPOSIT_TIP = "Moves trade goods and crafting reagents from your bags to the bank.",
	DEPOSIT_NONE = "no reagents in the bags to deposit.",
	DEPOSITED = "%d reagent stacks deposited in the bank.",
	DEPOSITED_ONE = "%d reagent stack deposited in the bank.",
}, {
	BAGS_FORGET_CONFIRM = "Esquecer as bolsas, o banco e o dinheiro guardados de %s? Eles são lidos de novo no próximo login desse personagem.",
	BAGS_FORGET_ACCEPT = "Esquecer",
	CMD_BAGS = "Abre ou fecha o inventário",
	CMD_BANK = "Mostra o seu banco (o salvo, longe do banqueiro)",
	CMD_DEPOSIT = "Deposita os reagentes no banco (no banqueiro)",
	CMD_BAGTYPES = "Lista as suas bolsas e o tipo detectado de cada uma",
	INVENTORY = "Inventário",
	BAGS_TOGGLE = "Mostrar ou ocultar bolsas",
	SORT = "Organizar itens",
	SEARCH_HELP = "Busque por nome, tipo ou espaço (pés, dedo...).|nPrefixos: |cffffd200q:|r qualidade (q:épico), |cffffd200t:|r tipo (t:armadura), |cffffd200lvl:|r nível do item (lvl:>50).|nEstados: |cffffd200vinculado|r, |cffffd200inutilizável|r, |cffffd200travado|r.|nCombine com espaços; |cffffd200!|r nega.",
	CHARACTERS = "Personagens",
	OFFLINE = "%s (offline)",
	USE_BLIZZARD_BANK = "Usar janela do banco da Blizzard",
	BUY_SLOT = "Comprar espaço",
	BUY_SLOT_COST = "Custo",
	BUY_SLOT_MONEY = "Dinheiro insuficiente.",
	BUY_SLOT_TIP = "Adiciona um compartimento de bolsa ao banco. O jogo pede para confirmar o preço; depois, basta arrastar uma bolsa para o espaço vazio na barra de bolsas, no topo do banco.",
	BANK_MONEY = "No banco:",
	BUY_SLOT_HOWTO = "na janela do banco da Blizzard, clique no primeiro compartimento com cadeado (ou em |cffffd200Comprar|r) e confirme. O banco do ForeverUI volta depois da compra.",
	DELETE_CHARACTER = "Esquecer %s",
	CHARACTER_OLD_DATA = "%s (dados antigos)",
	CHARACTER_LEVEL = "%s (nível %d)",
	NOT_CACHED = "Ainda não há dados salvos deste personagem.",
	CURRENCY_MENU = "Moedas na bolsa",
	CURRENCY_AMOUNT = "Quantidade",
	CURRENCY_HINT = "Clique: aba de moedas · Clique direito: escolher moedas",
	CURRENCY_MONEY_HINT = "Clique direito: escolher as moedas mostradas na bolsa",
	CURRENCY_OPEN_TAB = "Abrir aba de moedas",
	CURRENCY_NONE = "este personagem ainda não tem moedas.",
	CURRENCY_OFFLINE = "as moedas só podem ser escolhidas no próprio personagem.",
	CURRENCY_LIMIT = "o jogo mostra no máximo %d moedas na bolsa. Desmarque uma antes.",
	CURRENCY_REFUSED = "o jogo não aceitou a mudança.",
	BAGS_FULL = "Bolsas cheias!",
	BAGTYPE_normal = "Normal",
	BAGTYPE_herb = "Herborismo",
	BAGTYPE_leather = "Esfolamento e couro",
	BAGTYPE_enchant = "Encantamento",
	BAGTYPE_engineering = "Engenharia",
	BAGTYPE_mining = "Mineração",
	BAGTYPE_gems = "Joalheria",
	BAGTYPE_inscription = "Escrivania",
	BAGTYPE_fishing = "Pesca",
	BAGTYPE_cooking = "Culinária",
	BAGTYPE_soul = "Fragmentos de alma",
	BAGTYPE_quiver = "Aljava",
	BAGTYPE_ammo = "Munição",
	BAGTYPE_keys = "Chaveiro",
	BAGTYPE_other = "Especial",
	OPEN_OPTIONS = "Opções do ForeverUI",
	JUNK_SELL = "Vender lixo",
	JUNK_ITEMS = "%d itens",
	JUNK_ITEMS_ONE = "%d item",
	DEPOSIT_REAGENTS = "Depositar reagentes",
	DEPOSIT_TIP = "Move os materiais de profissão e reagentes das bolsas para o banco.",
	DEPOSIT_NONE = "nenhum reagente nas bolsas para depositar.",
	DEPOSITED = "%d pilhas de reagentes depositadas no banco.",
	DEPOSITED_ONE = "%d pilha de reagentes depositada no banco.",
})

local Bags = ns:NewModule("Bags")
Bags.frames = {}
Bags.searchText = ""

--[[
	Window geometry (UI.Window's: title bar, then the content PADDING from the sides):
	  title bar     our medallion (the backpack / the bank bag), portrait (the character
	                selector) and title
	  toolbar       search box, then the icon buttons (options, deposit, sort, bag bar)
	  bag bar       optional, one square per bag
	  grid          the slots
	  footer        a line, then free slots, junk, currencies and money (or the bank's buttons)
--]]
local PADDING = T.space.md -- (the window's padding)
local TOOLBAR = T.size.control
local HEADER = -UI.WindowContentTop(true) + TOOLBAR + T.space.sm -- from the top to the bag bar / grid (a medallion window)
local BAG_SIZE = 28
local BAGBAR = BAG_SIZE + T.space.sm
local FOOTER_ROW = 30 -- the footer's row, under its line
local FOOTER = FOOTER_ROW + T.space.sm
local MIN_WIDTH = 270
local GROUP_GAP = T.space.sm -- space between bag type groups
local GROUP_LABEL = 16 -- height of a group's title
local TOOL_SIZE = T.size.iconButton
local FOOTER_TOOL = 22 -- the footer's icon buttons (sell junk, buy a bank slot, the game's bank)

local BANK_CONTAINER = BANK_CONTAINER
local KEYRING_CONTAINER = KEYRING_CONTAINER or -2
local KEYRING_BAGS = {KEYRING_CONTAINER}
local GetItemIcon = C_Item.GetItemIconByID or GetItemIcon
local GetContainerItemQuestInfo = C_Container.GetContainerItemQuestInfo
local floor, ceil, max = math.floor, math.ceil, math.max
local settings

local Container = {}


--[[ Ownership and bag lists ]]--

function Container:IsLive()
	if self.owner then return false end
	return self.kind == "inventory" or Data.atBank
end

function Container:GetCharacter()
	return Data:GetCharacter(self.owner)
end

function Container:GetBags()
	if self.kind == "inventory" then
		return Data.inventoryBags
	elseif self:IsLive() then
		return Data:GetBankBags()
	end

	local bags = {}
	local char = self:GetCharacter()
	for bag in pairs(char and char.bags or {}) do
		if Data:IsBankBag(bag) then
			bags[#bags + 1] = bag
		end
	end
	table.sort(bags)
	return bags
end

function Container:GetBagSize(bag)
	if self:IsLive() then
		local live = Data.live[bag]
		return live and live.size or 0
	end
	local char = self:GetCharacter()
	local data = char and char.bags[bag]
	return data and data.size or 0
end

-- Profession/special bag type, or nil for a normal bag.
function Container:GetBagType(bag)
	local char = self:GetCharacter()
	local data = char and char.bags[bag]
	return Data:GetBagType(bag, data and data.family, data and data.link)
end

-- Describes everything that affects the grid; a change means a relayout.
function Container:GetSignature()
	local parts = {tostring(self.owner), tostring(self:IsLive()), self:GetColumns(), tostring(settings.reverseBags), settings.spacing,
		tostring(self:IsBagBarShown()), tostring(settings.splitBags), tostring(settings.colorBags), tostring(self.showKeyring),
		tostring(self.keyringOpen), tostring(self:IsByType())}
	for _, bag in ipairs(self:GetBags()) do
		local bagType = self:GetBagType(bag)
		parts[#parts + 1] = bag .. ":" .. self:GetBagSize(bag) .. (settings.hiddenBags[bag] and "h" or "") .. (bagType and bagType.key or "")
	end
	return table.concat(parts, ",")
end

function Container:GetColumns()
	return self.kind == "bank" and settings.bankColumns or settings.columns
end

-- The items in sections by type (Bags/Categories.lua) instead of bag by bag.
function Container:IsByType()
	return settings.byType[self.kind] and true or false
end

-- At the bank, also while a bought bag slot is empty: the bag is dropped on the bar.
function Container:IsBagBarShown()
	if settings.showBagBar[self.kind] then
		return true
	end
	return self.kind == "bank" and self:IsLive() and Data:HasEmptyBankSlot()
end


--[[ Layout ]]--

function Container:GetHolder(bag)
	local holder = self.holders[bag]
	if not holder then
		holder = CreateFrame("Frame", nil, self.Content)
		holder:SetID(bag) -- read by Blizzard's item button code as the bag of each slot
		holder:SetSize(1, 1)
		holder:SetPoint("TOPLEFT")
		self.holders[bag] = holder
	end
	return holder
end

function Container:ReleaseAll()
	local release = self.layoutLive and Item.ReleaseLive or Item.ReleaseCached
	for i = 1, #self.buttons do
		release(Item, self.buttons[i])
		self.buttons[i] = nil
	end
	for _, slots in pairs(self.byBag) do
		wipe(slots)
	end
end

-- Shown in the window: not hidden in the bag bar (the key ring shown by the HUD's key ring
-- button even when hidden there), and with slots.
function Container:IsBagShown(bag)
	return (not settings.hiddenBags[bag] or (bag == KEYRING_CONTAINER and self.showKeyring) or false)
		and self:GetBagSize(bag) > 0
end

-- Visible bags in display order; split into groups by bag type when enabled
-- (normal bags first, then each profession type in the order it first appears).
function Container:GetGroups(bags)
	local first, last, dir = 1, #bags, 1
	if settings.reverseBags then
		first, last, dir = #bags, 1, -1
	end

	local normal = {}
	local groups = {normal}
	local byKey = {}
	for i = first, last, dir do
		local bag = bags[i]
		if self:IsBagShown(bag) then
			-- (the key ring always apart, under its own title: it folds)
			local bagType = (settings.splitBags or bag == KEYRING_CONTAINER) and self:GetBagType(bag)
			local group = normal
			if bagType then
				group = byKey[bagType.key]
				if not group then
					group = {type = bagType}
					byKey[bagType.key] = group
					groups[#groups + 1] = group
				end
			end
			group[#group + 1] = bag
		end
	end
	return groups
end

--[[
	Group titles: one recipe for a category (view by type), a bag type (view by bag) and the key
	ring (both): the name, how many items in the muted colour and a thin gold line up to the
	grid's right edge. A title placed with its bags keeps counting their items (UpdateTitles); a
	category's count is the layout's, laid out again when it changes.
--]]

-- x: where the name starts.
local function DecorateTitle(frame, x)
	frame:SetHeight(GROUP_LABEL)
	frame.Text = T.Text(frame, "Heading", "ARTWORK")
	frame.Text:SetPoint("LEFT", x, 0)
	frame.Text:SetJustifyH("LEFT")
	frame.Count = T.Text(frame, "Heading", "ARTWORK")
	frame.Count:SetPoint("LEFT", frame.Text, "RIGHT", T.space.xs, 0)
	frame.Count:SetTextColor(T.RGBA("textMuted"))
	frame.Line = Skin.Line(frame, "rimSoft")
	frame.Line:SetPoint("LEFT", frame.Count, "RIGHT", T.space.sm, 0)
	frame.Line:SetPoint("RIGHT")
	return frame
end

-- At the grid's height, which goes down by the title's.
local function PlaceTitle(title, content, grid, text, r, g, b, count, bags)
	title:ClearAllPoints()
	title:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -grid.y)
	title:SetWidth(grid.width)
	title.Text:SetText(text)
	title.Text:SetTextColor(r, g, b)
	title.Count:SetText(count and ("(" .. count .. ")") or "")
	title.bags = bags
	title:Show()
	grid.y = grid.y + GROUP_LABEL
end

-- count: a number; or bags: the bags whose items it counts.
function Container:AddTitle(grid, text, r, g, b, count, bags)
	grid.titles = grid.titles + 1
	local title = self.titles[grid.titles]
	if not title then
		title = DecorateTitle(CreateFrame("Frame", nil, self.Content), 1)
		self.titles[grid.titles] = title
	end
	PlaceTitle(title, self.Content, grid, text, r, g, b, count, bags)
end

-- The key ring's title: a button that folds and unfolds its slots, with the number of keys.
-- Folded every time the window opens; the HUD's key ring button unfolds it (Bags:ShowKeyring).
function Container:AddKeyringTitle(grid)
	local header = self.KeyringHeader
	if not header then
		header = DecorateTitle(CreateFrame("Button", nil, self.Content), 15) -- (after the chevron)
		header.Chevron = Skin.Glyph(header, "chevron", 10, "ARTWORK", nil, "textMuted")
		header.Chevron:SetPoint("LEFT", 1, 0)
		header:SetScript("OnEnter", function(button) button.Text:SetAlpha(0.75) end)
		header:SetScript("OnLeave", function(button) button.Text:SetAlpha(1) end)
		header:SetScript("OnClick", function()
			self.keyringOpen = not self.keyringOpen or nil
			if self.focusBag == KEYRING_CONTAINER then self.focusBag = nil end
			T.Play(self.keyringOpen and "checkOn" or "checkOff")
			self:Layout()
		end)
		self.KeyringHeader = header
	end
	-- (the chevron points down when open, right when folded)
	if self.keyringOpen then
		header.Chevron:SetTexCoord(0, 1, 0, 1)
	else
		header.Chevron:SetTexCoord(1, 0, 0, 0, 1, 1, 0, 1)
	end
	local info = self:GetBagType(KEYRING_CONTAINER)
	PlaceTitle(header, self.Content, grid, L["BAGTYPE_" .. info.key] or info.key, info.r, info.g, info.b, nil, KEYRING_BAGS)
	grid.keyring = true
end

-- The items in these bags.
function Container:CountItems(bags)
	local count = 0
	local char = not self.layoutLive and self:GetCharacter()
	for _, bag in ipairs(bags) do
		local live = self.layoutLive and Data.live[bag]
		local data = char and char.bags[bag]
		for slot = 1, self:GetBagSize(bag) do
			if live and live[slot] or data and data[slot] then count = count + 1 end
		end
	end
	return count
end

-- The counts of the titles placed with their bags (the bag types, the key ring).
function Container:UpdateTitles()
	for _, title in ipairs(self.titles) do
		if title.bags and title:IsShown() then
			title.Count:SetText("(" .. self:CountItems(title.bags) .. ")")
		end
	end
	local header = self.KeyringHeader
	if header and header:IsShown() then
		header.Count:SetText("(" .. self:CountItems(KEYRING_BAGS) .. ")")
	end
end


--[[ Grid ]]--

-- One slot's button, in its bag's holder (whose ID the game's code reads as the slot's bag).
function Container:AddSlot(bag, slot, grid)
	local holder = self:GetHolder(bag)
	local button = grid.live and Item:AcquireLive(holder, slot) or Item:AcquireCached(holder)
	local slots = self.byBag[bag] or {}
	self.byBag[bag] = slots
	slots[slot] = button
	self.buttons[#self.buttons + 1] = button
	return button
end

-- The cell index (from 0) of a grid that starts at the grid's height.
function Container:PlaceButton(button, index, grid)
	local columns, step = grid.columns, grid.step
	if not pcall(button.SetPoint, button, "TOPLEFT", self.Content, "TOPLEFT", (index % columns) * step, -(grid.y + floor(index / columns) * step)) then
		grid.failed = true
	end
end

-- Every slot of these bags in order, as one grid (tinted by bag type when colorBags).
function Container:AddBagGrid(bags, grid)
	local count = 0
	for _, bag in ipairs(bags) do
		local bagType = settings.colorBags and self:GetBagType(bag)
		for slot = 1, self:GetBagSize(bag) do
			local button = self:AddSlot(bag, slot, grid)
			self:PlaceButton(button, count, grid)
			Item:SetSlotColor(button, bagType)
			count = count + 1
		end
	end
	grid.y = grid.y + ceil(count / grid.columns) * grid.step
end

local function GroupGap(grid)
	if grid.y > 0 then
		grid.y = grid.y + GROUP_GAP
	end
end

-- The view by bag: each bag's slots in order; the profession bags in groups under their titles
-- (settings.splitBags), the key ring folding under its own.
function Container:LayoutByBag(bags, grid)
	for _, group in ipairs(self:GetGroups(bags)) do
		if #group > 0 then
			GroupGap(grid)
			local keyring = group[1] == KEYRING_CONTAINER
			if keyring then
				self:AddKeyringTitle(grid)
			elseif group.type then
				local info = group.type
				self:AddTitle(grid, L["BAGTYPE_" .. info.key] or info.key, info.r, info.g, info.b, nil, group)
			end
			if not keyring or self.keyringOpen then
				self:AddBagGrid(group, grid)
			end
		end
	end
end

-- The view by type: the items in sections (Bags/Categories.lua), each by quality, class,
-- subclass, item, bag and slot; the free space in one slot per kind of bag (the normal bags
-- first, then each profession type in its colour, in the order its bags come), the first empty
-- slot of that kind (where the game puts an item first) with how many are free over it, the
-- other empty slots hidden; the key ring's foldable group at the end. The buttons stay in their
-- bags' holders: only their places change. content[bag][slot]: the item laid out in each slot
-- (0: empty), for ContentChanged.
local sections, freeKinds, freeOrder, entries = {}, {}, {}, {} -- (reused by every layout)
local layoutGrid = {} -- where a layout is: live, columns, step, width, y, titles, failed, keyring
local RELAYOUT_KEY = "Hub:bags-bytype-" -- (F:After, per window: RelayoutLater)

local function EntryOrder(a, b)
	if a.quality ~= b.quality then return a.quality > b.quality end
	if a.classID ~= b.classID then return a.classID < b.classID end
	if a.subClassID ~= b.subClassID then return a.subClassID < b.subClassID end
	if a.itemID ~= b.itemID then return a.itemID < b.itemID end
	if a.bag ~= b.bag then return a.bag < b.bag end
	return a.slot < b.slot
end

function Container:LayoutByType(bags, grid)
	for _, list in pairs(sections) do wipe(list) end
	for _, codes in pairs(self.content) do wipe(codes) end
	wipe(freeKinds)
	wipe(freeOrder)
	local used = 0
	local char = not grid.live and self:GetCharacter()
	local keyring = false

	for _, bag in ipairs(bags) do
		if bag == KEYRING_CONTAINER then
			keyring = self:IsBagShown(bag)
		elseif self:IsBagShown(bag) then
			local bagType = self:GetBagType(bag)
			local tint = settings.colorBags and bagType
			local live = grid.live and Data.live[bag]
			local data = char and char.bags[bag]
			local codes = self.content[bag] or {}
			self.content[bag] = codes
			for slot = 1, self:GetBagSize(bag) do
				local button = self:AddSlot(bag, slot, grid)
				Item:SetSlotColor(button, tint)
				local item, quality, itemID, questInfo
				local info = live and live[slot]
				if info then
					item, quality, itemID = info.itemID, info.quality, info.itemID
					questInfo = GetContainerItemQuestInfo(bag, slot)
				elseif data and data[slot] then
					local _
					quality, _, item = Data:DecodeSlot(data[slot])
					itemID = item and tonumber(item:match("item:(%d+)"))
				end
				codes[slot] = itemID or 0
				if item then
					local key, classID, subClassID = Categories.Classify(item, quality, questInfo)
					used = used + 1
					local entry = entries[used] or {}
					entries[used] = entry
					entry.button, entry.bag, entry.slot = button, bag, slot
					entry.quality, entry.itemID = quality or -1, itemID or 0
					entry.classID, entry.subClassID = classID or 99, subClassID or 99
					local list = sections[key]
					if not list then
						list = {}
						sections[key] = list
					end
					list[#list + 1] = entry
				else
					local kind = bagType and bagType.key or "normal"
					local free = freeKinds[kind]
					if free then
						free.count = free.count + 1
						button:Hide()
					else
						free = {button = button, count = 1, type = bagType}
						freeKinds[kind] = free
						table.insert(freeOrder, bagType and #freeOrder + 1 or 1, free)
					end
				end
			end
		end
	end

	local r, g, b = T.RGBA("title")
	for _, key in ipairs(Categories.order) do
		local list = sections[key]
		if key == "free" and #freeOrder > 0 then
			local total = 0
			for _, free in ipairs(freeOrder) do total = total + free.count end
			GroupGap(grid)
			self:AddTitle(grid, Categories.Name(key), r, g, b, total)
			for i, free in ipairs(freeOrder) do
				self:PlaceButton(free.button, i - 1, grid)
				Item:SetSlotColor(free.button, free.type) -- (in the type's colour, even without colorBags)
				Item:SetFreeCount(free.button, free.count)
			end
			grid.y = grid.y + ceil(#freeOrder / grid.columns) * grid.step
		elseif list and #list > 0 then
			table.sort(list, EntryOrder)
			GroupGap(grid)
			self:AddTitle(grid, Categories.Name(key), r, g, b, #list)
			for i, entry in ipairs(list) do
				self:PlaceButton(entry.button, i - 1, grid)
			end
			grid.y = grid.y + ceil(#list / grid.columns) * grid.step
		end
	end

	if keyring then
		GroupGap(grid)
		self:AddKeyringTitle(grid)
		if self.keyringOpen then
			self:AddBagGrid(KEYRING_BAGS, grid)
		end
	end
end

function Container:Layout()
	Item:DetachFromButtons()
	self:ReleaseAll()

	local live = self:IsLive()
	local bags = self:GetBags()
	local columns = self:GetColumns()
	local step = Item.size + settings.spacing
	local grid = layoutGrid
	grid.live, grid.columns, grid.step, grid.width = live, columns, step, columns * step - settings.spacing
	grid.y, grid.titles, grid.failed, grid.keyring = 0, 0, false, false
	F:CancelAfter(RELAYOUT_KEY .. self.kind) -- (a relayout of the view by type still to come)
	if self:IsByType() then
		self:LayoutByType(bags, grid)
	else
		self:LayoutByBag(bags, grid)
	end
	for i = grid.titles + 1, #self.titles do
		self.titles[i]:Hide()
	end
	if self.KeyringHeader and not grid.keyring then self.KeyringHeader:Hide() end
	local y, failed = grid.y, grid.failed
	if self.ViewButton then self:UpdateViewTip() end

	self.layoutLive = live
	self.signature = self:GetSignature()

	-- a button the client refused to move: try the whole layout once more next frame
	if failed and not self.relayoutPending then
		self.relayoutPending = true
		ns:Defer("bags-relayout-" .. self.kind, function()
			if self:IsShown() then
				self:Layout()
			end
			self.relayoutPending = false
		end)
	end

	local barHeight = self:IsBagBarShown() and BAGBAR or 0
	self:UpdateBagBar(bags)
	self.Content:SetPoint("TOPLEFT", PADDING, -HEADER - barHeight)
	self.gridTop = HEADER + barHeight

	local width = max(MIN_WIDTH, PADDING * 2 + columns * step - settings.spacing)
	self:SetSize(width, HEADER + barHeight + max(step, y) - settings.spacing + FOOTER)

	self:UpdateAll()
end


--[[ Content ]]--

function Container:UpdateSlot(bag, slot)
	local button = self.byBag[bag] and self.byBag[bag][slot]
	if not button then return end

	local link, quality, locked, info
	if self.layoutLive then
		local live = Data.live[bag]
		info = live and live[slot]
		Item:UpdateLive(button, bag, slot, info, settings)
		link, quality, locked = info and info.hyperlink, info and info.quality, info and info.isLocked
	else
		local data = self:GetCharacter().bags[bag]
		local value = data and data[slot]
		local count
		if value then
			quality, count, link = Data:DecodeSlot(value)
		end
		Item:UpdateCached(button, quality, count, link, settings)
	end

	local matches = (not self.focusBag or self.focusBag == bag) and Search:Matches(Bags.searchText, link, quality, info)
	Item:SetMatch(button, matches, locked)
end

function Container:UpdateBag(bag)
	local slots = self.byBag[bag]
	if slots then
		for slot in pairs(slots) do
			self:UpdateSlot(bag, slot)
		end
	end
end

function Container:UpdateAll()
	for bag in pairs(self.byBag) do
		self:UpdateBag(bag)
	end
	self:UpdateTitles()
	self:UpdateFooter()
	self.stale = nil -- (everything is drawn: nothing left for the preparation, see below)
end


--[[ Prepared while closed ]]--

-- The inventory is brought up to date while it is closed, so opening it only shows it: after
-- login (its first layout) and after every change while it stays closed, a little at a time,
-- PREP_BUDGET ms per idle frame and never in combat. frame.stale says what is left: layout
-- (the structure changed), all (every slot: item info, quests, usability, settings), bags
-- (bag -> true: those changed), cooldowns. Refresh on open finishes what is left, if anything.
local PREP_BUDGET = 2
local prepDriver

local function Stale(frame)
	local stale = frame.stale
	if not stale then
		stale = {bags = {}}
		frame.stale = stale
	end
	return stale
end

local function Prepare(frame)
	local stale = frame.stale
	if not stale then return true end
	if stale.layout or frame:GetSignature() ~= frame.signature then
		frame:Layout() -- (the heavy one, whole: it ends in UpdateAll, which clears stale)
		return frame.stale == nil
	end
	if stale.all then
		stale.all = nil
		for bag in pairs(frame.byBag) do stale.bags[bag] = true end
	end
	local start = debugprofilestop()
	for bag in pairs(stale.bags) do
		frame:UpdateBag(bag)
		stale.bags[bag] = nil
		if debugprofilestop() - start > PREP_BUDGET then return false end
	end
	if stale.cooldowns and frame.UpdateCooldowns then frame:UpdateCooldowns() end
	frame:UpdateTitles()
	frame:UpdateFooter()
	frame.stale = nil
	return true
end

local function PrepLater(frame)
	if not prepDriver then
		prepDriver = CreateFrame("Frame")
		prepDriver:Hide()
		prepDriver:SetScript("OnUpdate", function(self)
			if InCombatLockdown() then return end
			local busy = false
			for _, each in pairs(Bags.frames) do
				if each.kind == "inventory" and each.stale and not each:IsShown() then
					if not Prepare(each) then busy = true end
				end
			end
			if not busy then self:Hide() end
		end)
	end
	if frame and frame.kind == "inventory" then prepDriver:Show() end
end

-- something the closed inventory will need: what (layout / all / cooldowns) or a set of bags
local function MarkStale(frame, what, bags)
	if frame:IsShown() or frame.kind ~= "inventory" then return end
	local stale = Stale(frame)
	if what then stale[what] = true end
	if bags then
		for bag in pairs(bags) do stale.bags[bag] = true end
	end
	PrepLater(frame)
end


--[[ The view by type, kept up to date ]]--

-- Whether an item came, went or changed in a slot of the view by type (changed: bag ->
-- {[slot] = true}, or true for the whole bag, as BAGS_CHANGED gives it). Only the item counts: its
-- category follows from it (a stack that grows or shrinks moves nothing).
local function LiveItem(live, slot)
	local info = live and live[slot]
	return info and info.itemID or 0
end

function Container:ContentChanged(changed)
	for bag, slots in pairs(changed) do
		local codes, live = self.content[bag], Data.live[bag]
		if codes then
			if slots == true then
				for slot, code in pairs(codes) do
					if LiveItem(live, slot) ~= code then return true end
				end
			else
				for slot in pairs(slots) do
					local code = codes[slot]
					if code ~= nil and LiveItem(live, slot) ~= code then return true end
				end
			end
		end
	end
	return false
end

-- Laid out again a moment after (one layout for a burst of changes: a sort, a stack split), never
-- while an item is on the cursor (the slot under it would move away): then once it is put down;
-- nor while the mouse is over the grid (a right-click that sells, uses or moves item after item
-- would find another one in the place of the next): then once it leaves (checked every HOLD_POLL
-- seconds, only while held). Closed meanwhile: laid out when shown (the inventory while closed,
-- see MarkStale).
local RELAYOUT_DELAY, HOLD_POLL = 0.1, 0.2
local waitingCursor, holding = {}, {} -- windows waiting for the cursor to be free / the mouse to leave
local holdDriver

local function OnCursorChanged()
	if GetCursorInfo() then return end
	F:UnregisterEvent("CURSOR_CHANGED", OnCursorChanged)
	for frame in pairs(waitingCursor) do
		waitingCursor[frame] = nil
		frame:RelayoutLater()
	end
end

local released = {}
local function HoldTick(driver, elapsed)
	driver.wait = driver.wait - elapsed
	if driver.wait > 0 then return end
	driver.wait = HOLD_POLL
	for frame in pairs(holding) do
		if not (frame:IsShown() and frame:IsMouseOverGrid()) then released[#released + 1] = frame end
	end
	for i = #released, 1, -1 do
		local frame = released[i]
		released[i] = nil
		holding[frame] = nil
		frame:RelayoutByType()
	end
	if not next(holding) then driver:Hide() end
end

-- The grid's part of the window (under the toolbar and the bag bar, over the footer).
function Container:IsMouseOverGrid()
	return self:IsMouseOver(-(self.gridTop or HEADER), FOOTER, 0, 0)
end

function Container:RelayoutByType()
	if not self:IsShown() then
		self.signature = nil
		MarkStale(self, "layout")
	elseif GetCursorInfo() then
		if not next(waitingCursor) then F:RegisterEvent("CURSOR_CHANGED", OnCursorChanged) end
		waitingCursor[self] = true
	elseif self:IsMouseOverGrid() then
		if not holdDriver then
			holdDriver = CreateFrame("Frame")
			holdDriver:SetScript("OnUpdate", HoldTick)
		end
		holding[self] = true
		holdDriver.wait = HOLD_POLL
		holdDriver:Show()
	elseif self:IsByType() and self.layoutLive then
		self:Layout()
	end
end

function Container:RelayoutLater()
	if not self.relayoutByType then
		self.relayoutByType = function() self:RelayoutByType() end
	end
	F:After(RELAYOUT_KEY .. self.kind, self.relayoutByType, RELAYOUT_DELAY)
end

-- Only the match state of every slot (the search text or the bag in focus changed): the items
-- themselves are not drawn again.
function Container:UpdateMatches()
	for bag, slots in pairs(self.byBag) do
		local live = self.layoutLive and Data.live[bag]
		local data = not self.layoutLive and self:GetCharacter().bags[bag]
		for slot, button in pairs(slots) do
			local link, quality, locked, info
			if live then
				info = live[slot]
				link, quality, locked = info and info.hyperlink, info and info.quality, info and info.isLocked
			elseif data and data[slot] then
				local _
				quality, _, link = Data:DecodeSlot(data[slot])
			end
			local matches = (not self.focusBag or self.focusBag == bag) and Search:Matches(Bags.searchText, link, quality, info)
			Item:SetMatch(button, matches, locked)
		end
	end
end

-- Redraws only the slots holding one of these items (ids: {[itemID] = true}).
function Container:UpdateItems(ids)
	for bag, slots in pairs(self.byBag) do
		if self.layoutLive then
			local live, bagIDs = Data.live[bag], Data.ids[bag]
			if live and bagIDs then
				local found = false
				for itemID in pairs(ids) do
					if bagIDs[itemID] then
						found = true
						break
					end
				end
				if found then
					for slot in pairs(slots) do
						local info = live[slot]
						if info and ids[info.itemID] then
							self:UpdateSlot(bag, slot)
						end
					end
				end
			end
		else
			local data = self:GetCharacter().bags[bag]
			if data then
				for slot in pairs(slots) do
					local value = data[slot]
					local itemID = value and tonumber(value:match("item:(%d+)"))
					if itemID and ids[itemID] then
						self:UpdateSlot(bag, slot)
					end
				end
			end
		end
	end
end

function Container:UpdateCooldowns()
	if not self.layoutLive then return end
	for bag, slots in pairs(self.byBag) do
		local live = Data.live[bag]
		for slot, button in pairs(slots) do
			Item:UpdateCooldown(button, bag, slot, live and live[slot])
		end
	end
end

-- Free slots of normal bags, plus those of profession bags (which only take their
-- own kind of items) shown apart in green. Turns red when normal bags are almost full.
-- Every bag of the window counts, a bag hidden in the bag bar too (loot still goes there).
function Container:UpdateFooter()
	local free, total, freeSpecial, totalSpecial = 0, 0, 0, 0
	local saved = not self.layoutLive and self:GetCharacter()
	for _, bag in ipairs(self:GetBags()) do
		-- (the keyring holds keys only: counted in neither)
		if bag ~= KEYRING_CONTAINER then
			local live = self.layoutLive and Data.live[bag]
			local data = saved and saved.bags[bag]
			local special = self:GetBagType(bag) ~= nil
			for slot = 1, self:GetBagSize(bag) do
				local empty = not (live and live[slot] or data and data[slot])
				if special then
					totalSpecial = totalSpecial + 1
					freeSpecial = freeSpecial + (empty and 1 or 0)
				else
					total = total + 1
					free = free + (empty and 1 or 0)
				end
			end
		end
	end

	local text = L.FREE_SLOTS:format(free, total)
	if free == 0 and total > 0 then
		text = T.Paint("danger", L.BAGS_FULL)
	elseif free <= settings.lowSpace then
		text = T.Paint("danger", text)
	end
	if totalSpecial > 0 then
		text = text .. "  " .. T.Paint("success", ("+%d"):format(freeSpecial))
	end
	if self.kind == "bank" and self:IsLive() then
		local stored = Data:GetBankMoney()
		if stored and stored > 0 then
			text = text .. "   " .. T.Paint("textMuted", L.BANK_MONEY) .. " " .. GetMoneyString(stored, true)
		end
		self:UpdateBuySlot()
	end
	self.Free:SetText(text)

	if self.Money then
		local char = self:GetCharacter()
		local money = self.owner and (char and char.money or 0) or GetMoney()
		self.Money:SetText(GetMoneyString(money, true))
	end

	if self.Junk then
		local count, value = 0, 0
		if settings.sellJunkButton and ns.Merchant.atMerchant and self:IsLive() then
			count, value = ns.Merchant:GetJunkSummary()
		end
		if count > 0 then
			self.Junk.count, self.Junk.value = count, value
			self.Junk.Value:SetText(GetMoneyString(value, true))
			self.Junk:Show()
		else
			self.Junk:Hide()
		end
	end

	-- after the junk button: the currencies take the room it leaves
	if self.Currencies then
		self:UpdateCurrencies()
	end
end

local function BuySlotOnEnter(self)
	GameTooltip:SetOwner(self, "ANCHOR_TOP")
	GameTooltip:SetText(L.BUY_SLOT)
	local data = Data:GetBankSlotPurchase()
	local cost = data and data.tabCost
	if cost then
		local afford = GetMoney() >= cost
		GameTooltip:AddDoubleLine(T.Paint("text", L.BUY_SLOT_COST), T.Paint(afford and "text" or "danger", GetMoneyString(cost, true)))
		if not afford then
			GameTooltip:AddLine(T.Paint("danger", L.BUY_SLOT_MONEY))
		end
	end
	GameTooltip:AddLine(T.Paint("textMuted", L.BUY_SLOT_TIP), nil, nil, nil, true)
	GameTooltip:Show()
end

-- The addon's painted icons (tools\import_icon_sheets.py, tools\make_tool_icons.py) for the
-- toolbar buttons: their art keeps its own thin margin, so they are not cropped.
local TOOL_ICONS = {
	bags = F.media .. "Hub\\Media\\icon", -- backpack
	sort = F.media .. "Hub\\Media\\sort", -- broom
	deposit = F.media .. "Map\\Media\\Tracking\\reagents", -- flask
	options = F.media .. "Map\\Media\\Minimap\\addons", -- gears
	junk = F.media .. "Map\\Media\\Tracking\\auctioneer", -- coins
	bank = F.media .. "Hub\\Media\\bank", -- the game's bank window
	buyslot = F.media .. "Hub\\Media\\buyslot", -- buy a bank bag slot
	bytype = F.media .. "Hub\\Media\\bytype", -- the view by type or by bag (drawn: tools\make_tool_icons.py)
}

-- Painted art keeps its own colours (the theme's icon buttons tint a white glyph instead);
-- greyed out while disabled.
local function PaintedOnState(self, state)
	local disabled = state == "disabled"
	local value = disabled and 0.6 or 1
	self.fuiIcon:SetDesaturated(disabled)
	self.fuiIcon:SetVertexColor(value, value, value)
end

-- A square toolbar button holding a painted icon (the theme's raised box, gold rim on hover).
local function ToolButton(parent, icon, tooltip, onClick, size)
	size = size or TOOL_SIZE
	local button = UI.IconButton(parent, {icon = TOOL_ICONS[icon], size = size, iconSize = size - 4, style = "button",
		tooltip = tooltip, tooltipAnchor = "ANCHOR_TOP", onClick = onClick})
	button.fuiOnState = PaintedOnState
	UI.Refresh(button)
	return button
end

-- Buying a bank slot (the next bank tab) is protected: our code may not call it. The game has a
-- button template made for addons, BankPanelPurchaseButtonScriptTemplate (attribute
-- overrideBankType): its click opens the game's own confirmation with the price
-- (CONFIRM_BUY_BANK_TAB), whose "Yes" buys in the game's code, untainted. So our button is only
-- the look, and the game's, invisible, lies over it while the money is enough and takes the click:
-- nothing of ours runs on that click (no OnClick script or hook, no :Click()); only its OnEnter and
-- OnLeave are hooked, for our button's hover and tip. (One button with both templates, tried on
-- 05/11, did not buy.) Without the template, the click opens the game's bank to buy there.
local function CreateBuySlotButton(frame)
	local button, purchase
	button = ToolButton(frame, "buyslot", nil, function()
		if purchase then return end -- (the game's button takes the clicks)
		ns:Print(L.BUY_SLOT_HOWTO)
		Bags:UseBlizzardBank()
	end, FOOTER_TOOL)
	button:SetPoint("RIGHT", frame.BlizzardBank, "LEFT", -T.space.xs, 0)
	-- (hooked: the button's own hover look runs on these too)
	button:HookScript("OnEnter", BuySlotOnEnter)
	button:HookScript("OnLeave", GameTooltip_Hide)
	button:SetMotionScriptsWhileDisabled(true)

	local ok, made = pcall(CreateFrame, "Button", nil, button, "BankPanelPurchaseButtonScriptTemplate")
	if ok and made and Enum.BankType then
		purchase = made
		purchase:SetAttribute("overrideBankType", Enum.BankType.Character)
		purchase:SetAllPoints(button)
		purchase:SetFrameLevel(button:GetFrameLevel() + 2)
		-- our button's hover (the widgets' state) and its tip, anchored to it
		purchase:HookScript("OnEnter", function()
			button.fuiHover = true
			UI.Refresh(button)
			BuySlotOnEnter(button)
		end)
		purchase:HookScript("OnLeave", function()
			button.fuiHover = false
			UI.Refresh(button)
			GameTooltip_Hide()
		end)
		purchase:Hide()
	end
	return button, purchase
end

-- Our button while there is a slot to buy; the game's over it only while the money is enough
-- (without: ours greyed out, its tip shows the price in red).
function Container:UpdateBuySlot()
	if self.kind ~= "bank" then return end
	local data = self:IsLive() and Data:GetBankSlotPurchase()
	if data and not self.BuySlot then
		self.BuySlot, self.BuySlotPurchase = CreateBuySlotButton(self)
	end
	if self.BuySlot then
		local afford = data and (data.tabCost or 0) <= GetMoney() or false
		self.BuySlot:SetShown(data and true or false)
		self.BuySlot:SetEnabled(afford)
		if self.BuySlotPurchase then
			self.BuySlotPurchase:SetShown(afford)
		end
	end
end

local function JunkOnEnter(self)
	GameTooltip:SetOwner(self, "ANCHOR_TOP")
	GameTooltip:SetText(L.JUNK_SELL)
	GameTooltip:AddDoubleLine(T.Paint("text", ns:Plural("JUNK_ITEMS", self.count or 0)), T.Paint("text", GetMoneyString(self.value or 0, true)))
	GameTooltip:AddLine(T.Paint("textMuted", L.JUNK_HINT), nil, nil, nil, true)
	GameTooltip:Show()
end

--[[ Currencies on the footer ]]--

local CURRENCY_GAP = 16 -- room for the divider between currencies
local CURRENCY_ICON = 14

local function OpenCurrencyTab()
	-- the currency tab loads on demand on some clients
	if not TokenFrame and C_AddOns and C_AddOns.LoadAddOn then
		pcall(C_AddOns.LoadAddOn, "Blizzard_TokenUI")
	end
	if ToggleCharacter and TokenFrame then
		pcall(ToggleCharacter, "TokenFrame")
	end
end

local function CurrencyIcon(icon)
	return icon and ("|T%s:14:14:0:0:64:64:4:60:4:60|t "):format(icon) or ""
end

-- Menu with every currency of the character: ticking one shows it on the bag footer
-- (and on Blizzard's backpack, it is the same game setting).
local function OpenCurrencyMenu(owner)
	local frame = owner.container
	if frame and frame.owner then
		return ns:Print(L.CURRENCY_OFFLINE)
	end
	if not (MenuUtil and MenuUtil.CreateContextMenu) then
		return OpenCurrencyTab()
	end
	local list = Data:GetCurrencyList()
	local hasAny = false
	for _, entry in ipairs(list) do
		if not entry.header then
			hasAny = true
			break
		end
	end
	if not hasAny then
		return ns:Print(L.CURRENCY_NONE)
	end

	MenuUtil.CreateContextMenu(owner, function(_, root)
		root:CreateTitle(L.CURRENCY_MENU)
		for i, entry in ipairs(list) do
			if entry.header then
				if i > 1 then
					root:CreateDivider()
				end
				root:CreateTitle(entry.name)
			else
				local label = CurrencyIcon(entry.icon) .. entry.name .. "  " .. T.Paint("textMuted", BreakUpLargeNumbers(entry.count or 0))
				root:CreateCheckbox(label,
					function() return Data:IsCurrencyWatched(entry) end,
					function()
						local watch = not Data:IsCurrencyWatched(entry)
						if watch and #(Data:GetCharacter().currencies or {}) >= Data:GetMaxWatchedCurrencies() then
							return ns:Print(L.CURRENCY_LIMIT:format(Data:GetMaxWatchedCurrencies()))
						end
						if not Data:SetCurrencyWatched(entry, watch) then
							ns:Print(L.CURRENCY_REFUSED)
						end
					end)
			end
		end
		root:CreateDivider()
		root:CreateButton(L.CURRENCY_OPEN_TAB, OpenCurrencyTab)
	end)
end

local function CurrencyOnEnter(self)
	GameTooltip:SetOwner(self, "ANCHOR_TOP")
	local entry = self.entry
	if entry.id and GameTooltip.SetCurrencyByID and not self.container.owner then
		GameTooltip:SetCurrencyByID(entry.id)
	else
		GameTooltip:SetText(CurrencyIcon(entry.icon) .. (entry.name or ""))
		GameTooltip:AddDoubleLine(T.Paint("text", L.CURRENCY_AMOUNT), T.Paint("text", BreakUpLargeNumbers(entry.count or 0)))
	end
	if not self.container.owner then
		GameTooltip:AddLine(" ")
		GameTooltip:AddLine(T.Paint("textMuted", L.CURRENCY_HINT), nil, nil, nil, true)
	end
	GameTooltip:Show()
end

local function CurrencyOnClick(self, button)
	if button == "RightButton" then
		OpenCurrencyMenu(self)
	else
		OpenCurrencyTab()
	end
end

local function CreateCurrencyButton(frame)
	local button = CreateFrame("Button", nil, frame.Currencies)
	button:SetHeight(18)
	button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	button.Icon = button:CreateTexture(nil, "ARTWORK")
	button.Icon:SetSize(CURRENCY_ICON, CURRENCY_ICON)
	button.Icon:SetPoint("RIGHT")
	button.Icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	button.Count = T.Text(button, "SmallText", "ARTWORK")
	button.Count:SetPoint("RIGHT", button.Icon, "LEFT", -3, 0)
	-- thin divider on the right, between this currency and the next one (or the money)
	button.Divider = Skin.Line(button, "rimSoft", true)
	button.Divider:SetHeight(12)
	button.Divider:SetPoint("CENTER", button, "RIGHT", CURRENCY_GAP / 2, 0)
	button.container = frame
	button:SetScript("OnEnter", CurrencyOnEnter)
	button:SetScript("OnLeave", GameTooltip_Hide)
	button:SetScript("OnClick", CurrencyOnClick)
	return button
end

-- Watched currencies left of the money, in the order of the currency tab. The ones
-- that would run over the free-slot count (narrow window) are left out.
function Container:UpdateCurrencies()
	local row = self.Currencies
	local char = self:GetCharacter()
	local list = char and char.currencies or {}

	local left = PADDING + self.Free:GetStringWidth()
	if self.Junk and self.Junk:IsShown() then
		left = left + T.space.sm + self.Junk:GetWidth() + T.space.xs + self.Junk.Value:GetStringWidth()
	end
	-- footerExtra: what BagExtras.lua puts left of the currencies (open-box button, ammo)
	local available = self:GetWidth() - left - PADDING - self.Money:GetStringWidth() - CURRENCY_GAP - T.space.md
		- (self.footerExtra or 0)

	local width, shown = 0, 0
	for i, entry in ipairs(list) do
		local button = row.buttons[i] or CreateCurrencyButton(self)
		row.buttons[i] = button
		button.entry = entry
		button.Icon:SetTexture(entry.icon)
		button.Count:SetText(BreakUpLargeNumbers(entry.count or 0))
		local w = button.Count:GetStringWidth() + 3 + CURRENCY_ICON
		local total = width + (shown > 0 and CURRENCY_GAP or 0) + w
		if total <= available and shown == i - 1 then
			button:SetWidth(w)
			button:ClearAllPoints()
			if shown == 0 then
				button:SetPoint("LEFT", row, "LEFT", 0, 0)
			else
				button:SetPoint("LEFT", row.buttons[shown], "RIGHT", CURRENCY_GAP, 0)
			end
			button:Show()
			width, shown = total, i
		else
			button:Hide()
		end
	end
	for i = #list + 1, #row.buttons do
		row.buttons[i]:Hide()
	end
	row:SetWidth(math.max(width, 1))
end

-- Rebuilds when the structure changed, otherwise refreshes contents only. The inventory comes
-- prepared while it was closed: only what the preparation had not done yet is drawn now.
function Container:Refresh()
	if self:GetSignature() ~= self.signature then
		self:Layout()
	elseif self.kind ~= "inventory" or not self.signature then
		self:UpdateAll()
	elseif self.stale then
		while not Prepare(self) do end
	else
		self:UpdateFooter()
	end
	self:UpdateMatches()
	self:UpdateTitle()
end


--[[ Header ]]--

local function ClassColored(name, class)
	local color = class and RAID_CLASS_COLORS[class]
	return color and color:WrapTextInColorCode(name) or name
end

-- Characters are kept by key (the GUID, or the first name for snapshots not moved yet: see
-- Bags/Data.lua). What names a character in the menus: its first name; when two snapshots of
-- the realm share a first name, the one still under the old key says "(old data)" and the
-- others their level. Returns the text (no color) and the class.
local function CharacterLabel(key)
	local name, class, legacy = Data:GetCharacterName(key)
	local same = 0
	for other in pairs(Data:GetCharacters() or {}) do
		if Data:GetCharacterName(other) == name then
			same = same + 1
		end
	end
	if same > 1 then
		local char = Data:GetCharacter(key)
		if legacy then
			name = L.CHARACTER_OLD_DATA:format(name)
		elseif char and type(char.level) == "number" then
			name = L.CHARACTER_LEVEL:format(name, char.level)
		end
	end
	return name, class
end

local function ColoredLabel(key)
	return ClassColored(CharacterLabel(key))
end

function Container:UpdateTitle()
	local base = self.kind == "bank" and L.BANK or L.INVENTORY
	local char = self:GetCharacter()
	if self.owner then
		self:SetTitle(ColoredLabel(self.owner) .. " - " .. base)
	elseif self.kind == "bank" and not Data.atBank then
		self:SetTitle(L.OFFLINE:format(base))
	else
		self:SetTitle(base)
	end

	local portrait = self.portrait
	if portrait then
		local file = self.owner and char and F.ClassIcon(char.class) -- our painted class icon
		if file then
			portrait:SetTexture(file)
			portrait:SetTexCoord(0, 1, 0, 1)
		else
			portrait:SetTexCoord(0, 1, 0, 1)
			SetPortraitTexture(portrait, "player")
		end
	end

	if self.Sort then
		self.Sort:SetShown(self:IsLive())
	end
	if self.Deposit then
		self.Deposit:SetShown(self:IsLive())
	end
	if self.BlizzardBank then
		self.BlizzardBank:SetShown(self:IsLive())
	end
	self:UpdateBuySlot()
end

-- key: a character key (Data:GetCharacters); nil or this character's key shows the live bags.
function Container:SetOwner(key)
	if key == ns.playerKey then
		key = nil
	end
	if key and not Data:GetCharacter(key) then
		return ns:Print(L.NOT_CACHED)
	end
	self.owner = key
	self:Refresh()
end

-- The character keys of the realm, by the name shown (then by key, so the order is stable).
local function SortedCharacters()
	local keys, labels = {}, {}
	for key, char in pairs(Data:GetCharacters() or {}) do
		if type(char) == "table" then
			keys[#keys + 1] = key
			labels[key] = CharacterLabel(key)
		end
	end
	table.sort(keys, function(a, b)
		if labels[a] ~= labels[b] then return labels[a] < labels[b] end
		return tostring(a) < tostring(b)
	end)
	return keys
end

local function OpenCharacterMenu(button)
	local frame = button.container or button:GetParent()
	if not MenuUtil then
		-- fallback: cycle through characters
		local keys = SortedCharacters()
		local current = frame.owner or ns.playerKey
		for i, key in ipairs(keys) do
			if key == current then
				return frame:SetOwner(keys[i % #keys + 1])
			end
		end
		return
	end

	MenuUtil.CreateContextMenu(button, function(_, root)
		root:CreateTitle(L.CHARACTERS)
		local keys = SortedCharacters()
		for _, key in ipairs(keys) do
			root:CreateRadio(ColoredLabel(key),
				function() return (frame.owner or ns.playerKey) == key end,
				function() frame:SetOwner(key) end)
		end

		local others = {}
		for _, key in ipairs(keys) do
			if key ~= ns.playerKey then
				others[#others + 1] = key
			end
		end
		if #others > 0 then
			root:CreateDivider()
			for _, key in ipairs(others) do
				local name = CharacterLabel(key)
				root:CreateButton(T.Paint("danger", L.DELETE_CHARACTER:format(name)), function()
					UI.Confirm({title = L.DELETE_CHARACTER:format(name), text = L.BAGS_FORGET_CONFIRM:format(name),
						accept = L.BAGS_FORGET_ACCEPT, danger = true, onAccept = function()
							Data:DeleteCharacter(key)
							-- the other window (bank) may be showing that character too
							for _, other in pairs(Bags.frames) do
								if other.owner == key then
									other:SetOwner(nil)
								end
							end
						end})
				end)
			end
		end
	end)
end

local function MoneyOnEnter(self)
	GameTooltip:SetOwner(self, "ANCHOR_TOPRIGHT")
	GameTooltip:AddLine(L.CHARACTERS)
	local total = 0
	local chars = Data:GetCharacters()
	local keys = SortedCharacters()
	table.sort(keys, function(a, b)
		local ma, mb = chars[a].money or 0, chars[b].money or 0
		if ma ~= mb then return ma > mb end
		return tostring(a) < tostring(b)
	end)
	for _, key in ipairs(keys) do
		local money = chars[key].money or 0
		total = total + money
		GameTooltip:AddDoubleLine(T.Paint("text", ColoredLabel(key)), T.Paint("text", GetMoneyString(money, true)))
	end
	GameTooltip:AddLine(" ")
	GameTooltip:AddDoubleLine(T.Paint("title", L.TOTAL), T.Paint("text", GetMoneyString(total, true)))
	if ns.Gold then
		ns.Gold:AddTooltipLines(GameTooltip)
	end
	if not self.container.owner and ns.Durability then
		ns.Durability:AddTooltipTotal(GameTooltip)
	end
	if not self.container.owner then
		GameTooltip:AddLine(" ")
		GameTooltip:AddLine(T.Paint("textMuted", L.CURRENCY_MONEY_HINT), nil, nil, nil, true)
	end
	GameTooltip:Show()
end


--[[ Bag bar ]]--

-- An empty bag slot (or a bag whose icon can't be read): the backpack's painted icon, greyed and
-- dimmed as the character window's empty slots (a place, not an item); until the slot's own icon
-- exists (temp/prompts/icons/86-bag-slot-empty.md)
local BAG_EMPTY = F.media .. "Media\\Bags\\bag_backpack"
local EMPTY_ALPHA = 0.5
-- the addon's painted icons (Media/Bags) for the backpack, the bank and the key ring: shown
-- whole (no crop: their art keeps its own margin)
local PAINTED_BAG = {
	[0] = F.media .. "Media\\Bags\\bag_backpack",
	[KEYRING_CONTAINER] = F.media .. "Media\\Bags\\bag_keyring",
}
if BANK_CONTAINER then PAINTED_BAG[BANK_CONTAINER] = F.media .. "Media\\Bags\\bag_bank" end

local function BagIcon(frame, bag)
	if PAINTED_BAG[bag] then
		return PAINTED_BAG[bag]
	end
	if frame:IsLive() then
		local invSlot = Data:GetBagInventorySlot(bag)
		if invSlot then
			return GetInventoryItemTexture("player", invSlot) or BAG_EMPTY
		end
		local tab = frame.tabInfo and frame.tabInfo[bag]
		return tab and tab.icon or BAG_EMPTY
	end
	local data = frame:GetCharacter().bags[bag]
	return data and data.link and GetItemIcon(data.link) or BAG_EMPTY
end

local function BagOnClick(self)
	local frame = self:GetParent():GetParent()
	if frame:IsLive() and self.invSlot and CursorHasItem() then
		PutItemInBag(self.invSlot)
		return
	end
	settings.hiddenBags[self.bag] = not settings.hiddenBags[self.bag] or nil
	frame:Layout()
end

local function BagOnEnter(self)
	local frame = self:GetParent():GetParent()
	frame.focusBag = self.bag
	frame:UpdateMatches()

	GameTooltip:SetOwner(self, "ANCHOR_TOP")
	if frame:IsLive() and self.invSlot and GetInventoryItemTexture("player", self.invSlot) then
		GameTooltip:SetInventoryItem("player", self.invSlot)
	else
		local data = not frame:IsLive() and frame:GetCharacter().bags[self.bag]
		if data and data.link then
			GameTooltip:SetHyperlink(data.link)
		else
			GameTooltip:SetText(self.bag == 0 and BACKPACK_TOOLTIP or self.bag == BANK_CONTAINER and L.BANK or BAGSLOT or "")
		end
	end
	local bagType = frame:GetBagType(self.bag)
	if bagType then
		GameTooltip:AddLine(L["BAGTYPE_" .. bagType.key] or bagType.key, bagType.r, bagType.g, bagType.b)
	end
	GameTooltip:AddLine(T.Paint("textMuted", L.BAGS_TOGGLE))
	GameTooltip:Show()
end

local function BagOnLeave(self)
	local frame = self:GetParent():GetParent()
	frame.focusBag = nil
	frame:UpdateMatches()
	GameTooltip:Hide()
end

local function BagOnDragStart(self)
	if self:GetParent():GetParent():IsLive() and self.invSlot then
		PickupBagFromSlot(self.invSlot)
	end
end

local function BagOnReceiveDrag(self)
	if self:GetParent():GetParent():IsLive() and self.invSlot then
		PutItemInBag(self.invSlot)
	end
end

function Container:UpdateBagBar(bags)
	local shown = self:IsBagBarShown()
	self.BagBar:SetShown(shown)
	if not shown then return end

	self.tabInfo = nil
	if self.kind == "bank" and self:IsLive() and C_Bank and C_Bank.FetchPurchasedBankTabData and Enum.BankType then
		local ok, tabs = pcall(C_Bank.FetchPurchasedBankTabData, Enum.BankType.Character)
		if ok and type(tabs) == "table" then
			self.tabInfo = {}
			for _, tab in ipairs(tabs) do
				self.tabInfo[tab.ID] = tab
			end
		end
	end

	local buttons = self.BagBar.buttons
	for i, bag in ipairs(bags) do
		local button = buttons[i]
		if not button then
			-- a square well (the theme's control box) holding the bag's icon
			button = CreateFrame("Button", nil, self.BagBar)
			button:SetSize(BAG_SIZE, BAG_SIZE)
			button:SetPoint("LEFT", (i - 1) * (BAG_SIZE + T.space.xs), 0)
			Skin.Box(button, "control")
			button.Icon = button:CreateTexture(nil, "ARTWORK")
			button.Icon:SetPoint("TOPLEFT", 3, -3)
			button.Icon:SetPoint("BOTTOMRIGHT", -3, 3)
			button.Icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
			button:RegisterForDrag("LeftButton")
			button:SetScript("OnClick", BagOnClick)
			button:SetScript("OnEnter", BagOnEnter)
			button:SetScript("OnLeave", BagOnLeave)
			button:SetScript("OnDragStart", BagOnDragStart)
			button:SetScript("OnReceiveDrag", BagOnReceiveDrag)
			UI.Interactive(button) -- (after the scripts: it hooks them for the hover rim)
			buttons[i] = button
		end
		button.bag = bag
		button.invSlot = Data:GetBagInventorySlot(bag)
		local icon = BagIcon(self, bag)
		local empty = icon == BAG_EMPTY and not PAINTED_BAG[bag]
		local hidden = settings.hiddenBags[bag]
		button.Icon:SetTexture(icon)
		if PAINTED_BAG[bag] or empty then
			button.Icon:SetTexCoord(0, 1, 0, 1)
		else
			button.Icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
		end
		button.Icon:SetDesaturated((hidden or empty) and true or false)
		button.Icon:SetAlpha(hidden and 0.4 or empty and EMPTY_ALPHA or 1)
		button:Show()
	end
	for i = #bags + 1, #buttons do
		buttons[i]:Hide()
	end
end


--[[ Construction ]]--


-- The view button's tip: the view shown and what a click shows (redrawn under the mouse).
function Container:UpdateViewTip()
	local button = self.ViewButton
	local byType = self:IsByType()
	local title = byType and L.BYTYPE_VIEW_TYPE or L.BYTYPE_VIEW_BAG
	local text = byType and L.BYTYPE_TO_BAG or L.BYTYPE_TO_TYPE
	UI.AttachTooltip(button, {title, text}, "ANCHOR_TOP")
	if GameTooltip:IsOwned(button) then
		UI.ShowTooltip(button, title, text, "ANCHOR_TOP")
	end
end

-- The portrait between the medallion and the title opens the character menu: it sits on a
-- button that lights up under the mouse; the title starts after it.
local function CreateSelector(frame)
	local selector = CreateFrame("Button", nil, frame.titleBar)
	selector:SetSize(26, 26)
	selector:SetPoint("LEFT", frame.titleBar, "LEFT", frame.fuiTitleX - 3, 0)
	Skin.Box(selector, "ghost")
	local portrait = selector:CreateTexture(nil, "ARTWORK")
	portrait:SetSize(20, 20)
	portrait:SetPoint("CENTER", selector)
	frame.portrait = portrait
	frame.fuiTitle:SetPoint("LEFT", selector, "RIGHT", T.space.sm - 3, 0)
	selector.container = frame
	selector:SetScript("OnClick", OpenCharacterMenu)
	UI.Interactive(selector)
	UI.AttachTooltip(selector, L.CHARACTERS, "ANCHOR_TOP")
	return selector
end

local function CreateContainer(kind)
	local name = kind == "bank" and "ForeverHubBank" or "ForeverHubInventory"
	local frame = UI.Window({name = name, store = settings.positions,
		medallion = kind == "bank" and "Media/Bags/bag_bank" or "Media/Bags/bag_backpack",
		point = kind == "bank" and {"TOPLEFT", 40, -110} or {"BOTTOMRIGHT", -70, 110}})
	Mixin(frame, Container)

	frame.kind = kind
	frame.holders, frame.byBag, frame.buttons, frame.titles, frame.content = {}, {}, {}, {}, {}
	frame:SetScale(settings.itemScale)

	frame.Content = CreateFrame("Frame", nil, frame)
	frame.Content:SetSize(1, 1)
	frame.Content:SetPoint("TOPLEFT", PADDING, -HEADER)

	-- title bar: the character selector on the portrait; the title runs up to the close button
	frame.Selector = CreateSelector(frame)
	frame.fuiTitle:SetPoint("RIGHT", frame.fuiClose, "LEFT", -T.space.sm, 0)

	-- toolbar, from the right: bag bar, sort, (deposit), options; the search box takes the rest
	local top = frame.contentTop
	local bagToggle = ToolButton(frame, "bags", L.BAGS_TOGGLE, function()
		settings.showBagBar[kind] = not settings.showBagBar[kind]
		frame:Layout()
	end)
	bagToggle:SetPoint("TOPRIGHT", -PADDING, top)

	-- this window's view: by type or by bag (settings.byType, also on the options page)
	frame.ViewButton = ToolButton(frame, "bytype", nil, function()
		settings.byType[kind] = not settings.byType[kind]
		frame:Layout()
	end)
	frame.ViewButton:SetPoint("RIGHT", bagToggle, "LEFT", -T.space.xs, 0)
	frame:UpdateViewTip()

	frame.Sort = ToolButton(frame, "sort", L.SORT, function() Bags:Sort(kind) end)
	frame.Sort:SetPoint("RIGHT", frame.ViewButton, "LEFT", -T.space.xs, 0)

	if kind == "bank" then
		frame.Deposit = ToolButton(frame, "deposit", {L.DEPOSIT_REAGENTS, L.DEPOSIT_TIP},
			function() Bags:DepositReagents() end)
		frame.Deposit:SetPoint("RIGHT", frame.Sort, "LEFT", -T.space.xs, 0)
	end

	local options = ToolButton(frame, "options", L.OPEN_OPTIONS, function() ns:OpenOptions("bags") end)
	options:SetPoint("RIGHT", frame.Deposit or frame.Sort, "LEFT", -T.space.xs, 0)

	-- search: typing filters both windows; Escape clears it (and leaves the box)
	local search = UI.SearchBox(frame, {placeholder = L.SEARCH, onChange = function(text) Bags:SetSearch(text) end})
	search:SetHeight(TOOLBAR)
	search:SetPoint("TOPLEFT", PADDING, top)
	search:SetPoint("RIGHT", options, "LEFT", -T.space.sm, 0)
	search:SetScript("OnEscapePressed", function(self)
		self:SetValue("")
		self:ClearFocus()
	end)
	UI.AttachTooltip(search, {L.SEARCH, L.SEARCH_HELP}, "ANCHOR_TOP")
	frame.Search = search

	frame.BagBar = CreateFrame("Frame", nil, frame)
	frame.BagBar:SetSize(1, BAG_SIZE)
	frame.BagBar:SetPoint("TOPLEFT", PADDING, -HEADER)
	frame.BagBar.buttons = {}

	-- footer: a line, then its row
	local footer = CreateFrame("Frame", nil, frame)
	footer:SetPoint("BOTTOMLEFT")
	footer:SetPoint("BOTTOMRIGHT")
	footer:SetHeight(FOOTER_ROW)
	frame.Footer = footer
	local line = Skin.Line(frame, "line")
	line:SetPoint("BOTTOMLEFT", footer, "TOPLEFT", PADDING, 0)
	line:SetPoint("BOTTOMRIGHT", footer, "TOPRIGHT", -PADDING, 0)

	frame.Free = T.Text(footer, "SmallText", "ARTWORK")
	frame.Free:SetPoint("LEFT", PADDING, 0)

	if kind == "inventory" then
		-- sell junk: only shown at a merchant when there is something to sell
		local junk = ToolButton(footer, "junk", nil, function() ns.Merchant:SellJunk() end, FOOTER_TOOL)
		junk:SetPoint("LEFT", frame.Free, "RIGHT", T.space.sm, 0)
		-- (hooked: the button's own hover look runs on these too)
		junk:HookScript("OnEnter", JunkOnEnter)
		junk:HookScript("OnLeave", GameTooltip_Hide)
		junk.Value = T.Text(junk, "SmallText", "ARTWORK")
		junk.Value:SetPoint("LEFT", junk, "RIGHT", T.space.xs, 0)
		junk:Hide()
		frame.Junk = junk

		local money = CreateFrame("Button", nil, footer)
		money:SetSize(120, 20)
		money:SetPoint("RIGHT", -PADDING, 0)
		money:SetScript("OnEnter", MoneyOnEnter)
		money:SetScript("OnLeave", GameTooltip_Hide)
		money:RegisterForClicks("RightButtonUp")
		money:SetScript("OnClick", OpenCurrencyMenu)
		money.container = frame
		frame.Money = T.Text(money, "Body", "ARTWORK")
		frame.Money:SetPoint("RIGHT")
		frame.Money:SetJustifyH("RIGHT")

		-- currencies marked "Show on backpack", left of the money
		frame.Currencies = CreateFrame("Frame", nil, footer)
		frame.Currencies:SetSize(1, 20)
		frame.Currencies:SetPoint("RIGHT", frame.Money, "LEFT", -CURRENCY_GAP, 0)
		frame.Currencies.buttons = {}
	else
		frame.BlizzardBank = ToolButton(footer, "bank", {BANK or L.BANK, L.USE_BLIZZARD_BANK}, function()
			Bags:UseBlizzardBank()
		end, FOOTER_TOOL)
		frame.BlizzardBank:SetPoint("RIGHT", -PADDING, 0)
	end

	-- (replaces the window's own open/close sounds with the backpack's)
	frame:SetScript("OnShow", function(self)
		self:Refresh()
		PlaySound(SOUNDKIT.IG_BACKPACK_OPEN)
	end)
	frame:SetScript("OnHide", function(self)
		self:StopMovingOrSizing()
		PlaySound(SOUNDKIT.IG_BACKPACK_CLOSE)
		self.Search:ClearFocus()
		self.showKeyring, self.keyringOpen = nil, nil -- (the key ring button's, and the key ring folds
		-- again: only while the window stays open)
		local hadOwner = self.owner
		self.owner = nil
		if hadOwner then
			self.signature = nil
		end
		if Bags.OnFrameHidden then
			Bags:OnFrameHidden(kind)
		end
	end)

	Bags.frames[kind] = frame
	return frame
end


--[[ Public API ]]--

function Bags:GetFrame(kind, create)
	return self.frames[kind] or (create and CreateContainer(kind))
end

function Bags:Show(kind)
	self:GetFrame(kind, true):Show()
end

function Bags:Hide(kind)
	local frame = self.frames[kind]
	if frame then
		frame:Hide()
	end
end

function Bags:Toggle(kind)
	local frame = self:GetFrame(kind, true)
	frame:SetShown(not frame:IsShown())
end

-- The inventory window with the key ring in it, unfolded (shown even when hidden in its bag bar,
-- while the window stays open) and in focus for seconds: the HUD's key ring button
-- (Blizzard/BagBar.lua).
-- False when this character has no key ring to show.
function Bags:ShowKeyring(seconds)
	if not Data:AddKeyring() then return false end
	local frame = self:GetFrame("inventory", true)
	if not frame:IsShown() then self:ShowDetached() end
	frame.showKeyring, frame.keyringOpen = true, true
	frame.focusBag = KEYRING_CONTAINER
	if frame:GetSignature() ~= frame.signature then
		frame:Layout() -- (the key ring's slots laid out: they may not have been)
	else
		frame:UpdateMatches()
	end
	C_Timer.After(seconds or 3, function()
		if frame.focusBag == KEYRING_CONTAINER then
			frame.focusBag = nil
			if frame:IsShown() then frame:UpdateMatches() end
		end
	end)
	return true
end

function Bags:IsShown(kind)
	local frame = self.frames[kind]
	return frame and frame:IsShown()
end

function Bags:SetSearch(text)
	if text == self.searchText then return end
	self.searchText = text
	for _, frame in pairs(self.frames) do
		if frame.Search:GetText() ~= text then
			frame.Search:SetValue(text, true)
		end
	end
	ns:Defer("bags-search", function()
		for _, frame in pairs(Bags.frames) do
			if frame:IsShown() then
				frame:UpdateMatches() -- (only what matches: the items stay as drawn)
			end
		end
	end)
end

function Bags:Sort(kind)
	if kind == "inventory" then
		if not C_Container.SortBags then return end
		C_Container.SortBags()
	elseif C_Container.SortBankBags then
		C_Container.SortBankBags()
	elseif C_Container.SortBank then
		C_Container.SortBank(Enum.BankType and Enum.BankType.Character or 0)
	else
		return
	end
	PlaySound(SOUNDKIT.UI_BAG_SORTING_01 or SOUNDKIT.IG_BACKPACK_OPEN)
end

--[[ Reagent deposit ]]--

local GetItemInfo = C_Item and C_Item.GetItemInfo or GetItemInfo
local GetItemInfoInstant = C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant
local ItemClass = Enum.ItemClass or {}
local REAGENT_CLASSES = {[ItemClass.Tradegoods or 7] = true, [ItemClass.Reagent or 5] = true}
local DEPOSIT_BATCH, DEPOSIT_DELAY = 8, 0.2
local depositing

-- Trade goods, reagents and anything flagged as a crafting reagent; never junk.
local function IsReagent(info)
	if not info or not info.itemID or info.isLocked or info.quality == 0 then return false end
	local classID = select(6, GetItemInfoInstant(info.itemID))
	if REAGENT_CLASSES[classID] then return true end
	return select(17, GetItemInfo(info.itemID)) == true
end

function Bags:DepositReagents()
	if depositing or not Data.atBank then return end
	local slots = {}
	for _, bag in ipairs(Data.inventoryBags) do
		if bag ~= KEYRING_CONTAINER then
			for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
				if IsReagent(C_Container.GetContainerItemInfo(bag, slot)) then
					slots[#slots + 1] = {bag, slot}
				end
			end
		end
	end
	if #slots == 0 then
		return ns:Print(L.DEPOSIT_NONE)
	end

	depositing = true
	local bankType = Enum.BankType and Enum.BankType.Character
	local index = 1
	local function Step()
		-- with the bank closed, "using" an item would use it for real
		if not Data.atBank then
			depositing = false
			return
		end
		-- (no item use in a fight: the rest goes on after it, if the bank is still open)
		if F:InCombat() then
			F:RunOutOfCombat("bags-deposit", Step)
			return
		end
		for _ = 1, DEPOSIT_BATCH do
			local entry = slots[index]
			if not entry then
				depositing = false
				ns:Print(ns:Plural("DEPOSITED", #slots))
				return
			end
			if IsReagent(C_Container.GetContainerItemInfo(entry[1], entry[2])) then
				C_Container.UseContainerItem(entry[1], entry[2], nil, bankType)
			end
			index = index + 1
		end
		C_Timer.After(DEPOSIT_DELAY, Step)
	end
	Step()
end


-- Refreshes item contents and footers (junk marks, merchant state) without a relayout.
function Bags:UpdateItems()
	for _, frame in pairs(self.frames) do
		if frame:IsShown() then frame:UpdateAll() end
	end
end

-- Called by the options panel after a layout setting changed.
function Bags:ApplySettings()
	for _, frame in pairs(self.frames) do
		frame:SetScale(settings.itemScale)
		frame.signature = nil
		if frame:IsShown() then
			frame:Refresh()
		else
			MarkStale(frame, "layout")
		end
	end
end


--[[ Data events ]]--

local function ForShown(method, ...)
	for _, frame in pairs(Bags.frames) do
		if frame:IsShown() then frame[method](frame, ...) end
	end
end

-- Item data that arrived this frame: only the slots of those items are redrawn.
local infoArrived = {}
local function FlushItemInfo()
	local inBags = false
	for itemID in pairs(infoArrived) do
		if Data:HasItem(itemID) then
			inBags = true
			break
		end
	end
	for _, frame in pairs(Bags.frames) do
		if frame:IsShown() then
			if inBags or not frame.layoutLive then
				frame:UpdateItems(infoArrived)
			end
		elseif inBags then
			MarkStale(frame, "all")
		end
	end
	wipe(infoArrived)
end

-- A quest taken, advanced or handed in changes only the quest marks (an item that starts a quest
-- stops showing the "!" once taken): the slots drawn with one are redrawn (a closed window: their
-- bags, by its preparation); without the marks (settings.questIcon) nothing is.
local questBags = {}
local function QuestsChanged()
	if not settings.questIcon then return end
	for _, frame in pairs(Bags.frames) do
		if frame.layoutLive then
			local shown = frame:IsShown()
			wipe(questBags)
			for bag, slots in pairs(frame.byBag) do
				for slot, button in pairs(slots) do
					if Item:HasQuestMark(button) then
						if shown then
							frame:UpdateSlot(bag, slot)
						else
							questBags[bag] = true
						end
					end
				end
			end
			if next(questBags) then MarkStale(frame, nil, questBags) end
		end
	end
end

local function OnData(event, a, b)
	if event == "BAGS_CHANGED" then
		-- (a hidden window is brought up to date when shown; the inventory before, see MarkStale)
		for _, frame in pairs(Bags.frames) do
			if not frame:IsShown() then
				if frame:GetSignature() ~= frame.signature then
					MarkStale(frame, "layout")
				elseif frame.layoutLive and frame:IsByType() and frame:ContentChanged(a) then
					frame.signature = nil -- (laid out again when shown)
					MarkStale(frame, "layout")
				else
					MarkStale(frame, nil, a)
				end
			elseif frame:IsShown() then
				if frame:GetSignature() ~= frame.signature then
					frame:Layout()
				elseif frame.layoutLive then
					-- only the slots that changed (a hunter's ammo stack, one loot...)
					for bag, slots in pairs(a) do
						if slots == true then
							frame:UpdateBag(bag)
						else
							for slot in pairs(slots) do
								frame:UpdateSlot(bag, slot)
							end
						end
					end
					frame:UpdateTitles()
					frame:UpdateFooter()
					if frame:IsByType() and frame:ContentChanged(a) then
						frame:RelayoutLater()
					end
				end
			end
		end
	elseif event == "SLOT_CHANGED" then
		for _, frame in pairs(Bags.frames) do
			if frame:IsShown() and frame.layoutLive then
				frame:UpdateSlot(a, b)
			end
		end
	elseif event == "COOLDOWNS" then
		ForShown("UpdateCooldowns")
		for _, frame in pairs(Bags.frames) do MarkStale(frame, "cooldowns") end
	elseif event == "ITEM_INFO" then
		infoArrived[a] = true
		ns:Defer("bags-iteminfo", FlushItemInfo)
	elseif event == "QUESTS" then
		ns:Defer("bags-quests", QuestsChanged)
	elseif event == "MONEY" or event == "CURRENCY" then
		ForShown("UpdateFooter")
	elseif event == "BANK_OPENED" or event == "BANK_CLOSED" then
		local bank = Bags.frames.bank
		if bank and bank:IsShown() then
			bank:Refresh() -- switches between live and offline view
		end
		if event == "BANK_OPENED" and not InCombatLockdown() then
			local slots = 0
			for _, bag in ipairs(Data:GetBankBags()) do
				slots = slots + (Data.live[bag] and Data.live[bag].size or 0)
			end
			Item:Prewarm(slots + #Bags.frames.inventory.buttons + 16)
		end
	end
end

function Bags:OnLogin()
	if not Data.active then return end
	settings = ns.db.bags
	Data:RegisterListener(OnData)

	-- create the inventory and its buttons now, out of combat, so the first open is instant
	local slots = 0
	for _, bag in ipairs(Data.inventoryBags) do
		slots = slots + (Data.live[bag] and Data.live[bag].size or 0)
	end
	Item:Prewarm(slots + 16)
	-- (and laid out while closed, a moment after login: the first open only shows it)
	local inventory = self:GetFrame("inventory", true)
	C_Timer.After(2, function() MarkStale(inventory, "layout") end)

	-- what the character can use changes with level, skills and spells
	local function UsabilityChanged()
		Item:ResetUsability()
		ns:Defer("bags-usability", function() Bags:UpdateItems() end)
		for _, frame in pairs(Bags.frames) do MarkStale(frame, "all") end
	end
	for _, event in ipairs({"PLAYER_LEVEL_UP", "SKILL_LINES_CHANGED", "LEARNED_SPELL_IN_TAB"}) do
		ns:RegisterEvent(event, UsabilityChanged) -- (an event this client lacks is skipped quietly)
	end

	-- a bought bank tab: new slots and maybe no more tabs to buy
	ns:RegisterEvent("BANK_TABS_CHANGED", function()
		ns:Defer("bags-banktabs", function()
			local bank = Bags.frames.bank
			if bank and bank:IsShown() then
				bank:Refresh()
			end
		end)
	end)

	ns:RegisterCommand("bags", function()
		if Bags:IsShown("inventory") then Bags:Hide("inventory") else Bags:ShowDetached() end
	end, L.CMD_BAGS)
	ns:RegisterCommand("bank", function() Bags:Toggle("bank") end, L.CMD_BANK)
	ns:RegisterCommand("deposit", function() Bags:DepositReagents() end, L.CMD_DEPOSIT)
	ns:RegisterCommand("bagtypes", function()
		-- lists what the client reports for each bag, to tune type detection
		local frame = Bags:GetFrame("inventory", true)
		local char = frame:GetCharacter()
		for _, bag in ipairs(Data.inventoryBags) do
			local data = char.bags[bag]
			if data then
				local bagType = frame:GetBagType(bag)
				print(("  %d: %s  family=%s  %s"):format(bag, data.link or (bag == 0 and BACKPACK_TOOLTIP or "-"), tostring(data.family or 0),
					bagType and (L["BAGTYPE_" .. bagType.key] or bagType.key) or L.BAGTYPE_normal))
			end
		end
	end, L.CMD_BAGTYPES)
	self.active = true
end
