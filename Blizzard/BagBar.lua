--[[
	ForeverUI - BagBar: the compact bag bar on the HUD (see Blizzard/Core.lua for the rules)

	One option, "bagcompact" (live): only the backpack stays next to the micro menu, in our
	painted icon, with what the bags hold at a glance and a key ring button of ours beside it.
	Blizzard/HudBars.lua still gives the buttons their box; this file adds on top of it.

	  * one bag: Camelot's bar has no expand toggle (BagsBar hideExpandToggle: the console
	    variable expandBagBar folds nothing there) and the reagent bag never folds anyway. So the
	    slots (CharacterBag0..3Slot, CharacterReagentBag0Slot) and the game's key ring
	    (KeyRingButton) are hidden while folded, as the game's own fold does
	    (BaseBagSlotButtonMixin:SetBarExpanded is SetShown; alpha 0 did not hold on them);
	    shown again by the game they are hidden again at once. With an item on the cursor (the
	    cursor types the game's MainMenuBarBagManager expands for: Item, Merchant, GuildBank;
	    CURSOR_CHANGED) we show the ones we hid, so a bag can be dropped on its slot, and our key
	    ring steps aside. BagsBar.Layout only places the slots shown: one that ran while they
	    were hidden (Edit Mode) leaves them on the old chain, so they are chained again as the
	    game does when they come back. The arrow (BagBarExpandToggle) is held at alpha 0 while on
	  * our icon (Media/Bags/bag_backpack) on a frame of ours over MainMenuBarBackpackButton;
	    the game's icon is held at alpha 0
	  * a thin gauge along the icon's bottom: used / total slots of the normal bags (the
	    backpack and bags 1-4 with no family; the reagent bag, quivers, soul and profession
	    bags apart, in the tooltip). Cyan, gold past 80%, red when full. Over it the free
	    slots in the icon text with its dark tag, in place of the game's "(22)" (FreeSlots,
	    held at alpha 0); shown when the game's "show free bag slots" is on
	  * a key ring button of ours (never the game's KeyRingButton, folded with the slots)
	    next to the backpack, on the side the bags open to, over the arrow's place (its frame
	    level above the arrow: the hidden arrow takes no click there). Full colour with keys
	    in the ring, grey and faint without. Click: our inventory window (Hub/Bags) with the
	    key ring's slots in focus for a moment (the others dimmed, as when the mouse is on a
	    bag of the window's bag bar); again while it is open: closed. Without our bag window:
	    the game's key ring bag
	  * loot: when the bags hold more than at the last BAG_UPDATE_DELAYED (stack counts; a bag
	    swapped only takes the new count), our icon bounces and a cyan glow flashes; when the
	    normal bags become full, a red glow pulses three times (the gauge stays red)
	  * tooltip: after the game's (its OnEnterInternal, followed: the tooltip's update calls
	    it again every moment through UpdateTooltip, a HookScript on OnEnter would lose our
	    lines), free / total per kind of bag (the counts of the last bag update), the gold, how
	    many items are new (read at most once a second)
	  * right-click sorts (as our bag window's sort button: Hub/Bags Bags:Sort). The game's
	    backpack takes every button and toggles the bags on right-click as on left-click, so
	    the window stays open after a right-click (opened again when that click closed it).
	    Not with an item on the cursor (it goes into the backpack), a modifier or in combat;
	    not at all if the backpack is ever protected

	Taint: our textures and frames are made on the backpack but kept in locals (no field is
	written on the game's frames); hooks are hooksecurefunc / HookScript only (BagsBar.Layout,
	the backpack's OnEnterInternal, OnMouseDown and OnClick, the SetAlpha of the regions held
	hidden); the game's art only gets alpha (the folded bag slots, plain ItemButtons, never protected, are
	hidden as the game's own fold does, and chained again as its Layout does after an Edit Mode
	change while hidden); nothing else of the game's is shown, hidden, moved or sized.
--]]

local _, F = ...
local T = F.Theme
local Kit = F.SkinKit

