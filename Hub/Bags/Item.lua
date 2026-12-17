--[[
	Bags - item buttons
	Two pools:
	  live   - Blizzard's ContainerFrameItemButtonTemplate, parented to a frame whose ID
	           is the bag, so clicks/drags/use run through Blizzard's own code.
	  cached - plain item buttons for offline characters; they can never act on real items.
	Buttons are recycled, never destroyed.
--]]

local _, F = ...
local ns = F.Hub
local T = F.Theme
local Skin = T.Skin
local Item = {}
ns.Item = Item

local BANK_CONTAINER = BANK_CONTAINER
local KEYRING_CONTAINER = KEYRING_CONTAINER or -2
local GetItemIcon = C_Item.GetItemIconByID or GetItemIcon
local GetContainerItemCooldown = C_Container.GetContainerItemCooldown
local GetContainerItemQuestInfo = C_Container.GetContainerItemQuestInfo
local SetItemButtonTexture, SetItemButtonCount, SetItemButtonDesaturated = SetItemButtonTexture, SetItemButtonCount, SetItemButtonDesaturated

local livePool, cachedPool = {}, {}
local liveCount = 0
local poolParent = CreateFrame("Frame")
poolParent:Hide()

local cooldownOf, questOf = {}, {} -- live button -> child regions (template names vary by client)
local templateOnEnter, templateUpdateTooltip = {}, {}
local linkOf = {} -- cached button -> hyperlink
local ours = {} -- every item button created here

Item.size = 37

