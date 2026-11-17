--[[
	ForeverUI - Window: the pieces every skin of a game window shares (see Blizzard/Core.lua for the rules)

	F.SkinKit holds the small helpers that dress one of the game's windows (PortraitFrameTemplate,
	DefaultPanelTemplate and their kin) in our look, so SpellBook.lua, Character.lua and Loot.lua
	draw the same body, title, title buttons, boxes, scroll bars and check boxes:

		Kit.parts                       weak table: a game frame -> what we drew on it (never a field on it)
		Kit.Safe(fn)                    fn for a hook on a hot path: its errors reported, never thrown into the game's call
		Kit.IsFrame(v)                  a usable (not forbidden) frame or region
		Kit.Fade(region, vertex)        alpha 0 (vertex: also its vertex alpha, for one whose alpha the game sets)
		Kit.FadeRegions(frame)          every texture region of frame (not of its children) to alpha 0
		Kit.Sliced(frame, file, layer, sublevel, color)   a theme texture, nine-sliced
		Kit.Slice(texture)              the theme's nine-slice margins on a texture
		Kit.Around(texture, region, outset)               texture over region, outset past its edges
		Kit.Glyph(frame, file, size, layer, sublevel, color)  a theme icon
		Kit.PointChevron(icon, direction)                 the chevron turned "up", "left", "right" or back down
		Kit.Hold(region)                alpha 0, held there by a hook on its SetAlpha
		Kit.FadePool(pool)              the regions of a pool's frames (dividers) at alpha 0
		Kit.Shadowed(text), Kit.Font(text, font, color, keepSize)
		Kit.Body(window, titleH)        our window body on a frame of ours behind window, a line under the title
		Kit.FadePortraitFrame(window)   the portrait frame's art (NineSlice, portrait, Bg, TopTileStreaks)
		Kit.Title(window, opts)         the title in our font (opts.keepSize, opts.keepColor)
		Kit.TitleButton(button, right, glyph)   Widgets/Window.lua's close button look on a title button
		Kit.Medallion(frame, lift)      a portrait frame's portrait as our medallion (a gold-rimmed rounded
		                                square) in its corner; Kit.PaintMedallion(frame, name): our painted
		                                icon in it, or the portrait
		Kit.MedallionArt(under, over, anchor, x, y)   the medallion's plate, rim and (hidden) icon, for a
		                                window that dresses its own (at Kit.MEDAL_X / MEDAL_Y, MEDALLION px);
		                                Kit.MedallionMask(owner, picture, plate) our rounded-square mask on a
		                                picture in it; Kit.MedallionPicture(owner, picture, plate, gameMask)
		                                a game picture placed and masked in it
		Kit.SideTabs(window, prefix, icons)   the window's bottom tabs (prefix .. 1..n, or a list) as a
		                                column of side bookmarks with our icons; returns paint(selectedID)
		Kit.FadeInset(inset)            an InsetFrameTemplate's art out of sight
		Kit.MoneyBox(inset, edge)       a money box (inset + ThinGoldEdgeTemplate) as our dark box
		Kit.InputBox(box)               an edit box's Left / Middle / Right art as our input box
		Kit.FollowShown(region, fn)     fn(shown) after each Show / Hide / SetShown of a game texture
		Kit.ModelBackdrop(scene, fade, hold)   our backdrop under a 3D model (the game's picture faded)
		Kit.ModelControls(control)      a model's zoom / rotate / reset buttons in our boxes and glyphs
		Kit.QuestBadge(button, size)    a quest button (POIButtonTemplate) as our map's quest pin
		Kit.Coins(amount)               copper as gold / silver / copper with the coin icons
		Kit.IconBox(owner, region)      our box around an icon: fill, rim (returned), gold rim on hover
		Kit.RowHover(owner, fill)       a row's hover: a soft gold wash and a gold rim over our row box
		Kit.CoverRect(button, area, out)   a button's click area grown over a whole row (hit rect insets)
		Kit.LargeSideTab(tab, iconName, paint)   a large side tab (its art faded) as that bookmark
		Kit.MedallionIcon(icon, name, portrait)  our painted icon on a medallion, or the game's portrait
		Kit.GradientFill(fill, r, g, b, lift, dim)  a bar fill's soft vertical gradient
		Kit.RoundFill(owner, layer, sublevel)     our rounded fill (every bar's look); Kit.RoundFillOn(refs,
		                                gameFill) over the game's (held at alpha 0), Kit.RoundFillOff(refs),
		                                Kit.PaintRoundFill(refs, r, g, b); Kit.FillSpark(owner, gameFill)
		Kit.SideTabBox(tab, edge, withIcon)   a side tab as a square bookmark on the window's right
		                                edge (the tab made as high: the column closes up)
		Kit.TabBox(tab, size, point, x, y, withIcon)   a tab's box, a square of size (default
		                                TAB_SIZE, under the game's pitch: a small gap between two);
		                                Kit.PaintTabBox(box, selected); Kit.CopyIcon(ours, gameIcon) cropped evenly
		Kit.SetTabIcon(box, name)       our painted tab icon (Media/Tabs/<name>.tga) on a tab box's icon,
		                                whole; box.custom then true: Kit.CopyIcon leaves that icon alone
		Kit.ButtonBox(button, fill, rim, size)   our raised box on a button (whole, or a square)
		Kit.PanelButton(button, withBorder)      a UIPanelButtonTemplate button in our box
		Kit.PageButton(button, direction, size)  a page arrow: our square box and chevron;
		                                Kit.PaintPageButton(button) greys it while disabled
		Kit.FilterDropdown(button)      a WowStyle1FilterDropdown in our button box
		Kit.Dropdown(dropdown, arrowOnly)   a WowStyle1Dropdown (or arrow-only one) in our control box
		Kit.ItemButton(button)          an item button's icon in our box, its rim in the item's quality colour
		Kit.ScrollBar(bar)              a MinimalScrollBar in our look (as UI.SkinScrollBar, without
		                                writing fields or scripts on the game's bar)
		Kit.Check(button)               a check box with our box, the game's check mark in the accent
		Kit.SearchBox(box, height, keepFont)   a search box in our box, repainted on focus and text
		Kit.EachElement(scrollBox, fn)  fn(frame) for every frame the box shows, now and after each Update
		Kit.WhenLoaded(addon, fn)       fn now when addon is loaded, else when it loads
		Kit.OutOfCombat(fn)             fn now, or once combat ends
		Kit.MustWait(frame)             true in combat for a protected window only: the skins' Setup
		                                waits out combat then; any other window is dressed at once

	Taint: as every skin, only looks; our textures are made on the game's frames but kept in Kit.parts;
	hooks are hooksecurefunc (the global SetItemButtonQuality, each scroll box's Update) and
	HookScript (a search box's focus and text scripts).
--]]

local _, F = ...
local T = F.Theme
local Skin = T.Skin

local Kit = {}
F.SkinKit = Kit

Kit.OUTSET = 2 -- our box past an icon (Blizzard/ActionBars.lua)
Kit.CROP = 0.08
Kit.TITLE_RIGHT = 5 -- the close box from the close button's right edge (Camelot: 28 x 28 at TOPRIGHT 0, +3)
local TITLE_BUTTON, TITLE_ICON = 22, 14 -- Widgets/Window.lua's close button
local CHECK_SIZE = T.size.check
local THUMB_WIDTH = 4
local CHEVRON = 10 -- a dropdown's chevron
-- the portrait as a medallion: a rounded square of MEDALLION px in the window's top left corner
-- (MEDAL_X / MEDAL_Y: its edges on the window's, so the two rims are one), drawn like a window:
-- the window's sliced fill and rim (same width and colour; Media/Window/medal_fill, medal_rim,
-- tools/make_medallion.py) with the top right and bottom left corners square, where it meets
-- the window's border and runs on into it (the top left follows the window's own). The game's
-- portrait gets our mask (Media/Window/medal_mask.tga, tools/make_medallion.py: 2 px in, its
-- corners inside the rim's). Our painted icon MEDAL_ICON px in the middle. The game's
-- portrait PORTRAIT px at PORTRAIT_X / PORTRAIT_Y from the medallion's top left: 1 px past
-- the mask's sides and its top on the mask's, 2 px past its bottom (the game's own mask also
-- left more of the picture's bottom out). Even sizes and whole offsets: on the pixel grid.
local MEDAL_X, MEDAL_Y, MEDALLION, MEDAL_ICON = 0, 0, 50, 40
local PORTRAIT, PORTRAIT_X, PORTRAIT_Y = 48, 1, -2
local MEDAL_MEDIA = F.media .. "Media\\Window\\"
Kit.MEDAL_X, Kit.MEDAL_Y, Kit.MEDALLION, Kit.MEDAL_ICON = MEDAL_X, MEDAL_Y, MEDALLION, MEDAL_ICON
-- the side tabs' column: the first SIDE_TAB_TOP under the window's top right corner, each
-- SIDE_TAB_GAP under the one above
local SIDE_TAB_TOP, SIDE_TAB_GAP = -36, 2
Kit.SIDE_TAB_TOP, Kit.SIDE_TAB_GAP = SIDE_TAB_TOP, SIDE_TAB_GAP -- (a window placing its own: Social.lua)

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

function Kit.IsFrame(value)
	return type(value) == "table" and type(value.GetObjectType) == "function"
		and not (value.IsForbidden and value:IsForbidden())
end
local IsFrame = Kit.IsFrame

function Kit.Fade(region, vertex)
	if not (IsFrame(region) and region.SetAlpha) then return end
	region:SetAlpha(0)
	if vertex and region:IsObjectType("Texture") then region:SetVertexColor(1, 1, 1, 0) end
end

function Kit.FadeRegions(frame)
	if not (IsFrame(frame) and frame.GetRegions) then return end
	for _, region in ipairs({frame:GetRegions()}) do
		if region:IsObjectType("Texture") then region:SetAlpha(0) end
	end
end

-- the theme's nine-slice margins on a texture (its corners kept, the rest stretched; margin: the
-- art's own, the box's by default); false on a client without nine-slice
function Kit.Slice(texture, margin)
	if not texture.SetTextureSliceMargins then return false end
	margin = margin or T.slice.box
	texture:SetTextureSliceMargins(margin, margin, margin, margin)
	if Enum.UITextureSliceMode then
		texture:SetTextureSliceMode(Enum.UITextureSliceMode.Stretched)
	end
	return true
end

function Kit.Sliced(frame, file, layer, sublevel, color)
	local texture = frame:CreateTexture(nil, layer, nil, sublevel)
	texture:SetTexture(T.Texture(file))
	if not Kit.Slice(texture) and file == "fill" then
		texture:SetColorTexture(1, 1, 1, 1) -- (no nine-slice on this client: square corners)
	end
	if color then texture:SetVertexColor(T.RGBA(color)) end
	return texture
end
local Sliced = Kit.Sliced

function Kit.Around(texture, region, outset)
	outset = outset or Kit.OUTSET
	texture:SetPoint("TOPLEFT", region, "TOPLEFT", -outset, outset)
	texture:SetPoint("BOTTOMRIGHT", region, "BOTTOMRIGHT", outset, -outset)
	return texture
end
local Around = Kit.Around

function Kit.Glyph(frame, file, size, layer, sublevel, color)
	local icon = frame:CreateTexture(nil, layer or "OVERLAY", nil, sublevel)
	icon:SetTexture(T.Texture(file))
	icon:SetSize(size, size)
	if color then icon:SetVertexColor(T.RGBA(color)) end
	return icon
end
local Glyph = Kit.Glyph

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
-- sets an alpha on again). True when the region could be held.
local holding = setmetatable({}, {__mode = "k"})
local function HoldAtZero(region, alpha)
	if alpha ~= 0 then region:SetAlpha(0) end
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

-- Our body (Theme/Skin.lua's window) on a frame of ours, a line titleH below the top.
function Kit.Body(window, titleH)
	if parts[window] then return parts[window] end
	local body = CreateFrame("Frame", nil, window)
	body:SetAllPoints(window)
	body:SetFrameLevel(window:GetFrameLevel())
	Skin.Window(body)
	local line = Skin.Line(body, "rimSoft", false, "BORDER")
	line:SetPoint("TOPLEFT", body, "TOPLEFT", T.space.sm, -titleH)
	line:SetPoint("TOPRIGHT", body, "TOPRIGHT", -T.space.sm, -titleH)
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

-- Our medallion's art, a rounded square of MEDALLION px whose top left corner is x, y from
-- anchor's (default MEDAL_X / MEDAL_Y: the window's corner): our sliced fill on under
-- (BACKGROUND), the window's rim on over (OVERLAY, the window's rim colour) and our painted icon on over,
-- under the rim (ARTWORK, hidden: Kit.MedallionIcon shows it). Returns plate, rim, icon. For a
-- window that dresses its own medallion (the group finder's eye, the legacy window's shield).
function Kit.MedallionArt(under, over, anchor, x, y)
	local plate = under:CreateTexture(nil, "BACKGROUND")
	plate:SetTexture(MEDAL_MEDIA .. "medal_fill")
	Kit.Slice(plate)
	plate:SetVertexColor(T.RGBA("control"))
	plate:SetSize(MEDALLION, MEDALLION)
	plate:SetPoint("TOPLEFT", anchor, "TOPLEFT", x or MEDAL_X, y or MEDAL_Y)
	local rim = over:CreateTexture(nil, "OVERLAY")
	rim:SetTexture(MEDAL_MEDIA .. "medal_rim")
	Kit.Slice(rim)
	rim:SetVertexColor(T.RGBA("rim"))
	rim:SetAllPoints(plate)
	local inset = (MEDALLION - MEDAL_ICON) / 2
	local icon = over:CreateTexture(nil, "ARTWORK")
	icon:SetSize(MEDAL_ICON, MEDAL_ICON)
	icon:SetPoint("TOPLEFT", plate, "TOPLEFT", inset, -inset)
	icon:SetTexCoord(0, 1, 0, 1)
	icon:Hide()
	return plate, rim, icon
