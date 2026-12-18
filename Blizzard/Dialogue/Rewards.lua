--[[
	ForeverUI - Dialogue: the quest's rewards (the accept and complete pages of Quest.lua)

	D.QuestRewards(page, complete)  the Rewards section: the choices (cards two by two; complete:
	                                a click, 1-9 or Tab chooses, page.select), the spells, the
	                                title, then what comes with it (money, experience, honor, skill
	                                points, items, currencies) and the major factions' reputation;
	                                page.choices = the choices' cards
	D.PaintReward(card)             a card's box and marks again (chosen, under the mouse)
	D.MarkChoices(cards)            the highest sell price and the best upgrade among the choices
	D.CancelMarks()                 a new page: the last one's pending marks stop
	D.IconBox(parent, size, inset)  the cards' icon box (the turn-in cards of Quest.lua use it
	                                too); a quality's colour is the theme's T.QualityRGB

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
local L = F.L
local D = F.Dialogue

F.AddStrings({
	DLG_QUEST_REWARDS = "Rewards",
	DLG_QUEST_CHOOSE_ONE = "Choose one:",
	DLG_QUEST_RECEIVE = "You will receive:",
	DLG_QUEST_ALSO = "You will also receive:",
	DLG_QUEST_XP = "%s XP",
	DLG_QUEST_HONOR = "%s honor",
	DLG_QUEST_TITLE = "Title: %s",
	DLG_QUEST_SPELLS = "You will learn:",
	DLG_QUEST_BEST_VALUE = "Highest sell price among the choices",
	DLG_QUEST_BEST_UPGRADE = "Best upgrade among the choices",
}, {
	DLG_QUEST_REWARDS = "Recompensas",
	DLG_QUEST_CHOOSE_ONE = "Escolha uma:",
	DLG_QUEST_RECEIVE = "Você receberá:",
	DLG_QUEST_ALSO = "Você também receberá:",
	DLG_QUEST_XP = "%s XP",
	DLG_QUEST_HONOR = "%s de honra",
	DLG_QUEST_TITLE = "Título: %s",
	DLG_QUEST_SPELLS = "Você aprenderá:",
	DLG_QUEST_BEST_VALUE = "Maior preço de venda entre as escolhas",
	DLG_QUEST_BEST_UPGRADE = "Melhor melhoria entre as escolhas",
})

local GetItemInfoInstant = C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant

local CELL_H = 54   -- a reward card: 7 + icon + 7
local CELL_ICON = 40
local CELL_GAP = 8
local COIN_H = 18
local ITEM_CLASS = (Enum and Enum.ItemClass) or {}
local WEAPON, ARMOR = ITEM_CLASS.Weapon or 2, ITEM_CLASS.Armor or 4

local function Num(value)
	return tonumber(value) or 0
end


--[[ Reward cards ]]--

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
D.PaintReward = PaintItem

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
D.IconBox = IconBox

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
	coin:SetTexture(D.media .. "coin") -- (painted: Media/Dialogue/coin)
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
		button.icon:SetVertexColor(T.RGBA("danger"))
	else
		button.icon:SetVertexColor(1, 1, 1)
	end
	local r, g, b = T.QualityRGB(opts.quality)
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


--[[ Best reward marks: the rule of the Hub's quest module (F.Hub.Quests:BestChoices), which marks
	the game's quest window the same way ]]--

local markRound = 0 -- a new page stops the pending retries of the last one

local function MarkChoices(buttons)
	markRound = markRound + 1
	local round = markRound
	for _, button in ipairs(buttons) do
		button.best, button.upText = nil, nil
		LayoutBadges(button)
	end
	local quests = F.Hub and F.Hub.Quests
	if #buttons < 2 or not (quests and quests.BestChoices) then return end
	quests:BestChoices(function(best)
		if not best then return end
		for _, button in ipairs(buttons) do
			if button.objectType == "item" then
				local index = button.questIndex
				if index == best.value then button.best = true end
				if index == best.upgrade then button.upText = best.upgradeText end
				if button.best or button.upText then LayoutBadges(button) end
			end
		end
	end, function() return round == markRound and D.kind == "complete" end)
end
D.MarkChoices = MarkChoices

-- a new page: the last one's pending marks stop
function D.CancelMarks()
	markRound = markRound + 1
end


--[[ Rewards section (detail and complete) ]]--

function D.QuestRewards(page, complete)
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
		if xp > 0 then parts[#parts + 1] = T.Paint("xp", L.DLG_QUEST_XP:format(BreakUpLargeNumbers(xp))) end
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
