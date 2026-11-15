--[[
	ForeverUI - SpellBook: the game's spellbook window ("Grimório") in our look (see Blizzard/Core.lua for the rules)

	One window like ours: dark body, thin gold rim, a soft line under the title bar, our close
	and maximize/minimize buttons; the parchment and the book's art go, the page title in our
	heading font and gold, spell names in the theme's text colour and subtexts muted, the
	spell icons in our boxes (as the action buttons), the skill-line tabs as one row of joined
	boxes (Kit.TabBox, the game's pitch: neighbours share an edge) with the selected one in cyan, the search box like our inputs, the page arrows as our buttons.

	What this client's code is (Blizzard_PlayerSpells, load on demand, with its Camelot files,
	build 1.60.1.70938; not the classic SpellBookFrame / SpellButton1..12):
	  * PlayerSpellsFrame (PortraitFrameTemplate): NineSlice, Bg and TopTileStreaks, the
	    portrait (PortraitContainer, set again by UpdatePortrait with SetPortraitToAsset),
	    TitleContainer.TitleText, CloseButton (28 x 28 at TOPRIGHT 0, +3, Camelot) and
	    MaximizeMinimizeButton (MaximizeButton / MinimizeButton, left of the close button).
	    The same window holds the talents (TalentsFrame): its frame gets our look too
	  * SpellBookFrame (its child, 14 below its top): TopBar, BookBGHalved / BookBGLeft /
	    BookBGRight (shown or hidden by SetMinimized, never given an alpha), BookCornerFlipbook,
	    Bookmark. CategoryTabSystem (TOPLEFT 70, -26): tab buttons from a pool, made again by
	    every UpdateAllSpellData (CreateCategoryMixins: RemoveAllTabs, AddIconTab); each tab's
	    Icon (36 x 35, SquareMask) on SquareBackground / -Active / -ActiveGlow, which
	    SetTabSelected shows and hides (never an alpha); a selected tab is disabled
	  * SearchBox (SpellSearchBoxTemplate < SearchBoxTemplate, 30 high, its art 20 high:
	    Left / Middle / Right, searchIcon); its mixin calls the globals
	    SearchBoxTemplate_OnEditFocusGained / _OnEditFocusLost / _OnTextChanged.
	    SettingsDropdown (UIPanelArrowDropdownButtonTemplate, 15 x 16: Icon and a HIGHLIGHT
	    copy) right of it
	  * pages: PagedSpellsFrame (View1, View2: View2 hidden while minimized); its frames come
	    from pools and are laid out again on every page change, then
	    EventRegistry "PlayerSpellsFrame.SpellBookFrame.DisplayedSpellsChanged" fires.
	    Headers (SpellBookHeaderTemplate): Text (SystemFont_Huge2, SPELLBOOK_FONT_COLOR, only
	    SetText later), Border (the divider) and Backplate. Spells (SpellBookItemTemplate): Name /
	    SubName / RequiredLevel (colour from the XML only; UpdateVisuals sets their alpha),
	    Backplate and Button.IconHighlight (alpha set on hover and press), Button.Icon (36 x 36,
	    SetTexture only, IconMask square or round set again by UpdateVisuals), Button.Border
	    (atlas and points set again by UpdateVisuals, never an alpha), BorderShadow, BorderSheen,
	    TrainableShadow / TrainableBackplate
	  * PagingControls (BOTTOMRIGHT -75, 40): PageText (font and colour set once at load),
	    PrevPageButton / NextPageButton (32 x 32, file textures; UpdateControls enables them)

	What is drawn: our body (Theme/Skin.lua's window) on a frame of ours behind the window, a
	line under the title bar, a card under the tabs around the pages (from the tabs' left to
	the settings box's right: the game's margins around the pages, 85 left and 41 right of a
	one-page book, stay theirs, see below) and a line between the two pages (on frames of
	ours inside the book and inside View2, so they go with them); our boxes, glyphs and lines
	as textures on the game's buttons; hover in the HIGHLIGHT layer (the game shows it under
	the mouse). Every game texture named above goes to alpha 0 (vertex alpha 0 where the game
	sets its alpha); the spell icons are cropped and their mask taken off (square in our box).
	The window pieces (body, title, title buttons, boxes) come from Blizzard/Window.lua.

	Taint: nothing written on the game's frames (our state lives in a weak table), no
	SetScript / HookScript, nothing shown, hidden or sized of the game's (but a spell's
	Button.Icon, a texture the game only gives a file, colour and desaturation: drawn as large
	as its 40 button, the click area); hooks are
	hooksecurefunc only (SpellBookItemMixin.OnLoad, each tab's SetTabSelected, the tab system's
	AddTab, each spell's UpdateVisuals, the book's SetMinimized, the paging controls'
	UpdateControls, the search box globals) and one EventRegistry callback. The first pass
	waits for the end of combat. Moved: only two pieces no game code places again or reads the
	position of: a header's Text (title on the content's left edge, just above our line) and the
	PagingControls frame (its right edge on the content's).

	Spells per page (not ours to change): PagedCondensedVerticalGridContentFrameMixin splits the
	spells into views once per data change, from what the game itself reads: each view's height
	(520: viewFrame:GetHeight), the templates' heights (C_XMLUtil.GetTemplateInfo: spell 60, header
	60), self.yPadding (10), self.spacerSize (20) and self.columnsPerRow (2, set again by
	ApplyInputModeSizing on every show). One page (minimized) = 1 view: a header row + 6 rows of 2
	= 12 spells. Writing any of those fields (or sizing the views) from here would taint the
	split and ApplyLayout, and so the initFunc (SpellBookItemMixin:Init writes slotIndex /
	spellBank) that runs in the same pass: the spell's OnClick / OnDragStart would then call
	C_SpellBook.CastSpellBookItem / PickupSpellBookItem tainted (blocked, in and out of combat).
	The spells are plain frames (no secure template), so their safety is only that path staying
	the game's. Likewise the tab system is not moved: ResizeSearchBox reads its GetRight().
	Nor the window scaled: PlayerSpellsFrame is a UI panel with checkFit (its registration),
	so the panel manager (FramePositionDelegate, secure) sets its scale itself on every show
	and position update (UpdateScaleForFit: SetScale(1) or a fit ratio), and places it and the
	panels beside it from its width; a scale of ours would be undone, or fight that code, and
	would change the rect of every view the split reads.