end

-- Our rounded-square mask (made on owner, over plate) on a picture shown in the medallion; nil
-- on a client without masks.
function Kit.MedallionMask(owner, picture, plate)
	if type(owner.CreateMaskTexture) ~= "function" or type(picture.AddMaskTexture) ~= "function" then return end
	local mask = owner:CreateMaskTexture()
	mask:SetTexture(MEDAL_MEDIA .. "medal_mask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
	mask:SetAllPoints(plate)
	picture:AddMaskTexture(mask)
	return mask
end

-- A game's picture (a texture of owner: a portrait, an avatar, a tabard's background) in the
-- medallion: PORTRAIT px at PORTRAIT_X / PORTRAIT_Y from plate's top left, the game's own mask
-- (gameMask, when given: its round CircleMask) taken off and our rounded square put on. For
-- pictures the game never anchors again (it only sets their texture).
function Kit.MedallionPicture(owner, picture, plate, gameMask)
	if not (IsFrame(picture) and picture:IsObjectType("Texture")) then return end
	picture:ClearAllPoints()
	picture:SetSize(PORTRAIT, PORTRAIT)
	picture:SetPoint("TOPLEFT", plate, "TOPLEFT", PORTRAIT_X, PORTRAIT_Y)
	if IsFrame(gameMask) and type(picture.RemoveMaskTexture) == "function" then
		picture:RemoveMaskTexture(gameMask)
	end
	return Kit.MedallionMask(owner, picture, plate)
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


