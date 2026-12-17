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
	    cyan fill), the filter button in our box, Train as the window's main button, the player's
	    money (or the pet's training points) on a dark box
	  * ours: a Train all button left of Train, the total cost of what can be learned now on it
	    (red when the money is short; then the cheapest are learned while it lasts). It leaves out
	    what the game confirms first (a new profession or a profession rank: those stay with
	    Train) and the pet trainer (training points). It calls BuyTrainerService for each, from
	    the last index down. A skill that opens only after the one before needs a second click
	What everything else does stays the game's.

	Since 14/12/2026 a class or profession trainer opens in our own window (Trainer/, option Game >
	Trainer): the game's stays open, invisible and deaf (Kit.Conceal: its OnHide ends the
	session). This skin dresses the game's window when it shows: the pet trainer, "Game window"
	in ours, and every trainer when that option is off.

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
	Label:SetFontObject; the window's SetAlpha, to repaint Train all as Kit.Reveal brings it back;
	Kit's for the status bar's fill and Train's states). Nothing of the game's is shown, hidden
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
local IsFrame, Fade, FadeRegions, Sliced = Kit.IsFrame, Kit.Fade, Kit.FadeRegions, Kit.Sliced

F.AddStrings({
	OPT_SKIN_TRAINER = "Trainer window in ForeverUI's look",
	OPT_SKIN_TRAINER_TIP = "The class, profession and pet trainers' window like ForeverUI's windows: dark body, each skill in our row with its icon in our box, the selected one in cyan, our bars, buttons and scroll bar. Adds a Train all button with the total cost.",
	TRAIN_ALL = "Train all",
	TRAIN_ALL_SHORT = "All",
	TRAIN_ALL_TIP = "Learn everything this trainer can teach you now.",
	TRAIN_ALL_COUNT = "%d to learn",
	TRAIN_ALL_TOTAL = "Total",
	TRAIN_ALL_POOR = "Not enough money for all: the cheapest are learned until it runs out.",
	TRAIN_ALL_SKIPPED = "A new profession or profession rank is left out: learn it with Train (the game asks first).",
	TRAIN_ALL_MORE = "Some skills open only after the one before: click again afterwards.",
}, {
	OPT_SKIN_TRAINER = "Janela do treinador no visual do ForeverUI",
	OPT_SKIN_TRAINER_TIP = "A janela dos treinadores de classe, de profissão e de ajudante como as janelas do ForeverUI: fundo escuro, cada habilidade na nossa linha com o ícone na nossa caixa, a selecionada em ciano, nossas barras, botões e barra de rolagem. Acrescenta um botão Treinar tudo com o custo total.",
	TRAIN_ALL = "Treinar tudo",
	TRAIN_ALL_SHORT = "Tudo",
	TRAIN_ALL_TIP = "Aprende tudo o que este treinador pode ensinar agora.",
	TRAIN_ALL_COUNT = "%d para aprender",
	TRAIN_ALL_TOTAL = "Total",
	TRAIN_ALL_POOR = "O dinheiro não basta para tudo: aprende dos mais baratos até acabar.",
	TRAIN_ALL_SKIPPED = "Profissão nova ou patente de profissão fica de fora: aprenda pelo Treinar (o jogo pergunta antes).",
	TRAIN_ALL_MORE = "Algumas habilidades só abrem depois da anterior: clique de novo em seguida.",
})

