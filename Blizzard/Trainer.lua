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
	  * ours: a Train all button left of Train, the total cost of what can be learned now on it
	    (red when the money is short; then the cheapest are learned while it lasts). It leaves out
	    what the game confirms first (a new profession or a profession rank: those stay with
	    Train) and the pet trainer (training points). It calls BuyTrainerService for each, from
	    the last index down. A skill that opens only after the one before needs a second click
	What everything else does stays the game's.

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
	local fill = Sliced(button, "fill", "BACKGROUND", -8, "surface")
	fill:SetPoint("TOPLEFT", button, "TOPLEFT", ROW_GAP, -ROW_GAP)
	fill:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -ROW_GAP, ROW_GAP)
	local wash = Sliced(button, "fill", "BACKGROUND", -7, "accentSoft")
	wash:SetAllPoints(fill)
	wash:Hide()
	local rim = Sliced(button, "rim", "BORDER", -8, "edge")
	rim:SetAllPoints(fill)
	Kit.RowHover(button, fill)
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


--[[ Train all: every service the trainer can teach now, the total cost on the button ]]--

local ALL_H, ALL_PAD, ALL_GAP = 22, 10, 6 -- our button: as high as Train, its text's padding, left of Train
local ALL_ROOM = 6 -- kept clear right of the money's box
local allButton -- ours