--]]

local _, F = ...
local T = F.Theme
local Skin = T.Skin

F.AddStrings({
	OPT_SKIN_SPELLBOOK = "Spellbook in ForeverUI's look",
	OPT_SKIN_SPELLBOOK_TIP = "The spellbook window like ForeverUI's windows: dark body, our buttons, tabs and search box, the spells in our boxes. What the spells do stays the game's.",
}, {
	OPT_SKIN_SPELLBOOK = "Grimório no visual do ForeverUI",
	OPT_SKIN_SPELLBOOK_TIP = "A janela do grimório como as janelas do ForeverUI: fundo escuro, nossos botões, abas e caixa de busca, os feitiços nas nossas caixas. O que os feitiços fazem continua do jogo.",
})

local SpellBook = {}
local Kit = F.SkinKit
local IsFrame, Fade, FadeRegions, Sliced, Glyph = Kit.IsFrame, Kit.Fade, Kit.FadeRegions, Kit.Sliced, Kit.Glyph
local Shadowed = Kit.Shadowed

-- The window's geometry on this client (see the header), from its top.
local TITLE_H = 25 -- the title bar
-- Our content panel in the book (tabs 26..58 from its top, the pages from 95): from the tabs'
-- left (the game's TOPLEFT 70) to the settings box's right (TOPRIGHT -20), so the game's wide
-- margins around the pages read as the window's frame (the views stay where the game puts them)
local PANEL_TOP, PANEL_BOTTOM = 72, 16
local PANEL_LEFT, PANEL_RIGHT = 70, 20
local CROP = Kit.CROP
local PAGE_BUTTON = 24
local TAB_W, TAB_SPACING = 44, 1 -- an icon tab (its 36 icon + 8) and the tab system's spacing
local ROW_H = 22 -- the search box and the settings box
local SETTINGS_W = 20
-- The pages (the rows stay the game's: 60 high, 10 apart). The icon as large as its button
-- (the click area, 40; the game's is 36) and centred on it: our box goes OUTSET past it.
local ICON_SIZE = 40
local BOX_LEFT = -Kit.OUTSET -- our icon box's left edge, from the item's (= the view's)
local TITLE_SIZE = 18 -- a header's title (the game's SystemFont_Huge2 is much larger)
local NAME_SIZE, SUBTEXT_SIZE = 14, 12 -- a spell's name; its rank and required level
local HEADER_LINE_Y = 6 -- our line under a title, above the header's bottom (the spells start 10 below it)
local TITLE_GAP = 8 -- from the title's bottom to that line
local PAGING_Y = 40 -- the paging controls above the pages' bottom (the game's)
local PAGE_INSET = 4 -- our page box inside the game's 32-wide arrow button

-- The window glyphs, 1-pixel segments {x, y, width, height} from the bottom left of 12 x 12.
local MAXIMIZE = {{0, 0, 12, 1}, {0, 11, 12, 1}, {0, 10, 12, 1}, {0, 0, 1, 12}, {11, 0, 1, 12}}
local RESTORE = {
	{0, 0, 9, 1}, {0, 8, 9, 1}, {0, 0, 1, 9}, {8, 0, 1, 9},
	{3, 11, 9, 1}, {11, 3, 1, 9}, {3, 9, 1, 2}, {9, 3, 2, 1},
}

local window, book -- the game's
local parts = Kit.parts -- a game frame -> what we drew on it (weak)
local dressed = false


--[[ Window: body, title, title buttons (Blizzard/Window.lua) ]]--

local function DressTitleButtons()
	Kit.TitleButton(window.CloseButton or _G.PlayerSpellsFrameCloseButton, Kit.TITLE_RIGHT, "close")
	local sizer = window.MaximizeMinimizeButton
	if type(sizer) == "table" then
		-- (the frame sits right against the close button, whose box starts 1 in: ours 4 apart)
		Kit.TitleButton(sizer.MaximizeButton, 3, MAXIMIZE)
		Kit.TitleButton(sizer.MinimizeButton, 3, RESTORE)
	end
end


--[[ The book: its art, our lines ]]--

local function DressBook()
	FadeRegions(book) -- TopBar, the parchment halves, the corner flipbook, the bookmark
	if parts[book] then return end
	-- under the tabs, around the pages: a card on a frame of ours inside the book (it goes with
	-- it: not on the talents), under the pages (their frames are the book's children too)
	local panel = CreateFrame("Frame", nil, book)
	panel:SetPoint("TOPLEFT", book, "TOPLEFT", PANEL_LEFT, -PANEL_TOP)
	panel:SetPoint("BOTTOMRIGHT", book, "BOTTOMRIGHT", -PANEL_RIGHT, PANEL_BOTTOM)
	panel:SetFrameLevel(book:GetFrameLevel())
	Skin.Box(panel, "card")
	parts[book] = panel
	-- between the two pages: inside View2 (hidden while the book is minimized)
	local paged = book.PagedSpellsFrame
	local view = IsFrame(paged) and paged.View2
	if IsFrame(view) then
		local spineHolder = CreateFrame("Frame", nil, view)
		spineHolder:SetAllPoints(view)
		local spine = Skin.Line(spineHolder, "line", true, "BORDER")
		spine:SetPoint("TOP", book, "TOP", 0, -PANEL_TOP - T.space.xl)
		spine:SetPoint("BOTTOM", book, "BOTTOM", 0, PANEL_BOTTOM + T.space.xl)
	end
end


--[[ Skill-line tabs ]]--

-- One row of joined boxes (Kit.TabBox): a square the row's pitch wide (an icon tab is 44 wide,
-- 32 high, the tab system lays them 1 apart), centred on the tab, neighbours sharing an edge; our
-- copy of the icon in it (the game's is masked, set again on a pooled tab's Init, which then
-- calls SetTabSelected: our copy follows there).
local function PaintTab(tab)
	local box = parts[tab]
	if not box then return end
	Kit.CopyIcon(box.icon, tab.Icon)
	Kit.PaintTabBox(box, type(tab.IsSelected) == "function" and tab:IsSelected())
end

local function DressTab(tab, spacing)
	if not IsFrame(tab) or parts[tab] then return end
	local icon = tab.Icon
	if not IsFrame(icon) then return end
	Fade(tab.SquareBackground)
	Fade(tab.SquareBackgroundActive)
	Fade(tab.SquareBackgroundActiveGlow)
	Fade(icon)
	local width = tab:GetWidth()
	if not (type(width) == "number" and width > 20) then width = TAB_W end
	-- (a selected tab is disabled: no hover)
	parts[tab] = Kit.TabBox(tab, math.floor(width + spacing + 0.5) + Kit.TAB_JOIN, nil, 0, 0, true)
	if type(tab.SetTabSelected) == "function" then hooksecurefunc(tab, "SetTabSelected", PaintTab) end
	PaintTab(tab)
end

local function DressTabs(system)
	if type(system.tabs) ~= "table" then return end
	local spacing = type(system.spacing) == "number" and system.spacing or TAB_SPACING
	for _, tab in ipairs(system.tabs) do
		if not parts[tab] then F.Call(DressTab, tab, spacing) end
	end
end


--[[ Search box and settings ]]--

local function PaintSearch(box)
	local part = parts[box]
	if not part then return end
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
	if box.Instructions then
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

local function DressSettings(button, search)
	if not IsFrame(button) or parts[button] then return end
	FadeRegions(button) -- the arrow and its highlight copy
	local fill = Sliced(button, "fill", "BACKGROUND", -8, "control")
	fill:SetSize(SETTINGS_W, ROW_H)
	-- (on the search box's row: the game puts the box 4 above the button's centre)
	if IsFrame(search) then
		fill:SetPoint("LEFT", search, "RIGHT", 3, 0)
	else
		fill:SetPoint("CENTER", button, "CENTER", 0, 0)
	end
	local rim = Sliced(button, "rim", "BORDER", -8, "edge")
	rim:SetAllPoints(fill)
	Sliced(button, "rim", "HIGHLIGHT", 0, "edgeHover"):SetAllPoints(fill)
	local glyph = Glyph(button, "chevron", 10, "OVERLAY", 0, "textMuted")
	glyph:SetPoint("CENTER", fill)
	Glyph(button, "chevron", 10, "HIGHLIGHT", 1, "text"):SetPoint("CENTER", fill)
	parts[button] = fill
end


--[[ Pages: headers, spells, arrows ]]--

local function DressHeader(header)
	local text = header.Text
	if not (IsFrame(text) and text:IsObjectType("FontString")) then return end
	Fade(header.Backplate)
	Fade(header.Border)
	local path = T.font.Heading:GetFont()
	if path then text:SetFont(path, TITLE_SIZE, "") end
	text:SetTextColor(T.RGBA("title"))
	Shadowed(text)
	-- The header is as wide as the view (autoExpandHeaders), from the content's left edge (the
	-- spells start there, our boxes OUTSET before it) to its right: our line spans it from the
	-- boxes' edge, the title (the game's 8 before it and 14 above the middle) sits on that edge
	-- just above the line.
	local y = HEADER_LINE_Y + TITLE_GAP
	text:ClearAllPoints()
	text:SetPoint("BOTTOMLEFT", header, "BOTTOMLEFT", BOX_LEFT, y)
	text:SetPoint("BOTTOMRIGHT", header, "BOTTOMRIGHT", 0, y)
	local line = Skin.Line(header, "rimSoft", false, "ARTWORK")
	line:SetPoint("BOTTOMLEFT", header, "BOTTOMLEFT", BOX_LEFT, HEADER_LINE_Y)
	line:SetPoint("BOTTOMRIGHT", header, "BOTTOMRIGHT", 0, HEADER_LINE_Y)
	parts[header] = true