local L = F.L
local UI = F.UI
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
local WIDTH, HEIGHT = 440, 560 -- the window (the game's: 338 x 424; room for Train all)
-- the list's bottom right corner from its inset's (the game's 302 px list ends 21 in from the
-- inset's right edge, its scroll bar in that gap, and 3 above its bottom)
local LIST_RIGHT, LIST_BOTTOM = -21, 3
local STEP_RIGHT = -6 -- the step row's right edge from the inset's (the game's 316 px: 6 in)
local BAR_GAP = 10 -- the rank bar's right end before the filter button


--[[ Pieces ]]--

-- An inset of the template (Bg, NineSlice) faded.
local FadeInset = Kit.FadeInset

-- Our card on region (an inset), drawn on body (under the list); {fill, rim} to show / hide.
local function Card(body, region)
	local fill, rim = Skin.Panel(body, {region = region, outset = CARD_OUT, sublevel = -4, rimSublevel = 0})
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
	T.Bars.Track(bar, bar, BAR_OUT, BAR_OUT, "OVERLAY", 6)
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
local PaintAllAfterUpdate -- (Train all's painter, set in Setup: the update changes what can be learned)
local function AfterUpdate()
	if PaintAllAfterUpdate then F.Call(PaintAllAfterUpdate) end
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
-- when selected), our row hover (Kit.RowHover), the icon cropped in our box, the texts in our
-- fonts (the name light, the rest muted; colour codes in them stay the game's).
local function DressSkill(button)
	if parts[button] then return end
	Fade(button:GetNormalTexture())
	Fade(button:GetHighlightTexture())
	Fade(button.selectedTex)
	local selectBox = Kit.SelectBox(button, {insets = {ROW_GAP, ROW_GAP, ROW_GAP, ROW_GAP}, hover = "row"})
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
	parts[button] = selectBox
end

local function PaintSkill(button)
	local refs = parts[button]
	if type(refs) ~= "table" then return end
	local selected = IsFrame(button.selectedTex) and button.selectedTex:IsShown() and true or false
	Kit.PaintSelect(refs, selected)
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
	Kit.ListHeader(button)
	local glyph, bright = Skin.HoverGlyph(button, "minus", 10, "title", nil, false)
	glyph:SetPoint("CENTER", button, "RIGHT", COLLAPSE_X, 2)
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


--[[ Train all: every service the trainer can teach now, the total cost on the button ]]--

local ALL_H, ALL_GAP = 22, 6 -- our button: as high as Train, left of it
local ALL_ROOM = 6 -- kept clear right of the money's box
local allButton -- ours (UI.Button)

-- (the services to learn now and Train all itself: Blizzard/Training/Core.lua, shared with
-- Trainer/, our own trainer window)
local Learnable = function() return F.Training.Learnable() end

local Coins = Kit.Coins -- gold / silver / copper with the coin icons

-- The button's text (the total in coins after the name; the short name when it does not fit
-- beside the money's box) and state (off with nothing to learn; its label gold, red when the
-- money is short). Nothing while the window is closed or stands concealed behind our own
-- trainer window (Trainer/: Kit.Conceal), where nobody sees it.
local function PaintAll()
	if not (allButton and window:IsShown()) or Kit.IsConcealed(window) then return end
	local list, total = Learnable()
	local train = window.TrainButton
	local room = 0
	if IsFrame(train) and train:GetLeft() and window:GetLeft() then
		room = train:GetLeft() - ALL_GAP - (window:GetLeft() + MONEY_RIGHT + ALL_ROOM)
	end
	local coins = Coins(total)
	allButton:SetLabel(coins ~= "" and (L.TRAIN_ALL .. "  " .. coins) or L.TRAIN_ALL)
	if room > 0 and allButton:GetWidth() > room then
		allButton:SetLabel(coins ~= "" and (L.TRAIN_ALL_SHORT .. "  " .. coins) or L.TRAIN_ALL_SHORT)
	end
	local enabled = #list > 0
	-- (UI.Button's label colour; SetEnabled greys it while off and paints it)
	allButton.fuiLabelColor = enabled and total > (GetMoney() or 0) and "danger" or "title"
	allButton:SetEnabled(enabled)
end

local function AllTooltip(button)
	local list, total, skipped = Learnable()
	local tr, tg, tb = T.RGBA("text")
	local mr, mg, mb = T.RGBA("textMuted")
	GameTooltip:SetOwner(button, "ANCHOR_TOP")
	GameTooltip:SetText(L.TRAIN_ALL)
	GameTooltip:AddLine(L.TRAIN_ALL_TIP, tr, tg, tb, true)
	if #list > 0 then
		GameTooltip:AddDoubleLine(L.TRAIN_ALL_COUNT:format(#list), L.TRAIN_ALL_TOTAL .. ": " .. Coins(total),
			mr, mg, mb, tr, tg, tb)
		if total > (GetMoney() or 0) then
			local r, g, b = T.RGBA("danger")
			GameTooltip:AddLine(L.TRAIN_ALL_POOR, r, g, b, true)
		end
	end
	if skipped then GameTooltip:AddLine(L.TRAIN_ALL_SKIPPED, mr, mg, mb, true) end
	GameTooltip:AddLine(L.TRAIN_ALL_MORE, mr, mg, mb, true)
	GameTooltip:Show()
end

local function TrainAll()
	F.Training.TrainAll()
end

-- Our button left of Train (UI.Button: its click sound and states), repainted after each update
-- of the list (AfterUpdate), each show, each change of money while it shows (the event is
-- registered only then), and when the window comes back from behind our own (Kit.Reveal gives it
-- its alpha back).
local function DressTrainAll()
	local train = window.TrainButton
	if allButton or not IsFrame(train) then return end
	allButton = UI.Button(window, {text = L.TRAIN_ALL, height = ALL_H, onClick = function() F.Call(TrainAll) end})
	allButton:SetPoint("RIGHT", train, "LEFT", -ALL_GAP, 0)
	allButton:SetMotionScriptsWhileDisabled(true) -- (its tooltip while off too)
	allButton:HookScript("OnEnter", function(self) F.Call(AllTooltip, self) end)
	allButton:HookScript("OnLeave", function() GameTooltip:Hide() end)
	allButton:HookScript("OnShow", function(self)
		self:RegisterEvent("PLAYER_MONEY")
		F.Call(PaintAll)
	end)
	allButton:HookScript("OnHide", function(self) self:UnregisterEvent("PLAYER_MONEY") end)
	allButton:SetScript("OnEvent", function() F.Call(PaintAll) end)
	if allButton:IsVisible() then allButton:RegisterEvent("PLAYER_MONEY") end
	hooksecurefunc(window, "SetAlpha", function()
		if not Kit.IsConcealed(window) then F.Call(PaintAll) end
	end)
	PaintAll()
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
	if Kit.MustWait(window) then -- (only a protected window waits out combat: Kit.MustWait)
		F:RegisterEventOnce("PLAYER_REGEN_ENABLED", function() F.Call(Setup) end)
		return
	end
	dressed = true

	-- (each part on its own: one that fails leaves the others dressed)
	F.Call(DressFrame)
	F.Call(Grow)
	F.Call(DressStatusBar, _G.ClassTrainerStatusBar)
	F.Call(Kit.FilterDropdown, window.FilterDropdown)
	F.Call(Kit.StyledButton, window.TrainButton, "primary") -- (the window's main button)
	F.Call(Kit.ScrollBar, window.ScrollBar)
	hooksecurefunc("ClassTrainerFrame_InitServiceButton", function(button) F.Call(AfterInitService, button) end)
	if type(_G.ClassTrainerFrame_InitCategoryButton) == "function" then
		hooksecurefunc("ClassTrainerFrame_InitCategoryButton", function(button, node)
			F.Call(AfterInitCategory, button, node)
		end)
	end
	F.Call(DressTrainAll)
	PaintAllAfterUpdate = PaintAll
	hooksecurefunc("ClassTrainerFrame_Update", function() F.Call(AfterUpdate) end)
	F.Call(AfterUpdate)
	-- (this runs as the trainer's files load, before its first show: no row is filled yet; every
	-- one is dressed by the first fill the hooks above see)
end

function Trainer.Apply()
	Kit.WhenLoaded("Blizzard_TrainerUI", function() F.Call(Setup) end)
end

F.Skins:Register("trainer", Trainer)
