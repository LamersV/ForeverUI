--[[
	ForeverUI - Macro: the macro window in our look (see Blizzard/Core.lua for the rules)

	One window like ours (Blizzard/Window.lua): dark body, thin gold rim, a line under the title,
	our close button, our painted macro icon in the medallion (Media/Tabs/macro).
	  * the two tabs (general macros, the character's) as our boxes in one row beside the
	    medallion, the chosen one cyan, the text centred in them (Kit.TopTab)
	  * the macro grid on our dark card, centred in it with its scroll bar; each macro in our
	    square box (gold under the mouse, cyan on the selected one), an empty slot as the bag
	    window's empty slot (Kit.IconCell)
	  * the selected macro on two rows beside its icon: the name and Save, then Change Name / Icon
	    and Cancel
	  * the "enter the commands" label and the character count on one row, the macro text on our
	    input box under it (cyan while it has the focus), our scroll bar
	  * Delete at the bottom left, New and Exit at the bottom right, every button in our box (Save
	    the main one), greyed while the game disables it
	  * the name and icon picker (MacroPopupFrame) as every icon picker (Kit.IconPicker), its top
	    on the window's, a small gap beside it
	Laid out on one grid (Layout): EDGE in from the window's sides, GAP between the blocks. What
	everything does and the macro names on the icons stay the game's.

	Since 14/12/2026 the macros open in our own window (Macros/, option Game > Macros): the game's
	window goes the frame after it shows (it holds no session). This skin dresses it when it
	stays: through "Game window" in ours, and when that option is off.

	What this client's code is (Blizzard_MacroUI, load on demand: Blizzard_MacroUI.xml / .lua,
	Blizzard_MacroIconSelector.xml / .lua):
	  * MacroFrame (MacroFrameMixin < ButtonFrameTemplate, 338 x 424: NineSlice, PortraitContainer
	    (never set), Bg, TopTileStreaks, TitleContainer (no title set), CloseButton, Inset). Its own
	    regions: MacroFramePortrait (the game's macro picture, OVERLAY), an unnamed FontString
	    CREATE_MACROS at TOP -5 (the title), MacroHorizontalBarLeft and an unnamed piece beside it
	    (the bar 210 down), MacroFrameSelectedMacroBackground (UI-EmptySlot; Show / Hide by
	    Show / HideDetails; the name, the label and the selected button anchored on it),
	    MacroFrameSelectedMacroName, MacroFrameEnterMacroText, MacroFrameCharLimitText
	    (SetFormattedText on each text change)
	  * SelectedMacroButton (MacroButtonTemplate, a CheckButton: Icon:SetTexture by SelectMacro)
	  * MacroSelector (ScrollBoxSelectorTemplate, 319 x 146 at 12, -66, strata HIGH: ScrollBar
	    (MinimalScrollBar, 8 wide, AdjustScrollBarOffsets: 14 in from the right), ScrollBox: a
	    grid of MacroButtonTemplate (SelectorButtonTemplate: empty slot art, Icon, SelectedTexture
	    (UpdateSelectedTexture), Highlight; Name), 6 a row, padding 5, 13 between; an empty slot
	    gets the texture "" and is disabled by the setup callback)
	  * MacroFrameScrollFrame (ScrollFrameTemplate: ScrollBar made by ScrollFrame_OnLoad 6 right
	    of it) with MacroFrameText (multi-line EditBox, 286 wide), MacroFrameTextButton (focus,
	    on the text), MacroFrameTextBackground (TooltipBackdropTemplate: NineSlice, 322 x 95)
	  * MacroEditButton, MacroSaveButton, MacroCancelButton, MacroDeleteButton, MacroNewButton,
	    MacroExitButton (UIPanelButtonTemplate; Enable / Disable / SetEnabled by UpdateButtons and
	    the popup)
	  * MacroFrameTab1 / 2 (PanelTopTabButtonTemplate at 51, -28; ChangeTab runs
	    PanelTemplates_SetTab, which moves the text 4 px between the two states)
	  * MacroPopupFrame (MacroPopupFrameMixin < IconSelectorPopupFrameTemplate, strata HIGH, at the
	    window's TOPRIGHT 0, 5; UpdateMacroFramePanelWidth reads its TOPLEFT point's x)

	Taint: as every skin, only looks: our textures are made on the game's frames but kept in
	Kit.parts; art is faded with alpha 0 (the game only shows / hides or sets the texture of
	it); hooks are hooksecurefunc only (the window's ChangeTab and SelectMacro, Kit's: the
	buttons' Enable / Disable / SetEnabled, the grids' scroll box Update, the popup's Update,
	PanelTemplates_SelectTab / DeselectTab) and HookScript (the text's focus, Kit's: the popup's
	OnShow, the name box's focus). Geometry (plain frames, none protected; nothing of it is
	anchored or sized again by the game, the tabs' width aside, which we leave): the window's
	size, the anchors of the tabs, the grid, the selected macro's pieces, the texts, the text's
	box, scroll frame and click area, the buttons and the popup; the sizes of the grid, the text
	and its box, the name and Change Name / Icon. One font object is set (the macro text's).
	Not a protected window: dressed at once, in combat too.
--]]

local _, F = ...
local T = F.Theme
local Skin = T.Skin
local Kit = F.SkinKit
local IsFrame, Fade, FadeRegions = Kit.IsFrame, Kit.Fade, Kit.FadeRegions

F.AddStrings({
	OPT_SKIN_MACRO = "Macro window in ForeverUI's look",
	OPT_SKIN_MACRO_TIP = "The macro window like ForeverUI's windows: dark body, each macro and icon in our boxes, the text on our input box, our tabs, buttons and scroll bars; the name and icon picker as well.",
}, {
	OPT_SKIN_MACRO = "Janela de macros no visual do ForeverUI",
	OPT_SKIN_MACRO_TIP = "A janela de macros como as janelas do ForeverUI: fundo escuro, cada macro e ícone nas nossas caixas, o texto na nossa caixa de entrada, nossas abas, botões e barras de rolagem; o seletor de nome e ícone também.",
})

local Macro = {}
local window -- MacroFrame
local dressed = false
local textBox -- {fill, rim}: our box under the macro text

local TITLE_H = 22 -- the title bar
local MEDAL_ICON = "macro" -- our painted icon in the medallion (Media/Tabs)
local BUTTONS = { -- the window's buttons and their style
	MacroEditButton = "button", MacroSaveButton = "primary", MacroCancelButton = "button",
	MacroDeleteButton = "button", MacroNewButton = "button", MacroExitButton = "button",
}

-- The grid every block sits on (from the window's top left, y down; the window WIDTH x HEIGHT,
-- the game's 338 x 424): EDGE in from the sides and the bottom, GAP between two blocks.
local WIDTH, HEIGHT = 338, 434
local EDGE, GAP = 8, 6
local INNER = WIDTH - 2 * EDGE -- the blocks' width (322)
local ROW_H = 22 -- a button's height (UIPanelButtonTemplate's)
-- the tabs: one row beside the medallion (48 across), our boxes TAB_H high centred TAB_Y down,
-- the first box TAB_X in (Kit.TopTab's boxes are 4 in from the tab's sides)
local TAB_X, TAB_Y, TAB_H = 58, -39, 22
-- the grid's card: CARD_TOP down, CARD_H high, INNER wide; the grid in it: GRID_W x GRID_H, its
-- cells 5 in (the game's padding) from GRID_X / CARD_TOP + CARD_PAD; the scroll bar ends 14 in
-- from the grid's right: with GRID_W the cells' 281 and the bar's 8 sit 10 apart, the pair
-- centred in the card (11 / 12 px either side)
local CARD_TOP, CARD_PAD = 58, 6
local GRID_X, GRID_W, GRID_H = 14, 318, 144
local CARD_H = GRID_H + 2 * CARD_PAD -- (to 214)
-- the selected macro: two rows (DETAIL_TOP and ROW2_TOP down), the icon (36) centred on both,
-- the name and Change Name / Icon at TEXT_X, Save and Cancel BUTTON_W wide at the right edge
local DETAIL_TOP = CARD_TOP + CARD_H + 2 * GAP -- (226)
local ROW2_TOP = DETAIL_TOP + ROW_H + GAP
local ICON = 36
local TEXT_X = EDGE + ICON + 2 + 10 -- (56: the icon's box is 1 past it)
local BUTTON_W = 80
local NAME_W = INNER - (TEXT_X - EDGE) - BUTTON_W - GAP - 2
-- the label row and the text's box (its scroll frame TEXT_PAD in, the bar 6 right of it, 8 wide)
local LABEL_TOP = ROW2_TOP + ROW_H + 2 * GAP + 2 -- (290)
local LABEL_X = EDGE + 2
local BOX_TOP, BOX_H = LABEL_TOP + 14, 92
local TEXT_PAD = 7
local SCROLL_W = INNER - 2 * TEXT_PAD - 6 - 8 - 2

local function At(frame, point, x, y, relative, relativePoint)
	if not IsFrame(frame) then return end
	frame:ClearAllPoints()
	frame:SetPoint(point, relative or window, relativePoint or "TOPLEFT", x, y)
end


--[[ Pieces ]]--

-- the unnamed title (CREATE_MACROS, a FontString of the window's), or nil
local function TitleText()
	local text = _G.CREATE_MACROS
	if type(text) ~= "string" then return end
	for _, region in ipairs({window:GetRegions()}) do
		if region:IsObjectType("FontString") and region:GetText() == text then return region end
	end
end

-- the tabs' boxes: the chosen one cyan (after each ChangeTab)
local function PaintTabs()
	local selected = window.selectedTab -- (PanelTemplates_SetTab's, read only)
	for i = 1, 2 do
		local tab = _G["MacroFrameTab" .. i]
		if IsFrame(tab) then Kit.PaintTopTab(tab, selected == tab:GetID()) end
	end
end

-- the text's box: cyan while the macro text has the focus
local function PaintTextBox()
	local text = _G.MacroFrameText
	if not (textBox and IsFrame(text)) then return end
	local style = Skin.styles.control[text:HasFocus() and "focus" or "normal"]
	textBox.fill:SetVertexColor(T.RGBA(style[1]))
	textBox.rim:SetVertexColor(T.RGBA(style[2]))
end

-- after each SelectMacro: the selected macro's icon (its texture set again) cropped again
local function AfterSelect()
	Kit.IconCell(window.SelectedMacroButton)
end


--[[ Layout ]]--

local Layout = {}

function Layout.Apply()
	window:SetSize(WIDTH, HEIGHT)

	-- tabs: one row, the text centred in fixed boxes (Kit.TopTab's height)
	local tab1, tab2 = _G.MacroFrameTab1, _G.MacroFrameTab2
	At(tab1, "LEFT", TAB_X - 4, TAB_Y)
	if IsFrame(tab1) then At(tab2, "LEFT", 0, 0, tab1, "RIGHT") end

	-- the grid
	local selector = window.MacroSelector
	At(selector, "TOPLEFT", GRID_X, -(CARD_TOP + CARD_PAD))
	if IsFrame(selector) then selector:SetSize(GRID_W, GRID_H) end

	-- the selected macro: the icon centred on the two rows
	local rowsMid = DETAIL_TOP + (2 * ROW_H + GAP) / 2
	At(window.SelectedMacroButton, "LEFT", EDGE + 1, -rowsMid)
	local name = _G.MacroFrameSelectedMacroName
	At(name, "LEFT", TEXT_X, -(DETAIL_TOP + ROW_H / 2))
	if IsFrame(name) then name:SetWidth(NAME_W) end
	local edit = _G.MacroEditButton
	At(edit, "TOPLEFT", TEXT_X, -ROW2_TOP)
	if IsFrame(edit) then edit:SetWidth(NAME_W) end
	At(_G.MacroSaveButton, "TOPRIGHT", -EDGE, -DETAIL_TOP, window, "TOPRIGHT")
	At(_G.MacroCancelButton, "TOPRIGHT", -EDGE, -ROW2_TOP, window, "TOPRIGHT")

	-- the label and the count on one row, the text's box under them
	local label, count = _G.MacroFrameEnterMacroText, _G.MacroFrameCharLimitText
	At(label, "TOPLEFT", LABEL_X, -LABEL_TOP)
	At(count, "TOPRIGHT", -LABEL_X, -LABEL_TOP, window, "TOPRIGHT")
	if IsFrame(count) then count:SetJustifyH("RIGHT") end
	local back = _G.MacroFrameTextBackground
	At(back, "TOPLEFT", EDGE, -BOX_TOP)
	if IsFrame(back) then back:SetSize(INNER, BOX_H) end
	local scroll, text, click = _G.MacroFrameScrollFrame, _G.MacroFrameText, _G.MacroFrameTextButton
	local scrollH = BOX_H - 2 * TEXT_PAD
	At(scroll, "TOPLEFT", EDGE + TEXT_PAD, -(BOX_TOP + TEXT_PAD))
	if IsFrame(scroll) then scroll:SetSize(SCROLL_W, scrollH) end
	if IsFrame(text) then text:SetWidth(SCROLL_W) end
	if IsFrame(click) then click:SetSize(SCROLL_W, scrollH) end

	-- the bottom row
	At(_G.MacroDeleteButton, "BOTTOMLEFT", EDGE, EDGE, window, "BOTTOMLEFT")
	local exit = _G.MacroExitButton
	At(exit, "BOTTOMRIGHT", -EDGE, EDGE, window, "BOTTOMRIGHT")
	if IsFrame(exit) then At(_G.MacroNewButton, "BOTTOMRIGHT", -GAP, 0, exit, "BOTTOMLEFT") end

	-- the picker: its top on the window's, GAP beside it (a TOPLEFT point: the game reads its x)
	At(_G.MacroPopupFrame, "TOPLEFT", GAP, 0, window, "TOPRIGHT")
end


--[[ Window ]]--

local function DressFrame()
	local body = Kit.Body(window, TITLE_H)
	Fade(window.NineSlice)
	-- Bg, TopTileStreaks, MacroFramePortrait, the bar's two pieces, the selected macro's slot art
	FadeRegions(window)
	Kit.FadeInset(window.Inset)
	F.Call(Kit.Medallion, window)
	F.Call(Kit.PaintMedallion, window, MEDAL_ICON)
	Kit.Title(window)
	local title = TitleText()
	if title then
		Kit.Font(title, "Title", "title")
		Kit.Shadowed(title)
	end
	Kit.TitleButton(window.CloseButton, Kit.TITLE_RIGHT, "close")
	-- the grid's card and the text's box on our body (under the game's frames: the text's
	-- backdrop sits at the scroll frame's level, a box on it could cover the text)
	local card = Skin.Panel(body, {sublevel = -4, rimSublevel = 0})
	card:ClearAllPoints()
	card:SetPoint("TOPLEFT", body, "TOPLEFT", EDGE, -CARD_TOP)
	card:SetSize(INNER, CARD_H)
	local back = _G.MacroFrameTextBackground
	if IsFrame(back) then
		Fade(back.NineSlice)
		local fill, rim = Skin.Panel(body, {region = back, fill = "control", sublevel = -4, rimSublevel = 0})
		textBox = {fill = fill, rim = rim}
	end
end

local function DressDetails()
	Kit.IconCell(window.SelectedMacroButton)
	Kit.Font(_G.MacroFrameSelectedMacroName, "Heading", "title")
	Kit.Font(_G.MacroFrameEnterMacroText, "Small", "text")
	Kit.Font(_G.MacroFrameCharLimitText, "Small", "textMuted")
	local text = _G.MacroFrameText
	if IsFrame(text) then
		text:SetFontObject(T.font.SmallText)
		text:HookScript("OnEditFocusGained", function() F.Call(PaintTextBox) end)
		text:HookScript("OnEditFocusLost", function() F.Call(PaintTextBox) end)
	end
	PaintTextBox()
	local scroll = _G.MacroFrameScrollFrame
	if IsFrame(scroll) then F.Call(Kit.ScrollBar, scroll.ScrollBar) end
	for name, style in pairs(BUTTONS) do F.Call(Kit.StyledButton, _G[name], style) end
end

local function DressGrid()
	local selector = window.MacroSelector
	if not IsFrame(selector) then return end
	F.Call(Kit.ScrollBar, selector.ScrollBar)
	Kit.EachElement(selector.ScrollBox, Kit.IconCell)
end

local function DressTabs()
	for i = 1, 2 do F.Call(Kit.TopTab, _G["MacroFrameTab" .. i], TAB_H) end
	PaintTabs()
	if type(window.ChangeTab) == "function" then
		hooksecurefunc(window, "ChangeTab", function() F.Call(PaintTabs) end)
	end
end


--[[ Setup ]]--

local function Setup()
	if dressed then return end
	local frame = _G.MacroFrame
	-- not the frames we know: nothing is touched
	if not (IsFrame(frame) and IsFrame(frame.MacroSelector) and IsFrame(frame.SelectedMacroButton)
		and IsFrame(_G.MacroFrameText) and type(frame.SelectMacro) == "function") then
		return
	end
	if Kit.MustWait(frame) then -- (only a protected window waits out combat: Kit.MustWait)
		F:RegisterEventOnce("PLAYER_REGEN_ENABLED", function() F.Call(Setup) end)
		return
	end
	dressed = true
	window = frame

	-- (each part on its own: one that fails leaves the others dressed)
	F.Call(DressFrame)
	F.Call(Layout.Apply)
	F.Call(DressTabs)
	F.Call(DressGrid)
	F.Call(DressDetails)
	F.Call(Kit.IconPicker, _G.MacroPopupFrame)
	hooksecurefunc(window, "SelectMacro", function() F.Call(AfterSelect) end)
end

function Macro.Apply()
	Kit.WhenLoaded("Blizzard_MacroUI", function() F.Call(Setup) end)
end

F.Skins:Register("macro", Macro)
