--[[
	ForeverUI - Character: the character window and its tabs in our look (see Blizzard/Core.lua for the rules)

	One window like ours (Blizzard/Window.lua): dark body (EDGE past the window's left, right and
	bottom, so the model's square background sits inside our rim, and FOOT more at the bottom: room
	under the side tabs, whose column with our pages' tabs reaches the window's bottom; anchored to
	the window, it follows UpdateSize in both states), thin gold rim, the title centred over the whole window, a
	line under it and one between the two panes, our close button; our medallion in the top
	left corner (Kit.MedallionArt) with the side tab's painted icon (the character tab's: the
	player's class), the game's portrait faded; the side tabs as one column
	of bookmarks on our body's right edge (Kit.SideTabBox: rounded outside, our body's rim their
	inner side; the selected one in cyan, brighter and 2 further out; our painted icons, the
	character tab's the player's portrait), the paper doll's sidebar tabs as
	one row of separate boxes, the item slots as our boxes with the rim in the
	item's quality colour, the stats' section headers in our heading look and their rows in quiet stripes, the
	list headers (+/-) like ours, the reputation and skill bars as our bars (dark rounded box,
	thin rim, flat fill in the colour the game gives them), the scroll bars and check boxes like
	ours; an empty slot shows our painted slot icon (Media/Slots), greyed. The model's race picture
	gives way to our backdrop (a dark gradient, a soft cyan halo behind the figure, a shadow on
	the floor); its zoom / rotate / reset buttons are our square boxes with our glyphs. The 3D
	model, the PvP emblem and what everything does stay the game's.

	What this client's code is (Blizzard_UIPanels_Game's Camelot files, build 1.60.1: not the
	classic CharacterFrameTab1..5 / SkillFrame / HonorFrame):
	  * CharacterFrame (PortraitFrameBaseTemplate: NineSlice, PortraitContainer, TitleContainer;
	    no Bg): its body is LeftPaneHost's and RightPaneHost's textures (unnamed atlases, plus
	    StoneBg, shown / hidden by UpdateRightPaneHeader, and a divider on a child frame).
	    CloseButton (UIPanelCloseButtonDefaultAnchors). SetTitle / SetTitleColor on every
	    RefreshDisplay and UNIT_NAME_UPDATE (the player's name in white, the other tabs' names in
	    gold), the title 1 line 13 high (SetTitleMaxLinesAndHeight), in TitleContainer (58 in on
	    the left, 24 on the right: off centre) -> faded, our copy centred, at the game's size and
	    colour. UpdateSize (from RefreshDisplay; SetRightPaneCollapsed -> RefreshRightPane +
	    RefreshDisplay) sets 631 x 484, or 398 x 484 collapsed (RightPaneHost hidden).
	    CharacterModelScene runs from the rock strip's bottom (36 below LeftPaneHost's top) to
	    LeftPaneHost's bottom right, its race background edge to edge (frame level 50).
	    PaperDollLevelInfo and the toggle button are both centred 40 below the window's top.
	    RightPaneToggleButton (28 x 28): its Normal / Pushed textures set again by
	    UpdateRightPaneToggleButton (Prev / Next page art) -> our page button, chevron by
	    IsRightPaneCollapsed
	  * ModeTabs.Tabs: the side tabs (LargeSideTabButtonTemplate frames, SidePanelTabButtonMixin):
	    sized to the common-sidetab atlas (its height less 5), stacked 2 apart by UpdateTabLayout
	    from ModeTabs' top (at the window's TOPRIGHT, 30 down). Background, Icon (masked by Mask;
	    50 x 50 at CENTER -4, 0, moved 1 on a press; size and texture coordinates set again by
	    SetChecked / UpdateIconInterior; the first tab's set by UpdateCharacterModeTabPortrait),
	    SelectedTexture (SetShown by SetChecked), TabGlow (alpha animated), HighlightTexture.
	    SetChecked and UpdateCharacterModeTabPortrait are followed; children of ModeTabs added
	    later are dressed on RefreshDisplay
	  * PaperDollFrame: TopBackgroundStripHost (rock strip), PaperDollItemsFrame's slots
	    Character<Slot>Slot (ItemButtons: icon, IconBorder coloured by SetItemButtonQuality,
	    NormalTexture, a BorderFrame child with the gear-slot atlas; the ammo slot's art is in
	    BACKGROUND), PaperDollSidebarTab1..4 (42 x 42 CheckButtons: Icon, an unnamed frame atlas,
	    CheckedTexture; SetChecked by the global PaperDollFrame_UpdateSidebarTabs, followed)
	  * CharacterModelScene (Camelot/PaperDollFrame.xml): BackgroundTopLeft / TopRight / BotLeft /
	    BotRight (SetTexture and SetDesaturated by SetPaperDollBackground / PaperDollBgDesaturate),
	    BackgroundOverlay (its alpha set by race); ControlFrame (ModelSceneControlFrameTemplate:
	    zoomIn / zoomOut / rotateLeft / rotateRight / resetButton, 32 x 32: NormalTexture,
	    PushedTexture, HighlightTexture atlases, Icon (SetAtlas by Init); the frame's alpha 0.5 /
	    1 on leave / enter). Each slot's picture is set by PaperDollItemSlotButton_Update (an item's
	    icon, or the slot's background file when empty: followed)
	  * CharacterStatsPaneScrollBox / CharacterStatsPanePetScrollBox: Border, an unnamed scroll
	    line, ClassBackground; a ScrollBox of CharacterStatFrameCategoryScrollBoxElementTemplate
	    (Background, Title) and CharacterStatFrameScrollBox*ElementTemplate rows (Background
	    SetShown every other row, Label, Value; the value's colour codes are the game's)
	  * ReputationFrame, SkillsFrame, TokenFrame (Blizzard_TokenUI) and StatisticsFrame
	    (Blizzard_Statistics): a ScrollBox (two unnamed scroll-line frames inside) and a
	    MinimalScrollBar; headers (Button: unnamed BACKGROUND / HIGHLIGHT atlases, StateIcon set
	    to common-button-list-plus / -minus by Initialize, Name), sub-headers
	    (ToggleCollapseButton: Normal / Pushed atlases campaign_headericon_closed / _open),
	    entries (Content.Name, Content.ReputationBar / Content.SkillsBar)
	  * the bars (ColoredProgressBarTemplate, Camelot): an unnamed BACKGROUND track, Fill
	    (BORDER, masked; SetAtlas by SetFillTextureByColorType, SetVertexColor by UpdateBarColor,
	    width and texture coordinates by SetFillPercent), FillArea (6 in), Text. Both setters
	    are followed: our rounded fill (Kit.RoundFill, over the game's at alpha 0) in the colour
	    type's colour times the game's vertex colour
	  * the detail panes (CharacterFrameSidePaneTemplate: ReputationDetailFrame, SkillDetailFrame,
	    TokenDetailFrame, PVPRankFrame.DetailFrame): Title, Divider, DescriptionScrollBar, rows
	    from pools (LayoutRows followed: category rows and icon rows dressed), the bars and the
	    check boxes (checkbox-minimal / checkmark-minimal atlases)

	Taint: our textures are made on the game's frames but kept in Blizzard/Window.lua's weak
	table; hooks are hooksecurefunc only (the side tabs' SetChecked, RefreshDisplay,
	UpdateRightPaneToggleButton, UpdateCharacterModeTabPortrait, SetTitle / SetTitleColor /
	SetTitleFormatted, PaperDollFrame_UpdateSidebarTabs, each scroll box's Update,
	each bar's SetFillTextureByColorType / UpdateBarColor, each pane's LayoutRows,
	SetItemButtonQuality, PaperDollItemSlotButton_Update; the model's overlay and the empty slots' icons
	alpha held / set after the game's); nothing of the game's is shown, hidden, moved, sized or scripted.
	The first pass waits for the end of combat.
--]]

local _, F = ...
local T = F.Theme
local Skin = T.Skin
local Kit = F.SkinKit
local IsFrame, Fade, FadeRegions, Sliced, Glyph = Kit.IsFrame, Kit.Fade, Kit.FadeRegions, Kit.Sliced, Kit.Glyph

F.AddStrings({
	OPT_SKIN_CHARACTER = "Character window in ForeverUI's look",
	OPT_SKIN_CHARACTER_TIP = "The character window and its tabs (reputation, skills, PvP, currency, statistics) like ForeverUI's windows: dark body, the item slots, side tabs, bars and lists in our boxes. The 3D model stays the game's.",
}, {
	OPT_SKIN_CHARACTER = "Janela do personagem no visual do ForeverUI",
	OPT_SKIN_CHARACTER_TIP = "A janela do personagem e suas abas (reputação, perícias, JxJ, moedas, estatísticas) como as janelas do ForeverUI: fundo escuro, os espaços de itens, as abas laterais, as barras e as listas nas nossas caixas. O modelo 3D continua do jogo.",
})

local Character = {}
local parts = Kit.parts
local window -- CharacterFrame
local medallion -- our medallion's icon
local dressed = false

local TITLE_H = 25 -- the title bar
local PANE_TOP = 20 -- the panes start 20 down (LeftPaneHost at TOPLEFT 0, -20)
-- our body past the window's left, right and bottom edges: the model's square background
-- (CharacterModelScene, to LeftPaneHost's left, right and bottom) then sits inside our rim
local EDGE = T.space.xs
-- our body this much further below the window's bottom (the game's window keeps its 484): a margin
-- under the last side tab (our pages', Blizzard/CharacterPages.lua, which reach down to it too)
local FOOT = T.space.md
-- the title's text kept clear of the medallion (Kit.MEDALLION, EDGE left of the window's
-- edge) and the close box, the same on both sides
local TITLE_SIDE = Kit.MEDALLION
-- the side tabs (chained 2 apart by UpdateTabLayout) as square bookmarks on our body's right edge
-- (Kit.SideTabBox); the paper doll's sidebar tabs (42 x 42, edge to edge) in boxes of
-- Kit.TAB_SIZE centred on each (their icons: 36 x 33, or 42 x 42 with the art's own margin,
-- under our rim)
local PAGE_BUTTON = 24
local BAR_H = 19 -- our box around a bar's 15-high fill
local STRIPE_ALPHA = 0.04 -- every other stat row

local SLOTS = {"Head", "Neck", "Shoulder", "Back", "Chest", "Shirt", "Tabard", "Wrist", "Hands", "Waist",
	"Legs", "Feet", "Finger0", "Finger1", "Trinket0", "Trinket1", "MainHand", "SecondaryHand", "Ranged", "Ammo"}

-- The bars' colour types (ColoredProgressBarMixin.ColorType: Red 1, Green 2, Blue 3, White 4),
-- data colours as Blizzard/StatusBars.lua's.
local KIND_COLOURS = {
	{0.82, 0.27, 0.24}, -- red
	{0.33, 0.74, 0.36}, -- green
	{0.25, 0.56, 0.98}, -- blue
	{1, 1, 1}, -- white (the reputation bars: the game's vertex colour alone)
}
local KIND_BY_ATLAS = {["common-stat-bar-red"] = 1, ["common-stat-bar-green"] = 2, ["common-stat-bar-blue"] = 3}
local bars = setmetatable({}, {__mode = "k"}) -- bar -> {kind, r, g, b}


--[[ Window ]]--

-- The title on our body, centred over the whole window (the game's TitleContainer runs from 58
-- in to 24 from the right: off centre), a copy of the game's text and colour (faded).
local function DressTitle(body)
	local container = window.TitleContainer
	local game = type(container) == "table" and container.TitleText
	if not (IsFrame(game) and game:IsObjectType("FontString")) then return end
	local title = body:CreateFontString(nil, "OVERLAY")
	local path, size, flags = T.font.Title:GetFont()
	-- (the Title font's size, as every window's title: no longer the game's 13)
	title:SetFont(path, size, flags or "")
	Kit.Shadowed(title)
	title:SetJustifyH("CENTER")
	title:SetWordWrap(false)
	title:SetPoint("LEFT", window, "TOPLEFT", TITLE_SIDE, -TITLE_H / 2)
	title:SetPoint("RIGHT", window, "TOPRIGHT", -TITLE_SIDE, -TITLE_H / 2)
	-- the game's text out of sight twice over (it showed again under ours): alpha 0, kept 0 if
	-- anything sets it back, and its colour's alpha 0 (SetTitleColor sets the colour again:
	-- Mirror follows it)
	Fade(game)
	hooksecurefunc(game, "SetAlpha", function(self, alpha)
		if alpha ~= 0 then self:SetAlpha(0) end
	end)
	local function Mirror()
		title:SetText(game:GetText() or "")
		local r, g, b = game:GetTextColor()
		title:SetTextColor(r, g, b, 1)
		game:SetTextColor(r, g, b, 0)
		game:SetAlpha(0)
	end
	for _, method in ipairs({"SetTitle", "SetTitleColor", "SetTitleFormatted"}) do
		if type(window[method]) == "function" then
			hooksecurefunc(window, method, function() F.Call(Mirror) end)
		end
	end
	Mirror()
end

-- The window's medallion (Kit.MedallionArt: our rounded square in our body's corner, EDGE
-- left of the window's), on a frame of ours over the window's children (it takes no mouse);
-- its icon follows the side tab (PaintMedallion). The game's portrait goes with the portrait
-- frame (Kit.FadePortraitFrame); parts[PortraitContainer] holds our icon as Kit.Medallion's.
local function DressMedallion()
	local container = window.PortraitContainer
	if IsFrame(container) and parts[container] then return end
	local holder, icon = Kit.MedallionHolder(window, {above = "children", x = -EDGE})
	medallion = icon
	Kit.CharacterCover.medallion = holder -- (a cover page raises it over itself: below)
	parts[holder] = icon
	if IsFrame(container) then parts[container] = {icon = icon} end
end

local function DressWindow()
	-- (anchored to the window: it follows UpdateSize's 631 / 398 wide, expanded / collapsed)
	local body = Kit.Body(window, TITLE_H)
	body:ClearAllPoints()
	body:SetPoint("TOPLEFT", window, "TOPLEFT", -EDGE, 0)
	body:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", EDGE, -(EDGE + FOOT))
	Kit.CharacterCover.foot = FOOT
	Kit.FadePortraitFrame(window)
	F.Call(DressMedallion)
	F.Call(DressTitle, body)
	-- (our close box as far from our rim as on the other windows)
	Kit.TitleButton(window.CloseButton or _G.CharacterFrameCloseButton, Kit.TITLE_RIGHT - EDGE, "close")
	FadeRegions(window.LeftPaneHost)
	local right = window.RightPaneHost
	if not IsFrame(right) or parts[right] then return end
	FadeRegions(right) -- the stats' background and the stone header
	for _, child in ipairs({right:GetChildren()}) do FadeRegions(child) end -- the divider
	-- between the panes, from the title's line down to the model's bottom, on a frame of ours
	-- inside the right pane (it goes with it when the pane is collapsed)
	local holder = CreateFrame("Frame", nil, right)
	holder:SetAllPoints(right)
	local line = Skin.Line(holder, "rimSoft", true, "BORDER")
	line:SetPoint("TOPLEFT", right, "TOPLEFT", 0, PANE_TOP - TITLE_H)
	line:SetPoint("BOTTOMLEFT", right, "BOTTOMLEFT", 0, 0)
	parts[right] = holder
end

-- The collapse arrow as our page button, pointing where the pane goes.
local function PaintToggle()
	local button = window.RightPaneToggleButton
	local glyph = parts[button]
	if type(glyph) ~= "table" or glyph == true then return end
	local collapsed = type(window.IsRightPaneCollapsed) == "function" and window:IsRightPaneCollapsed()
	Kit.PointChevron(glyph, collapsed and "right" or "left")
end

local function DressToggle()
	local button = window.RightPaneToggleButton
	if not IsFrame(button) or parts[button] then return end
	FadeRegions(button) -- normal, pushed and highlight art (set again by the game: alpha holds)
	local fill = Sliced(button, "fill", "BACKGROUND", -8, "raised")
	fill:SetSize(PAGE_BUTTON, PAGE_BUTTON)
	fill:SetPoint("CENTER")
	Sliced(button, "rim", "BORDER", -8, "rimSoft"):SetAllPoints(fill)
	Sliced(button, "rim", "HIGHLIGHT", 0, "rimStrong"):SetAllPoints(fill)
	local glyph = Glyph(button, "chevron", 10, "OVERLAY", 0, "text")
	glyph:SetPoint("CENTER", fill)
	parts[button] = glyph
	PaintToggle()
	if type(window.UpdateRightPaneToggleButton) == "function" then
		hooksecurefunc(window, "UpdateRightPaneToggleButton", PaintToggle)
	end
end


--[[ Side tabs ]]--

-- Each tab's icon is the game's 50 x 50 Icon, 4 left of the tab's centre (Camelot), its size and
-- texture coordinates set again by every SetChecked, moved 1 on a press: our own icon instead,
-- in our square bookmark (Kit.SideTabBox: the tab made as high, the column closes up), so
-- the column keeps the game's pitch (equal bookmarks, equal gaps). Our painted icon per tab
-- (keys of ModeTabs, Kit.SetTabIcon); the character tab keeps the player's portrait, a tab not
-- listed a copy of the game's.
local TAB_ICONS = {
	ReputationTab = "char_reputation",
	SkillsTab = "char_skills",
	PvPTab = "char_pvp",
	CurrencyTab = "char_currency",
	StatisticsTab = "char_statistics",
}

-- A page of another part laid over the window with a side tab of its own (Blizzard/CharacterPages.lua:
-- the gold ledger, the characters, the dungeon runs, the gathering): it sets cover.open (a function,
-- true while a page shows) and cover.icon (its medallion icon, "Media/..."), and calls
-- cover.Repaint() as a page opens and closes. While
-- it shows, the game's tabs are painted unselected (the game's own selection is left alone) and
-- the medallion is its. cover.medallion: the medallion's frame (ours), to be kept over the page;
-- cover.foot: how far our body reaches below the window's bottom (past EDGE), once dressed.
local cover = {}
Kit.CharacterCover = cover

local function Covered()
	return type(cover.open) == "function" and cover.open() and true or false
end

local function SyncModeTabIcon(tab)
	local box = parts[tab]
	local ours = box and box.icon
	if not ours or box.custom then return end
	if tab == window.ModeTabs.CharacterTab then
		SetPortraitTexture(ours, "player") -- (as UpdateCharacterModeTabPortrait does to the game's)
		ours:SetTexCoord(Kit.CROP, 1 - Kit.CROP, Kit.CROP, 1 - Kit.CROP)
	else
		Kit.CopyIcon(ours, tab.Icon)
	end
end

-- The medallion follows the selected side tab: its painted icon (TAB_ICONS); the character
-- tab (and a tab not listed) the player's class (Media/Classes), else our equipment icon.
local CLASS_ICONS = {WARRIOR = true, PALADIN = true, HUNTER = true, ROGUE = true, PRIEST = true,
	SHAMAN = true, MAGE = true, WARLOCK = true, DRUID = true}

local function PaintMedallion()
	if not medallion then return end
	if Covered() and cover.icon then
		Kit.MedallionIcon(medallion, cover.icon)
		return
	end
	local tabs = window.ModeTabs
	local selected
	for _, tab in ipairs({tabs:GetChildren()}) do
		if IsFrame(tab.SelectedTexture) and tab.SelectedTexture:IsShown() then selected = tab break end
	end
	local name
	for key, icon in pairs(TAB_ICONS) do
		if selected and tabs[key] == selected then name = icon end
	end
	if not name then
		local _, class = UnitClass("player")
		name = CLASS_ICONS[class] and ("Media/Classes/class_" .. class:lower()) or "Media/Character/tab_equipment"
	end
	Kit.MedallionIcon(medallion, name)
end

local function PaintModeTab(tab)
	local box = parts[tab]
	if not box then return end
	SyncModeTabIcon(tab)
	Kit.PaintTabBox(box, IsFrame(tab.SelectedTexture) and tab.SelectedTexture:IsShown() and not Covered())
	F.Call(PaintMedallion)
end

function cover.Repaint()
	if not (dressed and IsFrame(window.ModeTabs)) then return end
	for _, tab in ipairs({window.ModeTabs:GetChildren()}) do
		if parts[tab] then PaintModeTab(tab) end
	end
	F.Call(PaintMedallion)
end

local function DressModeTab(tab)
	local icon = tab.Icon
	if not (IsFrame(icon) and IsFrame(tab.SelectedTexture)) or parts[tab] then return end
	Fade(tab.Background)
	Fade(tab.SelectedTexture) -- (SetShown by SetChecked: our rim follows it)
	Fade(tab.TabGlow, true) -- (its alpha is animated)
	Fade(tab.HighlightTexture)
	Fade(icon)
	-- (the tab starts at the window's right edge, our body EDGE past it)
	parts[tab] = Kit.SideTabBox(tab, EDGE, true)
	for key, name in pairs(TAB_ICONS) do
		if window.ModeTabs[key] == tab then Kit.SetTabIcon(parts[tab], name) end
	end
	if type(tab.SetChecked) == "function" then hooksecurefunc(tab, "SetChecked", PaintModeTab) end
	PaintModeTab(tab)
end

local function DressModeTabs()
	local tabs = window.ModeTabs
	if not IsFrame(tabs) then return end
	for _, tab in ipairs({tabs:GetChildren()}) do
		if not parts[tab] then F.Call(DressModeTab, tab) end
	end
end


--[[ Paper doll: slots, sidebar tabs ]]--

-- an empty slot's painted icon (Media/Slots) by inventory slot id (0: the ammo)
local SLOT_ICONS = {
	[1] = "slot_head", [2] = "slot_neck", [3] = "slot_shoulder", [15] = "slot_back", [5] = "slot_chest",
	[4] = "slot_shirt", [19] = "slot_tabard", [9] = "slot_wrist", [10] = "slot_hands",
	[6] = "slot_waist", [7] = "slot_legs", [8] = "slot_feet", [11] = "slot_finger", [12] = "slot_finger",
	[13] = "slot_trinket", [14] = "slot_trinket", [16] = "slot_mainhand", [17] = "slot_offhand",
	[18] = "slot_ranged", [0] = "slot_ammo",
}
local EMPTY_INSET = 3 -- our icon inside an empty slot's box
local EMPTY_ALPHA = 0.5 -- ... greyed and dimmed: a place, not an item
local emptyIcons = setmetatable({}, {__mode = "k"}) -- slot button -> our painted icon

-- after each PaperDollItemSlotButton_Update: an empty slot shows our painted icon, the game's
-- empty-slot picture (its icon, given the slot's background file) at alpha 0; an item, the game's
-- icon back
local function PaintSlot(button)
	local ours = emptyIcons[button]
	local icon = button.icon or button.Icon
	if not (ours and IsFrame(icon)) then return end
	local id = button:GetID()
	local empty = type(id) == "number" and not GetInventoryItemTexture("player", id)
	ours:SetShown(empty and true or false)
	icon:SetAlpha(empty and 0 or 1)
end

local function DressSlots()
	for _, slot in ipairs(SLOTS) do
		local button = _G["Character" .. slot .. "Slot"]
		if IsFrame(button) then
			FadeRegions(button.BorderFrame) -- the gear-slot frame
			F.Call(Kit.ItemButton, button)
			local file = SLOT_ICONS[button:GetID()]
			local icon = button.icon or button.Icon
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
	if type(_G.PaperDollItemSlotButton_Update) == "function" then
		hooksecurefunc("PaperDollItemSlotButton_Update", function(button)
			if emptyIcons[button] then F.Call(PaintSlot, button) end
		end)
	end
end


--[[ Model: our backdrop, the control buttons (Kit.ModelBackdrop, Kit.ModelControls) ]]--

local MODEL_BACKGROUNDS = {"BackgroundTopLeft", "BackgroundTopRight", "BackgroundBotLeft", "BackgroundBotRight"}

-- the race picture (desaturated by the game) faded, its overlay (alpha set by race) held
local function DressModel()
	local scene = _G.CharacterModelScene
	if not IsFrame(scene) then return end
	local hide = {}
	for _, key in ipairs(MODEL_BACKGROUNDS) do hide[#hide + 1] = scene[key] end
	F.Call(Kit.ModelBackdrop, scene, hide, {scene.BackgroundOverlay})
	F.Call(Kit.ModelControls, scene.ControlFrame)
end

local function PaintSidebarTabs()
	for i = 1, 4 do
		local tab = _G["PaperDollSidebarTab" .. i]
		if parts[tab] then Kit.PaintTabBox(parts[tab], tab:GetChecked()) end
	end
end

-- Our painted icon for a sidebar (Media/Character, temp/prompts/icons/44-character-tab-icons.md),
-- told by the game's entry for the tab (PAPERDOLL_SIDEBARS[tab:GetID()], one of the
-- PAPERDOLL_SIDEBARTAB_* tables, else its name); nil: the game's icon (the pet's, or unknown).
-- Never by place: this client orders them stats, equipment manager, titles (mainline: stats,
-- titles, equipment manager), and the entries have no pane field.
local SIDEBAR_KINDS = {
	{"stats", "PAPERDOLL_SIDEBARTAB_STATS", "PAPERDOLL_SIDEBAR_STATS", "tab_stats"},
	{"titles", "PAPERDOLL_SIDEBARTAB_TITLES", "PAPERDOLL_SIDEBAR_TITLES", "tab_titles"},
	{"equipment", "PAPERDOLL_SIDEBARTAB_EQUIPMENTMANAGER", "PAPERDOLL_EQUIPMENTMANAGER", "tab_equipment"},
}
local function SidebarIcon(tab)
	local sidebars = _G.PAPERDOLL_SIDEBARS
	local info = type(sidebars) == "table" and sidebars[tab:GetID()]
	if type(info) ~= "table" then return nil end
	for _, kind in ipairs(SIDEBAR_KINDS) do
		local name = _G[kind[3]]
		if info == _G[kind[2]] or (name ~= nil and info.name == name) then
			return F.media .. "Media\\Character\\" .. kind[4]
		end
	end
end

local function DressSidebarTabs()
	for i = 1, 4 do
		local tab = _G["PaperDollSidebarTab" .. i]
		if IsFrame(tab) and not parts[tab] then
			local file = SidebarIcon(tab)
			for _, region in ipairs({tab:GetRegions()}) do
				-- frame, checked (and the game's icon when ours replaces it)
				if (region ~= tab.Icon or file) and region:IsObjectType("Texture") then region:SetAlpha(0) end
			end
			-- one row of separate boxes, our painted icon in each (without one, the game's Icon,
			-- its portrait / atlas / coordinates set by the game, stays: our box centred on it)
			parts[tab] = Kit.TabBox(tab, nil, nil, nil, nil, file and true)
			if file and parts[tab].icon then
				parts[tab].icon:SetTexture(file)
				parts[tab].icon:SetTexCoord(0, 1, 0, 1)
			end
		end
	end
	PaintSidebarTabs()
	if type(_G.PaperDollFrame_UpdateSidebarTabs) == "function" then
		hooksecurefunc("PaperDollFrame_UpdateSidebarTabs", PaintSidebarTabs)
	end
end


--[[ Stats ]]--

local function DressStat(frame)
	if parts[frame] then return end
	parts[frame] = true
	local background = frame.Background
	if IsFrame(frame.Title) then
		-- a category: our heading with a soft rule under it
		Fade(background)
		Kit.Font(frame.Title, "Heading", "title")
		Kit.Shadowed(frame.Title)
		local rule = Skin.Line(frame, "rimSoft", false, "BORDER")
		rule:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", T.space.sm, T.space.xs)
		rule:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -T.space.sm, T.space.xs)
	elseif IsFrame(frame.Label) then
		-- a row: a quiet stripe (the game shows it every other row), the label muted
		if IsFrame(background) and background:IsObjectType("Texture") then
			background:SetColorTexture(T.RGBA("text", STRIPE_ALPHA))
		end
		Kit.Font(frame.Label, "Body", "textMuted", true)
	end
end

local function DressStatsPane(pane)
	if not IsFrame(pane) or parts[pane] then return end
	parts[pane] = true
	FadeRegions(pane) -- its frame, scroll line and class art
	Kit.ScrollBar(pane.ScrollBar)
	Kit.EachElement(pane.ScrollBox, DressStat)
end


--[[ Bars (ColoredProgressBarTemplate) ]]--

-- our rounded fill (Kit.RoundFill) in the colour type's colour times the game's vertex colour
local function PaintBar(bar)
	local state = bars[bar]
	if not (state and IsFrame(bar.Fill)) then return end
	local kind = KIND_COLOURS[state[1]] or KIND_COLOURS[4]
	Kit.PaintRoundFill(state.round, kind[1] * state[2], kind[2] * state[3], kind[3] * state[4])
end

-- after bar:SetFillTextureByColorType(colorType): the colour type (the atlas stays the game's,
-- under ours)
local function AfterKind(bar, kind)
	local state = bars[bar]
	if not state then return end
	state[1] = KIND_COLOURS[kind] and kind or 4
	PaintBar(bar)
end

-- after bar:UpdateBarColor(color)
local function AfterColour(bar, color)
	local state = bars[bar]
	if not (state and type(color) == "table" and color.GetRGB) then return end
	state[2], state[3], state[4] = color:GetRGB()
	PaintBar(bar)
end

local function DressBar(bar)
	local fill, area = bar.Fill, bar.FillArea
	if not (IsFrame(bar) and IsFrame(fill) and IsFrame(area)) or bars[bar] then return end
	for _, region in ipairs({bar:GetRegions()}) do
		if region ~= fill and region:GetObjectType() == "Texture" then region:SetAlpha(0) end -- the track
	end
	local box = Sliced(bar, "fill", "BACKGROUND", -8, "track")
	box:SetPoint("LEFT", area, "LEFT", -Kit.OUTSET, 0)
	box:SetPoint("RIGHT", area, "RIGHT", Kit.OUTSET, 0)
	box:SetHeight(BAR_H)
	Sliced(bar, "rim", "ARTWORK", -8, "rimSoft"):SetAllPoints(box) -- (over the fill, under the text)
	-- the colour now: the atlas tells the type, the vertex colour the game's last colour
	local r, g, b = fill:GetVertexColor()
	local state = {KIND_BY_ATLAS[fill.GetAtlas and fill:GetAtlas() or ""] or 4, r or 1, g or 1, b or 1}
	state.round = Kit.RoundFill(bar, "BORDER", 1) -- (over the track, under the rim and the text)
	bars[bar] = state
	Kit.RoundFillOn(state.round, fill)
	PaintBar(bar)
	if type(bar.SetFillTextureByColorType) == "function" then hooksecurefunc(bar, "SetFillTextureByColorType", AfterKind) end
	if type(bar.UpdateBarColor) == "function" then hooksecurefunc(bar, "UpdateBarColor", AfterColour) end
end


--[[ Lists: headers, sub-headers, entries ]]--

local function PaintHeader(header)
	local glyph = parts[header]
	if type(glyph) ~= "table" or glyph == true then return end
	local atlas = header.StateIcon:GetAtlas()
	glyph:SetTexture(T.Texture(type(atlas) == "string" and atlas:find("plus", 1, true) and "plus" or "minus"))
end

local function DressHeader(header)
	FadeRegions(header) -- its bar, its hover copy and the +/- (StateIcon)
	Kit.ListHeader(header)
	local glyph = Glyph(header, "minus", 12, "OVERLAY", 0, "title")
	glyph:SetPoint("CENTER", header.StateIcon, "CENTER")
	Kit.Font(header.Name, "Heading", "title")
	parts[header] = glyph
end

local function PaintCollapse(button)
	local glyphs = parts[button]
	if type(glyphs) ~= "table" or not glyphs[1] then return end
	local normal = button:GetNormalTexture()
	local atlas = normal and normal:GetAtlas()
	local file = T.Texture(type(atlas) == "string" and atlas:find("closed", 1, true) and "plus" or "minus")
	glyphs[1]:SetTexture(file)
	glyphs[2]:SetTexture(file)
end

local function DressCollapse(button)
	FadeRegions(button) -- normal, pushed and highlight art (set again by the game: alpha holds)
	parts[button] = {Skin.HoverGlyph(button, "minus", 10)}
end

local function DressListElement(frame)
	if IsFrame(frame.StateIcon) and IsFrame(frame.Name) then
		if not parts[frame] then DressHeader(frame) end
		PaintHeader(frame)
		return
	end
	local collapse = frame.ToggleCollapseButton
	if IsFrame(collapse) then
		if not parts[collapse] then DressCollapse(collapse) end
		PaintCollapse(collapse)
	end
	local content = frame.Content
	if type(content) == "table" then
		local bar = content.ReputationBar or content.SkillsBar
		if IsFrame(bar) and not bars[bar] then DressBar(bar) end
	end
end

local function DressList(frame)
	if not IsFrame(frame) or parts[frame] then return end
	parts[frame] = true
	local box = frame.ScrollBox
	if IsFrame(box) then
		for _, child in ipairs({box:GetChildren()}) do
			if child ~= box.ScrollTarget then FadeRegions(child) end -- the scroll lines
		end
	end
	Kit.ScrollBar(frame.ScrollBar)
	Kit.EachElement(box, DressListElement)
end


--[[ Detail panes ]]--

local function DressRow(row)
	parts[row] = true
	local icon = row.Icon
	if IsFrame(row.IconSlot) and IsFrame(icon) then
		Fade(row.IconSlot)
		Kit.IconBox(row, icon)
	elseif IsFrame(row.Background) and IsFrame(row.Label) then
		-- a category: our heading look
		Fade(row.Background)
		Kit.Font(row.Label, "Heading", "title")
		local rule = Skin.Line(row, "rimSoft", false, "BORDER")
		rule:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", T.space.sm, T.space.xs)
		rule:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -T.space.sm, T.space.xs)
	end
end

local function DressRows(pane)
	local pools = pane.rowPools
	if type(pools) ~= "table" or type(pools.EnumerateActive) ~= "function" then return end
	for row in pools:EnumerateActive() do
		if IsFrame(row) and not parts[row] then F.Call(DressRow, row) end
	end
end

local function DressPane(pane, checks)
	if not IsFrame(pane) or parts[pane] then return end
	parts[pane] = true
	local divider = pane.Divider
	if IsFrame(divider) then
		Fade(divider)
		local line = Skin.Line(pane, "rimSoft", false, "BORDER")
		line:SetPoint("LEFT", divider, "LEFT")
		line:SetPoint("RIGHT", divider, "RIGHT")
	end
	Kit.ScrollBar(pane.DescriptionScrollBar)
	DressBar(pane.StandingBar or pane.RankBar or {})
	for _, key in ipairs(checks or {}) do F.Call(Kit.Check, pane[key]) end
	DressRows(pane)
	if type(pane.LayoutRows) == "function" then hooksecurefunc(pane, "LayoutRows", DressRows) end
end


--[[ Setup ]]--

local function Setup()
	if dressed then return end
	window = _G.CharacterFrame
	-- not the frame we know (Camelot's side tabs): nothing is touched
	if not (IsFrame(window) and IsFrame(window.ModeTabs) and IsFrame(window.LeftPaneHost)) then return end
	if Kit.MustWait(window) then -- (only a protected window waits out combat: Kit.MustWait)
		F:RegisterEventOnce("PLAYER_REGEN_ENABLED", function() F.Call(Setup) end)
		return
	end
	dressed = true

	-- (each part on its own: one that fails leaves the others dressed)
	F.Call(DressWindow)
	F.Call(DressToggle)
	F.Call(DressModeTabs)
	if type(window.RefreshDisplay) == "function" then
		hooksecurefunc(window, "RefreshDisplay", function() F.Call(DressModeTabs) end)
	end
	if type(window.UpdateCharacterModeTabPortrait) == "function" then
		hooksecurefunc(window, "UpdateCharacterModeTabPortrait", function()
			local tab = window.ModeTabs.CharacterTab
			if tab then F.Call(SyncModeTabIcon, tab) end
		end)
	end

	local paperDoll = _G.PaperDollFrame
	if IsFrame(paperDoll) then
		F.Call(FadeRegions, paperDoll.TopBackgroundStripHost)
		for _, key in ipairs({"TitleManagerPane", "EquipmentManagerPane"}) do
			local pane = paperDoll[key]
			if IsFrame(pane) then
				F.Call(FadeRegions, pane)
				F.Call(Kit.ScrollBar, pane.ScrollBar)
			end
		end
	end
	F.Call(DressSlots)
	F.Call(DressModel)
	F.Call(DressSidebarTabs)
	F.Call(DressStatsPane, _G.CharacterStatsPaneScrollBox)
	F.Call(DressStatsPane, _G.CharacterStatsPanePetScrollBox)

	local reputation = _G.ReputationFrame
	F.Call(DressList, reputation)
	if IsFrame(reputation) then
		F.Call(DressPane, reputation.ReputationDetailFrame, {"AtWarCheckbox", "MakeInactiveCheckbox", "WatchFactionCheckbox"})
	end
	local skills = _G.SkillsFrame
	F.Call(DressList, skills)
	if IsFrame(skills) then F.Call(DressPane, skills.SkillDetailFrame) end
	local pvp = _G.PVPRankFrame
	if IsFrame(pvp) then F.Call(DressPane, pvp.DetailFrame) end

	-- (their own addons: loaded with the game, but on their own schedule)
	Kit.WhenLoaded("Blizzard_TokenUI", function()
		F.Call(DressList, _G.TokenFrame)
		F.Call(DressPane, _G.TokenDetailFrame, {"InactiveCheckbox", "BackpackCheckbox"})
	end)
	Kit.WhenLoaded("Blizzard_Statistics", function() F.Call(DressList, _G.StatisticsFrame) end)
end

function Character.Apply()
	F.Call(Setup)
end

F.Skins:Register("character", Character)