F.AddStrings({
	OPT_SKIN_BAGCOMPACT = "Compact bag bar",
	OPT_SKIN_BAGCOMPACT_TIP = "Only the backpack next to the menu (the game folds its bag slots away), in our icon with a gauge of how full the bags are and the free slots, our key ring button beside it, a bounce when loot comes in and a red pulse when the bags fill up. Its tooltip shows each kind of bag, your gold and the new items; right-click sorts. Off: the game's bag bar as it was.",
	COMPACTBAG_NORMAL = "Bags",
	COMPACTBAG_REAGENT = "Reagent bag",
	COMPACTBAG_AMMO = "Quiver and ammo",
	COMPACTBAG_SOUL = "Soul bags",
	COMPACTBAG_PROFESSION = "Profession bags",
	COMPACTBAG_MONEY = "Gold",
	COMPACTBAG_NEW = "New items",
	COMPACTBAG_SORT = "Right-click: sort the bags",
	COMPACTBAG_KEYRING = "Key ring",
	COMPACTBAG_KEYS = "Keys",
	COMPACTBAG_NO_KEYS = "No keys yet",
	COMPACTBAG_KEYRING_HINT = "Click: open the bags at the key ring",
}, {
	OPT_SKIN_BAGCOMPACT = "Barra de bolsas compacta",
	OPT_SKIN_BAGCOMPACT_TIP = "Só a mochila ao lado do menu (o jogo recolhe os espaços de bolsa), no nosso ícone com um medidor de quão cheias estão as bolsas e os espaços livres, o nosso botão do chaveiro ao lado, um pulo quando chega saque e um pulso vermelho quando as bolsas enchem. A dica mostra cada tipo de bolsa, o seu ouro e os itens novos; o botão direito organiza. Desligado: a barra de bolsas do jogo como era.",
	COMPACTBAG_NORMAL = "Bolsas",
	COMPACTBAG_REAGENT = "Bolsa de reagentes",
	COMPACTBAG_AMMO = "Aljava e munição",
	COMPACTBAG_SOUL = "Bolsas de almas",
	COMPACTBAG_PROFESSION = "Bolsas de profissão",
	COMPACTBAG_MONEY = "Ouro",
	COMPACTBAG_NEW = "Itens novos",
	COMPACTBAG_SORT = "Botão direito: organizar as bolsas",
	COMPACTBAG_KEYRING = "Chaveiro",
	COMPACTBAG_KEYS = "Chaves",
	COMPACTBAG_NO_KEYS = "Nenhuma chave ainda",
	COMPACTBAG_KEYRING_HINT = "Clique: abrir as bolsas no chaveiro",
})

local L = F.L

local BagBar = {}

local ICON_BACKPACK = F.media .. "Media\\Bags\\bag_backpack"
local ICON_KEYRING = F.media .. "Media\\Bags\\bag_keyring"
local ICON_INSET = 2 -- our icon inside the backpack's rect
local GAUGE_H, GAUGE_INSET, GAUGE_BOTTOM = 3, 4, 3 -- the gauge: height, from the sides, from the bottom
local TEXT_SIZE = 11
local WARN_RATIO = 0.8 -- gold past this share of the slots used
local KEYRING_RATIO, KEYRING_MIN = 0.55, 16 -- our key ring's box: share of the backpack's height
local KEYRING_GAP = 3
local KEYRING_FAINT = 0.45 -- its alpha without keys
local KEYRING_FOCUS = 3 -- seconds the key ring's slots stay in focus in our window
local BOUNCE_SCALE, BOUNCE_TIME = 1.18, 0.12
local PULSES = 3
local GLOW_SPREAD = 8
local NEW_EVERY = 1 -- seconds between two reads of the new items for the tooltip

local KEYRING_CONTAINER = KEYRING_CONTAINER or -2
local NORMAL_LAST = NUM_BAG_SLOTS or 4
local REAGENT_BAG = (Enum.BagIndex and Enum.BagIndex.ReagentBag)
	or ((NUM_TOTAL_EQUIPPED_BAG_SLOTS or NORMAL_LAST) > NORMAL_LAST and NORMAL_LAST + 1) or nil
local FAMILY_AMMO, FAMILY_SOUL = 0x0003, 0x0004 -- quiver (arrows) | ammo pouch (bullets); soul shards

local C_Container = C_Container
local GetContainerNumSlots, GetContainerNumFreeSlots = C_Container.GetContainerNumSlots, C_Container.GetContainerNumFreeSlots
local GetContainerItemInfo = C_Container.GetContainerItemInfo