end

-- after the game's UpdateVisuals(self): the rim of a spell not learned (other spec, higher
-- level, trainer) is the neutral one
local function AfterVisuals(item)
	local rim = parts[item]
	if rim == nil or rim == true then return end
	rim:SetVertexColor(T.RGBA(item.isUnlearned and "edge" or "rimSoft"))
end

local function DressItem(item)
	local button = item.Button
	local icon = IsFrame(button) and button.Icon
	if not IsFrame(icon) then return end
	-- the game's frame art and glows (its hover sets the backplate's and highlight's alpha)
	Fade(button.Border)
	Fade(button.BorderShadow)
	Fade(button.BorderSheen, true)
	Fade(button.TrainableShadow)
	Fade(button.TrainableBackplate)
	Fade(button.IconHighlight, true)
	Fade(item.Backplate, true)
	-- the icon square in our box, as the action buttons, as large as the button (a texture the
	-- game only gives a file, colour and desaturation: nothing reads its size; the layout reads
	-- the template's height, the clicks are the button's)
	icon:SetTexCoord(CROP, 1 - CROP, CROP, 1 - CROP)
	icon:SetSize(ICON_SIZE, ICON_SIZE)
	local mask = button.IconMask
	if IsFrame(mask) and icon.RemoveMaskTexture then icon:RemoveMaskTexture(mask) end
	local rim = Kit.IconBox(button, icon)
	-- texts: on a dark page now, in our font and smaller (the game only sets their alpha and
	-- text; it sizes them to their text in UpdateTextContainer, so this comes before its Init
	-- where we can: see Setup)
	local path = T.font.Body:GetFont()
	for _, key in ipairs({"Name", "SubName", "RequiredLevel"}) do
		local text = item[key]
		if IsFrame(text) and text:IsObjectType("FontString") then
			local isName = key == "Name"
			if path then text:SetFont(path, isName and NAME_SIZE or SUBTEXT_SIZE, "") end
			text:SetTextColor(T.RGBA(isName and "text" or "textMuted"))
			Shadowed(text)
		end
	end
	parts[item] = rim
	if type(item.UpdateVisuals) == "function" then hooksecurefunc(item, "UpdateVisuals", AfterVisuals) end
	AfterVisuals(item)