--[[ Boxes ]]--

-- Our box around an icon (as the action buttons): the fill under it, the rim (returned) and a
-- gold rim on hover (HIGHLIGHT: shown by the game under the mouse); outset past the icon
-- (default Kit.OUTSET).
function Kit.IconBox(owner, region, outset)
	Around(Sliced(owner, "fill", "BACKGROUND", -8, "control"), region, outset)
	local rim = Around(Sliced(owner, "rim", "BORDER", -8, "rimSoft"), region, outset)
	Around(Sliced(owner, "rim", "HIGHLIGHT", 0, "rimStrong"), region, outset)
	return rim
end

-- A row's hover (one look for every row of ours): a soft gold wash and a gold rim over fill (our
-- row box), on owner's HIGHLIGHT layer (owner: the button that takes the mouse; the game shows
-- that layer while the mouse is over its click area, Kit.CoverRect's included).
function Kit.RowHover(owner, fill)
	local wash = Sliced(owner, "fill", "HIGHLIGHT", 0, "goldSoft")
	wash:SetAllPoints(fill)
	local rim = Sliced(owner, "rim", "HIGHLIGHT", 1, "rimStrong")
	rim:SetAllPoints(fill)
	return wash, rim
end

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

-- A bar fill's soft vertical gradient: (r, g, b) darkened by dim at the bottom, lifted toward
-- white by lift at the top (flat on a client without gradients). The status, timer and
-- profession bars' fills.
local function Lift(c, lift)
	return math.min(c + (1 - c) * lift, 1)
