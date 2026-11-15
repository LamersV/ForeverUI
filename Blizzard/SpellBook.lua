--[[
	ForeverUI - SpellBook: the game's spellbook window ("Grimório") in our look (see Blizzard/Core.lua for the rules)

	One window like ours: dark body, thin gold rim, a soft line under the title bar, our close
	and maximize/minimize buttons; the parchment and the book's art go, the page title in our
	heading font and gold, spell names in the theme's text colour and subtexts muted, the
	spell icons in our boxes (as the action buttons), the skill-line tabs as our boxes with the
	selected one in cyan, the search box like our inputs, the page arrows as our buttons.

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
	line under the title bar, one under the tabs and one between the two pages (on frames of
	ours inside the book and inside View2, so they go with them); our boxes, glyphs and lines
	as textures on the game's buttons; hover in the HIGHLIGHT layer (the game shows it under
	the mouse). Every game texture named above goes to alpha 0 (vertex alpha 0 where the game
	sets its alpha); the spell icons are cropped and their mask taken off (square in our box).

	Taint: nothing written on the game's frames (our state lives in a weak table), no
	SetScript / HookScript, nothing shown, hidden, moved or sized of the game's; hooks are
	hooksecurefunc only (each tab's SetTabSelected, the tab system's AddTab, each spell's
	UpdateVisuals, the paging controls' UpdateControls, the search box globals) and one
	EventRegistry callback. The first pass waits for the end of combat.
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

-- The window's geometry on this client (see the header), from its top.
local TITLE_H = 25 -- the title bar
local TAB_LINE_Y = 66 -- under the tabs, from the book's top (tabs 26..58, the pages start at 95)
local TITLE_BUTTON, TITLE_ICON, TITLE_RIGHT = 22, 14, 5 -- Widgets/Window.lua's close button
local OUTSET = 2 -- our box past an icon (Blizzard/ActionBars.lua)
local CROP = 0.08
local PAGE_BUTTON = 24
local ROW_H = 22 -- the search box and the settings box
local SETTINGS_W = 20

-- The window glyphs, 1-pixel segments {x, y, width, height} from the bottom left of 12 x 12.
local MAXIMIZE = {{0, 0, 12, 1}, {0, 11, 12, 1}, {0, 10, 12, 1}, {0, 0, 1, 12}, {11, 0, 1, 12}}
local RESTORE = {
	{0, 0, 9, 1}, {0, 8, 9, 1}, {0, 0, 1, 9}, {8, 0, 1, 9},
	{3, 11, 9, 1}, {11, 3, 1, 9}, {3, 9, 1, 2}, {9, 3, 2, 1},
}

local window, book -- the game's
local parts = setmetatable({}, {__mode = "k"}) -- a game frame -> what we drew on it
local dressed = false


--[[ Pieces ]]--

local function IsFrame(value)
	return type(value) == "table" and type(value.GetObjectType) == "function"
		and not (value.IsForbidden and value:IsForbidden())
end

-- vertex: also its vertex alpha (for a texture whose alpha the game sets)
local function Fade(texture, vertex)
	if IsFrame(texture) and texture:IsObjectType("Texture") then
		texture:SetAlpha(0)
		if vertex then texture:SetVertexColor(1, 1, 1, 0) end
	end
end

-- Every texture region of frame (not of its children) to alpha 0.
local function FadeRegions(frame)
	if not (IsFrame(frame) and frame.GetRegions) then return end
	for _, region in ipairs({frame:GetRegions()}) do
		if region:IsObjectType("Texture") then region:SetAlpha(0) end
	end
end

local function Sliced(frame, file, layer, sublevel, color)
	local texture = frame:CreateTexture(nil, layer, nil, sublevel)
	texture:SetTexture(T.Texture(file))
	local margin = T.slice.box
	if texture.SetTextureSliceMargins then
		texture:SetTextureSliceMargins(margin, margin, margin, margin)
		if Enum.UITextureSliceMode then
			texture:SetTextureSliceMode(Enum.UITextureSliceMode.Stretched)
		end
	elseif file == "fill" then
		texture:SetColorTexture(1, 1, 1, 1) -- (no nine-slice on this client: square corners)
	end
	if color then texture:SetVertexColor(T.RGBA(color)) end
	return texture
end

-- texture over region, OUTSET past its edges
local function Around(texture, region)
	texture:SetPoint("TOPLEFT", region, "TOPLEFT", -OUTSET, OUTSET)
	texture:SetPoint("BOTTOMRIGHT", region, "BOTTOMRIGHT", OUTSET, -OUTSET)
	return texture
end

local function Glyph(frame, file, size, layer, sublevel, color)
	local icon = frame:CreateTexture(nil, layer or "OVERLAY", nil, sublevel)
	icon:SetTexture(T.Texture(file))
	icon:SetSize(size, size)
	if color then icon:SetVertexColor(T.RGBA(color)) end
	return icon
end

-- the chevron art points down: turned to point left or right (texture corners UL, LL, UR, LR)
local function PointChevron(icon, direction)
	if direction == "right" then
		icon:SetTexCoord(1, 0, 0, 0, 1, 1, 0, 1)
	elseif direction == "left" then
		icon:SetTexCoord(0, 1, 1, 1, 0, 0, 1, 0)
	end
end

local function Shadowed(text)
	text:SetShadowColor(0, 0, 0, 0.9)
	text:SetShadowOffset(1, -1)
end


--[[ Window: body, title, title buttons ]]--

local function DressBody()
	if parts[window] then return end
	local body = CreateFrame("Frame", nil, window)
	body:SetAllPoints(window)
	body:SetFrameLevel(window:GetFrameLevel())
	Skin.Window(body)
	local line = Skin.Line(body, "rimSoft", false, "BORDER")
	line:SetPoint("TOPLEFT", body, "TOPLEFT", T.space.sm, -TITLE_H)
	line:SetPoint("TOPRIGHT", body, "TOPRIGHT", -T.space.sm, -TITLE_H)
	parts[window] = body
end

-- The portrait frame's art (frames and textures; the game never sets their alpha).
local function FadeWindow()
	if IsFrame(window.NineSlice) then window.NineSlice:SetAlpha(0) end
	if IsFrame(window.PortraitContainer) then window.PortraitContainer:SetAlpha(0) end -- (our windows have none)
	Fade(window.Bg)
	Fade(window.TopTileStreaks)
end

local function StyleTitle()
	local container = window.TitleContainer
	local text = (type(container) == "table" and container.TitleText) or _G.PlayerSpellsFrameTitleText
	if not (IsFrame(text) and text:IsObjectType("FontString")) then return end
	local path, size, flags = T.font.Title:GetFont()
	if path then text:SetFont(path, size, flags or "") end
	text:SetTextColor(T.RGBA("title"))
	Shadowed(text)
end

-- glyph: "close" or a list of segments; drawn in color on layer (the HIGHLIGHT copy is brighter)
local function TitleGlyph(button, box, glyph, layer, sublevel, color)
	if glyph == "close" then
		local icon = Glyph(button, "close", TITLE_ICON, layer, sublevel, color)
		icon:SetPoint("CENTER", box)
		return
	end
	for _, segment in ipairs(glyph) do
		local line = button:CreateTexture(nil, layer, nil, sublevel)
		line:SetColorTexture(T.RGBA(color))
		line:SetSize(segment[3], segment[4])
		line:SetPoint("BOTTOMLEFT", box, "CENTER", segment[1] - 6, segment[2] - 6)
	end
end

-- Widgets/Window.lua's close button (a ghost box) on a game's title button: right is from
-- the button's right edge to our box's.
local function DressTitleButton(button, right, glyph)
	if not IsFrame(button) or parts[button] then return end
	FadeRegions(button) -- normal, pushed, disabled and highlight art
	local hover = Sliced(button, "fill", "HIGHLIGHT", 0, "hover")
	hover:SetSize(TITLE_BUTTON, TITLE_BUTTON)
	-- (the button reaches 3 above the window: its centre is 11 down, the title's about 13)
	hover:SetPoint("RIGHT", button, "RIGHT", -right, -1)
	TitleGlyph(button, hover, glyph, "OVERLAY", 0, "textMuted")
	TitleGlyph(button, hover, glyph, "HIGHLIGHT", 1, "text")
	parts[button] = hover
end

local function DressTitleButtons()
	DressTitleButton(window.CloseButton or _G.PlayerSpellsFrameCloseButton, TITLE_RIGHT, "close")
	local sizer = window.MaximizeMinimizeButton
	if type(sizer) == "table" then
		-- (the frame sits right against the close button, whose box starts 1 in: ours 4 apart)
		DressTitleButton(sizer.MaximizeButton, 3, MAXIMIZE)
		DressTitleButton(sizer.MinimizeButton, 3, RESTORE)
	end
end


--[[ The book: its art, our lines ]]--

local function DressBook()
	FadeRegions(book) -- TopBar, the parchment halves, the corner flipbook, the bookmark
	if parts[book] then return end
	-- under the tabs, on a frame of ours inside the book (it goes with it: not on the talents)
	local holder = CreateFrame("Frame", nil, book)
	holder:SetAllPoints(book)
	local line = Skin.Line(holder, "rimSoft", false, "BORDER")
	line:SetPoint("TOPLEFT", book, "TOPLEFT", T.space.sm, -TAB_LINE_Y)
	line:SetPoint("TOPRIGHT", book, "TOPRIGHT", -T.space.sm, -TAB_LINE_Y)
	parts[book] = holder
	-- between the two pages: inside View2 (hidden while the book is minimized)
	local paged = book.PagedSpellsFrame
	local view = IsFrame(paged) and paged.View2
	if IsFrame(view) then
		local spineHolder = CreateFrame("Frame", nil, view)
		spineHolder:SetAllPoints(view)
		local spine = Skin.Line(spineHolder, "line", true, "BORDER")
		spine:SetPoint("TOP", book, "TOP", 0, -TAB_LINE_Y - T.space.xl)
		spine:SetPoint("BOTTOM", book, "BOTTOM", 0, T.space.xxl)
	end
end


--[[ Skill-line tabs ]]--

local function PaintTab(tab)
	local rim = parts[tab]
	if not rim then return end
	local selected = type(tab.IsSelected) == "function" and tab:IsSelected()
	rim:SetVertexColor(T.RGBA(selected and "accent" or "rimSoft"))
end

local function DressTab(tab)
	if not IsFrame(tab) or parts[tab] then return end
	local icon = tab.Icon
	if not IsFrame(icon) then return end
	Fade(tab.SquareBackground)
	Fade(tab.SquareBackgroundActive)
	Fade(tab.SquareBackgroundActiveGlow)
	icon:SetTexCoord(CROP, 1 - CROP, CROP, 1 - CROP)
	Around(Sliced(tab, "fill", "BACKGROUND", -8, "control"), icon)
	parts[tab] = Around(Sliced(tab, "rim", "BORDER", -8), icon)
	Around(Sliced(tab, "rim", "HIGHLIGHT", 0, "rimStrong"), icon) -- (a selected tab is disabled: no hover)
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
	local border = header.Border
	Fade(border)
	local path = T.font.Heading:GetFont()
	local _, size, flags = text:GetFont()
	if path and type(size) == "number" and size > 0 then text:SetFont(path, size, flags or "") end
	text:SetTextColor(T.RGBA("title"))
	Shadowed(text)
	if IsFrame(border) then
		-- our line where the divider was, from the title's left edge (the divider starts 24 before it)
		local line = Skin.Line(header, "rimSoft", false, "ARTWORK")
		line:SetPoint("TOPLEFT", border, "LEFT", 24, 0)
		line:SetPoint("TOPRIGHT", border, "RIGHT", 0, 0)
	end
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
	-- the icon square in our box, as the action buttons
	icon:SetTexCoord(CROP, 1 - CROP, CROP, 1 - CROP)
	local mask = button.IconMask
	if IsFrame(mask) and icon.RemoveMaskTexture then icon:RemoveMaskTexture(mask) end
	Around(Sliced(button, "fill", "BACKGROUND", -8, "control"), icon)
	local rim = Around(Sliced(button, "rim", "BORDER", -8), icon)
	Around(Sliced(button, "rim", "HIGHLIGHT", 0, "rimStrong"), icon)
	-- texts: on a dark page now (the game only sets their alpha)
	for _, key in ipairs({"Name", "SubName", "RequiredLevel"}) do
		local text = item[key]
		if IsFrame(text) and text:IsObjectType("FontString") then
			text:SetTextColor(T.RGBA(key == "Name" and "text" or "textMuted"))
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
	PointChevron(glyph, direction)
	parts[button] = {fill = fill, rim = rim, glyph = glyph}
end

local function DressPaging(controls)
	if not IsFrame(controls) or parts[controls] then return end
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
	F.Call(DressBody)
	F.Call(FadeWindow)
	F.Call(StyleTitle)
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
