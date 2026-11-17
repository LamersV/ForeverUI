--[[
	ForeverUI - drawing primitives

	Every surface of the interface is one of these:
		Skin.Box(frame, style)      rounded fill + rim (nine-slice), painted by state
		Skin.Window(frame)          the window body: shadow, dark gradient, gold rim
		Skin.Line(parent, color)    a 1-pixel line (crisp at any UI scale)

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
	ghost = {
		normal = {"none", "none"}, hover = {"hover", "none"},
		pressed = {"pressed", "none"}, disabled = {"none", "none"},
	},
	control = { -- inputs, dropdowns, check boxes, the slider's value
		normal = {"control", "edge"}, hover = {"control", "edgeHover"},
		focus = {"control", "accent"}, disabled = {"control", "line"},
		checked = {"accent", "accent"}, checkedHover = {"accent", "text"},
		checkedDisabled = {"raised", "line"}, -- (a dark box would hide behind its grey mark)
	},
	card = {normal = {"surface", "edge"}},
	selected = {normal = {"accentSoft", "none"}, hover = {"accentSoft", "none"}},
	row = {normal = {"none", "none"}, hover = {"goldSoft", "none"}},
}

local function Slice(texture, margin)
	if texture.SetTextureSliceMargins then
		texture:SetTextureSliceMargins(margin, margin, margin, margin)
		if Enum.UITextureSliceMode then
			texture:SetTextureSliceMode(Enum.UITextureSliceMode.Stretched)
		end
		return true
	end
end

-- A theme texture on a region of frame, nine-sliced.
local function SlicedTexture(frame, file, layer, sublevel, margin)
	local texture = frame:CreateTexture(nil, layer, nil, sublevel)
	texture:SetTexture(T.Texture(file))
	if not Slice(texture, margin) and file == "fill" then
		texture:SetColorTexture(1, 1, 1, 1) -- (no nine-slice on this client: square corners)
	end
	return texture
end

-- Rounded fill and rim on frame (frame.fuiFill, frame.fuiRim), painted with style's normal state.
function Skin.Box(frame, style, inset)
	local fill = SlicedTexture(frame, "fill", "BACKGROUND", -6, SLICE)
	local rim = SlicedTexture(frame, "rim", "BORDER", 1, SLICE)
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
function Skin.Shadow(frame, alpha)
	local shadow = frame:CreateTexture(nil, "BACKGROUND", nil, -8)
	shadow:SetTexture(T.Texture("shadow"))
	Slice(shadow, T.slice.shadow)
	local spread = T.shadowSpread
	shadow:SetPoint("TOPLEFT", -spread, spread)
	shadow:SetPoint("BOTTOMRIGHT", spread, -spread)
	shadow:SetVertexColor(T.RGBA("shadow", alpha or 0.9))
	frame.fuiShadow = shadow
	return shadow
end

-- A window's body: shadow, a dark vertical gradient and the thin gold rim.
function Skin.Window(frame)
	Skin.Shadow(frame)
	local fill = SlicedTexture(frame, "fill", "BACKGROUND", -6, SLICE)
	fill:SetAllPoints()
	local top, bottom = T.color.windowTop, T.color.window
	fill:SetGradient("VERTICAL", CreateColor(bottom[1], bottom[2], bottom[3], bottom[4]),
		CreateColor(top[1], top[2], top[3], top[4]))
	local rim = SlicedTexture(frame, "rim", "BORDER", 1, SLICE)
	rim:SetAllPoints()
	rim:SetVertexColor(T.RGBA("rim"))
	frame.fuiFill, frame.fuiRim = fill, rim
	return fill, rim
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

-- A theme icon (Theme/Media) tinted with a colour token.
function Skin.Icon(parent, file, size, color, layer)
	local icon = parent:CreateTexture(nil, layer or "ARTWORK")
	icon:SetTexture(T.Texture(file))
	icon:SetSize(size, size)
	icon:SetVertexColor(T.RGBA(color or "text"))
	return icon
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
