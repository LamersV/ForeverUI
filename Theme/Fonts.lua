--[[
	ForeverUI - fonts

	Font objects of our own, made from the game's font for the client's language (Friz
	Quadrata on Latin clients), so the look stays WoW's and no Blizzard font object is
	changed. Each is a font family (Blizzard's faces draw the Cyrillic, Korean and Chinese
	letters our file lacks) with a size, a colour token and a soft shadow:

		ForeverUIFontTitle      14  title    window titles (one size everywhere)
		ForeverUIFontHeading    13  title    section headings
		ForeverUIFontBody       12  text     labels, buttons, values
		ForeverUIFontBodyMuted  12  muted    secondary labels
		ForeverUIFontSmall      11  muted    notes, hints, descriptions
		ForeverUIFontSmallText  11  text     dense lists
		ForeverUIFontSmallTitle 11  title    a small gold title (a block of a card, a page's name)
		ForeverUIFontNumber     12  text     numbers (ARIALN: narrow, tabular)
		ForeverUIFontDisabled   12  disabled
		ForeverUIFontReading    14  text     reading: the dialogue's speech and options, a book's text
		ForeverUIFontReadingTitle 18 title   reading: a quest's or a book's title
		ForeverUIFontCaps       12  rim      a small section title in capitals (the dialogue)
		ForeverUIFontKeyCap     11  muted    a key's name on its cap (ARIALN)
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
	{"SmallTitle", base, 11, "title"},
	{"Number", numbers, 12, "text"},
	{"Disabled", base, 12, "textDisabled"},
	-- reading (the dialogue window, the book): a little larger, with room between the lines
	{"Reading", base, 14, "text", 4},
	{"ReadingTitle", base, 18, "title", 3},
	{"Caps", base, 12, "rim"}, -- a small section title in capitals (the dialogue's sections)
	{"KeyCap", numbers, 11, "textMuted"}, -- a key's name on its cap ("Space", "Esc", "Tab")
}

T.font = {}

-- Font families: the game draws a whole string with one member of a family, picked by its
-- letters. A font made with SetFont(file) has only that file, so a Russian, Korean or Chinese
-- name (a group member, a chat line, a meter row) would show as boxes on a Latin client. Each
-- font is a family instead: our file for Latin text (and for the client's own alphabet, which
-- that file has), Blizzard's own face for the others. The alphabets and files are the ones the
-- game's font families use (as FlareUI's Core.lua lists them).
local ALPHABETS = {"roman", "russian", "korean", "simplifiedchinese", "traditionalchinese"}
local STOCK = {
	russian = "Fonts\\FRIZQT___CYR.TTF", korean = "Fonts\\2002.TTF",
	simplifiedchinese = "Fonts\\ARKai_T.ttf", traditionalchinese = "Fonts\\blei00d.TTF",
}
local CLIENT_ALPHABET = ({koKR = "korean", zhCN = "simplifiedchinese", zhTW = "traditionalchinese", ruRU = "russian"})[GetLocale()]
local CYRILLIC = {["fonts\\frizqt___cyr.ttf"] = true, ["fonts\\arialn.ttf"] = true} -- files with the Russian alphabet (lower case)

-- The file an alphabet's member draws with: ours where it has those letters, else Blizzard's.
local function MemberFile(alphabet, path)
	if alphabet == "roman" or alphabet == CLIENT_ALPHABET then return path end
	if alphabet == "russian" and CYRILLIC[path:lower():gsub("/", "\\")] then return path end
	return STOCK[alphabet]
end

-- A font object named name: a family where the client has them, else a plain font. Returns
-- the object and whether it is a family.
local function NewFont(name, path, size, flags)
	flags = flags or ""
	if CreateFontFamily then
		local members = {}
		for _, alphabet in ipairs(ALPHABETS) do
			members[#members + 1] = {alphabet = alphabet, file = MemberFile(alphabet, path), height = size, flags = flags}
		end
		local ok, family = pcall(CreateFontFamily, name, members)
		if ok and family then return family, true end
	end
	local font = CreateFont(name)
	font:SetFont(path, size, flags)
	return font, false
end

for _, spec in ipairs(SPECS) do
	local key, path, size, color = spec[1], spec[2], spec[3], spec[4]
	local font = NewFont("ForeverUIFont" .. key, path, size)
	font:SetTextColor(T.RGBA(color))
	font:SetShadowColor(0, 0, 0, 0.9)
	font:SetShadowOffset(1, -1)
	font:SetJustifyH("LEFT")
	if spec[5] then font:SetSpacing(spec[5]) end -- (the space between the lines, the reading fonts')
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

-- One family per file and size for T.SharpText, shared by every text of that look (false: the
-- client could not make it; plain SetFont then).
local sharpFonts, sharpCount = {}, 0
local function SharpFont(path, size)
	local key = path .. "|" .. size
	local font = sharpFonts[key]
	if font == nil then
		sharpCount = sharpCount + 1
		local made, isFamily = NewFont("ForeverUIFontSharp" .. sharpCount, path, size)
		font = isFamily and made or false
		sharpFonts[key] = font
	end
	return font
end

-- Small text kept sharp: a font file at size with no outline (at small sizes an outline smears
-- into blurry glyphs), a full shadow, on whole screen pixels. The look of the bars', the
-- auras' and the meters' small texts. As a family where the client has them: these texts carry
-- other players' names (group frames, meters). A font object brings its own colour and
-- justification, so the text's are kept across the change.
-- The face and size are written with SetFont first, then the family: the order of the party
-- frames, whose texts show the font file with its shadow. A text given the family alone (the
-- player and target frames' texts, made from GameFontHighlightSmall) showed another, plain face
-- with no shadow (18/11). (FlareUI notes the same: a string's first font write fixes its face.)
-- Once per text and look: a text given the same file and size again (the unit frames' layout runs
-- at every Size option, Edit Mode and login pass) is left as it is while it still shows what it
-- was given (its font and shadow as we left them: a game's text whose owner set another font is
-- given ours again), as the party frames' texts, made once; the player and target frames' texts,
-- given it at each pass, lost their shadow (18/11).
local sharpOf = setmetatable({}, {__mode = "k"}) -- text -> "path|size" it was given

local function StillSharp(text, key, path, size)
	if sharpOf[text] ~= key then return false end
	local file, height = text:GetFont()
	local dx, dy = text:GetShadowOffset()
	return file == path and type(height) == "number" and math.abs(height - size) < 0.5
		and dx == 1 and dy == -1
end

function T.SharpText(text, path, size)
	if not (text and text.SetFont and path) then return end
	local key = path .. "|" .. tostring(size)
	if type(size) == "number" and StillSharp(text, key, path, size) then return text end
	sharpOf[text] = key
	if type(size) == "number" then text:SetFont(path, size, "") end
	local family = CreateFontFamily and text.SetFontObject and type(size) == "number" and SharpFont(path, size)
	if family then
		local r, g, b, a = text:GetTextColor()
		local justifyH, justifyV = text:GetJustifyH(), text:GetJustifyV()
		text:SetFontObject(family)
		text:SetTextColor(r, g, b, a)
		text:SetJustifyH(justifyH)
		text:SetJustifyV(justifyV)
	else
		text:SetFont(path, size, "")
	end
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
