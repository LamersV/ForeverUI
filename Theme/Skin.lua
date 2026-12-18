--[[
	ForeverUI - drawing primitives

	The one implementation of every surface, for our frames and the game's alike. Nothing here
	writes a field on the frame it draws on (the game's frames are dressed too): what is made
	is returned. Skin.Box / Skin.SetState and Skin.Window (fuiFill / fuiRim) are the exception,
	for frames of our own only.

		Skin.Slice(texture, margin)                  the art's nine-slice margins on a texture
		Skin.Sliced(owner, file, layer, sub, color)  a theme texture (Theme/Media), nine-sliced
		Skin.Around(texture, region, outset)         texture over region, outset past its edges
		Skin.Glyph(owner, file, size, layer, sub, color)   a theme icon, not sliced
		Skin.Panel(owner, opts)                      rounded fill + rim (a card, a box): fill, rim
		Skin.IconBox(owner, region, outset)          the box around an icon, gold rim on hover
		Skin.RowHover(owner, fill)                   a row's hover: gold wash and gold rim
		Skin.Box(frame, style)                       a widget's fill + rim, painted by state
		Skin.Window(frame)                           the window body: shadow, dark gradient, gold rim
		Skin.Shadow(frame, alpha)                    a soft shadow around frame: the texture
		Skin.Line(parent, color)                     a 1-pixel line (crisp at any UI scale)

	Theme/Medallion.lua (the window medallion) and Theme/Bars.lua (the rounded bar fill) build
	on these. Blizzard/Window.lua (F.SkinKit) re-exports them for the skins of the game's
	windows and adds what only those need (fading the game's art, following its redraws).

	Styles: a style maps each state of a control to {fill colour, rim colour} tokens. Widgets
	call Skin.SetState(frame, state) on hover, press, focus, check... and never pick a colour
	themselves.
--]]

local _, F = ...
local T = F.Theme

local Skin = {}
T.Skin = Skin

local SLICE = T.slice.box

-- state -> {fill token, rim token}; a missing state falls back to "normal"
Skin.styles = {
	button = {
		normal = {"raised", "rimSoft"}, hover = {"hover", "rimStrong"},
		pressed = {"pressed", "rimStrong"}, disabled = {"raised", "line"},
	},
	primary = {
		normal = {"primary", "rim"}, hover = {"primaryHover", "rimStrong"},
		pressed = {"primaryPressed", "rimStrong"}, disabled = {"raised", "line"},
	},
	danger = { -- the main action when it destroys (UI.Confirm with danger = true)
		normal = {"dangerFill", "dangerSoft"}, hover = {"dangerHover", "danger"},
		pressed = {"dangerPressed", "danger"}, disabled = {"raised", "line"},
	},
	ghost = {
		normal = {"none", "none"}, hover = {"hover", "none"},
		pressed = {"pressed", "none"}, disabled = {"none", "none"},
	},
	control = { -- inputs, dropdowns, check boxes, the slider's value
		normal = {"control", "edge"}, hover = {"control", "edgeHover"},
		pressed = {"control", "edgeHover"}, -- (held down: the rim stays lit, as on a button)
		focus = {"control", "accent"}, disabled = {"control", "line"},
		checked = {"accent", "accent"}, checkedHover = {"accent", "text"},
		checkedDisabled = {"raised", "line"}, -- (a dark box would hide behind its grey mark)
	},
	card = {normal = {"surface", "edge"}},
	-- a card that is a whole option and lights up under the mouse (muted: one already taken);
	-- the dialogue window's gossip options
	cardRow = {normal = {"surface", "edge"}, hover = {"hover", "edgeHover"}, pressed = {"pressed", "edgeHover"}},
	cardRowMuted = {normal = {"control", "line"}, hover = {"hover", "edgeHover"}, pressed = {"pressed", "edgeHover"}},
	selected ={normal = {"accentSoft", "none"}, hover = {"accentSoft", "none"}, pressed = {"accentSoft", "none"}},
	row = {normal = {"none", "none"}, hover = {"goldSoft", "none"}, pressed = {"goldSoft", "none"}},
}

--[[ Textures ]]--

-- The art's nine-slice margins on a texture (its corners kept, the rest stretched; margin: the
-- art's own, the box's by default). False on a client without nine-slice.
function Skin.Slice(texture, margin)
	if not texture.SetTextureSliceMargins then return false end
	margin = margin or SLICE
	texture:SetTextureSliceMargins(margin, margin, margin, margin)
	if Enum.UITextureSliceMode then
		texture:SetTextureSliceMode(Enum.UITextureSliceMode.Stretched)
	end
	return true
end

-- A theme texture (Theme/Media: "fill", "rim"...) on owner, nine-sliced, tinted with a colour
-- token when given. Not placed: the caller anchors it.
function Skin.Sliced(owner, file, layer, sublevel, color)
	local texture = owner:CreateTexture(nil, layer, nil, sublevel)
	texture:SetTexture(T.Texture(file))
	if not Skin.Slice(texture) and file == "fill" then
		texture:SetColorTexture(1, 1, 1, 1) -- (no nine-slice on this client: square corners)
	end
	if color then texture:SetVertexColor(T.RGBA(color)) end
	return texture
end
local Sliced = Skin.Sliced

-- texture over region, outset (default Skin.OUTSET) past each edge.
Skin.OUTSET = 2
Skin.CROP = 0.08 -- an icon's border cropped off (the game's icons have a dark one)
function Skin.Around(texture, region, outset)
	outset = outset or Skin.OUTSET
	texture:SetPoint("TOPLEFT", region, "TOPLEFT", -outset, outset)
	texture:SetPoint("BOTTOMRIGHT", region, "BOTTOMRIGHT", outset, -outset)
	return texture