-- The services to learn now (the list as the game filters it) and their total cost. Those the
-- game confirms first (a new profession or a profession rank: GetTrainerServiceCost's second
-- value) are left out, as is the pet trainer (its costs are training points).
local function Learnable()
	local list, total, skipped = {}, 0, false
	if not (GetNumTrainerServices and GetTrainerServiceInfo and GetTrainerServiceCost) then return list, total, skipped end
	local trainer = C_Trainer
	if trainer and trainer.GetTrainerType and Enum.TrainerType and trainer.GetTrainerType() == Enum.TrainerType.Pet then
		return list, total, skipped
	end
	for index = 1, GetNumTrainerServices() or 0 do
		local _, kind = GetTrainerServiceInfo(index)
		if kind == "available" then
			local cost, isProfession = GetTrainerServiceCost(index)
			if isProfession then
				skipped = true
			elseif type(cost) == "number" then
				list[#list + 1] = {index = index, cost = cost}
				total = total + cost
			end
		end
	end
	return list, total, skipped
end

-- an amount in copper as gold / silver / copper with the coin icons (this client has no global
-- GetCoinTextureString: its fallback showed the raw copper)
local COIN_ICON = "|TInterface\\MoneyFrame\\UI-%sIcon:0:0:2:0|t"
local function Coins(amount)
	if amount <= 0 then return "" end
	local gold = math.floor(amount / 10000)
	local silver = math.floor(amount / 100) % 100
	local copper = amount % 100
	local out = {}
	if gold > 0 then out[#out + 1] = gold .. COIN_ICON:format("Gold") end
	if silver > 0 then out[#out + 1] = silver .. COIN_ICON:format("Silver") end
	if copper > 0 then out[#out + 1] = copper .. COIN_ICON:format("Copper") end
	return table.concat(out, " ")
end

-- The button's text (the total in coins after the name; the short name when it does not fit
-- beside the money's box) and state (off with nothing to learn; red when the money is short).
local function PaintAll()
	if not allButton then return end
	local list, total = Learnable()
	local train = window.TrainButton
	local room = 0
	if IsFrame(train) and train:GetLeft() and window:GetLeft() then
		room = train:GetLeft() - ALL_GAP - (window:GetLeft() + MONEY_RIGHT + ALL_ROOM)
	end
	local coins = Coins(total)
	local label = allButton.label
	label:SetText(coins ~= "" and (L.TRAIN_ALL .. "  " .. coins) or L.TRAIN_ALL)
	if room > 0 and label:GetStringWidth() + 2 * ALL_PAD > room then
		label:SetText(coins ~= "" and (L.TRAIN_ALL_SHORT .. "  " .. coins) or L.TRAIN_ALL_SHORT)
	end
	allButton:SetWidth(label:GetStringWidth() + 2 * ALL_PAD)
	local enabled = #list > 0
	allButton:SetEnabled(enabled)
	local short = enabled and total > (GetMoney() or 0)
	label:SetTextColor(T.RGBA(not enabled and "textDisabled" or short and "danger" or "title"))
end

local function AllTooltip(button)
	local list, total, skipped = Learnable()
	GameTooltip:SetOwner(button, "ANCHOR_TOP")
	GameTooltip:SetText(L.TRAIN_ALL)
	GameTooltip:AddLine(L.TRAIN_ALL_TIP, 1, 1, 1, true)
	if #list > 0 then
		GameTooltip:AddDoubleLine(L.TRAIN_ALL_COUNT:format(#list), L.TRAIN_ALL_TOTAL .. ": " .. Coins(total),
			0.8, 0.8, 0.8, 1, 1, 1)
		if total > (GetMoney() or 0) then GameTooltip:AddLine(L.TRAIN_ALL_POOR, 1, 0.4, 0.4, true) end
	end
	if skipped then GameTooltip:AddLine(L.TRAIN_ALL_SKIPPED, 0.7, 0.7, 0.7, true) end
	GameTooltip:AddLine(L.TRAIN_ALL_MORE, 0.7, 0.7, 0.7, true)
	GameTooltip:Show()
end

-- Every service at once, the cheapest first while the money lasts; bought from the last index
-- down, so a service learned (and dropped from a filtered list) moves none of those still to buy.
local function TrainAll()
	local list = Learnable()
	if #list == 0 then return end
	local money = GetMoney() or 0
	table.sort(list, function(a, b) return a.cost < b.cost end)
	local buy = {}
	for _, service in ipairs(list) do
		if service.cost <= money then
			money = money - service.cost
			buy[#buy + 1] = service.index
		end
	end
	table.sort(buy, function(a, b) return a > b end)
	for _, index in ipairs(buy) do BuyTrainerService(index) end
end

-- Our button left of Train (a frame of ours: our scripts on it), repainted after each update of
-- the list (AfterUpdate), each change of money and each show.
local function DressTrainAll()
	local train = window.TrainButton
	if allButton or not IsFrame(train) then return end
	allButton = CreateFrame("Button", nil, window)
	allButton:SetHeight(ALL_H)
	allButton:SetPoint("RIGHT", train, "LEFT", -ALL_GAP, 0)
	Kit.ButtonBox(allButton)
	local label = allButton:CreateFontString(nil, "OVERLAY")
	label:SetFontObject(T.font.Body)
	label:SetPoint("CENTER")
	allButton.label = label
	allButton:SetMotionScriptsWhileDisabled(true)
	allButton:SetScript("OnClick", function() F.Call(TrainAll) end)
	allButton:SetScript("OnEnter", function(self) F.Call(AllTooltip, self) end)
	allButton:SetScript("OnLeave", function() GameTooltip:Hide() end)
	allButton:RegisterEvent("PLAYER_MONEY")
	allButton:SetScript("OnEvent", function() F.Call(PaintAll) end)
	allButton:SetScript("OnShow", function() F.Call(PaintAll) end)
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
	F.Call(DressTrainAll)
	PaintAllAfterUpdate = PaintAll
	hooksecurefunc("ClassTrainerFrame_Update", function() F.Call(AfterUpdate) end)
	F.Call(AfterUpdate)
	-- (this runs as the trainer's files load, before its first show: no row is filled yet; every
	-- one is dressed by the first fill the hooks above see)
end

function Trainer.Apply()
	Kit.WhenLoaded("Blizzard_TrainerUI", function() Kit.OutOfCombat(Setup) end)
end

F.Skins:Register("trainer", Trainer)