end

local function DressElement(element)
	if not IsFrame(element) or parts[element] then return end
	if InCombatLockdown() and element:IsProtected() then return end -- (the next page tries again)
	if IsFrame(element.Button) then
		DressItem(element)
	elseif IsFrame(element.Text) and element.Border then
		DressHeader(element)
	end
end

local function DressDisplayed()
	local paged = book.PagedSpellsFrame
	if not (IsFrame(paged) and type(paged.EnumerateFrames) == "function") then return end
	for _, element in paged:EnumerateFrames() do
		if not parts[element] then F.Call(DressElement, element) end
	end
end

local function PaintPaging(controls)
	for _, button in ipairs({controls.PrevPageButton, controls.NextPageButton}) do
		local part = parts[button]
		if part then
			local style = Skin.styles.button[button:IsEnabled() and "normal" or "disabled"]
			part.fill:SetVertexColor(T.RGBA(style[1]))
			part.rim:SetVertexColor(T.RGBA(style[2]))
			part.glyph:SetVertexColor(T.RGBA(button:IsEnabled() and "text" or "textDisabled"))
		end
	end
end

local function DressPageButton(button, direction)
	if not IsFrame(button) or parts[button] then return end
	FadeRegions(button) -- normal, pushed, disabled and highlight art
	local fill = Sliced(button, "fill", "BACKGROUND", -8)
	fill:SetSize(PAGE_BUTTON, PAGE_BUTTON)
	fill:SetPoint("CENTER", button, "CENTER", 0, 0)
	local rim = Sliced(button, "rim", "BORDER", -8)
	rim:SetAllPoints(fill)
	Sliced(button, "rim", "HIGHLIGHT", 0, "rimStrong"):SetAllPoints(fill)
	local glyph = Glyph(button, "chevron", 10)
	glyph:SetPoint("CENTER", fill)
	Kit.PointChevron(glyph, direction)
	parts[button] = {fill = fill, rim = rim, glyph = glyph}
