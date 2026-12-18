--[[
	ForeverUI - Window: the pieces every skin of a game window shares (see Blizzard/Core.lua for the rules)

	F.SkinKit holds the small helpers that dress one of the game's windows (PortraitFrameTemplate,
	DefaultPanelTemplate and their kin) in our look, so SpellBook.lua, Character.lua and Loot.lua
	draw the same body, title, title buttons, boxes, scroll bars and check boxes:

		Re-exported from the theme (the same functions; see those files):
		Kit.IsFrame (F.IsFrame); Kit.Slice, Kit.Sliced, Kit.Around, Kit.Glyph, Kit.IconBox,
		Kit.RowHover, Kit.OUTSET (Theme/Skin.lua); Kit.MedallionArt, Kit.MedallionIcon,
		Kit.MedallionMask, Kit.MedallionPicture, Kit.MedallionHolder, Kit.MEDAL_X / MEDAL_Y /
		MEDALLION / MEDAL_ICON (Theme/Medallion.lua); Kit.GradientFill, Kit.RoundFill,
		Kit.RoundFillOn / Off, Kit.PaintRoundFill, Kit.FillSpark, Kit.BAR_* / SPARK_* (Theme/Bars.lua)

		Kit.parts                       weak table: a game frame -> what we drew on it (never a field on it)
		Kit.Safe(fn)                    fn for a hook on a hot path: its errors reported, never thrown into the game's call
		Kit.Fade(region, vertex)        alpha 0 (vertex: also its vertex alpha, for one whose alpha the game sets)
		Kit.FadeRegions(frame, keep)    every texture region of frame (not of its children) to alpha 0, but keep
		Kit.PointChevron(icon, direction)                 the chevron turned "up", "left", "right" or back down
		Kit.Hold(region)                alpha 0, held there by a hook on its SetAlpha
		Kit.FadePool(pool)              the regions of a pool's frames (dividers) at alpha 0
		Kit.Shadowed(text), Kit.Font(text, font, color, keepSize)
		Kit.Body(window, titleH, outside)   our window body on a frame of ours behind window, a line under the title
		                                (titleH nil: no line, a window without a title: the game's dialogs; outside: beside it, not a child)
		Kit.Under(frame, window)        a frame of ours (not window's child) put just under window: its strata, a level under
		Kit.FadePortraitFrame(window)   the portrait frame's art (NineSlice, portrait, Bg, TopTileStreaks)
		Kit.Title(window, opts)         the title in our font (opts.keepSize, opts.keepColor)
		Kit.CentredTitle(window, opts)  the game's title copied in our title font, centred over the whole window;
		                                returns our font string and its refresh
		Kit.TitleButton(button, right, glyph)   Widgets/Window.lua's close button look on a title button
		Kit.CollapseButton(button)      a list header's collapse button as our +/- glyph (Skin.HoverGlyph)
		Kit.ListHeader(header, ruleY)   a list's section header: gold wash on hover, soft gold rule
		Kit.GlassBox(owner, dx, dy, region)   a HUD button's box (the glass at the buttons' opacity,
		                                rims); Kit.Glass(fill), Kit.PaintGlass() when the opacity changes
		Kit.SelectBox(owner, opts)      a selectable row / card: fill, cyan wash and rim when selected,
		                                hover; Kit.PaintSelect(refs, selected)
		Kit.HeadingFont(button)         our heading font on a button's normal and highlight states
		Kit.Window(window, titleH, opts)  the usual dress of a game window: body, faded portrait frame,
		                                title and close box (opts.portrait / opts.title false: left out)
		Kit.Medallion(frame, lift)      a portrait frame's portrait as our medallion (a gold-rimmed rounded
		                                square) in its corner; Kit.PaintMedallion(frame, name): our painted
		                                icon in it, or the portrait
		Kit.SideTabs(window, prefix, icons)   the window's bottom tabs (prefix .. 1..n, or a list) as a
		                                column of side bookmarks with our icons; returns paint(selectedID)
		Kit.PlaceSideTabs(window, list, size)   tabs placed in that column (out of combat, plain tabs only)
		Kit.FadeInset(inset)            an InsetFrameTemplate's art out of sight
		Kit.MoneyBox(inset, edge)       a money box (inset + ThinGoldEdgeTemplate) as our dark box
		Kit.InputBox(box)               an edit box's Left / Middle / Right art as our input box
		Kit.FollowShown(region, fn)     fn(shown) after each Show / Hide / SetShown of a game texture
		Kit.ModelBackdrop(scene, fade, hold)   our backdrop under a 3D model (the game's picture faded)
		Kit.ModelControls(control)      a model's zoom / rotate / reset buttons in our boxes and glyphs
		Kit.QuestBadge(button, size)    a quest button (POIButtonTemplate) as our map's quest pin
		Kit.Coins(amount)               copper as gold / silver / copper with the coin icons
		Kit.CoverRect(button, area, out)   a button's click area grown over a whole row (hit rect insets)
		Kit.LargeSideTab(tab, iconName, paint)   a large side tab (its art faded) as that bookmark
		Kit.SideTabBox(tab, edge, withIcon)   a side tab as a square bookmark on the window's right
		                                edge (the tab made as high: the column closes up)
		Kit.TabBox(tab, size, point, x, y, withIcon)   a tab's box, a square of size (default
		                                TAB_SIZE, under the game's pitch: a small gap between two);
		                                Kit.PaintTabBox(box, selected); Kit.CopyIcon(ours, gameIcon) cropped evenly
		Kit.SetTabIcon(box, name)       our painted tab icon (Media/Tabs/<name>.tga) on a tab box's icon,
		                                whole; box.custom then true: Kit.CopyIcon leaves that icon alone
		Kit.ButtonBox(button, fill, rim, size)   our raised box on a button (whole, or a square): fill, rim
		Kit.PanelButton(button, withBorder)      a UIPanelButtonTemplate button in our box
		Kit.ThreeSlice(button, fill)    a three-slice button (SharedButtonSmallTemplate kin: Left / Center /
		                                Right) in our box
		Kit.StyledButton(button, style) either of those in one of Skin.styles ("primary": the main
		                                action), greyed while the game disables it
		Kit.PageButton(button, direction, size)  a page arrow: our square box and chevron;
		                                Kit.PaintPageButton(button) greys both while disabled
		Kit.TopTab(tab, height)         a PanelTopTabButtonTemplate tab as our box (height: fixed and
		                                centred, the text kept on it); Kit.PaintTopTab(tab, selected)
		Kit.IconCell(button)            an icon cell (SelectorButtonTemplate) in our square box, cyan
		                                when selected, the bag's empty slot when it has no icon; call
		                                again after each update of its grid
		Kit.IconPicker(popup)           an IconSelectorPopupFrameTemplate (name, icon grid) in our look
		Kit.BodyUnder(body, frames)     our body under frames made at a fixed frame level
		Kit.FilterDropdown(button)      a WowStyle1FilterDropdown in our button box
		Kit.Dropdown(dropdown, arrowOnly)   a WowStyle1Dropdown (or arrow-only one) in our control box
		Kit.ItemButton(button)          an item button's icon in our box, its rim in the item's quality colour
		Kit.SLOT_ICONS, Kit.EmptySlotIcon(button, empty)   an empty paper doll slot's painted icon
		                                (Media/Slots) by slot id, over the game's empty-slot picture
		Kit.ClassMedallionIcon(class)   our painted class icon (F.ClassIcon) as a medallion icon's name
		Kit.PlayerSpellsMedallion(window)   the spellbook / talents window's medallion (one for both skins)
		Kit.TalentNode(button, opts), Kit.TalentNodes(frame, opts)   a square talent node in our box,
		                                the rim in its state's colour (opts.spendBoxAtlas: the rank's box faded)
		Kit.ScrollBar(bar)              a MinimalScrollBar in our look (as UI.SkinScrollBar, without
		                                writing fields or scripts on the game's bar)
		Kit.Check(button, opts)         a check box with our box, its check mark in the accent (a file
		                                mark: our check glyph; opts.keepMark: the game's kept)
		Kit.SearchBox(box, height, opts)   a search box in our box, repainted on focus and text
		                                (opts.keepFont, opts.flush)
		Kit.EachElement(scrollBox, fn)  fn(frame) for every frame the box shows, now and after each Update
		Kit.WhenLoaded(addon, fn)       fn now when addon is loaded, else when it loads
		Kit.OutOfCombat(fn)             fn now, or once combat ends
		Kit.SecureLayer(window, place)  secure buttons over a window of ours, never its children: on a
		                                holder on UIParent, each laid on its place's rect out of combat
		Kit.MustWait(frame)             true in combat for a protected window only: the skins' Setup
		                                waits out combat then; any other window is dressed at once
		Kit.Conceal(frame), Kit.Reveal(frame), Kit.IsConcealed(frame)   a game window that holds an NPC's
		                                session (its OnHide ends it) kept shown but invisible and deaf while
		                                our own window stands in for it; Reveal gives it back as it was
		Kit.StandIn(name, spec)         our own window in place of the game's _G[name]: taking it over when
		                                it shows, "Game window", taking it back, the NPC session kept
		                                (Kit.Conceal) or not; the one recipe of the own windows (see its code)
		Kit.OwnSideTabs(frame, specs, onSelect)   an own window's pages as side bookmarks (Kit.SideTabBox):
		                                tabs:Paint(key), tabs:SetCount(key, n); Kit.OwnSideTab(frame, spec) one

	Taint: as every skin, only looks; our textures are made on the game's frames but kept in Kit.parts;
	hooks are hooksecurefunc (the global SetItemButtonQuality, each scroll box's Update, a styled
	button's Enable / Disable / SetEnabled, an icon picker's Update, a centred title's window title
	setters) and HookScript (a search box's and a name box's focus and text scripts, a top tab's
	OnSizeChanged, an icon picker's OnShow). Nothing of ours is ever a region of a layout frame
	(ResizeLayoutFrame: its secure Layout reads each region's fields).
--]]

local _, F = ...
local T = F.Theme
local Skin = T.Skin

local Medal = T.Medallion

local Kit = {}
F.SkinKit = Kit

-- The theme's primitives (Theme/Skin.lua, Theme/Medallion.lua, Theme/Bars.lua), here too so a
-- skin reads everything it draws with from the Kit. One implementation: these are the same
-- functions, not copies.
Kit.IsFrame = F.IsFrame
Kit.Slice, Kit.Sliced, Kit.Around, Kit.Glyph = Skin.Slice, Skin.Sliced, Skin.Around, Skin.Glyph
Kit.IconBox, Kit.RowHover = Skin.IconBox, Skin.RowHover
Kit.OUTSET = Skin.OUTSET -- our box past an icon (Blizzard/ActionBars.lua)
Kit.MEDAL_X, Kit.MEDAL_Y, Kit.MEDALLION, Kit.MEDAL_ICON = Medal.X, Medal.Y, Medal.SIZE, Medal.ICON
Kit.MedallionArt, Kit.MedallionIcon = Medal.Art, Medal.Icon
Kit.MedallionMask, Kit.MedallionPicture = Medal.Mask, Medal.Picture
Kit.MedallionHolder = Medal.Holder

Kit.CROP = Skin.CROP
Kit.TITLE_RIGHT = 5 -- the close box from the close button's right edge (Camelot: 28 x 28 at TOPRIGHT 0, +3)
local TITLE_BUTTON, TITLE_ICON = 22, 14 -- Widgets/Window.lua's close button
local CHECK_SIZE = T.size.check
local THUMB_WIDTH = 4
local CHEVRON = 10 -- a dropdown's chevron
-- the side tabs' column: the first SIDE_TAB_TOP under the window's top right corner, each
-- SIDE_TAB_GAP under the one above
local SIDE_TAB_TOP, SIDE_TAB_GAP = -36, 2
Kit.SIDE_TAB_TOP, Kit.SIDE_TAB_GAP = SIDE_TAB_TOP, SIDE_TAB_GAP -- (our own windows' tabs; a game window's: Kit.PlaceSideTabs)

local parts = setmetatable({}, {__mode = "k"})
Kit.parts = parts
local items = setmetatable({}, {__mode = "k"}) -- item button -> our rim


--[[ Pieces ]]--

-- fn wrapped for a hook on a hot path of the game's (nameplates, cast bars, buttons): an error of
-- ours goes to the error window and never into the game's call that ran the hook (the rest of
-- its work, a plate's setup in combat, goes on). One wrapper per function, made once.
local safe = setmetatable({}, {__mode = "k"})
function Kit.Safe(fn)
	local wrapped = safe[fn]
	if not wrapped then
		wrapped = function(...) return F.Call(fn, ...) end
		safe[fn] = wrapped
	end
	return wrapped
end

local IsFrame = Kit.IsFrame
local Sliced, Glyph = Kit.Sliced, Kit.Glyph

function Kit.Fade(region, vertex)
	if not (IsFrame(region) and region.SetAlpha) then return end
	region:SetAlpha(0)
	if vertex and region:IsObjectType("Texture") then region:SetVertexColor(1, 1, 1, 0) end
end

-- (keep: one region left as it is: a layer the game shows on purpose, a mark of ours on it)
function Kit.FadeRegions(frame, keep)
	if not (IsFrame(frame) and frame.GetRegions) then return end
	for _, region in ipairs({frame:GetRegions()}) do
		if region ~= keep and region:IsObjectType("Texture") then region:SetAlpha(0) end
	end
end

-- the chevron art points down: turned to point up, left or right, or back down (texture
-- corners UL, LL, UR, LR)
function Kit.PointChevron(icon, direction)
	if direction == "up" then
		icon:SetTexCoord(0, 1, 1, 0)
	elseif direction == "right" then
		icon:SetTexCoord(1, 0, 0, 0, 1, 1, 0, 1)
	elseif direction == "left" then
		icon:SetTexCoord(0, 1, 1, 1, 0, 0, 1, 0)
	else
		icon:SetTexCoord(0, 1, 0, 1)
	end
end

-- A game region at alpha 0 for good: held there by a hook on its SetAlpha (for art the game
-- sets an alpha on again). True when the region could be held. (A secret alpha is never
-- compared: held at 0 too.)
local holding = setmetatable({}, {__mode = "k"})
local function HoldAtZero(region, alpha)
	if F.IsSecret(alpha) or alpha ~= 0 then region:SetAlpha(0) end
end
function Kit.Hold(region)
	if not (IsFrame(region) and region.SetAlpha) then return false end
	region:SetAlpha(0)
	if not holding[region] then
		holding[region] = true
		hooksecurefunc(region, "SetAlpha", HoldAtZero)
	end
	return true
end

-- the regions of every frame a pool has out (the game's segment dividers) at alpha 0
function Kit.FadePool(pool)
	if type(pool) ~= "table" or type(pool.EnumerateActive) ~= "function" then return end
	for frame in pool:EnumerateActive() do
		if type(frame) == "table" and frame.GetRegions then
			for _, region in ipairs({frame:GetRegions()}) do region:SetAlpha(0) end
		end
	end
end

function Kit.Shadowed(text)
	text:SetShadowColor(0, 0, 0, 0.9)
	text:SetShadowOffset(1, -1)
end

-- text in one of our fonts (T.font[font]), at its size or the game's; color: a token (optional)
function Kit.Font(text, font, color, keepSize)
	if not (IsFrame(text) and text:IsObjectType("FontString")) then return end
	local path, size, flags = T.font[font]:GetFont()
	if keepSize then
		local _, own = text:GetFont()
		if type(own) == "number" and own > 0 then size = own end
	end
	if path then text:SetFont(path, size, flags or "") end
	if color then text:SetTextColor(T.RGBA(color)) end
	return text
end


--[[ Window: body, title, title buttons ]]--

-- A frame of ours that is not window's child put just under it: window's strata, a level under
-- it; a window at level 0 has none under it: then the top of the strata below (the window's own
-- art and text always over ours). Again whenever the window may have moved in its strata (a
-- popup re-parented or raised as it opens).
local STRATA_BELOW = {DIALOG = "HIGH", FULLSCREEN = "DIALOG", FULLSCREEN_DIALOG = "FULLSCREEN",
	TOOLTIP = "FULLSCREEN_DIALOG", HIGH = "MEDIUM", MEDIUM = "LOW", LOW = "BACKGROUND"}
function Kit.Under(frame, window)
	local level = window:GetFrameLevel()
	if level > 0 then
		frame:SetFrameStrata(window:GetFrameStrata())
		frame:SetFrameLevel(level - 1)
	else
		frame:SetFrameStrata(STRATA_BELOW[window:GetFrameStrata()] or "BACKGROUND")
		frame:SetFrameLevel(9000)
	end
end

-- Our body (Theme/Skin.lua's window) on a frame of ours, a line titleH below the top (no
-- titleH: no line). outside: the frame is not a child of the window but beside it (same
-- parent, strata, a level under it, shown with it): a window that sizes itself from its
-- children (ResizeLayoutFrame: the Edit Mode's) would count ours too.
function Kit.Body(window, titleH, outside)
	if parts[window] then return parts[window] end
	local body
	if outside then
		body = CreateFrame("Frame", nil, window:GetParent() or UIParent)
		Kit.Under(body, window)
		body:SetShown(window:IsShown())
		window:HookScript("OnShow", function() body:Show() end)
		window:HookScript("OnHide", function() body:Hide() end)
	else
		body = CreateFrame("Frame", nil, window)
		body:SetFrameLevel(window:GetFrameLevel())
	end
	body:SetAllPoints(window)
	Skin.Window(body)
	if titleH then
		local line = Skin.Line(body, "rimSoft", false, "BORDER")
		line:SetPoint("TOPLEFT", body, "TOPLEFT", T.space.sm, -titleH)
		line:SetPoint("TOPRIGHT", body, "TOPRIGHT", -T.space.sm, -titleH)
	end
	parts[window] = body
	return body
end

-- The portrait frame's art (frames and textures; the game never sets their alpha).
function Kit.FadePortraitFrame(window)
	Kit.Fade(window.NineSlice)
	Kit.Fade(window.PortraitContainer) -- (our windows have none)
	Kit.Fade(window.Bg) -- (a texture, or a frame on the flat panels)
	Kit.Fade(window.TopTileStreaks)
end

function Kit.Title(window, opts)
	opts = opts or {}
	local container = window.TitleContainer
	local text = (type(container) == "table" and container.TitleText) or opts.text
	if not Kit.Font(text, "Title", not opts.keepColor and "title" or nil, opts.keepSize) then return end
	Kit.Shadowed(text)
end

-- The window's title centred over the whole window (the game's TitleContainer sits off centre on
-- some: the character window's) in our title font: a font string of ours, a copy of the game's
-- TitleContainer.TitleText (held out of sight: Kit.Hold, and its colour's alpha 0 when the colour
-- is copied: it showed again under ours), read again after each of the window's title setters
-- and whenever ours shows. Returns our font string and its refresh (call it when what it shows
-- may have changed), or nothing when the window has no such title.
--	opts.side       the text kept this far from both sides (the medallion, the close box)
--	opts.height     the title bar's height: the text centred on it
--	opts.parent     the frame our text is on (default: a frame of ours over the window and opts.above)
--	opts.above      frames of the window's our text stays over (pages covering it at a high level)
--	opts.keepColor  the game's colour copied (the character window: the player's name white, a
--	                tab's gold); default our title colour
--	opts.fallback   function(): the text while the game's is empty
--	opts.override   function(): a text shown in place of the game's, in our title colour, or nil
--	opts.hooks      the window's methods followed (default SetTitle, SetTitleColor, SetTitleFormatted)
local TITLE_HOOKS = {"SetTitle", "SetTitleColor", "SetTitleFormatted"}
function Kit.CentredTitle(window, opts)
	opts = opts or {}
	local container = window.TitleContainer
	local game = type(container) == "table" and container.TitleText
	if not (IsFrame(game) and game:IsObjectType("FontString")) then return end
	local height = opts.height or T.size.titleBar
	local parent = opts.parent
	if not parent then
		parent = CreateFrame("Frame", nil, window)
		parent:SetPoint("TOPLEFT", window, "TOPLEFT")
		parent:SetPoint("TOPRIGHT", window, "TOPRIGHT")
		parent:SetHeight(height)
		local top = window:GetFrameLevel()
		for _, frame in ipairs(opts.above or {}) do
			if IsFrame(frame) then top = math.max(top, frame:GetFrameLevel()) end
		end
		parent:SetFrameLevel(top + 10)
	end
	local title = parent:CreateFontString(nil, "OVERLAY")
	title:SetFontObject(T.font.Title)
	Kit.Shadowed(title)
	title:SetJustifyH("CENTER")
	title:SetWordWrap(false)
	local side = opts.side or 0
	title:SetPoint("LEFT", window, "TOPLEFT", side, -height / 2)
	title:SetPoint("RIGHT", window, "TOPRIGHT", -side, -height / 2)
	Kit.Hold(game)
	local function Refresh()
		local r, g, b
		if opts.keepColor then
			r, g, b = game:GetTextColor()
			game:SetTextColor(r, g, b, 0)
		end
		local text = opts.override and opts.override()
		if type(text) == "string" then
			title:SetText(text)
			title:SetTextColor(T.RGBA("title"))
			return
		end
		text = game:GetText()
		if (type(text) ~= "string" or text == "") and opts.fallback then text = opts.fallback() end
		title:SetText(type(text) == "string" and text or "")
		if r then
			title:SetTextColor(r, g, b, 1)
		else
			title:SetTextColor(T.RGBA("title"))
		end
	end
	local function RefreshCall() F.Call(Refresh) end
	for _, method in ipairs(opts.hooks or TITLE_HOOKS) do
		if type(window[method]) == "function" then hooksecurefunc(window, method, RefreshCall) end
	end
	parent:HookScript("OnShow", RefreshCall)
	Refresh()
	return title, RefreshCall
end

-- glyph: "close" or a list of 1-pixel segments {x, y, width, height} from the bottom left of
-- 12 x 12; drawn in color on layer (the HIGHLIGHT copy is brighter)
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

-- Widgets/Window.lua's close button (a ghost box) on a game's title button: right is from the
-- button's right edge to our box's.
function Kit.TitleButton(button, right, glyph)
	if not IsFrame(button) or parts[button] then return end
	Kit.FadeRegions(button) -- normal, pushed, disabled and highlight art
	local hover = Sliced(button, "fill", "HIGHLIGHT", 0, "hover")
	hover:SetSize(TITLE_BUTTON, TITLE_BUTTON)
	-- (the button reaches 3 above the window: its centre is 11 down, the title's about 13)
	hover:SetPoint("RIGHT", button, "RIGHT", -right, -1)
	TitleGlyph(button, hover, glyph, "OVERLAY", 0, "textMuted")
	TitleGlyph(button, hover, glyph, "HIGHLIGHT", 1, "text")
	parts[button] = hover
end

-- The usual dress of a game window (PortraitFrameTemplate and its kin), the same on every one: our
-- body with the line under the title (titleH down), the portrait frame's art faded, the title in
-- our font and our close box. Returns the body.
--	opts.portrait   false: the portrait frame's art left to the caller (a window that keeps its
--	                portrait container)
--	opts.title      false: the title left to the caller; a table: Kit.Title's opts
--	opts.close      the close button (default window.CloseButton)
function Kit.Window(window, titleH, opts)
	opts = opts or {}
	local body = Kit.Body(window, titleH)
	if opts.portrait ~= false then Kit.FadePortraitFrame(window) end
	if opts.title ~= false then Kit.Title(window, type(opts.title) == "table" and opts.title or nil) end
	Kit.TitleButton(opts.close or window.CloseButton, Kit.TITLE_RIGHT, "close")
	return body
end

-- The portrait (PortraitContainer.portrait: a texture of a frame at level 400) made smaller in
-- the corner, our dark plate under it and our gold rim over its edge (Kit.MedallionArt: frames
-- of ours one level under / lift (default 1) over the container; they take no mouse); the
-- game's round mask (CircleMask) taken off the portrait and ours put on (Kit.MedallionPicture);
-- our painted icon on the rim's frame, under the rim (Kit.PaintMedallion). The game never
-- anchors the portrait again (it only sets its texture: SetPortraitToUnit / ToAsset,
-- SetPortraitTexture) nor touches its mask.
function Kit.Medallion(frame, lift)
	local container = IsFrame(frame) and frame.PortraitContainer
	local portrait = IsFrame(container) and container.portrait
	if not (IsFrame(portrait) and portrait:IsObjectType("Texture")) or parts[container] then return end
	local level = container:GetFrameLevel()
	local under = CreateFrame("Frame", nil, frame)
	under:SetFrameLevel(math.max(0, level - 1))
	under:SetAllPoints(container)
	local over = CreateFrame("Frame", nil, frame)
	over:SetFrameLevel(level + (lift or 1))
	over:SetAllPoints(container)
	over:EnableMouse(false)
	local plate, _, icon = Kit.MedallionArt(under, over, frame)
	parts[container] = {under = under, icon = icon}
	Kit.MedallionPicture(container, portrait, plate, container.CircleMask)
end

-- Our painted icon (Media/Tabs/<name>.tga) in frame's medallion, the game's portrait faded; no
-- name: ours hidden, the portrait's alpha back to 1.
function Kit.PaintMedallion(frame, name)
	local container = IsFrame(frame) and frame.PortraitContainer
	local refs = IsFrame(container) and parts[container]
	local portrait = IsFrame(container) and container.portrait
	if type(refs) ~= "table" or not refs.icon or not IsFrame(portrait) then return end
	Kit.MedallionIcon(refs.icon, name, portrait)
end

-- The player spells window's medallion (PlayerSpellsFrame: the spellbook and the talents, one
-- window dressed by two skins, Blizzard/SpellBook.lua and Blizzard/Talents.lua): our medallion
-- on a frame of ours over its children (the book and the talents cover the window), taking no
-- mouse; its icon the book's painted one while the book shows, else the talents'. Made once,
-- whichever skin comes first, and followed by one hook on SetTab; called again, it only paints
-- (the spellbook does after each UpdateSize). parts[PortraitContainer] holds our icon (as
-- Kit.Medallion's).
local SPELLS_BOOK_ICON, SPELLS_TALENTS_ICON = "Media/Micro/micro_spellbook", "Media/Micro/micro_talents"
local spellsHooked = setmetatable({}, {__mode = "k"}) -- window -> true (its SetTab followed)

local function PaintPlayerSpellsMedallion(window)
	local book = window.SpellBookFrame
	Kit.PaintMedallion(window, (IsFrame(book) and book:IsShown()) and SPELLS_BOOK_ICON or SPELLS_TALENTS_ICON)
end

function Kit.PlayerSpellsMedallion(window)
	local container = IsFrame(window) and window.PortraitContainer
	if not IsFrame(container) then return end
	if not parts[container] then
		local holder, icon = Kit.MedallionHolder(window, {above = "children"})
		parts[holder] = icon
		parts[container] = {icon = icon}
	end
	if not spellsHooked[window] and type(window.SetTab) == "function" then
		spellsHooked[window] = true
		hooksecurefunc(window, "SetTab", function(self) F.Call(PaintPlayerSpellsMedallion, self) end)
	end
	PaintPlayerSpellsMedallion(window)
end


--[[ Boxes (Skin.IconBox, Skin.RowHover: re-exported above) ]]--

-- A button that is only part of its row (an item's icon beside its name and price) made to take
-- the mouse over the whole row: its click area (SetHitRectInsets: negative insets grow it) over
-- area's rect, out past it, as laid out now (area in its own scale, the button in its: the item
-- buttons the game scales). Nothing when either is not laid out yet; false then. Its tooltip,
-- clicks and drags stay the game's: they just answer on the whole row. Not for a protected button.
function Kit.CoverRect(button, area, out)
	if not (IsFrame(button) and IsFrame(area)) or button:IsProtected() then return false end
	out = out or 0
	local bl, br, bt, bb = button:GetLeft(), button:GetRight(), button:GetTop(), button:GetBottom()
	local al, ar, at, ab = area:GetLeft(), area:GetRight(), area:GetTop(), area:GetBottom()
	if not (bl and br and bt and bb and al and ar and at and ab) then return false end
	local bs, as = button:GetEffectiveScale(), area:GetEffectiveScale()
	if not (bs and bs > 0 and as and as > 0) then return false end
	local k = as / bs -- area's units in the button's
	local left, right = (al - out) * k, (ar + out) * k
	local top, bottom = (at + out) * k, (ab - out) * k
	button:SetHitRectInsets(math.min(0, left - bl), math.min(0, br - right), math.min(0, bt - top),
		math.min(0, bottom - bb))
	return true
end

-- An item quality's colour for our rim: poor and common (grey / white) get the soft gold rim
-- (a white rim shouted louder than the icon), the others their colour a little softened.
function Kit.PaintQualityRim(rim, r, g, b)
	if type(r) ~= "number" or (math.abs(r - g) < 0.05 and math.abs(g - b) < 0.05) then
		rim:SetVertexColor(T.RGBA("rimSoft"))
	else
		rim:SetVertexColor(r, g, b, 0.75)
	end
end

--[[ Tabs: a row or column of separate boxes, or a column of bookmarks on a window's side ]]--

Kit.TAB_SIZE = 40 -- a tab's box (a square), unless the caller gives one
Kit.TAB_INSET = 3 -- our copy of a tab's icon inside its box (the rim's 1.5 and a little air)
-- a side tab's bookmark: a square of SIDE_TAB_SIZE (narrower when the tab's click area ends
-- sooner), the icon filling it. The tab itself is made SIDE_TAB_SIZE high: the game chains a
-- column's tabs (each TOPLEFT on the one above's BOTTOMLEFT, 2 down), so the column closes up
-- and the bookmarks sit the game's 2 px apart, with no empty band above and below the icon
Kit.SIDE_TAB_SIZE = 44
Kit.SIDE_TAB_WIDTH, Kit.SIDE_TAB_HEIGHT = Kit.SIDE_TAB_SIZE, Kit.SIDE_TAB_SIZE
-- the selected bookmark: TAB_GROW further out, and TAB_TUCK in over the window's rim (1.5)
local TAB_GROW, TAB_TUCK = 2, 2
-- the right part of the box art (32 px, 8 px slice margins): its outer corners rounded, no rim
-- on its inner side (the window's rim is that side)
local OUTER_LEFT = 0.25

-- our fill, rim (over the tab's content, OVERLAY: a game icon left in the tab cannot hide it)
-- and the gold rim on hover (HIGHLIGHT), the rim and hover on the fill; outer: the right part
local function TabTextures(tab, outer)
	local fill = Sliced(tab, "fill", "BACKGROUND", -8, "control")
	local rim = Sliced(tab, "rim", "OVERLAY", 6, "rimSoft")
	local hover = Sliced(tab, "rim", "HIGHLIGHT", 0, "rimStrong")
	rim:SetAllPoints(fill)
	hover:SetAllPoints(fill)
	if outer then
		for _, texture in ipairs({fill, rim, hover}) do texture:SetTexCoord(OUTER_LEFT, 1, 0, 1) end
	end
	return {fill = fill, rim = rim}
end

local function TabIcon(tab, box, size)
	local icon = tab:CreateTexture(nil, "ARTWORK")
	icon:SetSize(size - 2 * Kit.TAB_INSET, size - 2 * Kit.TAB_INSET)
	box.icon = icon
	return icon
end

-- A tab's box (the tab itself stays the game's: its click area, size and place): our fill, rim
-- (soft gold, Kit.PaintTabBox: cyan when selected) and a gold rim on hover, a square of size
-- (default TAB_SIZE) at point (default CENTER: centred on the tab's click area) of the tab, x, y
-- from it. Smaller than the game's pitch, so two neighbours keep a small clear gap. withIcon:
-- our own icon in it, TAB_INSET in (filled by Kit.CopyIcon). Returns {fill, rim, icon}.
function Kit.TabBox(tab, size, point, x, y, withIcon)
	size = size or Kit.TAB_SIZE
	point = point or "CENTER"
	local box = TabTextures(tab)
	box.fill:SetSize(size, size)
	box.fill:SetPoint(point, tab, point, x or 0, y or 0)
	if withIcon then TabIcon(tab, box, size):SetPoint("CENTER", box.fill) end
	return box
end

-- A side tab (hanging right of a window) as a bookmark on the window: a box from the window's
-- edge (edge: its x from the tab's left) out, SIDE_TAB_WIDTH wide (less when the tab's click
-- area ends sooner) and SIDE_TAB_HEIGHT high, centred on the tab, which is made that high
-- (see SIDE_TAB_SIZE; not a protected tab, and never in combat); rounded on its outer side
-- only, its inner side the window's rim. Kit.PaintTabBox: the selected one cyan, brighter,
-- TAB_GROW further out and over the window's rim. withIcon: our icon centred on the box at
-- rest, the same inset. (height: ignored, kept for the callers.) Returns {fill, rim, icon, side}.
function Kit.SideTabBox(tab, edge, withIcon)
	local width = Kit.SIDE_TAB_WIDTH
	local room = tab:GetWidth() - edge
	if room >= Kit.TAB_SIZE and room < width then width = room end
	local height = Kit.SIDE_TAB_HEIGHT
	if not InCombatLockdown() and not (tab.IsProtected and tab:IsProtected()) then tab:SetHeight(height) end
	local box = TabTextures(tab, true)
	box.side = {tab = tab, edge = edge, width = width, height = height}
	if withIcon then
		TabIcon(tab, box, math.min(width, height)):SetPoint("CENTER", tab, "LEFT", edge + width / 2, 0)
	end
	Kit.PaintTabBox(box, false)
	return box
end

-- Rounded bars: Theme/Bars.lua (the one look of every bar), for the skins.
do
	local Bars = T.Bars
	Kit.BAR_LIFT, Kit.BAR_DIM, Kit.BAR_GLOSS = Bars.BAR_LIFT, Bars.BAR_DIM, Bars.BAR_GLOSS
	Kit.SPARK_WIDTH, Kit.SPARK_ALPHA = Bars.SPARK_WIDTH, Bars.SPARK_ALPHA
	Kit.GradientFill, Kit.RoundFill, Kit.RoundFillOn = Bars.GradientFill, Bars.RoundFill, Bars.RoundFillOn
	Kit.RoundFillOff, Kit.PaintRoundFill, Kit.FillSpark = Bars.RoundFillOff, Bars.PaintRoundFill, Bars.FillSpark
end


-- Whether a game tab is the selected one, whatever its template says it with: a tab system's
-- (TabSystemButtonTemplate: IsSelected), a side tab's (its SelectedTexture shown) or a check
-- button's (GetChecked).
function Kit.TabSelected(tab)
	local checked = type(tab.GetChecked) == "function" and tab:GetChecked() and true or false
	local selected = tab.SelectedTexture
	if IsFrame(selected) then return selected:IsShown() or checked end -- (a side tab)
	if type(tab.IsSelected) == "function" then return tab:IsSelected() and true or false end
	return checked
end

-- The usual paint of a large side tab's bookmark (Kit.LargeSideTab): the game's icon copied in
-- (unless ours was set), cyan when selected. A skin's own paint calls it, then adds its part.
function Kit.PaintSideTab(tab)
	local box = parts[tab]
	if type(box) ~= "table" or not box.side then return end
	Kit.CopyIcon(box.icon, tab.Icon)
	Kit.PaintTabBox(box, Kit.TabSelected(tab))
end

local function PaintStripTab(tab)
	Kit.PaintTabBox(parts[tab], Kit.TabSelected(tab))
end

-- A tab of a tab system (TabSystemButtonTemplate: Left / Middle / Right art, SetTabSelected) as
-- one box of a row: as wide as the tab less inset on each side, height high, y from the tab's
-- centre (the tab's text sits off it). Its art faded (extra: more of its regions to fade); cyan
-- after each SetTabSelected while selected. parts[tab] = the box.
function Kit.StripTab(tab, inset, y, height, extra)
	if not IsFrame(tab) or parts[tab] then return end
	Kit.FadeRegions(tab) -- the tab art, active art and highlight (shown / hidden by SetTabSelected)
	if extra then Kit.Fade(extra) end
	local box = Kit.TabBox(tab)
	box.fill:ClearAllPoints()
	box.fill:SetPoint("LEFT", tab, "LEFT", inset, y)
	box.fill:SetPoint("RIGHT", tab, "RIGHT", -inset, y)
	box.fill:SetHeight(height)
	parts[tab] = box
	if type(tab.SetTabSelected) == "function" then hooksecurefunc(tab, "SetTabSelected", PaintStripTab) end
	PaintStripTab(tab)
	return box
end

--[[ The HUD's glass: the dark box behind the action, bag, menu and leave buttons ]]--

-- One opacity for all of them (the skins page's "buttons' background", buttonAlpha), every
-- fill painted with it now and again when it changes (Kit.PaintGlass).
local glass = setmetatable({}, {__mode = "k"}) -- fill -> true

function Kit.GlassAlpha()
	local saved = F.saved and F.saved.skins
	return tonumber(saved and saved.buttonAlpha) or F.Skins.defaults.buttonAlpha
end

-- fill (a theme fill texture) as glass: painted now and at each Kit.PaintGlass.
function Kit.Glass(fill)
	glass[fill] = true
	fill:SetVertexColor(T.RGBA("control", Kit.GlassAlpha()))
	return fill
end

function Kit.PaintGlass()
	local alpha = Kit.GlassAlpha()
	for fill in pairs(glass) do fill:SetVertexColor(T.RGBA("control", alpha)) end
end

-- A HUD button's box: the glass, the soft rim and the gold rim the game shows on mouse-over
-- (HIGHLIGHT), over region (default owner) grown by dx, dy px (dy default dx; negative shrinks).
-- For a button (its regions are never a layout frame's; never on a ResizeLayoutFrame itself:
-- its secure Layout reads each region's ignoreInLayout, and a field of ours there taints it:
-- the spell flyout's panel is a frame of ours, Blizzard/ActionBars.lua). Returns {fill, rim}.
function Kit.GlassBox(owner, dx, dy, region)
	region, dy = region or owner, dy or dx
	local function Texture(file, layer, sublevel)
		local texture = Sliced(owner, file, layer, sublevel)
		texture:SetPoint("TOPLEFT", region, "TOPLEFT", -dx, dy)
		texture:SetPoint("BOTTOMRIGHT", region, "BOTTOMRIGHT", dx, -dy)
		return texture
	end
	local fill = Kit.Glass(Texture("fill", "BACKGROUND", -8))
	local rim = Texture("rim", "BORDER", -8)
	rim:SetVertexColor(T.RGBA("rimSoft"))
	Texture("rim", "HIGHLIGHT", 7):SetVertexColor(T.RGBA("rimStrong"))
	return {fill = fill, rim = rim}
end


--[[ Selectable boxes ]]--

-- A selectable row or card of a game list, in one look: our fill and rim (Skin.Panel), a cyan
-- wash shown while selected and the rim cyan then (Kit.PaintSelect), a hover. Returns
-- {fill, wash, rim}.
--	opts.region, opts.insets, opts.outset   where the box lies (Skin.Panel's; default the owner)
--	opts.fill ("surface"), opts.rim ("edge": the rim at rest)
--	opts.hover   "rim" (default: a gold rim under the mouse), "row" (Kit.RowHover: a gold wash
--	             and rim, on opts.hoverOwner when the mouse is on another button), false: none
function Kit.SelectBox(owner, opts)
	opts = opts or {}
	local fill, rim = Skin.Panel(owner, opts)
	local wash = Sliced(owner, "fill", "BACKGROUND", -7, "accentSoft")
	wash:SetAllPoints(fill)
	wash:Hide()
	if opts.hover == "row" then
		Kit.RowHover(opts.hoverOwner or owner, fill)
	elseif opts.hover ~= false then
		Sliced(owner, "rim", "HIGHLIGHT", 0, "rimStrong"):SetAllPoints(fill)
	end
	return {fill = fill, wash = wash, rim = rim, rest = opts.rim or "edge"}
end

-- A Kit.SelectBox selected (cyan wash and rim) or not (its rim at rest).
function Kit.PaintSelect(refs, selected)
	refs.wash:SetShown(selected and true or false)
	refs.rim:SetVertexColor(T.RGBA(selected and "accent" or refs.rest))
end


--[[ List headers ]]--

-- A list's section header (a category of the professions, the trainer, the character's
-- reputations) in one look: a soft gold wash under the mouse (2 in from its top and bottom) and a
-- soft gold rule ruleY over its bottom edge, a small space in from its sides. Returns hover, rule.
function Kit.ListHeader(header, ruleY)
	local hover = Sliced(header, "fill", "HIGHLIGHT", 0, "goldSoft")
	hover:SetPoint("TOPLEFT", header, "TOPLEFT", 0, -2)
	hover:SetPoint("BOTTOMRIGHT", header, "BOTTOMRIGHT", 0, 2)
	local rule = Skin.Line(header, "rimSoft", false, "BORDER")
	rule:SetPoint("BOTTOMLEFT", header, "BOTTOMLEFT", T.space.xs, ruleY or 2)
	rule:SetPoint("BOTTOMRIGHT", header, "BOTTOMRIGHT", -T.space.xs, ruleY or 2)
	return hover, rule
end

-- Our heading font on a button in both states (a button applies its normal / highlight font on
-- each state: the game's came back under the mouse otherwise); its colour stays the game's.
function Kit.HeadingFont(button)
	button:SetNormalFontObject(T.font.Heading)
	button:SetHighlightFontObject(T.font.Heading)
end


--[[ Collapse buttons ]]--

-- our +/- glyph in the button's state (button.collapsed); the game's icon and highlight (set
-- again with each state: their alpha holds) faded again to be sure
local function PaintCollapse(button)
	local glyphs = parts[button]
	if type(glyphs) ~= "table" or not glyphs.collapse then return end
	Kit.Fade(button.Icon)
	Kit.Fade(type(button.GetHighlightTexture) == "function" and button:GetHighlightTexture() or nil)
	local file = T.Texture(button.collapsed and "plus" or "minus")
	glyphs[1]:SetTexture(file)
	glyphs[2]:SetTexture(file)
end

-- A list header's collapse button (an Icon, a collapsed flag, UpdateCollapsedState: the
-- professions', legacy challenges' and social lists') as our +/- glyph in the title colour,
-- brighter under the mouse, on the game's icon; followed at each UpdateCollapsedState. Once.
function Kit.CollapseButton(button)
	if not (IsFrame(button) and IsFrame(button.Icon) and type(button.UpdateCollapsedState) == "function")
		or parts[button] then return end
	local glyph, bright = Skin.HoverGlyph(button, "minus", 10, "title", "text", button.Icon)
	parts[button] = {collapse = true, glyph, bright}
	hooksecurefunc(button, "UpdateCollapsedState", PaintCollapse)
	PaintCollapse(button)
end


-- A large side tab (LargeSideTabButtonTemplate: Background, SelectedTexture, TabGlow,
-- HighlightTexture, Icon) as our bookmark at the window's right edge (Kit.SideTabBox), with our
-- painted icon iconName when given; paint(tab) (default Kit.PaintSideTab) paints it now and
-- after each SetChecked (the game shows SelectedTexture there: read it, faded). parts[tab] = the box.
function Kit.LargeSideTab(tab, iconName, paint)
	paint = paint or Kit.PaintSideTab
	Kit.Fade(tab.Background)
	Kit.Fade(tab.SelectedTexture)
	Kit.Fade(tab.TabGlow, true) -- (its alpha is animated)
	Kit.Fade(tab.HighlightTexture)
	Kit.Fade(tab.Icon)
	-- (the tabs start at the window's right edge, where our body's rim is)
	local box = Kit.SideTabBox(tab, 0, true)
	parts[tab] = box
	if iconName then Kit.SetTabIcon(box, iconName) end
	if type(tab.SetChecked) == "function" then hooksecurefunc(tab, "SetChecked", paint) end
	paint(tab)
	return box
end

-- The side tabs' column every window's bookmarks use: list (the tabs in their order; one the
-- window hides is the caller's to leave out) the first SIDE_TAB_TOP under window's top right
-- corner, each SIDE_TAB_GAP under the one above; size: each also made SIDE_TAB_WIDTH x
-- SIDE_TAB_HEIGHT. Plain tabs only (a protected one is skipped), never in combat (false then).
function Kit.PlaceSideTabs(window, list, size)
	if InCombatLockdown() then return false end
	local above
	for _, tab in ipairs(list) do
		if IsFrame(tab) and not tab:IsProtected() then
			tab:ClearAllPoints()
			if above then
				tab:SetPoint("TOPLEFT", above, "BOTTOMLEFT", 0, -SIDE_TAB_GAP)
			else
				tab:SetPoint("TOPLEFT", window, "TOPRIGHT", 0, SIDE_TAB_TOP)
			end
			if size then tab:SetSize(Kit.SIDE_TAB_WIDTH, Kit.SIDE_TAB_HEIGHT) end
			above = tab
		end
	end
	return true
end

-- tab -> its name (the tab's own text is emptied: shown in a tooltip)
local sideTabNames = setmetatable({}, {__mode = "k"})

local function SideTabTooltip(tab)
	local text = sideTabNames[tab]
	if type(text) ~= "string" or text == "" then return end
	GameTooltip:SetOwner(tab, "ANCHOR_RIGHT")
	GameTooltip:SetText(text)
	GameTooltip:Show()
end

local function DressSideTab(tab, icon)
	if parts[tab] then return end
	Kit.FadeRegions(tab) -- the tab art, its active art and its highlight
	-- the name kept for the tooltip and the tab's text emptied (an alpha did not hold: each state
	-- change sets the button's font object again, its alpha with it)
	sideTabNames[tab] = tab:GetText()
	tab:SetText("")
	local box = Kit.SideTabBox(tab, 0, true)
	if icon then Kit.SetTabIcon(box, icon) end
	parts[tab] = box
	-- (the selected tab is disabled: motion scripts only while enabled, as the game's own; the
	-- game's own OnEnter, when it has one, runs first)
	tab:HookScript("OnEnter", SideTabTooltip)
	tab:HookScript("OnLeave", function() GameTooltip:Hide() end)
end

-- A window's tabs (PanelTabButtonTemplate kin, named prefix .. 1..window.numTabs, or prefix a
-- list of the tabs (a window whose tabs have other names: the auction house's); under the
-- window in the game, by XML anchors only) as a column of side bookmarks on its right edge
-- (Kit.SideTabBox): the first SIDE_TAB_TOP under the top right corner, each SIDE_TAB_GAP under
-- the one above, our painted icon icons[id] in each (Kit.SetTabIcon; id: the tab's id, or its
-- place in the list), the name in a tooltip. Placed again after PanelTemplates_TabResize (it
-- sets the width again on show: followed); plain Buttons, never protected, moved out of combat
-- only. Returns paint(selectedID): the selected bookmark cyan (Kit.PaintTabBox).
function Kit.SideTabs(window, prefix, icons)
	local list = type(prefix) == "table" and prefix or nil
	local function Each(fn)
		if list then
			for i, tab in ipairs(list) do
				if IsFrame(tab) then fn(tab, i) end
			end
			return
		end
		for i = 1, window.numTabs or #icons do
			local tab = _G[prefix .. i]
			if IsFrame(tab) then fn(tab, tab:GetID()) end
		end
	end
	local function Ours(tab)
		if not parts[tab] then return false end
		if list then
			for _, each in ipairs(list) do
				if each == tab then return true end
			end
			return false
		end
		local name = type(tab.GetName) == "function" and tab:GetName()
		return type(name) == "string" and name:sub(1, #prefix) == prefix
	end
	local function Place()
		if InCombatLockdown() then return end
		local tabs = {}
		Each(function(tab) tabs[#tabs + 1] = tab end)
		Kit.PlaceSideTabs(window, tabs, true)
	end
	Each(function(tab, id) F.Call(DressSideTab, tab, icons[id]) end)
	Place()
	if type(_G.PanelTemplates_TabResize) == "function" then
		hooksecurefunc("PanelTemplates_TabResize", function(tab)
			if IsFrame(tab) and Ours(tab) then F.Call(Place) end
		end)
	end
	return function(selected)
		Each(function(tab, id) Kit.PaintTabBox(parts[tab], selected == id) end)
	end
end

function Kit.PaintTabBox(box, selected)
	if not (type(box) == "table" and box.rim) then return end
	box.rim:SetVertexColor(T.RGBA(selected and "accent" or "rimSoft"))
	local side = box.side
	if not side then return end
	local tuck, grow = selected and TAB_TUCK or 0, selected and TAB_GROW or 0
	box.fill:ClearAllPoints()
	box.fill:SetPoint("LEFT", side.tab, "LEFT", side.edge - tuck, 0)
	box.fill:SetSize(side.width + tuck + grow, side.height)
	box.fill:SetVertexColor(T.RGBA(selected and "raised" or "window"))
end

-- texture's coordinates cropped evenly by Kit.CROP of what they show now
local function CropShown(texture)
	local left, top, _, bottom, right = texture:GetTexCoord()
	local dx, dy = (right - left) * Kit.CROP, (bottom - top) * Kit.CROP
	texture:SetTexCoord(left + dx, right - dx, top + dy, bottom - dy)
end

-- The game's icon (atlas or file) on ours, cropped evenly (of the atlas' part, else of the whole
-- file: the game's own zoom on its icon is not copied).
-- Our painted icon for a tab (Media/Tabs/<name>.tga, temp/prompts/icons/45-window-tab-icons.md)
-- on its box's icon, drawn whole; the box is marked custom so a later copy of the game's icon
-- (Kit.CopyIcon on that icon) leaves it. Returns true when set.
local customIcons = setmetatable({}, {__mode = "k"})
function Kit.SetTabIcon(box, name)
	local icon = type(box) == "table" and box.icon
	if not (icon and type(name) == "string") then return end
	icon:SetTexture(F.media .. "Media\\Tabs\\" .. name)
	icon:SetTexCoord(0, 1, 0, 1)
	icon:SetDesaturated(false)
	customIcons[icon] = true
	box.custom = true
	return true
end

-- Our painted spec icon (Media\Specs\<class>_<spec>, temp/prompts/icons/59-spec-icons.md) for
-- the game's icon of a talent tree or a spell book skill line (the same file IDs), of the
-- player's class (132292 is warrior Arms and rogue Assassination): its file and the spec, or nil.
local SPEC_ICONS = { -- [class][icon file ID] = spec
	WARRIOR = {[132292] = "arms", [132347] = "fury", [134952] = "protection"},
	PALADIN = {[135920] = "holy", [135893] = "protection", [135873] = "retribution"},
	HUNTER = {[132164] = "beastmastery", [132222] = "marksmanship", [132215] = "survival"},
	ROGUE = {[132292] = "assassination", [132090] = "combat", [132320] = "subtlety"},
	PRIEST = {[135987] = "discipline", [237542] = "holy", [136207] = "shadow"},
	SHAMAN = {[136048] = "elemental", [136051] = "enhancement", [136052] = "restoration"},
	MAGE = {[135932] = "arcane", [135810] = "fire", [135846] = "frost"},
	WARLOCK = {[136145] = "affliction", [136172] = "demonology", [136186] = "destruction"},
	DRUID = {[136096] = "balance", [132276] = "feral", [136041] = "restoration"},
}
function Kit.SpecIcon(fileID)
	if type(fileID) ~= "number" or F.IsSecret(fileID) then return end
	local _, class = UnitClass("player")
	local spec = class and SPEC_ICONS[class] and SPEC_ICONS[class][fileID]
	if spec then return F.media .. "Media\\Specs\\" .. class:lower() .. "_" .. spec, spec end
end

-- The mark dropped (a reused tab whose new content has no painted icon): Kit.CopyIcon copies
-- the game's icon on it again.
function Kit.ClearTabIcon(box)
	if type(box) ~= "table" then return end
	if box.icon then customIcons[box.icon] = nil end
	box.custom = nil
end

function Kit.CopyIcon(ours, source)
	if not (ours and IsFrame(source)) or customIcons[ours] then return end
	local atlas = source.GetAtlas and source:GetAtlas()
	if atlas then
		ours:SetAtlas(atlas)
		CropShown(ours)
	else
		ours:SetTexture(source:GetTexture())
		ours:SetTexCoord(Kit.CROP, 1 - Kit.CROP, Kit.CROP, 1 - Kit.CROP)
	end
	if source.IsDesaturated then ours:SetDesaturated(source:IsDesaturated()) end
end

-- Our painted class / role icon (F.IconForAtlas: Media/Classes) over a game texture while the
-- game gives it a class or role atlas (or the class circles' coordinates, CLASS_ICON_TCOORDS):
-- ours on its points one sublevel up, the game's held at
-- alpha 0; any other atlas, a file, a secret or the texture hidden brings the game's back.
-- Followed through the texture's own SetAtlas / SetTexture / SetTexCoord / Show / Hide /
-- SetShown / SetDesaturated (manual: no hook on the texture, for frames whose code reads its
-- fields raw, the group frames); code that
-- sets it another way (through the metatable) calls Kit.SyncIcon(texture) after.
local swaps = setmetatable({}, {__mode = "k"}) -- game texture -> our texture
local resolvers = setmetatable({}, {__mode = "k"}) -- game texture -> function(texture): our file or nil
local held = setmetatable({}, {__mode = "k"}) -- game texture -> true while ours stands in

local gameAlpha = setmetatable({}, {__mode = "k"}) -- game texture -> the alpha the game wants for it

-- (the game dims a swapped icon: ours takes that alpha, the game's stays at 0; a secret alpha
-- is never compared)
local function HoldSwapped(texture, alpha)
	if not held[texture] then return end
	if F.IsSecret(alpha) then
		texture:SetAlpha(0)
	elseif alpha ~= 0 then
		gameAlpha[texture] = alpha
		local ours = swaps[texture]
		if ours then ours:SetAlpha(alpha) end
		texture:SetAlpha(0)
	end
end

-- the class whose part of the class circles (CLASS_ICON_TCOORDS) the texture shows, or nil
local function NEAR(a, b) return math.abs(a - b) < 0.002 end
local function ClassFromCoords(texture)
	if type(CLASS_ICON_TCOORDS) ~= "table" then return nil end
	local left, top, _, bottom, right = texture:GetTexCoord()
	if type(left) ~= "number" or F.IsSecret(left) or F.IsSecret(right) or F.IsSecret(top)
		or F.IsSecret(bottom) then return nil end
	for class, c in pairs(CLASS_ICON_TCOORDS) do
		if NEAR(left, c[1]) and NEAR(right, c[2]) and NEAR(top, c[3]) and NEAR(bottom, c[4]) then
			return class
		end
	end
end

-- the class whose icon file (Interface\Icons\ClassIcon_<Class>: Camelot's damage meter gives
-- it as the row's "spec icon") the texture shows, by file ID or path, or nil
local classFiles -- file ID or lower-case path -> class file name
local function ClassFromFile(texture)
	if not classFiles then
		classFiles = {}
		for _, class in ipairs({"WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE",
			"WARLOCK", "DRUID", "DEATHKNIGHT", "MONK", "DEMONHUNTER", "EVOKER"}) do
			local name = class:sub(1, 1) .. class:sub(2):lower()
			if class == "DEATHKNIGHT" then name = "DeathKnight" elseif class == "DEMONHUNTER" then name = "DemonHunter" end
			local path = "Interface\\Icons\\ClassIcon_" .. name
			classFiles[path:lower()] = class
			local id = GetFileIDFromPath and GetFileIDFromPath(path)
			if type(id) == "number" and id > 0 then classFiles[id] = class end
		end
	end
	local value = texture:GetTexture()
	if value == nil or F.IsSecret(value) then return nil end
	if type(value) == "string" then value = value:lower():gsub("/", "\\"):gsub("%.blp$", "") end
	return classFiles[value]
end

function Kit.SyncIcon(texture)
	local ours = swaps[texture]
	if not ours then return end
	local file, grey
	local resolve = resolvers[texture]
	if resolve then
		file = resolve(texture)
	else
		local atlas = texture:GetAtlas()
		if F.IsSecret(atlas) then
			file = nil
		elseif atlas then
			file, grey = F.IconForAtlas(atlas)
		else
			file = F.ClassIcon(ClassFromFile(texture) or ClassFromCoords(texture))
		end
	end
	local shown = texture:IsShown()
	-- (a secret shown state: shown when the owner said which icon, else the game's stays)
	if F.IsSecret(shown) then shown = resolve ~= nil end
	if file and shown then
		ours:SetTexture(file)
		local desaturated = texture.IsDesaturated and texture:IsDesaturated()
		ours:SetDesaturated(grey or (not F.IsSecret(desaturated) and desaturated) or false)
		if not held[texture] then
			-- the alpha the game had for it (0, or unreadable: taken as 1)
			local alpha = texture:GetAlpha()
			gameAlpha[texture] = (not F.IsSecret(alpha) and alpha > 0) and alpha or 1
		end
		ours:SetAlpha(gameAlpha[texture] or 1)
		ours:Show()
		held[texture] = true
		texture:SetAlpha(0)
	else
		ours:Hide()
		if held[texture] then
			held[texture] = nil
			texture:SetAlpha(gameAlpha[texture] or 1) -- (the game's own again)
		end
	end
end

local function SyncIconCall(texture) F.Call(Kit.SyncIcon, texture) end

-- An icon file on a menu entry (from an initializer: button is the entry, built by the game's
-- radio / checkbox variants), between its radio / check and its text; attached through the
-- entry's compositor, so it goes when the entry is released.
function Kit.MenuEntryIcon(button, file, size)
	if not (button and type(file) == "string" and button.AttachTexture) then return end
	local icon = button:AttachTexture()
	icon:SetTexture(file)
	icon:SetSize(size or 16, size or 16)
	local box, text = button.leftTexture1, button.fontString
	if box then
		icon:SetPoint("LEFT", box, "RIGHT", 1, 0)
	else
		icon:SetPoint("LEFT", button, "LEFT", 0, 0)
	end
	if text then text:SetPoint("LEFT", icon, "RIGHT", 3, 0) end
	return icon
end

-- resolve (optional): function(texture) returning our file (or nil: the game's icon), used
-- in place of reading the texture (the owner knows the class, e.g. the damage meter's row).
function Kit.SwapIcon(texture, manual, resolve)
	if not (IsFrame(texture) and texture.GetAtlas and texture.GetParent) or swaps[texture] then return end
	local layer, sublevel = texture:GetDrawLayer()
	-- (both may be secret: a texture that held secrets, the meter's icons)
	if F.IsSecret(layer) or type(layer) ~= "string" then layer = "ARTWORK" end
	if F.IsSecret(sublevel) or type(sublevel) ~= "number" then sublevel = 0 end
	local ours = texture:GetParent():CreateTexture(nil, layer, nil, math.min(sublevel + 1, 7))
	ours:SetAllPoints(texture)
	ours:Hide()
	swaps[texture] = ours
	resolvers[texture] = resolve
	if manual then
		Kit.SyncIcon(texture)
		return ours
	end
	for _, method in ipairs({"SetAtlas", "SetTexture", "SetTexCoord", "Show", "Hide", "SetShown",
		"SetDesaturated"}) do
		hooksecurefunc(texture, method, SyncIconCall)
	end
	hooksecurefunc(texture, "SetAlpha", HoldSwapped)
	Kit.SyncIcon(texture)
	return ours
end


-- The rim in the colour the game gives the item's border (shown for a quality), else ours.
local function PaintItem(button)
	local rim = items[button]
	if not rim then return end
	local border = button.IconBorder
	if IsFrame(border) and border:IsShown() then
		Kit.PaintQualityRim(rim, border:GetVertexColor())
	else
		rim:SetVertexColor(T.RGBA("rimSoft"))
	end
end

local qualityHooked = false
local function AfterQuality(button)
	if items[button] then F.Call(PaintItem, button) end
end

-- An item button (paper doll slot, loot row): the icon cropped in our box, the game's frame art
-- faded (the quality border too: its colour goes to our rim).
function Kit.ItemButton(button, outset)
	if not IsFrame(button) or items[button] then return end
	local name = button.GetName and button:GetName()
	local icon = button.icon or button.Icon or (name and _G[name .. "IconTexture"])
	if not (IsFrame(icon) and icon:IsObjectType("Texture")) then return end
	-- the slot art in BACKGROUND (the ammo slot's), the frame, the quality border
	for _, region in ipairs({button:GetRegions()}) do
		if region ~= icon and region:IsObjectType("Texture") and region:GetDrawLayer() == "BACKGROUND" then
			region:SetAlpha(0)
		end
	end
	Kit.Fade(button.GetNormalTexture and button:GetNormalTexture())
	Kit.Fade(button.IconBorder)
	local highlight = button.GetHighlightTexture and button:GetHighlightTexture()
	if highlight then
		highlight:SetDesaturated(true)
		highlight:SetVertexColor(T.RGBA("gold"))
	end
	icon:SetTexCoord(Kit.CROP, 1 - Kit.CROP, Kit.CROP, 1 - Kit.CROP)
	items[button] = Kit.IconBox(button, icon, outset)
	PaintItem(button)
	if not qualityHooked and type(_G.SetItemButtonQuality) == "function" then
		qualityHooked = true
		hooksecurefunc("SetItemButtonQuality", AfterQuality)
	end
end

-- An empty slot's painted icon (Media/Slots) by inventory slot id (0: the ammo): the character
-- window's and the inspect window's slots, the transmog and wardrobe slots (Collections.lua,
-- Transmog.lua).
Kit.SLOT_ICONS = {
	[1] = "slot_head", [2] = "slot_neck", [3] = "slot_shoulder", [15] = "slot_back", [5] = "slot_chest",
	[4] = "slot_shirt", [19] = "slot_tabard", [9] = "slot_wrist", [10] = "slot_hands",
	[6] = "slot_waist", [7] = "slot_legs", [8] = "slot_feet", [11] = "slot_finger", [12] = "slot_finger",
	[13] = "slot_trinket", [14] = "slot_trinket", [16] = "slot_mainhand", [17] = "slot_offhand",
	[18] = "slot_ranged", [0] = "slot_ammo",
}
local EMPTY_INSET = 3 -- our icon inside an empty slot's box
local EMPTY_ALPHA = 0.5 -- ... greyed and dimmed: a place, not an item
local emptyIcons = setmetatable({}, {__mode = "k"}) -- slot button -> our painted icon

-- A paper doll slot (an item button whose id is its inventory slot) empty or not: empty, our
-- painted icon for the slot (Kit.SLOT_ICONS; made on the first call) over the game's empty-slot
-- picture (its icon, given the slot's background file), which goes to alpha 0; holding an item,
-- the game's icon back. False when the slot has no painted icon (or no icon texture).
function Kit.EmptySlotIcon(button, empty)
	if not IsFrame(button) then return false end
	local name = button.GetName and button:GetName()
	local icon = button.icon or button.Icon or (name and _G[name .. "IconTexture"])
	if not (IsFrame(icon) and icon:IsObjectType("Texture")) then return false end
	local ours = emptyIcons[button]
	if not ours then
		local file = Kit.SLOT_ICONS[button:GetID()]
		if not file then return false end
		ours = button:CreateTexture(nil, "BORDER", nil, 1)
		ours:SetTexture(F.media .. "Media\\Slots\\" .. file)
		ours:SetPoint("TOPLEFT", icon, "TOPLEFT", EMPTY_INSET, -EMPTY_INSET)
		ours:SetPoint("BOTTOMRIGHT", icon, "BOTTOMRIGHT", -EMPTY_INSET, EMPTY_INSET)
		ours:SetDesaturated(true)
		ours:SetVertexColor(1, 1, 1, EMPTY_ALPHA)
		emptyIcons[button] = ours
	end
	ours:SetShown(empty and true or false)
	icon:SetAlpha(empty and 0 or 1)
	return true
end

-- Our painted class icon (F.ClassIcon: the core's table) as a medallion icon's name (a path from
-- the addon's folder: Kit.MedallionIcon / Kit.PaintMedallion), or nil (an unknown or secret class).
function Kit.ClassMedallionIcon(class)
	local file = F.ClassIcon(class)
	return file and file:sub(#F.media + 1) or nil
end


--[[ Talent nodes (Blizzard_SharedTalentUI's square ones: the talents', the Legacy tree's) ]]--

-- our box NODE_OUTSET past the icon; the rank in our number font, SPEND_SIZE, in a small box
-- SPEND_PAD past its text
local NODE_OUTSET, SPEND_SIZE, SPEND_PAD_X, SPEND_PAD_Y = 1, 13, 3, 2

-- The rim's colour from the state the game computed (button.visualState, set before
-- ApplyVisualState -> UpdateStateBorder) and the ranks bought (nodeInfo.ranksPurchased): locked,
-- gated or out of reach neutral; available and untouched soft gold; ranks bought gold; maxed
-- green; an invalid refund or a display error red.
local function NodeColour(button)
	local util = _G.TalentButtonUtil
	local states = type(util) == "table" and util.BaseVisualState
	local state = button.visualState
	if type(states) ~= "table" or state == nil then return "rimSoft" end
	if state == states.Maxed then return "success" end
	if state == states.RefundInvalid or state == states.DisplayError then return "danger" end
	if state == states.Gated or state == states.Locked or state == states.Disabled then return "edge" end
	local info = button.nodeInfo
	local bought = type(info) == "table" and tonumber(info.ranksPurchased) or 0
	if state == states.Normal or bought > 0 then return "gold" end
	return "rimSoft"
end

-- after UpdateStateBorder / UpdateSpendText: the rim, the hover border and sheen faded again
-- (SetBorderAtlas sets the hover border's alpha, UpdateStateBorder the sheen's), the rank's box
-- shown while the game gives the rank a text
local function PaintNode(button)
	local part = parts[button]
	if type(part) ~= "table" or not part.node then return end
	part.rim:SetVertexColor(T.RGBA(NodeColour(button)))
	Kit.Fade(button.StateBorderHover, true)
	Kit.Fade(button.BorderSheen, true)
	if part.box then
		local text = button.SpendText
		local shown = IsFrame(text) and (text:GetText() or "") ~= ""
		part.box:SetShown(shown)
		part.boxRim:SetShown(shown)
	end
end

-- after UpdateIconTexture: the icon cropped again (an atlas is left whole: its coordinates are
-- the atlas' part of its file)
local function CropNode(button)
	local icon = button.Icon
	if parts[button] and IsFrame(icon) and not (icon.GetAtlas and icon:GetAtlas()) then
		icon:SetTexCoord(Kit.CROP, 1 - Kit.CROP, Kit.CROP, 1 - Kit.CROP)
	end
end

local function IsSquareNode(button)
	local mixin = _G.TalentButtonArtMixin
	local sets = type(mixin) == "table" and mixin.ArtSet
	local art = button.artSet
	return type(sets) == "table" and art ~= nil and (art == sets.Square or art == sets.LegacySquare)
end

-- a texture region of button showing atlas (compared lower case) to alpha 0
local function FadeAtlasRegion(button, atlas)
	atlas = atlas:lower()
	for _, region in ipairs({button:GetRegions()}) do
		if region:IsObjectType("Texture") then
			local own = region.GetAtlas and region:GetAtlas()
			if type(own) == "string" and own:lower() == atlas then region:SetAlpha(0) end
		end
	end
end

-- A square talent node (Camelot's ClassTalentButtonSquareTemplate, the Legacy tree's
-- TalentButtonLegacySquareTemplate; plain Buttons, pooled): its frame, state border, hover copy,
-- shadow, sheen and green pulse faded; the icon, cropped, in our box (the rim hugging it, in the
-- state's colour; gold under the mouse); the rank in our number font in a small dark box (shown
-- while the game gives it a text). The game's dimming (desaturated icon, DisabledOverlay), glow,
-- ghost and search mark stay. Followed after its UpdateStateBorder, UpdateSpendText and
-- UpdateIconTexture. Once; parts[button] = {node, rim, box, boxRim}. Other nodes (circles,
-- choices) stay the game's.
--	opts.spendBoxAtlas   the template's own box behind the rank (an unnamed region showing
--	                     that atlas: the Legacy tree's "Talents-Square-Box-c60"), faded
function Kit.TalentNode(button, opts)
	if parts[button] or not IsFrame(button) or not IsSquareNode(button) then return end
	if InCombatLockdown() and button:IsProtected() then return end
	local icon = button.Icon
	if not (IsFrame(icon) and icon:IsObjectType("Texture")) then return end
	Kit.Fade(button.Shadow)
	Kit.Fade(button.StateBorder)
	Kit.Fade(button.StateBorderHover, true)
	Kit.Fade(button.BorderSheen, true) -- (its alpha set by UpdateStateBorder, moved by its animation)
	Kit.Fade(button.SelectableGlow, true) -- (its alpha animated)
	if opts and type(opts.spendBoxAtlas) == "string" then FadeAtlasRegion(button, opts.spendBoxAtlas) end
	Kit.Around(Sliced(button, "fill", "BACKGROUND", -8, "control"), icon, NODE_OUTSET)
	-- (over the icon, BORDER, and the game's dimming, BORDER 1)
	local rim = Kit.Around(Sliced(button, "rim", "ARTWORK", 3, "rimSoft"), icon, NODE_OUTSET)
	Kit.Around(Sliced(button, "rim", "HIGHLIGHT", 0, "rimStrong"), icon, NODE_OUTSET)
	local part = {node = true, rim = rim}
	local text = button.SpendText
	if IsFrame(text) and text:IsObjectType("FontString") then
		local path = T.font.Number:GetFont()
		if path then text:SetFont(path, SPEND_SIZE, "") end
		Kit.Shadowed(text)
		-- (its four black copies make the game's outline)
		if type(button.spendTextShadows) == "table" then
			for _, shadow in ipairs(button.spendTextShadows) do Kit.Fade(shadow) end
		end
		-- (under the text, OVERLAY 2)
		local box = Sliced(button, "fill", "OVERLAY", 0)
		box:SetVertexColor(T.RGBA("window", 0.9))
		box:SetPoint("TOPLEFT", text, "TOPLEFT", -SPEND_PAD_X, SPEND_PAD_Y)
		box:SetPoint("BOTTOMRIGHT", text, "BOTTOMRIGHT", SPEND_PAD_X, -SPEND_PAD_Y)
		local boxRim = Sliced(button, "rim", "OVERLAY", 1, "rimSoft")
		boxRim:SetAllPoints(box)
		part.box, part.boxRim = box, boxRim
	end
	parts[button] = part
	CropNode(button)
	for _, method in ipairs({"UpdateStateBorder", "UpdateSpendText"}) do
		if type(button[method]) == "function" then hooksecurefunc(button, method, Kit.Safe(PaintNode)) end
	end
	if type(button.UpdateIconTexture) == "function" then hooksecurefunc(button, "UpdateIconTexture", Kit.Safe(CropNode)) end
	PaintNode(button)
end

-- Every square node a talent frame (TalentFrameBaseTemplate: the talents, the Legacy tree's
-- panel) shows now, and each one it acquires later (pooled: SetNodeID ends in its
-- OnButtonNodeIDSet, the node's state already applied, followed once per frame): Kit.TalentNode.
local talentFrames = setmetatable({}, {__mode = "k"}) -- talent frame -> true (followed)
function Kit.TalentNodes(frame, opts)
	if not IsFrame(frame) then return end
	if type(frame.EnumerateAllTalentButtons) == "function" then
		for button in frame:EnumerateAllTalentButtons() do
			if not parts[button] then F.Call(Kit.TalentNode, button, opts) end
		end
	end
	if not talentFrames[frame] and type(frame.OnButtonNodeIDSet) == "function" then
		talentFrames[frame] = true
		hooksecurefunc(frame, "OnButtonNodeIDSet", function(_, button)
			if IsFrame(button) and not parts[button] then F.Call(Kit.TalentNode, button, opts) end
		end)
	end
end


--[[ Scroll bar ]]--

local function Stepper(stepper, up)
	if not IsFrame(stepper) then return end
	Kit.FadeRegions(stepper)
	for _, layer in ipairs({"OVERLAY", "HIGHLIGHT"}) do
		local icon = Glyph(stepper, "chevron", 10, layer, 1, layer == "OVERLAY" and "textMuted" or "text")
		icon:SetPoint("CENTER")
		if up then icon:SetTexCoord(0, 1, 1, 0) end -- (the chevron points down; flipped, it points up)
	end
end

function Kit.ScrollBar(bar)
	if not IsFrame(bar) or parts[bar] then return end
	parts[bar] = true
	local track = bar.GetTrack and bar:GetTrack() or bar.Track
	local thumb = bar.GetThumb and bar:GetThumb() or (track and track.Thumb)
	-- (alpha 0 survives the atlases the bar swaps on hover)
	Kit.FadeRegions(bar)
	if IsFrame(track) then
		Kit.FadeRegions(track)
		local line = track:CreateTexture(nil, "BACKGROUND", nil, 1)
		line:SetColorTexture(T.RGBA("line"))
		line:SetPoint("TOP")
		line:SetPoint("BOTTOM")
		line:SetWidth(2)
	end
	if IsFrame(thumb) then
		Kit.FadeRegions(thumb)
		for _, layer in ipairs({"OVERLAY", "HIGHLIGHT"}) do
			local texture = thumb:CreateTexture(nil, layer, nil, 1)
			texture:SetColorTexture(T.RGBA(layer == "OVERLAY" and "edgeHover" or "textMuted"))
			texture:SetPoint("TOP")
			texture:SetPoint("BOTTOM")
			texture:SetWidth(THUMB_WIDTH)
		end
	end
	Stepper(bar.GetBackStepper and bar:GetBackStepper() or bar.Back, true)
	Stepper(bar.GetForwardStepper and bar:GetForwardStepper() or bar.Forward, false)
end


--[[ Check box ]]--

-- a file check mark (UICheckButtonTemplate's yellow UI-CheckBox-Check, twice our box) as our
-- check glyph, CHECK_MARK across, centred, in color
local CHECK_MARK = 12
local function OurCheckMark(mark, color)
	if not (IsFrame(mark) and mark:IsObjectType("Texture")) then return end
	mark:SetTexture(T.Texture("check"))
	mark:SetTexCoord(0, 1, 0, 1)
	mark:ClearAllPoints()
	mark:SetPoint("CENTER")
	mark:SetSize(CHECK_MARK, CHECK_MARK)
	mark:SetVertexColor(T.RGBA(color))
end

-- Our box (the control style) under the game's check box; a check mark drawn from an atlas
-- (checkmark-minimal) goes to the accent, a file one becomes our check glyph in the accent
-- (grey on a disabled box), unless opts.keepMark (the "at war" sword keeps its colours).
function Kit.Check(button, opts)
	if not IsFrame(button) or parts[button] then return end
	Kit.Fade(button:GetNormalTexture())
	Kit.Fade(button:GetPushedTexture())
	Kit.Fade(button:GetHighlightTexture())
	local fill = Sliced(button, "fill", "BACKGROUND", -8, "control")
	fill:SetSize(CHECK_SIZE, CHECK_SIZE)
	fill:SetPoint("CENTER")
	Sliced(button, "rim", "BORDER", -8, "edge"):SetAllPoints(fill)
	Sliced(button, "rim", "HIGHLIGHT", 0, "edgeHover"):SetAllPoints(fill)
	local checked = button.GetCheckedTexture and button:GetCheckedTexture()
	if checked and checked.GetAtlas and checked:GetAtlas() then
		checked:SetDesaturated(true)
		checked:SetVertexColor(T.RGBA("accent"))
	elseif not (opts and opts.keepMark) then
		OurCheckMark(checked, "accent")
		OurCheckMark(button.GetDisabledCheckedTexture and button:GetDisabledCheckedTexture(), "textDisabled")
	end
	parts[button] = fill
end


--[[ Buttons ]]--

-- Our raised box on a button: fill and rim (returned), a strong rim on hover; over the whole
-- button, or a size x size square in its middle.
function Kit.ButtonBox(button, fillColor, rimColor, size)
	local fill = Sliced(button, "fill", "BACKGROUND", -8, fillColor or "raised")
	if size then
		fill:SetSize(size, size)
		fill:SetPoint("CENTER")
	else
		fill:SetAllPoints(button)
	end
	local rim = Sliced(button, "rim", "BORDER", -8, rimColor or "rimSoft")
	rim:SetAllPoints(fill)
	Sliced(button, "rim", "HIGHLIGHT", 0, "rimStrong"):SetAllPoints(fill)
	return fill, rim
end

-- A UIPanelButtonTemplate button (Left / Middle / Right art and a highlight; withBorder: also a
-- named one's $parentBorder) in our box. parts[button] = the fill.
function Kit.PanelButton(button, withBorder)
	if not IsFrame(button) or parts[button] then return end
	Kit.Fade(button.Left)
	Kit.Fade(button.Middle)
	Kit.Fade(button.Right)
	Kit.Fade(button.GetHighlightTexture and button:GetHighlightTexture())
	local name = withBorder and button.GetName and button:GetName()
	if name then Kit.Fade(_G[name .. "Border"]) end
	parts[button] = Kit.ButtonBox(button)
	return parts[button]
end

-- A three-slice button (SharedButtonSmallTemplate / SharedButtonTemplate: Left / Center / Right
-- atlases set again on each state, the alpha holds; its highlight) in our box, fill its colour
-- (default raised). parts[button] = the fill.
function Kit.ThreeSlice(button, fill)
	if not IsFrame(button) or parts[button] then return end
	Kit.Fade(button.Left)
	Kit.Fade(button.Center)
	Kit.Fade(button.Right)
	Kit.Fade(button.GetHighlightTexture and button:GetHighlightTexture())
	parts[button] = Kit.ButtonBox(button, fill)
	return parts[button]
end

-- A page arrow (its four state textures faded) as our square box of size with a chevron pointing
-- direction. parts[button] = the chevron; Kit.PaintPageButton greys it (and its box, as every
-- disabled button: Skin.styles.button) while disabled.
local pageBoxes = setmetatable({}, {__mode = "k"}) -- page button -> {fill, rim}
function Kit.PageButton(button, direction, size)
	if not IsFrame(button) or parts[button] then return end
	Kit.Fade(button:GetNormalTexture())
	Kit.Fade(button:GetPushedTexture())
	Kit.Fade(button:GetDisabledTexture())
	Kit.Fade(button:GetHighlightTexture())
	local fill, rim = Kit.ButtonBox(button, nil, nil, size)
	local chevron = Glyph(button, "chevron", 10, "OVERLAY", 1, "text")
	chevron:SetPoint("CENTER", fill)
	Kit.PointChevron(chevron, direction)
	parts[button] = chevron
	pageBoxes[button] = {fill = fill, rim = rim}
	return chevron
end

function Kit.PaintPageButton(button)
	local chevron = IsFrame(button) and parts[button]
	if not IsFrame(chevron) then return end
	local enabled = button:IsEnabled() and true or false
	chevron:SetVertexColor(T.RGBA(enabled and "text" or "textDisabled"))
	local box = pageBoxes[button]
	if box then
		local colors = Skin.styles.button[enabled and "normal" or "disabled"]
		box.fill:SetVertexColor(T.RGBA(colors[1]))
		box.rim:SetVertexColor(T.RGBA(colors[2]))
	end
end

-- a styled button's box in its style's colours, the disabled ones while the game disables it
-- (painted on a change only: some windows set the state every frame, the Legacy tree's
-- UpdateConfigButtonsState from its OnUpdate)
local function PaintStyledButton(button)
	local refs = parts[button]
	if type(refs) ~= "table" or not refs.style then return end
	local enabled = button:IsEnabled() and true or false
	if refs.enabled == enabled then return end
	refs.enabled = enabled
	local colors = Skin.styles[refs.style][enabled and "normal" or "disabled"]
	refs.fill:SetVertexColor(T.RGBA(colors[1]))
	refs.rim:SetVertexColor(T.RGBA(colors[2]))
end

local function RepaintStyledButton(button) F.Call(PaintStyledButton, button) end

-- A UIPanelButtonTemplate kin (Left / Middle / Right, swapped by state: the alpha holds) or a
-- three-slice one (Left / Center / Right) in our box in one of Skin.styles (style: "primary" for
-- a window's main action, default "button"), a gold rim on hover, greyed after each Enable /
-- Disable / SetEnabled while disabled. parts[button] = {fill, rim, style}.
function Kit.StyledButton(button, style)
	if not IsFrame(button) or parts[button] then return end
	Kit.Fade(button.Left)
	Kit.Fade(button.Middle)
	Kit.Fade(button.Center)
	Kit.Fade(button.Right)
	Kit.Fade(button.GetHighlightTexture and button:GetHighlightTexture())
	local fill = Sliced(button, "fill", "BACKGROUND", -8)
	fill:SetAllPoints(button)
	local rim = Sliced(button, "rim", "BORDER", -8)
	rim:SetAllPoints(fill)
	Sliced(button, "rim", "HIGHLIGHT", 0, "rimStrong"):SetAllPoints(fill)
	parts[button] = {fill = fill, rim = rim, style = Skin.styles[style] and style or "button"}
	for _, method in ipairs({"Enable", "Disable", "SetEnabled"}) do
		hooksecurefunc(button, method, RepaintStyledButton)
	end
	PaintStyledButton(button)
	return parts[button]
end


--[[ Top tabs (PanelTopTabButtonTemplate: a window's tabs over its content) ]]--

-- our box TOP_TAB_PAD above and below the tab's text (the game moves the text between the
-- selected and the other state: the box goes with it), TOP_TAB_IN in from the tab's sides
local TOP_TAB_PAD, TOP_TAB_IN = 6, 4

-- tab -> the y of its text from its centre, for the tabs whose box stays put (Kit.TopTab's
-- height): the game moves the text 4 px between its two states, we set it back after each
local centred = setmetatable({}, {__mode = "k"})
local centringHooked = false

local function Recentre(tab)
	local y = centred[tab]
	if y and IsFrame(tab.Text) then tab.Text:SetPoint("CENTER", tab, "CENTER", 0, y) end
end

local function RecentreCall(tab) F.Call(Recentre, tab) end

-- A top tab as one of our boxes (its art faded: shown and hidden with the selection, and its
-- highlight); Kit.PaintTopTab: the selected one cyan. parts[tab] = {fill, rim}.
-- height: our box that high, centred on the tab and fixed, the tab's text kept on its centre
-- (after each PanelTemplates_SelectTab / DeselectTab); without it, the box follows the text.
function Kit.TopTab(tab, height)
	if not IsFrame(tab) or parts[tab] then return end
	Kit.FadeRegions(tab)
	local fill = Sliced(tab, "fill", "BACKGROUND", -8, "raised")
	local text = tab.Text or (tab.GetFontString and tab:GetFontString())
	if height then
		fill:SetPoint("LEFT", tab, "LEFT", TOP_TAB_IN, 0)
		fill:SetPoint("RIGHT", tab, "RIGHT", -TOP_TAB_IN, 0)
		fill:SetHeight(height)
		if IsFrame(tab.Text) then
			centred[tab] = 0
			if not centringHooked then
				centringHooked = true
				for _, name in ipairs({"PanelTemplates_SelectTab", "PanelTemplates_DeselectTab"}) do
					if type(_G[name]) == "function" then hooksecurefunc(name, RecentreCall) end
				end
			end
			Recentre(tab)
		end
	elseif IsFrame(text) then
		-- (centred on the text; as wide as the tab, again when the game resizes it)
		fill:SetPoint("TOP", text, "TOP", 0, TOP_TAB_PAD)
		fill:SetPoint("BOTTOM", text, "BOTTOM", 0, -TOP_TAB_PAD)
		local function Width() fill:SetWidth(math.max(1, (tab:GetWidth() or 0) - 2 * TOP_TAB_IN)) end
		Width()
		tab:HookScript("OnSizeChanged", Width)
	else
		fill:SetPoint("LEFT", tab, "LEFT", TOP_TAB_IN, 0)
		fill:SetPoint("RIGHT", tab, "RIGHT", -TOP_TAB_IN, 0)
		fill:SetHeight(2 * TOP_TAB_PAD + 12)
	end
	local rim = Sliced(tab, "rim", "BORDER", -8, "rimSoft")
	rim:SetAllPoints(fill)
	Sliced(tab, "rim", "HIGHLIGHT", 0, "rimStrong"):SetAllPoints(fill)
	parts[tab] = {fill = fill, rim = rim}
	return parts[tab]
end

function Kit.PaintTopTab(tab, selected)
	local refs = IsFrame(tab) and parts[tab]
	if type(refs) ~= "table" or not refs.fill then return end
	refs.fill:SetVertexColor(T.RGBA(selected and "hover" or "raised"))
	refs.rim:SetVertexColor(T.RGBA(selected and "accent" or "rimSoft"))
end


--[[ Insets, money boxes, inputs ]]--

-- An inset (InsetFrameTemplate: Bg, NineSlice) out of sight.
function Kit.FadeInset(inset)
	if not IsFrame(inset) then return end
	Kit.FadeRegions(inset)
	Kit.Fade(inset.NineSlice)
end

-- A money box (an InsetFrameTemplate under a ThinGoldEdgeTemplate): both faded, our dark box
-- over the edge's rect (shown and hidden with it). parts[edge] = the fill.
function Kit.MoneyBox(inset, edge)
	Kit.FadeInset(inset)
	if not IsFrame(edge) or parts[edge] then return end
	Kit.FadeRegions(edge)
	local fill = Sliced(edge, "fill", "BACKGROUND", -8, "control")
	fill:SetAllPoints(edge)
	Sliced(edge, "rim", "BORDER", -8, "edge"):SetAllPoints(fill)
	parts[edge] = fill
	return fill
end

-- An edit box with Left / Middle / Right art (by key, either case, or as $parentLeft...: a named
-- piece only when it is the box's own, a template's global name being shared by two boxes):
-- that art faded (no middle found: every BACKGROUND texture of the box, where the input
-- templates keep their frame art; their coin icons are in ARTWORK / OVERLAY), our input box from
-- the left piece's corner to the right one's (height: that high instead, centred on the pieces,
-- lift px up: a tall template's text sits over its middle). Without left and right pieces the
-- box stays the game's. parts[box] = the fill.
function Kit.InputBox(box, height, lift)
	if not IsFrame(box) or parts[box] then return end
	local name = box.GetName and box:GetName()
	local function Piece(key)
		local piece = box[key] or box[key:lower()]
		if not IsFrame(piece) and name then
			piece = _G[name .. key]
			if IsFrame(piece) and piece:GetParent() ~= box then piece = nil end
		end
		return IsFrame(piece) and piece or nil
	end
	local left, middle, right = Piece("Left"), Piece("Middle"), Piece("Right")
	if not (left and right) then return end
	Kit.Fade(left)
	Kit.Fade(right)
	if middle then
		Kit.Fade(middle)
	else
		for _, region in ipairs({box:GetRegions()}) do
			if region:IsObjectType("Texture") and region:GetDrawLayer() == "BACKGROUND" then region:SetAlpha(0) end
		end
	end
	local fill = Sliced(box, "fill", "BACKGROUND", -8, "control")
	if height then
		fill:SetPoint("LEFT", left, "LEFT", 0, lift or 0)
		fill:SetPoint("RIGHT", right, "RIGHT", 0, lift or 0)
		fill:SetHeight(height)
	else
		fill:SetPoint("TOPLEFT", left, "TOPLEFT")
		fill:SetPoint("BOTTOMRIGHT", right, "BOTTOMRIGHT")
	end
	Sliced(box, "rim", "BORDER", -8, "edge"):SetAllPoints(fill)
	parts[box] = fill
	return fill
end


-- fn(shown) after each change of region's shown state (its Show / Hide / SetShown: the game's
-- selection and hover textures that our boxes stand in for)
function Kit.FollowShown(region, fn)
	if not (IsFrame(region) and region.IsShown) then return end
	local function After() F.Call(fn, region:IsShown()) end
	for _, method in ipairs({"Show", "Hide", "SetShown"}) do hooksecurefunc(region, method, After) end
end


--[[ 3D model scenes (character, dressing room): our backdrop, the control buttons ]]--

-- our backdrop under the model: a dark vertical gradient (BACKDROP_TOP at the top to
-- BACKDROP_BOTTOM), a soft cyan halo behind the figure (HALO across, HALO_Y above the centre) and
-- a shadow on the floor (FLOOR_W x FLOOR_H, FLOOR_Y above the bottom)
local BACKDROP_TOP, BACKDROP_BOTTOM = {0.115, 0.12, 0.135, 1}, {0.03, 0.032, 0.038, 1}
local HALO, HALO_Y, HALO_ALPHA = 320, 10, 0.16
local FLOOR_W, FLOOR_H, FLOOR_Y, FLOOR_ALPHA = 230, 46, 34, 0.7
-- the control buttons (ModelSceneControlButtonTemplate, 32 x 32, 26 apart): our square box
-- (gold rim under the mouse) and glyph
local CONTROL_BOX, CONTROL_GLYPH = 22, 10
local CONTROL_GLYPHS = {
	zoomInButton = {"plus"}, zoomOutButton = {"minus"},
	rotateLeftButton = {"chevron", "left"}, rotateRightButton = {"chevron", "right"},
	resetButton = {"ring"},
}

-- Our backdrop on a model scene, under the model (its BACKGROUND layer, under the game's own
-- picture's sublevels): fade, the game's picture (textures the game only sets the file, atlas,
-- shown state or desaturation of) faded; hold, ones whose alpha it sets held at 0.
-- parts[scene] = {base, halo, floor}.
function Kit.ModelBackdrop(scene, fade, hold)
	if not IsFrame(scene) or parts[scene] then return end
	for _, region in pairs(fade or {}) do Kit.Fade(region) end
	for _, region in pairs(hold or {}) do Kit.Hold(region) end
	local base = scene:CreateTexture(nil, "BACKGROUND", nil, -8)
	base:SetAllPoints(scene)
	base:SetColorTexture(1, 1, 1, 1)
	if base.SetGradient and CreateColor then
		base:SetGradient("VERTICAL", CreateColor(unpack(BACKDROP_BOTTOM)), CreateColor(unpack(BACKDROP_TOP)))
	else
		base:SetVertexColor(unpack(BACKDROP_BOTTOM))
	end
	local accent = T.color.accent
	local halo = scene:CreateTexture(nil, "BACKGROUND", nil, -7)
	halo:SetTexture(T.Texture("glow"))
	halo:SetBlendMode("ADD")
	halo:SetSize(HALO, HALO)
	halo:SetPoint("CENTER", scene, "CENTER", 0, HALO_Y)
	halo:SetVertexColor(accent[1], accent[2], accent[3], HALO_ALPHA)
	local floor = scene:CreateTexture(nil, "BACKGROUND", nil, -6)
	floor:SetTexture(T.Texture("glow"))
	floor:SetSize(FLOOR_W, FLOOR_H)
	floor:SetPoint("BOTTOM", scene, "BOTTOM", 0, FLOOR_Y)
	floor:SetVertexColor(0, 0, 0, FLOOR_ALPHA)
	parts[scene] = {base = base, halo = halo, floor = floor}
	return parts[scene]
end

-- A ModelSceneControlFrameTemplate's buttons (zoom, rotate, reset): the game's square art,
-- highlight and icon faded (the icon's atlas set once, by Init), our square box and glyph. The
-- frame's half alpha at rest stays the game's.
function Kit.ModelControls(control)
	if not IsFrame(control) then return end
	for key, glyph in pairs(CONTROL_GLYPHS) do
		local button = control[key]
		if IsFrame(button) and not parts[button] then
			Kit.Fade(button:GetNormalTexture())
			Kit.Fade(button:GetPushedTexture())
			Kit.Fade(button:GetHighlightTexture())
			Kit.Fade(button.Icon)
			local fill = Kit.ButtonBox(button, nil, nil, CONTROL_BOX)
			for _, layer in ipairs({"OVERLAY", "HIGHLIGHT"}) do
				local mark = Glyph(button, glyph[1], CONTROL_GLYPH, layer, 1, layer == "OVERLAY" and "textMuted" or "text")
				mark:SetPoint("CENTER", fill)
				if glyph[2] then Kit.PointChevron(mark, glyph[2]) end
			end
			parts[button] = fill
		end
	end
end


--[[ Money ]]--

-- An amount in copper as gold / silver / copper with the coin icons ("" for none): the game's
-- C_CurrencyInfo.GetCoinTextureString when there, else ours (this client has no global
-- GetCoinTextureString: a fallback to it showed the raw copper).
local COIN_ICON = "|TInterface\\MoneyFrame\\UI-%sIcon:0:0:2:0|t"
function Kit.Coins(amount)
	if type(amount) ~= "number" or amount <= 0 then return "" end
	local currency = C_CurrencyInfo
	if currency and currency.GetCoinTextureString then return currency.GetCoinTextureString(amount) end
	local gold = math.floor(amount / 10000)
	local silver = math.floor(amount / 100) % 100
	local copper = amount % 100
	local out = {}
	if gold > 0 then out[#out + 1] = gold .. COIN_ICON:format("Gold") end
	if silver > 0 then out[#out + 1] = silver .. COIN_ICON:format("Silver") end
	if copper > 0 then out[#out + 1] = copper .. COIN_ICON:format("Copper") end
	return table.concat(out, " ")
end


--[[ Quest buttons (POIButtonTemplate: the tracker's, the quest log's): our map's quest pins ]]--

local PINS = F.media .. "Map\\Media\\Pins\\"
local badges = setmetatable({}, {__mode = "k"}) -- a quest button -> {icon, ours, waiting}

-- our badge for the button's style (and its selected look), or nil: another style (a world
-- quest, a disabled quest) keeps the game's art
local function BadgeFiles(button)
	local util = _G.POIButtonUtil
	local styles = type(util) == "table" and util.Style
	if not (styles and type(button.GetStyle) == "function") then return end
	local style = button:GetStyle()
	if style == styles.QuestInProgress then
		return PINS .. "quest_poi_progress", PINS .. "quest_poi_progress_selected"
	elseif style == styles.QuestComplete then
		return PINS .. "quest_poi_complete", PINS .. "quest_poi_complete_selected"
	end
end

-- The game's art of a quest button (all set again by its style, none of it vertex coloured; its
-- own alpha the game sets: the vertex alpha holds).
local function BadgeArt(button, shown)
	local alpha = shown and 1 or 0
	for _, region in ipairs({button.NormalTexture, button.PushedTexture, button.HighlightTexture, button.Glow}) do
		if IsFrame(region) and region:IsObjectType("Texture") then region:SetVertexColor(1, 1, 1, alpha) end
	end
	if IsFrame(button.Display) then button.Display:SetAlpha(alpha) end
end

-- A quest button new to its list plays the game's AddAnim (a scale 1 -> 1.2 -> 1 and an alpha
-- 0 -> 1, 0.3 s): our texture on it is drawn with a wrong transform meanwhile (huge, then
-- shrinking into place). Ours stays out of sight while it plays: every time it plays (the
-- button is pooled, a quest accepted later plays it again on a button already dressed), also
-- when it starts after we painted the button.
local function BeforeAddAnim(refs)
	refs.waiting = true
	refs.icon:SetAlpha(0)
end

local function AfterAddAnim(refs)
	if not refs.waiting then return end
	refs.waiting = false
	refs.icon:SetAlpha(1)
end

-- Hiding ours was not enough: the player still saw the quest icon grow past the screen's size as a
-- quest was accepted (the transform goes wrong on the button's drawing while it is scaled, whatever
-- texture shows). So the scale steps of that animation are made flat (1 -> 1), once per pooled
-- button: the quest's button only fades in (Blizzard_ObjectiveTrackerQuestPOIBlock.xml,
-- ObjectiveTrackerPOIButtonTemplate's AddAnim). An animation's steps are widgets, not Lua values
-- of the game's: nothing tainted.
local flattened = setmetatable({}, {__mode = "k"})
local function FlattenScale(anim)
	if flattened[anim] or type(anim.GetAnimations) ~= "function" then return end
	flattened[anim] = true
	for _, step in ipairs({anim:GetAnimations()}) do
		if step:IsObjectType("Scale") and type(step.SetScaleFrom) == "function" then
			step:SetScaleFrom(1, 1)
			step:SetScaleTo(1, 1)
		end
	end
end

-- For a quest button of the tracker's pool from its first show: a new one (a quest just accepted)
-- plays its AddAnim in the same layout, before the tracker's skin dresses it (Blizzard/ObjectiveTracker.lua
-- hooks POIButtonMixin.OnShow, copied into each button the pool makes from then on).
function Kit.FlattenAddAnim(button)
	local anim = IsFrame(button) and button.AddAnim
	if type(anim) == "table" then FlattenScale(anim) end
end

local function WatchAddAnim(button, refs)
	local anim = button.AddAnim
	if not (type(anim) == "table" and type(anim.HookScript) == "function") then return end
	if not refs.animHooked then
		refs.animHooked = true
		F.Call(FlattenScale, anim)
		anim:HookScript("OnPlay", function() F.Call(BeforeAddAnim, refs) end)
		anim:HookScript("OnFinished", function() F.Call(AfterAddAnim, refs) end)
		anim:HookScript("OnStop", function() F.Call(AfterAddAnim, refs) end)
	end
	if type(anim.IsPlaying) == "function" and anim:IsPlaying() then BeforeAddAnim(refs) end
end

-- A quest button (pooled: its style and selection change) painted as our map's quest pin: our
-- badge (size across, centred), the game's art hidden; another style gets the game's art back.
-- Call it again after the game sets the style or the selection. Returns true when ours shows.
function Kit.QuestBadge(button, size)
	if not IsFrame(button) then return false end
	local refs = badges[button]
	if not refs then
		local icon = button:CreateTexture(nil, "OVERLAY", nil, 7)
		if icon.SetSnapToPixelGrid then
			icon:SetSnapToPixelGrid(false)
			icon:SetTexelSnappingBias(0)
		end
		icon:SetPoint("CENTER")
		refs = {icon = icon}
		badges[button] = refs
	end
	refs.icon:SetSize(size, size)
	local file, selectedFile = BadgeFiles(button)
	if not file then
		if refs.ours then BadgeArt(button, true) end
		refs.ours = false
		refs.icon:Hide()
		return false
	end
	refs.ours = true
	BadgeArt(button, false)
	local selected = type(button.IsSelected) == "function" and button:IsSelected()
	refs.icon:SetTexture(selected and selectedFile or file)
	refs.icon:Show()
	WatchAddAnim(button, refs)
	return true
end


--[[ Dropdowns ]]--

-- WowStyle1FilterDropdownTemplate: its background atlas faded (set again on each state: the alpha
-- holds), our button box. parts[button] = the fill.
function Kit.FilterDropdown(button)
	if not IsFrame(button) or parts[button] then return end
	Kit.Fade(button.Background)
	parts[button] = Kit.ButtonBox(button)
	return parts[button]
end

-- WowStyle1DropdownTemplate / WowStyle1ArrowDropdownTemplate: the background and arrow atlases
-- faded (set again on each state: the alpha holds), our control box with our chevron (on the
-- right, or centred on an arrow-only one). parts[dropdown] = the fill.
function Kit.Dropdown(dropdown, arrowOnly)
	if not IsFrame(dropdown) or parts[dropdown] then return end
	Kit.Fade(dropdown.Background)
	Kit.Fade(dropdown.Arrow)
	if arrowOnly then
		Kit.Fade(dropdown.GetNormalTexture and dropdown:GetNormalTexture())
		Kit.Fade(dropdown.GetPushedTexture and dropdown:GetPushedTexture())
		Kit.Fade(dropdown.GetDisabledTexture and dropdown:GetDisabledTexture())
	end
	Kit.Fade(dropdown.GetHighlightTexture and dropdown:GetHighlightTexture())
	local fill = Kit.ButtonBox(dropdown, "control", "edge")
	for _, layer in ipairs({"OVERLAY", "HIGHLIGHT"}) do
		local glyph = Glyph(dropdown, "chevron", CHEVRON, layer, 1, layer == "OVERLAY" and "textMuted" or "text")
		if arrowOnly then
			glyph:SetPoint("CENTER", fill)
		else
			glyph:SetPoint("RIGHT", fill, "RIGHT", -T.space.sm, 0)
		end
	end
	parts[dropdown] = fill
	return fill
end


--[[ Icon cells and the icon picker (SelectorButtonTemplate, IconSelectorPopupFrameTemplate) ]]--

-- the icon picker: our line ICON_PICKER_HEADER under its top (between the name and selected
-- icon and the icon list); the name box ICON_PICKER_INPUT high, ICON_PICKER_PAD past the edit
-- box's sides; the cells' box ICON_CELL_OUTSET past the icon (the rim hugs it)
local ICON_PICKER_HEADER, ICON_PICKER_INPUT, ICON_PICKER_PAD = 62, T.size.control, 6
local ICON_CELL_OUTSET = 1

-- an empty cell's well: the bag window's empty slot (the game's atlas our bags show, cropped as
-- theirs, Hub/Bags/Item.lua)
local EMPTY_SLOT_ATLAS, EMPTY_SLOT_CROP = "bags-item-slot64", 0.07
local wells = setmetatable({}, {__mode = "k"}) -- icon cell -> its well (nil: no atlas)

local function HasIcon(icon)
	local file = icon:GetTexture()
	return file ~= nil and file ~= "" and file ~= 0
end

-- an icon cell's rim: cyan on the selected icon (the game's SelectedTexture, faded, followed),
-- the bag slot's rim on an empty cell (an unused macro slot), which shows the bag's well
local function PaintIconCell(button)
	local rim = parts[button]
	if not IsFrame(rim) then return end
	local selected = IsFrame(button.SelectedTexture) and button.SelectedTexture:IsShown()
	local empty = not HasIcon(button.Icon)
	local color = "rimSoft"
	if selected then
		color = "accent"
	elseif empty then
		color = "edge"
	end
	rim:SetVertexColor(T.RGBA(color))
	if wells[button] then wells[button]:SetShown(empty) end
end

local function Well(button, icon)
	local info = C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(EMPTY_SLOT_ATLAS)
	if not info then return end
	local well = button:CreateTexture(nil, "BACKGROUND", nil, -7)
	well:SetAtlas(EMPTY_SLOT_ATLAS)
	local left, top, _, bottom, right = well:GetTexCoord()
	local dx, dy = (right - left) * EMPTY_SLOT_CROP, (bottom - top) * EMPTY_SLOT_CROP
	well:SetTexCoord(left + dx, right - dx, top + dy, bottom - dy)
	well:SetAllPoints(icon)
	well:Hide()
	wells[button] = well
end

-- An icon cell (SelectorButtonTemplate, 36 x 36: the empty slot art in BACKGROUND, Icon the
-- normal texture, SelectedTexture shown by UpdateSelectedTexture, Highlight; MacroButtonTemplate
-- adds a Name) or a lone icon button of the same pieces: the game's art faded, the icon cropped
-- in our square box (gold rim under the mouse, cyan on the selected icon). Call it for every
-- cell a grid shows after each of its updates (cells are reused while scrolling): dressed once,
-- the icon cropped and the rim painted again.
function Kit.IconCell(button)
	local icon = IsFrame(button) and button.Icon
	if not (IsFrame(icon) and icon:IsObjectType("Texture")) then return end
	icon:SetTexCoord(Kit.CROP, 1 - Kit.CROP, Kit.CROP, 1 - Kit.CROP)
	if parts[button] then
		PaintIconCell(button)
		return
	end
	for _, region in ipairs({button:GetRegions()}) do
		if region ~= icon and region:IsObjectType("Texture") and region:GetDrawLayer() == "BACKGROUND" then
			region:SetAlpha(0)
		end
	end
	Kit.Fade(button.SelectedTexture)
	Kit.Fade(button.Highlight)
	Kit.Fade(button:GetHighlightTexture())
	parts[button] = Kit.IconBox(button, icon, ICON_CELL_OUTSET)
	Well(button, icon)
	Kit.FollowShown(button.SelectedTexture, function() PaintIconCell(button) end)
	PaintIconCell(button)
end

-- A body of ours goes under frames made at a fixed frame level (XML), or its dark body would
-- cover them (raising the window moves both alike).
function Kit.BodyUnder(body, frames)
	local lowest
	for _, frame in ipairs(frames) do
		if IsFrame(frame) then
			local level = frame:GetFrameLevel()
			if not lowest or level < lowest then lowest = level end
		end
	end
	if lowest and body:GetFrameLevel() >= lowest then body:SetFrameLevel(math.max(0, lowest - 1)) end
end

-- the picker's name box: our input box, its rim cyan while it has the focus
local function PaintNameBox(box)
	local refs = parts[box]
	if type(refs) ~= "table" or not refs.nameBox then return end
	local style = Skin.styles.control[box:HasFocus() and "focus" or "normal"]
	refs.fill:SetVertexColor(T.RGBA(style[1]))
	refs.rim:SetVertexColor(T.RGBA(style[2]))
end

local function RepaintNameBox(box) F.Call(PaintNameBox, box) end

-- The name's edit box (its IconSelectorPopupName Left / Middle / Right art, 29 high from its
-- top): that art faded, our input box ICON_PICKER_INPUT high, centred on the edit box.
local function DressNameBox(box)
	if not IsFrame(box) or parts[box] then return end
	Kit.Fade(box.IconSelectorPopupNameLeft)
	Kit.Fade(box.IconSelectorPopupNameMiddle)
	Kit.Fade(box.IconSelectorPopupNameRight)
	local fill = Sliced(box, "fill", "BACKGROUND", -8)
	fill:SetPoint("LEFT", box, "LEFT", -ICON_PICKER_PAD, 0)
	fill:SetPoint("RIGHT", box, "RIGHT", ICON_PICKER_PAD, 0)
	fill:SetHeight(ICON_PICKER_INPUT)
	local rim = Sliced(box, "rim", "BORDER", -8)
	rim:SetAllPoints(fill)
	parts[box] = {fill = fill, rim = rim, nameBox = true}
	box:HookScript("OnEditFocusGained", RepaintNameBox)
	box:HookScript("OnEditFocusLost", RepaintNameBox)
	PaintNameBox(box)
end

-- on each show and Update: the selection frame's art faded again (a nine-slice layout applied
-- again would bring it back), the selected icon cropped again
local function RefreshIconPicker(popup)
	local border = popup.BorderBox
	if not IsFrame(border) then return end
	Kit.FadeRegions(border)
	local area = border.SelectedIconArea
	if IsFrame(area) then Kit.IconCell(area.SelectedIconButton) end
end

local function RefreshIconPickerCall(popup) F.Call(RefreshIconPicker, popup) end

-- An icon picker (IconSelectorPopupFrameTemplate, 525 x 495: the macro window's, the transmog
-- outfits', the equipment sets'): BG (black, 80%) faded, our window body (shadow, gold rim) with
-- a line under the name and selected icon; BorderBox (SelectionFrameTemplate, a nine-slice panel
-- at frame level 50: its art faded, Okay as our main button and Cancel ours, greyed while
-- disabled), the name in our input box (cyan with the focus), the icon type dropdown, the texts
-- in our fonts; the icon list (ScrollBoxSelectorTemplate: a grid ScrollBox made on its first
-- show, MinimalScrollBar) our scroll bar and every cell in our box (Kit.IconCell, after each of
-- the grid's updates). Followed through the popup's OnShow and its Update. Once.
function Kit.IconPicker(popup)
	if not IsFrame(popup) or parts[popup] then return end
	local border, selector = popup.BorderBox, popup.IconSelector
	if not IsFrame(border) then return end
	Kit.Fade(popup.BG)
	local body = Kit.Body(popup, ICON_PICKER_HEADER)
	Kit.BodyUnder(body, {border, selector})
	F.Call(Kit.StyledButton, border.OkayButton, "primary")
	F.Call(Kit.StyledButton, border.CancelButton)
	F.Call(DressNameBox, border.IconSelectorEditBox)
	F.Call(Kit.Dropdown, border.IconTypeDropdown)
	Kit.Font(border.EditBoxHeaderText, "Body", "text")
	Kit.Font(border.IconSelectionText, "Body", "text")
	local area = border.SelectedIconArea
	if IsFrame(area) then
		local texts = area.SelectedIconText
		if IsFrame(texts) then Kit.Font(texts.SelectedIconHeader, "Body", "title") end
	end
	if IsFrame(selector) then
		F.Call(Kit.ScrollBar, selector.ScrollBar)
		Kit.EachElement(selector.ScrollBox, Kit.IconCell)
	end
	RefreshIconPicker(popup)
	popup:HookScript("OnShow", RefreshIconPickerCall)
	if type(popup.Update) == "function" then hooksecurefunc(popup, "Update", RefreshIconPickerCall) end
end


--[[ Search boxes (SearchBoxTemplate and SpellSearchBoxTemplate: Left / Middle / Right,
	searchIcon, Instructions) ]]--

local function PaintSearch(box)
	local part = parts[box]
	if type(part) ~= "table" or not part.searchGlyph then return end
	local focused = box:HasFocus()
	local style = Skin.styles.control[focused and "focus" or "normal"]
	part.fill:SetVertexColor(T.RGBA(style[1]))
	part.rim:SetVertexColor(T.RGBA(style[2]))
	part.searchGlyph:SetVertexColor(T.RGBA((focused or box:GetText() ~= "") and "text" or "textMuted"))
end

local function RepaintSearch(box)
	F.Call(PaintSearch, box)
end

-- Our box over a search box, height high. Repainted from the box's own scripts: the template
-- binds the SearchBoxTemplate_* globals into them by value, so a hook on those globals misses the
-- focus changes.
--	opts.keepFont   the box's text keeps its font (default: our small font)
--	opts.flush      our box on the box's own rect (a search bar with its own background and
--	                nine-slice, faded), not where SearchBoxTemplate's art was (5 left of it)
function Kit.SearchBox(box, height, opts)
	if not IsFrame(box) or parts[box] then return end
	opts = opts or {}
	Kit.Fade(box.Left)
	Kit.Fade(box.Right)
	Kit.Fade(box.Middle)
	Kit.Fade(box.searchIcon) -- (the game sets its vertex colour, never its alpha)
	if opts.flush then
		Kit.Fade(box.Background)
		Kit.Fade(box.NineSlice)
	end
	local fill = Sliced(box, "fill", "BACKGROUND", -8)
	-- (where the game's art was: LEFT -5 to RIGHT 0)
	fill:SetPoint("LEFT", box, "LEFT", opts.flush and 0 or -5, 0)
	fill:SetPoint("RIGHT", box, "RIGHT", 0, 0)
	fill:SetHeight(height)
	local rim = Sliced(box, "rim", "BORDER", -8)
	rim:SetAllPoints(fill)
	local glyph = Kit.Glyph(box, "search", 10)
	glyph:SetPoint("LEFT", box, "LEFT", opts.flush and 6 or 2, 0) -- (the text starts 16 in)
	if IsFrame(box.Instructions) then
		box.Instructions:SetFontObject(T.font.Small)
		box.Instructions:SetTextColor(T.RGBA("textMuted"))
	end
	if not opts.keepFont then box:SetFontObject(T.font.SmallText) end
	parts[box] = {fill = fill, rim = rim, searchGlyph = glyph}
	box:HookScript("OnEditFocusGained", RepaintSearch)
	box:HookScript("OnEditFocusLost", RepaintSearch)
	box:HookScript("OnTextChanged", RepaintSearch)
	PaintSearch(box)
end


--[[ Lists, loading, combat ]]--

-- fn(frame) for every frame scrollBox shows (a ScrollBox list: its frames come from pools and
-- are initialized again by its Update), now and after every Update. A protected frame waits
-- out combat (the next Update tries again).
function Kit.EachElement(scrollBox, fn)
	if not (IsFrame(scrollBox) and type(scrollBox.Update) == "function") or parts[scrollBox] then return end
	parts[scrollBox] = true
	local function Each(box)
		local view = box.GetView and box:GetView()
		if not view or type(box.GetFrames) ~= "function" then return end
		local combat = InCombatLockdown()
		for _, frame in ipairs(box:GetFrames()) do
			if IsFrame(frame) and not (combat and frame:IsProtected()) then F.Call(fn, frame) end
		end
	end
	hooksecurefunc(scrollBox, "Update", Each)
	F.Call(Each, scrollBox)
end

function Kit.WhenLoaded(addon, fn)
	local loaded = C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded(addon)
	if loaded then
		F.Call(fn)
	elseif EventUtil and EventUtil.ContinueOnAddOnLoaded then
		EventUtil.ContinueOnAddOnLoaded(addon, function() F.Call(fn) end)
	end
end

-- True when a window must wait out combat before it is dressed: only a protected one (a frame with
-- a protected frame inside it counts as protected too: the game blocks moving or sizing anything of
-- it in combat). Any other is dressed at once, in combat as well: a /reload or a first opening in
-- combat no longer leaves it in the game's look until the fight ends (FlareUI's rule, per frame).
-- Parts that move or size a protected child keep their own checks (Kit.EachElement, the tabs...).
function Kit.MustWait(frame)
	if not InCombatLockdown() then return false end
	return not IsFrame(frame) or frame:IsProtected() and true or false
end

-- (the core's combat queue, keyed by the function: asked twice in combat, it runs once)
function Kit.OutOfCombat(fn)
	F:RunOutOfCombat(fn, fn)
end


--[[ Secure buttons over a window of ours ]]--

-- A protected frame (a SecureActionButtonTemplate button) makes its parents, and the frames it is
-- anchored to, protected too. A secure button as a child of a list's row, or anchored on it, made
-- the row protected, and the game's ScrollBox, run from our code, could no longer lay it ("Cannot
-- anchor protected frames to regions": no scrolling, folding or page change after that); in combat
-- the window could no longer move or close. So the secure buttons over a window of ours (the
-- spellbook's rows and title links, the professions overview's spells) are children of a holder
-- of ours on UIParent, never of the window, and each is laid on UIParent where its place is: the
-- place's rect, read out of combat, cut to a clip frame's (a list's box: a row half out of it is
-- covered only where it shows), in the window's strata, over its place's level. Nothing of them is
-- anchored on the window, its lists or its rows (Hub/ChatBar.lua does the same for its bar). Their
-- places, attributes and visibility change only out of combat: just before the lockdown
-- (PLAYER_REGEN_DISABLED) every one is hidden, and after it (PLAYER_REGEN_ENABLED) all are laid
-- again. In combat the window only reads (its rows' own mouse: tooltip, drag, link).
--   Kit.SecureLayer(window, place) -> layer   (window: a window of ours)
--     place(layer): lays each button of the layer, by layer:Over or by hiding it; run out of combat
--       only, on the next frame after layer:Queue() (coalesced), and only while window shows (hidden:
--       every button hidden). Shown or hidden, the window is laid again; while it shows, the holder
--       looks every SECURE_CHECK seconds at its rect, scale and level (moved, sized, raised over or
--       under another window: laid again).
--     layer:Button()   a new secure button of the layer (SecureActionButtonTemplate), hidden
--     layer:Over(button, region, clip, lift)   button over region's rect (cut to clip's when given),
--       lift levels over region; hidden, false, when less than SECURE_MIN of it shows
--     layer:Queue()    laid again on the next frame (at the end of combat when in it)
local SECURE_MIN = 4 -- (UIParent's units) the least of a place that keeps its button
local SECURE_CHECK = 0.1 -- seconds between two looks at a shown window's place
local layers = {}

-- region's rect in UIParent's units: left, bottom, right, top
local function UIRect(region)
	local left, bottom, width, height = region:GetRect()
	if not (left and bottom and width and height) then return nil end
	local scale = region:GetEffectiveScale() / UIParent:GetEffectiveScale()
	return left * scale, bottom * scale, (left + width) * scale, (bottom + height) * scale
end

-- (out of the lockdown only)
local function HideLayer(layer)
	for _, button in ipairs(layer.buttons) do button:Hide() end
	layer.holder:Hide()
end

local secureEvents = false
local function SecureEvents()
	if secureEvents then return end
	secureEvents = true
	-- (InCombatLockdown is still false here: the last moment they may be hidden)
	F:RegisterEvent("PLAYER_REGEN_DISABLED", function()
		for _, layer in ipairs(layers) do HideLayer(layer) end
	end)
	F:RegisterEvent("PLAYER_REGEN_ENABLED", function()
		for _, layer in ipairs(layers) do layer:Queue() end
	end)
end

function Kit.SecureLayer(window, place)
	SecureEvents()
	local holder = CreateFrame("Frame", nil, UIParent)
	holder:SetAllPoints(UIParent)
	holder:Hide()
	local layer = {holder = holder, buttons = {}, window = window}
	layers[#layers + 1] = layer
	local key = "kit:secure:" .. #layers
	local seenL, seenB, seenW, seenH, seenScale, seenLevel

	local function Look()
		local left, bottom, width, height = window:GetRect()
		return left, bottom, width, height, window:GetEffectiveScale(), window:GetFrameLevel()
	end

	local function Lay()
		if F:InCombat() or InCombatLockdown() then return end
		if not window:IsVisible() then
			HideLayer(layer)
			return
		end
		seenL, seenB, seenW, seenH, seenScale, seenLevel = Look()
		holder:SetFrameStrata(window:GetFrameStrata())
		holder:SetFrameLevel(window:GetFrameLevel() + 1)
		holder:Show()
		F.Call(place, layer)
	end

	function layer:Queue()
		F:NextFrame(key, Lay)
	end

	function layer:Button()
		local button = CreateFrame("Button", nil, holder, "SecureActionButtonTemplate")
		button:Hide()
		self.buttons[#self.buttons + 1] = button
		return button
	end

	function layer:Over(button, region, clip, lift)
		if InCombatLockdown() then return false end
		local left, bottom, right, top
		if region:IsVisible() then left, bottom, right, top = UIRect(region) end
		if left and clip then
			local clipL, clipB, clipR, clipT = UIRect(clip)
			if clipL then
				left, bottom = math.max(left, clipL), math.max(bottom, clipB)
				right, top = math.min(right, clipR), math.min(top, clipT)
			else
				left = nil
			end
		end
		if not left or right - left < SECURE_MIN or top - bottom < SECURE_MIN then
			button:Hide()
			return false
		end
		button:ClearAllPoints()
		button:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", left, bottom)
		button:SetSize(right - left, top - bottom)
		button:SetFrameStrata(holder:GetFrameStrata())
		button:SetFrameLevel(region:GetFrameLevel() + (lift or 1))
		button:Show()
		return true
	end

	-- (shown only while the window shows, out of combat: the look stops with it)
	local elapsed = 0
	holder:SetScript("OnUpdate", function(_, delta)
		elapsed = elapsed + delta
		if elapsed < SECURE_CHECK then return end
		elapsed = 0
		local left, bottom, width, height, scale, level = Look()
		if left ~= seenL or bottom ~= seenB or width ~= seenW or height ~= seenH or scale ~= seenScale
			or level ~= seenLevel then
			layer:Queue()
		end
	end)
	window:HookScript("OnShow", function() layer:Queue() end)
	window:HookScript("OnHide", function()
		if not InCombatLockdown() then HideLayer(layer) end
	end)
	return layer
end


--[[ A game window kept open but out of sight (our own window stands in for it) ]]--

-- Some of the game's windows hold a session with an NPC: their OnHide ends it (MailFrame's calls
-- CloseMail, ClassTrainerFrame's CloseTrainer, MerchantFrame's CloseMerchant), and other code tests
-- that they are shown (the bags sell on a right click only while MerchantFrame:IsShown()). While
-- our window stands in for one, the game's stays shown: invisible (alpha 0) and deaf (click,
-- motion and wheel off on it and on every child that had them). What it had is kept here, in a
-- weak table, and given back by Kit.Reveal. Nothing is written on its frames; calls only.
local concealed = setmetatable({}, {__mode = "k"}) -- frame -> {alpha, frames = {frame -> {click, motion, wheel}}}

-- what of the mouse a frame takes: click, motion, wheel
local function MouseOf(frame)
	local click, motion
	if frame.IsMouseClickEnabled then
		click, motion = frame:IsMouseClickEnabled(), frame:IsMouseMotionEnabled()
	else
		click = frame:IsMouseEnabled()
		motion = click
	end
	return click, motion, frame:IsMouseWheelEnabled()
end

local function SetMouse(frame, click, motion, wheel)
	if frame.SetMouseClickEnabled then
		frame:SetMouseClickEnabled(click)
		frame:SetMouseMotionEnabled(motion)
	else
		frame:EnableMouse(click or motion)
	end
	frame:EnableMouseWheel(wheel)
end

-- every frame under frame that takes the mouse: off, kept in frames to be given back (a protected
-- one is left alone in combat: the game refuses it)
local function Deafen(frame, frames, combat)
	if not IsFrame(frame) or frame.IsMouseEnabled == nil then return end
	if not frames[frame] and not (combat and frame:IsProtected()) then
		local click, motion, wheel = MouseOf(frame)
		if click or motion or wheel then
			frames[frame] = {click, motion, wheel}
			SetMouse(frame, false, false, false)
		end
	end
	for _, child in ipairs({frame:GetChildren()}) do Deafen(child, frames, combat) end
end

-- The game's window invisible and deaf. Call it again after the window makes new frames (a list's
-- rows): those are caught too.
function Kit.Conceal(frame)
	if not IsFrame(frame) then return end
	local state = concealed[frame]
	if not state then
		state = {alpha = frame:GetAlpha(), frames = setmetatable({}, {__mode = "k"})}
		concealed[frame] = state
	end
	frame:SetAlpha(0)
	Deafen(frame, state.frames, InCombatLockdown())
end

-- The game's window as it was.
function Kit.Reveal(frame)
	local state = IsFrame(frame) and concealed[frame]
	if not state then return end
	concealed[frame] = nil
	for each, mouse in pairs(state.frames) do
		if IsFrame(each) then pcall(SetMouse, each, mouse[1], mouse[2], mouse[3]) end
	end
	frame:SetAlpha(state.alpha)
end

function Kit.IsConcealed(frame)
	return IsFrame(frame) and concealed[frame] ~= nil or false
end


--[[ Our own window standing in for one of the game's ]]--

-- Kit.StandIn(name, spec): our window in place of the game's window _G[name] (Guild, Friends,
-- Macros, Mailbox, Trainer, Vendor...). When the game's shows and spec.enabled(), ours takes over:
--   * spec.session false (no NPC behind it: the guild, the friends, the macros): the game's is made
--     invisible at once and hidden the next frame (the panel manager is busy showing it now), then
--     spec.taken(frame, wasOpen) (default: spec.toggle and ours was open: ours closes; else it opens).
--     spec.begin(frame): as a take begins; spec.keep(frame) the next frame: true leaves the game's as
--     it is this time (until it closes; ours closes if it was open). stand:IsPending() meanwhile.
--   * spec.session true (its OnHide ends a session with an NPC: CloseMail, CloseTrainer...): the game's
--     stays shown, concealed (Kit.Conceal: invisible and deaf), again the next frame, and ours opens;
--     spec.onTake(frame) after each conceal of a take. When the game's hides (the session ended): it
--     is revealed, spec.onHide(frame) (true: ours stays open), ours closes.
-- spec.enabled(), spec.open(), spec.close(), spec.isShown(): ours (required).
-- spec.accept(frame): false leaves this showing to the game's (not the guild, a pet trainer...).
-- spec.declined(frame): a showing not taken (not enabled, passthrough, not accepted).
-- spec.addon: the game's addon that makes the frame (Kit.WhenLoaded), when it is not there yet.
-- spec.onHook(frame, stand): once the frame is hooked (more hooks: SelectClub, SocialUIControl).
-- spec.closedEvent: ours closes with it (TRAINER_CLOSED, MERCHANT_CLOSED).
-- Returns stand:
--   stand:Frame()           the game's window, or nil
--   stand:IsUp()            the game's window is shown (visible or not: at the NPC)
--   stand:Take(frame)       try to take over now (a hook of the caller's; the frame shown)
--   stand:OpenGameWindow()  "Game window": the game's as it is until it closes. No session:
--                           spec.refuse() (true: not now; it says why), ours closes, spec.showGame()
--                           shows the game's. Session: at the NPC only (spec.away printed when
--                           not), = stand:HandOver(true)
--   stand:HandOver(keep)    (session) ours closes, the session goes on: spec.onGive(frame), the
--                           game's revealed; keep: left alone until it closes (passthrough)
--   stand:TakeBack()        (session) ours again over the game's (spec.away when not at the NPC)
--   stand:Closed()          call from our window's onClose: (session) the game's hidden too
--                           (spec.hide(frame), default HideUIPanel) or spec.closeSession() when it
--                           is not shown, which ends the session; false while handing over. In
--                           combat (the panel manager refuses HideUIPanel from an addon then),
--                           without spec.hide: spec.closeSession(), and the game's own code hides it
--   stand:KeepConcealed()   (session) the game's out of sight again after it made new frames
--   stand:IsConcealed(), stand:IsPassthrough()
-- Nothing is written on the game's frames: HookScript / hooksecurefunc only.
local function DefaultHide(frame)
	if HideUIPanel then pcall(HideUIPanel, frame) end
end

function Kit.StandIn(name, spec)
	local stand = {}
	local passthrough, pending, switching, hooked = false, false, false, false

	local function Frame()
		local frame = _G[name]
		return IsFrame(frame) and frame or nil
	end
	local function Ours() return spec.isShown() and true or false end
	local function Declined(frame)
		if spec.declined then spec.declined(frame) end
		return false
	end

	local function TakeHidden(frame)
		if pending then return false end
		if passthrough or not spec.enabled() or not frame:IsShown() then return Declined(frame) end
		if spec.accept and not spec.accept(frame) then return Declined(frame) end
		if InCombatLockdown() then
			-- (hiding the game's is refused in combat: it stays until it closes and ours closes, as spec.keep)
			passthrough = true
			if Ours() then spec.close() end
			return Declined(frame)
		end
		pending = true
		local wasOpen = Ours()
		if spec.begin then spec.begin(frame) end
		frame:SetAlpha(0) -- (hidden the next frame: the panel manager is busy showing it now)
		C_Timer.After(0, function()
			pending = false
			if (spec.keep and spec.keep(frame)) or InCombatLockdown() then
				frame:SetAlpha(1)
				if frame:IsShown() then
					passthrough = true
					if wasOpen then spec.close() end
				end
				return
			end
			if frame:IsShown() and HideUIPanel then pcall(HideUIPanel, frame) end
			frame:SetAlpha(1)
			if spec.taken then
				spec.taken(frame, wasOpen)
			elseif spec.toggle and wasOpen then
				spec.close()
			else
				spec.open()
			end
		end)
		return true
	end

	local function TakeSession(frame)
		if passthrough or not spec.enabled() or not frame:IsShown() then return Declined(frame) end
		if spec.accept and not spec.accept(frame) then return Declined(frame) end
		Kit.Conceal(frame)
		if spec.onTake then spec.onTake(frame) end
		-- (the next frame: the game's own show goes on with its first update; frames made since are
		-- deafened too)
		C_Timer.After(0, function()
			if passthrough or not frame:IsShown() then return end
			Kit.Conceal(frame)
			spec.open()
		end)
		return true
	end

	local Take = spec.session and TakeSession or TakeHidden

	local function Hook()
		local frame = Frame()
		if hooked or not frame then return end
		hooked = true
		frame:HookScript("OnShow", function(self) F.Call(Take, self) end)
		frame:HookScript("OnHide", function(self)
			passthrough = false
			if not spec.session then
				if spec.onHide then spec.onHide(self) end
				return
			end
			Kit.Reveal(self)
			local stay = spec.onHide and spec.onHide(self)
			if not stay and Ours() then spec.close() end
		end)
		if spec.onHook then spec.onHook(frame, stand) end
	end

	function stand:Frame() return Frame() end

	function stand:IsUp()
		local frame = Frame()
		return frame ~= nil and frame:IsShown()
	end

	function stand:IsPending() return pending end
	function stand:IsPassthrough() return passthrough end

	function stand:IsConcealed()
		local frame = Frame()
		return frame ~= nil and Kit.IsConcealed(frame)
	end

	function stand:Take(frame)
		frame = frame or Frame()
		if not frame then return false end
		return F.Call(Take, frame)
	end

	function stand:KeepConcealed()
		local frame = Frame()
		if frame and Kit.IsConcealed(frame) then Kit.Conceal(frame) end
	end

	function stand:HandOver(keep)
		if keep then passthrough = true end
		switching = true
		spec.close()
		switching = false
		local frame = Frame()
		if frame then
			if spec.onGive then spec.onGive(frame) end
			Kit.Reveal(frame)
		end
	end

	function stand:OpenGameWindow()
		if spec.session then
			if not self:IsUp() then
				if spec.away then F:Print(spec.away) end
				return false
			end
			self:HandOver(true)
			return true
		end
		if spec.refuse and spec.refuse() then return false end
		passthrough = true
		if Ours() then spec.close() end
		if spec.showGame then spec.showGame() end
		Hook() -- (a frame its addon made just now: hooked before it can show again)
		if not self:IsUp() then passthrough = false end
		return true
	end

	function stand:TakeBack()
		local frame = Frame()
		if not (frame and frame:IsShown()) then
			if spec.away then F:Print(spec.away) end
			return false
		end
		if spec.accept and not spec.accept(frame) then return false end
		passthrough = false
		Kit.Conceal(frame)
		if spec.onTake then spec.onTake(frame) end
		spec.open()
		return true
	end

	function stand:Closed()
		if switching then return false end
		if not spec.session then return true end
		local frame = Frame()
		if frame and frame:IsShown() and (spec.hide or not spec.closeSession or not InCombatLockdown()) then
			(spec.hide or DefaultHide)(frame)
		elseif spec.closeSession then
			pcall(spec.closeSession)
		end
		return true
	end

	if spec.closedEvent then
		F:RegisterEvent(spec.closedEvent, function()
			if Ours() then spec.close() end
		end)
	end
	if Frame() then
		Hook()
	elseif spec.addon then
		Kit.WhenLoaded(spec.addon, Hook)
	end
	return stand
end


--[[ Our own windows' side tabs ]]--

-- Kit.OwnSideTab(frame, spec): one bookmark on the right edge of a window of ours (Kit.SideTabBox,
-- the selected one cyan and further out), not placed: spec.icon (a file of the addon:
-- "Media\\Tabs\\guild_roster"), spec.tip (its tooltip), spec.onClick(tab), spec.count (a number
-- under the icon: tab.count). tab.box is the bookmark (Kit.PaintTabBox).
function Kit.OwnSideTab(frame, spec)
	local UI = F.UI
	local tab = CreateFrame("Button", nil, frame)
	tab:SetSize(Kit.SIDE_TAB_WIDTH, Kit.SIDE_TAB_HEIGHT)
	tab.box = Kit.SideTabBox(tab, 0, true)
	if spec.icon then tab.box.icon:SetTexture(F.media .. spec.icon, nil, nil, "TRILINEAR") end
	if spec.count then
		tab.count = UI.Label(tab, nil, "Number", "OVERLAY")
		tab.count:SetPoint("BOTTOMRIGHT", -T.space.xs, T.space.xs)
		tab.count:SetTextColor(T.RGBA("accent"))
	end
	if spec.tip then UI.AttachTooltip(tab, spec.tip, "ANCHOR_RIGHT") end
	if spec.onClick then tab:SetScript("OnClick", spec.onClick) end
	return tab
end

-- Kit.OwnSideTabs(frame, specs, onSelect): a window of ours' pages as a column of those bookmarks,
-- the first SIDE_TAB_TOP under its top right corner, each SIDE_TAB_GAP (plus spec.gap) under the
-- one above. specs: {{key, tip, icon, count = true, gap = n}, ...}. onSelect(key): a click on another
-- bookmark than the selected one (the tab sound played first; the caller shows the page and
-- calls tabs:Paint(key)). Returns tabs: tabs.list (in order), tabs.byKey[key], tabs.selected,
-- tabs:Paint(key) (that one cyan), tabs:SetCount(key, n) (nil or 0: none).
function Kit.OwnSideTabs(frame, specs, onSelect)
	local tabs = {list = {}, byKey = {}}
	local above
	for _, spec in ipairs(specs) do
		local key = spec.key or spec[1]
		local tab = Kit.OwnSideTab(frame, {icon = spec.icon or spec[3], tip = spec.tip or spec[2], count = spec.count,
			onClick = function()
				if tabs.selected == key then return end
				T.Play("tab")
				onSelect(key)
			end})
		tab.key = key
		if above then
			tab:SetPoint("TOPLEFT", above, "BOTTOMLEFT", 0, -(SIDE_TAB_GAP + (spec.gap or 0)))
		else
			tab:SetPoint("TOPLEFT", frame, "TOPRIGHT", 0, SIDE_TAB_TOP)
		end
		tabs.list[#tabs.list + 1] = tab
		tabs.byKey[key] = tab
		above = tab
	end

	function tabs:Paint(key)
		self.selected = key
		for _, tab in ipairs(self.list) do Kit.PaintTabBox(tab.box, tab.key == key) end
	end

	function tabs:SetCount(key, count)
		local tab = self.byKey[key]
		if tab and tab.count then tab.count:SetText((count and count ~= 0) and count or "") end
	end

	return tabs
end

-- The Kit's recipes in the widget gallery (/foui ui > Kit): the side bookmarks on a card.
if F.UI and F.UI.GalleryPage then
	F.UI.GalleryPage("kit", "Kit", function(page, report, G)
		local card = F.UI.Card(page, {width = 360, height = 200, title = G.sideTabs})
		card:SetPoint("TOPLEFT")
		local shown = F.UI.Label(card.content, nil, "Body")
		shown:SetPoint("CENTER")
		local tabs
		tabs = Kit.OwnSideTabs(card, {
			{"a", G.tabA, "Media\\Tabs\\guild_roster"},
			{"b", G.tabB, "Media\\Tabs\\guild_chat"},
			{"c", G.tabC, "Media\\Tabs\\social_requests", count = true, gap = T.space.sm},
		}, function(key)
			tabs:Paint(key)
			shown:SetText(key == "a" and G.tabA or key == "b" and G.tabB or G.tabC)
			report("Kit.OwnSideTabs", key)
		end)
		tabs:Paint("a")
		shown:SetText(G.tabA)
		tabs:SetCount("c", 3)
	end)
end
