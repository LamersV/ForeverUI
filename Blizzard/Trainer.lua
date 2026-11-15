--[[
	ForeverUI - Trainer: the trainer window (class, profession and pet trainers) in our look (see
	Blizzard/Core.lua for the rules)

	One window like ours (Blizzard/Window.lua): dark body, thin gold rim, a line under the title,
	our close button; the trainer's portrait as a medallion in the top left corner (Kit.Medallion).
	Larger than the game's (WIDTH x HEIGHT: longer rows, about ten in view); the list fills its
	card, the rank bar runs from the medallion up to the filter button (which grows with its
	text: "Configurações" ran over the game's 130 px bar).
	  * the list on a dark card (the next profession rank's row, when the game shows it, on a card
	    of its own above), our scroll bar
	  * each service a row box: its icon in our box, the name light, the requirements and rank
	    muted (their red / grey colour codes stay the game's), the cost as the game draws it; a
	    gold rim with the mouse on it, a cyan wash and rim on the selected one; the game's grey
	    veil on what cannot be learned yet stays (it darkens our box)
	  * the category headers (when the game groups the list) in our heading look with a rule
	    under them, our +/- glyph and a gold band under the mouse
	  * the profession's rank bar as our bars are drawn (Kit.RoundFill: a dark track, a rounded
	    cyan fill), the filter button and the train button in our boxes, the player's money (or
	    the pet's training points) on a dark box
	What everything does stays the game's.

	What this client's code is (Blizzard_TrainerUI, load on demand; Mainline/Blizzard_TrainerUI.xml
	/ .lua and the Camelot override Blizzard_TrainerUI_Camelot.lua, which turns categories on for
	every trainer but the pet trainer and sizes each row's name against its cost):
	  * ClassTrainerFrame (ButtonFrameTemplate: NineSlice, PortraitContainer.portrait (named
	    ClassTrainerFramePortrait: SetPortraitTexture "npc" or "pet"), Bg, TopTileStreaks,
	    TitleContainer.TitleText (SetTitle), CloseButton, Inset (its bottom anchored again by
	    ClassTrainerFrame_Update: down to the bottom, or only around the rank row)); its own
	    textures $parentMoneyBg (UI-MoneyFrame-Border) and BG (the list's art, anchored on the
	    ScrollBox in OnLoad)
	  * ClassTrainerStatusBar (a StatusBar, 130 x 18: $parentLeft / Right / Middle frame art,
	    $parentBackground (its colour set in OnLoad only), rankText; shown with a profession's
	    rank by ClassTrainerFrame_Update)
	  * FilterDropdown (WowStyle1FilterDropdownTemplate), TrainButton (MagicButtonTemplate <
	    UIPanelButtonTemplate), money (SmallMoneyFrameTemplate), trainingPoints (pet trainer)
	  * skillStepButton (the next rank, over the list) and the ScrollBox's rows
	    (ClassTrainerSkillButtonTemplate, 298 x 47: NormalTexture / HighlightTexture (file art),
	    icon, name, subText, nameSubText, alternateCost, money, selectedTex (shown on the
	    selected one), lock, disabledBG (a MOD veil on an unavailable one)); every row is
	    filled by the global ClassTrainerFrame_InitServiceButton (followed: the list's
	    initializer and ClassTrainer_SetSelection call it by name, the step button too)
	  * category rows (TrainerUICategoryTemplate, 25 high: LeftPiece / CenterPiece / RightPiece
	    atlases from the XML, Label (its font object swapped on enter / leave), CollapseIcon /
	    CollapseIconAlphaAdd (SetAtlas expand / collapse with each toggle: followed)), filled by
	    the global ClassTrainerFrame_InitCategoryButton (followed); their scripts are the game's
	  * bottomInset (InsetFrameTemplate, shown with the rank row), ScrollBar (MinimalScrollBar)

	Taint: as every skin, only looks: our textures are made on the game's frames (and our body)
	but kept in Kit.parts, never a field on a game frame; art is faded with alpha 0 (the game
	only sets its texture, atlas or shown state); hooks are hooksecurefunc only (the two
	initializers and ClassTrainerFrame_Update; each category's CollapseIcon:SetAtlas and
	Label:SetFontObject; Kit's for the status bar's fill). Nothing of the game's is shown, hidden
	or scripted. Geometry (none of these frames is protected): the window's size (the game never
	sets it; the insets follow by their anchors), the portrait's size and place, the rank bar's
	and the step row's anchors (set only by the XML), and one more anchor on the ScrollBox after
	each ClassTrainerFrame_Update (which clears its points and gives it a fixed height: its
	bottom right then on its inset's, so it fills the taller window). The game's globals
	(CLASS_TRAINER_SCROLL_HEIGHT...) are never written. The first pass waits for the end of
	combat.
--]]

local _, F = ...
local T = F.Theme
local Skin = T.Skin
local Kit = F.SkinKit
local IsFrame, Fade, FadeRegions, Sliced, Glyph = Kit.IsFrame, Kit.Fade, Kit.FadeRegions, Kit.Sliced, Kit.Glyph

F.AddStrings({
	OPT_SKIN_TRAINER = "Trainer window in ForeverUI's look",
	OPT_SKIN_TRAINER_TIP = "The class, profession and pet trainers' window like ForeverUI's windows: dark body, each skill in our row with its icon in our box, the selected one in cyan, our bars, buttons and scroll bar.",
}, {
	OPT_SKIN_TRAINER = "Janela do treinador no visual do ForeverUI",
	OPT_SKIN_TRAINER_TIP = "A janela dos treinadores de classe, de profissão e de ajudante como as janelas do ForeverUI: fundo escuro, cada habilidade na nossa linha com o ícone na nossa caixa, a selecionada em ciano, nossas barras, botões e barra de rolagem.",
})

local Trainer = {}
local parts = Kit.parts
local window -- ClassTrainerFrame
local dressed = false
local cards = {} -- our cards on the body: top (the Inset), bottom (bottomInset)

local TITLE_H = 22 -- the title bar (the rank bar and the filter start 35 down)
local CARD_OUT = 0 -- our cards on the insets' rects
local ROW_GAP = 1 -- a row's box: 1 in from each side (the rows touch: 2 px between two boxes)
local ICON_OUT = 1 -- the icon's box: the rim hugs the icon
local BAR_OUT = 1 -- the rank bar's track past the bar
-- the money's box, from the window's bottom left: the money frame sits right of the game's
-- money border (148 x 34 at BOTTOMLEFT 5, -9), its right edge 161 in and its middle 14 up
local MONEY_LEFT, MONEY_RIGHT, MONEY_Y, MONEY_H = 6, 166, 14, 20
local COLLAPSE_X = -14 -- our +/- glyph from the header's right edge (the game's icon: RIGHT -10)
local WIDTH, HEIGHT = 400, 560 -- the window (the game's: 338 x 424)
-- the list's bottom right corner from its inset's (the game's 302 px list ends 21 in from the
-- inset's right edge, its scroll bar in that gap, and 3 above its bottom)
local LIST_RIGHT, LIST_BOTTOM = -21, 3
local STEP_RIGHT = -6 -- the step row's right edge from the inset's (the game's 316 px: 6 in)
local BAR_GAP = 10 -- the rank bar's right end before the filter button


--[[ Pieces ]]--

-- An inset of the template (Bg, NineSlice) faded.
local function FadeInset(inset)
	if not IsFrame(inset) then return end
	FadeRegions(inset)
	Fade(inset.NineSlice)
end

-- Our dark card on the body over region's rect (fill above the body's, soft rim).
local function Card(body, region)
	local fill = Kit.Around(Sliced(body, "fill", "BACKGROUND", -4, "surface"), region, CARD_OUT)
	local rim = Sliced(body, "rim", "BORDER", 0, "edge")
	rim:SetAllPoints(fill)
	return {fill = fill, rim = rim}
end

local function ShowCard(card, shown)
	if not card then return end
	card.fill:SetShown(shown)
	card.rim:SetShown(shown)
end


--[[ Window ]]--

local function DressFrame()
	local body = Kit.Body(window, TITLE_H)
	Fade(window.NineSlice)
	FadeRegions(window) -- Bg, TopTileStreaks, the money border, the list's art (BG)
	F.Call(Kit.Medallion, window)
	Kit.Title(window)
	Kit.TitleButton(window.CloseButton, Kit.TITLE_RIGHT, "close")
	FadeInset(window.Inset)
	FadeInset(window.bottomInset)
	if IsFrame(window.Inset) then cards.top = Card(body, window.Inset) end
	if IsFrame(window.bottomInset) then cards.bottom = Card(body, window.bottomInset) end
	-- the player's money (or the pet's training points) on a dark box
	local money = Sliced(body, "fill", "BACKGROUND", -4, "control")
	money:SetPoint("LEFT", body, "BOTTOMLEFT", MONEY_LEFT, MONEY_Y)
	money:SetPoint("RIGHT", body, "BOTTOMLEFT", MONEY_RIGHT, MONEY_Y)
	money:SetHeight(MONEY_H)
	Sliced(body, "rim", "BORDER", 0, "edge"):SetAllPoints(money)
	local points = window.trainingPoints
	if IsFrame(points) then Kit.Font(points.text, "Small", "text", true) end
end

-- The rank bar: its frame art and background faded, our track and rim around it, our rounded
-- cyan fill over the game's fill (Kit.RoundFill: the bar's value is never read), the rank in our
-- font over it.
local function DressStatusBar(bar)
	if not (IsFrame(bar) and bar.GetStatusBarTexture) or parts[bar] then return end
	local name = bar:GetName()
	if name then
		for _, key in ipairs({"Left", "Right", "Middle", "Background"}) do Fade(_G[name .. key]) end
	end
	local track = Kit.Around(Sliced(bar, "fill", "BACKGROUND", -8), bar, BAR_OUT)
	track:SetVertexColor(T.RGBA("track"))
	Kit.Around(Sliced(bar, "rim", "OVERLAY", 6, "edgeHover"), bar, BAR_OUT)
	-- (BORDER: under the rank's text, in ARTWORK)
	local refs = Kit.RoundFill(bar, "BORDER", 1)
	Kit.RoundFillOn(refs, bar:GetStatusBarTexture())
	local accent = T.color.accent
	Kit.PaintRoundFill(refs, accent[1], accent[2], accent[3])
	parts[bar] = refs
	Kit.Font(bar.rankText, "Small", "text", true)
end

-- The window made larger, the step row as wide as its inset, the rank bar stretched up to the
-- filter button (both tops on the same line: the bar keeps its height, centred on the button).
local function Grow()
	window:SetSize(WIDTH, HEIGHT)
	local inset, step = window.Inset, window.skillStepButton
	if IsFrame(inset) and IsFrame(step) then step:SetPoint("RIGHT", inset, "RIGHT", STEP_RIGHT, 0) end
	local bar, filter = _G.ClassTrainerStatusBar, window.FilterDropdown
	if IsFrame(bar) and IsFrame(filter) then
		local point, relative, relativePoint, x, y = bar:GetPoint(1)
		local dy = math.max(0, (filter:GetHeight() - bar:GetHeight()) / 2)
		bar:ClearAllPoints()
		bar:SetPoint(point or "TOPLEFT", relative or window, relativePoint or "TOPLEFT", x or 64, (y or -35) - dy)
		bar:SetPoint("TOPRIGHT", filter, "TOPLEFT", -BAR_GAP, -dy)
	end
end

-- after ClassTrainerFrame_Update: the list's bottom right on its inset's (the update gave it a
-- fixed height and width), the bottom card with the bottom inset (shown with the rank row)
local function AfterUpdate()
	local bottom = window.bottomInset
	local split = IsFrame(bottom) and bottom:IsShown() and true or false
	ShowCard(cards.bottom, split)
	local box, holder = window.ScrollBox, split and bottom or window.Inset
	if IsFrame(box) and IsFrame(holder) then
		box:SetPoint("BOTTOMRIGHT", holder, "BOTTOMRIGHT", LIST_RIGHT, LIST_BOTTOM)
	end
end


--[[ Rows ]]--

-- A service's row: its file art (normal, highlight, selected) faded, our row box (Paint: cyan
-- when selected), a gold rim under the mouse, the icon cropped in our box, the texts in our
-- fonts (the name light, the rest muted; colour codes in them stay the game's).
local function DressSkill(button)
	if parts[button] then return end
	Fade(button:GetNormalTexture())
	Fade(button:GetHighlightTexture())
	Fade(button.selectedTex)
	local fill = Sliced(button, "fill", "BACKGROUND", -8, "surface")
	fill:SetPoint("TOPLEFT", button, "TOPLEFT", ROW_GAP, -ROW_GAP)
	fill:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -ROW_GAP, ROW_GAP)
	local wash = Sliced(button, "fill", "BACKGROUND", -7, "accentSoft")
	wash:SetAllPoints(fill)
	wash:Hide()
	local rim = Sliced(button, "rim", "BORDER", -8, "edge")
	rim:SetAllPoints(fill)
	Sliced(button, "rim", "HIGHLIGHT", 0, "rimStrong"):SetAllPoints(fill)
	local icon = button.icon
	if IsFrame(icon) then
		-- (one sublevel over the row's box: both are in the same layers)
		icon:SetTexCoord(Kit.CROP, 1 - Kit.CROP, Kit.CROP, 1 - Kit.CROP)
		Kit.Around(Sliced(button, "fill", "BACKGROUND", -6, "control"), icon, ICON_OUT)
		Kit.Around(Sliced(button, "rim", "BORDER", -6, "rimSoft"), icon, ICON_OUT)
	end
	Kit.Font(button.name, "Body", "text", true)
	Kit.Font(button.subText, "Small", "textMuted", true)
	Kit.Font(button.nameSubText, "Small", "textMuted", true)
	parts[button] = {wash = wash, rim = rim}
end

local function PaintSkill(button)
	local refs = parts[button]
	if type(refs) ~= "table" then return end
	local selected = IsFrame(button.selectedTex) and button.selectedTex:IsShown() and true or false
	refs.wash:SetShown(selected)
	refs.rim:SetVertexColor(T.RGBA(selected and "accent" or "edge"))
end

local function AfterInitService(button)
	if not IsFrame(button) then return end
	DressSkill(button)
	PaintSkill(button)
end

-- our +/- glyph by the game's atlas ("...-expand": folded)
local function PaintCategory(button, collapsed)
	local glyphs = parts[button]
	if type(glyphs) ~= "table" or not glyphs[1] then return end
	local file = T.Texture(collapsed and "plus" or "minus")
	glyphs[1]:SetTexture(file)
	glyphs[2]:SetTexture(file)
end

-- the label in our heading font after each font object the game gives it (its colour stays the
-- object's: gold, white under the mouse)
local function HeadingFont(label)
	F.Call(Kit.Font, label, "Heading", nil, true)
end

-- A category header: its art faded, a gold band under the mouse, a rule under it, our +/- glyph
-- where the game's icon was (following its SetAtlas), the label in our heading font.
local function DressCategory(button)
	if parts[button] then return end
	Fade(button.LeftPiece)
	Fade(button.CenterPiece)
	Fade(button.RightPiece)
	Fade(button.CollapseIcon) -- (its atlas set again with each toggle: the alpha holds)
	Fade(button.CollapseIconAlphaAdd)
	local hover = Sliced(button, "fill", "HIGHLIGHT", 0, "goldSoft")
	hover:SetPoint("TOPLEFT", button, "TOPLEFT", 0, -2)
	hover:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", 0, 2)
	local rule = Skin.Line(button, "rimSoft", false, "BORDER")
	rule:SetPoint("BOTTOMLEFT", button, "BOTTOMLEFT", T.space.xs, 2)
	rule:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -T.space.xs, 2)
	local glyph = Glyph(button, "minus", 10, "OVERLAY", 0, "title")
	glyph:SetPoint("CENTER", button, "RIGHT", COLLAPSE_X, 2)
	local bright = Glyph(button, "minus", 10, "HIGHLIGHT", 1, "text")
	bright:SetPoint("CENTER", glyph, "CENTER")
	parts[button] = {glyph, bright}
	local icon = button.CollapseIcon
	if IsFrame(icon) then
		hooksecurefunc(icon, "SetAtlas", function(_, atlas)
			if type(atlas) == "string" then F.Call(PaintCategory, button, atlas:find("expand", 1, true) ~= nil) end
		end)
	end
	local label = button.Label
	if IsFrame(label) then
		HeadingFont(label)
		hooksecurefunc(label, "SetFontObject", HeadingFont)
	end
end

local function AfterInitCategory(button, node)
	if not IsFrame(button) then return end
	DressCategory(button)
	local collapsed = type(node) == "table" and type(node.IsCollapsed) == "function" and node:IsCollapsed()
	PaintCategory(button, collapsed and true or false)
end


--[[ Setup ]]--

local function Setup()
	if dressed then return end
	window = _G.ClassTrainerFrame
	-- not the frames we know: nothing is touched
	if not (IsFrame(window) and IsFrame(window.ScrollBox)
		and type(_G.ClassTrainerFrame_InitServiceButton) == "function"
		and type(_G.ClassTrainerFrame_Update) == "function") then
		return
	end
	if InCombatLockdown() then
		F:RegisterEventOnce("PLAYER_REGEN_ENABLED", function() F.Call(Setup) end)
		return
	end
	dressed = true

	-- (each part on its own: one that fails leaves the others dressed)
	F.Call(DressFrame)
	F.Call(Grow)
	F.Call(DressStatusBar, _G.ClassTrainerStatusBar)
	F.Call(Kit.FilterDropdown, window.FilterDropdown)
	F.Call(Kit.PanelButton, window.TrainButton)
	F.Call(Kit.ScrollBar, window.ScrollBar)
	hooksecurefunc("ClassTrainerFrame_InitServiceButton", function(button) F.Call(AfterInitService, button) end)
	if type(_G.ClassTrainerFrame_InitCategoryButton) == "function" then
		hooksecurefunc("ClassTrainerFrame_InitCategoryButton", function(button, node)
			F.Call(AfterInitCategory, button, node)
		end)
	end
	hooksecurefunc("ClassTrainerFrame_Update", function() F.Call(AfterUpdate) end)
	F.Call(AfterUpdate)
	-- (this runs as the trainer's files load, before its first show: no row is filled yet; every
	-- one is dressed by the first fill the hooks above see)
end

function Trainer.Apply()
	Kit.WhenLoaded("Blizzard_TrainerUI", function() Kit.OutOfCombat(Setup) end)
end

F.Skins:Register("trainer", Trainer)