-- The small texts drawn over the icons (item level, BoE, upgrade; BagExtras.lua's counter): the
-- theme's number over an icon (T.IconText: outlined, on the pixel grid), readable on any icon.
Item.overlaySize = 12
local COUNT_SIZE = 13 -- the stack count (bottom right)

local function OverlayText(button)
	local text = T.IconText(button:CreateFontString(nil, "OVERLAY"), Item.overlaySize)
	text:SetTextColor(T.RGBA("text"))
	return text
end


--[[ Slot background ]]--

-- The slot is a dark rounded well with a faint rim (the theme's "control" box), drawn behind
-- the icon: an empty slot shows it, an item covers it. The template's square slot frame goes
-- (only its look: the button and its scripts are untouched).
local function AddBackground(button)
	local _, rim = Skin.Box(button, "control")
	rim:SetDrawLayer("BACKGROUND", -5)
	local normal = button:GetNormalTexture()
	if normal then
		normal:SetAlpha(0)
	end
	local name = button:GetName()
	local icon = button.icon or button.Icon or (name and _G[name .. "IconTexture"])
	if icon then
		icon:SetTexCoord(0.07, 0.93, 0.07, 0.93) -- (without the border baked into the icon art)
	end
end

local colorOf = {} -- button -> bag type whose color tints the slot
local emptyOf = {} -- button -> the slot is empty

-- An empty slot of a profession/special bag: a soft wash of the bag type's colour over the
-- slot's empty art (the art covers our well, so a coloured well would only show at its edges
-- and read as a rim); the box itself, rim included, stays the theme's.
local SLOT_TINT_ALPHA = 0.22
local tintOf = {} -- button -> the wash texture
local function Tint(button)
	local tint = tintOf[button]
	if tint then return tint end
	tint = Skin.Sliced(button, "fill", "OVERLAY", -8)
	tint:SetPoint("TOPLEFT", 1, -1)
	tint:SetPoint("BOTTOMRIGHT", -1, 1)
	tint:SetBlendMode("ADD")
	tint:Hide()
	tintOf[button] = tint
	return tint
end

local function PaintSlot(button)
	if not button.fuiFill then return end
	Skin.SetState(button, "normal")
	local bagType = colorOf[button]
	if bagType and emptyOf[button] then
		local tint = Tint(button)
		tint:SetVertexColor(bagType.r, bagType.g, bagType.b, SLOT_TINT_ALPHA)
		tint:Show()
	elseif tintOf[button] then
		tintOf[button]:Hide()
	end
end

-- Colors the slot of a profession/special bag; nil restores a normal slot.
function Item:SetSlotColor(button, bagType)
	colorOf[button] = bagType or nil
	PaintSlot(button)
end

-- The view by type shows one empty slot per kind of bag with how many are free over it: the
-- theme's number over an icon, bigger than a stack count, only while that slot stays empty.
local FREE_SIZE = 16 -- (a stack count: COUNT_SIZE)
local freeOf, freeTextOf = {}, {} -- button -> free slots it stands for / its text

local function PaintFree(button)
	local count = emptyOf[button] and freeOf[button]
	local text = freeTextOf[button]
	if count and not text then
		text = T.IconText(button:CreateFontString(nil, "OVERLAY"), FREE_SIZE)
		text:SetTextColor(T.RGBA("text"))
		text:SetPoint("CENTER")
		freeTextOf[button] = text
	end
	if text then
		text:SetText(count or "")
		text:SetShown(count and true or false)
	end
end

-- count: the free slots this empty slot stands for; nil: a slot like the others.
function Item:SetFreeCount(button, count)
	freeOf[button] = count
	PaintFree(button)
end

local function UpdateTint(button, empty)
	if emptyOf[button] ~= empty then
		emptyOf[button] = empty
		PaintSlot(button)
		PaintFree(button)
	end
end


--[[ Quest and junk markers ]]--

-- Modern atlas when the client has it, a classic texture otherwise.
local function SetArt(texture, atlas, file)
	if atlas and C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(atlas) then
		texture:SetAtlas(atlas)
	else
		texture:SetTexture(file)
	end
end

local markersOf = {} -- button -> {glow, frame, bang, shade, coin}

local function AddMarkers(button)
	local markers = {}

	-- quest item: gold frame with a soft glow around the slot
	markers.glow = button:CreateTexture(nil, "OVERLAY", nil, 1)
	markers.glow:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
	markers.glow:SetBlendMode("ADD")
	markers.glow:SetVertexColor(T.RGBA("title", 0.7))
	markers.glow:SetPoint("CENTER")
	markers.glow:SetSize(Item.size * 1.75, Item.size * 1.75)

	markers.frame = button:CreateTexture(nil, "OVERLAY", nil, 2)
	markers.frame:SetTexture("Interface\\Common\\WhiteIconFrame")
	markers.frame:SetVertexColor(T.RGBA("title"))
	markers.frame:SetAllPoints()

	-- starts a quest: our gold "!" (a quest to take, as on the map) in the corner
	markers.bang = button:CreateTexture(nil, "OVERLAY", nil, 3)
	markers.bang:SetSize(18, 18)
	markers.bang:SetPoint("TOPLEFT", -3, 3)
	markers.bang:SetTexture(F.media .. "Map\\Media\\Pins\\quest_available")

	-- junk: darker icon and a gold coin in the corner
	markers.shade = button:CreateTexture(nil, "ARTWORK", nil, 1)
	markers.shade:SetPoint("TOPLEFT", 2, -2)
	markers.shade:SetPoint("BOTTOMRIGHT", -2, 2)
	markers.shade:SetColorTexture(T.RGBA("shadow", 0.5))

	markers.coin = button:CreateTexture(nil, "OVERLAY", nil, 3)
	markers.coin:SetSize(14, 14)
	markers.coin:SetPoint("TOPLEFT", 1, -1)
	SetArt(markers.coin, "coin-gold", "Interface\\MoneyFrame\\UI-GoldIcon")

	-- cannot be used by this character: red tint over the icon
	markers.unusable = button:CreateTexture(nil, "ARTWORK", nil, 2)
	markers.unusable:SetPoint("TOPLEFT", 2, -2)
	markers.unusable:SetPoint("BOTTOMRIGHT", -2, 2)
	markers.unusable:SetColorTexture(T.RGBA("danger", 0.38))

	-- new item: pulsing glow until the mouse passes over it
	markers.new = button:CreateTexture(nil, "OVERLAY", nil, 0)
	SetArt(markers.new, "bags-glow-white", "Interface\\Buttons\\UI-ActionButton-Border")
	markers.new:SetBlendMode("ADD")
	if markers.new:GetAtlas() then
		markers.new:SetAllPoints()
	else
		markers.new:SetPoint("CENTER")
		markers.new:SetSize(Item.size * 1.75, Item.size * 1.75)
	end
	local pulse = markers.new:CreateAnimationGroup()
	local fade = pulse:CreateAnimation("Alpha")
	fade:SetFromAlpha(1)
	fade:SetToAlpha(0.3)
	fade:SetDuration(0.8)
	pulse:SetLooping("BOUNCE")
	markers.pulse = pulse

	-- item level (top right) and "BoE" (bottom left)
	markers.level = OverlayText(button)
	markers.level:SetPoint("TOPRIGHT", -2, -2)
	markers.boe = OverlayText(button)
	markers.boe:SetPoint("BOTTOMLEFT", 2, 2)
	markers.boe:SetText(ns.L.BOE)
	markers.boe:SetTextColor(T.RGBA("text"))

	-- upgrade over the equipped item (bottom right: gear never stacks, so no count there)
	markers.upgrade = OverlayText(button)
	markers.upgrade:SetPoint("BOTTOMRIGHT", -1, 2)

	-- worth disenchanting (top left, where junk and quest marks never meet gear worth keeping)
	markers.disenchant = button:CreateTexture(nil, "OVERLAY", nil, 3)
	markers.disenchant:SetSize(14, 14)
	markers.disenchant:SetPoint("TOPLEFT", 1, -1)
	markers.disenchant:SetTexture("Interface\\Icons\\INV_Enchant_Disenchant")
	markers.disenchant:SetTexCoord(0.08, 0.92, 0.08, 0.92)

	-- locked (Alt+right-click, Bags/Merchant.lua's ns.ItemLock): our padlock in the same corner,
	-- where junk and the disenchant mark never show for a locked item
	markers.lock = button:CreateTexture(nil, "OVERLAY", nil, 4)
	markers.lock:SetSize(16, 16)
	markers.lock:SetPoint("TOPLEFT", 0, 0)
	markers.lock:SetTexture(F.media .. "Hub\\Media\\lock")

	for key, region in pairs(markers) do
		if key ~= "pulse" then
			region:Hide()
		end
	end
	markersOf[button] = markers
end

local function SetNewGlow(button, shown)
	local markers = markersOf[button]
	if not markers then return end
	markers.new:SetShown(shown)
	if shown and not markers.pulse:IsPlaying() then
		markers.pulse:Play()
	elseif not shown then
		markers.pulse:Stop()
	end
end


--[[ Item details: level, BoE, usability ]]--

local GetItemInfo = C_Item.GetItemInfo or GetItemInfo
local GetItemInfoInstant = C_Item.GetItemInfoInstant or GetItemInfoInstant
local GetDetailedItemLevelInfo = C_Item.GetDetailedItemLevelInfo or GetDetailedItemLevelInfo
local BIND_ON_EQUIP = Enum.ItemBind and Enum.ItemBind.OnEquip or 2

-- equippable slots where an item level means nothing
local NO_LEVEL = {
	INVTYPE_BAG = true, INVTYPE_QUIVER = true, INVTYPE_TABARD = true, INVTYPE_BODY = true,
	INVTYPE_AMMO = true, INVTYPE_NON_EQUIP = true, INVTYPE_NON_EQUIP_IGNORE = true,
}

local function EquipLocation(link)
	local equipLoc = select(4, GetItemInfoInstant(link))
	return equipLoc and equipLoc ~= "" and equipLoc or nil
end

-- Item level of gear, nil for everything else.
local function ItemLevel(link)
	local equipLoc = EquipLocation(link)
	if not equipLoc or NO_LEVEL[equipLoc] then return end
	local level = GetDetailedItemLevelInfo and GetDetailedItemLevelInfo(link) or select(4, GetItemInfo(link))
	return level and level > 1 and level or nil
end

local function IsBindOnEquip(link)
	return EquipLocation(link) ~= nil and select(14, GetItemInfo(link)) == BIND_ON_EQUIP
end

-- An item is unusable when its tooltip shows a red restriction line (class, level,
-- armor or weapon skill, profession...). Cached per link; reset on level/skill changes.
local unusable = {}

local function IsRed(color)
	return color and color.r > 0.9 and color.g < 0.25 and color.b < 0.25
end

local function ScanUnusable(link)
	local data = C_TooltipInfo.GetHyperlink(link)
	if not data or not data.lines then return nil end
	-- only one line: an item with nothing more to say, or one the client does not know yet
	-- ("retrieving..."), which gets no answer to keep
	if #data.lines < 2 then
		if GetItemInfo(link) then return false end
		return nil
	end
	for i = 2, #data.lines do -- line 1 is the name
		local line = data.lines[i]
		if IsRed(line.leftColor) or IsRed(line.rightColor) then
			return true
		end
	end
	return false
end

function Item:IsUnusable(link)
	local result = unusable[link]
	if result == nil and C_TooltipInfo and C_TooltipInfo.GetHyperlink then
		local ok, value = pcall(ScanUnusable, link)
		if ok and value ~= nil then
			unusable[link] = value
			result = value
		end
	end
	return result or false
end

function Item:ResetUsability()
	wipe(unusable)
end

-- Upgrade percentage: only for this character's own items, compared with what it wears.
local function UpdateUpgrade(markers, link, unusableItem, settings)
	local text, r, g, b
	if settings.upgrade and link and not unusableItem then
		local result = ns.Upgrade:Compare(link)
		if not (settings.upgradeOnly and (type(result) ~= "number" or result <= 0.5) and result ~= "new") then
			text, r, g, b = ns.Upgrade:Format(result)
		end
	end
	if text then
		markers.upgrade:SetText(text)
		markers.upgrade:SetTextColor(r, g, b)
	end
	markers.upgrade:SetShown(text ~= nil)
end

-- Level, BoE and usability markers shared by live and cached buttons.
local function UpdateDetails(button, link, quality, isBound, settings, live)
	local markers = markersOf[button]
	if not markers then return end

	local level = settings.itemLevel and link and ItemLevel(link)
	if level then
		local color = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality or 1]
		markers.level:SetText(level)
		if color then
			markers.level:SetTextColor(color.r, color.g, color.b)
		else
			markers.level:SetTextColor(T.RGBA("text"))
		end
	end
	markers.level:SetShown(level ~= nil)
	markers.boe:SetShown(settings.boe and link and isBound == false and IsBindOnEquip(link) or false)
	local unusableItem = link and Item:IsUnusable(link)
	-- (read as the character playing: on another character's bags it would be wrong)
	markers.unusable:SetShown(settings.unusable and live and unusableItem or false)
	UpdateUpgrade(markers, live and link, unusableItem, settings)
	-- only the character's own items: offline views may belong to another character
	local disenchant = live and link and (quality or 0) >= 2 and not markers.coin:IsShown()
		and not markers.bang:IsShown() and not markers.lock:IsShown()
		and ns.Disenchant and ns.Disenchant:IsWorth(link, unusableItem)
	markers.disenchant:SetShown(disenchant or false)
end

-- quest: nil, "item" (used by a quest) or "start" (starts a quest); locked: the item's lock
local function UpdateMarkers(button, junk, quest, locked)
	local markers = markersOf[button]
	if not markers then return end
	markers.glow:SetShown(quest ~= nil)
	markers.frame:SetShown(quest ~= nil)
	markers.bang:SetShown(quest == "start")
	markers.shade:SetShown(junk)
	markers.coin:SetShown(junk and quest == nil)
	markers.lock:SetShown(locked and quest ~= "start" or false)
end


--[[ Tooltips for slots the bag API cannot describe (bank main slots, keyring) ]]--

local function InventorySlotFor(bag, slot)
	if bag == BANK_CONTAINER and BankButtonIDToInvSlotID then
		return BankButtonIDToInvSlotID(slot)
	elseif bag == KEYRING_CONTAINER and KeyRingButtonIDToInvSlotID then
		return KeyRingButtonIDToInvSlotID(slot)
	end
end

local function InventorySlotOnEnter(self)
	local invSlot = InventorySlotFor(self:GetParent():GetID(), self:GetID())
	GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
	if invSlot then
		GameTooltip:SetInventoryItem("player", invSlot)
	end
	GameTooltip:Show()
	CursorUpdate(self)
end


--[[ Live buttons ]]--

-- The live slots drawn with a quest mark: what a change in the quest log can redraw (an item that
-- starts a quest stops showing the "!" once the quest is taken).
local questMarkOf = {}

function Item:HasQuestMark(button)
	return questMarkOf[button] == true
end

-- Alt+left-click marks an item as junk (or keeps a gray item); Alt+right-click locks it
-- (Bags/Merchant.lua). With Alt held the template takes the click as a modified one
-- (OnModifiedClick: links, dress up, split), so neither uses, equips nor sells the item.
-- Once seen, a new item stops glowing.
local function LiveOnLeave(self)
	local bag, slot = self:GetParent():GetID(), self:GetID()
	if C_NewItems and C_NewItems.IsNewItem(bag, slot) then
		C_NewItems.RemoveNewItem(bag, slot)
	end
	SetNewGlow(self, false)
end

local function LiveOnClick(self, mouse)
	if not IsAltKeyDown() or IsShiftKeyDown() or IsControlKeyDown() then return end
	if mouse == "LeftButton" then
		ns.Merchant:ToggleJunk(self:GetParent():GetID(), self:GetID())
	elseif mouse == "RightButton" then
		ns.ItemLock:Toggle(self:GetParent():GetID(), self:GetID())
	end
end

local function CreateLive()
	liveCount = liveCount + 1
	local name = "ForeverHubItem" .. liveCount
	local button = CreateFrame("ItemButton", name, poolParent, "ContainerFrameItemButtonTemplate")
	-- the template anchors it to its first parent; the window places it itself
	button:ClearAllPoints()

	-- the template registers per-button events we do not need: the window drives updates
	button:SetScript("OnEvent", nil)
	button:SetScript("OnShow", nil)

	cooldownOf[button] = button.Cooldown or _G[name .. "Cooldown"]
	questOf[button] = button.IconQuestTexture or _G[name .. "IconQuestTexture"]
	templateOnEnter[button] = button:GetScript("OnEnter")
	templateUpdateTooltip[button] = button.UpdateTooltip

	for _, key in ipairs({"BattlepayItemTexture", "NewItemTexture", "UpgradeIcon", "ItemContextOverlay", "ItemSlotBackground"}) do
		if button[key] then
			button[key]:Hide()
		end
	end
	AddBackground(button)
	AddMarkers(button)
	T.IconText(button.Count or _G[name .. "Count"], COUNT_SIZE)
	button:HookScript("OnClick", LiveOnClick)
	button:HookScript("OnLeave", LiveOnLeave) -- OnEnter is swapped for bank/keyring slots, OnLeave never is
	ours[button] = true
	return button
end

-- A tooltip (or the stack split frame) anchored to one of our buttons can make the
-- client refuse to re-anchor that button ("anchor family connection"), so they are
-- detached before a relayout.
function Item:DetachFromButtons()
	for _, tooltip in ipairs({GameTooltip, ItemRefTooltip}) do
		local owner = tooltip and tooltip:GetOwner()
		if owner and ours[owner] then
			tooltip:Hide()
			tooltip:ClearAllPoints()
		end
	end
	local split = StackSplitFrame
	if split and split:IsShown() and ours[split.owner] then
		split:Hide()
	end
end

-- Creates buttons ahead of time (out of combat) so opening windows never hitches.
function Item:Prewarm(count)
	while liveCount < count do
		livePool[#livePool + 1] = CreateLive()
	end
end

function Item:AcquireLive(holder, slot)
	local button = tremove(livePool) or CreateLive()
	button:SetParent(holder)
	button:SetID(slot)

	local bag = holder:GetID()
	if InventorySlotFor(bag, slot) then
		button:SetScript("OnEnter", InventorySlotOnEnter)
		button.UpdateTooltip = InventorySlotOnEnter
	elseif button:GetScript("OnEnter") ~= templateOnEnter[button] then
		button:SetScript("OnEnter", templateOnEnter[button])
		button.UpdateTooltip = templateUpdateTooltip[button]
	end

	button:Show()
	return button
end

function Item:ReleaseLive(button)
	button:Hide()
	button:ClearAllPoints()
	button:SetParent(poolParent)
	questMarkOf[button] = nil
	Item:SetSlotColor(button, nil)
	Item:SetFreeCount(button, nil)
	livePool[#livePool + 1] = button
end

function Item:UpdateLive(button, bag, slot, info, settings)
	SetItemButtonTexture(button, info and info.iconFileID or nil) -- (nil: the slot's well shows)
	SetItemButtonCount(button, info and info.stackCount or 0)
	UpdateTint(button, not info)
	Item:UpdateBorder(button, info and info.quality, info and info.hyperlink, info and info.isBound, settings)

	-- the template's own small markers are replaced by ours
	if button.JunkIcon then
		button.JunkIcon:Hide()
	end
	if questOf[button] then
		questOf[button]:Hide()
	end

	local quest
	if settings.questIcon and info then
		local questInfo = GetContainerItemQuestInfo(bag, slot)
		if questInfo and questInfo.questID and not questInfo.isActive then
			quest = "start"
		elseif questInfo and (questInfo.questID or questInfo.isQuestItem) then
			quest = "item"
		end
	end
	if quest then
		SetItemButtonQuality(button, nil) -- the gold quest frame replaces the quality border
	end
	questMarkOf[button] = quest and true or nil
	UpdateMarkers(button, settings.junkIcon and ns.Merchant:IsJunk(info) or false, quest,
		info and ns.ItemLock:IsLocked(info.itemID))
	UpdateDetails(button, info and info.hyperlink, info and info.quality, info and info.isBound or false, settings, true)
	SetNewGlow(button, settings.newGlow and info and C_NewItems and C_NewItems.IsNewItem(bag, slot) or false)

	Item:UpdateCooldown(button, bag, slot, info)
end

-- Items with a "Use:" effect (the only ones with a cooldown); unknown until the item is cached.
local GetItemSpell = C_Item and C_Item.GetItemSpell or GetItemSpell
local hasUse = {}
local function HasUse(itemID)
	if not itemID or not GetItemSpell then return true end
	local known = hasUse[itemID]
	if known == nil then
		if GetItemSpell(itemID) then
			known = true
		elseif C_Item.IsItemDataCachedByID and C_Item.IsItemDataCachedByID(itemID) then
			known = false
		else
			return true -- not loaded yet: ask again next time
		end
		hasUse[itemID] = known
	end
	return known
end

function Item:UpdateCooldown(button, bag, slot, info)
	local cooldown = cooldownOf[button]
	if not cooldown then return end
	if info and HasUse(info.itemID) then
		local start, duration, enable = GetContainerItemCooldown(bag, slot)
		CooldownFrame_Set(cooldown, start, duration, enable)
	else
		cooldown:Hide()
	end
end


--[[ Cached buttons ]]--

local function CachedOnEnter(self)
	local link = linkOf[self]
	if not link then return end
	GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
	GameTooltip:SetHyperlink(link)
	GameTooltip:Show()
end

local function CachedOnClick(self)
	local link = linkOf[self]
	if link then
		HandleModifiedItemClick(link)
	end
end

local function HideTooltip()
	GameTooltip:Hide()
end

function Item:AcquireCached(parent)
	local button = tremove(cachedPool)
	if not button then
		button = CreateFrame("ItemButton", nil, parent)
		button:SetSize(Item.size, Item.size)
		button:SetScript("OnEnter", CachedOnEnter)
		button:SetScript("OnLeave", HideTooltip)
		button:SetScript("OnClick", CachedOnClick)
		AddBackground(button)
		AddMarkers(button)
		ours[button] = true
	else
		button:SetParent(parent)
	end
	button:Show()
	return button
end

function Item:ReleaseCached(button)
	button:Hide()
	button:ClearAllPoints()
	button:SetParent(poolParent)
	Item:SetSlotColor(button, nil)
	Item:SetFreeCount(button, nil)
	linkOf[button] = nil
	cachedPool[#cachedPool + 1] = button
end

function Item:UpdateCached(button, quality, count, link, settings)
	linkOf[button] = link
	SetItemButtonTexture(button, link and GetItemIcon(link) or nil)
	SetItemButtonCount(button, count or 0)
	UpdateTint(button, not link)
	Item:UpdateBorder(button, quality, link, false, settings)

	local itemID = link and tonumber(link:match("item:(%d+)"))
	local junk = settings.junkIcon and itemID and ns.Merchant:IsJunk({itemID = itemID, quality = quality}) or false
	UpdateMarkers(button, junk, nil, itemID and ns.ItemLock:IsLocked(itemID))
	UpdateDetails(button, link, quality, nil, settings) -- binding state is unknown offline: no "BoE"
	SetNewGlow(button, false)
end


--[[ Shared ]]--

function Item:UpdateBorder(button, quality, link, isBound, settings)
	if settings.qualityBorder and quality and quality >= 2 then
		SetItemButtonQuality(button, quality, link, false, isBound)
	else
		SetItemButtonQuality(button, nil)
	end
end

-- Dims items that do not match the search (and locked items, like Blizzard does).
function Item:SetMatch(button, matches, locked)
	button:SetAlpha(matches and 1 or 0.3)
	SetItemButtonDesaturated(button, locked or not matches)
end
