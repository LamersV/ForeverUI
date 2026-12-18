--[[
	ForeverUI - design tokens

	The one place for the look: colours, spacing, sizes, radii and sounds. Widgets and windows
	read these names; nothing else writes a colour or a size by hand. Changing a token
	changes it everywhere.

	The look: dark panels close to black, a thin gold rim on windows (the WoW frame), the
	game's yellow for titles, and Forever's cyan for what is selected, focused or on.
	Gold means "this is a window / a title"; cyan means "this is your choice / the state".
--]]

local _, F = ...

local T = {}
F.Theme = T

-- {r, g, b, a}
T.color = {
	-- surfaces, from the back to the front
	window = {0.055, 0.058, 0.066, 0.96}, -- window body
	windowTop = {0.10, 0.10, 0.115, 0.96}, -- top of the window's gradient
	surface = {0.085, 0.09, 0.10, 0.92}, -- cards, insets, lists
	control = {0.035, 0.038, 0.045, 0.90}, -- inside of inputs, checks, sliders
	raised = {0.14, 0.145, 0.16, 0.95}, -- buttons
	hover = {0.19, 0.195, 0.215, 0.98}, -- a button under the mouse
	pressed = {0.08, 0.085, 0.095, 0.98},
	primary = {0.30, 0.22, 0.07, 0.95}, -- the main button of a window (gold)
	primaryHover = {0.40, 0.30, 0.10, 0.98},
	primaryPressed = {0.22, 0.16, 0.05, 0.98},
	dangerFill = {0.32, 0.09, 0.10, 0.95}, -- a main action that destroys (dark red): the "danger" style
	dangerHover = {0.42, 0.12, 0.13, 0.98},
	dangerPressed = {0.23, 0.06, 0.07, 0.98},
	none = {0, 0, 0, 0},
	overlay = {0, 0, 0, 0.55}, -- behind a dialog

	-- lines and rims
	rim = {0.78, 0.63, 0.34, 0.85}, -- the gold rim of a window
	rimSoft = {0.78, 0.63, 0.34, 0.35}, -- gold separators, rim of a button at rest
	rimStrong = {1, 0.82, 0.38, 1}, -- gold rim of a button under the mouse
	line = {1, 1, 1, 0.08}, -- neutral separators
	edge = {1, 1, 1, 0.10}, -- neutral rim of cards and controls
	edgeHover = {1, 1, 1, 0.24},
	shadow = {0, 0, 0, 1},
	track = {0.045, 0.048, 0.056, 1}, -- a bar's empty track (opaque: it hides the game's art)

	-- text
	title = {1, 0.82, 0, 1}, -- the game's yellow (GameFontNormal)
	text = {0.93, 0.93, 0.93, 1},
	textMuted = {0.64, 0.65, 0.69, 1},
	textDisabled = {0.40, 0.41, 0.44, 1},
	textOnAccent = {0.04, 0.05, 0.06, 1}, -- dark text on a cyan fill
	speech = {0.902, 0.871, 0.804, 1}, -- an NPC's words: warm parchment (the dialogue window)
	xp = {0.79, 0.63, 1, 1}, -- experience in a line of text: a soft purple (a quest's rewards)

	-- accent and states
	accent = {0.31, 0.765, 0.97, 1}, -- Forever's cyan #4FC3F7
	accentSoft = {0.31, 0.765, 0.97, 0.16}, -- a selected row's fill
	gold = {1, 0.82, 0.38, 1},
	goldSoft = {1, 0.82, 0.38, 0.14},
	success = {0.30, 0.78, 0.39, 1},
	warning = {1, 0.69, 0.23, 1},
	danger = {0.95, 0.33, 0.36, 1},
	dangerSoft = {0.95, 0.33, 0.36, 0.45}, -- the red rim of a "danger" button at rest

	-- a quest's kind (data colours: the dialogue's stripe, header box and tags)
	legendary = {1, 0.5, 0, 1},
	raid = {0.663, 0.482, 1, 1},
	dungeon = {0.298, 0.553, 1, 1},
	-- a level against the player's (T.difficulty; easy is "success")
	diffTrivial = {0.60, 0.61, 0.64, 1},
	diffNormal = {1, 0.882, 0.302, 1},
	diffHard = {1, 0.502, 0.251, 1},
	diffVeryHard = {1, 0.42, 0.42, 1},
}

-- A level's band against the player's (the dialogue's D.Difficulty: the game's quest difficulty
-- colours) -> its colour above: the same wherever a quest's or a spell's level is coloured.
T.difficulty = {
	trivial = "diffTrivial", easy = "success", normal = "diffNormal", hard = "diffHard", veryhard = "diffVeryHard",
}

