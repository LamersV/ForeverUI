--[[
	ForeverUI - Dialogue: the quest pages (accept, progress, complete)

	QUEST_DETAIL      the quest offered: the NPC's words, objectives and rewards; Accept / Decline
	QUEST_PROGRESS    turning in: one "Turn-in" section with a card per item / currency asked for
	                  (have / need and a bar), the money asked and what else the log still lacks;
	                  Continue, locked with what is missing while it isn't done / Cancel
	QUEST_COMPLETE    the rewards, a choice among them (click, 1-9, Tab) with the best sell price
	                  and the best upgrade marked; Complete / Cancel
	QUEST_ITEM_UPDATE the item data arrived: the page is built again, the chosen reward kept

	The header: the quest's state icon (or its dungeon / raid / PvP icon) in a box, the window's
	stripe and the box in the colour of its kind, one only, by priority: new to Forever >
	legendary > raid > dungeon > PvP > elite / group (an ordinary quest has none).

	The rewards are read the way the game's QuestInfo_ShowRewards (Blizzard_UIPanels_Game,
	Mainline/QuestInfo.lua) reads them on this client: GetQuestItemInfo / GetQuestItemInfoLootType
	for items, C_QuestInfoSystem for currencies and spells, GetReward* for the rest. Reputation:
	the quest offer only tells the major factions' (C_QuestOffer, renown); the log's
	GetQuestLogRewardFactionInfo is for a quest already taken, not for this window.
--]]

local _, F = ...
local T = F.Theme
local Skin = T.Skin
local Kit = F.SkinKit
local UI = F.UI
local L = F.L
local D = F.Dialogue

F.AddStrings({
	DLG_QUEST_TAG_NEW = "New",
	DLG_QUEST_TAG_NEW_TIP = "A quest new to WoW Forever: it isn't in the original game.",
	DLG_QUEST_LEVEL = "Level %d · %s",
	DLG_QUEST_LEVEL_TIP = "The quest's level and how hard it is for yours. Very hard: far above you; hard; normal: right for you; easy; trivial: little experience.",
	DLG_QUEST_DIFF_TRIVIAL = "Trivial",
	DLG_QUEST_DIFF_EASY = "Easy",
	DLG_QUEST_DIFF_NORMAL = "Normal",
	DLG_QUEST_DIFF_HARD = "Hard",
	DLG_QUEST_DIFF_VERYHARD = "Very hard",
	DLG_QUEST_TAG_DUNGEON = "Dungeon",
	DLG_QUEST_TAG_RAID = "Raid",
	DLG_QUEST_TAG_HEROIC = "Heroic",
	DLG_QUEST_TAG_PVP = "PvP",
	DLG_QUEST_TAG_PVP_TIP = "Player versus player: accepting it may flag you for PvP.",
	DLG_QUEST_TAG_LEGENDARY = "Legendary",
	DLG_QUEST_TAG_ELITE = "Elite",
	DLG_QUEST_TAG_ELITE_TIP = "Elite enemies: harder than usual, bring help.",
	DLG_QUEST_TAG_GROUP = "Group (%d)",
	DLG_QUEST_TAG_GROUP_ANY = "Group",
	DLG_QUEST_TAG_DAILY = "Daily",
	DLG_QUEST_TAG_WEEKLY = "Weekly",
	DLG_QUEST_TAG_ACCEPTED = "Already accepted",
	DLG_QUEST_TAG_PROGRESS = "In progress",
	DLG_QUEST_OK = "OK",
	DLG_QUEST_REWARDS = "Rewards",
	DLG_QUEST_CHOOSE_ONE = "Choose one:",
	DLG_QUEST_RECEIVE = "You will receive:",
	DLG_QUEST_ALSO = "You will also receive:",
	DLG_QUEST_XP = "%s XP",
	DLG_QUEST_HONOR = "%s honor",
	DLG_QUEST_TITLE = "Title: %s",
	DLG_QUEST_SPELLS = "You will learn:",
	DLG_QUEST_NOT_DONE = "The objectives aren't done yet",
	DLG_QUEST_CHOOSE_TIP = "Choose a reward first: click it or press its number (Tab goes to the next one).",
	DLG_QUEST_LOCK_TIP = "This costs %s: the button waits a moment so a key press doesn't pay by accident.",
	DLG_QUEST_PAY = "Pay %s and complete",
	DLG_QUEST_PAY_TIP = "This costs %s: the first click (or Space) asks, the second one pays.",
	DLG_QUEST_BEST_VALUE = "Highest sell price among the choices",
	DLG_QUEST_BEST_UPGRADE = "Best upgrade among the choices",
	DLG_SEC_TURNIN = "Turn-in",
	DLG_MISSING = "Missing %s",
	DLG_SWAP_REWARD = "switch reward",
}, {
	DLG_QUEST_TAG_NEW = "Nova",
	DLG_QUEST_TAG_NEW_TIP = "Uma missão nova do WoW Forever: não existe no jogo original.",
	DLG_QUEST_LEVEL = "Nível %d · %s",
	DLG_QUEST_LEVEL_TIP = "O nível da missão e quão difícil ela é para o seu. Muito difícil: bem acima do seu; difícil; normal: adequada; fácil; trivial: pouca experiência.",
	DLG_QUEST_DIFF_TRIVIAL = "Trivial",
	DLG_QUEST_DIFF_EASY = "Fácil",
	DLG_QUEST_DIFF_NORMAL = "Normal",
	DLG_QUEST_DIFF_HARD = "Difícil",
	DLG_QUEST_DIFF_VERYHARD = "Muito difícil",
	DLG_QUEST_TAG_DUNGEON = "Masmorra",
	DLG_QUEST_TAG_RAID = "Raide",
	DLG_QUEST_TAG_HEROIC = "Heroica",
	DLG_QUEST_TAG_PVP = "JxJ",
	DLG_QUEST_TAG_PVP_TIP = "Jogador contra jogador: aceitá-la pode ativar o seu JxJ.",
	DLG_QUEST_TAG_LEGENDARY = "Lendária",
	DLG_QUEST_TAG_ELITE = "Elite",
	DLG_QUEST_TAG_ELITE_TIP = "Inimigos de elite: mais difíceis que o normal, leve ajuda.",
	DLG_QUEST_TAG_GROUP = "Grupo (%d)",
	DLG_QUEST_TAG_GROUP_ANY = "Grupo",
	DLG_QUEST_TAG_DAILY = "Diária",
	DLG_QUEST_TAG_WEEKLY = "Semanal",
	DLG_QUEST_TAG_ACCEPTED = "Já aceita",
	DLG_QUEST_TAG_PROGRESS = "Em andamento",
	DLG_QUEST_OK = "OK",
	DLG_QUEST_REWARDS = "Recompensas",
	DLG_QUEST_CHOOSE_ONE = "Escolha uma:",
	DLG_QUEST_RECEIVE = "Você receberá:",
	DLG_QUEST_ALSO = "Você também receberá:",
	DLG_QUEST_XP = "%s XP",
	DLG_QUEST_HONOR = "%s de honra",
	DLG_QUEST_TITLE = "Título: %s",
	DLG_QUEST_SPELLS = "Você aprenderá:",
	DLG_QUEST_NOT_DONE = "Os objetivos ainda não foram cumpridos",
	DLG_QUEST_CHOOSE_TIP = "Escolha uma recompensa antes: clique nela ou aperte o número dela (Tab passa para a próxima).",
	DLG_QUEST_LOCK_TIP = "Isto custa %s: o botão espera um instante para uma tecla não pagar sem querer.",
	DLG_QUEST_PAY = "Pagar %s e concluir",
	DLG_QUEST_PAY_TIP = "Isto custa %s: o primeiro clique (ou Espaço) pergunta, o segundo paga.",
	DLG_QUEST_BEST_VALUE = "Maior preço de venda entre as escolhas",
	DLG_QUEST_BEST_UPGRADE = "Melhor melhoria entre as escolhas",
	DLG_SEC_TURNIN = "Entrega",
	DLG_MISSING = "Faltam %s",
	DLG_SWAP_REWARD = "trocar recompensa",
})

