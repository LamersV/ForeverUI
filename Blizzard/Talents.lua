--[[
	ForeverUI - Talents: the game's talents window ("Talentos") in our look (see Blizzard/Core.lua for the rules)

	One window like ours (Blizzard/Window.lua): dark body, thin gold rim, a line under the title,
	our close button; our medallion in the top left corner (Kit.MedallionArt) with our painted
	talents icon (the spellbook's while the book shows), the game's portrait faded; the stone
	frame around the trees goes, the class art stays (a little darker,
	in our soft gold rim, our lines between the three trees); the "Primary / Secondary" tabs as one
	row of separate boxes (the selected one in cyan) right of the medallion, the search box like
	our inputs on the same band, its options button's right edge on the art's; the unspent points
	in our box inside the art's top right corner; the apply button (and the spec's activate
	button) as our buttons; the trees' names and spent points in our fonts; the talent nodes'
	icons in our boxes, the rim in the node's state (locked neutral, available soft gold, ranks
	bought gold, maxed green), the rank in our number font in a small dark box. The arrows
	between nodes (gold or grey atlases already), the other addon's plan badges (Talents
	Forever's) and what everything does stay the game's.

	What this client's code is (Blizzard_PlayerSpells, load on demand, with its Camelot files,
	build 1.60.1.70938; not the classic PlayerTalentFrame / TalentFrame):
	  * PlayerSpellsFrame (PortraitFrameTemplate, Camelot): the spellbook's window too
	    (Blizzard/SpellBook.lua dresses the same window body, title and buttons: both skins use
	    Blizzard/Window.lua's pieces, which dress a frame once). talentsWidth / talentsHeight
	    1218 x 708; IsTabSystemAvailable is false (its own bottom TabSystem is never used).
	    TitleContainer.TitleText (PlayerSpellsFrameTitleText), CloseButton (28 x 28 at TOPRIGHT
	    0, +3, Camelot)
	  * TalentsFrame (ClassTalentsFrameTemplate < TalentFrameBaseTemplate, Camelot XML; 1212 x 681
	    at the window's BOTTOM 0, 4, frame level 100). Its art: Background (Talents-Background-c60,
	    701 high, the stone frame), ClassBackground (the class art, 70 below Background's top to
	    36 above its bottom; its atlas set again by UpdateSpecBackground), the animated clouds /
	    particles / activation FX over it (BACKGROUND 2 and 3), BackgroundBorder (OVERLAY,
	    Talents-inner-frame-c60, 2 / 4 past ClassBackground), DividerHorizontalLeft / -Right (its
	    top) and DividerVerticalLeft / -Right (between the trees). No code sets these textures'
	    alpha (the animations only touch the clouds, particles, overlays and FX)
	  * TabSystem (TabSystemTemplate, tabTemplate ClassTalentsFrameTabTemplate <
	    TabSystemButtonTemplate, isTabOnTop): at BackgroundBorder's TOPLEFT 70, -4; the two
	    tabs (DUAL_SPEC_PRIMARY / DUAL_SPEC_SECONDARY) added by InitializeTabSystem in OnLoad
	    (AddTab: from the tab system's pool), 32 high, 150 to 200 wide, 1 apart. Each tab's art
	    is Left / Middle / Right, LeftActive / MiddleActive / RightActive (SetShown by
	    SetTabSelected), LeftHighlight / MiddleHighlight / RightHighlight; HandleRotation
	    re-anchors and rotates them (never an alpha). Text: GameFontNormal / GameFontHighlight
	    (SetNormalFontObject in SetTabSelected), 4 below the tab's centre (GetTextYOffset),
	    with a check mark or lock markup (GetTabText). A selected tab is disabled. Hidden
	    while inspecting (UpdateInspecting). TabSystem's only anchor is the XML one: no code
	    (TabSystemTemplates, the frame's, PlayerSpellsFrame's, gamepad setup included) sets it
	    again; its Layout (HorizontalLayoutFrame) anchors the tabs inside it and sizes it
	  * ClassCurrencyDisplay (ClassTalentCurrencyDisplayTemplate, a ResizeLayoutFrame at
	    BackgroundBorder's TOPRIGHT -20, -6, no code anchors it again; its Layout only sizes it):
	    Border (Talents-Square-Box-c60, at its RIGHT),
	    UnspentLabel (UNSPENT_POINTS, SystemFont_Shadow_Med1, its right 60 past Border's left),
	    CurrentAmountContainer.CurrencyAmount (Game32Font_Shadow2; SetAmount sets its text and
	    its colour, green or grey, then MarkDirty: the frame sizes itself to its regions)
	  * ApplyButton (UIPanelButtonNoTooltipTemplate, 164 x 22, Background's BOTTOM 0, 8): Left /
	    Middle / Right (SetTexture by its OnMouseDown / Up / Show / Enable / Disable scripts,
	    never an alpha), a HighlightTexture, YellowGlow (shown with changes pending: kept);
	    SetEnabled only in UpdateConfigButtonsState (followed). ActiveSpec.ActivateButton is the
	    same template. UndoButton / ResetButton (IconButtonTemplate, atlas icons) stay the game's
	  * SearchBox (SpellSearchBoxTemplate, as the spellbook's: Left / Middle / Right, searchIcon,
	    Instructions: Kit.SearchBox, repainted from its own scripts), anchored in code: SetSearchBoxDefaultPosition (OnLoad and
	    every UpdateInspecting; followed) at BackgroundBorder's TOPRIGHT -32, 4, the frame's
	    BOTTOMLEFT 53, 27 while inspecting, next to the gamepad icons by PlayerSpellsFrame's
	    InitializeGamepad. SearchOptionsDropdown (its look the game's) at the box's RIGHT 3, -2
	  * tree headers (ClassTalentTreeHeaderTemplate, frame level 1010) from treeHeaderPool, made
	    again by every RefreshTreeHeaders (from UpdateTreeCurrencyInfo: followed) and listed in
	    the frame's treeHeaders: Icon (round mask), MainRing, Name (GameFontWhiteLarge, outline;
	    SetText only), TextBackground and Text (the points spent, GameFontNormal; SetText only),
	    Divider
	  * the talent nodes (Blizzard_SharedTalentUI; Camelot's are ClassTalentButtonSquareTemplate,
	    artSet TalentButtonArtMixin.ArtSet.Square, no icon mask): pooled per template in
	    ButtonsParent (AcquireTalentButton, frame level 1000; not secure templates: plain Buttons
	    whose clicks call C_Traits through the frame), each acquired one given its node by
	    SetNodeID -> UpdateNodeInfo (its full update) -> the frame's OnButtonNodeIDSet (followed;
	    the ones shown at our first pass from EnumerateAllTalentButtons). Regions: Shadow, Icon
	    (BORDER, 36 x 36; SetTexture / SetAtlas by UpdateIconTexture, followed: our crop again),
	    DisabledOverlay (BORDER 1, black, alpha 0.25 / 0.7 when dimmed), StateBorder and
	    StateBorderHover (ARTWORK; SetBorderAtlas sets their atlas and the hover one's alpha),
	    BorderSheen (alpha set by UpdateStateBorder, translated by its animation),
	    SelectableGlow (alpha animated), Glow, Ghost, SpendText (OVERLAY 2, BOTTOM 11, 4;
	    SystemFont16_Shadow_ThickOutline set once in OnLoad, its colour by ApplyVisualState) and
	    four black copies of it (spendTextShadows: the outline), SearchIcon. The state:
	    CalculateVisualState -> SetVisualState (self.visualState, then ApplyVisualState ->
	    UpdateStateBorder, followed: Camelot's override picks the border by the state;
	    TalentButtonUtil.BaseVisualState: Normal = ranks bought, Selectable, Maxed, Gated / Locked /
	    Disabled, RefundInvalid / DisplayError); SetVisualState returns early when the state
	    holds, so the rank's changes are followed by UpdateSpendText (every FullUpdate).
	    Other nodes (circles, choices, the choice flyout) stay the game's
	  * the arrows between nodes (ClassTalentEdgeArrowTemplate, pooled, their atlases set by
	    their UpdateState): already gold when active and grey when not, left alone. The small dark
	    boxes with a gold number at a node's top left are TalentsForeverBook's plan badges (its
	    overlay frame): not ours, left alone

	Taint: as every skin, only looks: our textures are made on the game's frames but kept in
	Blizzard/Window.lua's weak table; hooks are hooksecurefunc only (each tab's SetTabSelected,
	the tab system's AddTab, the frame's UpdateConfigButtonsState, RefreshTreeHeaders,
	SetSearchBoxDefaultPosition and OnButtonNodeIDSet, each node's UpdateStateBorder /
	UpdateSpendText / UpdateIconTexture, the search box globals); nothing of the game's is shown,
	hidden, sized or scripted (the unspent points frame sizes itself to its regions: our box
	there makes it LABEL_PAD wider to the left, where nothing is anchored to it). Moved, out of
	combat only: TabSystem and ClassCurrencyDisplay once (nothing anchors them again), the search
	box after each time the game gives it its default anchor (only that one). A point is not a
	Lua value: the game's code reading it back stays untainted, and none of these frames is
	protected. The first pass waits for the end of combat.
--]]

local _, F = ...
local T = F.Theme
local Skin = T.Skin
local Kit = F.SkinKit
local IsFrame, Fade, FadeRegions, Sliced = Kit.IsFrame, Kit.Fade, Kit.FadeRegions, Kit.Sliced

F.AddStrings({
	OPT_SKIN_TALENTS = "Talents window in ForeverUI's look",
	OPT_SKIN_TALENTS_TIP = "The talents window like ForeverUI's windows: dark body, our tabs, buttons and search box, the talents in our boxes with the rim in their state's colour, the trees' names in our fonts, our painted class art and spec icons.",
}, {
	OPT_SKIN_TALENTS = "Janela de talentos no visual do ForeverUI",
	OPT_SKIN_TALENTS_TIP = "A janela de talentos como as janelas do ForeverUI: fundo escuro, nossas abas, botões e caixa de busca, os talentos nas nossas caixas com o filete na cor do seu estado, os nomes das árvores nas nossas fontes, a nossa arte pintada da classe e os nossos ícones de especialização.",
})

local Talents = {}
local parts = Kit.parts
local window, talents -- the game's PlayerSpellsFrame and its TalentsFrame
local dressed = false

local TITLE_H = 25 -- the title bar (as the spellbook's: the same window)
-- a tab's box: TAB_INSET in from its sides (the tab system lays them 1 apart: a small gap
-- between two), TAB_H high, centred on the tab's text (4 below the tab's centre)
local TAB_INSET, TAB_H, TAB_Y = 2, 22, -4
local SHADE_ALPHA = 0.3 -- our shade over the class art
local LABEL_PAD = 10 -- the unspent points' box past its label's left
local ROW_H = 22 -- the search box
-- The band above the class art (talents: the window 708 high, TalentsFrame 681 at its BOTTOM 0, 4,
-- Background 701 high from its bottom, ClassBackground 70 below Background's top: the art's top
-- 73 below the window's, our title line 25 below it): the tabs' and the search box's middle
-- BAND_Y above the art's top (half way)
local BAND_Y = 24
local ROW_MARGIN = 12 -- the tabs (left) and the search row (right) in from the art's edges
-- the tabs' row also clear of the medallion (Kit.MEDALLION in the window's corner, 0..50 down:
-- across the band): MEDAL_ROOM further right
local MEDAL_ROOM = Kit.MEDALLION
-- the medallion's painted icon: the talents', or the book's while it shows (as Blizzard/SpellBook.lua)
local BOOK_ICON, TALENTS_ICON = "Media/Micro/micro_spellbook", "Media/Micro/micro_talents"
local SEARCH_GAP = 3 -- the game's search options button: LEFT 3 right of the search box's RIGHT
local CURRENCY_MARGIN = ROW_MARGIN -- the unspent points inside the art's top right corner
-- talent nodes: our box NODE_OUTSET past the icon; the rank in our number font, in a small box
local NODE_OUTSET = 1
local SPEND_SIZE = 13
local SPEND_PAD_X, SPEND_PAD_Y = 3, 2
local CROP = Kit.CROP


--[[ The frame's art: the stone frame goes, the class art stays (darker, in our rim) ]]--

local function DressArt()
	if parts[talents] then return end
	Fade(talents.Background)
	Fade(talents.BackgroundBorder)
	Fade(talents.DividerHorizontalLeft)
	Fade(talents.DividerHorizontalRight)
	local art = talents.ClassBackground
	if not IsFrame(art) then return end
	-- (BORDER: over all of the frame's BACKGROUND art and its animations, under the talent
	-- buttons and the headers, which are child frames)
	local shade = talents:CreateTexture(nil, "BORDER", nil, -8)
	shade:SetColorTexture(0, 0, 0, SHADE_ALPHA)
	shade:SetAllPoints(art)
	Sliced(talents, "rim", "OVERLAY", 1, "rimSoft"):SetAllPoints(art)
	-- between the trees: our line where the game's divider is
	for _, key in ipairs({"DividerVerticalLeft", "DividerVerticalRight"}) do
		local divider = talents[key]
		if IsFrame(divider) then
			Fade(divider)
			local line = Skin.Line(talents, "rimSoft", true, "BORDER")
			line:SetPoint("TOP", divider, "TOP")
			line:SetPoint("BOTTOM", divider, "BOTTOM")
		end
	end
	parts[talents] = shade
end

-- Our painted class art (Media\Talents\bg_<class>: the three trees side by side, like the game's
-- one atlas per class) on the art and its activation copies; the game sets its atlas again on
-- every UpdateSpecBackground: ours after it. A class we have no art for keeps the game's.
local CLASS_ART = {WARRIOR = true, PALADIN = true, HUNTER = true, ROGUE = true, PRIEST = true,
	SHAMAN = true, MAGE = true, WARLOCK = true, DRUID = true}

local function PaintClassArt()
	local _, class = UnitClass("player")
	if not CLASS_ART[class] then return end
	local file = F.media .. "Media\\Talents\\bg_" .. class:lower()
	for _, key in ipairs({"ClassBackground", "OverlayBackgroundRight", "OverlayBackgroundMid", "BackgroundFlash"}) do
		local texture = talents[key]
		if IsFrame(texture) and texture:IsObjectType("Texture") then
			texture:SetTexture(file)
			texture:SetTexCoord(0, 1, 0, 1)
		end
	end
end


--[[ Tabs: Primary / Secondary ]]--

local function PaintTab(tab)
	local box = parts[tab]
	if not box then return end
	Kit.PaintTabBox(box, type(tab.IsSelected) == "function" and tab:IsSelected())
end

-- One row of separate boxes (Kit.TabBox, not square: as wide as the tab less TAB_INSET on each
-- side); the game's text (gold, white when selected, its check mark or lock) stays.
local function DressTab(tab)
	if not IsFrame(tab) or parts[tab] then return end
	FadeRegions(tab) -- the tab art, active art and highlight (shown / hidden by SetTabSelected)
	local box = Kit.TabBox(tab)
	box.fill:ClearAllPoints()
	box.fill:SetPoint("LEFT", tab, "LEFT", TAB_INSET, TAB_Y)
	box.fill:SetPoint("RIGHT", tab, "RIGHT", -TAB_INSET, TAB_Y)
	box.fill:SetHeight(TAB_H)
	parts[tab] = box
	if type(tab.SetTabSelected) == "function" then hooksecurefunc(tab, "SetTabSelected", PaintTab) end
	PaintTab(tab)
end

local function DressTabs(system)
	if type(system.tabs) ~= "table" then return end
	for _, tab in ipairs(system.tabs) do
		if not parts[tab] then F.Call(DressTab, tab) end
	end
end

-- The row MEDAL_ROOM in from the art's left edge (clear of the medallion), in the middle of the band above
-- the art. The tab system's only anchor is its XML one (nothing in its code, the frame's or
-- PlayerSpellsFrame's sets it again; its Layout places the tabs inside it and sizes it), so it
-- moves once, out of combat, the tabs and their click areas with it.
local function PlaceTabs(system)
	system:ClearAllPoints()
	system:SetPoint("LEFT", talents.ClassBackground, "TOPLEFT", MEDAL_ROOM + ROW_MARGIN - TAB_INSET, BAND_Y - TAB_Y)
end


--[[ Medallion ]]--

-- The window's medallion (Kit.MedallionArt: our rounded square in the corner) on a frame of
-- ours over the talents and the book (they cover the window), taking no mouse; its icon the
-- talents' or the book's (PaintMedallion). The game's portrait goes with the portrait frame
-- (Kit.FadePortraitFrame). Blizzard/SpellBook.lua dresses the same one: parts[PortraitContainer]
-- holds our icon (as Kit.Medallion's), whichever skin made it.
local function DressMedallion()
	local container = window.PortraitContainer
	if not IsFrame(container) or parts[container] then return end
	local top = window:GetFrameLevel()
	for _, child in ipairs({window:GetChildren()}) do top = math.max(top, child:GetFrameLevel()) end
	local holder = CreateFrame("Frame", nil, window)
	holder:SetSize(Kit.MEDALLION, Kit.MEDALLION)
	holder:SetPoint("TOPLEFT", window, "TOPLEFT", Kit.MEDAL_X, Kit.MEDAL_Y)
	holder:SetFrameLevel(top + 1)
	local _, _, icon = Kit.MedallionArt(holder, holder, holder, 0, 0)
	parts[holder] = icon
	parts[container] = {icon = icon}
end

local function PaintMedallion()
	local book = window.SpellBookFrame
	Kit.PaintMedallion(window, (IsFrame(book) and book:IsShown()) and BOOK_ICON or TALENTS_ICON)
end


--[[ Unspent points ]]--

-- Our box from the label's left to the game's box's right (the label may run into it), as high
-- as the game's box; the label in our font, the number in our title font (its colour, green or
-- grey, and size stay the game's).
local function DressCurrency(display)
	if not IsFrame(display) or parts[display] then return end
	local border, label = display.Border, display.UnspentLabel
	if not (IsFrame(border) and IsFrame(label)) then return end
	Fade(border)
	local fill = Sliced(display, "fill", "BACKGROUND", -8, "control")
	fill:SetPoint("LEFT", label, "LEFT", -LABEL_PAD, 0)
	fill:SetPoint("RIGHT", border, "RIGHT", 0, 0)
	fill:SetPoint("TOP", border, "TOP", 0, 0)
	fill:SetPoint("BOTTOM", border, "BOTTOM", 0, 0)
	Sliced(display, "rim", "BORDER", -8, "rimSoft"):SetAllPoints(fill)
	if Kit.Font(label, "Body", "text", true) then Kit.Shadowed(label) end
	local container = display.CurrentAmountContainer
	local amount = type(container) == "table" and container.CurrencyAmount
	if Kit.Font(amount, "Title", nil, true) then Kit.Shadowed(amount) end
	parts[display] = fill
end

-- Inside the art's top right corner, CURRENCY_MARGIN in (the game's: 2 below the art's top, over
-- its rim). Its only anchor is its XML one (no code sets it again; its Layout sizes it from its
-- regions, from its TOPRIGHT): moved once, out of combat.
local function PlaceCurrency(display)
	display:ClearAllPoints()
	display:SetPoint("TOPRIGHT", talents.ClassBackground, "TOPRIGHT", -CURRENCY_MARGIN, -CURRENCY_MARGIN)
end


--[[ Buttons: apply, activate ]]--

local function PaintButton(button)
	local part = parts[button]
	if type(part) ~= "table" then return end
	local style = Skin.styles.button[button:IsEnabled() and "normal" or "disabled"]
	part.fill:SetVertexColor(T.RGBA(style[1]))
	part.rim:SetVertexColor(T.RGBA(style[2]))
end

-- Our button box over the game's three-part art (its textures are set again by its scripts:
-- alpha holds); the text and the pending-changes glow stay the game's.
local function DressButton(button)
	if not IsFrame(button) or parts[button] then return end
	Fade(button.Left)
	Fade(button.Middle)
	Fade(button.Right)
	Fade(button:GetHighlightTexture())
	local fill = Sliced(button, "fill", "BACKGROUND", -8)
	fill:SetAllPoints(button)
	local rim = Sliced(button, "rim", "BORDER", -8)
	rim:SetAllPoints(fill)
	Sliced(button, "rim", "HIGHLIGHT", 0, "rimStrong"):SetAllPoints(fill)
	parts[button] = {fill = fill, rim = rim}
	PaintButton(button)
end


--[[ Search box (as Blizzard/SpellBook.lua's: the same template) ]]--


local function DressSearch(box)
	Kit.SearchBox(box, ROW_H)
end


-- The search box on the band's middle, its options button's right edge on the art's right edge
-- (the button hangs SEARCH_GAP right of the box: SetSearchBoxDefaultPosition). The game anchors
-- the box again in code (SetSearchBoxDefaultPosition from UpdateInspecting; BOTTOMLEFT while
-- inspecting; next to the gamepad icons under the gamepad UI): ours replaces only its default
-- anchor (BOTTOMRIGHT on BackgroundBorder), after each time the game sets it, out of combat.
local function PlaceSearch()
	local box, options, border = talents.SearchBox, talents.SearchOptionsDropdown, talents.BackgroundBorder
	if not (IsFrame(box) and IsFrame(options)) then return end
	local point, relativeTo = box:GetPoint(1)
	if point ~= "BOTTOMRIGHT" or relativeTo ~= border then return end
	local width = options:GetWidth()
	if type(width) ~= "number" or width <= 0 then return end
	box:ClearAllPoints()
	box:SetPoint("RIGHT", talents.ClassBackground, "TOPRIGHT", -(width + SEARCH_GAP + ROW_MARGIN), BAND_Y)
end

local function QueuePlaceSearch()
	F:RunOutOfCombat("ForeverUI.Talents.Search", function() F.Call(PlaceSearch) end)
end


--[[ Talent nodes (the square ones: Camelot's SpendSquare) ]]--

-- The rim's colour from the state the game computed (button.visualState, set before
-- ApplyVisualState -> UpdateStateBorder) and the ranks bought (nodeInfo.ranksPurchased): locked,
-- gated or out of reach neutral; available and untouched soft gold; ranks bought gold; maxed
-- green; an invalid refund or a display error red.
local function NodeColour(button)
	local util = _G.TalentButtonUtil
	local states = type(util) == "table" and util.BaseVisualState
	local state = button.visualState
	if type(states) ~= "table" or state == nil then return "rimSoft" end
	if state == states.Maxed then return "success" end
	if state == states.RefundInvalid or state == states.DisplayError then return "danger" end
	if state == states.Gated or state == states.Locked or state == states.Disabled then return "edge" end
	local info = button.nodeInfo
	local bought = type(info) == "table" and tonumber(info.ranksPurchased) or 0
	if state == states.Normal or bought > 0 then return "gold" end
	return "rimSoft"
end

local function PaintNode(button)
	local part = parts[button]
	if type(part) ~= "table" or not part.node then return end
	part.rim:SetVertexColor(T.RGBA(NodeColour(button)))
	-- (SetBorderAtlas sets the hover border's alpha, UpdateStateBorder the sheen's, again)
	Fade(button.StateBorderHover, true)
	Fade(button.BorderSheen, true)
	local text = button.SpendText
	if part.box then
		local shown = IsFrame(text) and (text:GetText() or "") ~= ""
		part.box:SetShown(shown)
		part.boxRim:SetShown(shown)
	end
end

local function CropNode(button)
	local icon = button.Icon
	if parts[button] and IsFrame(icon) then icon:SetTexCoord(CROP, 1 - CROP, CROP, 1 - CROP) end
end

local function IsSquareNode(button)
	local mixin = _G.TalentButtonArtMixin
	local sets = type(mixin) == "table" and mixin.ArtSet
	local art = button.artSet
	return type(sets) == "table" and art ~= nil and (art == sets.Square or art == sets.LegacySquare)
end

-- The node's frame, state border, its hover copy, shadow, sheen and green pulse fade; the icon,
-- cropped, in our box (rim hugging it, in the state's colour; gold under the mouse); the rank in
-- our number font in a small dark box (shown while the game gives it a text). The game's
-- dimming (desaturated icon, DisabledOverlay), glow, ghost and search mark stay.
local function DressNode(button)
	if parts[button] or not IsFrame(button) or not IsSquareNode(button) then return end
	if InCombatLockdown() and button:IsProtected() then return end
	local icon = button.Icon
	if not (IsFrame(icon) and icon:IsObjectType("Texture")) then return end
	Fade(button.Shadow)
	Fade(button.StateBorder)
	Fade(button.StateBorderHover, true)
	Fade(button.BorderSheen, true) -- (its alpha set by UpdateStateBorder, moved by its animation)
	Fade(button.SelectableGlow, true) -- (its alpha animated)
	Kit.Around(Sliced(button, "fill", "BACKGROUND", -8, "control"), icon, NODE_OUTSET)
	-- (over the icon, BORDER, and the game's dimming, BORDER 1)
	local rim = Kit.Around(Sliced(button, "rim", "ARTWORK", 3, "rimSoft"), icon, NODE_OUTSET)
	Kit.Around(Sliced(button, "rim", "HIGHLIGHT", 0, "rimStrong"), icon, NODE_OUTSET)
	local part = {node = true, rim = rim}
	local text = button.SpendText
	if IsFrame(text) and text:IsObjectType("FontString") then
		local path = T.font.Number:GetFont()
		if path then text:SetFont(path, SPEND_SIZE, "") end
		Kit.Shadowed(text)
		-- (its four black copies make the game's outline)
		if type(button.spendTextShadows) == "table" then
			for _, shadow in ipairs(button.spendTextShadows) do Fade(shadow) end
		end
		-- (under the text, OVERLAY 2)
		local box = Sliced(button, "fill", "OVERLAY", 0)
		box:SetVertexColor(T.RGBA("window", 0.9))
		box:SetPoint("TOPLEFT", text, "TOPLEFT", -SPEND_PAD_X, SPEND_PAD_Y)
		box:SetPoint("BOTTOMRIGHT", text, "BOTTOMRIGHT", SPEND_PAD_X, -SPEND_PAD_Y)
		local boxRim = Sliced(button, "rim", "OVERLAY", 1, "rimSoft")
		boxRim:SetAllPoints(box)
		part.box, part.boxRim = box, boxRim
	end
	parts[button] = part
	CropNode(button)
	for _, method in ipairs({"UpdateStateBorder", "UpdateSpendText"}) do
		if type(button[method]) == "function" then hooksecurefunc(button, method, PaintNode) end
	end
	if type(button.UpdateIconTexture) == "function" then hooksecurefunc(button, "UpdateIconTexture", CropNode) end
	PaintNode(button)
end

local function DressNodes()
	if type(talents.EnumerateAllTalentButtons) ~= "function" then return end
	for button in talents:EnumerateAllTalentButtons() do
		if not parts[button] then F.Call(DressNode, button) end
	end
end


--[[ Tree headers ]]--

-- The tree's name in our title font (the game's size and outline: it sits on the class art) and
-- gold; the points spent in our heading font (the game's size and colour).
local function DressHeader(header)
	parts[header] = true
	local name = header.Name
	if IsFrame(name) and name:IsObjectType("FontString") then
		local path = T.font.Title:GetFont()
		local _, size, flags = name:GetFont()
		if path and type(size) == "number" and size > 0 then name:SetFont(path, size, flags or "OUTLINE") end
		name:SetTextColor(T.RGBA("title"))
		Kit.Shadowed(name)
	end
	if Kit.Font(header.Text, "Heading", nil, true) then Kit.Shadowed(header.Text) end
end

-- Our painted spec icon (Media\Specs\<class>_<spec>, with its own badge and outline) on the
-- header's Icon, whole. Chosen by the player's class and the header's icon file ID (the
-- TalentTab icons: 132292 is warrior Arms and rogue Assassination, so the class is part of the
-- key); an unknown ID falls back to the header's place among the headers (left to right = the
-- trees' order 0, 1, 2); nothing known: the game's icon stays.
local SPECS = {
	WARRIOR = {"arms", "fury", "protection"},
	PALADIN = {"holy", "protection", "retribution"},
	HUNTER = {"beastmastery", "marksmanship", "survival"},
	ROGUE = {"assassination", "combat", "subtlety"},
	PRIEST = {"discipline", "holy", "shadow"},
	SHAMAN = {"elemental", "enhancement", "restoration"},
	MAGE = {"arcane", "fire", "frost"},
	WARLOCK = {"affliction", "demonology", "destruction"},
	DRUID = {"balance", "feral", "restoration"},
}
local SPEC_ICONS = { -- [class][icon file ID] = spec
	WARRIOR = {[132292] = "arms", [132347] = "fury", [134952] = "protection"},
	PALADIN = {[135920] = "holy", [135893] = "protection", [135873] = "retribution"},
	HUNTER = {[132164] = "beastmastery", [132222] = "marksmanship", [132215] = "survival"},
	ROGUE = {[132292] = "assassination", [132090] = "combat", [132320] = "subtlety"},
	PRIEST = {[135987] = "discipline", [237542] = "holy", [136207] = "shadow"},
	SHAMAN = {[136048] = "elemental", [136051] = "enhancement", [136052] = "restoration"},
	MAGE = {[135932] = "arcane", [135810] = "fire", [135846] = "frost"},
	WARLOCK = {[136145] = "affliction", [136172] = "demonology", [136186] = "destruction"},
	DRUID = {[136096] = "balance", [132276] = "feral", [136041] = "restoration"},
}

local function HeaderPlace(header)
	local list, left = talents and talents.treeHeaders, header:GetLeft()
	if type(list) ~= "table" or type(left) ~= "number" or F.IsSecret(left) then return end
	local place, count = 1, 0
	for _, other in ipairs(list) do
		if IsFrame(other) and other:IsShown() then
			local x = other:GetLeft()
			if type(x) == "number" and not F.IsSecret(x) then
				count = count + 1
				if x < left - 1 then place = place + 1 end
			end
		end
	end
	if count == 3 then return place end
end

local function SpecOf(header)
	local _, class = UnitClass("player")
	local specs = SPECS[class]
	if not specs then return end
	local info = header.displayInfo
	local icon = type(info) == "table" and info.icon
	local byIcon = type(icon) == "number" and not F.IsSecret(icon) and SPEC_ICONS[class][icon]
	if byIcon then return byIcon end
	local place = HeaderPlace(header)
	return place and specs[place]
end

local function PaintHeaderIcon(header)
	if not IsFrame(header) then return end
	local icon = header.Icon
	if not (IsFrame(icon) and icon:IsObjectType("Texture")) then return end
	local spec = SpecOf(header)
	local _, class = UnitClass("player")
	if not (spec and class) then return end
	icon:SetTexture(F.media .. "Media\\Specs\\" .. class:lower() .. "_" .. spec)
	icon:SetTexCoord(0, 1, 0, 1)
end

local hooked = setmetatable({}, {__mode = "k"})

local function DressHeaders()
	local headers = talents.treeHeaders
	if type(headers) ~= "table" then return end
	for _, header in ipairs(headers) do
		if IsFrame(header) then
			if not parts[header] then F.Call(DressHeader, header) end
			-- (Setup sets the game's icon again, on every refresh: ours after it)
			if type(header.Setup) == "function" and not hooked[header] then
				hooked[header] = true
				hooksecurefunc(header, "Setup", function(self) F.Call(PaintHeaderIcon, self) end)
			end
			F.Call(PaintHeaderIcon, header)
		end
	end
end


--[[ Setup ]]--

local function Setup()
	if dressed then return end
	window = _G.PlayerSpellsFrame
	talents = window and window.TalentsFrame
	-- not the frame we know (Camelot's talents in PlayerSpellsFrame): nothing is touched
	if not (IsFrame(window) and IsFrame(talents) and IsFrame(talents.ClassBackground)) then return end
	if Kit.MustWait(window) then -- (only a protected window waits out combat: Kit.MustWait)
		F:RegisterEventOnce("PLAYER_REGEN_ENABLED", function() F.Call(Setup) end)
		return
	end
	dressed = true

	-- (each part on its own: one that fails leaves the others dressed; the window's pieces are
	-- dressed once, whichever of this skin and the spellbook's comes first)
	F.Call(Kit.Body, window, TITLE_H)
	F.Call(Kit.FadePortraitFrame, window)
	F.Call(DressMedallion)
	F.Call(PaintMedallion)
	if type(window.SetTab) == "function" then
		hooksecurefunc(window, "SetTab", function() F.Call(PaintMedallion) end)
	end
	F.Call(Kit.Title, window, {text = _G.PlayerSpellsFrameTitleText})
	F.Call(Kit.TitleButton, window.CloseButton or _G.PlayerSpellsFrameCloseButton, Kit.TITLE_RIGHT, "close")
	F.Call(DressArt)
	F.Call(PaintClassArt)
	if type(talents.UpdateSpecBackground) == "function" then
		hooksecurefunc(talents, "UpdateSpecBackground", function() F.Call(PaintClassArt) end)
	end

	local tabs = talents.TabSystem
	if IsFrame(tabs) then
		F.Call(DressTabs, tabs)
		F.Call(PlaceTabs, tabs)
		if type(tabs.AddTab) == "function" then hooksecurefunc(tabs, "AddTab", DressTabs) end
	end

	local currency = talents.ClassCurrencyDisplay
	F.Call(DressCurrency, currency)
	if IsFrame(currency) then F.Call(PlaceCurrency, currency) end
	F.Call(DressButton, talents.ApplyButton)
	local active = talents.ActiveSpec
	if IsFrame(active) then F.Call(DressButton, active.ActivateButton) end
	if type(talents.UpdateConfigButtonsState) == "function" then
		hooksecurefunc(talents, "UpdateConfigButtonsState", function(frame)
			F.Call(PaintButton, frame.ApplyButton)
		end)
	end

	F.Call(DressSearch, talents.SearchBox)
	F.Call(PlaceSearch)
	if type(talents.SetSearchBoxDefaultPosition) == "function" then
		hooksecurefunc(talents, "SetSearchBoxDefaultPosition", QueuePlaceSearch)
	end

	F.Call(DressHeaders)
	if type(talents.RefreshTreeHeaders) == "function" then
		hooksecurefunc(talents, "RefreshTreeHeaders", function() F.Call(DressHeaders) end)
	end

	-- the nodes: pooled (AcquireTalentButton); each one acquired gets its node by SetNodeID, which
	-- ends in the frame's OnButtonNodeIDSet (its state already applied)
	F.Call(DressNodes)
	if type(talents.OnButtonNodeIDSet) == "function" then
		hooksecurefunc(talents, "OnButtonNodeIDSet", function(_, button)
			if IsFrame(button) and not parts[button] then F.Call(DressNode, button) end
		end)
	end
end

-- (load on demand; the first pass after combat: it makes textures and frames on the game's)
function Talents.Apply()
	Kit.WhenLoaded("Blizzard_PlayerSpells", function() F.Call(Setup) end)
end

F.Skins:Register("talents", Talents)
