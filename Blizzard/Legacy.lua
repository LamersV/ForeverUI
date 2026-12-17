--[[
	ForeverUI - Legacy: the game's Legacy window in our look (see Blizzard/Core.lua for the rules)

	One window like ours (Blizzard/Window.lua): dark body, thin gold rim, a line under the title,
	our title font and close button; the shield portrait as a medallion in the top left corner
	(our dark disc and gold ring, in it our painted icon of the selected tab: legacy_track,
	legacy_challenges or legacy_tree; a copy of the game's shield for any other); the side
	tabs as one column of bookmarks on our body's right edge (Kit.SideTabBox; the selected one
	cyan; our painted icons), the same as Blizzard/GroupFinder.lua and Blizzard/Professions.lua.
	  * the progress track ("Trilha de progresso"): the crown / shield emblem and its points
	    stay the game's art (on our body: the page's background goes), the label in our font;
	    the progress bar as every bar (Theme/Bars.lua: the dark track with its soft gold rim,
	    the rounded cyan fill with its gradient and highlight line); each reward card in our
	    card (the rim in its state: the last one earned cyan with a soft cyan wash, the others
	    earned gold, the ones still ahead neutral), the reward's icon in our box (its rim the
	    card's colour), the threshold diamond as a small box of ours with the number in our
	    number font (its colour, white or grey, the game's), the name in our font
	  * the tree: the talent nodes as Blizzard/Talents.lua draws them (the icon in our box, the
	    rim in the node's state: locked neutral, available soft gold, ranks bought gold, maxed
	    green; the rank in our number font in a small dark box), the tree buttons on the left in
	    our boxes (cyan when selected, gold rim under the mouse), the points bar's frame as our
	    box, the apply button as our button, the search box like our inputs, our line for the
	    divider. The rings, the big selected tree icon, the arrows and the points shield stay
	  * challenges: the category list and the detail pane in our cards, the category rows in our
	    row boxes (cyan when selected, gold rim under the mouse; our +/- glyph), the challenge
	    cards in our cards (cyan when selected, gold when completed, neutral otherwise; the icon
	    in our box; our +/- glyph; the track check box like ours), the objectives' rows in our
	    small boxes and their bars as ours, the points bar as ours, our search box, filter
	    button and scroll bars. The ribbons (blue for the account's), the points shields and
	    the descriptions' fonts (the game measures their height with its own font) stay
	What everything does stays the game's.

	What this client's code is (Blizzard_LegacySystem, load on demand, AllowLoadGameType camelot;
	opened by ToggleLegacySystemUI):
	  * LegacySystemFrame (PortraitFrameTemplate, 920 x 575): NineSlice, PortraitContainer (the
	    portrait: SetPortraitAtlasRaw("Legacy-up-c60") in OnLoad, 45 x 62 at TOPLEFT 2, 10),
	    Bg, TitleContainer.TitleText (SetTitle by each page's OnShow), CloseButton
	    (LegacySystemFrameCloseButton; hidden under the gamepad UI). Tabs (parentArray):
	    LegacyRewardTrackTab / LegacyChallengeTab / LegacyTreeTab (LegacySystemTabTemplate <
	    LargeSideTabButtonTemplate: Background, Icon (SetTexture(iconTexture) in OnLoad),
	    SelectedTexture, TabGlow, HighlightTexture; the first at the window's TOPRIGHT, 60 down,
	    the others 2 below); SelectPage calls each tab's SetChecked: followed (the bookmarks
	    and the medallion's icon). Pages
	    (parentArray, frame level 100, one shown at a time): RewardTrackPage, ChallengesPage,
	    TreePage
	  * RewardTrackPage: Background (atlas), Icon (the emblem), Points, PointsLabel,
	    ProgressBarBackground (850 x 12), LegacyRewardProgressBar (LegacyProgressBarTemplate: a
	    StatusBar, its fill an atlas, ProgressBarFrame, Text; SetMinMaxValues / SetValue by
	    SetupProgressDetails: our fill follows the game's by anchors, nothing read),
	    LegacyRewardProgressFrame (RewardProgressFrameTemplate,
	    elements LegacyRewardCardTemplate < RenownLevelMixin, made by its Init from the page's
	    SetupRewardTrack: followed). A card: RewardCardBG / Highlight / Icon / LevelSquare /
	    EarnedCheckmark / IconBorder (its Textures array; atlases set by Refresh from the card's
	    own keys: lastEarned / earned / plain), Level, RewardName; Refresh(actualLevel, ...) and
	    ApplyAlpha(alpha) (the alpha of its textures) are followed: the faded art faded again
	    (vertex alpha too), our textures given the same alpha
	  * TreePage: Background, VerticalDivider (a frame, its texture VerticalDivider),
	    LegacyTreeSelectionPanel (treeButtons: LegacyTreeButtonTemplate < RingedMaskedButton
	    CheckButtons: Background (card art), SelectedGlow (SetShown by RefreshSelectionVisuals:
	    followed)), LegacyTreePointSummary (Border, AvailablePointsLabel, Shield),
	    LegacyTreeTraitPanel (TalentFrameBaseTemplate: SelectedTreeIcon, SpentPointsFrame,
	    ApplyButton (UIPanelButtonNoTooltipTemplate: Left / Middle / Right; SetEnabled from
	    UpdateConfigButtonsState, every frame from its OnUpdate: followed, painted on a change
	    only), UndoButton / ResetButton (atlas icons, the game's), SearchBox
	    (SpellSearchBoxTemplate), the nodes: TalentButtonLegacySquareTemplate (artSet
	    LegacySquare; an unnamed "Talents-Square-Box-c60" box behind its SpendText, faded) from
	    the frame's pools, each given its node by SetNodeID -> OnButtonNodeIDSet (followed)
	  * ChallengesPage: Background, VerticalDivider (an unnamed texture), CategoryList (SearchBox
	    (SearchBoxTemplate: Kit.SearchBox), FilterDropdown
	    (WowStyle1FilterDropdownTemplate), ScrollBox of LegacyChallengeCategoryTemplate rows
	    (ListHeaderVisualTemplate: normal / highlight atlases set again by RefreshCardArt (alpha
	    holds), SetSelected (followed) -> self.selected, CollapseButton:UpdateCollapsedState
	    (followed)), ScrollBar), DetailPane (ScrollBox, strata HIGH, of LegacyChallengeTemplate
	    buttons: Background, BackgroundTop / Middle / Bottom, SelectedOverlay (SetShown by
	    RefreshStateArt: followed), TitleBar, Label, Description, PlusMinus (UpdatePlusMinusArt /
	    UpdatePlusMinusTexture: followed), Icon (frame: texture under a rounded mask, frame
	    atlas), Shield, Tracked (a check button); ScrollBar), LegacyChallengePointSummary
	    (ProgressBarBackground, PointsBar (LegacyProgressBarTemplate; SetValue every step of
	    its interpolation), Shield). The objectives (the global LegacyChallengeObjectives, its
	    criteriaPool of LegacyChallengeCriteriaTemplate rows: Background, ProgressBarBackground,
	    ProgressBar, Name, Check) are laid out by its Display: followed

	Taint: as every skin, only looks: our textures are made on the game's frames but kept in
	Blizzard/Window.lua's weak table (and this file's), never a field on a game frame; art is
	faded with alpha 0 (vertex alpha too where the game sets the alpha); hooks are hooksecurefunc
	only (listed above, plus each scroll box's Update and, by Theme/Bars.lua, each bar fill's
	SetAlpha / Show / Hide); the frame of ours (the medallion) is our own. Nothing of the game's
	is shown, hidden, moved or scripted; the
	side tabs are made as high as our bookmarks (Kit.SideTabBox: not protected, out of combat).
	The first pass waits for the end of combat.
--]]

local _, F = ...
local T = F.Theme
local Skin = T.Skin
local Kit = F.SkinKit
local IsFrame, Fade, FadeRegions, Sliced, Glyph = Kit.IsFrame, Kit.Fade, Kit.FadeRegions, Kit.Sliced, Kit.Glyph

F.AddStrings({
	OPT_SKIN_LEGACY = "Legacy window in ForeverUI's look",
	OPT_SKIN_LEGACY_TIP = "The game's Legacy window (progress track, tree, challenges) like ForeverUI's windows: dark body, side tabs as bookmarks, the reward cards, talents, lists and challenge cards in our boxes, our progress bars. The emblems and shields stay the game's.",
}, {
	OPT_SKIN_LEGACY = "Janela de Legado no visual do ForeverUI",
	OPT_SKIN_LEGACY_TIP = "A janela de Legado do jogo (trilha de progresso, árvore, desafios) como as janelas do ForeverUI: fundo escuro, abas laterais como marcadores, os cartões de recompensa, os talentos, as listas e os cartões de desafio nas nossas caixas, nossas barras de progresso. Os emblemas e escudos continuam do jogo.",
})

local Legacy = {}
local parts = Kit.parts
local Bars = T.Bars
local bars = setmetatable({}, {__mode = "k"}) -- a game's progress bar -> our round fill (T.Bars)
local window -- LegacySystemFrame
local trackPage -- its RewardTrackPage
local medallion -- our medallion's textures (disc, shield, icon; also in parts)
local dressed = false

local TITLE_H = 22 -- the title bar
-- the shield portrait as the windows' medallion (Kit.MedallionArt: our gold-rimmed rounded
-- square in the top left corner), the shield SHIELD_H high in it
local SHIELD_H = 30
local PORTRAIT_ATLAS = "Legacy-up-c60"
-- the bars (T.Bars, every bar's look): our track BAR_OUTSET past the game's bar
local BAR_OUTSET = 2
local NUMBER_FONT = T.font.Number:GetFont()
-- a reward card (216 x 241, the track lays them 5 px over each other): our card CARD_X in from
-- its sides, CARD_TOP below its top (the diamond's middle) and CARD_BOTTOM above its bottom;
-- the threshold's box BADGE_W x BADGE_H on the diamond's middle
local CARD_X, CARD_TOP, CARD_BOTTOM = 8, 0, 8
local BADGE_W, BADGE_H = 34, 20
local ICON_OUTSET = 1 -- the icons' boxes: the rim hugs the icon
local SEARCH_H = 22 -- the search boxes (as Blizzard/Professions.lua's)
local TREE_CARD_X, TREE_CARD_Y = 12, 8 -- a tree button's box in from the game's card art
local SUMMARY_PAD = 4 -- the tree's points box past the game's frame art
local CRITERIA_INSET = 1 -- an objective row's box
-- the Legacy node template's unnamed box behind the rank (ARTWORK 1, an atlas): faded by
-- Kit.TalentNode (compared lower case)
local SPEND_BOX_ATLAS = "talents-square-box-c60"
local CROP = Kit.CROP


--[[ Pieces ]]--

-- our box around an icon on a frame that is not a button (no HIGHLIGHT layer): fill and rim
local function IconRim(owner, region, outset)
	Kit.Around(Sliced(owner, "fill", "BACKGROUND", -6, "control"), region, outset)
	return Kit.Around(Sliced(owner, "rim", "BORDER", -6, "rimSoft"), region, outset)
end

-- a font string in our number font at the game's size (flags: "OUTLINE" over a fill)
local function NumberFont(text, flags)
	if not (IsFrame(text) and text:IsObjectType("FontString")) or not NUMBER_FONT then return end
	local _, size = text:GetFont()
	if type(size) ~= "number" or size <= 0 then size = 12 end
	text:SetFont(NUMBER_FONT, size, flags or "")
	Kit.Shadowed(text)
end


--[[ Window: body, title, medallion ]]--

-- The shield (the game's portrait, faded with the portrait frame) in our medallion: a frame of
-- ours over the pages (they cover the window at frame level 100), a copy of the portrait's
-- atlas at its own proportions, and our painted icon (shown in the shield's place by
-- PaintMedallion); the ring frame takes no mouse.
local function DressMedallion()
	local holder, icon, plate = Kit.MedallionHolder(window)
	-- (over the pages, which sit high: frame level 100)
	local top = window:GetFrameLevel()
	if type(window.Pages) == "table" then
		for _, page in ipairs(window.Pages) do
			if IsFrame(page) then top = math.max(top, page:GetFrameLevel()) end
		end
	end
	holder:SetFrameLevel(top + 10)
	icon:SetDrawLayer("ARTWORK", 1)
	medallion = {disc = plate, icon = icon}
	-- the shield: the portrait's atlas (its own proportions), else nothing
	local portrait = type(window.GetPortrait) == "function" and window:GetPortrait()
	local atlas = IsFrame(portrait) and portrait.GetAtlas and portrait:GetAtlas() or PORTRAIT_ATLAS
	local info = C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(atlas)
	if info then
		local shield = holder:CreateTexture(nil, "ARTWORK")
		shield:SetAtlas(atlas)
		local w, h = info.width, info.height
		local width = (type(w) == "number" and type(h) == "number" and h > 0) and SHIELD_H * w / h or SHIELD_H
		shield:SetSize(width, SHIELD_H)
		shield:SetPoint("CENTER", holder, "CENTER", 0, 0)
		medallion.shield = shield
	end
	parts[holder] = medallion
end

local function DressWindow()
	Kit.Window(window, TITLE_H, {close = window.CloseButton or _G.LegacySystemFrameCloseButton})
	F.Call(DressMedallion)
end


--[[ Side tabs ]]--

local function IsSideTab(tab)
	return IsFrame(tab) and IsFrame(tab.Icon) and IsFrame(tab.SelectedTexture)
		and type(tab.SetChecked) == "function"
end

-- Our painted icon per tab (keys of LegacySystemFrame, Kit.SetTabIcon); a tab not listed keeps
-- a copy of the game's.
local TAB_ICONS = {
	LegacyRewardTrackTab = "legacy_track",
	LegacyChallengeTab = "legacy_challenges",
	LegacyTreeTab = "legacy_tree",
}

-- The medallion follows the selected tab (the one whose SelectedTexture shows): its painted
-- icon in place of our copy of the shield (the game's portrait stays faded with the portrait
-- frame); a tab with none, the shield again.
local function PaintMedallion()
	if type(medallion) ~= "table" or not medallion.icon or type(window.Tabs) ~= "table" then return end
	local name
	for _, tab in ipairs(window.Tabs) do
		if IsSideTab(tab) and tab.SelectedTexture:IsShown() then
			for key, icon in pairs(TAB_ICONS) do
				if window[key] == tab then name = icon end
			end
			break
		end
	end
	Kit.MedallionIcon(medallion.icon, name)
	if medallion.shield then medallion.shield:SetShown(not name) end
end

local function PaintTab(tab)
	Kit.PaintSideTab(tab)
	F.Call(PaintMedallion)
end

local function DressTab(tab)
	if not IsSideTab(tab) or parts[tab] then return end
	local icon
	for key, name in pairs(TAB_ICONS) do
		if window[key] == tab then icon = name end
	end
	Kit.LargeSideTab(tab, icon, PaintTab)
end

local function DressTabs()
	if type(window.Tabs) ~= "table" then return end
	for _, tab in ipairs(window.Tabs) do F.Call(DressTab, tab) end
end


--[[ Progress bars (LegacyProgressBarTemplate: a StatusBar) ]]--

-- Every bar's look (Theme/Bars.lua): our dark track and its soft gold rim BAR_OUTSET past the
-- bar, our rounded cyan fill over the game's fill (held at alpha 0 under it; ours takes its rect
-- by anchors, so the bar's value is never read), all textures on the bar itself (its Text,
-- OVERLAY, stays on top); the game's frame and background faded.
local function DressBar(bar, background)
	if not (IsFrame(bar) and bar.GetStatusBarTexture) or bars[bar] then return end
	Fade(bar.ProgressBarFrame)
	Fade(background)
	-- (the rim under the bar's Text: ARTWORK, over our fill and its highlight line)
	Bars.Track(bar, bar, BAR_OUTSET, BAR_OUTSET, "ARTWORK", 3)
	local refs = Bars.RoundFill(bar)
	Bars.RoundFillOn(refs, bar:GetStatusBarTexture())
	Bars.PaintRoundFill(refs, T.RGBA("accent"))
	bars[bar] = refs
	NumberFont(bar.Text, "OUTLINE")
end


--[[ Progress track: the reward cards ]]--

-- The card's state from the art the game gave it (its own keys), else from its level and the
-- level reached: "last" (the last one earned), "earned" or "locked".
local function CardState(card, actualLevel)
	local bg = card.RewardCardBG
	local atlas = IsFrame(bg) and bg.GetAtlas and bg:GetAtlas()
	if atlas then
		if atlas == card.lastEarnedBackgroundFrameAtlas then return "last" end
		if atlas == card.earnedBackgroundFrameAtlas then return "earned" end
		if atlas == card.backgroundFrameAtlas then return "locked" end
	end
	if type(actualLevel) ~= "number" and trackPage then actualLevel = trackPage.actualLevel end
	local level = type(card.GetLevel) == "function" and card:GetLevel()
	if type(level) == "number" and type(actualLevel) == "number" and level <= actualLevel then return "earned" end
	return "locked"
end

local STATE_RIM = {last = "accent", earned = "rim", locked = "edge"}

local function FadeCardArt(card)
	Fade(card.RewardCardBG, true)
	Fade(card.Highlight, true)
	Fade(card.LevelSquare, true)
	Fade(card.IconBorder, true)
end

local function CropCardIcon(card)
	local icon = card.Icon
	if not IsFrame(icon) then return end
	-- (an atlas keeps its own coordinates: cropping it would show another part of its sheet)
	if not (icon.GetAtlas and icon:GetAtlas()) then icon:SetTexCoord(CROP, 1 - CROP, CROP, 1 - CROP) end
end

-- Our textures in their colours, each colour's alpha times the card's (box.alpha, from
-- ApplyAlpha). (A texture's SetAlpha is its vertex colour's alpha: setting it would turn the
-- 10% white rim into a solid white one.)
local function ColourCard(box)
	local alpha = box.alpha or 1
	for texture, token in pairs(box.tokens) do
		local r, g, b, a = T.RGBA(token)
		texture:SetVertexColor(r, g, b, a * alpha)
	end
end

-- after card:Refresh(actualLevel, displayLevel, selected): the art faded again, our rims in the
-- card's state (a selected card on a scrolling track cyan too)
local function PaintCard(card, actualLevel, _, selected)
	local box = parts[card]
	if type(box) ~= "table" or not box.card then return end
	FadeCardArt(card)
	CropCardIcon(card)
	local state = CardState(card, actualLevel)
	if selected == true then state = "last" end
	local colour = STATE_RIM[state]
	box.tokens[box.rim] = colour
	box.tokens[box.badgeRim] = colour
	box.tokens[box.iconRim] = state == "locked" and "edge" or colour
	box.wash:SetShown(state == "last")
	ColourCard(box)
end

-- after card:ApplyAlpha(alpha): the art faded again, ours at the same alpha
local function AlphaCard(card, alpha)
	local box = parts[card]
	if type(box) ~= "table" or not box.card then return end
	FadeCardArt(card)
	if type(alpha) ~= "number" then return end
	box.alpha = alpha
	ColourCard(box)
end

local function DressCard(card)
	if not (IsFrame(card) and IsFrame(card.RewardCardBG) and IsFrame(card.Icon)) or parts[card] then return end
	FadeCardArt(card)
	local selectBox = Kit.SelectBox(card, {insets = {CARD_X, CARD_TOP, CARD_X, CARD_BOTTOM}, hover = false})
	local fill, wash, rim = selectBox.fill, selectBox.wash, selectBox.rim
	-- the reward's icon in our box (no hover: the card is not a button)
	local iconFill = Kit.Around(Sliced(card, "fill", "BACKGROUND", -6, "control"), card.Icon, ICON_OUTSET)
	local iconRim = Kit.Around(Sliced(card, "rim", "BORDER", -6, "rimSoft"), card.Icon, ICON_OUTSET)
	-- the threshold: our small box on the diamond's middle (the number is centred on it), under
	-- the number (OVERLAY)
	local anchor = IsFrame(card.Level) and card.Level or card.LevelSquare
	local badge = Sliced(card, "fill", "ARTWORK", 6, "raised")
	badge:SetSize(BADGE_W, BADGE_H)
	badge:SetPoint("CENTER", anchor, "CENTER", 0, 0)
	local badgeRim = Sliced(card, "rim", "ARTWORK", 7, "edge")
	badgeRim:SetAllPoints(badge)
	parts[card] = {card = true, rim = rim, wash = wash, iconRim = iconRim, badgeRim = badgeRim,
		tokens = {[fill] = "surface", [wash] = "accentSoft", [rim] = "edge", [iconFill] = "control",
			[iconRim] = "rimSoft", [badge] = "raised", [badgeRim] = "edge"}}
	NumberFont(card.Level)
	Kit.Font(card.RewardName, "Body", nil, true) -- (its colour is the game's: earned or not)
	if type(card.Refresh) == "function" then hooksecurefunc(card, "Refresh", PaintCard) end
	if type(card.ApplyAlpha) == "function" then hooksecurefunc(card, "ApplyAlpha", AlphaCard) end
	PaintCard(card)
end

local function DressCards(page)
	local frame = page.LegacyRewardProgressFrame
	if not (IsFrame(frame) and type(frame.GetElements) == "function") then return end
	local elements = frame:GetElements()
	if type(elements) ~= "table" then return end
	for _, card in ipairs(elements) do F.Call(DressCard, card) end
end

local function DressTrack(page)
	if not IsFrame(page) then return end
	trackPage = page
	Fade(page.Background) -- (the page's art; the emblem, page.Icon, stays)
	if Kit.Font(page.PointsLabel, "Heading", "text", true) then Kit.Shadowed(page.PointsLabel) end
	F.Call(DressBar, page.LegacyRewardProgressBar, page.ProgressBarBackground)
	F.Call(DressCards, page)
	if type(page.SetupRewardTrack) == "function" then
		hooksecurefunc(page, "SetupRewardTrack", function(self) F.Call(DressCards, self) end)
	end
end


--[[ Search box, filter (as Blizzard/Talents.lua and Blizzard/Professions.lua) ]]--

-- WowStyle1FilterDropdown: its background atlas faded (set again on each state), our box
local DressFilter = Kit.FilterDropdown

-- the page's vertical divider (a frame of the game's with one texture): our line in its middle
local function DressDivider(divider)
	if not IsFrame(divider) or parts[divider] then return end
	FadeRegions(divider)
	local line = Skin.Line(divider, "rimSoft", true, "ARTWORK")
	line:SetPoint("TOP", divider, "TOP")
	line:SetPoint("BOTTOM", divider, "BOTTOM")
	parts[divider] = line
end


--[[ Tree: the tree buttons, the points, the panel ]]--

local function PaintTreeButton(button)
	local box = parts[button]
	if type(box) ~= "table" or not box.tree then return end
	Fade(button.SelectedGlow)
	local checked = button:GetChecked() and true or false
	Kit.PaintSelect(box, checked)
end

-- The card art behind a tree's ring in our box (cyan when it is the tree shown, gold rim under
-- the mouse); the ring, the icon and the game's ring highlight stay.
local function DressTreeButton(button)
	local art = IsFrame(button) and button.Background
	if not IsFrame(art) or parts[button] or type(button.GetChecked) ~= "function" then return end
	Fade(art)
	Fade(button.SelectedGlow)
	local selectBox = Kit.SelectBox(button, {region = art, insets = {TREE_CARD_X, TREE_CARD_Y, TREE_CARD_X, TREE_CARD_Y}, rim = "rimSoft"})
	selectBox.tree = true
	parts[button] = selectBox
	for _, method in ipairs({"RefreshSelectionVisuals", "SetChecked"}) do
		if type(button[method]) == "function" then hooksecurefunc(button, method, PaintTreeButton) end
	end
	PaintTreeButton(button)
end

local function DressTreeButtons(panel)
	if type(panel.treeButtons) ~= "table" then return end
	for _, button in ipairs(panel.treeButtons) do F.Call(DressTreeButton, button) end
end

-- the available points: our box where the game's frame art was, the label in our font
local function DressTreeSummary(summary)
	if not IsFrame(summary) or parts[summary] then return end
	local border = summary.Border
	if not IsFrame(border) then return end
	Fade(border)
	local fill = Sliced(summary, "fill", "BACKGROUND", -8, "control")
	fill:SetPoint("TOPLEFT", border, "TOPLEFT", SUMMARY_PAD, -SUMMARY_PAD)
	fill:SetPoint("BOTTOMRIGHT", border, "BOTTOMRIGHT", -SUMMARY_PAD, SUMMARY_PAD)
	Sliced(summary, "rim", "BORDER", -8, "rimSoft"):SetAllPoints(fill)
	if Kit.Font(summary.AvailablePointsLabel, "Body", nil, true) then Kit.Shadowed(summary.AvailablePointsLabel) end
	parts[summary] = fill
end

local function DressTraitPanel(panel)
	if not IsFrame(panel) or parts[panel] then return end
	parts[panel] = true
	local icon = panel.SelectedTreeIcon
	if IsFrame(icon) and Kit.Font(icon.SelectedTreeLabel, "Title", "title", true) then
		Kit.Shadowed(icon.SelectedTreeLabel)
	end
	-- Apply: the window's main button (Kit.StyledButton paints it on a change only: the game sets
	-- its state every frame, UpdateConfigButtonsState from its OnUpdate)
	F.Call(Kit.StyledButton, panel.ApplyButton, "primary")
	F.Call(Kit.SearchBox, panel.SearchBox, SEARCH_H)
	-- the nodes (as the talents': Kit.TalentNodes), the template's own box behind the rank faded
	F.Call(Kit.TalentNodes, panel, {spendBoxAtlas = SPEND_BOX_ATLAS})
end

local function DressTree(page)
	if not IsFrame(page) then return end
	Fade(page.Background)
	F.Call(DressDivider, page.VerticalDivider)
	F.Call(DressTreeSummary, page.LegacyTreePointSummary)
	local selection = page.LegacyTreeSelectionPanel
	if IsFrame(selection) then
		F.Call(DressTreeButtons, selection)
		if type(selection.RefreshTreeButtons) == "function" then
			hooksecurefunc(selection, "RefreshTreeButtons", function(self) F.Call(DressTreeButtons, self) end)
		end
	end
	F.Call(DressTraitPanel, page.LegacyTreeTraitPanel)
end


--[[ Challenges: the category list ]]--

local function PaintCategory(row)
	local box = parts[row]
	if type(box) ~= "table" or not box.category then return end
	local selected = row.selected and true or false
	Kit.PaintSelect(box, selected)
end

-- A category row: the game's card art faded (set again by RefreshCardArt: alpha holds), our
-- row box (cyan when selected, gold rim under the mouse), our +/- glyph on a parent's button.
local function DressCategory(row)
	if parts[row] then PaintCategory(row) return end
	if not (IsFrame(row.CollapseButton) and type(row.GetNormalTexture) == "function") then return end
	Fade(row:GetNormalTexture())
	Fade(row:GetHighlightTexture())
	local selectBox = Kit.SelectBox(row, {insets = {0, 1, 0, 1}})
	selectBox.category = true
	parts[row] = selectBox
	-- (the button applies its normal / highlight font on each state: both ours; the colour, gold
	-- or white when selected, stays the game's)
	if T.font.Heading then
		Kit.HeadingFont(row)
	end
	Kit.CollapseButton(row.CollapseButton)
	if type(row.SetSelected) == "function" then hooksecurefunc(row, "SetSelected", PaintCategory) end
	PaintCategory(row)
end

local function DressCategoryList(list)
	if not IsFrame(list) or parts[list] then return end
	parts[list] = Skin.Panel(list)
	F.Call(Kit.SearchBox, list.SearchBox, SEARCH_H)
	F.Call(DressFilter, list.FilterDropdown)
	F.Call(Kit.ScrollBar, list.ScrollBar)
	Kit.Font(list.NoResultsText, "Body", "textMuted", true)
	Kit.EachElement(list.ScrollBox, DressCategory)
end


--[[ Challenges: the challenge cards ]]--

local function PaintPlusMinus(button, box)
	local game = button.PlusMinus
	if not (box.plusMinus and IsFrame(game)) then return end
	Fade(game, true)
	box.plusMinus:SetShown(game:IsShown())
	box.plusMinus:SetTexture(T.Texture(button.collapsed and "plus" or "minus"))
end

local function PaintChallenge(button)
	local box = parts[button]
	if type(box) ~= "table" or not box.challenge then return end
	local selected = IsFrame(button.SelectedOverlay) and button.SelectedOverlay:IsShown() and true or false
	box.wash:SetShown(selected)
	box.rim:SetVertexColor(T.RGBA(selected and "accent" or (button.completed and "rim" or "edge")))
	PaintPlusMinus(button, box)
end

-- A challenge: its card art (the single piece and the tiled set of an expanded one, shown /
-- hidden by the game) and its selection art faded; our card over the button (it grows with
-- the button when expanded), the icon in our box, our +/- glyph, the track box like ours.
local function DressChallenge(button)
	if parts[button] then PaintChallenge(button) return end
	if not (IsFrame(button.Background) and IsFrame(button.SelectedOverlay) and IsFrame(button.TitleBar)) then return end
	Fade(button.Background)
	Fade(button.BackgroundTop)
	Fade(button.BackgroundMiddle)
	Fade(button.BackgroundBottom)
	Fade(button.SelectedOverlay) -- (SetShown by RefreshStateArt: our rim follows it)
	local box = Kit.SelectBox(button, {insets = {2, 2, 2, 2}})
	box.challenge = true
	local icon = button.Icon
	if IsFrame(icon) and IsFrame(icon.texture) then
		Fade(icon.frame)
		IconRim(icon, icon.texture, ICON_OUTSET)
	end
	if IsFrame(button.PlusMinus) then
		local glyph = Glyph(button, "plus", 12, "OVERLAY", 1, "title")
		glyph:SetPoint("CENTER", button.PlusMinus, "CENTER")
		box.plusMinus = glyph
	end
	parts[button] = box
	F.Call(Kit.Check, button.Tracked)
	Kit.Font(button.Label, "Heading", nil, true) -- (its colour is the game's: dimmed or not)
	for _, method in ipairs({"RefreshStateArt", "UpdatePlusMinusArt", "UpdatePlusMinusTexture"}) do
		if type(button[method]) == "function" then hooksecurefunc(button, method, PaintChallenge) end
	end
	PaintChallenge(button)
end

local function DressDetailPane(pane)
	if not IsFrame(pane) or parts[pane] then return end
	parts[pane] = Skin.Panel(pane)
	F.Call(Kit.ScrollBar, pane.ScrollBar)
	Kit.EachElement(pane.ScrollBox, DressChallenge)
end


--[[ Challenges: objectives, points ]]--

-- an objective row: our small box where its art was, its bar as ours
local function DressCriteria(criteria)
	if not IsFrame(criteria) or parts[criteria] then return end
	parts[criteria] = true
	Fade(criteria.Background) -- (SetShown by Init: alpha holds)
	local fill = Sliced(criteria, "fill", "BACKGROUND", -8, "control")
	fill:SetPoint("TOPLEFT", criteria, "TOPLEFT", CRITERIA_INSET, -CRITERIA_INSET)
	fill:SetPoint("BOTTOMRIGHT", criteria, "BOTTOMRIGHT", -CRITERIA_INSET, CRITERIA_INSET)
	Sliced(criteria, "rim", "BORDER", -8, "edge"):SetAllPoints(fill)
	Kit.Font(criteria.Name, "Small", nil, true) -- (its colour is the game's: done or not)
	F.Call(DressBar, criteria.ProgressBar, criteria.ProgressBarBackground)
end

local function DressObjectives(objectives)
	local pool = objectives.criteriaPool
	if type(pool) ~= "table" or type(pool.EnumerateActive) ~= "function" then return end
	for criteria in pool:EnumerateActive() do F.Call(DressCriteria, criteria) end
end

local function DressChallenges(page)
	if not IsFrame(page) then return end
	Fade(page.Background)
	F.Call(DressDivider, page.VerticalDivider)
	F.Call(DressCategoryList, page.CategoryList)
	F.Call(DressDetailPane, page.DetailPane)
	local summary = page.LegacyChallengePointSummary
	if IsFrame(summary) then F.Call(DressBar, summary.PointsBar, summary.ProgressBarBackground) end
	local objectives = _G.LegacyChallengeObjectives
	if IsFrame(objectives) and type(objectives.Display) == "function" then
		hooksecurefunc(objectives, "Display", function(self) F.Call(DressObjectives, self) end)
		F.Call(DressObjectives, objectives)
	end
end


--[[ Setup ]]--

local function Setup()
	if dressed then return end
	local frame = _G.LegacySystemFrame
	-- not the frame we know (the side tabs and the three pages): nothing is touched
	if not (IsFrame(frame) and type(frame.Tabs) == "table" and IsFrame(frame.RewardTrackPage)
		and frame.TitleContainer) then
		return
	end
	if Kit.MustWait(frame) then -- (only a protected window waits out combat: Kit.MustWait)
		F:RegisterEventOnce("PLAYER_REGEN_ENABLED", function() F.Call(Setup) end)
		return
	end
	dressed = true
	window = frame

	-- (each part on its own: one that fails leaves the others dressed)
	F.Call(DressWindow)
	F.Call(DressTabs)
	F.Call(DressTrack, frame.RewardTrackPage)
	F.Call(DressTree, frame.TreePage)
	F.Call(DressChallenges, frame.ChallengesPage)
end

function Legacy.Apply()
	Kit.WhenLoaded("Blizzard_LegacySystem", function() F.Call(Setup) end)
end

F.Skins:Register("legacy", Legacy)