end
function Kit.GradientFill(fill, r, g, b, lift, dim)
	local low = 1 - dim
	if fill.SetGradient and CreateColor then
		fill:SetGradient("VERTICAL", CreateColor(r * low, g * low, b * low, 1),
			CreateColor(Lift(r, lift), Lift(g, lift), Lift(b, lift), 1))
	else
		fill:SetVertexColor(r, g, b, 1)
	end
end

--[[ Rounded bars: the one look of every bar (a dark track, a rounded fill with a soft gradient
	and a faint highlight line along its top) ]]--

Kit.BAR_LIFT, Kit.BAR_DIM, Kit.BAR_GLOSS = 0.12, 0.3, 0.1 -- the fill's gradient and highlight line
Kit.SPARK_WIDTH, Kit.SPARK_ALPHA = 1, 0.85 -- a spark on the fill's end: thin, in the accent

local fillRefs = setmetatable({}, {__mode = "k"}) -- a game fill region -> our fill over it
local holdFill = setmetatable({}, {__mode = "k"}) -- ... -> true while ours stands in for it
local followed = setmetatable({}, {__mode = "k"}) -- ... -> its SetAlpha and Show / Hide followed

local function HoldFill(region, alpha)
	if holdFill[region] and alpha ~= 0 then region:SetAlpha(0) end