local backpack -- MainMenuBarBackpackButton
local fx, icon, track, fill, freeText, freeTag, flash, alert, bounce, flashAnim, pulseAnim
local keyring, keyIcon, keyFill
local built, on = false, false
local held, collapsedHeld = false, false -- the game's art held at alpha 0 (on / on and folded)
local fillAlpha = F.Skins.defaults.buttonAlpha
local hooked = setmetatable({}, {__mode = "k"}) -- regions whose SetAlpha we follow

local counts = {}
local KINDS = {"normal", "reagent", "ammo", "soul", "profession"}
for _, kind in ipairs(KINDS) do counts[kind] = {free = 0, total = 0} end
local lastItems, lastSlots, wasFull, scanned = 0, 0, false, false
local ratio, full = 0, false
local cursorExpands = false -- an item (or a merchant's, a guild bank's) on the cursor
local relaidFolded = false -- BagsBar.Layout ran while the slots were hidden
local newCount, newAt = 0, -math.huge


--[[ Reading the bags ]]--

local function Num(value)
	value = F.Readable(value, 0)
	return type(value) == "number" and value or 0
end

local function Slots(bag)
	local ok, slots = pcall(GetContainerNumSlots, bag)
	return ok and Num(slots) or 0
end

local function Free(bag)
	local ok, free, family = pcall(GetContainerNumFreeSlots, bag)
	if not ok then return 0, 0 end
	return Num(free), Num(family)
end

-- A kind the Hub's bag window knows by the bag's name (ns.BagData:GetBagType) when the client
-- reports no family: the same count as that window's footer.
local NAMED_KIND = {quiver = "ammo", ammo = "ammo", soul = "soul"}
local function NamedKind(bag)
	local data = F.Hub and F.Hub.BagData
	if bag <= 0 or not (data and data.GetBagType and C_Container.ContainerIDToInventoryID) then return nil end
	local ok, inv = pcall(C_Container.ContainerIDToInventoryID, bag)
	local link = ok and inv and GetInventoryItemLink("player", inv)
	local bagType = link and data:GetBagType(bag, 0, link)
	if not bagType then return nil end
	return NAMED_KIND[bagType.key] or "profession"
end

local function KindOf(bag, family)
	if bag == REAGENT_BAG then return "reagent" end
	if family == 0 then return NamedKind(bag) or "normal" end
	if bit.band(family, FAMILY_AMMO) ~= 0 then return "ammo" end
	if bit.band(family, FAMILY_SOUL) ~= 0 then return "soul" end
	return "profession"
end

local function ItemsIn(bag, slots)
	local items = 0
	for slot = 1, slots do
		local info = GetContainerItemInfo(bag, slot)
		if type(info) == "table" then
			local count = Num(info.stackCount)
			items = items + (count > 0 and count or 1)
		end
	end
	return items
end

-- counts[kind] = free / total; returns the items held (stack counts, when withItems) and the
-- slots in all
local function Scan(withItems)
	for _, kind in ipairs(KINDS) do counts[kind].free, counts[kind].total = 0, 0 end
	local items, slotsAll = 0, 0
	local last = REAGENT_BAG and math.max(REAGENT_BAG, NORMAL_LAST) or NORMAL_LAST
	for bag = 0, last do
		local slots = Slots(bag)
		if slots > 0 then
			local free, family = Free(bag)
			local entry = counts[KindOf(bag, family)]
			entry.free, entry.total = entry.free + free, entry.total + slots
			slotsAll = slotsAll + slots
			if withItems then items = items + ItemsIn(bag, slots) end
		end
	end
	return items, slotsAll
end

local function KeyCount()
	local slots = Slots(KEYRING_CONTAINER)
	if slots <= 0 then return nil, 0 end
	local free = Free(KEYRING_CONTAINER)
	return slots - free, slots
end

local function HasKeys()
	local used = KeyCount()
	if used then return used > 0 end
	return (HasKey and HasKey()) and true or false
end

local function NewItems()
	if not (C_NewItems and C_NewItems.IsNewItem) then return 0 end
	local new = 0
	local last = REAGENT_BAG and math.max(REAGENT_BAG, NORMAL_LAST) or NORMAL_LAST
	for bag = 0, last do
		for slot = 1, Slots(bag) do
			if C_NewItems.IsNewItem(bag, slot) then new = new + 1 end
		end
	end
	return new
