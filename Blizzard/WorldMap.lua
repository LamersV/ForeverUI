--[[
	ForeverUI - WorldMap: the world map window in our window look (see Blizzard/Core.lua for the rules)

	One window: dark body, thin gold rim, soft gold lines, the theme's fonts and boxes, and one
	row of controls under the title (breadcrumb, the game's filter, the quest log's search,
	count and settings) on a single baseline, in the sizes of Widgets/ and Map/MapZoom.lua.

	What this client's code does (Blizzard_WorldMap, Blizzard_FrameXML/Mainline/NavigationBar,
	Blizzard_UIPanels_Game/Mainline/QuestMapFrame + Camelot overrides, build 1.60.1.70938),
	in pixels from the window's top left:
	  * title bar 0..25: the close button (28 x 28 at TOPRIGHT 0, +3, Camelot) and the
	    maximize/minimize frame (28 x 28 left of it) end at 25; QuestMapFrame starts at 25
	    (AttachQuestLog: TOPRIGHT -3, -25); the title text is the game's TitleContainer
	  * the map's view (ScrollContainer) starts at 67 (TITLE_CANVAS_SPACER_FRAME_HEIGHT), its
	    left edge at 2 (TitleCanvasSpacerFrame TOPLEFT 2, 0), its right edge 3 (or 3 + 333 with
	    the quest log) from the window's right
	  * the breadcrumb (map.NavBar, NavBarTemplate): TOPLEFT at the spacer +64,-25 windowed and
	    +8,-25 maximized (WorldMapMixin:Minimize / :Maximize, the only places that move it; both
	    call SynchronizeDisplayState right after), BOTTOMRIGHT at the spacer's -50, +9 (so its
	    bottom is at 58). Buttons (NavButtonTemplate, 30 high, centred on the bar) laid out by
	    NavBar_CheckLength (global, after every add, reset and click); the home button's width
	    is fixed by its OnLoad from the text "HOME" and never redone, so a longer WORLD
	    ("Mundo") was cut ("Mun...")
	  * the game's filter dropdown (Camelot WorldMapTrackingOptionsButtonTemplate, 32 x 32,
	    its red reset badge on its top right): LEFT at the breadcrumb's RIGHT +10, -2
	    (Camelot AdjustOverlayFrames)
	  * quest log (QuestMapFrame, 330 wide): the list (QuestScrollFrame) starts at 54; its
	    search box (20 high, width set to 200 on every update by QuestLogQuests_ShowQuestCount)
	    BOTTOMLEFT at the list's TOPLEFT +6,+7 (XML only; the gamepad setup alone moves it),
	    the count (QuestLogCount, 100 x 20) right of it, the settings cog (15 x 16) TOPRIGHT at
	    the list's TOPRIGHT +19,+25 (XML only): the row sat at 27..47, 2 px under the title
	  * quest headers: QuestLogHeaderTemplate (ListHeaderVisualTemplate) from
	    QuestScrollFrame.headerFramePool, set up in QuestLogQuests_Update; the title colour is
	    set by ListHeaderMixin on enter/leave; the +/- is CollapseButton.Icon (atlas per state)
	  * quest log toggle (map.SidePanelToggle, 32 x 32 at the view's BOTTOMRIGHT -2, +1)
	  * the log's side tabs (QuestMapFrame.TabButtons: QuestsTab, EventsTab, MapLegendTab,
	    LargeSideTabButtonTemplate, 55 high, 3 apart): QuestsTab TOPLEFT at the log's TOPRIGHT
	    +3, -28 (Camelot), so at the window's right edge, 53 down; SetChecked (SetDisplayMode)
	    swaps the icon's atlas and shows SelectedTexture. Events / map legend may be hidden

	What is drawn (textures and frames of ours; every game texture named here goes to alpha 0,
	or vertex alpha 0 where the game animates its alpha, and keeps its place):
	  * body: shadow, dark gradient behind the map, the gold rim over its edges, a soft line
	    under the title bar (at 25) and one between the map and the quest log
	  * title: the game's FontString in our title font and colour
	  * medallion: our rounded square in the top left corner (Kit.MedallionArt) with our painted
	    map, on a frame of ours over the border (the game's portrait faded with the border's art)
	  * close, maximize, minimize: Widgets/Window.lua's close button (ghost box 22, icon 14,
	    5 from the right edge; maximize/restore glyphs drawn with 1-pixel lines), on the
	    game's buttons (their click areas stay the game's 28 x 28)
	  * breadcrumb: each crumb a theme box (22 high), gold text, chevrons between crumbs, the
	    zone menu arrow as our chevron behind a soft divider; the current map in the
	    "selected" look (cyan tint, white text); hover and press states; the home crumb wide
	    enough for its text
	  * the game's filter: a rail-wide box (Map/MapZoom.lua's size) on the rail's column and
	    on the row's baseline, our chevron; its reset badge a small cyan dot with an x
	  * quest log: search box in our control box (focus in the accent), our magnifier and
	    fonts; the count as plain text in our small font; the cog as a ghost icon button; the
	    list's painted background and frame go; headers as calm cards (gold title in our
	    heading font, our + and -), brighter under the mouse; each quest's button as our
	    map's quest pin (Kit.QuestBadge, as the tracker's), its track box ours with our check,
	    the game's yellow glow given way to our gold hover band over the whole quest (the
	    tracker's), titles and objectives in our font; our scroll bar
	  * quest log toggle: a rail button (same size and margin as the rail), chevron
	    pointing where the log goes, a tooltip
	  * the log's side tabs: bookmarks on our body's right edge (Blizzard/Window.lua's
	    Kit.SideTabBox, as the character window's), our painted icon; the art goes

	Moved (all non-protected children of WorldMapFrame / QuestMapFrame, nothing in them is
	protected or anchored by protected frames; checked again before each move in combat):
	  * the breadcrumb's TOPLEFT right of the medallion (NAV_X of the spacer, y -22 so that its
	    centre, with the game's own bottom at 58, is the row's centre 40). Done after every
	    SynchronizeDisplayState (the game re-sets that point in Minimize / Maximize just before
	    calling it), on every opening and at setup. Only that point: its BOTTOMRIGHT, size
	    rules and buttons stay the game's (NavBar_CheckLength reads the new width at its next
	    layout). In gamepad mode x is 14 more: the game's previous-area icon (22 px) sits right of
	    the first crumb's left edge (UpdateNavBarGamepadIconAnchors) and must stay inside
	  * the home crumb's width, once, when its text does not fit (the game never sets it
	    again; NavBar_CheckLength reads widths, it does not set this one)
	  * the search box and the cog 3 px down (same points, same parents, other offsets), once
	    at setup, only while they still have the XML's single point (not in gamepad mode)
	  * the help button (BorderFrame.Tutorial, "?", TOPLEFT 43, +19): shown in the windowed
	    mode unless a game rule turns it off, and by UninitializeGamepad without that check.
	    While shown its top goes up so its bottom stays in the title bar (it would sit over
	    the moved home crumb and take its clicks), and its left right of the medallion; same
	    point, other offsets. On its OnShow and after SynchronizeDisplayState
	Our boxes stay inside the game's click areas: the filter's on the rail's column while its
	right edge meets the button's (centred on the button in gamepad mode, where the game moves
	it 9 right), the toggle's clamped into its 32 px.
	Hooks: hooksecurefunc on the map's SynchronizeDisplayState and the border's SetBorder
	(the documented secure way: it replaces those methods on the game's frames with secure
	wrappers, the game's code running first and untainted), on the globals
	NavBar_CheckLength and QuestLogQuests_Update, and each log side tab's SetChecked;
	HookScript (OnShow, OnEnter/OnLeave, mouse down/up, edit focus) on the map, the help button and the dressed buttons. Beyond those
	wrappers nothing is written on the game's frames: our state lives in our own weak table
	(parts); no SetScript. Fonts: SetFont/SetFontObject on the game's font strings,
	Set*FontObject on the quest headers (looks only).
	Setup: the hooks go in first; each part is its own step, safe to run again; only a setup
	that ran whole sets WorldMap.dressed (read by Map/MapFrame.lua), else the next opening
	tries again (three times at most).
--]]