end

-- ours shown with the game's region (the game hides its fill at 0: a texture at width 0 would
-- show at its full size)
local function SyncFillShown(region)
	local refs = fillRefs[region]
	if not (refs and refs.region == region) then return end
	local shown = refs.ours and region:IsShown() and true or false
	refs.fill:SetShown(shown)
	refs.gloss:SetShown(shown)
end

-- ours (true) or the game's (false) fill on show
local function Stand(refs, ours)
	refs.ours = ours
	local region = refs.region
	if not region then
		refs.fill:Hide()
		refs.gloss:Hide()
		return
	end
	holdFill[region] = ours or nil
	region:SetAlpha(ours and 0 or 1)
	SyncFillShown(region)
end

-- Our rounded fill and its highlight line on owner (layer, sublevel: under the bar's texts and
-- rim); placed over a game fill region with Kit.RoundFillOn, painted with Kit.PaintRoundFill.
function Kit.RoundFill(owner, layer, sublevel)
	layer, sublevel = layer or "ARTWORK", sublevel or 1
	local fill = Sliced(owner, "fill", layer, sublevel)
	fill:Hide()
	local gloss = owner:CreateTexture(nil, layer, nil, sublevel + 1)
	gloss:SetColorTexture(1, 1, 1, Kit.BAR_GLOSS)
	gloss:SetHeight(1)
	gloss:SetPoint("TOPLEFT", fill, "TOPLEFT", 3, -1)
	gloss:SetPoint("TOPRIGHT", fill, "TOPRIGHT", -3, -1)
	gloss:Hide()
	return {fill = fill, gloss = gloss}
