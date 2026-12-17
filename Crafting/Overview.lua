--[[
	ForeverUI - Crafting: the "Professions" page of the window, the overview
	(docs/interfaces/profissoes.html)

	In place of the game's book page (ProfessionsFrame.BookPage): the character's professions on
	cards, the two primary ones on top, the secondary ones under them. A card: our painted icon,
	the name and its rank (Apprentice, Journeyman...), the skill bar (gold; orange at the maximum:
	train), the profession's spells (its own, Smelting, Tanning, Fishing, a campfire...) and, on a
	primary one, "Unlearn" (with a confirmation). A click on the card opens its recipes in this
	window; a click on a spell uses it, and it can be dragged to an action bar.

	The spells are cast by secure buttons (SecureActionButtonTemplate) of our own. Out of combat,
	while the page shows, each one is a child of its spell's place on the card (so it takes a
	click only where the card is seen: another window over ours keeps its own clicks). When combat
	starts (PLAYER_REGEN_DISABLED, just before the lockdown) they are hidden and handed to a holder
	of UIParent's, out of the window: a protected child would make the window protected too, and
	it could no longer move or close in combat. After it they come back if the page still shows.
	Nothing here writes on a game frame.
--]]

local _, F = ...
local ns = F.Crafting
local L = ns.L
local T = F.Theme
local Skin = T.Skin
local Bars = T.Bars
local UI = F.UI

local ipairs, type, select, max, floor = ipairs, type, select, math.max, math.floor
local ReadableText, ReadableNumber = F.ReadableText, F.ReadableNumber

