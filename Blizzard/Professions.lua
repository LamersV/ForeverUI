--[[
	ForeverUI - Professions: the professions window in our look (see Blizzard/Core.lua for the rules)

	One window like ours (Blizzard/Window.lua): dark body, thin gold rim, the title centred over
	the whole window in our title font and gold, a line under it, our close button; the side
	tabs as one column of bookmarks on our body's right edge (Kit.SideTabBox, one pitch apart
	less 1 px: Kit.SideTabHeight; the selected one cyan, our painted icons, by profession).
	  * the overview ("Professions") page: the two primary rows and three secondary cards
	    (Cooking, Fishing, First Aid) as our cards (surface fill, neutral rim) with the
	    profession's icon as a large faint watermark in the corner, the spell buttons' icons in
	    our box (the profession's own spell, the one named like the card, with our painted
	    prof_* icon over the game's, faded; the other spells their sec_* one), the unlearn
	    "X" as our small ghost box with our close glyph (red under the mouse)
	  * the crafting page: the recipe list as our card (our scroll bar, search box and filter
	    button; category headers in our heading look with our +/- glyph, recipe rows with our
	    gold hover band and a cyan selected band with a marker), the schematic panel as our card
	    (the recipe's icon and the reagents in our item boxes, quality-coloured rims), the
	    create buttons as our button boxes, the quantity input and its arrows in our boxes, the
	    check boxes like ours
	  * every skill bar (the cards' and the crafting page's) as our experience bars are drawn
	    (Blizzard/StatusBars.lua): a surface track with a neutral rim, a rounded cyan pill with a
	    vertical gradient and a gloss line; the game's fill, flare and frame faded
	What everything does stays the game's; the gear slots, the link button, the favourite star,
	the concentration display and ForeverUI's own buttons on this window stay as they are.

	What this client's code is (Camelot files, build 1.60.1):
	  * the window is ProfessionsFrame (Blizzard_Professions, load on demand; Camelot/
	    Blizzard_ProfessionsFrame.xml), not ProfessionsBookFrame: Blizzard_ProfessionsBook.xml
	    is excluded for Camelot and its bootstrap's ToggleProfessionsBook falls through to
	    ShowProfessionsFrame + ProfessionsFrame:SelectBookPage(). ProfessionsFrameBase is a
	    PortraitFrameTemplate (NineSlice, PortraitContainer, Bg, TopTileStreaks, TitleContainer,
	    CloseButton); OverrideArt (OnLoad only) sets Bg's art. Its pages (BookPage, CraftingPage)
	    are setAllPoints at frame level 100, over the window. The title is
	    TitleContainer.TitleText (TitledPanelMixin: SetTitle -> SetText, SetTitleFormatted ->
	    SetFormattedText); SelectBookPage sets it to TRADE_SKILLS, ProfessionsMixin:SetTitle (the
	    profession's name) skips it while the book page is shown, and OnShow sets nothing when a
	    trade skill is already open (RecastSelectedProfession returns early)
	  * BookPage (ProfessionsBookPageTemplate < ProfessionsBookFrameTemplate) holds
	    ProfessionsContentFrame: PrimaryProfession1 / 2 (664 x 142, overlapping 5 px) and
	    SecondaryProfession1..3 (225 x 275, overlapping 6 px). Each card's art is ONE texture,
	    Background (setAllPoints; SetAtlas on every FormatProfession / in OnLoad): faded.
	    FormatProfession(card, index) is followed for the watermark (SpellButton1's icon, set by
	    UpdateButton during it) and our painted spell icon; it sets card.skillLine / skillName
	    from GetProfessionInfo and fills spellButtons[1..numSpells] with the skill's spellbook
	    spells in the book's order (not the profession's spell first: Skinning's or Fishing's
	    is the second), each spellString the spell's name; spell buttons (ProfessionButtonTemplate:
	    SecureFrameTemplate, a CheckButton that casts): IconTexture masked by OutlineMask 3 px
	    in (UpdateButton sets its file and vertex colour, never its alpha), IconBorder,
	    IconTextureOverlay, Pushed / Highlight / Checked art, spellString / subSpellString;
	    UnlearnButton: Icon, Overlay
	  * the bars (ProfessionsRankBarTemplate, strata HIGH): Background / Border (OnLoad only),
	    Fill (flip book; Mask's width interpolated by Update), Flare (the spark at the fill's
	    end: SetAtlas, SetShown, SetAlpha and an alpha animation by Update), Rank frame (LEFT /
	    RIGHT 3 down, 18 high, frame level 5) with Text. Update(info) is followed: the faded art
	    is faded again (vertex alpha) and our fill takes skillLevel / maxSkillLevel
	  * the side tabs: ProfessionsOverviewTab and rightProfessionTabs (LargeSideTabButtonTemplate,
	    2 apart from the window's TOPRIGHT, 60 down): Icon (set by RefreshRightTab, sized again by
	    SetChecked), SelectedTexture (SetShown by SetChecked), TabGlow, Background,
	    HighlightTexture. SetChecked, RefreshRightTab and RefreshRightTabs are followed
	  * CraftingPage (ProfessionsCraftingPageTemplate; Camelot adds an unnamed BACKGROUND -3
	    texture, "Profession-Background-Template2": faded): RecipeList
	    (ProfessionsRecipeListTemplate: Background atlas, BackgroundNineSlice hidden by
	    OverrideArt, SearchBox (SearchBoxTemplate), FilterDropdown (WowStyle1FilterDropdown:
	    Background atlas set again on each state), ScrollBox / ScrollBar); its tree view's
	    frames: categories (ListHeaderVisualTemplate: NormalTexture / HighlightTexture,
	    ButtonText with Normal / Highlight fonts, its colour set by CheckHighlightTitle,
	    CollapseButton whose Icon atlas and highlight atlas UpdateCollapsedState sets: followed)
	    and recipes (SelectedOverlay / HighlightOverlay shown by SetSelected: followed; Label);
	    SchematicForm (Camelot: an unnamed BORDER "common-insideframe"; Background /
	    MinimalBackground shown by the page; OutputIcon a CircularGiantItemButton: Icon masked
	    round by CircleMask, IconBorder from SetItemButtonQuality; reagent slots from
	    reagentSlotPool, acquired again by every Init (followed): Button
	    (ProfessionsButtonTemplate: SlotBackground, Icon, IconBorder coloured by SetSlotQuality
	    (followed), CropFrame), Name, Checkbox; TrackRecipeCheckbox / AllocateBestQualityCheckbox
	    (CheckboxWithLabelTemplate)); CreateButton / CreateAllButton (SharedButtonSmallTemplate,
	    three-slice: Left / Center / Right atlases set again by UpdateButton, alpha holds),
	    CreateMultipleInputBox (NumericInputSpinnerTemplate: Left / Right / Middle, Increment /
	    Decrement buttons)

	Taint: our textures are made on the game's frames (and small frames of ours on the bars and
	for the title) but kept in Blizzard/Window.lua's weak table, never a field on a game frame;
	hooks are hooksecurefunc only (listed above, plus the SearchBoxTemplate globals and the
	scroll box's Update); nothing of the game's is shown, hidden, moved, sized or scripted
	(scripts are set on our own frames only). The output icon's round mask is taken off its
	Icon (RemoveMaskTexture: a look). The secure spell buttons only get textures, fonts and
	their art's alpha (the profession's spell's IconTexture at 0 under our painted icon, back
	to 1 when ours is hidden; never its texture). Our spell icons are in this file's weak
	table. The first pass waits for the end of combat.
--]]

