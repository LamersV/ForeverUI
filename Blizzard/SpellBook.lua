--[[
	ForeverUI - SpellBook: the game's spellbook window ("Grimório") in our look (see Blizzard/Core.lua for the rules)

	One window like ours: dark body, thin gold rim, a soft line under the title bar, our close
	and maximize/minimize buttons; our medallion in the top left corner (Kit.MedallionArt) with
	our painted spellbook icon (the talents' while they show), the game's portrait faded; the
	parchment and the book's art go, the page title in our
	heading font and gold, spell names in the theme's text colour and subtexts muted, the
	spell icons in our boxes (as the action buttons) with one soft gold band across the spell on
	hover, the skill-line tabs as one row of separate boxes (Kit.TabBox, a small gap between two)
	with the selected one in cyan, the search box like our inputs, the page arrows as our
	buttons. The window hugs the content (no wide empty margin on the left) and a page holds 7
	rows of spells under its title (the game's: 6).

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
	    Left / Middle / Right, searchIcon): Kit.SearchBox, repainted from its own scripts.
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
	  * PlayerSpellsFrame's size: UpdateSize (from the book's OnShow and from SetMinimized) sets it
	    to GetDesiredMinimized/MaximizedWidth (Camelot: 577 / 1154 for the book, the talents'
	    width otherwise) and spellBookHeight (720). It is a UI panel (centerOrLeft, pushable,
	    checkFit; setMinimizedFunc = SetMinimized, which hides it, resizes it and shows it again):
	    the panel manager (FramePositionDelegate) reads its GetWidth to place it and the panels
	    beside it and to fit its scale (UpdateScaleForFit). SpellBookFrame: BOTTOMLEFT 0, 4 of it,
	    574 / 1148 x 702 (its SetMinimized and ApplyInputModeSizing set widths only; nothing sets
	    its points again). The views: points from their templates only, heights never set again
	    (ApplyInputModeSizing sets their width, 448)
	  * a spell takes the mouse on its icon only: Button (OnEnter -> the spell's OnIconEnter:
	    tooltip, IconHighlight shown, Backplate's alpha 1; OnIconLeave, OnIconMouseDown / Up set
	    their alpha again); the spell's frame and texts have no mouse scripts. Ours: a frame of
	    ours over the text (right of the icon) gives the text the same band, the tooltip
	    (GameTooltip:SetSpellBookItem(slotIndex, spellBank)) and a drag
	    (C_SpellBook.PickupSpellBookItem, not protected); no click

	What is drawn: our body (Theme/Skin.lua's window) on a frame of ours behind the window, a
	line under the title bar, a card under the tabs around the pages (from the tabs' left to
	the settings box's right) and a line between the two pages (on frames of ours inside the
	book and inside View2, so they go with them); our boxes, glyphs and lines as textures on the
	game's buttons; hover in the HIGHLIGHT layer (the game shows it under the mouse; a spell's
	band is on its icon button, which alone takes the mouse, and spans the whole spell; a hidden
	copy of it there is shown by our text frame). Every
	game texture named above goes to alpha 0 (vertex alpha 0 where the game sets its alpha; the
	spell's Backplate and IconHighlight to 0 again after each of the game's hover calls); the
	spell icons are cropped and their mask taken off (square in our box). The window pieces
	(body, title, title buttons, boxes) come from Blizzard/Window.lua.

	Geometry (out of combat only; Setup waits for the end of combat): the book SHIFT left in the
	window and the window SHIFT narrower while it shows the book (after every UpdateSize, from
	the width the game just set; back to it on the talents' tab, after SetTab; a resize the
	game does in combat is followed once combat ends, until then the window is the game's width
	with the book still SHIFT left); the skill-line tabs (CategoryTabSystem, its one point
	from the XML) right of the medallion; the views a little higher (just under our tab boxes: less
	gap between the tabs and the page title) and 60 taller (one more row per page). A size or
	point is not a Lua value: the game's code reading it back (GetWidth, GetHeight, GetRight,
	the panel manager placing the window) stays untainted, these frames keep no secure state,
	and all of it happens out of combat (a protected child, as the assisted-combat spell button
	may be, would only refuse it in combat). The book's frames keep their sizes; the search box
	(ResizeSearchBox: tab system's GetRight to the box's) is as much narrower as the tabs moved.

	Taint: nothing written on the game's frames or tables (our state lives in a weak table), no
	SetScript / HookScript on the game's frames (scripts only on our own text frames), nothing
	shown or hidden of the game's; hooks are hooksecurefunc only
	(SpellBookItemMixin.OnLoad, each spell's UpdateVisuals / OnIconEnter / OnIconLeave /
	OnIconMouseDown / OnIconMouseUp, each tab's SetTabSelected, the tab system's AddTab, the
	window's UpdateSize and SetTab, the book's SetMinimized, the paging controls'
	UpdateControls, the search box globals) and one EventRegistry callback. Sized by us: a
	spell's Button.Icon (a texture the game only gives a file, colour and desaturation: as
	large as its 40 button, the click area), the views' height, the window's width (above).
	Moved: the book, the views and the skill-line tabs (above), a header's Text (title on the content's left edge,
	just above our line) and the PagingControls frame (its right edge on the content's).

	Spells per page: PagedCondensedVerticalGridContentFrameMixin splits the spells into views
	once per data change (every show of the book: UpdateAllSpellData) from each view's height
	(viewFrame:GetHeight: ours, 580), the templates' heights (C_XMLUtil.GetTemplateInfo: spell
	60, header 60), self.yPadding (10), self.spacerSize (20) and self.columnsPerRow (2, set again
	by ApplyInputModeSizing on every show). One page (minimized) = 1 view: a header row + 7 rows
	of 2 = 14 spells. Only the height is ours: it is geometry, read back clean. The other inputs
	are fields of the game's table: written from here, they would taint the split, ApplyLayout
	and the initFunc (SpellBookItemMixin:Init writes slotIndex / spellBank) that run in the same
	pass, and that pass also runs from SetMinimized, which the panel manager calls through
	setMinimizedFunc inside its secure FramePositionDelegate: the taint would spread into the
	UI panel code (placing every panel), not only into the book. A spell's OnClick would then
	call C_SpellBook.CastSpellBookItem tainted (protected: blocked); OnDragStart's
	C_SpellBook.PickupSpellBookItem is not protected (addons call it), so dragging a spell to the
	action bars would still work. Not done for that spread: tighter rows (yPadding) or 3
	columns (columnsPerRow) need those fields; more rows only need a taller view (and, past 7, a
	taller window: the same UpdateSize hook could do it).
	Nor the window scaled: the panel manager sets its scale itself on every show and position
	update (UpdateScaleForFit: SetScale(1) or a fit ratio); a scale of ours would be undone.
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
-- Our content panel in the book (tabs 26..58 from its top, our tab boxes 22..62): from the tabs'
-- left (the game's TOPLEFT 70) to the settings box's right (TOPRIGHT -20)
local PANEL_TOP, PANEL_BOTTOM = 70, 16
local PANEL_LEFT, PANEL_RIGHT = 70, 20
-- The book moved SHIFT left in the window (its BOTTOMLEFT 0, BOOK_Y) and the window SHIFT
-- narrower while it shows the book: the margin left of our panel as narrow as the one right of
-- it (23: the window is 3 wider than the book, PANEL_RIGHT more)
local SHIFT, BOOK_Y = PANEL_LEFT - PANEL_RIGHT - 3, 4
-- The views (448 wide, 520 high at TOPLEFT 85, -45 / TOPRIGHT -50, -45 of the paged frame, 50
-- below the book's top): VIEW_Y below the paged frame's top (just under our tab boxes) and
-- VIEW_H high, so a page holds 7 rows of 2 under a header (the game's: 6): a row is the
-- template's 60 + yPadding 10, a header row as much (C_XMLUtil.GetTemplateInfo, the game's)
local VIEW1_X, VIEW2_X, VIEW_Y, VIEW_H = 85, -50, 12, 580
-- The skill-line tabs (the game's: TOPLEFT 70, -26 of the book; our boxes 22..62 from its top,
-- 14 below the window's: across the medallion's bottom) moved right of the medallion (Kit.MEDALLION
-- in the window's corner), the first tab TABS_GAP clear of it; TABS_Y the game's
local TABS_GAP, TABS_Y = 6, 26
local TABS_X = SHIFT + Kit.MEDALLION + TABS_GAP
-- the medallion's painted icon: the book's, or the talents' while they show
local BOOK_ICON, TALENTS_ICON = "Media/Micro/micro_spellbook", "Media/Micro/micro_talents"
local CROP = Kit.CROP
local PAGE_BUTTON = 24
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
local PAGING_Y = 28 -- the paging controls above the pages' bottom (the game's: 40)
local BAND_PAD = 4 -- the hover band past our icon box, above and below it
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

-- The window's medallion (Kit.MedallionArt: our rounded square in the corner) on a frame of
-- ours over the book and the talents (they cover the window), taking no mouse; its icon the
-- book's or the talents' (PaintMedallion). The game's portrait goes with the portrait frame
-- (Kit.FadePortraitFrame). Blizzard/Talents.lua dresses the same one when this skin is off:
-- parts[PortraitContainer] holds our icon (as Kit.Medallion's), whichever made it.
local function DressMedallion()
	local container = window.PortraitContainer
	if not IsFrame(container) or parts[container] then return end
	local top = window:GetFrameLevel()
	for _, child in ipairs({window:GetChildren()}) do top = math.max(top, child:GetFrameLevel()) end
	local holder = CreateFrame("Frame", nil, window)
	holder:SetSize(Kit.MEDALLION, Kit.MEDALLION)
	holder:SetPoint("TOPLEFT", window, "TOPLEFT", Kit.MEDAL_X, Kit.MEDAL_Y)
	holder:SetFrameLevel(top + 1)
	local _, _, icon = Kit.MedallionArt(holder, holder, holder, 0, 0)
	parts[holder] = icon
	parts[container] = {icon = icon}
end

local function PaintMedallion()
	Kit.PaintMedallion(window, book:IsShown() and BOOK_ICON or TALENTS_ICON)
end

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


--[[ Geometry: the book left, the window narrower, the pages taller ]]--

-- Only geometry, out of combat: a size or point set from here is not a Lua value, so the game's
-- code reading it back (GetWidth, GetHeight, GetRight, the panel manager) stays untainted.

local gameWidth -- the width the game's UpdateSize last gave the window

local function Near(a, b)
	return type(a) == "number" and type(b) == "number" and math.abs(a - b) < 0.5
end

-- The window SHIFT narrower while it shows the book (the talents keep the game's width). Only
-- from the width the game gave it, or back to it: a width the game set some other way is left.
local function Narrow()
	if not gameWidth then return end
	local width = window:GetWidth()
	if book:IsShown() then
		if Near(width, gameWidth) then window:SetWidth(gameWidth - SHIFT) end
	elseif Near(width, gameWidth - SHIFT) then
		window:SetWidth(gameWidth)
	end
end

local function QueueNarrow()
	F:RunOutOfCombat("ForeverUI.SpellBook.Narrow", function() F.Call(Narrow) end)
end

-- after the game's UpdateSize(self) (the book's OnShow, SetMinimized): the width it just set
local function AfterUpdateSize(frame)
	gameWidth = frame:GetWidth()
	QueueNarrow()
	F.Call(PaintMedallion)
end

-- after the game's SetTab (the book or the talents): the width, the medallion's icon
local function AfterSetTab()
	QueueNarrow()
	F.Call(PaintMedallion)
end

local function PlaceBook()
	book:ClearAllPoints()
	book:SetPoint("BOTTOMLEFT", window, "BOTTOMLEFT", -SHIFT, BOOK_Y)
	local tabs = book.CategoryTabSystem
	if IsFrame(tabs) then
		tabs:ClearAllPoints()
		tabs:SetPoint("TOPLEFT", book, "TOPLEFT", TABS_X, -TABS_Y)
	end
	local paged = book.PagedSpellsFrame
	if not IsFrame(paged) then return end
	for index, view in ipairs({paged.View1, paged.View2}) do
		if IsFrame(view) then
			view:ClearAllPoints()
			if index == 1 then
				view:SetPoint("TOPLEFT", paged, "TOPLEFT", VIEW1_X, -VIEW_Y)
			else
				view:SetPoint("TOPRIGHT", paged, "TOPRIGHT", VIEW2_X, -VIEW_Y)
			end
			view:SetHeight(VIEW_H)
		end
	end
end

local function Reshape()
	PlaceBook()
	if type(window.UpdateSize) == "function" then hooksecurefunc(window, "UpdateSize", AfterUpdateSize) end
	-- the talents' tab (the book hidden): the game's width back
	if type(window.SetTab) == "function" then hooksecurefunc(window, "SetTab", AfterSetTab) end
	if book:IsShown() then
		gameWidth = window:GetWidth()
		Narrow()
	end
end


--[[ Skill-line tabs ]]--

-- One row of separate boxes (Kit.TabBox, Kit.TAB_SIZE: an icon tab is 44 wide, 32 high, the tab
-- system lays them 1 apart, so two boxes keep a small gap), centred on the tab; our copy of the
-- icon in it (the game's is masked, set again on a pooled tab's Init, which then calls
-- SetTabSelected: our copy follows there). A spec's skill line (its icon the talent tree's)
-- shows our painted spec icon instead, whole, as the talents window (Kit.SpecIcon); the General
-- tab, whose icon the game takes from the class skill line (C_SpellBook.GetClassSkillLineInfo,
-- Camelot's SpellBookSingleSkillLineCategoryMixin), our painted class icon (F.ClassIcon).
local function ClassTabIcon(texture)
	if type(texture) ~= "number" or F.IsSecret(texture) then return end
	local book = C_SpellBook
	local ok, info = pcall(book and book.GetClassSkillLineInfo)
	if not (ok and type(info) == "table" and info.iconID == texture) then return end
	local _, class = UnitClass("player")
	return F.ClassIcon(class)
end

local function PaintTab(tab)
	local box = parts[tab]
	if not box then return end
	local texture = tab.Icon:GetTexture()
	local spec = box.icon and (Kit.SpecIcon(texture) or ClassTabIcon(texture))
	if spec then
		box.icon:SetTexture(spec)
		box.icon:SetTexCoord(0, 1, 0, 1)
		box.icon:SetDesaturated(false)
	else
		Kit.CopyIcon(box.icon, tab.Icon)
	end
	-- (unselected while our training page shows over the book: Blizzard/Training/Tab.lua)
	local training = F.Training and F.Training.IsOpen and F.Training.IsOpen()
	Kit.PaintTabBox(box, not training and type(tab.IsSelected) == "function" and tab:IsSelected())
end

local function RepaintTabs()
	local system = book and book.CategoryTabSystem
	if not (IsFrame(system) and type(system.tabs) == "table") then return end
	for _, tab in ipairs(system.tabs) do PaintTab(tab) end
end

local function DressTab(tab)
	if not IsFrame(tab) or parts[tab] then return end
	local icon = tab.Icon
	if not IsFrame(icon) then return end
	Fade(tab.SquareBackground)
	Fade(tab.SquareBackgroundActive)
	Fade(tab.SquareBackgroundActiveGlow)
	Fade(icon)
	-- (a selected tab is disabled: no hover)
	parts[tab] = Kit.TabBox(tab, nil, nil, 0, 0, true)
	if type(tab.SetTabSelected) == "function" then hooksecurefunc(tab, "SetTabSelected", PaintTab) end
	PaintTab(tab)
end

local function DressTabs(system)
	if type(system.tabs) ~= "table" then return end
	for _, tab in ipairs(system.tabs) do
		if not parts[tab] then F.Call(DressTab, tab) end
	end
end


--[[ Search box and settings ]]--


local function DressSearch(box)
	Kit.SearchBox(box, ROW_H)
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

-- the game's hover art (the smoky backplate behind the name, the icon's glow): its hover, press
-- and leave set their alpha again, so after each of them they go back to 0
local function Quiet(item)
	Fade(item.Backplate, true)
	local button = item.Button
	if IsFrame(button) then Fade(button.IconHighlight, true) end
end

-- Our hover look for the whole spell, icon and text: a soft gold band with a faint gold rim (and
-- the icon box's strong rim). Only the icon (Button) takes the mouse in the game (the spell's
-- frame has no mouse scripts), so this set is drawn twice on the button: in its HIGHLIGHT layer
-- (shown by the game while the mouse is on the icon), and as hidden OVERLAY textures that our
-- text frame (TextHover) shows while the mouse is on the text. It spans the whole spell: from our
-- icon box's edge to the spell's right. Returns the band's top/bottom offset from the middle.
local function HoverBand(item, button, icon, layer, sublevel, hidden)
	local r, g, b = T.RGBA("rimStrong")
	local band = button:CreateTexture(nil, layer, nil, sublevel)
	band:SetColorTexture(1, 1, 1, 1)
	band:SetGradient("HORIZONTAL", CreateColor(r, g, b, 0.14), CreateColor(r, g, b, 0.03))
	-- (the button sits at the spell's LEFT: its centre on the spell's middle)
	local half = ICON_SIZE / 2 + Kit.OUTSET + BAND_PAD
	band:SetPoint("TOPLEFT", item, "LEFT", BOX_LEFT - BAND_PAD, half)
	band:SetPoint("BOTTOMRIGHT", item, "RIGHT", 0, -half)
	local rim = Sliced(button, "rim", layer, sublevel + 1)
	rim:SetVertexColor(r, g, b, 0.35)
	rim:SetAllPoints(band)
	if not hidden then return end
	local iconRim = Kit.Around(Sliced(button, "rim", layer, sublevel + 1, "rimStrong"), icon)
	local set = {band, rim, iconRim}
	for _, texture in ipairs(set) do texture:Hide() end
	return set
end

-- The text's hover: the game gives the spell's name and subtext no mouse, so a frame of ours
-- (a child of the spell's frame, from the icon button's right to the spell's right, as high as
-- the band) shows our band and the spell's tooltip, and picks the spell up on a drag (to the
-- action bars). Clicks on it do nothing (casting stays on the icon). The pool reuses the spell's
-- frame: what it shows is read from it when the mouse comes, never kept. Built from
-- C_SpellBook / GameTooltip:SetSpellBookItem, not the game's OnIconEnter (that one writes the
-- action bars' highlight globals: from here, tainted).
local function SpellOf(item)
	local slot, bank = item.slotIndex, item.spellBank
	if type(slot) == "number" and bank ~= nil and not item.isFiller then return slot, bank end
end

local function TextEnter(frame)
	local set = parts[frame]
	if set then for _, texture in ipairs(set) do texture:Show() end end
	local slot, bank = SpellOf(frame:GetParent())
	if not slot then return end
	GameTooltip:SetOwner(frame, "ANCHOR_RIGHT")
	GameTooltip:SetSpellBookItem(slot, bank)
	GameTooltip:Show()
end

local function TextLeave(frame)
	local set = parts[frame]
	if set then for _, texture in ipairs(set) do texture:Hide() end end
	if GameTooltip:IsOwned(frame) then GameTooltip:Hide() end
end

local function TextDrag(frame)
	local slot, bank = SpellOf(frame:GetParent())
	if slot and C_SpellBook and C_SpellBook.PickupSpellBookItem then
		C_SpellBook.PickupSpellBookItem(slot, bank)
	end
end

local function TextHover(item, button, set)
	local half = ICON_SIZE / 2 + Kit.OUTSET + BAND_PAD
	local frame = CreateFrame("Frame", nil, item)
	-- (only right of the icon button: the icon keeps its mouse)
	frame:SetPoint("TOPLEFT", button, "RIGHT", Kit.OUTSET, half)
	frame:SetPoint("BOTTOMRIGHT", item, "RIGHT", 0, -half)
	frame:EnableMouse(true)
	frame:RegisterForDrag("LeftButton")
	frame:SetScript("OnEnter", function(self) F.Call(TextEnter, self) end)
	frame:SetScript("OnLeave", function(self) F.Call(TextLeave, self) end)
	frame:SetScript("OnDragStart", function(self) F.Call(TextDrag, self) end)
	frame:SetScript("OnHide", function(self) F.Call(TextLeave, self) end)
	parts[frame] = set
end

local function DressItem(item)
	local button = item.Button
	local icon = IsFrame(button) and button.Icon
	if not IsFrame(icon) then return end
	-- the game's frame art and glows
	Fade(button.Border)
	Fade(button.BorderShadow)
	Fade(button.BorderSheen, true)
	Fade(button.TrainableShadow)
	Fade(button.TrainableBackplate)
	Quiet(item)
	for _, method in ipairs({"OnIconEnter", "OnIconLeave", "OnIconMouseDown", "OnIconMouseUp"}) do
		if type(item[method]) == "function" then hooksecurefunc(item, method, Quiet) end
	end
	HoverBand(item, button, icon, "HIGHLIGHT", -8)
	TextHover(item, button, HoverBand(item, button, icon, "OVERLAY", 6, true))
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
	if Kit.MustWait(window) then -- (only a protected window waits out combat: Kit.MustWait)
		F:RegisterEventOnce("PLAYER_REGEN_ENABLED", function() F.Call(Setup) end)
		return
	end
	dressed = true

	-- (each part on its own: one that fails leaves the others dressed)
	F.Call(Kit.Body, window, TITLE_H)
	F.Call(Kit.FadePortraitFrame, window)
	F.Call(DressMedallion)
	F.Call(PaintMedallion)
	F.Call(Kit.Title, window, {text = _G.PlayerSpellsFrameTitleText})
	F.Call(DressTitleButtons)
	F.Call(DressBook)
	F.Call(Reshape)

	local tabs = book.CategoryTabSystem
	if IsFrame(tabs) then
		F.Call(DressTabs, tabs)
		if type(tabs.AddTab) == "function" then hooksecurefunc(tabs, "AddTab", DressTabs) end
	end
	-- our "what to train" tab and page (Blizzard/Training/Tab.lua), on our card
	if F.Training and F.Training.Attach then F.Call(F.Training.Attach, book, parts[book], RepaintTabs) end

	F.Call(DressSearch, book.SearchBox)
	F.Call(DressSettings, book.SettingsDropdown, book.SearchBox)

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
