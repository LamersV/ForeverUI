--[[
	ForeverUI - Loot rolls: the group loot roll cards in our look, and a place of your own for them
	(see Blizzard/Core.lua for the rules)

	Each card (GroupLootFrame1..4) as our box: dark body, thin rim in the item's quality colour,
	the icon cropped in our box with the same rim, the timer as our bar (gold). The Need, Greed,
	Transmog and Pass dice, the roll animation and everything the cards do stay the game's.

	Moving: the cards hang from GroupLootContainer, which the game places in its bottom column
	(BottomManagedFrameTemplate, laid out by UIParentBottomManagedFrameContainer). In the game's
	Edit Mode (Layout/EditMode.lua) a box of ours stands for it; once dragged, the container is
	put back on that spot after the game places it: when it shows, when its cards change
	(GroupLootContainer_Update, followed), after a loading screen, and twice a second while it
	is up (another bottom frame may lay the column out again). No hook on the container's own
	methods: the game lays the column out from protected code, and a hooked method breaks that
	call. Never moved before the box is: until then the game's place is kept. Right-click on
	the box gives the game its place back.

	What this client's code is (Blizzard_UIPanels_Game, Mainline/GroupLootFrame.xml / .lua):
	  * MKBGroupLootFrameTemplate < GroupLootFrameBaseTemplate < DefaultDialogPanelTemplate
	    (277 x 67): Background and Border (Interface\LootFrame\LootToast; the border tinted in
	    the quality colour by GroupLootFrame_SetupItemDisplay), Name, IconFrame (Icon, Count,
	    Border: a quality atlas), Timer (a StatusBar: Background black, Bar), NeedRollAnim,
	    LootButtonContainer (Need / Pass / Greed / Transmog buttons, atlases)
	  * the cards are anchored CENTER to the container's BOTTOM, one over the other

	Taint: only looks (our textures kept in Kit.parts and this file's weak table) and the
	container's anchor; none of these frames is protected.
--]]

local _, F = ...
local T = F.Theme
local Bars = T.Bars
local Skin = T.Skin
local L = F.L
local Kit = F.SkinKit
local IsFrame, Fade = Kit.IsFrame, Kit.Fade

F.AddStrings({
	OPT_SKIN_LOOTROLLS = "Loot rolls in ForeverUI's look",
	OPT_SKIN_LOOTROLLS_TIP = "The group loot roll cards like ForeverUI's boxes, the rim in the item's quality colour. In the game's Edit Mode they can be moved.",
	LOOT_ROLLS = "Loot rolls",
}, {
	OPT_SKIN_LOOTROLLS = "Rolagens de saque no visual do ForeverUI",
	OPT_SKIN_LOOTROLLS_TIP = "Os cartões de rolagem do saque em grupo como as caixas do ForeverUI, o filete na cor da qualidade do item. No Modo de Edição do jogo eles podem ser movidos.",
	LOOT_ROLLS = "Rolagens de saque",
})

local LootRolls = {}
local parts = Kit.parts
local CARDS = 4
local CARD_W, CARD_H = 277, 67
local POSITION = "ForeverUILootRolls"
local CHECK_EVERY = 0.5

local rims = setmetatable({}, {__mode = "k"}) -- card -> {body rim, icon rim}
local anchor -- our stand-in for the container: its box in Edit Mode, its spot once moved


--[[ The cards ]]--

-- the rims in the rolled item's quality colour (the game's GetLootRollItemInfo)
local function Paint(card)
	local refs = rims[card]
	if not refs then return end
	local r, g, b
	local rollID = card.rollID
	if rollID and GetLootRollItemInfo then
		local quality = select(4, GetLootRollItemInfo(rollID))
		if type(quality) == "number" and C_Item and C_Item.GetItemQualityColor then
			r, g, b = C_Item.GetItemQualityColor(quality)
		end
	end
	Kit.PaintQualityRim(refs.body, r, g, b)
	Kit.PaintQualityRim(refs.icon, r, g, b)
end

