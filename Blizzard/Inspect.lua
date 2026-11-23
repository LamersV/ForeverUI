--[[
	ForeverUI - Inspect: the game's inspect window (another player's equipment, PvP, guild) in
	our look (see Blizzard/Core.lua for the rules)

	One window like ours (Blizzard/Window.lua): dark body, thin gold rim, a line under the title,
	our close button; our medallion in the top left corner with the inspected player's class
	(Media/Classes, as the character window's), the game's portrait faded; the side tabs as one
	column of bookmarks on our body's right edge (Kit.LargeSideTab: the selected one cyan; the
	character tab the player's portrait, PvP and guild our painted icons); the item slots as our
	boxes with the rim in the item's quality colour, an empty slot our painted slot icon (Media/
	Slots), greyed; the model's race picture and frame art give way to our backdrop (a dark
	gradient, a soft cyan halo, a shadow on the floor); the guild page's parchment faded. The 3D
	model, the PvP page and what everything does stay the game's.

	What this client's code is (Blizzard_InspectUI, load on demand; Camelot files, the paper doll's
	Lua the mainline one):
	  * InspectFrame (ButtonFrameTemplate: NineSlice, PortraitContainer.portrait (SetPortraitToUnit
	    by UpdateInspectHeaderForUnit), Bg, TopTileStreaks, TitleContainer (SetTitle: the name),
	    CloseButton, Inset = InspectFrameInset, the button bar (hidden by the paper doll's OnShow)).
	    InspectFrameTab1..3 (PanelTabButtonTemplate) are hidden: the side tabs switch pages
	  * ModeTabs.Tabs: CharacterTab / PvPTab / GuildTab (LargeSideTabButtonTemplate frames,
	    InspectTabButtonMixin < SidePanelTabButtonMixin: Background, Icon, SelectedTexture,
	    TabGlow, HighlightTexture), chained edge to edge from ModeTabs (at the window's TOPRIGHT,
	    30 down) by InitializeModeTabLayout (OnLoad only); SetChecked by SetSelectedModeTabByID;
	    icons by SetupModeTabs (the character tab: SetPortraitTexture, UpdateCharacterModeTabPortrait;
	    PvP: the faction's honor icon; guild: a tabard); GuildTab:SetShown by UpdateTabs
	  * InspectPaperDollFrame: LevelTextWrapper (InspectLevelText), InspectModelFrame (PlayerModel,
	    ModelWithControlsTemplate: BackgroundTopLeft / TopRight / BotLeft / BotRight set and
	    desaturated by SetPaperDollBackground on every OnShow, BackgroundOverlay (alpha by race),
	    the InspectModelFrameBorder* frame textures, controlFrame), InspectPaperDollItemsFrame's
	    Inspect<Slot>Slot (ItemButtons: icon, IconBorder coloured by SetItemButtonQuality,
	    NormalTexture, a BorderFrame child with the gear-slot atlas), each set by
	    InspectPaperDollItemSlotButton_Update (an item's icon, or the slot's background file),
	    InspectFaction (the faction logo when the model can't be drawn: kept)
	  * InspectGuildFrame: InspectGuildFrameBG (the parchment), the banner (at InspectFrameInset's
	    TOPLEFT 104, -4: the old window's centre), the tabard's halves anchored to it, the name
	    (TOP at the page's CENTER, -18), the faction line under it and the member count 110
	    lower (SetText by InspectGuildFrame_Update; anchored only in the XML): laid out by
	    GuildLayout as one block centred in our window
	  * InspectPVPFrame: kept the game's

	Layout: roomier than the game's (Layout: WIDTH x HEIGHT, the slots SLOT_GAP apart, the model
	between the columns); the window, the slots and the model are anchored only by the game's
	XML, so this holds. None of them is protected.

	Taint: as every skin, only looks: our textures are made on the game's frames but kept in
	Blizzard/Window.lua's weak table; art is faded with alpha 0; hooks are hooksecurefunc only
	(each side tab's SetChecked, UpdateCharacterModeTabPortrait, UpdateInspectHeaderForUnit,
	UpdateTabs, SetItemButtonQuality, InspectPaperDollItemSlotButton_Update); the overlay's alpha
	held. Geometry, out of combat only: the side tabs made as high as our bookmarks and placed in
	the column the other windows use (Kit.SIDE_TAB_TOP / GAP). The window is not protected: it is
	dressed when its addon loads, in combat too.
--]]

local _, F = ...
local Kit = F.SkinKit
local IsFrame, Fade, FadeRegions = Kit.IsFrame, Kit.Fade, Kit.FadeRegions

F.AddStrings({
	OPT_SKIN_INSPECT = "Inspect window in ForeverUI's look",
	OPT_SKIN_INSPECT_TIP = "The window that shows another player's equipment like ForeverUI's windows: dark body, side tabs as bookmarks, the item slots in our boxes with the quality colour, our backdrop behind the model. The 3D model stays the game's.",
}, {
	OPT_SKIN_INSPECT = "Janela de inspecionar no visual do ForeverUI",
	OPT_SKIN_INSPECT_TIP = "A janela que mostra o equipamento de outro jogador como as janelas do ForeverUI: fundo escuro, abas laterais como marcadores, os espaços de itens nas nossas caixas com a cor da qualidade, nosso fundo atrás do modelo. O modelo 3D continua do jogo.",
})

local Inspect = {}
local parts = Kit.parts
local window -- InspectFrame
local dressed = false

local TITLE_H = 22 -- the title bar

-- Our layout, roomier than the game's (338 x 424, the slots 4 apart: our boxes, 2 past each
-- icon, touched): the window WIDTH x HEIGHT, the slot columns SIDE in from its edges, the
-- slots SLOT_GAP apart from SLOTS_TOP down, the weapons centred under them, the model between
-- the columns, MODEL_GAP from each. The game anchors these only in its XML (never again).
local WIDTH, HEIGHT = 420, 490
local SIDE = 14
local SLOTS_TOP = 70
local SLOT_GAP = 8
local WEAPONS_GAP = 14 -- the weapons' row under the columns
local MODEL_GAP = 12

local SLOTS = {"Head", "Neck", "Shoulder", "Back", "Chest", "Shirt", "Tabard", "Wrist", "Hands", "Waist",
	"Legs", "Feet", "Finger0", "Finger1", "Trinket0", "Trinket1", "MainHand", "SecondaryHand", "Ranged"}

-- our painted icon per side tab (Media/Tabs); the character tab keeps the player's portrait
local TAB_ICONS = {PvPTab = "char_pvp", GuildTab = "guild_info"}

local CLASS_ICONS = {WARRIOR = true, PALADIN = true, HUNTER = true, ROGUE = true, PRIEST = true,
	SHAMAN = true, MAGE = true, WARLOCK = true, DRUID = true}


--[[ Window and medallion ]]--

-- the medallion: the inspected player's class (as the character window's: the player's), else
-- the game's portrait (ours hidden)
local function PaintMedallion()
	local unit = window.unit
	local _, class
	if unit then _, class = UnitClass(unit) end
	local known = type(class) == "string" and canaccessvalue(class) and CLASS_ICONS[class]
	Kit.PaintMedallion(window, known and ("Media/Classes/class_" .. class:lower()) or nil)
end

local function DressWindow()
	Kit.Window(window, TITLE_H)
	Kit.FadeInset(window.Inset or _G.InspectFrameInset)
	F.Call(Kit.Medallion, window)
	if type(window.UpdateInspectHeaderForUnit) == "function" then
		hooksecurefunc(window, "UpdateInspectHeaderForUnit", function() F.Call(PaintMedallion) end)
	end
	F.Call(PaintMedallion)
end


--[[ Side tabs ]]--

local function IsCharacterTab(tab)
	return IsFrame(window.ModeTabs) and window.ModeTabs.CharacterTab == tab
end

local function PaintTab(tab)
	local box = parts[tab]
	if type(box) ~= "table" or not box.side then return end
	if IsCharacterTab(tab) and box.icon then
		-- the inspected player's portrait (as UpdateCharacterModeTabPortrait does to the game's)
		if window.unit then SetPortraitTexture(box.icon, window.unit) end
		box.icon:SetTexCoord(Kit.CROP, 1 - Kit.CROP, Kit.CROP, 1 - Kit.CROP)
	end
	Kit.PaintTabBox(box, Kit.TabSelected(tab))
end

-- the column the other windows' bookmarks use, the shown tabs in the game's order (out of combat)
local function PlaceTabs()
	if InCombatLockdown() or not IsFrame(window.ModeTabs) then return end
	local above
	for _, tab in ipairs(window.ModeTabs.Tabs or {}) do
		if IsFrame(tab) and tab:IsShown() and not tab:IsProtected() then
			tab:ClearAllPoints()
			if above then
				tab:SetPoint("TOPLEFT", above, "BOTTOMLEFT", 0, -Kit.SIDE_TAB_GAP)
			else
				tab:SetPoint("TOPLEFT", window, "TOPRIGHT", 0, Kit.SIDE_TAB_TOP)
			end
			above = tab
		end
	end
end

local function DressTabs()
	local tabs = window.ModeTabs
	if not IsFrame(tabs) then return end
	for _, tab in ipairs(tabs.Tabs or {}) do
		if IsFrame(tab) and not parts[tab] and IsFrame(tab.Icon) and IsFrame(tab.SelectedTexture) then
			local name
			for key, icon in pairs(TAB_ICONS) do
				if tabs[key] == tab then name = icon end
			end
			F.Call(Kit.LargeSideTab, tab, name, PaintTab)
		end
	end
	PlaceTabs()
	if type(window.UpdateCharacterModeTabPortrait) == "function" then
		hooksecurefunc(window, "UpdateCharacterModeTabPortrait", function()
			if tabs.CharacterTab then F.Call(PaintTab, tabs.CharacterTab) end
		end)
	end
	-- (the guild tab shown or hidden for each player: the column again)
	if type(window.UpdateTabs) == "function" then
		hooksecurefunc(window, "UpdateTabs", function() F.Call(PlaceTabs) end)
	end
end


--[[ Paper doll: slots, model ]]--

-- an empty slot's painted icon (Media/Slots) by inventory slot id
local SLOT_ICONS = {
	[1] = "slot_head", [2] = "slot_neck", [3] = "slot_shoulder", [15] = "slot_back", [5] = "slot_chest",
	[4] = "slot_shirt", [19] = "slot_tabard", [9] = "slot_wrist", [10] = "slot_hands",
	[6] = "slot_waist", [7] = "slot_legs", [8] = "slot_feet", [11] = "slot_finger", [12] = "slot_finger",
	[13] = "slot_trinket", [14] = "slot_trinket", [16] = "slot_mainhand", [17] = "slot_offhand",
	[18] = "slot_ranged",
}
local EMPTY_INSET = 3 -- our icon inside an empty slot's box
local EMPTY_ALPHA = 0.5 -- ... greyed and dimmed: a place, not an item
local emptyIcons = setmetatable({}, {__mode = "k"}) -- slot button -> our painted icon

-- after each InspectPaperDollItemSlotButton_Update: an empty slot (the game's hasItem) shows our
-- painted icon, the game's slot picture at alpha 0; an item, the game's icon back
local function PaintSlot(button)
	local ours = emptyIcons[button]
	local icon = button.icon or button.Icon or _G[button:GetName() .. "IconTexture"]
	if not (ours and IsFrame(icon)) then return end
	local empty = not button.hasItem
	ours:SetShown(empty)
	icon:SetAlpha(empty and 0 or 1)
end

local function DressSlots()
	for _, slot in ipairs(SLOTS) do
		local button = _G["Inspect" .. slot .. "Slot"]
		if IsFrame(button) then
			FadeRegions(button.BorderFrame) -- the gear-slot frame
			F.Call(Kit.ItemButton, button)
			local file = SLOT_ICONS[button:GetID()]
			local icon = button.icon or button.Icon or _G[button:GetName() .. "IconTexture"]
			if file and IsFrame(icon) and not emptyIcons[button] then
				local ours = button:CreateTexture(nil, "BORDER", nil, 1)
				ours:SetTexture(F.media .. "Media\\Slots\\" .. file)
				ours:SetPoint("TOPLEFT", icon, "TOPLEFT", EMPTY_INSET, -EMPTY_INSET)
				ours:SetPoint("BOTTOMRIGHT", icon, "BOTTOMRIGHT", -EMPTY_INSET, EMPTY_INSET)
				ours:SetDesaturated(true)
				ours:SetVertexColor(1, 1, 1, EMPTY_ALPHA)
				ours:Hide()
				emptyIcons[button] = ours
				PaintSlot(button)
			end
		end
	end
	if type(_G.InspectPaperDollItemSlotButton_Update) == "function" then
		hooksecurefunc("InspectPaperDollItemSlotButton_Update", function(button)
			if emptyIcons[button] then F.Call(PaintSlot, button) end
		end)
	end
end

-- (left column, right column, weapons: the game's order, INSPECTPAPERDOLLFRAME_SLOTS)
local LEFT = {"Head", "Neck", "Shoulder", "Back", "Chest", "Shirt", "Tabard", "Wrist"}
local RIGHT = {"Hands", "Waist", "Legs", "Feet", "Finger0", "Finger1", "Trinket0", "Trinket1"}
local WEAPONS = {"MainHand", "SecondaryHand", "Ranged"}

local extra = 0 -- room at the window's right for a panel of ours (Inspect.SetExtra)

local function Layout()
	local head = _G.InspectHeadSlot
	if not IsFrame(head) then return end
	local size = head:GetHeight()
	if type(size) ~= "number" or size <= 0 then return end
	window:SetSize(WIDTH + extra, HEIGHT)
	-- (both columns from the window's left: a wider window keeps them where they are)
	local function Column(names, x)
		for i, slot in ipairs(names) do
			local button = _G["Inspect" .. slot .. "Slot"]
			if IsFrame(button) then
				button:ClearAllPoints()
				button:SetPoint("TOPLEFT", window, "TOPLEFT", x, -SLOTS_TOP - (i - 1) * (size + SLOT_GAP))
			end
		end
	end
	Column(LEFT, SIDE)
	Column(RIGHT, WIDTH - SIDE - size)
	local columnsBottom = SLOTS_TOP + #LEFT * size + (#LEFT - 1) * SLOT_GAP
	local row = #WEAPONS * size + (#WEAPONS - 1) * SLOT_GAP
	for i, slot in ipairs(WEAPONS) do
		local button = _G["Inspect" .. slot .. "Slot"]
		if IsFrame(button) then
			button:ClearAllPoints()
			button:SetPoint("TOPLEFT", window, "TOPLEFT", (WIDTH - row) / 2 + (i - 1) * (size + SLOT_GAP),
				-(columnsBottom + WEAPONS_GAP))
		end
	end
	local model = _G.InspectModelFrame
	if IsFrame(model) then
		local inset = SIDE + size + MODEL_GAP
		model:ClearAllPoints()
		model:SetPoint("TOPLEFT", window, "TOPLEFT", inset, -SLOTS_TOP)
		model:SetSize(WIDTH - 2 * inset, columnsBottom - SLOTS_TOP)
	end
end

-- The guild page as one block centred in our window (the game's banner sits at a fixed place for
-- its 338-wide window, the texts at the centre, the member count 110 under them): the banner
-- (its border and the tabard's two halves are anchored to it), GUILD_NAME_GAP under it the name
-- and the faction line, GUILD_COUNT_GAP under those the member count. GUILD_BLOCK_H: the block's
-- height, to centre it under the title.
local GUILD_NAME_GAP, GUILD_COUNT_GAP, GUILD_BLOCK_H = 22, 18, 236

local function GuildLayout()
	local page, banner = _G.InspectGuildFrame, _G.InspectGuildFrameBanner
	if not (IsFrame(page) and IsFrame(banner)) then return end
	local name, faction, count = page.guildName, page.guildLevel, page.guildNumMembers
	banner:ClearAllPoints()
	banner:SetPoint("TOP", page, "TOP", 0, -(TITLE_H + (HEIGHT - TITLE_H - GUILD_BLOCK_H) / 2))
	if IsFrame(name) then
		name:ClearAllPoints()
		name:SetPoint("TOP", banner, "BOTTOM", 0, -GUILD_NAME_GAP)
		Kit.Shadowed(Kit.Font(name, "Title", "title") or name)
	end
	if IsFrame(faction) then Kit.Shadowed(Kit.Font(faction, "Body", "textMuted") or faction) end
	if IsFrame(count) and IsFrame(faction) then
		count:ClearAllPoints()
		count:SetPoint("TOP", faction, "BOTTOM", 0, -GUILD_COUNT_GAP)
		Kit.Shadowed(Kit.Font(count, "Body", "gold") or count)
	end
end

local MODEL_BACKGROUNDS = {"BackgroundTopLeft", "BackgroundTopRight", "BackgroundBotLeft", "BackgroundBotRight"}
local MODEL_BORDERS = {"TopLeft", "TopRight", "BottomLeft", "BottomRight", "Left", "Right", "Top", "Bottom", "Bottom2"}

-- The old-style model controls (ModelWithControlsTemplate's controlFrame: a row of small
-- buttons with an icon each): the button art faded, the icon kept, our square box under it. A
-- button whose icon can't be told is left the game's.
local CONTROL_BOX = 20
local function DressControls(control)
	if not IsFrame(control) or parts[control] then return end
	parts[control] = true
	FadeRegions(control) -- the strip behind the buttons
	for _, button in ipairs({control:GetChildren()}) do
		local icon = button.icon or button.Icon
		if button:IsObjectType("Button") and IsFrame(icon) and not parts[button] then
			for _, region in ipairs({button:GetRegions()}) do
				if region ~= icon and region:IsObjectType("Texture") then region:SetAlpha(0) end
			end
			parts[button] = Kit.ButtonBox(button, nil, nil, CONTROL_BOX)
		end
	end
end

local function DressModel()
	local model = _G.InspectModelFrame
	if not IsFrame(model) then return end
	local fade = {}
	for _, key in ipairs(MODEL_BACKGROUNDS) do fade[#fade + 1] = model[key] end
	for _, key in ipairs(MODEL_BORDERS) do fade[#fade + 1] = _G["InspectModelFrameBorder" .. key] end
	F.Call(Kit.ModelBackdrop, model, fade, {model.BackgroundOverlay})
	F.Call(DressControls, model.controlFrame or model.ControlFrame)
end


--[[ Setup ]]--

local function Setup()
	if dressed then return end
	window = _G.InspectFrame
	-- not the frames we know: nothing is touched
	if not (IsFrame(window) and IsFrame(window.ModeTabs) and IsFrame(_G.InspectPaperDollFrame)) then return end
	if Kit.MustWait(window) then -- (only a protected window waits out combat: Kit.MustWait)
		F:RegisterEventOnce("PLAYER_REGEN_ENABLED", function() F.Call(Setup) end)
		return
	end
	dressed = true

	-- (each part on its own: one that fails leaves the others dressed)
	F.Call(DressWindow)
	F.Call(DressTabs)
	F.Call(DressSlots)
	F.Call(DressModel)
	F.Call(Layout)
	F.Call(Fade, _G.InspectGuildFrameBG) -- the guild page's parchment (its banner and tabard stay)
	F.Call(GuildLayout)
	-- (a tab shown later, a page that came in combat: placed when the window shows)
	window:HookScript("OnShow", function()
		F.Call(PlaceTabs)
		F.Call(PaintMedallion)
	end)
	-- (the level line under the title in our font, its class colour codes the game's)
	Kit.Shadowed(Kit.Font(_G.InspectLevelText, "Body", nil, true) or _G.InspectLevelText)
end

-- Room for a panel of ours at the window's right (Bestiary/PlayerGear.lua: what the player's items
-- add up to, beside the character page): the window width wider, the level line (the game's
-- LevelTextWrapper, TOP of the page, 40 down in its XML) kept centred over the slots. False while
-- the window is not dressed (the skin off or not loaded yet): the caller places its panel itself.
Inspect.WIDTH, Inspect.TITLE_H = WIDTH, TITLE_H
local LEVEL_Y = -40
function Inspect.SetExtra(width)
	if not dressed or not IsFrame(window) then return false end
	width = width or 0
	if width ~= extra then
		extra = width
		window:SetWidth(WIDTH + extra)
		local page = _G.InspectPaperDollFrame
		local wrapper = IsFrame(page) and page.LevelTextWrapper
		if IsFrame(wrapper) then
			wrapper:ClearAllPoints()
			wrapper:SetPoint("TOP", page, "TOP", -extra / 2, LEVEL_Y)
		end
	end
	return true
end

function Inspect.Apply()
	Kit.WhenLoaded("Blizzard_InspectUI", function() F.Call(Setup) end)
end

F.Skins:Register("inspect", Inspect)