end

-- Our frame from the pages' left to the right of the last view shown (View2, or View1 while
-- minimized), PAGING_Y above the pages' bottom: the paging controls' right edge goes on it.
local function PlacePaging()
	local paged = book.PagedSpellsFrame
	local anchor = IsFrame(paged) and parts[paged]
	if not anchor then return end
	local view = paged.View2
	if not (IsFrame(view) and view:IsShown()) then view = paged.View1 end
	if not IsFrame(view) then return end
	anchor:ClearAllPoints()
	anchor:SetPoint("BOTTOMLEFT", paged, "BOTTOMLEFT", 0, PAGING_Y)
	anchor:SetPoint("TOPRIGHT", view, "BOTTOMRIGHT", 0, 0)
end

-- The page text and arrows on the content's right edge (the game puts them 25 to 34 in from
-- it): our arrow box (centred in the button) ends where the spells' column ends.
local function AlignPaging(controls)
	local paged = book.PagedSpellsFrame
	if not (IsFrame(paged) and IsFrame(paged.View1)) or parts[paged] then return end
	local anchor = CreateFrame("Frame", nil, paged)
	parts[paged] = anchor
	PlacePaging()
	controls:ClearAllPoints()
	controls:SetPoint("BOTTOMRIGHT", anchor, "BOTTOMRIGHT", PAGE_INSET, 0)
	if type(book.SetMinimized) == "function" then hooksecurefunc(book, "SetMinimized", PlacePaging) end
