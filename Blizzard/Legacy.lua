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
	    the progress bar as our bars (Blizzard/StatusBars.lua: a dark track with a neutral rim,
	    a rounded cyan pill with a vertical gradient and a gloss line); each reward card in our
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
	    SetupProgressDetails: followed), LegacyRewardProgressFrame (RewardProgressFrameTemplate,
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
	    (SearchBoxTemplate; the SearchBoxTemplate globals followed), FilterDropdown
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
	only (listed above, plus each scroll box's Update); the frames of ours (the medallion, a
	sizer per bar) are our own. Nothing of the game's is shown, hidden, moved or scripted; the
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
local bars = setmetatable({}, {__mode = "k"}) -- a game's progress bar -> our track, fill, gloss
local window -- LegacySystemFrame
local trackPage -- its RewardTrackPage
local medallion -- our medallion's textures (disc, shield, icon; also in parts)
local dressed = false

local TITLE_H = 22 -- the title bar
-- the shield portrait as a medallion in the window's top left corner: our dark disc and gold
-- ring of MEDALLION px centred MEDAL_X / MEDAL_Y from the corner (as Blizzard/GroupFinder.lua's
-- eye; dot.tga's disc is 26 of its 32 px, ring.tga's ring 25), the shield SHIELD_H high in it
local MEDALLION, MEDAL_X, MEDAL_Y, SHIELD_H = 44, 27, -25, 30
-- our painted icon in the medallion in place of the shield: about 70% of the ring's opening
-- (ring.tga's opening is 22 of its 32 px), centred
local MEDAL_ICON = MEDALLION * 22 / 25 * 0.7
local PORTRAIT_ATLAS = "Legacy-up-c60"
-- the bars (as Blizzard/StatusBars.lua): our track BAR_OUTSET past the game's bar, our pill
-- filling the bar's own rect, lighter at the top, a gloss line
local BAR_OUTSET = 2
local BAR_COLOUR = T.color.accent
local TOP_LIFT, BOTTOM_DIM, GLOSS_ALPHA = 0.25, 0.25, 0.18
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
local NODE_OUTSET = 1 -- a talent node's box past its icon (as Blizzard/Talents.lua)
local SPEND_SIZE = 13
local SPEND_PAD_X, SPEND_PAD_Y = 3, 2
local SPEND_BOX_ATLAS = "talents-square-box-c60" -- (lower case: compared lowered)
local CROP = Kit.CROP


--[[ Pieces ]]--

-- a card of ours over a frame (a list, a pane): surface fill, neutral rim
local function Card(frame)
	local fill = Sliced(frame, "fill", "BACKGROUND", -8, "surface")
	fill:SetAllPoints(frame)
	Sliced(frame, "rim", "BORDER", -8, "edge"):SetAllPoints(fill)
	return fill
end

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

-- The shield (the game's portrait, faded with the portrait frame) as our medallion: a frame of
-- ours over the pages (they cover the window at frame level 100), a copy of the portrait's
-- atlas at its own proportions, and our painted icon (shown in the shield's place by
-- PaintMedallion); the ring frame takes no mouse.
local function DressMedallion()
	local holder = CreateFrame("Frame", nil, window)
	holder:SetSize(MEDALLION, MEDALLION)
	holder:SetPoint("CENTER", window, "TOPLEFT", MEDAL_X, MEDAL_Y)
	local top = window:GetFrameLevel()
	if type(window.Pages) == "table" then
		for _, page in ipairs(window.Pages) do
			if IsFrame(page) then top = math.max(top, page:GetFrameLevel()) end
		end
	end
	holder:SetFrameLevel(top + 10)
	local disc = holder:CreateTexture(nil, "BACKGROUND")
	disc:SetTexture(T.Texture("dot"))
	disc:SetSize(MEDALLION * 32 / 26, MEDALLION * 32 / 26)
	disc:SetPoint("CENTER")
	disc:SetVertexColor(T.RGBA("window"))
	local ring = holder:CreateTexture(nil, "OVERLAY")
	ring:SetTexture(T.Texture("ring"))
	ring:SetSize(MEDALLION * 32 / 25, MEDALLION * 32 / 25)
	ring:SetPoint("CENTER")
	ring:SetVertexColor(T.RGBA("rim"))
	local icon = holder:CreateTexture(nil, "ARTWORK", nil, 1)
	icon:SetSize(MEDAL_ICON, MEDAL_ICON)
	icon:SetPoint("CENTER")
	icon:SetTexCoord(0, 1, 0, 1)
	icon:Hide()
	medallion = {disc = disc, icon = icon}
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
	Kit.Body(window, TITLE_H)
	Kit.FadePortraitFrame(window)
	Kit.Title(window)
	Kit.TitleButton(window.CloseButton or _G.LegacySystemFrameCloseButton, Kit.TITLE_RIGHT, "close")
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
	if name then
		medallion.icon:SetTexture(F.media .. "Media\\Tabs\\" .. name)
		medallion.icon:Show()
	else
		medallion.icon:Hide()
	end
	if medallion.shield then medallion.shield:SetShown(not name) end
end

local function PaintTab(tab)
	local box = parts[tab]
	if type(box) ~= "table" or not box.side then return end
	Kit.CopyIcon(box.icon, tab.Icon)
	Kit.PaintTabBox(box, tab.SelectedTexture:IsShown())
	F.Call(PaintMedallion)
end

local function DressTab(tab)
	if not IsSideTab(tab) or parts[tab] then return end
	Fade(tab.Background)
	Fade(tab.SelectedTexture) -- (SetShown by SetChecked: our rim follows it)
	Fade(tab.TabGlow, true) -- (its alpha may be animated)
	Fade(tab.HighlightTexture)
	Fade(tab.Icon)
	-- (the tabs start at the window's right edge, where our body's rim is)
	parts[tab] = Kit.SideTabBox(tab, 0, true)
	for key, name in pairs(TAB_ICONS) do
		if window[key] == tab then Kit.SetTabIcon(parts[tab], name) end
	end
	hooksecurefunc(tab, "SetChecked", PaintTab)
	PaintTab(tab)
end

local function DressTabs()
	if type(window.Tabs) ~= "table" then return end
	for _, tab in ipairs(window.Tabs) do F.Call(DressTab, tab) end
end


--[[ Progress bars (LegacyProgressBarTemplate: a StatusBar) ]]--

-- our pill's width: the bar's value as a share of its width
local function SizeBar(bar)
	local refs = bars[bar]
	if not refs then return end
	Fade(bar:GetStatusBarTexture(), true)
	local low, high = bar:GetMinMaxValues()
	local value = bar:GetValue()
	local ratio = 0
	if type(low) == "number" and type(high) == "number" and type(value) == "number" and high > low then
		ratio = math.min(math.max((value - low) / (high - low), 0), 1)
	end
	local width = bar:GetWidth()
	local fill = width and width * ratio or 0
	if type(fill) ~= "number" or fill < 1 then
		refs.fill:Hide()
		refs.gloss:Hide()
		return
	end
	refs.fill:SetWidth(fill)
	refs.fill:Show()
	refs.gloss:SetShown(fill > 8)
end

-- the fill as our rounded pill, lighter at the top (as Blizzard/StatusBars.lua's)
local function Pill(owner)
	local fill = Sliced(owner, "fill", "ARTWORK", 2)
	local r, g, b = BAR_COLOUR[1], BAR_COLOUR[2], BAR_COLOUR[3]
	local function Lift(c) return math.min(c + (1 - c) * TOP_LIFT, 1) end
	local dim = 1 - BOTTOM_DIM
	if fill.SetGradient and CreateColor then
		fill:SetGradient("VERTICAL", CreateColor(r * dim, g * dim, b * dim, 1), CreateColor(Lift(r), Lift(g), Lift(b), 1))
	else
		fill:SetVertexColor(r, g, b, 1)
	end
	return fill
end

-- Our track (a dark fill and a neutral rim BAR_OUTSET past the bar), our pill over the bar's
-- rect and its gloss, all textures on the bar itself (its Text, OVERLAY, stays on top); the
-- game's fill, frame and background faded. A frame of ours (no textures) sizes the pill again
-- when the bar's width changes.
local function DressBar(bar, background)
	if not (IsFrame(bar) and bar.GetStatusBarTexture and bar.GetMinMaxValues) or bars[bar] then return end
	Fade(bar:GetStatusBarTexture(), true)
	Fade(bar.ProgressBarFrame)
	Fade(background)
	local track = Kit.Around(Sliced(bar, "fill", "BACKGROUND", -8), bar, BAR_OUTSET)
	track:SetVertexColor(T.RGBA("surface", 0.85))
	Kit.Around(Sliced(bar, "rim", "BORDER", -8, "edgeHover"), bar, BAR_OUTSET)
	local fill = Pill(bar)
	fill:SetPoint("TOPLEFT", bar, "TOPLEFT")
	fill:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT")
	fill:Hide()
	local gloss = bar:CreateTexture(nil, "ARTWORK", nil, 3)
	gloss:SetColorTexture(1, 1, 1, GLOSS_ALPHA)
	gloss:SetHeight(1)
	gloss:SetPoint("TOPLEFT", fill, "TOPLEFT", 3, -1)
	gloss:SetPoint("TOPRIGHT", fill, "TOPRIGHT", -3, -1)
	gloss:Hide()
	local sizer = CreateFrame("Frame", nil, bar)
	sizer:SetAllPoints(bar)
	sizer:SetScript("OnSizeChanged", function() F.Call(SizeBar, bar) end) -- (our own frame)
	bars[bar] = {fill = fill, gloss = gloss, sizer = sizer}
	hooksecurefunc(bar, "SetValue", SizeBar)
	hooksecurefunc(bar, "SetMinMaxValues", SizeBar)
	NumberFont(bar.Text, "OUTLINE")
	SizeBar(bar)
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
	local fill = Sliced(card, "fill", "BACKGROUND", -8, "surface")
	fill:SetPoint("TOPLEFT", card, "TOPLEFT", CARD_X, -CARD_TOP)
	fill:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", -CARD_X, CARD_BOTTOM)
	local wash = Sliced(card, "fill", "BACKGROUND", -7, "accentSoft")
	wash:SetAllPoints(fill)
	wash:Hide()
	local rim = Sliced(card, "rim", "BORDER", -8, "edge")
	rim:SetAllPoints(fill)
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


--[[ Buttons, search box, filter (as Blizzard/Talents.lua and Blizzard/Professions.lua) ]]--

local function PaintButton(button)
	local part = parts[button]
	if type(part) ~= "table" or not part.button then return end
	local enabled = button:IsEnabled() and true or false
	if part.enabled == enabled then return end -- (UpdateConfigButtonsState runs every frame)
	part.enabled = enabled
	local style = Skin.styles.button[enabled and "normal" or "disabled"]
	part.fill:SetVertexColor(T.RGBA(style[1]))
	part.rim:SetVertexColor(T.RGBA(style[2]))
end

-- UIPanelButtonTemplate: its three pieces faded (the game gives them files only), our button box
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
	parts[button] = {button = true, fill = fill, rim = rim}
	PaintButton(button)
	hooksecurefunc(button, "SetEnabled", PaintButton)
end

local function PaintSearch(box)
	local part = parts[box]
	if type(part) ~= "table" or not part.glyph then return end
	local focused = box:HasFocus()
	local style = Skin.styles.control[focused and "focus" or "normal"]
	part.fill:SetVertexColor(T.RGBA(style[1]))
	part.rim:SetVertexColor(T.RGBA(style[2]))
	part.glyph:SetVertexColor(T.RGBA((focused or box:GetText() ~= "") and "text" or "textMuted"))
end

local searchHooked = false
local function OnSearchBox(box)
	if parts[box] then F.Call(PaintSearch, box) end
end

local function DressSearch(box)
	if not IsFrame(box) or parts[box] then return end
	Fade(box.Left)
	Fade(box.Right)
	Fade(box.Middle)
	Fade(box.searchIcon) -- (the game sets its vertex colour, never its alpha)
	local fill = Sliced(box, "fill", "BACKGROUND", -8)
	fill:SetPoint("LEFT", box, "LEFT", -5, 0) -- (where the game's art was: LEFT -5 to RIGHT 0)
	fill:SetPoint("RIGHT", box, "RIGHT", 0, 0)
	fill:SetHeight(SEARCH_H)
	local rim = Sliced(box, "rim", "BORDER", -8)
	rim:SetAllPoints(fill)
	local glyph = Glyph(box, "search", 10)
	glyph:SetPoint("LEFT", box, "LEFT", 2, 0) -- (the text starts 16 in)
	if IsFrame(box.Instructions) then
		box.Instructions:SetFontObject(T.font.Small)
		box.Instructions:SetTextColor(T.RGBA("textMuted"))
	end
	box:SetFontObject(T.font.SmallText)
	parts[box] = {fill = fill, rim = rim, glyph = glyph}
	PaintSearch(box)
	if searchHooked then return end
	searchHooked = true
	for _, name in ipairs({"SearchBoxTemplate_OnEditFocusGained", "SearchBoxTemplate_OnEditFocusLost",
		"SearchBoxTemplate_OnTextChanged"}) do
		if type(_G[name]) == "function" then hooksecurefunc(name, OnSearchBox) end
	end
end

-- WowStyle1FilterDropdown: its background atlas faded (set again on each state), our box
local function DressFilter(button)
	if not IsFrame(button) or parts[button] then return end
	Fade(button.Background)
	local fill = Sliced(button, "fill", "BACKGROUND", -8, "raised")
	fill:SetAllPoints(button)
	Sliced(button, "rim", "BORDER", -8, "rimSoft"):SetAllPoints(fill)
	Sliced(button, "rim", "HIGHLIGHT", 0, "rimStrong"):SetAllPoints(fill)
	parts[button] = fill
end

-- the page's vertical divider (a frame of the game's with one texture): our line in its middle
local function DressDivider(divider)
	if not IsFrame(divider) or parts[divider] then return end
	FadeRegions(divider)
	local line = Skin.Line(divider, "rimSoft", true, "ARTWORK")
	line:SetPoint("TOP", divider, "TOP")
	line:SetPoint("BOTTOM", divider, "BOTTOM")
	parts[divider] = line
end


--[[ Tree: the talent nodes (as Blizzard/Talents.lua) ]]--

-- the rim's colour from the state the game computed and the ranks bought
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
	Fade(button.StateBorderHover, true)
	Fade(button.BorderSheen, true)
	if part.box then
		local text = button.SpendText
		local shown = IsFrame(text) and (text:GetText() or "") ~= ""
		part.box:SetShown(shown)
		part.boxRim:SetShown(shown)
	end
end

local function CropNode(button)
	local icon = button.Icon
	if parts[button] and IsFrame(icon) and not (icon.GetAtlas and icon:GetAtlas()) then
		icon:SetTexCoord(CROP, 1 - CROP, CROP, 1 - CROP)
	end
end

local function IsSquareNode(button)
	local mixin = _G.TalentButtonArtMixin
	local sets = type(mixin) == "table" and mixin.ArtSet
	local art = button.artSet
	return type(sets) == "table" and art ~= nil and (art == sets.LegacySquare or art == sets.Square)
end

-- the Legacy template's unnamed box behind the rank (ARTWORK 1, an atlas)
local function FadeSpendBox(button)
	for _, region in ipairs({button:GetRegions()}) do
		if region:IsObjectType("Texture") then
			local atlas = region.GetAtlas and region:GetAtlas()
			if type(atlas) == "string" and atlas:lower() == SPEND_BOX_ATLAS then region:SetAlpha(0) end
		end
	end
end

local function DressNode(button)
	if parts[button] or not IsFrame(button) or not IsSquareNode(button) then return end
	if InCombatLockdown() and button:IsProtected() then return end
	local icon = button.Icon
	if not (IsFrame(icon) and icon:IsObjectType("Texture")) then return end
	Fade(button.Shadow)
	Fade(button.StateBorder)
	Fade(button.StateBorderHover, true)
	Fade(button.BorderSheen, true)
	Fade(button.SelectableGlow, true)
	FadeSpendBox(button)
	Kit.Around(Sliced(button, "fill", "BACKGROUND", -8, "control"), icon, NODE_OUTSET)
	local rim = Kit.Around(Sliced(button, "rim", "ARTWORK", 3, "rimSoft"), icon, NODE_OUTSET)
	Kit.Around(Sliced(button, "rim", "HIGHLIGHT", 0, "rimStrong"), icon, NODE_OUTSET)
	local part = {node = true, rim = rim}
	local text = button.SpendText
	if IsFrame(text) and text:IsObjectType("FontString") then
		if NUMBER_FONT then text:SetFont(NUMBER_FONT, SPEND_SIZE, "") end
		Kit.Shadowed(text)
		if type(button.spendTextShadows) == "table" then
			for _, shadow in ipairs(button.spendTextShadows) do Fade(shadow) end
		end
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

local function DressNodes(panel)
	if type(panel.EnumerateAllTalentButtons) ~= "function" then return end
	for button in panel:EnumerateAllTalentButtons() do
		if not parts[button] then F.Call(DressNode, button) end
	end
end


--[[ Tree: the tree buttons, the points, the panel ]]--

local function PaintTreeButton(button)
	local box = parts[button]
	if type(box) ~= "table" or not box.tree then return end
	Fade(button.SelectedGlow)
	local checked = button:GetChecked() and true or false
	box.wash:SetShown(checked)
	box.rim:SetVertexColor(T.RGBA(checked and "accent" or "rimSoft"))
end

-- The card art behind a tree's ring in our box (cyan when it is the tree shown, gold rim under
-- the mouse); the ring, the icon and the game's ring highlight stay.
local function DressTreeButton(button)
	local art = IsFrame(button) and button.Background
	if not IsFrame(art) or parts[button] or type(button.GetChecked) ~= "function" then return end
	Fade(art)
	Fade(button.SelectedGlow)
	local fill = Sliced(button, "fill", "BACKGROUND", -8, "surface")
	fill:SetPoint("TOPLEFT", art, "TOPLEFT", TREE_CARD_X, -TREE_CARD_Y)
	fill:SetPoint("BOTTOMRIGHT", art, "BOTTOMRIGHT", -TREE_CARD_X, TREE_CARD_Y)
	local wash = Sliced(button, "fill", "BACKGROUND", -7, "accentSoft")
	wash:SetAllPoints(fill)
	wash:Hide()
	local rim = Sliced(button, "rim", "BORDER", -8, "rimSoft")
	rim:SetAllPoints(fill)
	Sliced(button, "rim", "HIGHLIGHT", 0, "rimStrong"):SetAllPoints(fill)
	parts[button] = {tree = true, wash = wash, rim = rim}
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
	F.Call(DressButton, panel.ApplyButton)
	F.Call(DressSearch, panel.SearchBox)
	F.Call(DressNodes, panel)
	if type(panel.OnButtonNodeIDSet) == "function" then
		hooksecurefunc(panel, "OnButtonNodeIDSet", function(_, button)
			if IsFrame(button) and not parts[button] then F.Call(DressNode, button) end
		end)
	end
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

local function PaintCollapse(button)
	local glyphs = parts[button]
	if type(glyphs) ~= "table" or not glyphs.collapse then return end
	Fade(button.Icon) -- (its atlas set again: alpha holds; faded again to be sure)
	Fade(button:GetHighlightTexture())
	local file = T.Texture(button.collapsed and "plus" or "minus")
	glyphs[1]:SetTexture(file)
	glyphs[2]:SetTexture(file)
end

local function PaintCategory(row)
	local box = parts[row]
	if type(box) ~= "table" or not box.category then return end
	local selected = row.selected and true or false
	box.wash:SetShown(selected)
	box.rim:SetVertexColor(T.RGBA(selected and "accent" or "edge"))
end

-- A category row: the game's card art faded (set again by RefreshCardArt: alpha holds), our
-- row box (cyan when selected, gold rim under the mouse), our +/- glyph on a parent's button.
local function DressCategory(row)
	if parts[row] then PaintCategory(row) return end
	if not (IsFrame(row.CollapseButton) and type(row.GetNormalTexture) == "function") then return end
	Fade(row:GetNormalTexture())
	Fade(row:GetHighlightTexture())
	local fill = Sliced(row, "fill", "BACKGROUND", -8, "surface")
	fill:SetPoint("TOPLEFT", row, "TOPLEFT", 0, -1)
	fill:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", 0, 1)
	local wash = Sliced(row, "fill", "BACKGROUND", -7, "accentSoft")
	wash:SetAllPoints(fill)
	wash:Hide()
	local rim = Sliced(row, "rim", "BORDER", -8, "edge")
	rim:SetAllPoints(fill)
	Sliced(row, "rim", "HIGHLIGHT", 0, "rimStrong"):SetAllPoints(fill)
	parts[row] = {category = true, wash = wash, rim = rim}
	-- (the button applies its normal / highlight font on each state: both ours; the colour, gold
	-- or white when selected, stays the game's)
	if T.font.Heading then
		row:SetNormalFontObject(T.font.Heading)
		row:SetHighlightFontObject(T.font.Heading)
	end
	local collapse = row.CollapseButton
	if IsFrame(collapse.Icon) and type(collapse.UpdateCollapsedState) == "function" and not parts[collapse] then
		local glyph = Glyph(collapse, "minus", 10, "OVERLAY", 0, "title")
		glyph:SetPoint("CENTER", collapse.Icon, "CENTER")
		local bright = Glyph(collapse, "minus", 10, "HIGHLIGHT", 1, "text")
		bright:SetPoint("CENTER", collapse.Icon, "CENTER")
		parts[collapse] = {collapse = true, glyph, bright}
		hooksecurefunc(collapse, "UpdateCollapsedState", PaintCollapse)
		PaintCollapse(collapse)
	end
	if type(row.SetSelected) == "function" then hooksecurefunc(row, "SetSelected", PaintCategory) end
	PaintCategory(row)
end

local function DressCategoryList(list)
	if not IsFrame(list) or parts[list] then return end
	parts[list] = Card(list)
	F.Call(DressSearch, list.SearchBox)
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
	local fill = Sliced(button, "fill", "BACKGROUND", -8, "surface")
	fill:SetPoint("TOPLEFT", button, "TOPLEFT", 2, -2)
	fill:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -2, 2)
	local wash = Sliced(button, "fill", "BACKGROUND", -7, "accentSoft")
	wash:SetAllPoints(fill)
	wash:Hide()
	local rim = Sliced(button, "rim", "BORDER", -8, "edge")
	rim:SetAllPoints(fill)
	Sliced(button, "rim", "HIGHLIGHT", 0, "rimStrong"):SetAllPoints(fill)
	local box = {challenge = true, wash = wash, rim = rim}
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
	parts[pane] = Card(pane)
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
	if InCombatLockdown() then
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
	Kit.WhenLoaded("Blizzard_LegacySystem", function() Kit.OutOfCombat(Setup) end)
end

F.Skins:Register("legacy", Legacy)
