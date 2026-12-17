--[[
	ForeverUI - DamageMeter: the game's built-in damage meter in our look (see Blizzard/Core.lua for the rules)

	Each meter window (up to three) as a window of ours: a dark body with a thin gold rim, the
	header strip with a thin gold line under it (only the strip while the window is minimized),
	the meter's name in our heading font, the dropdown arrow as our chevron in a square box, the
	session, settings and minimize buttons in our square boxes (the session letter in cyan, our
	cog glyph, our minus / plus), our scroll bar. Each row: the class / spec / spell icon in our
	small box, the bar as our dark track with a rounded fill (the game's colour, class colour or
	its own, under a soft vertical shade that tones it down a little, and a faint highlight line
	along its top), the name and the amount in sharp text (our font, no outline, a full shadow,
	on the pixel grid). The breakdown window (a source's spells) gets the same body, rows, scroll
	bar and our close button. What everything does, what it shows and where stays the game's.

	What this client's code is (Blizzard_DamageMeter: no LoadOnDemand, loaded at startup, before
	PLAYER_LOGIN; Kit.WhenLoaded covers both cases):
	  * DamageMeter (EditModeDamageMeterSystemTemplate) makes DamageMeterSessionWindow1..3
	    (DamageMeterSessionWindowTemplate) in its OnLoad from the saved windows, or later from
	    the settings menu, through DamageMeter:SetupSessionWindow (followed). A window: Header (a
	    texture, 32 high, never given an alpha), SessionTimer, MinimizeButton (18 x 19, file
	    atlases swapped by SetMinimized: followed), SettingsDropdown (27 x 27, its Icon given an
	    atlas on every state change), SessionDropdown (WowStyle2DropdownTemplate: Background and
	    Arrow atlases on every state change, SessionName text), DamageMeterTypeDropdown
	    (WowStyle1ArrowDropdownTemplate: Arrow atlas on every state change, TypeName text anchored
	    on the Arrow), MinimizeContainer (shown / hidden by SetMinimized): Background (its alpha
	    the Edit Mode background setting, UpdateBackground), NotActive, ScrollBox
	    (WowScrollBoxList of DamageMeterSourceEntryTemplate), LocalPlayerEntry (the same entry,
	    out of the list), ScrollBar (MinimalScrollBar), ResizeButton, SourceWindow
	  * SourceWindow (DamageMeterSourceWindowTemplate, strata HIGH): Background (common-dropdown-bg,
	    the scroll box anchored on it 20 / 15 in), ScrollBox of DamageMeterSpellEntryTemplate,
	    ScrollBar, ResizeButton, CloseButton (UIPanelCloseButton, shown while sticky)
	  * an entry (DamageMeterEntryTemplate, a Button that clips its children): Icon (a Frame,
	    24 x 24, its Icon texture given an atlas or a file by UpdateIcon), StatusBar (its bar
	    texture's colour set by SetStatusBarColor through SetVertexColor: followed, the values by
	    SetMinMaxValues / SetValue, anchors by the style), StatusBar.Background / BackgroundEdge
	    (BackgroundRegions: their alpha set to 1 by UpdateBackground, their atlas by the style),
	    StatusBar.Name / Value (NumberFontNormal; SetText with the game's text, SetTextScale)

	Secrets: the amounts, names and colours may be secret in combat or in instances. Nothing here
	reads, compares or computes them: the texts stay the game's font strings (only their font is
	ours), the fill follows the game's bar texture by anchors, and its colour is what the game
	gives its own texture, handed straight to ours (SetVertexColor in a hook, no arithmetic: the
	toning down is a shade texture of ours over the fill).

	Taint: as every skin, only looks: our textures are made on the game's frames but kept in
	Blizzard/Window.lua's weak table; the game's art is faded with alpha 0 (the regions whose
	alpha the game sets also get vertex alpha 0, and the bar backgrounds' SetAlpha is followed);
	hooks are hooksecurefunc only (DamageMeter.SetupSessionWindow, each window's SetMinimized,
	each bar texture's SetVertexColor and background's SetAlpha, Kit's scroll box Update). No geometry of the game's frames or regions is touched: our boxes,
	track and fill are anchored on them, our bodies are frames of ours one level under the
	windows (they take no mouse). The first pass waits for the end of combat.
--]]

local _, F = ...
local T = F.Theme
local Skin = T.Skin
local Kit = F.SkinKit
local IsFrame, Fade, Sliced = Kit.IsFrame, Kit.Fade, Kit.Sliced

F.AddStrings({
	OPT_SKIN_DAMAGEMETER = "Damage meter in ForeverUI's look",
	OPT_SKIN_DAMAGEMETER_TIP = "The game's damage meter like ForeverUI's windows: dark body with a thin gold rim, the header's buttons in our boxes, each row's bar as our dark track with a rounded fill in the game's colour, the names and amounts in sharp text, the breakdown window and the scroll bars in our look. What the meter shows stays the game's.",
	OPT_SKIN_DAMAGEMETER_ALPHA = "Damage meter background opacity",
	OPT_SKIN_DAMAGEMETER_ALPHA_TIP = "How solid the damage meter's background and rim are: lower lets the world show through. The bars and texts stay solid.",
}, {
	OPT_SKIN_DAMAGEMETER = "Medidor de dano no visual do ForeverUI",
	OPT_SKIN_DAMAGEMETER_TIP = "O medidor de dano do jogo como as janelas do ForeverUI: fundo escuro com filete dourado fino, os botões do cabeçalho nas nossas caixas, a barra de cada linha como nosso trilho escuro com preenchimento arredondado na cor do jogo, os nomes e valores em texto nítido, a janela de detalhes e as barras de rolagem no nosso visual. O que o medidor mostra continua do jogo.",
	OPT_SKIN_DAMAGEMETER_ALPHA = "Opacidade do fundo do medidor de dano",
	OPT_SKIN_DAMAGEMETER_ALPHA_TIP = "Quão sólidos são o fundo e o filete do medidor de dano: menos deixa o mundo aparecer por trás. As barras e os textos continuam sólidos.",
})

local DamageMeter = {}
local parts = Kit.parts
local dressed = false

local MAX_WINDOWS = 3 -- DamageMeterSessionWindow1..3 (MAX_DAMAGE_METER_SESSION_WINDOWS)
local TITLE_H = 30 -- the header strip (the game's header art is 32 high, the list starts 34 down)
local SQUARE = 18 -- our box on a header button
local HEADER_MID = -15 -- every header box's centre, from the window's top
-- each header button's centre from the window's top (the XML's anchors and sizes): our box is
-- moved by the difference, so the four boxes line up on HEADER_MID
local MINIMIZE_Y, SETTINGS_Y, SESSION_Y, TYPE_Y = -14.5, -16.5, -13.5, -15.5
local GEAR_SIZE = T.size.glyph -- our cog glyph on the settings button
local SOURCE_INSET_X, SOURCE_INSET_TOP, SOURCE_INSET_BOTTOM = 10, 5, 7 -- the breakdown's body in its art's margins
local SOURCE_CLOSE_RIGHT = 12 -- its close box from the close button's right edge (inside our body)

local TRACK_ALPHA = 0.92 -- a bar's track: the theme's track, a touch see-through
-- the shade over a fill (black): darker at the bottom, lighter at the top; it tones the game's
-- colour down as StatusBars' MUTE and gradient do, without reading the colour
local SHADE_BOTTOM, SHADE_TOP = 0.55, 0.25
local FILL_ALPHA = 0.7 -- the game's class colour on our fill, a little see-through (it drew the eye)
local GLOSS_ALPHA = 0.1 -- the highlight line along the fill's top
local TEXT_SIZE = 12
local BODY_FONT = T.font.Body:GetFont()


--[[ Pieces ]]--

-- The bodies' opacity: the game's own background opacity (Edit Mode's setting, followed per
-- window through SetBackgroundAlpha) times ours (the option damageMeterAlpha, live): the
-- body's gradient, its shadow and its rim at that share of their own alpha (the rim softer).
local bodies = setmetatable({}, {__mode = "k"}) -- body -> the game's background alpha for its window
local bodyAlpha = 0.6

local function PaintBody(body)
	local game = bodies[body]
	local alpha = bodyAlpha * ((type(game) == "number" and game >= 0 and game <= 1) and game or 1)
	local top, bottom = T.color.windowTop, T.color.window
	body.fuiFill:SetGradient("VERTICAL", CreateColor(bottom[1], bottom[2], bottom[3], bottom[4] * alpha),
		CreateColor(top[1], top[2], top[3], top[4] * alpha))
	local r, g, b, a = T.RGBA("rim")
	body.fuiRim:SetVertexColor(r, g, b, a * (0.15 + 0.45 * alpha))
	if body.fuiShadow then body.fuiShadow:SetVertexColor(T.RGBA("shadow", 0.9 * alpha)) end
end

-- Our window body on a frame of ours one level under owner (owner's own texts and art stay
-- over it), a thin gold line under the header when titleH is given. Not Kit.Body: that one sits
-- at the window's own level (or beside it, outside) and keeps one body per window in Kit.parts;
-- here the body goes a level under its owner, takes no mouse, and its fill, rim and shadow follow
-- the Edit Mode's background opacity times ours (PaintBody), on the breakdown window too.
local function Body(owner, titleH)
	local body = CreateFrame("Frame", nil, owner)
	local level = owner:GetFrameLevel()
	body:SetFrameLevel(level > 0 and level - 1 or 0)
	body:EnableMouse(false)
	body.fuiShadow = select(3, Skin.Window(body)) -- (Skin.Window returns fill, rim, shadow)
	bodies[body] = 1
	PaintBody(body)
	local line
	if titleH then
		line = Skin.Line(body, "rimSoft", false, "BORDER")
		line:SetPoint("TOPLEFT", body, "TOPLEFT", T.space.sm, -titleH)
		line:SetPoint("TOPRIGHT", body, "TOPRIGHT", -T.space.sm, -titleH)
	end
	return body, line
end

-- a region whose alpha the game sets: alpha and vertex alpha 0 (Kit.Fade), and SetAlpha followed
local function FadeKept(region)
	if not IsFrame(region) then return end
	Fade(region, true)
	Kit.Hold(region)
end

-- Our square box on a header button: the fill (at rest), our soft gold rim, the gold rim on
-- hover; width nil: as wide as the button. dy: moves it onto HEADER_MID.
local function HeaderBox(button, width, dy)
	local fill = Sliced(button, "fill", "BACKGROUND", -8, "raised")
	if width then
		fill:SetSize(width, SQUARE)
		fill:SetPoint("CENTER", button, "CENTER", 0, dy)
	else
		fill:SetPoint("LEFT", button, "LEFT", 0, dy)
		fill:SetPoint("RIGHT", button, "RIGHT", 0, dy)
		fill:SetHeight(SQUARE)
	end
	Sliced(button, "rim", "BORDER", -8, "rimSoft"):SetAllPoints(fill)
	Sliced(button, "rim", "HIGHLIGHT", 0, "rimStrong"):SetAllPoints(fill)
	return fill
end

-- a theme glyph centred on box, muted at rest and bright on hover (HIGHLIGHT)
local function BoxGlyph(button, box, file, size)
	local rest = Kit.Glyph(button, file, size, "OVERLAY", 1, "textMuted")
	rest:SetPoint("CENTER", box)
	local hover = Kit.Glyph(button, file, size, "HIGHLIGHT", 1, "text")
	hover:SetPoint("CENTER", box)
	return {rest, hover}
end

-- Text in our font, sharp: no outline, a full shadow, on the pixel grid (as StatusBars' text).
-- Only the font: the text itself stays what the game gives it (it may be secret).
local function Sharp(text)
	if not (IsFrame(text) and text:IsObjectType("FontString")) then return end
	T.SharpText(text, BODY_FONT, TEXT_SIZE)
	text:SetTextColor(T.RGBA("text"))
end


--[[ Entries ]]--

-- The game's colour on our fill: straight from its call to ours (secret or not, never read).
local function FollowColour(fill, r, g, b)
	pcall(fill.SetVertexColor, fill, r, g, b, FILL_ALPHA)
end

-- our class icon for a player's row (its class as the game set it on the row; nil for a
-- creature, an unknown or secret class: the game's icon stays)
local function ClassIconOf(entry)
	local class = entry.classFilename
	if type(class) ~= "string" or F.IsSecret(class) or class == "" then return nil end
	return F.ClassIcon(class)
end

-- One row (pooled: dressed once, what the game sets later follows by itself): the icon in our
-- box; the bar's art faded, our track, our fill on the game's (faded) bar texture with the
-- game's colour, our shade and highlight line over it, our rim; the texts sharp.
local function DressEntry(entry)
	if not IsFrame(entry) or parts[entry] then return end
	local bar = entry.StatusBar
	local texture = IsFrame(bar) and bar.GetStatusBarTexture and bar:GetStatusBarTexture()
	if not IsFrame(texture) then return end
	parts[entry] = true

	-- the game's art: the bar texture (its colour stays the game's, only its alpha is ours) and
	-- the two backgrounds (their alpha set to 1 by the game's UpdateBackground)
	texture:SetAlpha(0)
	local backgrounds = type(bar.BackgroundRegions) == "table" and bar.BackgroundRegions
		or {bar.Background, bar.BackgroundEdge}
	for _, region in ipairs(backgrounds) do FadeKept(region) end

	local track = Sliced(bar, "fill", "BACKGROUND", 1)
	track:SetAllPoints(bar)
	track:SetVertexColor(T.RGBA("track", TRACK_ALPHA))

	-- the fill: as wide as the game's bar texture (the status bar sizes it to the value)
	local fill = Sliced(bar, "fill", "ARTWORK", 2)
	fill:SetAllPoints(texture)
	FollowColour(fill, texture:GetVertexColor())
	hooksecurefunc(texture, "SetVertexColor", function(_, r, g, b) FollowColour(fill, r, g, b) end)

	local shade = Sliced(bar, "fill", "ARTWORK", 3)
	shade:SetAllPoints(fill)
	if shade.SetGradient and CreateColor then
		shade:SetGradient("VERTICAL", CreateColor(0, 0, 0, SHADE_BOTTOM), CreateColor(0, 0, 0, SHADE_TOP))
	else
		shade:SetVertexColor(0, 0, 0, (SHADE_BOTTOM + SHADE_TOP) / 2)
	end
	local gloss = bar:CreateTexture(nil, "ARTWORK", nil, 4)
	gloss:SetColorTexture(1, 1, 1, GLOSS_ALPHA)
	gloss:SetHeight(1)
	gloss:SetPoint("TOPLEFT", fill, "TOPLEFT", 3, -1)
	gloss:SetPoint("TOPRIGHT", fill, "TOPRIGHT", -3, -1)

	-- the rim over the fill and the track (under the texts: OVERLAY 0)
	Sliced(bar, "rim", "OVERLAY", -8, "edge"):SetAllPoints(bar)

	Sharp(bar.Name)
	Sharp(bar.Value)

	-- the icon in our small box (inside its frame: the row clips what passes its edges); the
	-- frame is shown / hidden by the game, our box with it
	local holder = entry.Icon
	if IsFrame(holder) and IsFrame(holder.Icon) and holder.CreateTexture then
		Sliced(holder, "fill", "BACKGROUND", -8, "control"):SetAllPoints(holder)
		Sliced(holder, "rim", "OVERLAY", 7, "rimSoft"):SetAllPoints(holder)
		-- a player's row: our painted class icon from the row's own class (Camelot gives the class
		-- icon as a file ID, the "spec icon"); a spell's row (the breakdown) keeps the spell
		if type(entry.GetSpellID) ~= "function" then
			F.Call(Kit.SwapIcon, holder.Icon, false, function() return ClassIconOf(entry) end)
		end
	end
	parts[entry] = fill
end

local function DressEntryCall(entry) F.Call(DressEntry, entry) end


--[[ Header ]]--

local function DressMinimize(button)
	if not IsFrame(button) or parts[button] then return end
	Fade(button:GetNormalTexture())
	Fade(button:GetPushedTexture())
	Fade(button:GetHighlightTexture())
	local box = HeaderBox(button, SQUARE, HEADER_MID - MINIMIZE_Y)
	parts[button] = BoxGlyph(button, box, "minus", 10)
end

-- the minimize button's glyph: plus while minimized, minus while open
local function PaintMinimize(window)
	local glyphs = parts[window.MinimizeButton]
	if type(glyphs) ~= "table" then return end
	local name = window.IsMinimized and window:IsMinimized() and "plus" or "minus"
	for _, glyph in ipairs(glyphs) do glyph:SetTexture(T.Texture(name)) end
end

-- The settings button: its art (the gear on the game's box, an atlas set on every state
-- change: the alpha holds) faded, our box and our cog glyph (muted, bright on hover).
local function DressSettings(button)
	if not IsFrame(button) or parts[button] then return end
	Fade(button.Icon)
	local box = HeaderBox(button, SQUARE, HEADER_MID - SETTINGS_Y)
	BoxGlyph(button, box, "cog", GEAR_SIZE)
	parts[button] = box
end

-- The session button: its art faded, our box, the session's letter in cyan.
local function DressSession(button)
	if not IsFrame(button) or parts[button] then return end
	Fade(button.Background)
	Fade(button.Arrow)
	local box = HeaderBox(button, nil, HEADER_MID - SESSION_Y)
	parts[button] = box
	local letter = button.SessionName
	if Kit.Font(letter, "Body", "accent") then Kit.Shadowed(letter) end
	-- the letter on our box's centre (the XML spreads it over the button; our box sits lower)
	if IsFrame(letter) and not InCombatLockdown() then
		letter:ClearAllPoints()
		letter:SetPoint("CENTER", box, "CENTER", 0.5, 0)
	end
end

-- The meter's type: the arrow (the game's box with an arrow) faded, our box and chevron; the
-- name in our heading font.
local function DressType(button)
	if not IsFrame(button) or parts[button] then return end
	Fade(button.Arrow)
	local box = HeaderBox(button, SQUARE, HEADER_MID - TYPE_Y)
	BoxGlyph(button, box, "chevron", 10)
	parts[button] = box
	if Kit.Font(button.TypeName, "Heading", "title") then Kit.Shadowed(button.TypeName) end
end


--[[ Windows ]]--

-- Our body to the window's bottom, or only the header strip while minimized (the game hides
-- the list then); the minimize glyph.
local function PlaceBody(window)
	local box = parts[window]
	if type(box) ~= "table" then return end
	local body = box.body
	local minimized = window.IsMinimized and window:IsMinimized() and true or false
	body:ClearAllPoints()
	body:SetPoint("TOPLEFT", window, "TOPLEFT")
	if minimized then
		body:SetPoint("TOPRIGHT", window, "TOPRIGHT")
		body:SetHeight(TITLE_H)
	else
		body:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT")
	end
	box.line:SetShown(not minimized)
	PaintMinimize(window)
end

local function DressSource(source)
	if not IsFrame(source) or parts[source] then return end
	Fade(source.Background, true)
	local body = Body(source)
	body:SetPoint("TOPLEFT", source, "TOPLEFT", SOURCE_INSET_X, -SOURCE_INSET_TOP)
	body:SetPoint("BOTTOMRIGHT", source, "BOTTOMRIGHT", -SOURCE_INSET_X, SOURCE_INSET_BOTTOM)
	parts[source] = body
	F.Call(Kit.TitleButton, source.CloseButton, SOURCE_CLOSE_RIGHT, "close")
	F.Call(Kit.ScrollBar, source.ScrollBar)
	F.Call(Kit.EachElement, source.ScrollBox, DressEntryCall)
end

local function DressWindow(window)
	if not IsFrame(window) or parts[window] then return end
	local container = window.MinimizeContainer
	if not IsFrame(container) then return end
	local body, line = Body(window, TITLE_H)
	parts[window] = {body = body, line = line}
	-- the game's background opacity (Edit Mode) on our body: now and on each change
	local function FollowBackground(_, alpha)
		if type(alpha) == "number" and not (F.IsSecret and F.IsSecret(alpha)) then
			bodies[body] = alpha
			PaintBody(body)
		end
	end
	local meter = _G.DamageMeter
	if type(meter) == "table" and type(meter.GetBackgroundAlpha) == "function" then
		F.Call(FollowBackground, nil, meter:GetBackgroundAlpha())
	end
	if type(window.SetBackgroundAlpha) == "function" then
		hooksecurefunc(window, "SetBackgroundAlpha", FollowBackground)
	end

	Fade(window.Header)
	FadeKept(container.Background) -- (its alpha: the Edit Mode background setting)
	Kit.Font(window.SessionTimer, "Heading", "textMuted")
	Kit.Font(container.NotActive, "BodyMuted", "textMuted")

	F.Call(DressMinimize, window.MinimizeButton)
	F.Call(DressSettings, window.SettingsDropdown)
	F.Call(DressSession, window.SessionDropdown)
	F.Call(DressType, window.DamageMeterTypeDropdown)
	F.Call(PlaceBody, window)
	if type(window.SetMinimized) == "function" then
		hooksecurefunc(window, "SetMinimized", function(self) F.Call(PlaceBody, self) end)
	end

	F.Call(Kit.ScrollBar, container.ScrollBar)
	F.Call(Kit.EachElement, container.ScrollBox, DressEntryCall)
	F.Call(DressEntry, container.LocalPlayerEntry)
	F.Call(DressSource, container.SourceWindow)
end

local function DressWindows()
	for i = 1, MAX_WINDOWS do
		local window = _G["DamageMeterSessionWindow" .. i]
		if IsFrame(window) then F.Call(DressWindow, window) end
	end
end


--[[ Setup ]]--

local function Setup()
	if dressed then return end
	local meter = _G.DamageMeter
	-- not the frames we know: nothing is touched
	if not IsFrame(meter) then return end
	if InCombatLockdown() then
		F:RegisterEventOnce("PLAYER_REGEN_ENABLED", function() F.Call(Setup) end)
		return
	end
	dressed = true

	DressWindows()
	-- a window shown later from the settings menu (made then, or one made before and hidden)
	if type(meter.SetupSessionWindow) == "function" then
		hooksecurefunc(meter, "SetupSessionWindow", function(_, _, windowData)
			local window = type(windowData) == "table" and windowData.sessionWindow
			if IsFrame(window) and not parts[window] then
				Kit.OutOfCombat(function() DressWindow(window) end)
			end
		end)
	end
end

function DamageMeter.Apply(_, db)
	bodyAlpha = tonumber(db and db.damageMeterAlpha) or bodyAlpha
	Kit.WhenLoaded("Blizzard_DamageMeter", function() Kit.OutOfCombat(Setup) end)
end

function DamageMeter.Refresh(_, db)
	bodyAlpha = tonumber(db and db.damageMeterAlpha) or bodyAlpha
	for body in pairs(bodies) do PaintBody(body) end
end

F.Skins:Register("damagemeter", DamageMeter, {section = "hud",
	defaults = {damageMeterAlpha = 0.6}, -- its background's and rim's opacity (live)
	options = function(P, row, Skins)
		P:Slider{"damageMeterAlpha", F.L.OPT_SKIN_DAMAGEMETER_ALPHA, 0, 1, 0.05, percent = true, live = true,
			parent = row, tip = F.L.OPT_SKIN_DAMAGEMETER_ALPHA_TIP,
			disabled = function() return not Skins.applied.damagemeter end,
			apply = function() Skins:Refresh("damagemeter") end}
	end})