local _, F = ...
local T = F.Theme
local Skin = T.Skin
local Kit = F.SkinKit
local IsFrame, Fade, FadeRegions, Sliced, Glyph = Kit.IsFrame, Kit.Fade, Kit.FadeRegions, Kit.Sliced, Kit.Glyph

F.AddStrings({
	OPT_SKIN_PROFESSIONS = "Professions window in ForeverUI's look",
	OPT_SKIN_PROFESSIONS_TIP = "The professions window like ForeverUI's windows: dark body, each profession in our card with its skill bar, the recipe list, the recipe panel and its buttons, the side tabs in our boxes.",
}, {
	OPT_SKIN_PROFESSIONS = "Janela de profissões no visual do ForeverUI",
	OPT_SKIN_PROFESSIONS_TIP = "A janela de profissões como as janelas do ForeverUI: fundo escuro, cada profissão no nosso cartão com a barra de perícia, a lista de receitas, o painel da receita e seus botões, as abas laterais nas nossas caixas.",
})

local Professions = {}
local parts = Kit.parts
local window -- ProfessionsFrame
local dressed = false
local columnHeight -- the side tabs' bookmark height, once the column's pitch can be read
local marks = setmetatable({}, {__mode = "k"}) -- card -> our watermark
local reagents = setmetatable({}, {__mode = "k"}) -- reagent button -> our rim
local spellIcons = setmetatable({}, {__mode = "k"}) -- spell button -> our painted icon