end

local function StateColor()
	if full then return "danger" end
	if ratio > WARN_RATIO then return "gold" end
	return "accent"
end


--[[ The game's art held out of sight ]]--

local function HoldWhileOn(region, alpha)
	if held and alpha ~= 0 then region:SetAlpha(0) end
end

local function Follow(region, hold)
	if not Kit.IsFrame(region) or hooked[region] then return end
	hooked[region] = true
	hooksecurefunc(region, "SetAlpha", hold)
end

local function GameIcon()
	return backpack.icon or _G[(backpack:GetName() or "") .. "IconTexture"]
end

-- hidden while folded: the bag slots and the game's key ring (ours stands in for it)
local SLOT_NAMES = {"CharacterBag0Slot", "CharacterBag1Slot", "CharacterBag2Slot", "CharacterBag3Slot",
	"CharacterReagentBag0Slot", "KeyRingButton"}

local hiddenSlots = setmetatable({}, {__mode = "k"}) -- the slots we hid (shown again by us only)

-- a slot the game shows while folded: hidden again
local function KeepFolded(slot, shown)
	if collapsedHeld and shown ~= false and slot:IsShown() and not slot:IsProtected() then
		hiddenSlots[slot] = true
		slot:Hide()
	end
end

local function FoldedSlots()
	local slots = {}
	for _, name in ipairs(SLOT_NAMES) do
		if Kit.IsFrame(_G[name]) then slots[#slots + 1] = _G[name] end
	end
	return slots
end

-- held at alpha 0 while on: the backpack's icon, its free slots, the arrow
local function HeldRegions()
	local always = {}
	for _, region in pairs({GameIcon(), backpack.FreeSlots, _G.BagBarExpandToggle}) do
		always[#always + 1] = region -- (pairs: one missing leaves no hole)
	end
	return always
end

local heldRegions, foldedSlots -- (resolved once, when built)

-- The slots chained again as BagsBar.Layout chains the shown ones (it skipped them while hidden).
local function Rechain()
	local bar, manager = _G.BagsBar, _G.MainMenuBarBagManager
	if not (Kit.IsFrame(bar) and type(bar.GetBagButtonAnchorPoints) == "function"
		and type(manager) == "table" and type(manager.EnumerateBagButtons) == "function") then return end
	local point, relativePoint, x, y = bar:GetBagButtonAnchorPoints()
	local anchor = (bar.ShouldShowExpandToggle and bar:ShouldShowExpandToggle()) and _G.BagBarExpandToggle or backpack
	for _, button in manager:EnumerateBagButtons() do
		if button ~= backpack and button:IsShown() then
			if not button:IsProtected() then
				button:ClearAllPoints()
				button:SetPoint(point, anchor, relativePoint, x, y)
			end
			anchor = button
		end
	end
end


--[[ Our pieces ]]--

-- the slots come back while an item is on the cursor (to take a bag)
local EXPANDING_CURSORS = {}
if Enum and Enum.UICursorType then
	for _, name in ipairs({"Item", "Merchant", "GuildBank"}) do
		local value = Enum.UICursorType[name]
		if value ~= nil then EXPANDING_CURSORS[value] = true end
	end
end

local function BarExpanded()
	return cursorExpands
end

local function PaintGauge()
	if not fill then return end
	local width = track:GetWidth() or 0
	local used = width * ratio
	fill:SetWidth(used > 0.5 and used or 0.5)
	fill:SetShown(ratio > 0)
	fill:SetVertexColor(T.RGBA(StateColor()))
	freeText:SetText(counts.normal.free)
	freeText:SetTextColor(T.RGBA(full and "danger" or "text"))
	local shown = C_CVar and C_CVar.GetCVar and C_CVar.GetCVar("displayFreeBagSlots") ~= "0"
	freeText:SetShown(shown and counts.normal.total > 0)
	freeTag:SetShown(freeText:IsShown())
end

local function PaintKeyring()
	if not keyring then return end
	local keys = HasKeys()
	keyIcon:SetDesaturated(not keys)
	keyring:SetAlpha(keys and 1 or KEYRING_FAINT)
	keyFill:SetVertexColor(T.RGBA("control", fillAlpha))
end

-- our key ring next to the backpack, on the side the bags open to (over the arrow's place)
local function PlaceKeyring()
	if not keyring then return end
	local height = backpack:GetHeight() or 0
	local size = math.max(KEYRING_MIN, math.floor(height * KEYRING_RATIO + 0.5))
	keyring:SetSize(size, size)
	keyring:ClearAllPoints()
	local bar = _G.BagsBar
	local horizontal, forward = true, false -- forward: right or down
	if type(bar) == "table" and bar.IsHorizontal and bar:IsHorizontal() ~= nil then
		horizontal = bar:IsHorizontal() and true or false
		if horizontal then
			forward = not bar:IsDirectionLeft()
		else
			forward = not bar:IsDirectionUp()
		end
	end
	if horizontal then
		if forward then
			keyring:SetPoint("LEFT", backpack, "RIGHT", KEYRING_GAP, 0)
		else
			keyring:SetPoint("RIGHT", backpack, "LEFT", -KEYRING_GAP, 0)
		end
	elseif forward then
		keyring:SetPoint("TOP", backpack, "BOTTOM", 0, -KEYRING_GAP)
	else
		keyring:SetPoint("BOTTOM", backpack, "TOP", 0, KEYRING_GAP)
	end
	local level = backpack:GetFrameLevel()
	for _, other in ipairs({_G.BagBarExpandToggle, _G.KeyRingButton}) do
		if Kit.IsFrame(other) and other.GetFrameLevel then level = math.max(level, other:GetFrameLevel()) end
	end
	keyring:SetFrameLevel(level + 3)
end

-- What shows of ours and of the game's, from on and whether the bar is open now.
local function ApplyState()
	if not built then return end
	local expanded = on and BarExpanded()
	held, collapsedHeld = on, on and not expanded
	for _, region in ipairs(heldRegions) do
		if Kit.IsFrame(region) then region:SetAlpha(held and 0 or 1) end
	end
	local shownAgain = false
	for _, slot in ipairs(foldedSlots) do
		if not slot:IsProtected() then
			if collapsedHeld then
				if slot:IsShown() then hiddenSlots[slot] = true end
				slot:Hide()
			elseif hiddenSlots[slot] then
				hiddenSlots[slot] = nil
				slot:Show()
				shownAgain = true
			end
		end
	end
	if shownAgain and relaidFolded then
		relaidFolded = false
		Rechain()
	end
	fx:SetShown(on)
	keyring:SetShown(on and not expanded)
	if on then PlaceKeyring() end
end

local function Update()
	if not (built and on) then return end
	local items, slotsAll = Scan(true)
	local normal = counts.normal
	ratio = normal.total > 0 and (normal.total - normal.free) / normal.total or 0
	full = normal.total > 0 and normal.free == 0
	PaintGauge()
	PaintKeyring()
	if scanned then
		if slotsAll == lastSlots and items > lastItems and not bounce:IsPlaying() then
			bounce:Play()
			flashAnim:Stop()
			flashAnim:Play()
		end
		if full and not wasFull then
			pulseAnim:Stop()
			pulseAnim:Play()
		end
	end
	lastItems, lastSlots, wasFull, scanned = items, slotsAll, full, true
end

local function QueueUpdate()
	if on then F:NextFrame("bagbar-compact", Update) end
end

-- A glow of ours (a frame: its alpha is what the animations move) over the backpack.
local function GlowFrame(color)
	local frame = CreateFrame("Frame", nil, fx)
	frame:SetAllPoints(fx)
	frame:SetAlpha(0)
	local glow = frame:CreateTexture(nil, "ARTWORK")
	glow:SetTexture(T.Texture("glow"))
	glow:SetPoint("TOPLEFT", -GLOW_SPREAD, GLOW_SPREAD)
	glow:SetPoint("BOTTOMRIGHT", GLOW_SPREAD, -GLOW_SPREAD)
	glow:SetBlendMode("ADD")
	glow:SetVertexColor(T.RGBA(color))
	return frame
end

local function Fade(group, from, to, seconds, order)
	local alpha = group:CreateAnimation("Alpha")
	alpha:SetFromAlpha(from)
	alpha:SetToAlpha(to)
	alpha:SetDuration(seconds)
	alpha:SetOrder(order)
	return alpha
end

local function BuildAnimations()
	-- the bounce: one scale out, played back (BOUNCE), stopped once it is home
	bounce = icon:CreateAnimationGroup()
	local scale = bounce:CreateAnimation("Scale")
	if scale.SetScaleFrom then
		scale:SetScaleFrom(1, 1)
		scale:SetScaleTo(BOUNCE_SCALE, BOUNCE_SCALE)
	else
		scale:SetFromScale(1, 1)
		scale:SetToScale(BOUNCE_SCALE, BOUNCE_SCALE)
	end
	if scale.SetOrigin then scale:SetOrigin("CENTER", 0, 0) end
	scale:SetDuration(BOUNCE_TIME)
	if scale.SetSmoothing then scale:SetSmoothing("OUT") end
	bounce:SetLooping("BOUNCE")
	bounce:SetScript("OnLoop", function(self, state)
		if state == "FORWARD" then self:Stop() end -- (back at its size)
	end)

	flash = GlowFrame("accent")
	flashAnim = flash:CreateAnimationGroup()
	Fade(flashAnim, 0, 0.9, 0.12, 1)
	Fade(flashAnim, 0.9, 0, 0.5, 2)

	alert = GlowFrame("danger")
	pulseAnim = alert:CreateAnimationGroup()
	Fade(pulseAnim, 0, 1, 0.3, 1)
	Fade(pulseAnim, 1, 0, 0.45, 2)
	pulseAnim:SetLooping("REPEAT")
	local loops = 0
	pulseAnim:SetScript("OnPlay", function() loops = 0 end)
	pulseAnim:SetScript("OnLoop", function(self)
		loops = loops + 1
		if loops >= PULSES then self:Stop() end -- (at a loop's end the glow is out: no jump)
	end)
end


--[[ Key ring ]]--

local function OpenKeyring(button)
	local hub = F.Hub
	local Bags = hub and hub.Bags
	if Bags and Bags.active then
		local frame = Bags:GetFrame("inventory", true)
		if frame:IsShown() and frame.focusBag == KEYRING_CONTAINER then
			Bags:Hide("inventory")
			return
		end
		if not frame:IsShown() then Bags:ShowDetached() end
		frame.focusBag = KEYRING_CONTAINER
		frame:UpdateMatches()
		C_Timer.After(KEYRING_FOCUS, function()
			if frame.focusBag == KEYRING_CONTAINER then
				frame.focusBag = nil
				if frame:IsShown() then frame:UpdateMatches() end
			end
		end)
	elseif _G.ToggleBag and not InCombatLockdown() then
		_G.ToggleBag(KEYRING_CONTAINER)
	end
end

local function KeyringOnEnter(self)
	GameTooltip:SetOwner(self, "ANCHOR_LEFT")
	GameTooltip:SetText(L.COMPACTBAG_KEYRING, T.RGBA("title"))
	local used, slots = KeyCount()
	if used and used > 0 then
		GameTooltip:AddDoubleLine(L.COMPACTBAG_KEYS, ("%d/%d"):format(used, slots), 0.8, 0.8, 0.8, T.RGBA("gold"))
	elseif not HasKeys() then
		GameTooltip:AddLine(L.COMPACTBAG_NO_KEYS, T.RGBA("textMuted"))
	end
	GameTooltip:AddLine(L.COMPACTBAG_KEYRING_HINT, T.RGBA("textMuted"))
	GameTooltip:Show()
end

local function BuildKeyring()
	keyring = CreateFrame("Button", nil, backpack)
	keyring:RegisterForClicks("LeftButtonUp")
	keyFill = Kit.Sliced(keyring, "fill", "BACKGROUND", -8)
	keyFill:SetAllPoints()
	local rim = Kit.Sliced(keyring, "rim", "BORDER", -8, "rimSoft")
	rim:SetAllPoints()
	local hover = Kit.Sliced(keyring, "rim", "HIGHLIGHT", 7, "rimStrong")
	hover:SetAllPoints()
	keyIcon = keyring:CreateTexture(nil, "ARTWORK")
	keyIcon:SetTexture(ICON_KEYRING)
	keyIcon:SetPoint("TOPLEFT", 1, -1)
	keyIcon:SetPoint("BOTTOMRIGHT", -1, 1)
	keyring:SetScript("OnClick", OpenKeyring)
	keyring:SetScript("OnEnter", KeyringOnEnter)
	keyring:SetScript("OnLeave", function() GameTooltip:Hide() end)
	keyring:SetScript("OnMouseDown", function() keyIcon:SetPoint("TOPLEFT", 2, -2) keyIcon:SetPoint("BOTTOMRIGHT", 0, 0) end)
	keyring:SetScript("OnMouseUp", function() keyIcon:SetPoint("TOPLEFT", 1, -1) keyIcon:SetPoint("BOTTOMRIGHT", -1, 1) end)
end


--[[ The backpack: tooltip and right-click ]]--

local function AddCountLine(label, entry)
	if entry.total <= 0 then return end
	local color = entry.free == 0 and "danger" or (entry.total - entry.free) / entry.total > WARN_RATIO and "gold" or "text"
	local r, g, b = T.RGBA(color)
	GameTooltip:AddDoubleLine(label, ("%d/%d"):format(entry.free, entry.total), 0.8, 0.8, 0.8, r, g, b)
end

-- after the game's tooltip (OnEnterInternal: on enter and on each tooltip update)
local function AfterTooltip(button)
	if not on or not GameTooltip:IsOwned(button) then return end
	if not scanned then Update() end
	GameTooltip:AddLine(" ")
	AddCountLine(L.COMPACTBAG_NORMAL, counts.normal)
	AddCountLine(L.COMPACTBAG_REAGENT, counts.reagent)
	AddCountLine(L.COMPACTBAG_AMMO, counts.ammo)
	AddCountLine(L.COMPACTBAG_SOUL, counts.soul)
	AddCountLine(L.COMPACTBAG_PROFESSION, counts.profession)
	local money = F.Readable(GetMoney(), nil)
	if type(money) == "number" and _G.GetCoinTextureString then
		GameTooltip:AddDoubleLine(L.COMPACTBAG_MONEY, _G.GetCoinTextureString(money), 0.8, 0.8, 0.8, 1, 1, 1)
	end
	local now = GetTime()
	if now - newAt >= NEW_EVERY then
		newCount, newAt = NewItems(), now
	end
	local new = newCount
	if new > 0 then
		GameTooltip:AddDoubleLine(L.COMPACTBAG_NEW, new, 0.8, 0.8, 0.8, T.RGBA("accent"))
	end
	if BagBar.sorts then GameTooltip:AddLine(L.COMPACTBAG_SORT, T.RGBA("textMuted")) end
	GameTooltip:Show()
end

local cursorHadItem, modified = false, false

local function BackpackMouseDown()
	cursorHadItem = CursorHasItem() and true or false
	modified = IsModifiedClick() and true or false
end

local function BackpackClicked(_, button)
	if not on or button ~= "RightButton" or cursorHadItem or modified or InCombatLockdown() then return end
	local quick = _G.KeybindFrames_InQuickKeybindMode
	if quick and quick() then return end
	local hub = F.Hub
	local Bags = hub and hub.Bags
	if Bags and Bags.Sort then
		Bags:Sort("inventory")
		-- (the game's click toggled the bags: right-click leaves them open)
		if Bags.active and not Bags:IsShown("inventory") then Bags:ShowDetached() end
	elseif C_Container.SortBags then
		C_Container.SortBags()
	end
end


--[[ Building ]]--

local function Build()
	backpack = _G.MainMenuBarBackpackButton
	if not Kit.IsFrame(backpack) then return false end

	fx = CreateFrame("Frame", nil, backpack)
	fx:SetAllPoints(backpack)
	fx:SetFrameLevel(backpack:GetFrameLevel() + 1)
	icon = fx:CreateTexture(nil, "ARTWORK")
	icon:SetTexture(ICON_BACKPACK)
	icon:SetPoint("TOPLEFT", ICON_INSET, -ICON_INSET)
	icon:SetPoint("BOTTOMRIGHT", -ICON_INSET, ICON_INSET)

	track = fx:CreateTexture(nil, "OVERLAY", nil, 1)
	track:SetColorTexture(1, 1, 1, 1)
	track:SetVertexColor(0, 0, 0, 0.75)
	track:SetPoint("BOTTOMLEFT", GAUGE_INSET, GAUGE_BOTTOM)
	track:SetPoint("BOTTOMRIGHT", -GAUGE_INSET, GAUGE_BOTTOM)
	track:SetHeight(GAUGE_H)
	fill = fx:CreateTexture(nil, "OVERLAY", nil, 2)
	fill:SetColorTexture(1, 1, 1, 1)
	fill:SetPoint("TOPLEFT", track, "TOPLEFT")
	fill:SetPoint("BOTTOMLEFT", track, "BOTTOMLEFT")

	freeText = fx:CreateFontString(nil, "OVERLAY")
	T.IconTextFixed(freeText, TEXT_SIZE)
	freeText:SetPoint("BOTTOM", fx, "BOTTOM", 0, GAUGE_BOTTOM + GAUGE_H + 2)
	freeTag = T.IconTag(freeText, fx)

	fx:SetScript("OnSizeChanged", function()
		PaintGauge()
		PlaceKeyring()
	end)

	BuildAnimations()
	BuildKeyring()

	-- the game's art: followed so it stays hidden while on
	heldRegions, foldedSlots = HeldRegions(), FoldedSlots()
	for _, region in ipairs(heldRegions) do Follow(region, HoldWhileOn) end
	for _, slot in ipairs(foldedSlots) do
		hooksecurefunc(slot, "Show", KeepFolded)
		hooksecurefunc(slot, "SetShown", KeepFolded)
	end
	-- the slots out for an item on the cursor (the game's rule, its MainMenuBarBagManager)
	F:RegisterEvent("CURSOR_CHANGED", function(_, _, newType)
		local expands = EXPANDING_CURSORS[F.Readable(newType)] and true or false
		if expands == cursorExpands then return end
		cursorExpands = expands
		if on then ApplyState() end
	end)

	-- Edit Mode
	if EventRegistry and EventRegistry.RegisterCallback then
		EventRegistry:RegisterCallback("EditMode.Exit", PlaceKeyring, BagBar)
	end
	local bar = _G.BagsBar
	if Kit.IsFrame(bar) and type(bar.Layout) == "function" then
		hooksecurefunc(bar, "Layout", function()
			if collapsedHeld then relaidFolded = true end
			if on then PlaceKeyring() end
		end)
	end

	-- tooltip
	if type(backpack.OnEnterInternal) == "function" then
		hooksecurefunc(backpack, "OnEnterInternal", AfterTooltip)
	else
		backpack:HookScript("OnEnter", AfterTooltip)
	end

	-- right-click: sort (never on a protected button; only on a client that can sort the bags)
	if C_Container.SortBags and not (backpack.IsProtected and backpack:IsProtected()) then
		backpack:HookScript("OnMouseDown", BackpackMouseDown)
		backpack:HookScript("OnClick", BackpackClicked)
		BagBar.sorts = true
	end

	for _, event in ipairs({"BAG_UPDATE_DELAYED", "PLAYER_ENTERING_WORLD", "BAG_CONTAINER_UPDATE"}) do
		F:RegisterEvent(event, QueueUpdate)
	end
	F:RegisterEvent("CVAR_UPDATE", function(_, name)
		if name == "displayFreeBagSlots" and on then PaintGauge() end
	end)
	return true
end

local function SetOn(value)
	value = value and true or false
	if value and not built then
		built = Build()
		if not built then return end
	end
	if not built or value == on then return end
	on = value
	scanned = false -- (a fresh count: no bounce for what was there)
	cursorExpands = CursorHasItem() and true or false
	ApplyState()
	if on then
		Update()
	else
		bounce:Stop()
		flashAnim:Stop()
		pulseAnim:Stop()
	end
end


--[[ Module ]]--

function BagBar.Apply(_, db)
	fillAlpha = tonumber(db.buttonAlpha) or fillAlpha
	SetOn(db.bagcompact)
end

function BagBar.Refresh(_, db)
	fillAlpha = tonumber(db.buttonAlpha) or fillAlpha
	SetOn(db.bagcompact)
	PaintKeyring()
end

F.Skins:Register("bagcompact", BagBar)