end

-- Ours over region: the game's fill now (a StatusBar's fill texture, a progress bar's Fill),
-- held at alpha 0 under it. Ours takes its rect by anchors, so the bar's value is never read
-- (it may be secret); a reversed fill comes along. Again after the game may have made a new one.
function Kit.RoundFillOn(refs, region)
	local old = refs.region
	if old and old ~= region then
		holdFill[old] = nil
		old:SetAlpha(1)
	end
	if not IsFrame(region) then
		refs.region = nil
		Stand(refs, false)
		return
	end
	refs.region = region
	fillRefs[region] = refs
	if not followed[region] then
		followed[region] = true
		hooksecurefunc(region, "SetAlpha", HoldFill)
		for _, method in ipairs({"Show", "Hide", "SetShown"}) do
			if type(region[method]) == "function" then hooksecurefunc(region, method, SyncFillShown) end
		end
	end
	refs.fill:ClearAllPoints()
	refs.fill:SetAllPoints(region)
	Stand(refs, not refs.secret) -- (a secret colour last: the game's stays)
end

-- the game's fill back and ours hidden (a state the game draws itself: the empowered cast)
function Kit.RoundFillOff(refs)
	Stand(refs, false)
end

-- Our fill in (r, g, b) with the soft gradient, painted again only when the colour changes. A
-- secret colour is never handled: the game's fill shows (flat, in its colour) until a readable one.
function Kit.PaintRoundFill(refs, r, g, b)
	if F.IsSecret(r) or F.IsSecret(g) or F.IsSecret(b) or type(r) ~= "number" then
		refs.r, refs.secret = nil, true
		if refs.region then Stand(refs, false) end
		return
	end
	refs.secret = false
	if refs.region and not refs.ours then Stand(refs, true) end
	if refs.r == r and refs.g == g and refs.b == b then return end
	refs.r, refs.g, refs.b = r, g, b
	Kit.GradientFill(refs.fill, r, g, b, Kit.BAR_LIFT, Kit.BAR_DIM)
end

-- A thin spark of ours on the right end of a game fill region (shown by the caller).
function Kit.FillSpark(owner, region, sublevel)
	local spark = owner:CreateTexture(nil, "OVERLAY", nil, sublevel or 6)
	spark:SetColorTexture(T.RGBA("accent", Kit.SPARK_ALPHA))
	spark:SetWidth(Kit.SPARK_WIDTH)
	spark:SetPoint("TOP", region, "TOPRIGHT", 0, 0)
	spark:SetPoint("BOTTOM", region, "BOTTOMRIGHT", 0, 0)
	spark:Hide()
	return spark
end

-- A medallion's icon: our painted icon shown, the game's portrait (when given) held at alpha 0
-- under it; without a name ours hidden and the portrait back. name: a tab icon of Media/Tabs,
-- or a path from the addon's folder holding a slash ("Media/Micro/micro_guild", "Hub/Media/icon").
function Kit.MedallionIcon(icon, name, portrait)
	if name then
		local path = name:find("[/\\]") and name:gsub("/", "\\") or ("Media\\Tabs\\" .. name)
		icon:SetTexture(F.media .. path, nil, nil, "TRILINEAR")
		icon:Show()
	else
		icon:Hide()
	end
	if IsFrame(portrait) then portrait:SetAlpha(name and 0 or 1) end
end

-- A large side tab (LargeSideTabButtonTemplate: Background, SelectedTexture, TabGlow,
-- HighlightTexture, Icon) as our bookmark at the window's right edge (Kit.SideTabBox), with our
-- painted icon iconName when given; paint(tab) paints it now and after each SetChecked (the
-- game shows SelectedTexture there: read it, faded). parts[tab] = the box.
function Kit.LargeSideTab(tab, iconName, paint)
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
		local above
		Each(function(tab)
			if tab:IsProtected() then return end
			tab:ClearAllPoints()
			if above then
				tab:SetPoint("TOPLEFT", above, "BOTTOMLEFT", 0, -SIDE_TAB_GAP)
			else
				tab:SetPoint("TOPLEFT", window, "TOPRIGHT", 0, SIDE_TAB_TOP)
			end
			tab:SetSize(Kit.SIDE_TAB_WIDTH, Kit.SIDE_TAB_HEIGHT)
			above = tab
		end)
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

-- Our box (the control style) under the game's check box; a check mark drawn from an atlas
-- (checkmark-minimal) goes to the accent, a file one (the "at war" sword) keeps its colours.
function Kit.Check(button)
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
	end
	parts[button] = fill
end


--[[ Buttons ]]--

-- Our raised box on a button: fill (returned), a soft rim, a strong rim on hover; over the whole
-- button, or a size x size square in its middle.
function Kit.ButtonBox(button, fillColor, rimColor, size)
	local fill = Sliced(button, "fill", "BACKGROUND", -8, fillColor or "raised")
	if size then
		fill:SetSize(size, size)
		fill:SetPoint("CENTER")
	else
		fill:SetAllPoints(button)
	end
	Sliced(button, "rim", "BORDER", -8, rimColor or "rimSoft"):SetAllPoints(fill)
	Sliced(button, "rim", "HIGHLIGHT", 0, "rimStrong"):SetAllPoints(fill)
	return fill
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

-- A page arrow (its four state textures faded) as our square box of size with a chevron pointing
-- direction. parts[button] = the chevron; Kit.PaintPageButton greys it while disabled.
function Kit.PageButton(button, direction, size)
	if not IsFrame(button) or parts[button] then return end
	Kit.Fade(button:GetNormalTexture())
	Kit.Fade(button:GetPushedTexture())
	Kit.Fade(button:GetDisabledTexture())
	Kit.Fade(button:GetHighlightTexture())
	local fill = Kit.ButtonBox(button, nil, nil, size)
	local chevron = Glyph(button, "chevron", 10, "OVERLAY", 1, "text")
	chevron:SetPoint("CENTER", fill)
	Kit.PointChevron(chevron, direction)
	parts[button] = chevron
	return chevron
end

function Kit.PaintPageButton(button)
	local chevron = IsFrame(button) and parts[button]
	if not IsFrame(chevron) then return end
	chevron:SetVertexColor(T.RGBA(button:IsEnabled() and "text" or "textDisabled"))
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

-- Our box over a search box, height high; its text in our small font unless keepFont. Repainted
-- from the box's own scripts: the template binds the SearchBoxTemplate_* globals into them by
-- value, so a hook on those globals misses the focus changes.
function Kit.SearchBox(box, height, keepFont)
	if not IsFrame(box) or parts[box] then return end
	Kit.Fade(box.Left)
	Kit.Fade(box.Right)
	Kit.Fade(box.Middle)
	Kit.Fade(box.searchIcon) -- (the game sets its vertex colour, never its alpha)
	local fill = Sliced(box, "fill", "BACKGROUND", -8)
	fill:SetPoint("LEFT", box, "LEFT", -5, 0) -- (where the game's art was: LEFT -5 to RIGHT 0)
	fill:SetPoint("RIGHT", box, "RIGHT", 0, 0)
	fill:SetHeight(height)
	local rim = Sliced(box, "rim", "BORDER", -8)
	rim:SetAllPoints(fill)
	local glyph = Kit.Glyph(box, "search", 10)
	glyph:SetPoint("LEFT", box, "LEFT", 2, 0) -- (the text starts 16 in)
	if IsFrame(box.Instructions) then
		box.Instructions:SetFontObject(T.font.Small)
		box.Instructions:SetTextColor(T.RGBA("textMuted"))
	end
	if not keepFont then box:SetFontObject(T.font.SmallText) end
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