-- A cast bar's state (the game's CastingBarType) -> its colour above: the same on every cast bar
-- (the player's, Blizzard/CastBars.lua; the nameplates'; the unit frames', UnitFrames/CastBar.lua).
T.castColor = {
	standard = "gold", applyingcrafting = "gold", applyingtalents = "gold",
	channel = "accent", uninterruptable = "textMuted", interrupted = "danger",
}

-- A unit's reaction (data colours, as the class colours): the unit frames and the nameplates.
T.reaction = {
	hostile = {0.87, 0.27, 0.27},
	neutral = {0.93, 0.78, 0.25},
	friendly = {0.30, 0.78, 0.30},
	grey = {0.5, 0.5, 0.5}, -- tapped by others, offline
}

-- A magic school's colour, by its bit (the game's combat log colours: data, as the reaction's):
-- the bestiary's schools (Bestiary/Window.lua).
T.school = {
	[1] = {1, 1, 0}, -- physical
	[2] = {1, 0.9, 0.5}, -- holy
	[4] = {1, 0.5, 0}, -- fire
	[8] = {0.3, 1, 0.3}, -- nature
	[16] = {0.5, 1, 1}, -- frost
	[32] = {0.5, 0.5, 1}, -- shadow
	[64] = {1, 0.5, 1}, -- arcane
}

-- 4 px grid
T.space = {xs = 4, sm = 8, md = 12, lg = 16, xl = 24, xxl = 32}

T.size = {
	control = 24, -- buttons, inputs, dropdowns
	controlSmall = 20,
	check = 18, -- check box and radio
	icon = 16,
	iconButton = 24,
	titleBar = 30, -- a window's title strip
	tab = 28,
	row = 26, -- one line of a list or of an options page
	slider = 16, -- the slider's height (its thumb)
	sliderTrack = 4,
	rim = 1.5, -- the rim texture's stroke (texels)
	scrollBar = 10,
	-- the widgets' own sizes, as they were (a few off the 4 px grid, kept so the look stays)
	glyph = 14, -- a theme icon in a control: a dropdown's chevron, the search magnifier, the slider's thumb, a close cross
	glyphSmall = 12, -- a smaller one: a section's +/-, a search box's clear cross
	glyphTiny = 10, -- the scroll bar's chevrons
	textLine = 20, -- one line of text: a section header, a check box's row, a dialog's title
	label = 18, -- a label over its control (slider, text field); a collapsible section's title row
	field = 180, -- an input's and a dropdown's default width
	nav = 180, -- the side navigation's default width
	buttonMin = 80, -- a text button's least width
	link = 16, -- a text link's height
	close = 22, -- a window's close button
	titleIcon = 18, -- the icon left of a window's title
	dialog = 360, -- a dialog's width (UI.Confirm)
	stroke = 2, -- a thin bar: the chosen tab's underline, the side navigation's mark, the scroll bar's track
}

-- the slice margins of the art (Theme/Media, tools/make_ui_media.py)
T.slice = {box = 8, shadow = 24}
T.shadowSpread = 20 -- how far a window's shadow reaches past it (matches the art: shape 20 px in)

T.sound = {
	click = SOUNDKIT and SOUNDKIT.U_CHAT_SCROLL_BUTTON or 1115,
	checkOn = SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or 856,
	checkOff = SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_OFF or 857,
	open = SOUNDKIT and SOUNDKIT.IG_CHARACTER_INFO_OPEN or 839,
	close = SOUNDKIT and SOUNDKIT.IG_CHARACTER_INFO_CLOSE or 840,
	tab = SOUNDKIT and SOUNDKIT.IG_CHARACTER_INFO_TAB or 841,
	notice = SOUNDKIT and SOUNDKIT.MAP_PING or 3175, -- a discreet cue (into a quest's area: Map/QuestAreas.lua)
}

T.media = F.media .. "Theme\\Media\\"

function T.Texture(name)
	return T.media .. name
end

-- r, g, b, a of a token (alpha replaced when given).
function T.RGBA(name, alpha)
	local c = T.color[name]
	return c[1], c[2], c[3], alpha or c[4]
end

-- "|cffRRGGBB" for text.
function T.Hex(name)
	local c = T.color[name]
	return ("|cff%02x%02x%02x"):format(c[1] * 255, c[2] * 255, c[3] * 255)
end

-- text wrapped in a token's colour
function T.Paint(name, text)
	return T.Hex(name) .. tostring(text) .. "|r"
end

-- r, g, b of an item's quality (the game's colours: data, as the class colours); the "text"
-- token without a quality
function T.QualityRGB(quality)
	if type(quality) == "number" and not (issecretvalue and issecretvalue(quality)) and quality >= 0 then
		if C_Item and C_Item.GetItemQualityColor then
			local r, g, b = C_Item.GetItemQualityColor(quality)
			if r then return r, g, b end
		end
		local color = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
		if color then return color.r, color.g, color.b end
	end
	local r, g, b = T.RGBA("text")
	return r, g, b
end

function T.Play(name)
	local id = T.sound[name]
	if id then PlaySound(id) end
end