local TITLE_H = 25 -- the title bar (the primary row starts 41 down, the recipe list 72)
local TITLE_SIDE = 28 -- the title's text kept clear of the close box, the same on both sides
-- our cards CARD_INSET in from each card's frame: the game's cards overlap 4-6 px (their art
-- has clear margins), so ours keep a small gap between neighbours
local CARD_INSET = 4
local MARK_SIZE, MARK_ALPHA, MARK_INSET = 96, 0.07, 10 -- the watermark (in from our card's corner)
local UNLEARN_BOX, UNLEARN_GLYPH = 18, 12
-- the bars (as Blizzard/StatusBars.lua): our track OUTSET past the Rank frame (the bar's
-- visible 18 px), the fill clipped BAR_INSET in, a pill lighter at the top with a gloss line
local BAR_INSET = 2
local BAR_COLOUR = T.color.accent
local TOP_LIFT, BOTTOM_DIM, GLOSS_ALPHA = 0.25, 0.25, 0.18
local BODY_FONT = T.font.Body:GetFont()
local SEARCH_H = 22 -- the search box and the quantity input (as Blizzard/SpellBook.lua's)
local STEP_BOX = 18 -- the quantity input's arrows
local MARKER_W = 2 -- the selected recipe's cyan marker
local ICON_OUTSET = 1 -- the recipe and reagent icons' box: the rim hugs the icon (no dark gap)

local CARDS = {"PrimaryProfession1", "PrimaryProfession2", "SecondaryProfession1", "SecondaryProfession2", "SecondaryProfession3"}


--[[ Window ]]--

-- The title: our own font string on a frame of ours over the pages (they cover the window at
-- frame level 100), centred over the whole window, gold; a copy of the game's text, read after
-- each setter and whenever the window shows (the game sets nothing on some opens), the book
-- page's name when the game's text is empty there.
local function DressTitle()
	local container = window.TitleContainer
	local game = type(container) == "table" and container.TitleText
	if not (IsFrame(game) and game:IsObjectType("FontString")) then return end
	local holder = CreateFrame("Frame", nil, window)
	holder:SetPoint("TOPLEFT", window, "TOPLEFT")
	holder:SetPoint("TOPRIGHT", window, "TOPRIGHT")
	holder:SetHeight(TITLE_H)
	local top = window:GetFrameLevel()
	for _, page in ipairs({window.BookPage, window.CraftingPage}) do
		if IsFrame(page) then top = math.max(top, page:GetFrameLevel()) end
	end
	holder:SetFrameLevel(top + 10)
	local title = holder:CreateFontString(nil, "OVERLAY")
	title:SetFontObject(T.font.Title)
	title:SetTextColor(T.RGBA("title"))
	Kit.Shadowed(title)
	title:SetJustifyH("CENTER")
	title:SetWordWrap(false)
	title:SetPoint("LEFT", holder, "LEFT", TITLE_SIDE, 0)
	title:SetPoint("RIGHT", holder, "RIGHT", -TITLE_SIDE, 0)
	Fade(game)
	local function Mirror()
		local text = game:GetText()
		if (type(text) ~= "string" or text == "") and IsFrame(window.BookPage) and window.BookPage:IsShown() then
			text = _G.TRADE_SKILLS
		end
		title:SetText(type(text) == "string" and text or "")
	end
	for _, method in ipairs({"SetTitle", "SetTitleFormatted", "SelectBookPage"}) do
		if type(window[method]) == "function" then
			hooksecurefunc(window, method, function() F.Call(Mirror) end)
		end
	end
	holder:SetScript("OnShow", function() F.Call(Mirror) end) -- (our own frame: with the window)
	Mirror()
	parts[holder] = title
end

local function DressWindow()
	Kit.Body(window, TITLE_H)
	Kit.FadePortraitFrame(window)
	F.Call(DressTitle)
	Kit.TitleButton(window.CloseButton, Kit.TITLE_RIGHT, "close")
end


--[[ Side tabs ]]--

local function Tabs()
	local list = {window.ProfessionsOverviewTab}
	if type(window.rightProfessionTabs) == "table" then
		for _, tab in ipairs(window.rightProfessionTabs) do list[#list + 1] = tab end
	end
	return list
end

-- Our painted icon per profession, by its base skill line (tab.skillLine, set by
-- RefreshRightTab from GetProfessionInfo: the tabs are reused as the professions change).
local PROFESSION_ICONS = {
	[171] = "prof_alchemy",
	[164] = "prof_blacksmithing",
	[333] = "prof_enchanting",
	[202] = "prof_engineering",
	[182] = "prof_herbalism",
	[165] = "prof_leatherworking",
	[186] = "prof_mining",
	[393] = "prof_skinning",
	[197] = "prof_tailoring",
	[185] = "prof_cooking",
	[129] = "prof_firstaid",
	[356] = "prof_fishing",
}

-- The game's Icon is masked and sized again by every SetChecked: our own icon instead (the
-- overview's and each known profession's painted one, Kit.SetTabIcon; else a copy of the game's).
local function SyncTabIcon(tab)
	local box = parts[tab]
	if not (box and box.icon) then return end
	local name
	if tab == window.ProfessionsOverviewTab then
		name = "prof_overview"
	else
		name = PROFESSION_ICONS[tab.skillLine]
	end
	if name then
		Kit.SetTabIcon(box, name)
	else
		Kit.ClearTabIcon(box)
		Kit.CopyIcon(box.icon, tab.Icon)
	end
end

local function PaintTab(tab)
	local box = parts[tab]
	if not box then return end
	SyncTabIcon(tab)
	Kit.PaintTabBox(box, IsFrame(tab.SelectedTexture) and tab.SelectedTexture:IsShown())
end

-- The column's bookmarks one pitch apart less 1 px (the tabs are 2 apart); once the pitch can
-- be read (the window laid out), the bookmarks dressed before take that height too.
local function MeasureColumn()
	if columnHeight then return end
	local tabs = window.rightProfessionTabs
	columnHeight = Kit.SideTabHeight(window.ProfessionsOverviewTab, type(tabs) == "table" and tabs[1] or nil)
	if not columnHeight then return end
	for _, tab in ipairs(Tabs()) do
		local box = parts[tab]
		if box and box.side then
			box.side.height = columnHeight
			PaintTab(tab)
		end
	end
end

local function DressTab(tab)
	if not (IsFrame(tab) and IsFrame(tab.Icon) and IsFrame(tab.SelectedTexture)) or parts[tab] then return end
	Fade(tab.Background)
	Fade(tab.SelectedTexture) -- (SetShown by SetChecked: our rim follows it)
	Fade(tab.TabGlow, true) -- (its alpha is animated)
	Fade(tab.HighlightTexture)
	Fade(tab.Icon)
	-- (the tab starts at the window's right edge, which is our body's)
	parts[tab] = Kit.SideTabBox(tab, 0, true, columnHeight)
	if type(tab.SetChecked) == "function" then hooksecurefunc(tab, "SetChecked", PaintTab) end
	PaintTab(tab)
end

local function DressTabs()
	MeasureColumn()
	for _, tab in ipairs(Tabs()) do F.Call(DressTab, tab) end
	if type(window.RefreshRightTab) == "function" then
		hooksecurefunc(window, "RefreshRightTab", function(_, tab)
			if parts[tab] then F.Call(SyncTabIcon, tab) end
		end)
	end
	if type(window.RefreshRightTabs) == "function" then
		hooksecurefunc(window, "RefreshRightTabs", function() F.Call(MeasureColumn) end)
	end
end


--[[ Skill bars (ProfessionsRankBarTemplate) ]]--

-- the game's art out of sight; Update sets the flare's atlas, alpha and shown state again
local function FadeBarArt(bar)
	Fade(bar.Background)
	Fade(bar.Border)
	Fade(bar.Fill, true)
	Fade(bar.Flare, true)
end

local function SizeBarFill(bar)
	local refs = parts[bar]
	if type(refs) ~= "table" then return end
	local width = refs.clip:GetWidth()
	if refs.ratio <= 0 or type(width) ~= "number" or width <= 0 then
		refs.fill:Hide()
	else
		refs.fill:SetWidth(math.max(width * math.min(refs.ratio, 1), 1))
		refs.fill:Show()
	end
	refs.gloss:SetShown(refs.fill:IsShown() and refs.fill:GetWidth() > 8)
end

-- after bar:Update(professionInfo): the art faded again, the ratio as the game computes it
local function AfterBarUpdate(bar, info)
	local refs = parts[bar]
	if type(refs) ~= "table" then return end
	FadeBarArt(bar)
	if type(info) ~= "table" then return end
	local level, cap = info.skillLevel, info.maxSkillLevel
	if type(level) == "number" and type(cap) == "number" and cap > 0 then
		refs.ratio = math.min(level / cap, 1)
	else
		refs.ratio = 0
	end
	SizeBarFill(bar)
end

-- The bar's text in the theme's font, at the game's size, outlined (it sits on the fill).
local function ThemeFont(text)
	if not (IsFrame(text) and text:IsObjectType("FontString")) then return end
	local _, size = text:GetFont()
	if type(size) ~= "number" or size <= 0 then return end
	text:SetFont(BODY_FONT, size, "OUTLINE")
	text:SetTextColor(T.RGBA("text"))
end

-- the fill as our rounded pill, lighter at the top (as Blizzard/StatusBars.lua's Pill)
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

local function DressBar(bar)
	local rank = IsFrame(bar) and bar.Rank
	if not (IsFrame(rank) and type(bar.Update) == "function") or parts[bar] then return end
	FadeBarArt(bar)
	-- ours on frames of ours over the Rank frame's rect, under its text (whatever the levels);
	-- the track's rim and the fill do not overlap (the fill sits BAR_INSET + OUTSET inside it)
	local level = math.max(0, math.min(bar:GetFrameLevel(), rank:GetFrameLevel() - 1))
	local holder = CreateFrame("Frame", nil, bar)
	holder:SetAllPoints(rank)
	holder:SetFrameLevel(level)
	Kit.Around(Sliced(holder, "fill", "BACKGROUND", -8), holder):SetVertexColor(T.RGBA("surface", 0.85))
	Kit.Around(Sliced(holder, "rim", "OVERLAY", 7, "edgeHover"), holder)
	local clip = CreateFrame("Frame", nil, bar)
	clip:SetPoint("TOPLEFT", rank, "TOPLEFT", BAR_INSET, -BAR_INSET)
	clip:SetPoint("BOTTOMRIGHT", rank, "BOTTOMRIGHT", -BAR_INSET, BAR_INSET)
	clip:SetFrameLevel(level)
	clip:SetClipsChildren(true)
	local fill = Pill(clip)
	fill:SetPoint("TOPLEFT", clip, "TOPLEFT")
	fill:SetPoint("BOTTOMLEFT", clip, "BOTTOMLEFT")
	fill:Hide()
	local gloss = clip:CreateTexture(nil, "ARTWORK", nil, 3)
	gloss:SetColorTexture(1, 1, 1, GLOSS_ALPHA)
	gloss:SetHeight(1)
	gloss:SetPoint("TOPLEFT", fill, "TOPLEFT", 3, -1)
	gloss:SetPoint("TOPRIGHT", fill, "TOPRIGHT", -3, -1)
	gloss:Hide()
	parts[bar] = {holder = holder, clip = clip, fill = fill, gloss = gloss,
		ratio = type(bar.ratio) == "number" and bar.ratio or 0}
	clip:SetScript("OnSizeChanged", function() SizeBarFill(bar) end) -- (our own frame)
	hooksecurefunc(bar, "Update", AfterBarUpdate)
	SizeBarFill(bar)
	ThemeFont(rank.Text)
end


--[[ Overview: cards, spell buttons, unlearn button ]]--

-- A secure spell button: looks only (its art's alpha, our box around the masked icon, fonts).
local function DressSpellButton(button)
	local icon = IsFrame(button) and button.IconTexture
	if not IsFrame(icon) or parts[button] then return end
	Fade(button.IconBorder)
	Fade(button.IconTextureOverlay)
	Fade(button.GetPushedTexture and button:GetPushedTexture())
	Fade(button.GetHighlightTexture and button:GetHighlightTexture()) -- (our box lights gold)
	Fade(button.GetCheckedTexture and button:GetCheckedTexture())
	-- (the icon shows through OutlineMask, 3 px in from the button: our box around that)
	local mask = button.OutlineMask
	parts[button] = Kit.IconBox(button, IsFrame(mask) and mask or icon)
	-- our painted icon for the profession's own spell (PaintSpellIcons), over the game's
	-- (BORDER) where it shows through the mask, drawn whole
	local ours = button:CreateTexture(nil, "ARTWORK")
	ours:SetAllPoints(IsFrame(mask) and mask or icon)
	ours:SetTexCoord(0, 1, 0, 1)
	ours:Hide()
	spellIcons[button] = ours
	Kit.Font(button.spellString, "Body", nil, true) -- (its colour is the game's: passive or not)
	Kit.Font(button.subSpellString, "Small", nil, true)
end

-- The professions' other spells (temp/prompts/icons/47-profession-spell-icons.md), told by
-- their name as the game writes it: the names of the spells we know by id (the client's
-- language), and Camelot's own by their English and Portuguese names; any other spell on a
-- card: sec_other.
local SECONDARY_IDS = {
	[13262] = "sec_disenchant", [2656] = "sec_smelting", [2580] = "sec_findminerals",
	[2383] = "sec_findherbs", [818] = "sec_campfire", [1804] = "sec_lockpicking",
	[31252] = "sec_survey", [80451] = "sec_survey",
}
local SECONDARY_NAMES = {
	["tanning"] = "sec_tanning", ["curtimento"] = "sec_tanning",
	["bait and tackle"] = "sec_baittackle", ["isca e apetrechos"] = "sec_baittackle",
}
local secondaryBuilt
local function SecondaryIcon(text)
	if not secondaryBuilt then
		secondaryBuilt = true
		for id, icon in pairs(SECONDARY_IDS) do
			local spell = (C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(id))
				or (GetSpellInfo and GetSpellInfo(id))
			if type(spell) == "string" and spell ~= "" then SECONDARY_NAMES[spell:lower()] = icon end
		end
	end
	return SECONDARY_NAMES[text:lower()] or "sec_other"
end

-- Each spell button shows our painted icon, the game's faded: the profession's own spell (the
-- button named like the card's profession: the book's order varies) its PROFESSION_ICONS one
-- (by the card's skill line), the other spells theirs (SecondaryIcon). A profession we have no
-- icon for keeps the game's icons.
local function PaintSpellIcons(card)
	if type(card.spellButtons) ~= "table" then return end
	local name = PROFESSION_ICONS[card.skillLine]
	local skill = card.professionInitialized and card.skillName
	for _, button in ipairs(card.spellButtons) do
		local ours, icon = spellIcons[button], button.IconTexture
		if ours and IsFrame(icon) then
			local text = IsFrame(button.spellString) and button.spellString:GetText()
			local file
			if name and type(text) == "string" and text ~= "" and not (F.IsSecret and F.IsSecret(text)) then
				file = (type(skill) == "string" and text == skill) and name or SecondaryIcon(text)
			end
			if file and button:IsShown() then
				ours:SetTexture(F.media .. "Media\\Tabs\\" .. file)
				-- greyed as the game greys its icon: its colour, not its alpha (a texture's alpha is
				-- its colour's: ours would take the 0 the game's icon is faded to)
				local r, g, b = icon:GetVertexColor()
				ours:SetVertexColor(r or 1, g or 1, b or 1, 1)
				ours:SetDesaturated(icon.IsDesaturated and icon:IsDesaturated() or false)
				ours:Show()
				icon:SetAlpha(0)
			else
				ours:Hide()
				icon:SetAlpha(1)
			end
		end
	end
end

-- The unlearn "X": our ghost box (a fill under the mouse) with our close glyph, red on hover.
local function DressUnlearn(button)
	if not IsFrame(button) or parts[button] then return end
	Fade(button.Icon, true)
	Fade(button.Overlay, true)
	local hover = Sliced(button, "fill", "HIGHLIGHT", 0, "hover")
	hover:SetSize(UNLEARN_BOX, UNLEARN_BOX)
	hover:SetPoint("CENTER")
	Glyph(button, "close", UNLEARN_GLYPH, "OVERLAY", 0, "textMuted"):SetPoint("CENTER", hover)
	Glyph(button, "close", UNLEARN_GLYPH, "HIGHLIGHT", 1, "danger"):SetPoint("CENTER", hover)
	parts[button] = hover
end

-- The watermark: the card's first spell's icon (the profession's), or nothing when unlearned.
local function PaintMark(card, known)
	local mark = marks[card]
	if not mark then return end
	local button = card.SpellButton1
	local icon = IsFrame(button) and button.IconTexture
	local file = known and IsFrame(icon) and icon:GetTexture()
	if file then
		mark:SetTexture(file)
		mark:SetTexCoord(Kit.CROP, 1 - Kit.CROP, Kit.CROP, 1 - Kit.CROP)
		mark:SetDesaturated(true)
		mark:Show()
	else
		mark:Hide()
	end
end

local function DressCard(card)
	if not IsFrame(card) or parts[card] then return end
	parts[card] = true
	Fade(card.Background) -- (the card's art, its picture included: one texture)
	local fill = Sliced(card, "fill", "BACKGROUND", -8, "surface")
	fill:SetPoint("TOPLEFT", card, "TOPLEFT", CARD_INSET, -CARD_INSET)
	fill:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", -CARD_INSET, CARD_INSET)
	Sliced(card, "rim", "BORDER", -8, "edge"):SetAllPoints(fill)
	local mark = card:CreateTexture(nil, "BACKGROUND", nil, -7)
	mark:SetSize(MARK_SIZE, MARK_SIZE)
	mark:SetPoint("BOTTOMRIGHT", fill, "BOTTOMRIGHT", -MARK_INSET, MARK_INSET)
	mark:SetAlpha(MARK_ALPHA)
	mark:Hide()
	marks[card] = mark
	PaintMark(card, card.professionInitialized and IsFrame(card.StatusBar) and card.StatusBar:IsShown())
	if Kit.Font(card.ProfessionName, "Heading", "title") then Kit.Shadowed(card.ProfessionName) end
	if Kit.Font(card.missingHeader, "Heading", "title") then Kit.Shadowed(card.missingHeader) end
	Kit.Font(card.specialization, "Body", nil, true)
	Kit.Font(card.missingText, "Small", "textMuted", true)
	if type(card.spellButtons) == "table" then
		for _, button in ipairs(card.spellButtons) do F.Call(DressSpellButton, button) end
		F.Call(PaintSpellIcons, card)
	end
	F.Call(DressBar, card.StatusBar)
	F.Call(DressUnlearn, card.UnlearnButton)
end

local function DressBook(book)
	local content = book.ProfessionsContentFrame
	for _, key in ipairs(CARDS) do F.Call(DressCard, content[key]) end
	if type(book.FormatProfession) == "function" then
		hooksecurefunc(book, "FormatProfession", function(_, card, index)
			if marks[card] then
				F.Call(PaintMark, card, index ~= nil)
				F.Call(PaintSpellIcons, card)
			end
		end)
	end
end


--[[ Crafting page: boxes ]]--

-- a card of ours over a frame (the recipe list, the schematic panel)
local function Card(frame)
	local fill = Sliced(frame, "fill", "BACKGROUND", -8, "surface")
	fill:SetAllPoints(frame)
	Sliced(frame, "rim", "BORDER", -8, "edge"):SetAllPoints(fill)
end

-- our button box (raised fill, soft gold rim, gold rim on hover) over a button's own rect
local function ButtonBox(button)
	local fill = Sliced(button, "fill", "BACKGROUND", -8, "raised")
	fill:SetAllPoints(button)
	Sliced(button, "rim", "BORDER", -8, "rimSoft"):SetAllPoints(fill)
	Sliced(button, "rim", "HIGHLIGHT", 0, "rimStrong"):SetAllPoints(fill)
	return fill
end

-- SharedButtonSmallTemplate (three-slice: atlases set again on each state, alpha holds)
local function DressThreeSlice(button)
	if not IsFrame(button) or parts[button] then return end
	Fade(button.Left)
	Fade(button.Center)
	Fade(button.Right)
	Fade(button:GetHighlightTexture())
	parts[button] = ButtonBox(button)
end

-- WowStyle1FilterDropdown: its background atlas faded (set again on each state), our box
local function DressFilter(button)
	if not IsFrame(button) or parts[button] then return end
	Fade(button.Background)
	parts[button] = ButtonBox(button)
end

-- the quantity input's arrows: our small box with our chevron
local function DressStepper(button, direction)
	if not IsFrame(button) or parts[button] then return end
	Fade(button:GetNormalTexture())
	Fade(button:GetPushedTexture())
	Fade(button:GetDisabledTexture())
	Fade(button:GetHighlightTexture())
	local fill = Sliced(button, "fill", "BACKGROUND", -8, "raised")
	fill:SetSize(STEP_BOX, STEP_BOX)
	fill:SetPoint("CENTER")
	Sliced(button, "rim", "BORDER", -8, "rimSoft"):SetAllPoints(fill)
	Sliced(button, "rim", "HIGHLIGHT", 0, "rimStrong"):SetAllPoints(fill)
	for _, layer in ipairs({"OVERLAY", "HIGHLIGHT"}) do
		local glyph = Glyph(button, "chevron", 10, layer, 1, layer == "OVERLAY" and "textMuted" or "text")
		glyph:SetPoint("CENTER", fill)
		Kit.PointChevron(glyph, direction)
	end
	parts[button] = fill
end

-- the quantity input (NumericInputSpinnerTemplate): our control box where its art was
local function DressSpinner(box)
	if not IsFrame(box) or parts[box] then return end
	Fade(box.Left)
	Fade(box.Right)
	Fade(box.Middle)
	local fill = Sliced(box, "fill", "BACKGROUND", -8, "control")
	fill:SetPoint("LEFT", box, "LEFT", -5, 0) -- (where the game's art was: LEFT -5 to RIGHT 0)
	fill:SetPoint("RIGHT", box, "RIGHT", 0, 0)
	fill:SetHeight(SEARCH_H)
	Sliced(box, "rim", "BORDER", -8, "edge"):SetAllPoints(fill)
	parts[box] = fill
	DressStepper(box.IncrementButton, "right")
	DressStepper(box.DecrementButton, "left")
end


--[[ Crafting page: search box (as Blizzard/SpellBook.lua's) ]]--

local function PaintSearch(box)
	local part = parts[box]
	if type(part) ~= "table" or not part.glyph then return end
	local focused = box:HasFocus()
	local style = Skin.styles.control[focused and "focus" or "normal"]
	part.fill:SetVertexColor(T.RGBA(style[1]))
	part.rim:SetVertexColor(T.RGBA(style[2]))
	part.glyph:SetVertexColor(T.RGBA((focused or box:GetText() ~= "") and "text" or "textMuted"))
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
	for _, name in ipairs({"SearchBoxTemplate_OnEditFocusGained", "SearchBoxTemplate_OnEditFocusLost",
		"SearchBoxTemplate_OnTextChanged"}) do
		if type(_G[name]) == "function" then
			hooksecurefunc(name, function(target) if target == box then F.Call(PaintSearch, box) end end)
		end
	end
end


--[[ Crafting page: the recipe list's rows ]]--

local function PaintCollapse(button)
	local glyphs = parts[button]
	if type(glyphs) ~= "table" or not glyphs[1] then return end
	Fade(button.Icon) -- (its atlas set again: alpha holds; faded again to be sure)
	Fade(button:GetHighlightTexture()) -- (SetHighlightAtlas with each state)
	local file = T.Texture(button.collapsed and "plus" or "minus")
	glyphs[1]:SetTexture(file)
	glyphs[2]:SetTexture(file)
end

local function DressHeader(header)
	parts[header] = true
	Fade(header:GetNormalTexture())
	Fade(header:GetHighlightTexture())
	local hover = Sliced(header, "fill", "HIGHLIGHT", 0, "goldSoft")
	hover:SetPoint("TOPLEFT", header, "TOPLEFT", 0, -2)
	hover:SetPoint("BOTTOMRIGHT", header, "BOTTOMRIGHT", 0, 2)
	local rule = Skin.Line(header, "rimSoft", false, "BORDER")
	rule:SetPoint("BOTTOMLEFT", header, "BOTTOMLEFT", T.space.xs, 1)
	rule:SetPoint("BOTTOMRIGHT", header, "BOTTOMRIGHT", -T.space.xs, 1)
	-- (the button applies its normal / highlight font on each state: both ours; its colour
	-- stays the game's, gold, grey when unlearned, white under the mouse)
	header:SetNormalFontObject(T.font.Heading)
	header:SetHighlightFontObject(T.font.Heading)
	local collapse = header.CollapseButton
	if IsFrame(collapse) and IsFrame(collapse.Icon) and type(collapse.UpdateCollapsedState) == "function" then
		local glyph = Glyph(collapse, "minus", 10, "OVERLAY", 0, "title")
		glyph:SetPoint("CENTER", collapse.Icon, "CENTER")
		local bright = Glyph(collapse, "minus", 10, "HIGHLIGHT", 1, "text")
		bright:SetPoint("CENTER", collapse.Icon, "CENTER")
		parts[collapse] = {glyph, bright}
		hooksecurefunc(collapse, "UpdateCollapsedState", PaintCollapse)
		PaintCollapse(collapse)
	end
end

local function PaintRecipe(row)
	local refs = parts[row]
	if type(refs) ~= "table" then return end
	local selected = IsFrame(row.SelectedOverlay) and row.SelectedOverlay:IsShown()
	refs.band:SetShown(selected)
	refs.marker:SetShown(selected)
end

local function DressRecipe(row)
	Fade(row.SelectedOverlay) -- (SetShown by SetSelected: our band follows it)
	Fade(row.HighlightOverlay)
	Sliced(row, "fill", "HIGHLIGHT", 0, "goldSoft"):SetAllPoints(row)
	local band = Sliced(row, "fill", "BACKGROUND", -8, "accentSoft")
	band:SetAllPoints(row)
	local marker = row:CreateTexture(nil, "BORDER", nil, -8)
	marker:SetColorTexture(T.RGBA("accent"))
	marker:SetWidth(MARKER_W)
	marker:SetPoint("TOPLEFT", row, "TOPLEFT", 0, -3)
	marker:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 0, 3)
	parts[row] = {band = band, marker = marker}
	Kit.Font(row.Label, "Body", nil, true) -- (its colour is the game's: learned or not)
	Kit.Font(row.Count, "Body", nil, true)
	if type(row.SetSelected) == "function" then hooksecurefunc(row, "SetSelected", PaintRecipe) end
	PaintRecipe(row)
end

local function DressListElement(frame)
	if parts[frame] then return end
	if IsFrame(frame.SelectedOverlay) and IsFrame(frame.Label) then
		DressRecipe(frame)
	elseif IsFrame(frame.CollapseButton) and type(frame.GetNormalTexture) == "function" then
		DressHeader(frame)
	end
end

local function DressRecipeList(list)
	if not IsFrame(list) or parts[list] then return end
	parts[list] = true
	Fade(list.Background)
	Card(list)
	Kit.ScrollBar(list.ScrollBar)
	F.Call(DressSearch, list.SearchBox)
	F.Call(DressFilter, list.FilterDropdown)
	Kit.EachElement(list.ScrollBox, DressListElement)
end


--[[ Crafting page: the schematic panel ]]--

-- the reagent button's rim in the item's quality colour (after SetSlotQuality)
local function AfterSlotQuality(button, quality)
	local rim = reagents[button]
	if not rim then return end
	local r, g, b
	if type(quality) == "number" and C_Item and C_Item.GetItemQualityColor then
		r, g, b = C_Item.GetItemQualityColor(quality)
	end
	Kit.PaintQualityRim(rim, r, g, b)
end

local function DressReagentButton(button)
	local icon = IsFrame(button) and button.Icon
	if not IsFrame(icon) or reagents[button] then return end
	Fade(button.SlotBackground)
	Fade(button.IconBorder) -- (its quality colour goes to our rim)
	Fade(button.CropFrame)
	Fade(button:GetNormalTexture())
	Fade(button:GetPushedTexture())
	Fade(button:GetHighlightTexture())
	icon:SetTexCoord(Kit.CROP, 1 - Kit.CROP, Kit.CROP, 1 - Kit.CROP)
	reagents[button] = Kit.IconBox(button, icon, ICON_OUTSET)
	if type(button.SetSlotQuality) == "function" then hooksecurefunc(button, "SetSlotQuality", AfterSlotQuality) end
end

local function DressSlot(slot)
	if not IsFrame(slot) or parts[slot] then return end
	parts[slot] = true
	F.Call(DressReagentButton, slot.Button)
	Kit.Font(slot.Name, "Body", nil, true)
	F.Call(Kit.Check, slot.Checkbox)
end

local function DressSlots(form)
	local pool = form.reagentSlotPool
	if type(pool) ~= "table" or type(pool.EnumerateActive) ~= "function" then return end
	for slot in pool:EnumerateActive() do F.Call(DressSlot, slot) end
end

-- The recipe's icon: the game's round mask taken off, the icon in our item box (its rim in the
-- quality colour SetItemButtonQuality gives the IconBorder), the round highlight faded.
local function DressOutput(button)
	local icon = IsFrame(button) and button.Icon
	if not IsFrame(icon) or parts[button] then return end
	parts[button] = true
	if IsFrame(button.CircleMask) and icon.RemoveMaskTexture then icon:RemoveMaskTexture(button.CircleMask) end
	Kit.ItemButton(button, ICON_OUTSET)
	Fade(button:GetHighlightTexture()) -- (our box lights gold)
end

local function DressSchematic(form)
	if not IsFrame(form) or parts[form] then return end
	parts[form] = true
	FadeRegions(form) -- the inside frame and the profession's background (shown by the page)
	Card(form)
	F.Call(DressOutput, form.OutputIcon)
	F.Call(Kit.Check, form.TrackRecipeCheckbox)
	F.Call(Kit.Check, form.AllocateBestQualityCheckbox)
	Kit.Font(form.OutputText, "Heading", nil, true) -- (its colour is the game's: the quality's)
	Kit.Font(form.Description, "Small", nil, true)
	Kit.Font(form.RequiredTools, "Small", nil, true)
	for _, key in ipairs({"Reagents", "OptionalReagents", "FinishingReagents"}) do
		local container = form[key]
		if IsFrame(container) then Kit.Font(container.Label, "Heading", "title", true) end
	end
	DressSlots(form)
	if type(form.Init) == "function" then
		hooksecurefunc(form, "Init", function() F.Call(DressSlots, form) end)
	end
end

-- The crafting page's "link to chat" button (LinkButton: a DropdownButton, XML-anchored to the
-- rank bar's right end, 4 down; OnButtonStateChanged sets its Background / Icon atlases on
-- every state): moved LINK_GAP right of our bar and centred on it, the game's art held out of
-- sight, our square box (gold rim under the mouse) with our painted speech bubble (grey while
-- disabled).
local LINK_GAP, LINK_SIZE = 6, 22
local function HoldHidden(region, alpha)
	if alpha ~= 0 then region:SetAlpha(0) end
end

local function DressLinkButton(button, bar)
	local rank = IsFrame(bar) and bar.Rank
	if not (IsFrame(button) and IsFrame(rank)) or parts[button] then return end
	for _, region in ipairs({button.Background, button.Icon}) do
		if IsFrame(region) then
			region:SetAlpha(0)
			hooksecurefunc(region, "SetAlpha", HoldHidden)
		end
	end
	if not InCombatLockdown() and not button:IsProtected() then
		button:ClearAllPoints()
		button:SetPoint("LEFT", rank, "RIGHT", LINK_GAP, 0)
		button:SetSize(LINK_SIZE, LINK_SIZE)
	end
	local fill = Sliced(button, "fill", "BACKGROUND", -8, "raised")
	fill:SetAllPoints(button)
	Sliced(button, "rim", "BORDER", -8, "rimSoft"):SetAllPoints(fill)
	Sliced(button, "rim", "HIGHLIGHT", 0, "rimStrong"):SetAllPoints(fill)
	local icon = button:CreateTexture(nil, "ARTWORK", nil, 7)
	icon:SetTexture(F.media .. "Media\\Tabs\\guild_chat")
	icon:SetPoint("TOPLEFT", fill, "TOPLEFT", 2, -2)
	icon:SetPoint("BOTTOMRIGHT", fill, "BOTTOMRIGHT", -2, 2)
	parts[button] = icon
	local function Paint(self)
		local enabled = self:IsEnabled()
		icon:SetDesaturated(not enabled)
		icon:SetVertexColor(1, 1, 1, enabled and 1 or 0.5)
	end
	Paint(button)
	if type(button.OnButtonStateChanged) == "function" then
		hooksecurefunc(button, "OnButtonStateChanged", function(self) F.Call(Paint, self) end)
	end
end

local function DressCrafting(page)
	FadeRegions(page) -- Camelot's background (the page's only texture of its own)
	F.Call(DressBar, page.RankBar)
	F.Call(DressLinkButton, page.LinkButton, page.RankBar)
	F.Call(DressRecipeList, page.RecipeList)
	F.Call(DressSchematic, page.SchematicForm)
	F.Call(DressThreeSlice, page.CreateButton)
	F.Call(DressThreeSlice, page.CreateAllButton)
	F.Call(DressSpinner, page.CreateMultipleInputBox)
end


--[[ Setup ]]--

local function Setup()
	if dressed then return end
	local frame = _G.ProfessionsFrame
	local book = IsFrame(frame) and frame.BookPage
	local content = IsFrame(book) and book.ProfessionsContentFrame
	-- not the frame we know (Camelot's book page and side tabs): nothing is touched
	if not (IsFrame(content) and IsFrame(frame.ProfessionsOverviewTab) and frame.TitleContainer) then return end
	if InCombatLockdown() then
		F:RegisterEventOnce("PLAYER_REGEN_ENABLED", function() F.Call(Setup) end)
		return
	end
	dressed = true
	window = frame

	-- (each part on its own: one that fails leaves the others dressed)
	F.Call(DressWindow)
	F.Call(DressTabs)
	F.Call(DressBook, book)
	if IsFrame(frame.CraftingPage) then F.Call(DressCrafting, frame.CraftingPage) end
end

function Professions.Apply()
	Kit.WhenLoaded("Blizzard_Professions", function() Kit.OutOfCombat(Setup) end)
end

F.Skins:Register("professions", Professions)
