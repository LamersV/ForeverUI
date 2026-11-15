--[[
	ForeverUI - fonts

	Font objects of our own, made from the game's font for the client's language (Friz
	Quadrata on Latin clients), so the look stays WoW's and no Blizzard font object is
	changed. Each has a size, a colour token and a soft shadow:

		ForeverUIFontTitle      14  title    window titles (one size everywhere)
		ForeverUIFontHeading    13  title    section headings
		ForeverUIFontBody       12  text     labels, buttons, values
		ForeverUIFontBodyMuted  12  muted    secondary labels
		ForeverUIFontSmall      11  muted    notes, hints, descriptions
		ForeverUIFontSmallText  11  text     dense lists
		ForeverUIFontNumber     12  text     numbers (ARIALN: narrow, tabular)
		ForeverUIFontDisabled   12  disabled
--]]

local _, F = ...
local T = F.Theme

local base = (GameFontNormal and GameFontNormal:GetFont()) or STANDARD_TEXT_FONT
local numbers = "Fonts\\ARIALN.TTF"

local SPECS = {
	{"Title", base, 14, "title"},
	{"Heading", base, 13, "title"},
	{"Body", base, 12, "text"},
	{"BodyMuted", base, 12, "textMuted"},
	{"Small", base, 11, "textMuted"},
	{"SmallText", base, 11, "text"},
	{"Number", numbers, 12, "text"},
	{"Disabled", base, 12, "textDisabled"},
}

T.font = {}

for _, spec in ipairs(SPECS) do
	local key, path, size, color = spec[1], spec[2], spec[3], spec[4]
	local font = CreateFont("ForeverUIFont" .. key)
	font:SetFont(path, size, "")
	font:SetTextColor(T.RGBA(color))
	font:SetShadowColor(0, 0, 0, 0.9)
	font:SetShadowOffset(1, -1)
	font:SetJustifyH("LEFT")
	T.font[key] = font
end

-- Small numbers over an icon (stack counts, key bindings, item levels, costs): the game's own
-- recipe for them (ARIALN with a thin outline, as NumberFontNormal), at a whole size no smaller
-- than T.ICON_TEXT_MIN, no shadow under the outline (the two edges together read as a smear)
-- and on the pixel grid (a text between two pixels is drawn blurred).
T.ICON_TEXT_MIN = 11
function T.IconText(text, size, flags)
	if not (text and text.SetFont) then return end
	size = math.floor((tonumber(size) or 12) + 0.5)
	if size < T.ICON_TEXT_MIN then size = T.ICON_TEXT_MIN end
	text:SetFont(numbers, size, flags or "OUTLINE")
	text:SetShadowOffset(0, 0)
	text:SetShadowColor(0, 0, 0, 0)
	if text.SetSnapToPixelGrid then
		text:SetSnapToPixelGrid(true)
		if text.SetTexelSnappingBias then text:SetTexelSnappingBias(0) end
	end
	return text
end

-- Small text kept sharp: a font file at size with no outline (at small sizes an outline smears
-- into blurry glyphs), a full shadow, on whole screen pixels. The look of the bars', the
-- auras' and the meters' small texts.
function T.SharpText(text, path, size)
	if not (text and text.SetFont and path) then return end
	text:SetFont(path, size, "")
	text:SetShadowColor(0, 0, 0, 1)
	text:SetShadowOffset(1, -1)
	if text.SetSnapToPixelGrid then
		text:SetSnapToPixelGrid(true)
		if text.SetTexelSnappingBias then text:SetTexelSnappingBias(0) end
	end
	return text
end

-- T.IconText at a size kept on screen: a text whose owner is scaled down (a smaller action bar:
-- Edit Mode's icon size scales the bar) is made larger by as much, so it shows as large as on
-- a full-size bar (at most ICON_TEXT_GROW times its size). Fitted again when the scale may have
-- changed (Edit Mode, the UI scale, the screen size).
local ICON_TEXT_GROW = 1.8
local fixedTexts = setmetatable({}, {__mode = "k"}) -- text -> {size, flags}

local function Fit(text, spec)
	local owner = text:GetParent()
	local ratio = owner and owner.GetEffectiveScale and UIParent and owner:GetEffectiveScale() / UIParent:GetEffectiveScale()
	local size = spec[1]
	if type(ratio) == "number" and ratio > 0 and ratio < 1 then
		size = math.min(size / ratio, size * ICON_TEXT_GROW)
	end
	T.IconText(text, size, spec[2])
end

function T.IconTextFixed(text, size, flags)
	if not (text and text.SetFont) then return end
	local spec = {tonumber(size) or 12, flags}
	fixedTexts[text] = spec
	Fit(text, spec)
	return text
end

local refitQueued
local function Refit()
	refitQueued = false
	for text, spec in pairs(fixedTexts) do Fit(text, spec) end
end
local function QueueRefit()
	if refitQueued or not C_Timer then return end
	refitQueued = true
	C_Timer.After(0.2, Refit) -- (after the layout settles)
end
for _, event in ipairs({"PLAYER_ENTERING_WORLD", "EDIT_MODE_LAYOUTS_UPDATED", "UI_SCALE_CHANGED", "DISPLAY_SIZE_CHANGED"}) do
	F:RegisterEvent(event, QueueRefit)
end
if EventRegistry and EventRegistry.RegisterCallback then
	EventRegistry:RegisterCallback("EditMode.Exit", QueueRefit, fixedTexts)
end

-- A dark tag behind an icon text (a coloured number, mana blue or an item's quality, on a busy
-- icon: the tag gives it the contrast), as wide as the text with a little air; owner: the
-- region's parent (default the text's). The caller shows / hides it with the text.
T.ICON_TAG_ALPHA = 0.7
function T.IconTag(text, owner)
	local tag = (owner or text:GetParent()):CreateTexture(nil, "OVERLAY", nil, -1)
	tag:SetColorTexture(0, 0, 0, T.ICON_TAG_ALPHA)
	tag:SetPoint("TOPLEFT", text, "TOPLEFT", -2, 1)
	tag:SetPoint("BOTTOMRIGHT", text, "BOTTOMRIGHT", 2, -1)
	return tag
end

-- A font string in a theme font: T.Text(parent, "Body", layer).
function T.Text(parent, key, layer)
	local text = parent:CreateFontString(nil, layer or "OVERLAY")
	text:SetFontObject(T.font[key or "Body"])
	text:SetWordWrap(false)
	return text
end
