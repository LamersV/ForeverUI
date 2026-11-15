--[[
	ForeverUI - fonts

	Font objects of our own, made from the game's font for the client's language (Friz
	Quadrata on Latin clients), so the look stays WoW's and no Blizzard font object is
	changed. Each has a size, a colour token and a soft shadow:

		ForeverUIFontTitle      16  title    window titles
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
	{"Title", base, 16, "title"},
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

-- A font string in a theme font: T.Text(parent, "Body", layer).
function T.Text(parent, key, layer)
	local text = parent:CreateFontString(nil, layer or "OVERLAY")
	text:SetFontObject(T.font[key or "Body"])
	text:SetWordWrap(false)
	return text
end