local _, F = ...
local T = F.Theme
local Kit = F.SkinKit
local Skin = T.Skin
local L = F.L

F.AddStrings({
	WM_QUESTLOG_SHOW = "Show the quest log",
	WM_QUESTLOG_HIDE = "Hide the quest log",
}, {
	WM_QUESTLOG_SHOW = "Mostrar o registro de missões",
	WM_QUESTLOG_HIDE = "Esconder o registro de missões",
})

local WorldMap = {}

-- The window's geometry on this client (see the header), from its top.
local TITLE_H = 25 -- the title bar: where the game's content starts
local CANVAS_TOP = 67 -- the map's view
local NAV_BOTTOM = CANVAS_TOP - 9 -- the breadcrumb's bottom (the game's)
local LIST_TOP = TITLE_H + 29 -- the quest list
local ROW_Y = -40 -- centre of the row under the title: midway between the title line and the list
local ROW_H = 22 -- its boxes
local NAV_TOP = 2 * ROW_Y + NAV_BOTTOM -- the breadcrumb's top, its centre on the row (-22)
local SEARCH_Y = ROW_Y - 10 + LIST_TOP -- the search box's bottom offset (20 high, centred: 4)
local COG_X = 17 -- the cog's right offset: its centre under the close button's icon
local COG_Y = ROW_Y + 8 + LIST_TOP -- its top offset (16 high, centred: 22)
-- the game's filter button: centre 24 left of the view's right edge (-50 + 10 + 32 / 2) and 2
-- under the breadcrumb's centre
local FILTER_X, FILTER_DROP = 24, 2
-- the quest log toggle: centre 18 left of and 17 above the view's bottom right corner, 32 px
local TOGGLE_X, TOGGLE_Y, TOGGLE_SIZE = 18, 17, 32
-- the breadcrumb's left offset in gamepad mode (room for the game's 22 px previous-area icon)
local NAV_GAMEPAD_X = 24
-- the breadcrumb's room from the window's left edge (the user found it glued to it at 0): clear
-- of the medallion in the corner (Kit.MEDALLION, 0..50 down: across the row)
local NAV_ROOM = 10
local NAV_X = Kit.MEDALLION + NAV_ROOM
local MEDAL_ICON = "Map/Media/Markers/map" -- our painted map in the medallion
-- the help button's top offset (XML: TOPLEFT 43, 19 of the border) and its least left offset:
-- right of the medallion
local TUTORIAL_Y = 19
local TUTORIAL_X = Kit.MEDALLION + 2
-- the title buttons: Widgets/Window.lua's close button
local TITLE_BUTTON, TITLE_ICON, TITLE_RIGHT = 22, 14, 5

-- The window glyphs, 1-pixel segments {x, y, width, height} from the bottom left of 12 x 12.
local MAXIMIZE = {{0, 0, 12, 1}, {0, 11, 12, 1}, {0, 10, 12, 1}, {0, 0, 1, 12}, {11, 0, 1, 12}}
local RESTORE = {
	{0, 0, 9, 1}, {0, 8, 9, 1}, {0, 0, 1, 9}, {8, 0, 1, 9}, -- the front window
	{3, 11, 9, 1}, {11, 3, 1, 9}, {3, 9, 1, 2}, {9, 3, 2, 1}, -- the one behind it
}

-- The quest headers: calm cards, brighter under the mouse.
local HEADER = {normal = {"surface", "edge"}, hover = {"raised", "rimSoft"}}

local map, border -- the game's
local back, front -- ours
local parts = setmetatable({}, {__mode = "k"}) -- a game frame -> what we drew on it, its mouse state

local IsFrame = Kit.IsFrame

