--[[
	ForeverUI - Talents: the game's talents window ("Talentos") in our look (see Blizzard/Core.lua for the rules)

	One window like ours (Blizzard/Window.lua): dark body, thin gold rim, a line under the title,
	our close button; the stone frame around the trees goes, the class art stays (a little darker,
	in our soft gold rim, our lines between the three trees); the "Primary / Secondary" tabs as one
	row of separate boxes (the selected one in cyan), the unspent points in our box, the apply
	button (and the spec's activate button) as our buttons, the search box like our inputs, the
	trees' names and spent points in our fonts. The talent buttons, their arrows and what
	everything does stay the game's.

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
	    while inspecting (UpdateInspecting)
	  * ClassCurrencyDisplay (ClassTalentCurrencyDisplayTemplate, a ResizeLayoutFrame at
	    BackgroundBorder's TOPRIGHT -20, -6): Border (Talents-Square-Box-c60, at its RIGHT),
	    UnspentLabel (UNSPENT_POINTS, SystemFont_Shadow_Med1, its right 60 past Border's left),
	    CurrentAmountContainer.CurrencyAmount (Game32Font_Shadow2; SetAmount sets its text and
	    its colour, green or grey, then MarkDirty: the frame sizes itself to its regions)
	  * ApplyButton (UIPanelButtonNoTooltipTemplate, 164 x 22, Background's BOTTOM 0, 8): Left /
	    Middle / Right (SetTexture by its OnMouseDown / Up / Show / Enable / Disable scripts,
	    never an alpha), a HighlightTexture, YellowGlow (shown with changes pending: kept);
	    SetEnabled only in UpdateConfigButtonsState (followed). ActiveSpec.ActivateButton is the
	    same template. UndoButton / ResetButton (IconButtonTemplate, atlas icons) stay the game's
	  * SearchBox (SpellSearchBoxTemplate, as the spellbook's: Left / Middle / Right, searchIcon,
	    Instructions; its mixin calls the globals SearchBoxTemplate_OnEditFocusGained / _Lost /
	    _OnTextChanged, followed), anchored in code at BackgroundBorder's TOPRIGHT -32, 4 (or the
	    frame's BOTTOMLEFT while inspecting). SearchOptionsDropdown right of it stays the game's
	  * tree headers (ClassTalentTreeHeaderTemplate, frame level 1010) from treeHeaderPool, made
	    again by every RefreshTreeHeaders (from UpdateTreeCurrencyInfo: followed) and listed in
	    the frame's treeHeaders: Icon (round mask), MainRing, Name (GameFontWhiteLarge, outline;
	    SetText only), TextBackground and Text (the points spent, GameFontNormal; SetText only),
	    Divider
	  * the talent buttons (Blizzard_SharedTalentUI: pooled in ButtonsParent, frame level 1000,
	    their state art and colours set again on every update): left alone. Their border art is
	    how the game shows a talent's state (available, maxed, locked); redrawing it would mean
	    copying that logic, and they are the window's clicks

	Taint: as every skin, only looks: our textures are made on the game's frames but kept in
	Blizzard/Window.lua's weak table; hooks are hooksecurefunc only (each tab's SetTabSelected,
	the tab system's AddTab, the frame's UpdateConfigButtonsState and RefreshTreeHeaders, the
	search box globals); nothing of the game's is shown, hidden, moved, sized or scripted (the
	unspent points frame sizes itself to its regions: our box there makes it LABEL_PAD wider to
	the left, where nothing is anchored to it). The first pass waits for the end of combat.
--]]

local _, F = ...
local T = F.Theme
local Skin = T.Skin
local Kit = F.SkinKit
local IsFrame, Fade, FadeRegions, Sliced, Glyph = Kit.IsFrame, Kit.Fade, Kit.FadeRegions, Kit.Sliced, Kit.Glyph

F.AddStrings({
	OPT_SKIN_TALENTS = "Talents window in ForeverUI's look",
	OPT_SKIN_TALENTS_TIP = "The talents window like ForeverUI's windows: dark body, our tabs, buttons and search box, the trees' names in our fonts. The class art and the talent buttons stay the game's.",
}, {
	OPT_SKIN_TALENTS = "Janela de talentos no visual do ForeverUI",
	OPT_SKIN_TALENTS_TIP = "A janela de talentos como as janelas do ForeverUI: fundo escuro, nossas abas, botões e caixa de busca, os nomes das árvores nas nossas fontes. A arte da classe e os botões de talento continuam do jogo.",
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
	fill:SetHeight(ROW_H)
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
end

local function OnSearchBox(box)
	if parts[box] then F.Call(PaintSearch, box) end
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

local function DressHeaders()
	local headers = talents.treeHeaders
	if type(headers) ~= "table" then return end
	for _, header in ipairs(headers) do
		if IsFrame(header) and not parts[header] then F.Call(DressHeader, header) end
	end
end


--[[ Setup ]]--

local function Setup()
	if dressed then return end
	window = _G.PlayerSpellsFrame
	talents = window and window.TalentsFrame
	-- not the frame we know (Camelot's talents in PlayerSpellsFrame): nothing is touched
	if not (IsFrame(window) and IsFrame(talents) and IsFrame(talents.ClassBackground)) then return end
	dressed = true

	-- (each part on its own: one that fails leaves the others dressed; the window's pieces are
	-- dressed once, whichever of this skin and the spellbook's comes first)
	F.Call(Kit.Body, window, TITLE_H)
	F.Call(Kit.FadePortraitFrame, window)
	F.Call(Kit.Title, window, {text = _G.PlayerSpellsFrameTitleText})
	F.Call(Kit.TitleButton, window.CloseButton or _G.PlayerSpellsFrameCloseButton, Kit.TITLE_RIGHT, "close")
	F.Call(DressArt)

	local tabs = talents.TabSystem
	if IsFrame(tabs) then
		F.Call(DressTabs, tabs)
		if type(tabs.AddTab) == "function" then hooksecurefunc(tabs, "AddTab", DressTabs) end
	end

	F.Call(DressCurrency, talents.ClassCurrencyDisplay)
	F.Call(DressButton, talents.ApplyButton)
	local active = talents.ActiveSpec
	if IsFrame(active) then F.Call(DressButton, active.ActivateButton) end
	if type(talents.UpdateConfigButtonsState) == "function" then
		hooksecurefunc(talents, "UpdateConfigButtonsState", function(frame)
			F.Call(PaintButton, frame.ApplyButton)
		end)
	end

	F.Call(DressSearch, talents.SearchBox)
	for _, name in ipairs({"SearchBoxTemplate_OnEditFocusGained", "SearchBoxTemplate_OnEditFocusLost",
		"SearchBoxTemplate_OnTextChanged"}) do
		if type(_G[name]) == "function" then hooksecurefunc(name, OnSearchBox) end
	end

	F.Call(DressHeaders)
	if type(talents.RefreshTreeHeaders) == "function" then
		hooksecurefunc(talents, "RefreshTreeHeaders", function() F.Call(DressHeaders) end)
	end
end

-- (load on demand; the first pass after combat: it makes textures and frames on the game's)
function Talents.Apply()
	Kit.WhenLoaded("Blizzard_PlayerSpells", function() Kit.OutOfCombat(Setup) end)
end

F.Skins:Register("talents", Talents)
