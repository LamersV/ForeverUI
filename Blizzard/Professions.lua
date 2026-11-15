--[[
	ForeverUI - Professions: the professions window in our look (see Blizzard/Core.lua for the rules)

	One window like ours (Blizzard/Window.lua): dark body, thin gold rim, the title centred over
	the whole window, a line under it, our close button; the overview ("Professions") page's
	two primary rows and three secondary cards (Cooking, Fishing, First Aid) as our cards
	(surface fill, neutral rim), their skill bars as our bars (dark rounded box, thin rim, a
	flat blue fill), the spell buttons' icons in our box, the unlearn "X" as our small ghost box
	with our close glyph (red under the mouse), the texts in our fonts, and the side tabs as one
	column of bookmarks on our body's right edge (Kit.SideTabBox, one pitch apart less 1 px:
	Kit.SideTabHeight; the selected one cyan, a copy of their icons cropped evenly). The
	crafting page (the same window, after a profession's tab) keeps the game's art inside our
	body; what everything does stays the game's.

	What this client's code is (Camelot files, build 1.60.1):
	  * the window is ProfessionsFrame (Blizzard_Professions, load on demand; Camelot/
	    Blizzard_ProfessionsFrame.xml), not ProfessionsBookFrame: Blizzard_ProfessionsBook.xml
	    is excluded for Camelot and its bootstrap's ToggleProfessionsBook falls through to
	    ShowProfessionsFrame + ProfessionsFrame:SelectBookPage(). ProfessionsFrameBase is a
	    PortraitFrameTemplate (NineSlice, PortraitContainer, Bg, TopTileStreaks, TitleContainer,
	    CloseButton at TOPRIGHT 0, +3, 28 x 28); OverrideArt (OnLoad only) sets Bg's art and
	    hides TopTileStreaks. SetTitle (the mixin's own) / SetTitleFormatted on SelectBookPage
	    and on every Refresh -> faded, our copy centred, mirrored after each
	  * BookPage (ProfessionsBookPageTemplate < ProfessionsBookFrameTemplate, setAllPoints,
	    frame level 100) holds ProfessionsContentFrame: PrimaryProfession1 / 2 (664 x 142, the
	    second 5 px over the first) and SecondaryProfession1..3 (225 x 275, 6 px over each
	    other, 4 px over the primary row). Each card's art is ONE texture, Background
	    (setAllPoints): the primary ones get SetAtlas("Profession-overview-Card[-<name>]") on
	    every FormatProfession, the secondary ones their generic atlas in OnLoad; the profession
	    picture is part of that art (no texture of its own), so it goes to CARD_ART_ALPHA with
	    the card (SetAtlas keeps the alpha). Texts: ProfessionName, specialization, missingHeader,
	    missingText (only SetText / Show / Hide by code)
	  * spell buttons (ProfessionButtonTemplate: SecureFrameTemplate, FlyoutButtonTemplate, a
	    CheckButton that casts): IconTexture (BORDER, masked by OutlineMask 3 px in, shown by
	    every FormatProfession), IconBorder (OVERLAY atlas, never touched by code),
	    IconTextureOverlay (SetAtlas + Show by UpdateOverlay), Flash (UIFrameFlash, kept: the
	    points reminder), Pushed / Highlight (SetTexture by UpdateButton) / Checked textures
	    (SetChecked(false) by UpdateSelection), spellString / subSpellString (SetText and
	    SetTextColor by UpdateButton). Only their art's alpha, our textures and the fonts change
	  * StatusBar (ProfessionsRankBarTemplate, frame strata HIGH, owner managed): Background /
	    Border (atlases set in OnLoad only), Fill (atlas by Update, a flip book animation;
	    clipped by Mask, whose width Update interpolates), Flare (alpha animated / set by
	    Update), Rank (LEFT / RIGHT 3 down, 18 high, frame level 5) with Text. Update(info) is
	    followed: our fill takes skillLevel / maxSkillLevel as the game computes its ratio
	  * UnlearnButton (20 x 20, ProfessionsUnlearnButtonMixin from Camelot's file: ButtonState
	    behaviour, Overlay SetShown on press; its OnClick is set by FormatProfession): Icon and
	    Overlay faded (vertex alpha too)
	  * the side tabs: ProfessionsOverviewTab (ProfessionsBookRightTabMixin) and
	    rightProfessionTabs (Professions1Tab..7Tab, ProfessionsFrameRightTabTemplate), all
	    LargeSideTabButtonTemplate frames from the window's TOPRIGHT (60 down), 2 apart; Icon
	    (masked; its texture set by RefreshRightTab, size / coordinates set again by SetChecked
	    through UpdateIconInterior), SelectedTexture (SetShown by SetChecked), TabGlow,
	    Background, HighlightTexture. RightTabSelected calls SetChecked on every tab (followed);
	    RefreshRightTab is followed to copy the new icon; RefreshRightTabs (OnShow, trade skill
	    closed) measures the column's pitch once the tabs are laid out

	Taint: our textures are made on the game's frames (and a small frame of ours on each bar)
	but kept in Blizzard/Window.lua's weak table, never a field on a game frame; hooks are
	hooksecurefunc only (SetTitle / SetTitleColor / SetTitleFormatted, RefreshRightTab,
	RefreshRightTabs, each tab's SetChecked, each bar's Update); nothing of the game's is shown,
	hidden, moved, sized or scripted (OnSizeChanged is set on our own frame). The secure spell
	buttons only get textures and fonts, never scripts or attributes. The first pass waits for
	the end of combat.
--]]

local _, F = ...
local T = F.Theme
local Kit = F.SkinKit
local IsFrame, Fade, Sliced, Glyph = Kit.IsFrame, Kit.Fade, Kit.Sliced, Kit.Glyph

F.AddStrings({
	OPT_SKIN_PROFESSIONS = "Professions window in ForeverUI's look",
	OPT_SKIN_PROFESSIONS_TIP = "The professions window like ForeverUI's windows: dark body, each profession in our card with its skill bar, its spells and the side tabs in our boxes. The crafting page inside it keeps the game's art.",
}, {
	OPT_SKIN_PROFESSIONS = "Janela de profissões no visual do ForeverUI",
	OPT_SKIN_PROFESSIONS_TIP = "A janela de profissões como as janelas do ForeverUI: fundo escuro, cada profissão no nosso cartão com a barra de perícia, os feitiços e as abas laterais nas nossas caixas. A página de criação dentro dela mantém a arte do jogo.",
})

local Professions = {}
local parts = Kit.parts
local window -- ProfessionsFrame
local dressed = false
local columnHeight -- the side tabs' bookmark height, once the column's pitch can be read

local TITLE_H = 25 -- the title bar (the primary row starts 41 down)
local TITLE_SIDE = 28 -- the title's text kept clear of the close box, the same on both sides
-- our cards CARD_INSET in from each card's frame: the game's cards overlap 4-6 px (their art
-- has clear margins), so ours keep a small gap between neighbours
local CARD_INSET = 4
local CARD_ART_ALPHA = 0 -- the game's card art (the profession picture is part of it)
local UNLEARN_BOX, UNLEARN_GLYPH = 18, 12
-- the bar: our box OUTSET past the Rank frame (the bar's visible 18 px), the fill INSET_X /
-- INSET_Y in from it, clear of the box's rounded ends and rim (as Blizzard/StatusBars.lua)
local BAR_INSET_X, BAR_INSET_Y = 3, 1
local BAR_TEXTURE = "Interface\\Buttons\\WHITE8x8"
local BAR_COLOUR = {0.25, 0.56, 0.98} -- the game's default skill fill (DefaultBlue), flat
local BODY_FONT = T.font.Body:GetFont()

local CARDS = {"PrimaryProfession1", "PrimaryProfession2", "SecondaryProfession1", "SecondaryProfession2", "SecondaryProfession3"}


--[[ Window ]]--

-- The title on our body, centred over the whole window (the game's TitleContainer leaves room
-- for the portrait: off centre), a copy of the game's text and colour (faded).
local function DressTitle(body)
	local container = window.TitleContainer
	local game = type(container) == "table" and container.TitleText
	if not (IsFrame(game) and game:IsObjectType("FontString")) then return end
	local title = body:CreateFontString(nil, "OVERLAY")
	local path, size, flags = T.font.Title:GetFont()
	local _, own = game:GetFont()
	if type(own) == "number" and own > 0 then size = own end
	title:SetFont(path, size, flags or "")
	Kit.Shadowed(title)
	title:SetJustifyH("CENTER")
	title:SetWordWrap(false)
	title:SetPoint("LEFT", window, "TOPLEFT", TITLE_SIDE, -TITLE_H / 2)
	title:SetPoint("RIGHT", window, "TOPRIGHT", -TITLE_SIDE, -TITLE_H / 2)
	Fade(game)
	local function Mirror()
		title:SetText(game:GetText() or "")
		title:SetTextColor(game:GetTextColor())
	end
	for _, method in ipairs({"SetTitle", "SetTitleColor", "SetTitleFormatted"}) do
		if type(window[method]) == "function" then
			hooksecurefunc(window, method, function() F.Call(Mirror) end)
		end
	end
	Mirror()
end

local function DressWindow()
	local body = Kit.Body(window, TITLE_H)
	Kit.FadePortraitFrame(window)
	F.Call(DressTitle, body)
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

-- The game's Icon is masked and sized again by every SetChecked: our own copy instead.
local function SyncTabIcon(tab)
	local box = parts[tab]
	if box and box.icon then Kit.CopyIcon(box.icon, tab.Icon) end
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

local function SizeBarFill(bar)
	local refs = parts[bar]
	if type(refs) ~= "table" then return end
	local width = refs.holder:GetWidth()
	local room = (type(width) == "number" and width or 0) - 2 * BAR_INSET_X
	if refs.ratio <= 0 or room <= 0 then
		refs.fill:Hide()
	else
		refs.fill:SetWidth(room * math.min(refs.ratio, 1))
		refs.fill:Show()
	end
end

-- after bar:Update(professionInfo): the ratio as the game computes it
local function AfterBarUpdate(bar, info)
	local refs = parts[bar]
	if type(refs) ~= "table" or type(info) ~= "table" then return end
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

local function DressBar(bar)
	local rank = IsFrame(bar) and bar.Rank
	if not (IsFrame(rank) and type(bar.Update) == "function") or parts[bar] then return end
	Fade(bar.Background)
	Fade(bar.Border)
	Fade(bar.Fill, true)
	Fade(bar.Flare, true) -- (its alpha is animated and set by Update)
	-- ours on a frame of ours over the Rank frame's rect, under its text (whatever the levels)
	local holder = CreateFrame("Frame", nil, bar)
	holder:SetAllPoints(rank)
	holder:SetFrameLevel(math.max(0, math.min(bar:GetFrameLevel(), rank:GetFrameLevel() - 1)))
	Kit.Around(Sliced(holder, "fill", "BACKGROUND", -8, "control"), holder)
	Kit.Around(Sliced(holder, "rim", "OVERLAY", 7, "rimSoft"), holder)
	local fill = holder:CreateTexture(nil, "ARTWORK", nil, 2)
	fill:SetTexture(BAR_TEXTURE)
	fill:SetVertexColor(BAR_COLOUR[1], BAR_COLOUR[2], BAR_COLOUR[3], 1)
	fill:SetPoint("TOPLEFT", holder, "TOPLEFT", BAR_INSET_X, -BAR_INSET_Y)
	fill:SetPoint("BOTTOMLEFT", holder, "BOTTOMLEFT", BAR_INSET_X, BAR_INSET_Y)
	fill:Hide()
	parts[bar] = {holder = holder, fill = fill, ratio = type(bar.ratio) == "number" and bar.ratio or 0}
	holder:SetScript("OnSizeChanged", function() SizeBarFill(bar) end) -- (our own frame)
	hooksecurefunc(bar, "Update", AfterBarUpdate)
	SizeBarFill(bar)
	ThemeFont(rank.Text)
end


--[[ Cards: spell buttons, unlearn button ]]--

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
	Kit.Font(button.spellString, "Body", nil, true) -- (its colour is the game's: passive or not)
	Kit.Font(button.subSpellString, "Small", nil, true)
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

local function DressCard(card)
	if not IsFrame(card) or parts[card] then return end
	parts[card] = true
	if IsFrame(card.Background) then card.Background:SetAlpha(CARD_ART_ALPHA) end
	local fill = Sliced(card, "fill", "BACKGROUND", -8, "surface")
	fill:SetPoint("TOPLEFT", card, "TOPLEFT", CARD_INSET, -CARD_INSET)
	fill:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", -CARD_INSET, CARD_INSET)
	Sliced(card, "rim", "BORDER", -8, "edge"):SetAllPoints(fill)
	if Kit.Font(card.ProfessionName, "Heading", "title") then Kit.Shadowed(card.ProfessionName) end
	if Kit.Font(card.missingHeader, "Heading", "title") then Kit.Shadowed(card.missingHeader) end
	Kit.Font(card.specialization, "Body", nil, true)
	Kit.Font(card.missingText, "Small", "textMuted", true)
	if type(card.spellButtons) == "table" then
		for _, button in ipairs(card.spellButtons) do F.Call(DressSpellButton, button) end
	end
	F.Call(DressBar, card.StatusBar)
	F.Call(DressUnlearn, card.UnlearnButton)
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
	for _, key in ipairs(CARDS) do F.Call(DressCard, content[key]) end
end

function Professions.Apply()
	Kit.WhenLoaded("Blizzard_Professions", function() Kit.OutOfCombat(Setup) end)
end

F.Skins:Register("professions", Professions)