-- Every texture region of frame (not of its children) to alpha 0, but keep.
local function FadeArt(frame, keep)
	if not (IsFrame(frame) and frame.GetRegions) then return end
	for _, region in ipairs({frame:GetRegions()}) do
		if region ~= keep and region:IsObjectType("Texture") then
			region:SetAlpha(0)
		end
	end
end

-- vertex: also its vertex alpha (for a texture whose alpha the game sets on hover)
local function Fade(texture, vertex)
	if IsFrame(texture) and texture:IsObjectType("Texture") then
		texture:SetAlpha(0)
		if vertex then texture:SetVertexColor(1, 1, 1, 0) end
	end
end

-- A game frame we may move now: not protected while in combat.
local function CanMove(frame)
	return IsFrame(frame) and not (InCombatLockdown() and frame:IsProtected())
end

local function Gamepad()
	local input = _G.InputUtil
	return input and input.IsGamepadUIEnabled and input.IsGamepadUIEnabled() and true or false
end

-- The rail's button size and margin (Map/MapZoom.lua), so what sits on its column lines up.
local function Rail()
	local zoom = F.Map and F.Map.MapZoom
	return (zoom and zoom.BUTTON) or 26, (zoom and zoom.MARGIN) or T.space.sm
end


--[[ Drawing on the game's frames (textures only, nothing written on the frame) ]]--

local Sliced = Kit.Sliced

-- Our box (rounded fill and rim, Theme/Skin.lua's art) on frame; the caller places box.fill.
local function Box(frame)
	local box = {fill = Sliced(frame, "fill", "BACKGROUND", 6), rim = Sliced(frame, "rim", "BORDER", 6)}
	box.rim:SetAllPoints(box.fill)
	return box
end

-- A box painted with a state of a style (Skin.styles or a table of the same shape).
local function Paint(box, style, state)
	local colors = style[state] or style.normal
	box.fill:SetVertexColor(T.RGBA(colors[1]))
	box.rim:SetVertexColor(T.RGBA(colors[2]))
end

local function Glyph(frame, file, size, layer)
	local icon = frame:CreateTexture(nil, layer or "OVERLAY")
	icon:SetTexture(T.Texture(file))
	icon:SetSize(size, size)
	return icon
end

-- the chevron art points down: turned to point left or right (texture corners UL, LL, UR, LR)
local PointChevron = Kit.PointChevron

-- Mouse state of a dressed frame, kept in parts; each part has its own paint(frame, part).
local function OnEnter(self)
	local part = parts[self]
	if not part then return end
	part.hover = true
	F.Call(part.paint, self, part)
	if part.tip then
		GameTooltip:SetOwner(self, "ANCHOR_LEFT")
		GameTooltip:SetText(part.tip, 1, 1, 1)
		GameTooltip:Show()
	end
end

local function OnLeave(self)
	local part = parts[self]
	if not part then return end
	part.hover, part.pressed = false, false
	F.Call(part.paint, self, part)
	if part.tip then GameTooltip:Hide() end
end

local function OnMouseDown(self, button)
	local part = parts[self]
	if part and button == "LeftButton" then
		part.pressed = true
		F.Call(part.paint, self, part)
	end
end

local function OnMouseUp(self)
	local part = parts[self]
	if part then
		part.pressed = false
		F.Call(part.paint, self, part)
	end
end

-- press: also the pressed state (only on buttons that already have mouse down/up scripts)
local function Track(frame, press)
	frame:HookScript("OnEnter", OnEnter)
	frame:HookScript("OnLeave", OnLeave)
	if press then
		frame:HookScript("OnMouseDown", OnMouseDown)
		frame:HookScript("OnMouseUp", OnMouseUp)
	end
end

local function ButtonState(part)
	return (part.pressed and "pressed") or (part.hover and "hover") or "normal"
end


--[[ Body and title ]]--

local function FadeBorder()
	-- the border's own art (InsetBorderTop, TopTileStreaks), not its Underlay: a dimming layer
	-- the game shows on purpose, not frame art
	FadeArt(border, border.Underlay)
	FadeArt(border.NineSlice)
	FadeArt(border.PortraitContainer) -- (our medallion instead: CreateSkin; its ring is the NineSlice's)
	-- the rock background: WorldMapMixin:SetupTitle moves it to the map frame itself
	-- (BorderFrame.Bg:SetParent(self)), where it would cover our gradient at the map's level
	Fade(border.Bg)
	FadeArt(map.MiniBorderFrame) -- (the classic map's windowed border, when the client has one)
end

local function FindTitle()
	local container = border.TitleContainer
	local text = (type(container) == "table" and container.TitleText) or border.TitleText or _G.WorldMapFrameTitleText
	if IsFrame(text) and text:IsObjectType("FontString") then return text end
end

local function StyleTitle()
	local text = FindTitle()
	if not text then return end
	local path, size, flags = T.font.Title:GetFont()
	if path then text:SetFont(path, size, flags or "") end
	text:SetTextColor(T.RGBA("title"))
	text:SetShadowColor(0, 0, 0, 0.9)
	text:SetShadowOffset(1, -1)
end

local function CreateSkin()
	if front then return end -- (kept only once whole: a half-made skin is made again)
	-- behind everything of the map: shadow and the dark gradient (the rim goes to the front)
	local behind = CreateFrame("Frame", nil, map)
	behind:SetAllPoints(map)
	behind:SetFrameLevel(map:GetFrameLevel())
	Skin.Window(behind)

	-- over the map's edges, where the game's border art was (strata and level of its border)
	local over = CreateFrame("Frame", nil, border)
	over:SetAllPoints(map)
	local level = border:GetFrameLevel() + 1
	if IsFrame(border.NineSlice) then level = math.max(level, border.NineSlice:GetFrameLevel()) end
	over:SetFrameLevel(level)
	behind.fuiRim:SetParent(over) -- (our own texture; its anchors still cover the map)

	-- the title bar's bottom, where the content starts (the same in both size modes)
	local line = Skin.Line(over, "rimSoft", false, "BORDER")
	line:SetPoint("TOPLEFT", over, "TOPLEFT", T.space.sm, -TITLE_H)
	line:SetPoint("TOPRIGHT", over, "TOPRIGHT", -T.space.sm, -TITLE_H)
	-- the window's medallion (Kit.MedallionArt: our rounded square in the corner) with our
	-- painted map, on a frame of ours over the border's (its portrait faded: FadeBorder), no mouse
	local holder = CreateFrame("Frame", nil, over)
	holder:SetSize(Kit.MEDALLION, Kit.MEDALLION)
	holder:SetPoint("TOPLEFT", map, "TOPLEFT", Kit.MEDAL_X, Kit.MEDAL_Y)
	holder:SetFrameLevel(level + 2)
	local _, _, icon = Kit.MedallionArt(holder, holder, holder, 0, 0)
	Kit.MedallionIcon(icon, MEDAL_ICON)
	back, front = behind, over
end

-- Close, maximize and minimize: Widgets/Window.lua's close button on the game's buttons.
local function PaintTitleButton(button, part)
	local disabled = not button:IsEnabled()
	Paint(part.box, Skin.styles.ghost, disabled and "disabled" or (part.hover and "hover" or "normal"))
	local color = disabled and "textDisabled" or (part.hover and "text" or "textMuted")
	for _, icon in ipairs(part.icons) do
		icon:SetVertexColor(T.RGBA(color))
	end
end

-- right: from the button's right edge to our box's; glyph: "close" or a list of segments
local function DressTitleButton(button, right, glyph)
	if not IsFrame(button) or parts[button] then return end
	FadeArt(button) -- normal, pushed, disabled and highlight art
	local part = {paint = PaintTitleButton, box = Box(button), icons = {}}
	part.box.fill:SetSize(TITLE_BUTTON, TITLE_BUTTON)
	-- (the button reaches 3 above the window: its centre is 11 down, the title's about 13)
	part.box.fill:SetPoint("RIGHT", button, "RIGHT", -right, -1)
	if glyph == "close" then
		local icon = Glyph(button, "close", TITLE_ICON)
		icon:SetPoint("CENTER", part.box.fill)
		part.icons[1] = icon
	else
		for _, segment in ipairs(glyph) do
			local line = button:CreateTexture(nil, "OVERLAY")
			line:SetColorTexture(1, 1, 1, 1)
			line:SetSize(segment[3], segment[4])
			line:SetPoint("BOTTOMLEFT", part.box.fill, "CENTER", segment[1] - 6, segment[2] - 6)
			part.icons[#part.icons + 1] = line
		end
	end
	parts[button] = part
	Track(button)
	PaintTitleButton(button, part)
end

local function DressTitleButtons()
	DressTitleButton(border.CloseButton or _G.WorldMapFrameCloseButton, TITLE_RIGHT, "close")
	local sizer = border.MaximizeMinimizeFrame
	if type(sizer) == "table" then
		-- (the frame sits 1 left of the close button: our boxes 2 apart)
		DressTitleButton(sizer.MaximizeButton, 0, MAXIMIZE)
		DressTitleButton(sizer.MinimizeButton, 0, RESTORE)
	end
end


--[[ Breadcrumb ]]--

-- Each crumb's box inside its button: the next crumb starts where the art's arrow was
-- (home: 15 before its right edge, the overflow: 18, a crumb: its right edge), and a crumb's
-- text starts 20 in (home: 10). The gap between two boxes holds our chevron.
local CRUMB = {
	home = {left = 0, right = 17},
	nav = {left = 12, right = 2},
	overflow = {left = 0, right = 20},
}

local function PaintCrumb(button, part)
	local current = not button:IsEnabled() -- (the game disables the last crumb: the map shown)
	if current then
		Paint(part.box, Skin.styles.selected, "normal")
	else
		Paint(part.box, Skin.styles.button, ButtonState(part))
	end
	if part.text then
		part.text:SetTextColor(T.RGBA(current and "text" or (part.hover and "gold" or "title")))
	end
end

local function PaintArrow(_, part)
	part.glyph:SetVertexColor(T.RGBA(part.hover and "text" or "textMuted"))
end

-- The zone menu's arrow on a crumb: our chevron behind a soft divider (it hides with the arrow).
local function DressArrow(arrow)
	if not IsFrame(arrow) or parts[arrow] then return end
	Fade(arrow.Art)
	Fade(arrow.NormalTexture, true) -- (its scripts set these to alpha 1 on hover)
	Fade(arrow.PushedTexture, true)
	Fade(arrow:GetHighlightTexture())
	local part = {paint = PaintArrow}
	part.glyph = Glyph(arrow, "chevron", 10)
	part.glyph:SetPoint("CENTER", arrow, "CENTER", 0, 0)
	local divider = Skin.Line(arrow, "rimSoft", true, "OVERLAY")
	divider:SetPoint("LEFT", arrow, "LEFT", 1, 0)
	divider:SetHeight(ROW_H - 10)
	parts[arrow] = part
	Track(arrow)
	PaintArrow(arrow, part)
end

local function DressCrumb(button, kind)
	FadeArt(button) -- the art, its arrows, the selected glow, home's shadow
	local geometry = CRUMB[kind]
	local part = {paint = PaintCrumb, box = Box(button)}
	part.box.fill:SetPoint("LEFT", button, "LEFT", geometry.left, 0)
	part.box.fill:SetPoint("RIGHT", button, "RIGHT", -geometry.right, 0)
	part.box.fill:SetHeight(ROW_H)
	if kind == "overflow" then
		part.text = button:CreateFontString(nil, "OVERLAY")
		part.text:SetFontObject(T.font.Body)
		part.text:SetText("...")
		part.text:SetPoint("CENTER", part.box.fill, "CENTER", 0, 2)
	else
		part.text = button.text
	end
	if kind == "nav" then
		local chevron = Glyph(button, "chevron", 10)
		PointChevron(chevron, "right")
		chevron:SetPoint("CENTER", button, "LEFT", 5, 0)
		chevron:SetVertexColor(T.RGBA("textMuted"))
		DressArrow(button.MenuArrowButton)
	end
	parts[button] = part
	Track(button, true)
end

-- The home crumb wide enough for its text (its width came from the word HOME: see the header).
local homeFitted = false
local function FitHome(navBar)
	if homeFitted then return end
	local home = navBar.homeButton
	local text = IsFrame(home) and home.text
	if not (text and text.GetUnboundedStringWidth) then return end
	homeFitted = true
	-- (its text runs from 10 to 30 before the right edge)
	local need = math.ceil(text:GetUnboundedStringWidth()) + 10 + 30 + 2
	if need > home:GetWidth() and not (InCombatLockdown() and home:IsProtected()) then
		home:SetWidth(need)
	end
end

local function DressNav(navBar)
	FadeArt(navBar) -- the bar's background and inset border
	FadeArt(navBar.overlay) -- its top shine (a frame of its own, level 50)
	FitHome(navBar)
	local function Dress(button)
		if not IsFrame(button) then return end
		if not parts[button] then
			local kind = (button == navBar.homeButton and "home")
				or (button == navBar.overflowButton and "overflow") or "nav"
			DressCrumb(button, kind)
		end
		PaintCrumb(button, parts[button])
	end
	if type(navBar.navList) == "table" then
		for _, button in ipairs(navBar.navList) do Dress(button) end
	end
	Dress(navBar.overflowButton)
end

-- After the game laid the crumbs out (every add, reset and click; any nav bar of the game's).
local function OnNavLayout(navBar)
	if map and navBar == map.NavBar then F.Call(DressNav, navBar) end
end

--[[ The game's filter and the quest log toggle: on the rail's column ]]--

local function PaintRailButton(button, part)
	Paint(part.box, Skin.styles.button, ButtonState(part))
	part.glyph:SetVertexColor(T.RGBA(part.hover and "text" or "textMuted"))
end

local filterButton -- the game's filter, once dressed

-- Our box on the rail's column (the view's right edge - margin - half the rail) and on the
-- row; it stays inside the button's 32 px (its right edges meet). In gamepad mode the game
-- moves the button 9 right (InitializeGamepad): the box is then centred on it.
local function PlaceFilter()
	local part = filterButton and parts[filterButton]
	if not part then return end
	local size, margin = Rail()
	local x = Gamepad() and 0 or math.max(0, FILTER_X - margin - size / 2)
	part.box.fill:ClearAllPoints()
	part.box.fill:SetPoint("CENTER", filterButton, "CENTER", x, FILTER_DROP)
end

local function DressFilter(button)
	if not IsFrame(button) or parts[button] then return true end
	FadeArt(button) -- its arrow and highlight
	local size = Rail()
	local part = {paint = PaintRailButton, box = Box(button)}
	part.box.fill:SetSize(size, ROW_H)
	part.glyph = Glyph(button, "chevron", 12)
	part.glyph:SetPoint("CENTER", part.box.fill, "CENTER", 0, -1)
	-- the reset badge (shown by the game while a filter is off its default): a small cyan dot
	-- on our box's top right corner, inside the badge's own click area, clear of the chevron
	local reset = button.ResetButton
	if IsFrame(reset) then
		FadeArt(reset)
		local dot = Glyph(reset, "dot", 10, "ARTWORK")
		dot:SetPoint("CENTER", part.box.fill, "TOPRIGHT", -1, -1)
		dot:SetVertexColor(T.RGBA("accent"))
		local cross = Glyph(reset, "close", 7, "OVERLAY")
		cross:SetPoint("CENTER", dot)
		cross:SetVertexColor(T.RGBA("textOnAccent"))
	end
	parts[button] = part
	filterButton = button
	PlaceFilter()
	Track(button, true)
	PaintRailButton(button, part)
	return true
end

-- The game's help button ("?", TOPLEFT 43, +19 of the border, shown in the windowed mode
-- unless a game rule turns it off; UninitializeGamepad shows it without that check): when it
-- shows, its bottom is kept in the title bar, clear of the row and of the home crumb, and its
-- left right of the medallion.
local function ClearTutorial()
	local tutorial = border.Tutorial
	if not (CanMove(tutorial) and tutorial:IsShown() and tutorial:GetNumPoints() == 1) then return end
	local point, relative, _, x, y = tutorial:GetPoint(1)
	local height = F.Readable(tutorial:GetHeight())
	if point ~= "TOPLEFT" or relative ~= border or type(x) ~= "number" or type(y) ~= "number"
		or type(height) ~= "number" then return end
	local top = math.max(TUTORIAL_Y, math.ceil(height) - TITLE_H)
	local left = math.max(x, TUTORIAL_X)
	if math.abs(y - top) > 0.5 or math.abs(x - left) > 0.5 then
		tutorial:SetPoint("TOPLEFT", border, "TOPLEFT", left, top)
	end
end

local function OnTutorialShow()
	F.Call(ClearTutorial)
end

-- The breadcrumb's top left right of the medallion and on the row (see the header); in
-- gamepad mode room is kept on its left for the game's previous-area icon (22 px, right of
-- the first crumb's left edge). Then the filter's box and the help button.
local function Layout()
	local nav, spacer = map.NavBar, map.TitleCanvasSpacerFrame
	if CanMove(nav) and IsFrame(spacer) then
		nav:SetPoint("TOPLEFT", spacer, "TOPLEFT", Gamepad() and (NAV_X - NAV_ROOM + NAV_GAMEPAD_X) or NAV_X, NAV_TOP)
	end
	PlaceFilter()
	ClearTutorial()
end

-- direction: where the chevron points; tip: its tooltip
local function DressToggleButton(button, direction, tip)
	if not IsFrame(button) or parts[button] then return end
	FadeArt(button) -- its art and the corner shadow
	local size, margin = Rail()
	local part = {paint = PaintRailButton, box = Box(button), tip = tip}
	part.box.fill:SetSize(size, size)
	-- on the rail's column, as near its margin from the bottom as the button's 32 px allow
	-- (the box stays inside the button's click area)
	local room = (TOGGLE_SIZE - size) / 2
	local x = math.max(-room, math.min(room, TOGGLE_X - margin - size / 2))
	local y = math.max(-room, math.min(room, margin + size / 2 - TOGGLE_Y))
	part.box.fill:SetPoint("CENTER", button, "CENTER", x, y)
	part.glyph = Glyph(button, "chevron", 12)
	PointChevron(part.glyph, direction)
	part.glyph:SetPoint("CENTER", part.box.fill)
	parts[button] = part
	Track(button)
	PaintRailButton(button, part)
end

local function DressToggle(toggle)
	if not IsFrame(toggle) then return end
	-- (the log opens to the right of the map and closes back)
	DressToggleButton(toggle.OpenButton, "right", L.WM_QUESTLOG_SHOW)
	DressToggleButton(toggle.CloseButton, "left", L.WM_QUESTLOG_HIDE)
end


--[[ Quest log ]]--

-- (the game disables the box while the log is empty: QuestLogSearchBoxMixin:UpdateState)
local function PaintSearch(box, part)
	local focused = box:HasFocus()
	local state = (not box:IsEnabled() and "disabled") or (focused and "focus") or (part.hover and "hover") or "normal"
	Paint(part.box, Skin.styles.control, state)
	local glyph = (state == "disabled" and "textDisabled") or ((focused or box:GetText() ~= "") and "text") or "textMuted"
	part.glyph:SetVertexColor(T.RGBA(glyph))
end

local function RepaintSearch(box)
	local part = parts[box]
	if part then F.Call(PaintSearch, box, part) end
end

local function DressSearch(box)
	if not IsFrame(box) or parts[box] then return end
	Fade(box.Left)
	Fade(box.Right)
	Fade(box.Middle)
	Fade(box.searchIcon) -- (the game sets its vertex colour, never its alpha)
	local part = {paint = PaintSearch, box = Box(box)}
	part.box.fill:SetPoint("TOPLEFT", box, "TOPLEFT", 0, 1)
	part.box.fill:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", 0, -1)
	part.glyph = Glyph(box, "search", 10)
	part.glyph:SetPoint("LEFT", part.box.fill, "LEFT", 3, 0) -- (the text starts 16 in)
	if box.Instructions then
		box.Instructions:SetFontObject(T.font.Small)
		box.Instructions:SetTextColor(T.RGBA("textMuted"))
	end
	box:SetFontObject(T.font.SmallText)
	parts[box] = part
	Track(box)
	box:HookScript("OnEditFocusGained", RepaintSearch)
	box:HookScript("OnEditFocusLost", RepaintSearch)
	box:HookScript("OnTextChanged", RepaintSearch)
	PaintSearch(box, part)
end

local function PaintCog(_, part)
	Paint(part.box, Skin.styles.ghost, part.hover and "hover" or "normal")
	if part.icon then part.icon:SetVertexColor(T.RGBA(part.hover and "text" or "textMuted")) end
end

local function DressCog(button)
	if not IsFrame(button) or parts[button] then return end
	local part = {paint = PaintCog, icon = button.Icon}
	FadeArt(button, part.icon) -- (its highlight copy)
	if part.icon and part.icon.SetDesaturated then part.icon:SetDesaturated(true) end
	part.box = Box(button)
	part.box.fill:SetSize(ROW_H, ROW_H)
	part.box.fill:SetPoint("CENTER", button)
	parts[button] = part
	Track(button)
	PaintCog(button, part)
end

-- The search box and the cog onto the row (see the header): same points, other offsets.
local function MoveRow(list)
	if Gamepad() then return end
	local function Move(frame, point, relativePoint, x, y)
		if not CanMove(frame) or frame:GetNumPoints() ~= 1 then return end
		local current, relative = frame:GetPoint(1)
		if current == point and relative == list then
			frame:SetPoint(point, list, relativePoint, x, y)
		end
	end
	Move(list.SearchBox, "BOTTOMLEFT", "TOPLEFT", 6, SEARCH_Y)
	Move(list.SettingsDropdown, "TOPRIGHT", "TOPRIGHT", COG_X, COG_Y)
end

local function PaintHeader(header, part)
	Paint(part.box, HEADER, part.hover and "hover" or "normal")
	local title = header.ButtonText
	if title then title:SetTextColor(T.RGBA(part.hover and "gold" or "title")) end
	local collapse = header.CollapseButton
	if part.sign and IsFrame(collapse) then
		-- (the game sets their atlases again on every update: alpha 0 stays)
		Fade(collapse.Icon)
		Fade(collapse:GetHighlightTexture())
		part.sign:SetTexture(T.Texture(collapse.collapsed and "plus" or "minus"))
		part.sign:SetVertexColor(T.RGBA(part.hover and "text" or "textMuted"))
	end
end

local function DressHeader(header)
	Fade(header:GetNormalTexture())
	Fade(header:GetHighlightTexture())
	local part = {paint = PaintHeader, box = Box(header)}
	-- (headers sit 9 in: the box starts at 6, with the search box)
	part.box.fill:SetPoint("TOPLEFT", header, "TOPLEFT", -3, 0)
	part.box.fill:SetPoint("BOTTOMRIGHT", header, "BOTTOMRIGHT", 0, 0)
	-- our heading font in both states (the game's 15 px font came back on hover otherwise)
	header:SetNormalFontObject(T.font.Heading)
	header:SetHighlightFontObject(T.font.Heading)
	local collapse = header.CollapseButton
	if IsFrame(collapse) then
		part.sign = Glyph(collapse, "plus", 12)
		part.sign:SetPoint("CENTER", collapse)
	end
	parts[header] = part
	Track(header)
end

local function DressHeaders()
	local pool = QuestScrollFrame and QuestScrollFrame.headerFramePool
	if not (pool and pool.EnumerateActive) then return end
	for header in pool:EnumerateActive() do
		if IsFrame(header) then
			if not parts[header] then DressHeader(header) end
			PaintHeader(header, parts[header])
		end
	end
end

-- The quests in the list (QuestScrollFrame.titleFramePool: QuestLogTitleTemplate buttons, the
-- whole quest high; Checkbox (QuestLogTrackCheckboxTemplate: a square atlas, a highlight, the
-- CheckMark shown when tracked); HighlightTexture shown on enter / leave and for the quest
-- pointed at on the map; Text) and their objectives (objectiveFramePool: Dash, Text); their quest
-- buttons are POIButtonTemplates of QuestScrollFrame.Contents (style and selection set again by
-- the game: followed on each).
local QUEST_BADGE = 20 -- our badge on a quest's button (20 x 20)
local TRACK_BOX, TRACK_CHECK = 14, 11 -- our track box (the game's art: 14 x 14) and our check in it
local BAND_ALPHA, BAND_EDGE = 0.10, 0.7 -- the hover band (as the tracker's): its gold wash, its edge

-- the tracking box: its art faded, our box (gold rim under the mouse), our check in the accent
local function DressTrack(box)
	if not IsFrame(box) or parts[box] then return end
	local mark = box.CheckMark
	FadeArt(box, mark)
	local fill = Sliced(box, "fill", "BACKGROUND", -8, "control")
	fill:SetSize(TRACK_BOX, TRACK_BOX)
	fill:SetPoint("CENTER")
	Sliced(box, "rim", "BORDER", -8, "edge"):SetAllPoints(fill)
	Sliced(box, "rim", "HIGHLIGHT", 0, "rimStrong"):SetAllPoints(fill)
	if IsFrame(mark) and mark:IsObjectType("Texture") then
		mark:SetTexture(T.Texture("check"))
		mark:ClearAllPoints()
		mark:SetPoint("CENTER", fill)
		mark:SetSize(TRACK_CHECK, TRACK_CHECK)
		mark:SetVertexColor(T.RGBA("accent"))
	end
	parts[box] = true
end

-- A quest: the game's glow faded, our hover band over the whole quest (a gold wash fading to the
-- right and a gold edge, the tracker's) shown with the game's glow, our track box, our font.
local function DressQuestRow(button)
	if parts[button] then return end
	local r, g, b = T.RGBA("gold")
	local band = button:CreateTexture(nil, "BACKGROUND", nil, 2)
	band:SetColorTexture(1, 1, 1, 1)
	if band.SetGradient and CreateColor then
		band:SetGradient("HORIZONTAL", CreateColor(r, g, b, BAND_ALPHA), CreateColor(r, g, b, 0))
	else
		band:SetColorTexture(r, g, b, BAND_ALPHA / 2)
	end
	band:SetPoint("TOPLEFT", 2, -2)
	band:SetPoint("BOTTOMRIGHT", -2, 2)
	local edge = button:CreateTexture(nil, "ARTWORK", nil, 2)
	edge:SetColorTexture(r, g, b, BAND_EDGE)
	edge:SetWidth(2)
	edge:SetPoint("TOPLEFT", band, "TOPLEFT")
	edge:SetPoint("BOTTOMLEFT", band, "BOTTOMLEFT")
	local function Hover(shown)
		band:SetShown(shown)
		edge:SetShown(shown)
	end
	local glow = button.HighlightTexture
	if IsFrame(glow) then
		Fade(glow)
		Kit.FollowShown(glow, Hover)
		Hover(glow:IsShown())
	else
		Hover(false)
	end
	DressTrack(button.Checkbox)
	Kit.Font(button.Text, "Body", nil, true)
	parts[button] = {band = band, edge = edge}
end

local function OnBadgeStyle(button)
	F.Call(Kit.QuestBadge, button, QUEST_BADGE)
end

-- the quest buttons: our badges, again after each style or selection the game sets
local function DressBadges(contents)
	if not (IsFrame(contents) and contents.GetChildren) then return end
	for _, button in ipairs({contents:GetChildren()}) do
		if IsFrame(button) and type(button.GetStyle) == "function" then
			if not parts[button] then
				parts[button] = true
				for _, method in ipairs({"UpdateButtonStyle", "SetSelected"}) do
					if type(button[method]) == "function" then hooksecurefunc(button, method, OnBadgeStyle) end
				end
			end
			OnBadgeStyle(button)
		end
	end
end

local function DressQuestRows()
	local list = QuestScrollFrame
	if not IsFrame(list) then return end
	local titles, objectives = list.titleFramePool, list.objectiveFramePool
	if titles and titles.EnumerateActive then
		for button in titles:EnumerateActive() do
			if IsFrame(button) then F.Call(DressQuestRow, button) end
		end
	end
	if objectives and objectives.EnumerateActive then
		for line in objectives:EnumerateActive() do
			if IsFrame(line) and not parts[line] then
				parts[line] = true
				Kit.Font(line.Dash, "Body", nil, true)
				Kit.Font(line.Text, "Body", nil, true)
			end
		end
	end
	DressBadges(list.Contents)
end

-- After the game rebuilt the list (it also enables or disables the search box there).
local function OnQuestsUpdate()
	F.Call(DressHeaders)
	F.Call(DressQuestRows)
	if QuestScrollFrame then RepaintSearch(QuestScrollFrame.SearchBox) end
end

-- The log's side tabs (QuestsTab, EventsTab, MapLegendTab: LargeSideTabButtonTemplate, as the
-- character window's) as bookmarks on our body's right edge (Blizzard/Window.lua's
-- Kit.SideTabBox): the first tab's left is the map's right edge (QuestMapFrame at TOPRIGHT -3,
-- the tab at its TOPRIGHT +3, -28), so the bookmark starts there. SetChecked (by SetDisplayMode)
-- swaps the icon's atlas and shows SelectedTexture: our colour follows it. Our painted icon per
-- tab (keys of QuestMapFrame, Kit.SetTabIcon); a tab not listed keeps a copy of the game's.
local QUEST_TAB_EDGE = 0
local QUEST_TAB_ICONS = {QuestsTab = "map_quests", EventsTab = "map_events", MapLegendTab = "map_legend"}

local function PaintQuestTab(tab)
	local box = parts[tab]
	if not (Kit and box) then return end
	Kit.CopyIcon(box.icon, tab.Icon)
	Kit.PaintTabBox(box, IsFrame(tab.SelectedTexture) and tab.SelectedTexture:IsShown())
end

local function OnQuestTabChecked(tab)
	F.Call(PaintQuestTab, tab)
end

local function DressQuestTab(tab)
	if not (Kit and IsFrame(tab) and IsFrame(tab.Icon)) or parts[tab] then return end
	FadeArt(tab) -- (Background, Icon, SelectedTexture, HighlightTexture; before ours exist)
	Fade(tab.TabGlow, true) -- (its alpha is animated)
	parts[tab] = Kit.SideTabBox(tab, QUEST_TAB_EDGE, true)
	for key, name in pairs(QUEST_TAB_ICONS) do
		if QuestMapFrame[key] == tab then Kit.SetTabIcon(parts[tab], name) end
	end
	if type(tab.SetChecked) == "function" then hooksecurefunc(tab, "SetChecked", OnQuestTabChecked) end
	PaintQuestTab(tab)
end

local function DressQuestTabs(log)
	local tabs = log.TabButtons
	if type(tabs) ~= "table" then tabs = {log.QuestsTab, log.EventsTab, log.MapLegendTab} end
	for _, tab in pairs(tabs) do F.Call(DressQuestTab, tab) end
end

local deco -- ours, on the quest log
local function DressQuestLog()
	local list = QuestScrollFrame
	if not (IsFrame(QuestMapFrame) and IsFrame(list)) then return true end

	-- a soft line between the map and the log (on a frame of ours that shows with the log)
	if not deco then
		deco = CreateFrame("Frame", nil, QuestMapFrame)
		deco:SetAllPoints(QuestMapFrame)
		local line = Skin.Line(deco, "rimSoft", true, "BORDER")
		line:SetPoint("TOPRIGHT", deco, "TOPLEFT", -1, 0)
		line:SetPoint("BOTTOMRIGHT", deco, "BOTTOMLEFT", -1, 0)
	end

	-- the list on our body: its painted background and frame go (the bottom shadow, which
	-- shows that more is below, stays)
	Fade(list.Background)
	if IsFrame(list.BorderFrame) then
		Fade(list.BorderFrame.Border)
		Fade(list.BorderFrame.TopDetail)
	end

	DressSearch(list.SearchBox)
	FadeArt(_G.QuestLogCount) -- (its text is anchored to its right piece, which keeps its place)
	local count = _G.QuestLogQuestCount
	if IsFrame(count) and count:IsObjectType("FontString") then
		count:SetFontObject(T.font.Small) -- (the numbers carry the game's own colour codes)
	end
	DressCog(list.SettingsDropdown)
	MoveRow(list)
	F.Call(Kit.ScrollBar, list.ScrollBar)
	DressHeaders()
	F.Call(DressQuestRows)
	DressQuestTabs(QuestMapFrame)
	return true
end


--[[ Setup ]]--

-- Our look again over what the game may have just set (border layout, title font).
local function Refresh()
	FadeBorder()
	StyleTitle()
end

local function OnRedraw()
	F.Call(Refresh)
end

local function OnDisplayState()
	F.Call(Refresh)
	F.Call(Layout)
end

-- One step of the setup: true when it ran to its end (an error is reported, not raised).
local function Step(func, ...)
	return F.Call(function(...)
		func(...)
		return true
	end, ...) == true
end

local hooked = false
local attempts = 0
local Setup

-- The hooks first (once), so a setup that failed half way is tried again on the next opening.
local function Hook()
	if hooked then return end
	hooked = true
	map:HookScript("OnShow", function()
		if not WorldMap.dressed then Setup() end
		F.Call(Refresh)
		F.Call(Layout)
	end)
	if type(map.SynchronizeDisplayState) == "function" then
		hooksecurefunc(map, "SynchronizeDisplayState", OnDisplayState)
	end
	if type(border.SetBorder) == "function" then
		hooksecurefunc(border, "SetBorder", OnRedraw)
	end
	if IsFrame(border.Tutorial) then
		border.Tutorial:HookScript("OnShow", OnTutorialShow)
	end
	if type(_G.NavBar_CheckLength) == "function" then
		hooksecurefunc("NavBar_CheckLength", OnNavLayout)
	end
	if type(_G.QuestLogQuests_Update) == "function" then
		hooksecurefunc("QuestLogQuests_Update", OnQuestsUpdate)
	end
end

function Setup()
	if WorldMap.dressed or attempts >= 3 then return end
	map = WorldMapFrame
	border = map and map.BorderFrame
	-- not the frame we know (no BorderFrame): nothing is touched
	if not (IsFrame(map) and IsFrame(border)) then return end
	attempts = attempts + 1
	Hook()

	-- (each part on its own, and each safe to run again: one that fails leaves the others
	-- dressed, and only a setup that ran whole counts as done)
	local ok = Step(CreateSkin)
	ok = Step(Refresh) and ok
	ok = Step(DressTitleButtons) and ok
	if IsFrame(map.NavBar) then ok = Step(DressNav, map.NavBar) and ok end
	ok = Step(DressFilter, map.WorldMapTrackingOptionsButton) and ok
	ok = Step(DressToggle, map.SidePanelToggle) and ok
	ok = Step(DressQuestLog) and ok
	ok = Step(Layout) and ok
	-- (read by Map/MapFrame.lua: the title drag strip starts at the edge only on our frame)
	WorldMap.dressed = ok and back ~= nil
end

local function SafeSetup()
	F.Call(Setup)
end

function WorldMap.Apply()
	if WorldMapFrame then
		Setup()
	elseif EventUtil and EventUtil.ContinueOnAddOnLoaded then
		EventUtil.ContinueOnAddOnLoaded("Blizzard_WorldMap", SafeSetup)
	end
end

F.Skins:Register("worldmap", WorldMap)