local GetItemInfo = C_Item and C_Item.GetItemInfo or GetItemInfo
local GetItemInfoInstant = C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant
local GetItemCount = C_Item and C_Item.GetItemCount or GetItemCount

local CELL_H = 54   -- a reward card: 7 + icon + 7
local CELL_ICON = 40
local CELL_GAP = 8
local NEED_H = 60   -- a turn-in card: 9 + icon + 9
local NEED_ICON = 42
local COIN_H = 18
local XP_HEX = "|cffc9a0ff" -- experience: a soft purple
local PINS = F.media .. "Map\\Media\\Pins\\"
local QUEST_TAG = (Enum and Enum.QuestTag) or {}
local ITEM_CLASS = (Enum and Enum.ItemClass) or {}
local WEAPON, ARMOR = ITEM_CLASS.Weapon or 2, ITEM_CLASS.Armor or 4

-- the page shown: {kind, questID, startItem, choice, choices = {buttons}, lockUntil}
local page

-- a global of this client that may be missing (one not seen in its source: called only if there)
local function Optional(name, ...)
	local fn = _G[name]
	if type(fn) == "function" then return fn(...) end
end

local function Num(value)
	return tonumber(value) or 0
end


--[[ Header ]]--

-- the quest's level against the player's (D.Difficulty: as the gossip list colours it)
local function LevelTag(questID)
	local level = C_QuestLog.GetQuestDifficultyLevel and Num(C_QuestLog.GetQuestDifficultyLevel(questID))
	if not level or level <= 0 then return end
	local band = D.Difficulty(level, questID)
	local word = L["DLG_QUEST_DIFF_" .. band:upper()]
	return {text = L.DLG_QUEST_LEVEL:format(level, word), color = band, tip = L.DLG_QUEST_LEVEL_TIP}
end

-- the chips under the title and the quest's kind (the stripe's colour, nil for an ordinary quest)
local KIND_ORDER = {"new", "legendary", "raid", "dungeon", "pvp", "elite"}