end
local Around = Skin.Around

-- A theme icon (check, close, chevron...) of size, tinted with a colour token when given.
function Skin.Glyph(owner, file, size, layer, sublevel, color)
	local icon = owner:CreateTexture(nil, layer or "OVERLAY", nil, sublevel)
	icon:SetTexture(T.Texture(file))
	icon:SetSize(size, size)
	if color then icon:SetVertexColor(T.RGBA(color)) end
	return icon
end

-- A glyph that brightens under the mouse (a collapse sign, a stepper's chevron, a title button's
-- cross): one copy at rest (OVERLAY, color, default "textMuted") and a brighter one on owner's
-- HIGHLIGHT layer (hover, default "text"), a sublevel above. Both centred on anchor (default
-- owner; false: not placed, the caller places them). Returns rest, bright.
function Skin.HoverGlyph(owner, file, size, color, hover, anchor, sublevel)
	sublevel = sublevel or 0
	local rest = Skin.Glyph(owner, file, size, "OVERLAY", sublevel, color or "textMuted")
	local bright = Skin.Glyph(owner, file, size, "HIGHLIGHT", sublevel + 1, hover or "text")
	if anchor ~= false then
		rest:SetPoint("CENTER", anchor or owner)
		bright:SetPoint("CENTER", anchor or owner)
	end
	return rest, bright
end


--[[ Boxes ]]--

-- A rounded fill and rim on owner: a card (the default look), an inset, a track. Returns fill, rim.
--	opts.fill, opts.rim   colour tokens ("surface", "edge")
--	opts.region           what it covers (default owner), opts.outset past its edges (default 0);
--	                      or opts.insets = {left, top, right, bottom} inside it
--	opts.layer / opts.sublevel   the fill's (BACKGROUND, -8); the rim on BORDER at the same sublevel
--	                      unless opts.rimLayer / opts.rimSublevel
-- The rim follows the fill: re-anchor the fill and both move.
function Skin.Panel(owner, opts)
	opts = opts or {}
	local sublevel = opts.sublevel or -8
	local fill = Sliced(owner, "fill", opts.layer or "BACKGROUND", sublevel, opts.fill or "surface")
	local region, insets = opts.region or owner, opts.insets
	if insets then
		fill:SetPoint("TOPLEFT", region, "TOPLEFT", insets[1] or 0, -(insets[2] or 0))
		fill:SetPoint("BOTTOMRIGHT", region, "BOTTOMRIGHT", -(insets[3] or 0), insets[4] or 0)
	else
		Around(fill, region, opts.outset or 0)
	end
	local rim = Sliced(owner, "rim", opts.rimLayer or "BORDER", opts.rimSublevel or sublevel, opts.rim or "edge")
	rim:SetAllPoints(fill)
	return fill, rim
end

-- Our box around an icon (as the action buttons): the fill under it, the rim (returned) and a
-- gold rim on hover (HIGHLIGHT: shown by the game under the mouse); outset past the icon
-- (default Skin.OUTSET).
function Skin.IconBox(owner, region, outset)
	Around(Sliced(owner, "fill", "BACKGROUND", -8, "control"), region, outset)
	local rim = Around(Sliced(owner, "rim", "BORDER", -8, "rimSoft"), region, outset)
	Around(Sliced(owner, "rim", "HIGHLIGHT", 0, "rimStrong"), region, outset)
	return rim
end

-- A row's hover (one look for every row): a soft gold wash and a gold rim over fill (the row's
-- box), on owner's HIGHLIGHT layer (owner: the button that takes the mouse).
function Skin.RowHover(owner, fill)
	local wash = Sliced(owner, "fill", "HIGHLIGHT", 0, "goldSoft")
	wash:SetAllPoints(fill)
	local rim = Sliced(owner, "rim", "HIGHLIGHT", 1, "rimStrong")
	rim:SetAllPoints(fill)
	return wash, rim
end