local function DressCard(card)
	if parts[card] or not (IsFrame(card) and IsFrame(card.IconFrame) and IsFrame(card.Timer)) then return end
	parts[card] = true
	Fade(card.Background)
	Fade(card.Border)
	local _, body = Skin.Panel(card, {fill = "surface", rim = "edge"})
	Skin.Shadow(card)

	local iconFrame = card.IconFrame
	Fade(iconFrame.Border)
	local icon = iconFrame.Icon
	if IsFrame(icon) then icon:SetTexCoord(Kit.CROP, 1 - Kit.CROP, Kit.CROP, 1 - Kit.CROP) end
	local iconRim = IsFrame(icon) and Skin.IconBox(iconFrame, icon)

	local timer = card.Timer
	Fade(timer.Background)
	Bars.Track(timer, timer, 1) -- (outset 1: the timer is a thin bar)
	local round = Bars.RoundFill(timer, "ARTWORK", 1)
	Bars.RoundFillOn(round, timer:GetStatusBarTexture())
	Bars.PaintRoundFill(round, T.RGBA("gold"))

	Kit.Shadowed(card.Name)
	rims[card] = {body = body, icon = iconRim or body}
	Paint(card)
end


--[[ Their place ]]--

local store -- the skins' saved table's lootRollPositions
local function Store()
	store = store or F.Skins:DB().lootRollPositions
	return store
end

local function Moved()
	return Store()[POSITION] ~= nil
end

local function Place()
	local container = _G.GroupLootContainer
	if not (anchor and Moved() and IsFrame(container)) then return end
	local point, relative = container:GetPoint(1)
	if point == "BOTTOM" and relative == anchor and container:GetNumPoints() == 1 then return end
	container:ClearAllPoints()
	container:SetPoint("BOTTOM", anchor, "BOTTOM", 0, 0)
end

local function PlaceLater()
	F:NextFrame("LootRolls:place", Place)
end

local function DefaultSpot()
	anchor:ClearAllPoints()
	anchor:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 260)
end

local function BuildAnchor()
	anchor = CreateFrame("Frame", POSITION, UIParent)
	anchor:SetSize(CARD_W, CARD_H)
	anchor:SetMovable(true)
	anchor:SetClampedToScreen(true)
	if not F.ApplyPoint(Store(), POSITION, anchor) then DefaultSpot() end
	if F.HUD then
		F.HUD:Register(anchor, {key = POSITION, label = L.LOOT_ROLLS,
			save = function(self)
				F.SavePoint(Store(), POSITION, self)
				Place()
			end,
			-- (the game's place back at its next layout: a reload puts it there at once)
			reset = function()
				Store()[POSITION] = nil
				DefaultSpot()
			end})
	end
	-- while the cards are up, the spot is checked now and then (another bottom frame may lay
	-- the column out again)
	local watcher = CreateFrame("Frame", nil, _G.GroupLootContainer)
	local wait = 0
	watcher:SetScript("OnUpdate", function(_, elapsed)
		wait = wait - elapsed
		if wait > 0 then return end
		wait = CHECK_EVERY
		Place()
	end)
end


--[[ Applying ]]--

local applied = false

function LootRolls.Apply()
	if applied then return end
	local container = _G.GroupLootContainer
	if not IsFrame(container) or not IsFrame(_G.GroupLootFrame1) then return end
	applied = true
	for i = 1, CARDS do
		F.Call(DressCard, _G["GroupLootFrame" .. i])
	end
	if type(_G.GroupLootFrame_SetupItemDisplay) == "function" then
		hooksecurefunc("GroupLootFrame_SetupItemDisplay", Kit.Safe(function(card) Paint(card) end))
	end
	F.Call(BuildAnchor)
	container:HookScript("OnShow", PlaceLater)
	if type(_G.GroupLootContainer_Update) == "function" then hooksecurefunc("GroupLootContainer_Update", PlaceLater) end
	F:RegisterEvent("PLAYER_ENTERING_WORLD", PlaceLater)
	F:RegisterEvent("UI_SCALE_CHANGED", PlaceLater)
	if EventRegistry then EventRegistry:RegisterCallback("EditMode.Exit", PlaceLater, LootRolls) end
end

F.Skins:Register("lootrolls", LootRolls, {defaults = {lootRollPositions = {}}})