local PAD, GAP, SMALL = T.space.md, T.space.sm, T.space.xs
local BIG = 40 -- a card's icon
local SPELL = 28 -- a spell's icon
local BAR_H = 14
local PRIMARY_H = PAD + BIG + GAP + BAR_H + GAP + SPELL + PAD
local SPELLS = 2 -- spells on a card (the game's book shows two)

-- the ranks by the skill's maximum, the game's words (its book page's table)
local RANKS = {{75, "APPRENTICE"}, {150, "JOURNEYMAN"}, {225, "EXPERT"}, {300, "ARTISAN"}, {375, "MASTER"},
	{450, "GRAND_MASTER"}, {525, "ILLUSTRIOUS"}, {600, "ZEN_MASTER"}}

local O = {cards = {}, secure = {}}
local W -- Window.lua's helpers (ns.W)


--[[ Data ]]--

local function RankName(maxRank)
	local name = ""
	for _, rank in ipairs(RANKS) do
		if maxRank < rank[1] then break end
		name = _G[rank[2]] or name
	end
	return name
end

-- {line, name, texture, rank, max, mod, title, spells = {{slot, spellID, name, icon, craft}}, craft}
local function Read(index)
	if not (index and GetProfessionInfo) then return nil end
	local name, texture, rank, maxRank, numSpells, offset, line, mod, _, _, lineName = GetProfessionInfo(index)
	local info = {line = ReadableNumber(line), name = ReadableText(name) or "", texture = texture,
		rank = ReadableNumber(rank) or 0, max = ReadableNumber(maxRank) or 0, mod = ReadableNumber(mod) or 0,
		spells = {}}
	info.title = ReadableText(lineName) or RankName(info.max)
	offset = ReadableNumber(offset) or 0
	local bank = Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player
	if not (C_SpellBook and C_SpellBook.GetSpellBookItemInfo and bank) then return info end
	for i = 1, ReadableNumber(numSpells) or 0 do
		local ok, spell = pcall(C_SpellBook.GetSpellBookItemInfo, offset + i, bank)
		local spellID = ok and type(spell) == "table" and ReadableNumber(spell.spellID)
		if spellID and not spell.isPassive then
			local craft = C_TradeSkillUI and C_TradeSkillUI.CanTradeSkillShowCraftingUI
				and C_TradeSkillUI.CanTradeSkillShowCraftingUI(spellID) or false
			info.spells[#info.spells + 1] = {slot = offset + i, spellID = spellID,
				name = ReadableText(spell.name) or "", icon = spell.iconID, craft = craft}
			info.craft = info.craft or craft
		end
	end
	return info
end


--[[ The secure spells ]]--

-- (where the buttons wait, hidden, out of the window: in combat and while the page is not shown)
local holder = CreateFrame("Frame", nil, UIParent)
holder:SetFrameStrata("HIGH")
holder:Hide()

local function SpellTip(self)
	if not self.spellID then return end
	GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
	GameTooltip:SetSpellByID(self.spellID)
	local mr, mg, mb = T.RGBA("textMuted")
	GameTooltip:AddLine(L.CRF_OV_SPELL, mr, mg, mb, true)
	GameTooltip:Show()
end

local function SecureButton(i)
	local button = O.secure[i]
	if button then return button end
	button = CreateFrame("Button", nil, holder, "SecureActionButtonTemplate")
	button:RegisterForClicks("AnyUp", "AnyDown")
	button:RegisterForDrag("LeftButton")
	local wash = button:CreateTexture(nil, "HIGHLIGHT")
	wash:SetAllPoints()
	wash:SetColorTexture(T.RGBA("goldSoft"))
	button:SetScript("OnEnter", SpellTip)
	button:SetScript("OnLeave", UI.HideTooltip)
	button:SetScript("OnDragStart", function(self)
		if InCombatLockdown() or not self.slot then return end
		pcall(C_SpellBook.PickupSpellBookItem, self.slot, Enum.SpellBookSpellBank.Player)
	end)
	O.secure[i] = button
	return button
end

-- a button hidden and handed to the holder (out of the lockdown only)
local function Stow(button)
	button:Hide()
	button:SetParent(holder)
	button:ClearAllPoints()
end

-- let go of the window (out of combat, or just before it: PLAYER_REGEN_DISABLED)
local function Release()
	for _, button in ipairs(O.secure) do Stow(button) end
end

-- each button a child of its spell's place on the cards shown, above it (out of combat only;
-- F:InCombat is already true in the other PLAYER_REGEN_DISABLED handlers)
local function Place()
	if F:InCombat() then return end
	if not (O.page and O.page:IsVisible()) then
		Release()
		return
	end
	local n = 0
	for _, card in ipairs(O.cards) do
		if card:IsShown() then
			for _, slot in ipairs(card.spells) do
				if slot:IsShown() and slot.spellID then
					n = n + 1
					local button = SecureButton(n)
					button.spellID, button.slot = slot.spellID, slot.slot
					button:SetAttribute("type", "spell")
					button:SetAttribute("spell", slot.spellID)
					button:SetParent(slot)
					button:SetFrameStrata(slot:GetFrameStrata())
					button:SetFrameLevel(slot:GetFrameLevel() + 2)
					button:ClearAllPoints()
					button:SetAllPoints(slot)
					button:Show()
				end
			end
		end
	end
	for i = n + 1, #O.secure do Stow(O.secure[i]) end
end

-- (every button, placed or not: none may stay in the window under the lockdown)
ns:RegisterEvent("PLAYER_REGEN_DISABLED", function()
	if #O.secure > 0 then Release() end
end)
ns:RegisterEvent("PLAYER_REGEN_ENABLED", function()
	if O.page and O.page:IsVisible() then Place() end
end)


--[[ Cards ]]--

local function CardTip(card)
	local info = card.info
	if not info then return end
	local mr, mg, mb = T.RGBA("textMuted")
	GameTooltip:SetOwner(card, "ANCHOR_TOP")
	GameTooltip:SetText(info.name, T.RGBA("title"))
	if info.title ~= "" then GameTooltip:AddLine(info.title, mr, mg, mb) end
	if info.craft then GameTooltip:AddLine(L.CRF_OV_OPEN, T.RGBA("accent")) end
	if InCombatLockdown() and #info.spells > 0 then GameTooltip:AddLine(L.CRF_OV_COMBAT, T.RGBA("warning")) end
	GameTooltip:Show()
end

local function OpenCard(card)
	local info = card.info
	if not (info and info.craft) then return end
	T.Play("tab") -- (as the side tabs)
	if info.line == ns.Book.line and ns.OwnOpen() then
		W.ShowTab("recipes")
		return
	end
	ns.db.tab = "recipes"
	ns.OpenProfession(info.line)
end

local function Unlearn(card)
	local info = card.info
	if not (info and info.line and AbandonSkill) then return end
	UI.Confirm({text = L.CRF_OV_UNLEARN_Q:format(info.name), accept = L.CRF_OV_UNLEARN, danger = true,
		onAccept = function() pcall(AbandonSkill, info.line) end})
end

local function SpellSlot(card, i)
	local slot = CreateFrame("Frame", nil, card)
	slot:SetHeight(SPELL)
	slot.icon = slot:CreateTexture(nil, "ARTWORK")
	slot.icon:SetSize(SPELL, SPELL)
	slot.icon:SetPoint("LEFT")
	W.Crop(slot.icon)
	Skin.IconBox(slot, slot.icon)
	slot.name = UI.Label(slot, nil, "Small")
	slot.name:SetPoint("LEFT", slot.icon, "RIGHT", GAP, 0)
	slot.name:SetPoint("RIGHT")
	slot.name:SetJustifyH("LEFT")
	slot.name:SetWordWrap(false)
	card.spells[i] = slot
	return slot
end

-- the spells side by side under the bar, as wide as the card allows
local function LaySpells(card)
	local width = max(0, (card:GetWidth() - 2 * PAD - (SPELLS - 1) * GAP) / SPELLS)
	for i, slot in ipairs(card.spells) do
		slot:ClearAllPoints()
		slot:SetPoint("BOTTOMLEFT", PAD + (i - 1) * (width + GAP), PAD)
		slot:SetWidth(width)
	end
end

local function BuildCard(i)
	local card = CreateFrame("Button", nil, O.page)
	local fill = Skin.Box(card, "card")
	Skin.RowHover(card, fill)
	card.box = CreateFrame("Frame", nil, card)
	card.box:SetSize(BIG, BIG)
	card.box:SetPoint("TOPLEFT", PAD, -PAD)
	card.icon = card.box:CreateTexture(nil, "ARTWORK")
	card.icon:SetAllPoints()
	Skin.IconBox(card.box, card.icon)
	card.unlearn = UI.Link(card, {text = L.CRF_OV_UNLEARN, onClick = function() Unlearn(card) end})
	card.unlearn:SetPoint("TOPRIGHT", -SMALL, -SMALL)
	card.name = UI.Label(card, nil, "Heading")
	card.name:SetPoint("TOPLEFT", card.box, "TOPRIGHT", GAP, -2)
	card.name:SetPoint("RIGHT", card.unlearn, "LEFT", -GAP, 0)
	card.name:SetJustifyH("LEFT")
	card.name:SetWordWrap(false)
	card.name:SetTextColor(T.RGBA("title"))
	card.rank = UI.Label(card, nil, "Small")
	card.rank:SetPoint("TOPLEFT", card.name, "BOTTOMLEFT", 0, -SMALL)
	card.rank:SetTextColor(T.RGBA("textMuted"))

	local bar = CreateFrame("StatusBar", nil, card)
	bar:SetHeight(BAR_H)
	bar:SetPoint("TOPLEFT", card.box, "BOTTOMLEFT", 0, -GAP)
	bar:SetPoint("RIGHT", -PAD, 0)
	bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8x8")
	bar:SetMinMaxValues(0, 1)
	Bars.Track(card, bar, 2, 2, "OVERLAY", 2)
	card.round = Bars.RoundFill(bar, "ARTWORK", 1)
	Bars.RoundFillOn(card.round, bar:GetStatusBarTexture())
	bar.text = UI.Label(bar, nil, "Number", "OVERLAY")
	bar.text:SetPoint("CENTER")
	bar.text:SetShadowOffset(1, -1)
	card.bar = bar

	card.none = UI.Label(card, L.CRF_OV_NONE, "Body")
	card.none:SetPoint("CENTER", 0, SMALL)
	card.none:SetTextColor(T.RGBA("textMuted"))
	card.noneTip = UI.Label(card, L.CRF_OV_NONE_TIP, "Small")
	card.noneTip:SetPoint("TOP", card.none, "BOTTOM", 0, -SMALL)
	card.noneTip:SetTextColor(T.RGBA("textMuted"))

	card.spells = {}
	for s = 1, SPELLS do SpellSlot(card, s) end
	card:SetScript("OnSizeChanged", LaySpells)
	card:SetScript("OnClick", OpenCard)
	card:SetScript("OnEnter", CardTip)
	card:SetScript("OnLeave", UI.HideTooltip)
	O.cards[i] = card
	return card
end

local function FillCard(card, info, primary)
	card.info = info
	local has = info ~= nil
	card.box:SetShown(has)
	card.name:SetShown(has)
	card.rank:SetShown(has)
	card.bar:SetShown(has)
	card.none:SetShown(not has)
	card.noneTip:SetShown(not has)
	card.unlearn:SetShown(has and primary and AbandonSkill ~= nil)
	card:EnableMouse(has)
	if not has then
		for _, slot in ipairs(card.spells) do slot:Hide() end
		return
	end
	local painted = ns.ICONS[info.line]
	if painted then
		card.icon:SetTexture(F.media .. "Media\\Tabs\\" .. painted)
		card.icon:SetTexCoord(0, 1, 0, 1)
	else
		card.icon:SetTexture(info.texture)
		W.Crop(card.icon)
	end
	card.name:SetText(info.name)
	card.rank:SetText(info.title)
	local top = info.max
	card.bar:SetValue(top > 0 and math.min(info.rank / top, 1) or 0)
	if info.mod > 0 then
		card.bar.text:SetText(L.CRF_OV_SKILL_MOD:format(info.rank, info.mod, top))
	else
		card.bar.text:SetText(L.CRF_OV_SKILL:format(info.rank, top))
	end
	Bars.PaintRoundFill(card.round, T.RGBA(top > 0 and info.rank >= top and "warning" or "accent"))
	for s, slot in ipairs(card.spells) do
		local spell = info.spells[s]
		slot.spellID, slot.slot = spell and spell.spellID, spell and spell.slot
		if spell then
			slot.icon:SetTexture(spell.icon)
			slot.name:SetText(spell.name)
		end
		slot:SetShown(spell ~= nil)
	end
end


--[[ The page ]]--

-- the cards: two primary ones on a row, the secondary ones on the row under it
local function Fill()
	if not (O.page and O.page:IsVisible()) then return end
	local slots = GetProfessions and {GetProfessions()} or {}
	local count = GetProfessions and select("#", GetProfessions()) or 0
	local secondary = {}
	for i = 3, count do
		local info = slots[i] and Read(slots[i])
		if info then secondary[#secondary + 1] = info end
	end
	local width = O.page:GetWidth()
	local half = floor((width - GAP) / 2)
	for i = 1, 2 do
		local card = O.cards[i] or BuildCard(i)
		card:ClearAllPoints()
		card:SetPoint("TOPLEFT", (i - 1) * (half + GAP), 0)
		card:SetSize(half, PRIMARY_H)
		FillCard(card, slots[i] and Read(slots[i]), true)
		card:Show()
	end
	local n = #secondary
	local each = n > 0 and floor((width - (n - 1) * GAP) / n) or 0
	for i = 1, n do
		local card = O.cards[2 + i] or BuildCard(2 + i)
		card:ClearAllPoints()
		card:SetPoint("TOPLEFT", O.page, "TOPLEFT", (i - 1) * (each + GAP), -(PRIMARY_H + GAP))
		card:SetPoint("BOTTOM", O.page, "BOTTOM")
		card:SetWidth(each)
		FillCard(card, secondary[i], false)
		card:Show()
	end
	for i = n + 3, #O.cards do O.cards[i]:Hide() end
	Place()
end

function ns.BuildOverview(page)
	W = ns.W
	O.page = page
	page:SetScript("OnShow", function() F.Call(Fill) end)
	page:SetScript("OnHide", function() if not InCombatLockdown() then Release() end end)
	page:SetScript("OnSizeChanged", function() F.Call(Fill) end)
end

ns:On("Skills", function() F.Call(Fill) end)