-- Rounded fill and rim on frame (frame.fuiFill, frame.fuiRim), painted with style's normal state.
-- For our own widgets (it keeps its state on the frame).
function Skin.Box(frame, style, inset)
	local fill = Sliced(frame, "fill", "BACKGROUND", -6)
	local rim = Sliced(frame, "rim", "BORDER", 1)
	inset = inset or 0
	fill:SetPoint("TOPLEFT", inset, -inset)
	fill:SetPoint("BOTTOMRIGHT", -inset, inset)
	rim:SetAllPoints(fill)
	frame.fuiFill, frame.fuiRim = fill, rim
	frame.fuiStyle = Skin.styles[style] or Skin.styles.button
	Skin.SetState(frame, "normal")
	return fill, rim
end

-- Paints frame's box with a state of its style.
function Skin.SetState(frame, state)
	local style = frame.fuiStyle
	if not style then return end
	local colors = style[state] or style.normal
	frame.fuiState = state
	frame.fuiFill:SetVertexColor(T.RGBA(colors[1]))
	frame.fuiRim:SetVertexColor(T.RGBA(colors[2]))
end

function Skin.SetStyle(frame, style)
	frame.fuiStyle = Skin.styles[style] or frame.fuiStyle
	Skin.SetState(frame, frame.fuiState or "normal")
end

-- A soft shadow around frame, reaching T.shadowSpread (20) past its edges: the art's shape
-- starts 20 px inside the texture, so the texture sits 20 px out and the shape meets the frame.
-- Returns the texture (nothing written on frame: it may be one of the game's).
function Skin.Shadow(frame, alpha)
	local shadow = frame:CreateTexture(nil, "BACKGROUND", nil, -8)
	shadow:SetTexture(T.Texture("shadow"))
	Skin.Slice(shadow, T.slice.shadow)
	local spread = T.shadowSpread
	shadow:SetPoint("TOPLEFT", -spread, spread)
	shadow:SetPoint("BOTTOMRIGHT", spread, -spread)
	shadow:SetVertexColor(T.RGBA("shadow", alpha or 0.9))
	return shadow
end

-- A window's body: shadow, a dark vertical gradient and the thin gold rim. Returns fill, rim, shadow.
function Skin.Window(frame)
	local shadow = Skin.Shadow(frame)
	local fill = Sliced(frame, "fill", "BACKGROUND", -6)
	fill:SetAllPoints()
	local top, bottom = T.color.windowTop, T.color.window
	fill:SetGradient("VERTICAL", CreateColor(bottom[1], bottom[2], bottom[3], bottom[4]),
		CreateColor(top[1], top[2], top[3], top[4]))
	local rim = Sliced(frame, "rim", "BORDER", 1)
	rim:SetAllPoints()
	rim:SetVertexColor(T.RGBA("rim"))
	frame.fuiFill, frame.fuiRim = fill, rim
	return fill, rim, shadow
end

-- A 1-pixel line. vertical: a column instead of a row.
-- The thickness is one physical pixel, never less (PixelUtil's minimum: at a small UI scale a
-- rounded size can reach 0 and the line vanishes). A pixel's size in UI units changes with the
-- UI scale and the screen, so every line made is kept (weakly: a line that goes away is
-- forgotten) and sized again after either changes.
local lines = setmetatable({}, {__mode = "k"}) -- line -> vertical

local function Thickness(line, vertical)
	if PixelUtil then
		if vertical then PixelUtil.SetWidth(line, 1, 1) else PixelUtil.SetHeight(line, 1, 1) end
	elseif vertical then
		line:SetWidth(1)
	else
		line:SetHeight(1)
	end
end

function Skin.Line(parent, color, vertical, layer)
	local line = parent:CreateTexture(nil, layer or "ARTWORK")
	line:SetColorTexture(T.RGBA(color or "line"))
	vertical = vertical and true or false
	Thickness(line, vertical)
	lines[line] = vertical
	return line
end

if PixelUtil then
	local queued
	local function Resize()
		queued = false
		for line, vertical in pairs(lines) do Thickness(line, vertical) end
	end
	-- (after the layout settles: the new scale is read from the line's effective scale)
	local function QueueResize()
		if queued or not C_Timer then return end
		queued = true
		C_Timer.After(0.2, Resize)
	end
	F:RegisterEvent("UI_SCALE_CHANGED", QueueResize)
	F:RegisterEvent("DISPLAY_SIZE_CHANGED", QueueResize)
end

-- A soft halo behind a region (focus, hover); hidden until shown.
function Skin.Glow(frame, color, spread)
	local glow = frame:CreateTexture(nil, "BACKGROUND", nil, -7)
	glow:SetTexture(T.Texture("glow"))
	spread = spread or 6
	glow:SetPoint("TOPLEFT", -spread, spread)
	glow:SetPoint("BOTTOMRIGHT", spread, -spread)
	glow:SetVertexColor(T.RGBA(color or "accent", 0.35))
	glow:SetBlendMode("ADD")
	glow:Hide()
	return glow
end