local function Tags(questID, kind, completable)
	local tags, seen, kinds = {}, {}, {}
	local function add(key, text, color, tip, icon)
		if seen[key] or not text then return end
		seen[key] = true
		tags[#tags + 1] = {text = text, color = color, icon = icon, tip = tip}
	end
	local valid = questID and questID > 0

	if valid and questID > D.FOREVER_FIRST_QUEST and D.db().dialogueForeverIcon then
		kinds.new = true
		add("new", L.DLG_QUEST_TAG_NEW, "new", L.DLG_QUEST_TAG_NEW_TIP, D.media .. "tag_new")
	end
	if valid then
		local level = LevelTag(questID)
		if level then
			seen.level = true
			tags[#tags + 1] = level
		end
	end

	-- the quest's tag (dungeon, raid, heroic, PvP, legendary, group) and elite flag
	local info = valid and C_QuestLog.GetQuestTagInfo and C_QuestLog.GetQuestTagInfo(questID)
	local groupTag = false
	if info then
		local id, tip = info.tagID, info.tagName
		if id == QUEST_TAG.Dungeon then
			kinds.dungeon = true
			add("dungeon", L.DLG_QUEST_TAG_DUNGEON, "dungeon", tip)
		elseif id == QUEST_TAG.Raid or id == QUEST_TAG.Raid10 or id == QUEST_TAG.Raid25 then
			kinds.raid = true
			add("raid", L.DLG_QUEST_TAG_RAID, "raid", tip)
		elseif id == QUEST_TAG.Heroic then
			kinds.dungeon = true
			add("heroic", L.DLG_QUEST_TAG_HEROIC, "dungeon", tip)
		elseif id == QUEST_TAG.PvP then
			kinds.pvp = true
			add("pvp", L.DLG_QUEST_TAG_PVP, "pvp", L.DLG_QUEST_TAG_PVP_TIP)
		elseif id == QUEST_TAG.Legendary then
			kinds.legendary = true
			add("legendary", L.DLG_QUEST_TAG_LEGENDARY, "legendary", tip)
		elseif id == QUEST_TAG.Group then
			groupTag = true
		end
		if info.isElite then
			kinds.elite = true
			add("elite", L.DLG_QUEST_TAG_ELITE, "elite", L.DLG_QUEST_TAG_ELITE_TIP)
		end
	end

	local size = Num(GetSuggestedGroupSize())
	if size > 0 then
		kinds.elite = true
		add("group", L.DLG_QUEST_TAG_GROUP:format(size), "text",
			QUEST_SUGGESTED_GROUP_NUM and QUEST_SUGGESTED_GROUP_NUM:format(size))
	elseif groupTag then
		kinds.elite = true
		add("group", L.DLG_QUEST_TAG_GROUP_ANY, "text", info.tagName)
	end
	if QuestFlagsPVP() then
		kinds.pvp = true
		add("pvp", L.DLG_QUEST_TAG_PVP, "pvp", L.DLG_QUEST_TAG_PVP_TIP)
	end
	local daily = Optional("QuestIsDaily")
	if daily then
		add("daily", L.DLG_QUEST_TAG_DAILY, "accent")
	elseif Optional("QuestIsWeekly") then
		add("weekly", L.DLG_QUEST_TAG_WEEKLY, "accent")
	end
	if kind == "detail" and (QuestGetAutoAccept() or (valid and C_QuestLog.IsOnQuest(questID))) then
		add("accepted", L.DLG_QUEST_TAG_ACCEPTED, "textMuted")
	elseif kind == "progress" and not completable then
		add("progress", L.DLG_QUEST_TAG_PROGRESS, "progress")
	end

	for _, key in ipairs(KIND_ORDER) do
		if kinds[key] then return tags, key, daily end
	end
	return tags, nil, daily
end

-- the header's icon: the kind's own (dungeon, raid, PvP) or the quest's state (! ? and a grey ?)
local KIND_ICON = {raid = PINS .. "raid", dungeon = PINS .. "dungeon", pvp = D.media .. "tag_pvp"}

local function StateIcon(kind, daily)
	if kind == "detail" then
		return PINS .. (daily and "quest_daily_available" or "quest_available")
	elseif kind == "progress" then
		return PINS .. "quest_turnin_incomplete"
	end
	return PINS .. (daily and "quest_daily_turnin" or "quest_turnin")
end

-- icon: a texture in place of the kind's / state's (the item that started the quest)
local function Header(kind, icon, completable)
	local tags, questKind, daily = Tags(page.questID, kind, completable)
	D.SetStripe(questKind)
	D.SetHeader({
		title = GetTitleText() or "",
		icon = icon or KIND_ICON[questKind] or StateIcon(kind, daily),
		iconColor = questKind,
		tags = tags,
	})
end


--[[ Reward cards ]]--

local function QualityRGB(quality)
	if type(quality) == "number" and quality >= 0 then
		if C_Item and C_Item.GetItemQualityColor then
			local r, g, b = C_Item.GetItemQualityColor(quality)
			if r then return r, g, b end
		end
		local color = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
		if color then return color.r, color.g, color.b end
	end
	return T.RGBA("text")
end

-- an item's slot and type ("Shoulder · Mail", "Back", "One-Hand · Sword"), from the instant
-- data (no cache needed); nil for what isn't worn
local function ItemKind(item)
	if not (item and GetItemInfoInstant) then return end
	local _, _, subType, equipLoc, _, classID, subClassID = GetItemInfoInstant(item)
	local slot = equipLoc and equipLoc ~= "" and _G[equipLoc]
	if type(slot) ~= "string" or slot == "" then return end
	local armor = classID == ARMOR and subClassID and subClassID >= 1 and subClassID ~= 5
		and equipLoc ~= "INVTYPE_CLOAK"
	if (classID == WEAPON or armor) and type(subType) == "string" and subType ~= "" and subType ~= slot then
		return slot .. " · " .. subType
	end
	return slot
end

-- the marks over the card's top right edge, right to left: chosen, best upgrade, best price
local function LayoutBadges(button)
	local right = -6
	local function put(region, width)
		region:ClearAllPoints()
		region:SetPoint("TOPRIGHT", button, "TOPRIGHT", right, 7)
		region:Show()
		right = right - width - 4
	end
	button.check:Hide()
	button.upgrade:Hide()
	button.coin:Hide()
	if button.selected then put(button.check, 15) end
	if button.upText then
		button.upgrade.text:SetText(button.upText)
		local width = math.ceil(button.upgrade.text:GetUnboundedStringWidth()) + 10
		button.upgrade:SetWidth(width)
		put(button.upgrade, width)
	end
	if button.best then put(button.coin, 14) end
end

-- the card's own box: chosen (accent), under the mouse (gold rim) or at rest
local function PaintItem(button)
	if button.selected then
		button.fuiFill:SetVertexColor(T.RGBA("accentSoft", button.hover and 0.26 or nil))
		button.fuiRim:SetVertexColor(T.RGBA("accent"))
	elseif button.hover then
		button.fuiFill:SetVertexColor(T.RGBA("hover"))
		button.fuiRim:SetVertexColor(T.RGBA("rimStrong"))
	else
		button.fuiFill:SetVertexColor(T.RGBA("surface"))
		button.fuiRim:SetVertexColor(T.RGBA("edge"))
	end
	LayoutBadges(button)
end

local function ItemTooltip(button)
	GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
	if button.objectType == "item" then
		GameTooltip:SetQuestItem(button.questType, button.questIndex)
		if GameTooltip_ShowCompareItem then GameTooltip_ShowCompareItem(GameTooltip) end
	elseif button.objectType == "currency" then
		GameTooltip:SetQuestCurrency(button.questType, button.questIndex)
	end
	if button.best then GameTooltip:AddLine(L.DLG_QUEST_BEST_VALUE, T.RGBA("gold")) end
	if button.upText then GameTooltip:AddLine(L.DLG_QUEST_BEST_UPGRADE, T.RGBA("success")) end
	GameTooltip:Show()
	if CursorUpdate then CursorUpdate(button) end
end

local function IconBox(parent, size, inset)
	local box = CreateFrame("Frame", nil, parent)
	box:SetSize(size, size)
	Skin.Box(box, "card")
	local icon = box:CreateTexture(nil, "ARTWORK")
	icon:SetPoint("TOPLEFT", inset, -inset)
	icon:SetPoint("BOTTOMRIGHT", -inset, inset)
	icon:SetTexCoord(Kit.CROP, 1 - Kit.CROP, Kit.CROP, 1 - Kit.CROP)
	box.icon = icon
	local count = box:CreateFontString(nil, "OVERLAY")
	T.IconText(count, 12)
	count:SetPoint("BOTTOMRIGHT", -2, 2)
	box.count = count
	return box
end

local function CreateItem(parent)
	local button = CreateFrame("Button", nil, parent)
	button:SetHeight(CELL_H)
	Skin.Box(button, "card")

	local box = IconBox(button, CELL_ICON, 1)
	box:SetPoint("LEFT", 6, 0)
	button.box, button.icon, button.count = box, box.icon, box.count

	local name = T.Text(button, "Body")
	name:SetWordWrap(true)
	name:SetMaxLines(2)
	name:SetJustifyH("LEFT")
	button.name = name
	local sub = T.Text(button, "Small")
	sub:SetJustifyH("LEFT")
	sub:SetPoint("TOPLEFT", name, "BOTTOMLEFT", 0, -2)
	button.sub = sub

	-- the number of a choice (its key)
	local key = T.Text(button, "Small")
	key:SetPoint("BOTTOMRIGHT", -6, 5)
	key:SetTextColor(T.RGBA("textDisabled"))
	button.key = key

	-- the marks, above the cards around (they stand over the card's top edge)
	local marks = CreateFrame("Frame", nil, button)
	marks:SetAllPoints()
	marks:SetFrameLevel(button:GetFrameLevel() + 4)
	-- chosen: a 15 px round cyan badge with a dark tick (the disc art fills 26 of its 32 px)
	local check = CreateFrame("Frame", nil, marks)
	check:SetSize(15, 15)
	local disc = check:CreateTexture(nil, "ARTWORK")
	disc:SetSize(15 * 32 / 26, 15 * 32 / 26)
	disc:SetPoint("CENTER")
	disc:SetTexture(T.Texture("dot"))
	disc:SetVertexColor(T.RGBA("accent"))
	local tick = check:CreateTexture(nil, "OVERLAY")
	tick:SetSize(10, 10)
	tick:SetPoint("CENTER")
	tick:SetTexture(T.Texture("check"))
	tick:SetVertexColor(T.RGBA("textOnAccent"))
	button.check = check

	local upgrade = CreateFrame("Frame", nil, marks)
	upgrade:SetHeight(14)
	local fill = upgrade:CreateTexture(nil, "ARTWORK")
	fill:SetAllPoints()
	fill:SetColorTexture(T.RGBA("success"))
	upgrade.text = T.Text(upgrade, "Number")
	upgrade.text:SetPoint("CENTER", 0, 0)
	upgrade.text:SetTextColor(T.RGBA("textOnAccent"))
	upgrade.text:SetShadowOffset(0, 0)
	button.upgrade = upgrade

	local coin = marks:CreateTexture(nil, "OVERLAY")
	coin:SetTexture("Interface\\MoneyFrame\\UI-GoldIcon")
	coin:SetSize(14, 14)
	button.coin = coin

	button:SetScript("OnEnter", function(self)
		self.hover = true
		PaintItem(self)
		ItemTooltip(self)
	end)
	button:SetScript("OnLeave", function(self)
		self.hover = nil
		PaintItem(self)
		GameTooltip:Hide()
		if ResetCursor then ResetCursor() end
	end)
	button:SetScript("OnClick", function(self)
		if IsModifiedClick() and self.objectType == "item" then
			HandleModifiedItemClick(GetQuestItemLink(self.questType, self.questIndex))
		elseif self.onSelect then
			self.onSelect()
		end
	end)
	return button
end
D.Pool("questItem", CreateItem)

local function CardWidth()
	return math.floor((D.Width() - CELL_GAP) / 2)
end

-- a pooled reward card: opts = {questType, index, objectType, name, texture, count, quality,
-- usable, sub (slot · type), number (the choice's key), onSelect}
local function ItemButton(opts)
	local button = D.Get("questItem")
	button.questType, button.questIndex, button.objectType = opts.questType, opts.index, opts.objectType
	button.onSelect, button.selected, button.hover = opts.onSelect, nil, nil
	button.best, button.upText = nil, nil
	button.icon:SetTexture(opts.texture or "Interface\\Icons\\INV_Misc_QuestionMark")
	if opts.usable == false then
		button.icon:SetVertexColor(0.9, 0, 0)
	else
		button.icon:SetVertexColor(1, 1, 1)
	end
	local r, g, b = QualityRGB(opts.quality)
	button.box.fuiRim:SetVertexColor(r, g, b, 0.9)
	local count = Num(opts.count)
	button.count:SetText(count > 1 and BreakUpLargeNumbers(count) or "")
	button.key:SetText(opts.number or "")

	-- name and slot, as one block in the middle of the icon's height
	local width = CardWidth()
	button:SetWidth(width)
	local textW = width - 6 - CELL_ICON - 9 - (opts.number and 16 or 6)
	button.name:SetWidth(textW)
	button.sub:SetWidth(textW)
	button.name:SetText(opts.name or "")
	button.name:SetTextColor(r, g, b)
	button.sub:SetText(opts.sub or "")
	button.sub:SetShown(opts.sub ~= nil)
	local height = math.ceil(button.name:GetStringHeight()) + (opts.sub and 14 or 0)
	button.name:ClearAllPoints()
	button.name:SetPoint("TOPLEFT", button.box, "TOPRIGHT", 9, -math.floor((CELL_ICON - height) / 2))
	PaintItem(button)
	return button
end

-- cards two by two, the page's y moving one row at a time
local function Grid(buttons)
	local width = CardWidth()
	local rowY = D.Y()
	for k, button in ipairs(buttons) do
		if k % 2 == 1 then
			rowY = D.Y()
			D.Place(button, CELL_H)
		else
			button:ClearAllPoints()
			button:SetPoint("TOPLEFT", D.content, "TOPLEFT", width + CELL_GAP, -rowY)
		end
	end
end

local function QuestItem(questType, index, extra)
	local name, texture, count, quality, usable, itemID = GetQuestItemInfo(questType, index)
	local opts = {questType = questType, index = index, objectType = "item", name = name,
		texture = texture, count = count, quality = quality, usable = usable,
		sub = ItemKind(itemID or GetQuestItemLink(questType, index))}
	for k, v in pairs(extra or {}) do opts[k] = v end
	return ItemButton(opts)
end

-- a currency's look, through the game's container override (a currency shown as another)
local function CurrencyLook(info, amount)
	local name, texture, quality = info.name, info.texture, info.quality
	local util = _G.CurrencyContainerUtil
	if util and util.GetCurrencyContainerInfo then
		name, texture, amount, quality = util.GetCurrencyContainerInfo(info.currencyID, amount, name, texture, quality)
	end
	return name, texture, amount, quality
end

local function CurrencyButton(questType, index, info, amount, extra)
	local name, texture, count, quality = CurrencyLook(info, amount)
	local opts = {questType = questType, index = index, objectType = "currency", name = name,
		texture = texture, count = count, quality = quality}
	for k, v in pairs(extra or {}) do opts[k] = v end
	return ItemButton(opts)
end


--[[ Compact currencies: icon and amount, side by side ]]--

D.Pool("questCoin", function(parent)
	local frame = CreateFrame("Frame", nil, parent)
	frame:SetHeight(COIN_H)
	frame.icon = frame:CreateTexture(nil, "ARTWORK")
	frame.icon:SetSize(16, 16)
	frame.icon:SetPoint("LEFT")
	frame.icon:SetTexCoord(Kit.CROP, 1 - Kit.CROP, Kit.CROP, 1 - Kit.CROP)
	frame.text = T.Text(frame, "Number")
	frame.text:SetPoint("LEFT", frame.icon, "RIGHT", 4, 0)
	frame:EnableMouse(true)
	frame:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetQuestCurrency(self.questType, self.questIndex)
		GameTooltip:Show()
	end)
	frame:SetScript("OnLeave", function() GameTooltip:Hide() end)
	return frame
end)

local function CompactCurrencies(list)
	local room = D.Width()
	local top, x = D.Y(), 0
	for _, entry in ipairs(list) do
		local _, texture, amount = CurrencyLook(entry.info, entry.amount)
		local frame = D.Get("questCoin")
		frame.questType, frame.questIndex = entry.questType, entry.index
		frame.icon:SetTexture(texture)
		frame.text:SetText(BreakUpLargeNumbers(Num(amount)))
		local width = 20 + math.ceil(frame.text:GetUnboundedStringWidth())
		frame:SetWidth(width)
		if x > 0 and x + width > room then
			x, top = 0, top + COIN_H + 4
		end
		frame:SetPoint("TOPLEFT", D.content, "TOPLEFT", x, -top)
		x = x + width + T.space.md
	end
	D.Gap(top + COIN_H + T.space.sm - D.Y())
end


--[[ Spell rewards ]]--

D.Pool("questSpell", function(parent)
	local frame = CreateFrame("Frame", nil, parent)
	frame:SetHeight(28)
	Skin.Box(frame, "card")
	frame.icon = frame:CreateTexture(nil, "ARTWORK")
	frame.icon:SetSize(22, 22)
	frame.icon:SetPoint("LEFT", 3, 0)
	frame.icon:SetTexCoord(Kit.CROP, 1 - Kit.CROP, Kit.CROP, 1 - Kit.CROP)
	frame.text = T.Text(frame, "Body")
	frame.text:SetPoint("LEFT", frame.icon, "RIGHT", 8, 0)
	frame.text:SetPoint("RIGHT", -6, 0)
	frame.text:SetJustifyH("LEFT")
	frame:EnableMouse(true)
	frame:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetSpellByID(self.spellID)
		GameTooltip:Show()
	end)
	frame:SetScript("OnLeave", function() GameTooltip:Hide() end)
	return frame
end)

-- the spells the quest teaches that the player can learn (QuestInfo_ShowRewards' filter)
local function RewardSpells(questID)
	local system = C_QuestInfoSystem
	if not (system and system.GetQuestRewardSpells) then return {} end
	local list = {}
	local bank = Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player
	for _, spellID in ipairs(system.GetQuestRewardSpells(questID) or {}) do
		local info = spellID and spellID > 0 and system.GetQuestRewardSpellInfo(questID, spellID)
		local known = info and C_SpellBook and C_SpellBook.IsSpellInSpellBook and bank
			and C_SpellBook.IsSpellInSpellBook(spellID, bank, true)
		if info and info.texture and not known and not info.isBoostSpell and not info.garrFollowerID then
			list[#list + 1] = {spellID = spellID, name = info.name, texture = info.texture}
		end
	end
	return list
end


--[[ Reputation rewards (major factions only: what the quest offer tells) ]]--

D.Pool("questRep", function(parent)
	local frame = CreateFrame("Frame", nil, parent)
	frame:SetHeight(16)
	frame.name = T.Text(frame, "BodyMuted")
	frame.name:SetPoint("LEFT")
	frame.name:SetWidth(104)
	frame.gain = T.Text(frame, "Number")
	frame.gain:SetPoint("RIGHT")
	frame.gain:SetTextColor(T.RGBA("success"))
	local track = frame:CreateTexture(nil, "BACKGROUND")
	track:SetColorTexture(T.RGBA("track"))
	track:SetHeight(8)
	track:SetPoint("LEFT", frame.name, "RIGHT", 8, 0)
	track:SetPoint("RIGHT", frame.gain, "LEFT", -8, 0)
	frame.track = track
	frame.fill = frame:CreateTexture(nil, "ARTWORK")
	frame.fill:SetColorTexture(T.RGBA("success"))
	frame.preview = frame:CreateTexture(nil, "ARTWORK")
	frame.preview:SetColorTexture(T.RGBA("success", 0.45))
	return frame
end)

-- name, value within the current level, the level's size
local function FactionStanding(factionID)
	local majors = C_MajorFactions
	local major = majors and majors.GetMajorFactionData and majors.GetMajorFactionData(factionID)
	if major and major.name then
		return major.name, Num(major.renownReputationEarned), Num(major.renownLevelThreshold)
	end
	local rep = C_Reputation
	local data = rep and rep.GetFactionDataByID and rep.GetFactionDataByID(factionID)
	if data and data.name then
		local floor = Num(data.currentReactionThreshold)
		return data.name, Num(data.currentStanding) - floor, Num(data.nextReactionThreshold) - floor
	end
end

-- heading: the Rewards heading isn't there yet (the quest gives nothing else)
local function Reputation(heading)
	local offer = C_QuestOffer and C_QuestOffer.GetQuestOfferMajorFactionReputationRewards
	if not offer then return end
	local ok, list = pcall(offer)
	if not (ok and type(list) == "table") then return end
	local rows = {}
	for _, reward in ipairs(list) do
		local amount = Num(reward.rewardAmount)
		local name, value, size
		if reward.factionID then name, value, size = FactionStanding(reward.factionID) end
		if name and amount > 0 then
			rows[#rows + 1] = {name = name, value = value, size = size, amount = amount}
		end
	end
	if #rows > 0 and heading then D.Section(L.DLG_QUEST_REWARDS) end
	for _, row in ipairs(rows) do
		local name, value, size, amount = row.name, row.value, row.size, row.amount
		local frame = D.Get("questRep")
		frame:SetWidth(D.Width())
		frame.name:SetText(name)
		frame.gain:SetText("+" .. BreakUpLargeNumbers(amount))
		D.Place(frame, 16)
		-- (the track's width is known once placed: from the texts' widths)
		local room = D.Width() - 104 - 16 - math.ceil(frame.gain:GetUnboundedStringWidth())
		local now = size > 0 and math.min(1, math.max(0, value / size)) or 0
		local after = size > 0 and math.min(1, (value + amount) / size) or 1
		local fillW = math.floor(room * now)
		frame.fill:ClearAllPoints()
		frame.fill:SetPoint("TOPLEFT", frame.track, "TOPLEFT")
		frame.fill:SetPoint("BOTTOMLEFT", frame.track, "BOTTOMLEFT")
		frame.fill:SetWidth(math.max(1, fillW))
		frame.fill:SetShown(fillW > 0)
		local previewW = math.max(1, math.floor(room * after) - fillW)
		frame.preview:ClearAllPoints()
		frame.preview:SetPoint("TOPLEFT", frame.track, "TOPLEFT", fillW, 0)
		frame.preview:SetPoint("BOTTOMLEFT", frame.track, "BOTTOMLEFT", fillW, 0)
		frame.preview:SetWidth(previewW)
	end
end


--[[ Best reward marks (as the Hub's quest module marks the game's buttons) ]]--

local markRound = 0 -- a new page stops the pending retries of the last one

local function UpgradeText(result)
	if result == "new" then return "+" end
	if type(result) == "number" and result >= 0.5 then
		return ("+%d%%"):format(math.floor(result + 0.5))
	end
end

local function CompareUpgrade(link)
	local hub = F.Hub
	local upgrade = hub and hub.Upgrade
	if not (upgrade and upgrade.Compare and link) then return end
	local ok, result = pcall(upgrade.Compare, upgrade, link)
	if ok then return result end
end

local function MarkChoices(buttons, tries, round)
	if not round then
		markRound = markRound + 1
		round = markRound
	end
	if round ~= markRound then return end
	for _, button in ipairs(buttons) do
		button.best, button.upText = nil, nil
		LayoutBadges(button)
	end
	if #buttons < 2 then return end

	local bestValue, valueButton, bestUp, upButton, upResult = 0, nil, 0, nil, nil
	local missing = false
	for _, button in ipairs(buttons) do
		if button.objectType == "item" then
			local link = GetQuestItemLink("choice", button.questIndex)
			local _, _, amount = GetQuestItemInfo("choice", button.questIndex)
			if link then
				local price = select(11, GetItemInfo(link))
				local stack = math.max(1, Num(amount))
				if price == nil then
					missing = true
				elseif price * stack > bestValue then
					bestValue, valueButton = price * stack, button
				end
				local result = CompareUpgrade(link)
				local score = (result == "new" and 1000) or (type(result) == "number" and result) or nil
				if score and score >= 0.5 and score > bestUp then
					bestUp, upButton, upResult = score, button, result
				end
			else
				missing = true
			end
		end
	end
	-- item data still loading: again shortly
	if missing and (tries or 0) < 3 then
		C_Timer.After(0.4, function()
			if D.kind == "complete" then MarkChoices(buttons, (tries or 0) + 1, round) end
		end)
		return
	end
	if valueButton then
		valueButton.best = true
		LayoutBadges(valueButton)
	end
	if upButton then
		upButton.upText = UpgradeText(upResult)
		LayoutBadges(upButton)
	end
end


--[[ Rewards section (detail and complete) ]]--

local function Rewards(complete)
	local questID = page.questID
	local system = C_QuestInfoSystem
	local numChoices = Num(GetNumQuestChoices())
	local numRewards = Num(GetNumQuestRewards())
	local currencies = (system and system.GetQuestRewardCurrencies and system.GetQuestRewardCurrencies(questID)) or {}
	local money = Num(GetRewardMoney())
	local xp = Num(GetRewardXP())
	local honor = Num(GetRewardHonor())
	local title = GetRewardTitle()
	local skillName, skillIcon, skillPoints = GetRewardSkillPoints()
	local spells = RewardSpells(questID)

	page.choices = {}
	if numChoices + numRewards + #currencies + #spells == 0 and money == 0 and xp == 0 and honor == 0
		and not title and not skillPoints then
		Reputation(true)
		return
	end
	D.Section(L.DLG_QUEST_REWARDS)

	-- the choices
	if numChoices > 0 then
		D.Paragraph(numChoices == 1 and L.DLG_QUEST_RECEIVE or L.DLG_QUEST_CHOOSE_ONE, "BodyMuted")
		local buttons = {}
		for i = 1, numChoices do
			local extra = {number = numChoices > 1 and i or nil}
			if complete and numChoices > 1 then
				extra.onSelect = function() page.select(i) end
			end
			local button
			if Num(GetQuestItemInfoLootType("choice", i)) == 1 then -- LOOT_LIST_CURRENCY
				local info = C_QuestOffer and C_QuestOffer.GetQuestRewardCurrencyInfo("choice", i)
				if info and info.currencyID then
					button = CurrencyButton("choice", i, info, info.totalRewardAmount, extra)
				end
			else
				button = QuestItem("choice", i, extra)
			end
			if button then
				button.choice = i
				buttons[#buttons + 1] = button
			end
		end
		Grid(buttons)
		page.choices = buttons
	end

	-- spells
	if #spells > 0 then
		D.Paragraph(L.DLG_QUEST_SPELLS, "BodyMuted")
		for _, spell in ipairs(spells) do
			local frame = D.Get("questSpell")
			frame.spellID = spell.spellID
			frame.icon:SetTexture(spell.texture)
			frame.text:SetText(spell.name or "")
			frame:SetWidth(D.Width())
			D.Place(frame, 28)
		end
	end

	if title then
		D.Paragraph(L.DLG_QUEST_TITLE:format(T.Paint("gold", title)), "Body")
	end

	-- what comes with it: money, experience, honor, skill points, items, currencies
	if numRewards + #currencies > 0 or money > 0 or xp > 0 or honor > 0 or skillPoints then
		local also = numChoices > 0 or #spells > 0 or title
		D.Paragraph(also and L.DLG_QUEST_ALSO or L.DLG_QUEST_RECEIVE, "BodyMuted")

		local parts = {}
		if money > 0 then parts[#parts + 1] = Kit.Coins(money) end
		if xp > 0 then parts[#parts + 1] = XP_HEX .. L.DLG_QUEST_XP:format(BreakUpLargeNumbers(xp)) .. "|r" end
		if honor > 0 then parts[#parts + 1] = L.DLG_QUEST_HONOR:format(BreakUpLargeNumbers(honor)) end
		if skillPoints then
			local icon = skillIcon and ("|T%s:14:14|t "):format(skillIcon) or ""
			parts[#parts + 1] = icon .. "+" .. skillPoints .. " " .. T.Paint("textMuted", skillName or "")
		end
		if #parts > 0 then D.Paragraph(table.concat(parts, "     "), "Number", "text") end

		local buttons = {}
		for i = 1, numRewards do
			buttons[#buttons + 1] = QuestItem("reward", i)
		end
		local compact = {}
		for i, info in ipairs(currencies) do
			if info.currencyID then
				if D.db().dialogueCompactCoins then
					compact[#compact + 1] = {questType = "reward", index = i, info = info, amount = info.totalRewardAmount}
				else
					buttons[#buttons + 1] = CurrencyButton("reward", i, info, info.totalRewardAmount)
				end
			end
		end
		Grid(buttons)
		if #compact > 0 then CompactCurrencies(compact) end
	end
	Reputation()
end


--[[ Turn-in cards (progress): what is asked, what you have ]]--

D.Pool("questNeed", function(parent)
	local frame = CreateFrame("Frame", nil, parent)
	frame:SetHeight(NEED_H)
	Skin.Box(frame, "card")
	local box = IconBox(frame, NEED_ICON, 1)
	box:SetPoint("LEFT", 8, 0)
	frame.box = box

	frame.need = T.Text(frame, "Number")
	frame.need:SetPoint("TOPRIGHT", -10, -12)
	frame.have = T.Text(frame, "Number")
	frame.have:SetPoint("RIGHT", frame.need, "LEFT", 0, 0)
	frame.check = frame:CreateTexture(nil, "OVERLAY")
	frame.check:SetSize(14, 14)
	frame.check:SetTexture(T.Texture("check"))
	frame.check:SetVertexColor(T.RGBA("success"))
	frame.check:SetPoint("RIGHT", frame.have, "LEFT", -6, 0)
	frame.name = T.Text(frame, "Body")
	frame.name:SetJustifyH("LEFT")
	frame.name:SetPoint("TOPLEFT", box, "TOPRIGHT", 12, -3)

	frame.bar = UI.ProgressBar(frame, {height = 8, color = "success"})
	frame.bar:SetPoint("BOTTOMLEFT", box, "BOTTOMRIGHT", 12, 3)
	frame.bar:SetPoint("RIGHT", -10, 0)

	frame:EnableMouse(true)
	frame:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		if self.objectType == "currency" then
			GameTooltip:SetQuestCurrency("required", self.questIndex)
		else
			GameTooltip:SetQuestItem("required", self.questIndex)
		end
		GameTooltip:Show()
	end)
	frame:SetScript("OnLeave", function() GameTooltip:Hide() end)
	return frame
end)

-- opts = {index, objectType, name, texture, quality, need, have}; true when there is enough
local function NeedCard(opts)
	local frame = D.Get("questNeed")
	frame.questIndex, frame.objectType = opts.index, opts.objectType
	local width = D.Width()
	frame:SetWidth(width)
	local need, have = opts.need, opts.have
	local done = have >= need

	frame.box.icon:SetTexture(opts.texture or "Interface\\Icons\\INV_Misc_QuestionMark")
	local r, g, b = QualityRGB(opts.quality)
	frame.box.fuiRim:SetVertexColor(r, g, b, 0.6)
	frame.box.count:SetText(need > 1 and BreakUpLargeNumbers(need) or "")
	frame.fuiRim:SetVertexColor(T.RGBA(done and "success" or "edge", done and 0.3 or nil))

	frame.have:SetText(BreakUpLargeNumbers(have))
	frame.have:SetTextColor(T.RGBA(done and "success" or "danger"))
	frame.need:SetText(" / " .. BreakUpLargeNumbers(need))
	frame.need:SetTextColor(T.RGBA(done and "success" or "textMuted"))
	frame.check:SetShown(done)
	frame.bar:SetValue(need > 0 and math.min(1, have / need) or 1)

	local numbersW = math.ceil(frame.have:GetUnboundedStringWidth() + frame.need:GetUnboundedStringWidth())
	frame.name:SetWidth(math.max(40, width - 8 - NEED_ICON - 12 - 10 - numbersW - (done and 20 or 0) - 8))
	frame.name:SetText(opts.name or "")
	frame.name:SetTextColor(r, g, b)
	D.Place(frame, NEED_H)
	return done
end

-- builds the Turn-in section; returns what is still missing (texts) for the locked button
local COVERED_BY = {item = "items", currency = "currencies", money = "money"}

local function TurnIn(completable)
	local cost = Num(GetQuestMoneyToGet())
	local numItems = Num(GetNumQuestItems())
	local numCurrencies = Num(GetNumQuestCurrencies())
	local hideItems = C_QuestOffer and C_QuestOffer.GetHideRequiredItems and C_QuestOffer.GetHideRequiredItems()

	local items, currencies = {}, {}
	if not hideItems then
		for i = 1, numItems do
			if IsQuestItemHidden(i) == 0 then
				local name, texture, count, quality, _, itemID = GetQuestItemInfo("required", i)
				local item = itemID or GetQuestItemLink("required", i)
				local have = (item and GetItemCount) and Num(GetItemCount(item)) or 0
				items[#items + 1] = {index = i, objectType = "item", name = name, texture = texture,
					quality = quality, need = Num(count), have = have}
			end
		end
	end
	for i = 1, numCurrencies do
		local info = C_QuestOffer and C_QuestOffer.GetQuestRequiredCurrencyInfo and C_QuestOffer.GetQuestRequiredCurrencyInfo(i)
		if info then
			local owned = info.currencyID and C_CurrencyInfo and C_CurrencyInfo.GetCurrencyInfo
				and C_CurrencyInfo.GetCurrencyInfo(info.currencyID)
			currencies[#currencies + 1] = {index = i, objectType = "currency", name = info.name,
				texture = info.texture, quality = info.quality, need = Num(info.requiredAmount),
				have = owned and Num(owned.quantity) or 0}
		end
	end

	-- what the log still lacks that the cards don't show (a kill, an event, an item not handed in)
	local covered = {items = #items > 0, currencies = #currencies > 0, money = cost > 0}
	local others = {}
	if not completable and page.questID and page.questID > 0 then
		for _, objective in ipairs(C_QuestLog.GetQuestObjectives(page.questID) or {}) do
			local by = COVERED_BY[objective.type]
			if objective.text and objective.text ~= "" and not (by and covered[by]) then
				others[#others + 1] = objective
			end
		end
	end

	local missing = {}
	if #items + #currencies + #others == 0 and cost <= 0 then return missing end
	D.Section(L.DLG_SEC_TURNIN)
	for _, list in ipairs({items, currencies}) do
		for _, entry in ipairs(list) do
			-- (done: the game knows better than a count of the bags)
			if completable then entry.have = math.max(entry.have, entry.need) end
			if not NeedCard(entry) then
				missing[#missing + 1] = BreakUpLargeNumbers(entry.need - entry.have) .. " " .. (entry.name or "")
			end
		end
	end
	if cost > 0 then
		local money = Num(GetMoney())
		local enough = completable or money >= cost
		D.Paragraph(REQUIRED_MONEY .. " " .. T.Paint(enough and "success" or "danger", Kit.Coins(cost)), "Body")
		if not enough then missing[#missing + 1] = Kit.Coins(cost - money) end
	end
	for _, objective in ipairs(others) do
		D.Bullet(objective.text, objective.finished and "success" or nil)
	end
	return missing
end


--[[ Buttons ]]--

-- seconds the primary button waits before paying: only for a big sum (D.MoneyCare: 500 gold, or
-- more than 5% of what you have), so it is not paid by a click meant for something else; none
-- otherwise (a key already down when a page opens is kept off by Core's KEY_GUARD; the mouse
-- never waits)
local function MoneyLock()
	local cost = Num(GetQuestMoneyToGet())
	if cost <= 0 then return 0, 0 end
	if D.MoneyCare(cost) then return 2, cost end
	return 0, cost
end

-- a page built again keeps the lock it started with
local function KeepLock(keep, lock)
	if keep and page.lockUntil then
		return math.max(0, page.lockUntil - GetTime())
	end
	page.lockUntil = GetTime() + lock
	return lock
end

-- DeclineQuest sends a quest picked from the NPC's list back to that list (this client has it:
-- its popups call it, blizzard_staticpopup_game/gamedialogdefs.lua); the guard stays, and without
-- it closing would end the offer the same way the game's own window does
local function Decline()
	if type(_G.DeclineQuest) == "function" then
		_G.DeclineQuest()
	else
		D.Close()
	end
end

local function Quote(text)
	if text and text ~= "" then D.Quote(text) end
end


--[[ Pages ]]--

local function Detail(keep)
	D.Open("detail", "questnpc", keep)
	local icon
	local start = Num(page.startItem)
	if start ~= 0 and C_Item and C_Item.GetItemIconByID then icon = C_Item.GetItemIconByID(start) end
	Header("detail", icon)

	Quote(GetQuestText())
	local objectives = GetObjectiveText()
	local cost = Num(GetQuestMoneyToGet())
	if (objectives and objectives:find("%S")) or cost > 0 then
		D.Section(QUEST_OBJECTIVES)
		for line in (objectives or ""):gmatch("[^\r\n]+") do
			if line:find("%S") then D.Bullet(line) end
		end
		if cost > 0 then
			D.Paragraph(REQUIRED_MONEY .. " " .. T.Paint(cost > Num(GetMoney()) and "danger" or "text", Kit.Coins(cost)), "Body")
		end
	end
	Rewards(false)
	D.Finish()

	local auto = QuestGetAutoAccept()
	local onQuest = page.questID and page.questID > 0 and C_QuestLog.IsOnQuest(page.questID)
	local primary
	if auto then
		primary = {text = L.DLG_QUEST_OK, onClick = AcknowledgeAutoAcceptQuest}
	elseif onQuest then
		primary = {text = L.DLG_QUEST_OK, onClick = D.Close}
	else
		primary = {text = ACCEPT, onClick = function()
			if QuestFlagsPVP() then
				StaticPopup_Show("CONFIRM_ACCEPT_PVP_QUEST")
			else
				AcceptQuest()
			end
		end}
	end
	primary.lock = KeepLock(keep, 0)
	local secondary = not auto and {text = DECLINE, onClick = Decline} or nil
	D.SetButtons(primary, secondary)
	if auto then
		D.SetBack(AcknowledgeAutoAcceptQuest)
	elseif D.fromGossip then
		D.SetBack(Decline)
	end
end

local function Progress(keep)
	D.Open("progress", "questnpc", keep)
	local completable = IsQuestCompletable() and true or false
	Header("progress", nil, completable)
	Quote(GetProgressText())
	local missing = TurnIn(completable)
	D.Finish()

	local reason
	if not completable then
		reason = #missing > 0 and L.DLG_MISSING:format(table.concat(missing, ", ")) or L.DLG_QUEST_NOT_DONE
	end
	local lock, moneyCost = MoneyLock()
	D.SetButtons({
		text = CONTINUE, onClick = CompleteQuest, enabled = completable, reason = reason,
		lock = KeepLock(keep, lock),
		tip = lock > 0 and L.DLG_QUEST_LOCK_TIP:format(Kit.Coins(moneyCost)) or nil,
	}, {text = CANCEL, onClick = D.Close})
end

local function Complete(keep)
	D.Open("complete", "questnpc", keep)
	Header("complete")
	Quote(GetRewardText())
	Rewards(true)
	D.Finish()

	local numChoices = Num(GetNumQuestChoices())
	if not keep then page.choice = numChoices == 1 and 1 or 0 end
	if (page.choice or 0) > numChoices then page.choice = 0 end

	-- A quest that takes money always asks first, whatever the sum (as the game's
	-- CONFIRM_COMPLETE_EXPENSIVE_QUEST, and as a gossip option's cost asks): the first click or
	-- Space only turns the button into "Pay X and complete" (page.pay), which then waits a moment
	-- before it can pay (longer for a costly sum, D.MoneyCare: MoneyLock)
	local care, moneyCost = MoneyLock()
	local function PayText()
		return L.DLG_QUEST_PAY:format(Kit.Coins(moneyCost))
	end
	local primary = {text = page.pay and PayText() or COMPLETE_QUEST, lock = KeepLock(keep, 0)}
	primary.onClick = function()
		local count = Num(GetNumQuestChoices())
		local choice = count == 1 and 1 or (page.choice or 0)
		if count > 1 and choice == 0 then return end
		if moneyCost > 0 and not page.pay then
			page.pay = true
			page.lockUntil = GetTime() + math.max(care, 1)
			primary.lockUntil = page.lockUntil
			primary.text = PayText()
			D.RefreshButtons()
			return
		end
		GetQuestReward(choice)
	end
	local function Enable()
		primary.enabled = numChoices <= 1 or (page.choice or 0) > 0
		if not primary.enabled then
			primary.tip = L.DLG_QUEST_CHOOSE_TIP
		elseif moneyCost > 0 then
			primary.tip = L.DLG_QUEST_PAY_TIP:format(Kit.Coins(moneyCost))
		else
			primary.tip = nil
		end
	end

	-- choosing: the chosen card lit, the Complete button on
	function page.select(index)
		page.choice = index
		for _, button in ipairs(page.choices) do
			button.selected = button.choice == index or nil
			PaintItem(button)
		end
		Enable()
		D.RefreshButtons()
	end
	for _, button in ipairs(page.choices) do
		button.selected = button.choice == page.choice or nil
		PaintItem(button)
	end
	Enable()
	D.SetButtons(primary, {text = CANCEL, onClick = D.Close})

	if numChoices > 1 then
		local keys = {}
		for i = 1, math.min(numChoices, 9) do
			keys[i] = function() page.select(i) end
		end
		D.SetChoices(keys)
		D.SetCycle(function()
			page.select((page.choice or 0) % numChoices + 1)
		end)
		D.SetNote(L.DLG_SWAP_REWARD, nil, nil, L.DLG_KEY_TAB)
		MarkChoices(page.choices)
	end
end

local RENDER = {detail = Detail, progress = Progress, complete = Complete}

-- keep: a rebuild of the page shown (not a new one): the scroll stays and the fade is not replayed
-- (D.Open and D.Finish do it; the progress page is rebuilt on each QUEST_LOG_UPDATE)
local function Render(keep)
	local fn = page and RENDER[page.kind]
	if not fn then return end
	fn(keep)
end

-- What the page shows that can change while it is open: the items asked for and given (their
-- data arrives late), how many you have, the money asked and yours, the objectives. The log and
-- the money change with every loot: the page is built again only when this changes.
local sigParts = {}
local function Add(...)
	for i = 1, select("#", ...) do sigParts[#sigParts + 1] = tostring((select(i, ...))) end
end

local function PageSignature()
	wipe(sigParts)
	local cost = Num(GetQuestMoneyToGet())
	Add(page.kind, GetQuestID(), IsQuestCompletable(), cost, cost > 0 and GetMoney() or 0)
	for _, kind in ipairs({"required", "choice", "reward"}) do
		local count = (kind == "required" and GetNumQuestItems()) or (kind == "choice" and GetNumQuestChoices())
			or GetNumQuestRewards()
		count = Num(count)
		Add(kind, count)
		for i = 1, count do
			local name, texture, amount, quality, usable, itemID = GetQuestItemInfo(kind, i)
			Add(name, texture, amount, quality, usable, itemID)
			if kind == "required" and GetItemCount then
				local item = itemID or GetQuestItemLink("required", i)
				Add(item and GetItemCount(item) or 0)
			end
		end
	end
	for i = 1, Num(GetNumQuestCurrencies()) do
		local info = C_QuestOffer and C_QuestOffer.GetQuestRequiredCurrencyInfo and C_QuestOffer.GetQuestRequiredCurrencyInfo(i)
		local owned = info and info.currencyID and C_CurrencyInfo and C_CurrencyInfo.GetCurrencyInfo
			and C_CurrencyInfo.GetCurrencyInfo(info.currencyID)
		Add(info and info.name, info and info.requiredAmount, owned and owned.quantity)
	end
	if page.kind == "progress" and page.questID and page.questID > 0 then
		for _, objective in ipairs(C_QuestLog.GetQuestObjectives(page.questID) or {}) do
			Add(objective.text, objective.finished)
		end
	end
	return table.concat(sigParts, "")
end

-- The same page built again: a few events in a row make one look, and it is built again only
-- when what it shows changed (always after QUEST_ITEM_UPDATE: item data arrived); never while a
-- click is under way in the window (the card under the mouse would go, and the click with it).
local pending, force = false, false
local function Refresh()
	if not (page and D.kind == page.kind and D.window and D.window:IsShown()) then
		pending, force = false, false
		return
	end
	if D.Pressing() then
		C_Timer.After(0.15, Refresh)
		return
	end
	pending = false
	local sig = PageSignature()
	if sig == page.sig and not force then return end
	force = false
	Render(true)
	page.sig = sig
end

local function RefreshSoon(always)
	if not page then return end
	if always then force = true end
	if pending then return end
	pending = true
	C_Timer.After(0.1, Refresh)
end

local function NewPage(kind, startItem)
	markRound = markRound + 1
	local questID = GetQuestID()
	page = {kind = kind, questID = questID, startItem = startItem, choice = 0, choices = {}}
	force = false
	Render(false)
	page.sig = PageSignature()
end


--[[ Events ]]--

-- events another page file may listen to as well: both run
local function Also(event, fn)
	local before = D.handlers[event]
	D.On(event, function(...)
		if before then F.Call(before, ...) end
		fn(...)
	end)
end

D.On("QUEST_DETAIL", function(questStartItemID)
	if QuestIsFromAdventureMap and QuestIsFromAdventureMap() then return end
	NewPage("detail", questStartItemID)
end)

D.On("QUEST_PROGRESS", function()
	NewPage("progress")
end)

D.On("QUEST_COMPLETE", function()
	NewPage("complete")
end)

D.On("QUEST_ITEM_UPDATE", function()
	if page and D.kind == page.kind then RefreshSoon(true) end
end)

Also("QUEST_LOG_UPDATE", function()
	if page and D.kind == "progress" and page.kind == "progress" then RefreshSoon() end
end)

Also("PLAYER_MONEY", function()
	if page and D.kind == page.kind and (page.kind == "progress" or page.kind == "detail") then RefreshSoon() end
end)