end

local function DressPaging(controls)
	if not IsFrame(controls) or parts[controls] then return end
	F.Call(AlignPaging, controls)
	DressPageButton(controls.PrevPageButton, "left")
	DressPageButton(controls.NextPageButton, "right")
	local text = controls.PageText
	if IsFrame(text) and text:IsObjectType("FontString") then
		text:SetFontObject(T.font.Body)
		text:SetTextColor(T.RGBA("textMuted"))
	end
	parts[controls] = true
	if type(controls.UpdateControls) == "function" then hooksecurefunc(controls, "UpdateControls", PaintPaging) end
	PaintPaging(controls)
end


--[[ Setup ]]--

local function Setup()
	if dressed then return end
	window = _G.PlayerSpellsFrame
	book = window and window.SpellBookFrame
	-- not the frame we know: nothing is touched
	if not (IsFrame(window) and IsFrame(book)) then return end
	if InCombatLockdown() then
		F:RegisterEventOnce("PLAYER_REGEN_ENABLED", function() F.Call(Setup) end)
		return
	end
	dressed = true

	-- (each part on its own: one that fails leaves the others dressed)
	F.Call(Kit.Body, window, TITLE_H)
	F.Call(Kit.FadePortraitFrame, window)
	F.Call(Kit.Title, window, {text = _G.PlayerSpellsFrameTitleText})
	F.Call(DressTitleButtons)
	F.Call(DressBook)

	local tabs = book.CategoryTabSystem
	if IsFrame(tabs) then
		F.Call(DressTabs, tabs)
		if type(tabs.AddTab) == "function" then hooksecurefunc(tabs, "AddTab", DressTabs) end
	end

	F.Call(DressSearch, book.SearchBox)
	F.Call(DressSettings, book.SettingsDropdown, book.SearchBox)
	for _, name in ipairs({"SearchBoxTemplate_OnEditFocusGained", "SearchBoxTemplate_OnEditFocusLost",
		"SearchBoxTemplate_OnTextChanged"}) do
		if type(_G[name]) == "function" then hooksecurefunc(name, OnSearchBox) end
	end

	local paged = book.PagedSpellsFrame
	if IsFrame(paged) then F.Call(DressPaging, paged.PagingControls) end
	-- a spell frame the pool makes from now on: dressed when made, before the game's Init sizes
	-- its texts (the mixin is copied onto each new frame; the outfit items' copy is older)
	local mixin = _G.SpellBookItemMixin
	if type(mixin) == "table" and type(mixin.OnLoad) == "function" then
		hooksecurefunc(mixin, "OnLoad", function(item) F.Call(DressElement, item) end)
	end
	F.Call(DressDisplayed)
	if EventRegistry and EventRegistry.RegisterCallback then
		EventRegistry:RegisterCallback("PlayerSpellsFrame.SpellBookFrame.DisplayedSpellsChanged", function()
			F.Call(DressDisplayed)
		end, SpellBook)
	end
end

function SpellBook.Apply()
	if _G.PlayerSpellsFrame then
		F.Call(Setup)
	elseif EventUtil and EventUtil.ContinueOnAddOnLoaded then
		EventUtil.ContinueOnAddOnLoaded("Blizzard_PlayerSpells", function() F.Call(Setup) end)
	end
end

F.Skins:Register("spellbook", SpellBook)
