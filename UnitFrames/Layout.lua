--[[
	ForeverUI - unit frames: the look (ring, portrait, level disc, plate, bars, texts, icon spots)

	One frame, from the ring's side of it:
		ring      the game's bronze portrait ring (UI-HUD-UnitFrame-Target-PortraitOn: the ring
		          is on the atlas's right; cropped from there to the atlas's edge and cut to a
		          circle with the game's round mask, mirrored for a ring on the left). The circle
		          reaches MASK_NEAR of the ring's size on the bars' side and MASK_OUTER on the
		          outer side, where the art's rim and shadow run further out (FlareUI's measure)
		portrait  the unit's portrait in a circle inside it, on a black disc
		disc      the level in the game's small dark disc (UI-HUD-UnitFrame-SmallCircle) at the
		          ring's lower outer side, where the game's player frame has it (scaled from the
		          game's 61.1 px ring)
		plate     ForeverUI's dark rounded box with the thin gold rim (gold brighter under the
		          mouse), starting under the ring so its end never shows
		bars      health on top (name on the ring's side, the health text on the other) and the
		          thinner power bar (its value on the outer side), from under the ring (where its
		          black disc still covers their corners, so no plate shows between ring and bars)
		          to the plate's end; the texts start at the ring's rim
		          over the health: the incoming heals, a translucent bar after the fill's end;
		          over the player's power: the cost of the spell being cast, a dimmed stretch
		          ending at the fill's end (Elements.lua fills them)

	Sizes ("big": player, target, focus; "small": pet, target of target, focus target; "compact":
	the focus when its size option says so; "boss": the boss frames) are in UF.SIZES, picked by
	UF.SizeKey; the big frames' bar width is an option.

	The bars are flat (square corners, a dark track, a soft shade from the bottom): the rounded
	fill every other bar has looked like a pill inside the plate (30/11). The party frames keep it.

	The square style (UF.IsSquare: the frame's "style" option): one box, the plate as high as the
	frame. The portrait fills its side to the plate's edge, its outer corners cut to the plate's
	own shape (the fill's corner masks) and the plate's rim drawn again over it (f.RimOver), a thin line in the rim's colour after it, then the
	bars in the plate's inset. The level is no longer on the picture: it opens the name's row, on
	the portrait's side (the skull and the combat swords in its place). The rim stays gold (brighter
	under the mouse); the threat is a glow round the plate (UF.SetGlow), in either style. The masks turn
	square (a white mask texture) so the range shade follows. UF.Layout runs out of combat only
	(the frame is secure); everything per update (values, texts, shown/hidden) is in Elements.lua.

	Icon spots are given as an angle from the outer direction (0 = straight out, 90 = up, 180 =
	towards the bars) and a distance and size as shares of the ring's size, so they mirror with
	the ring and scale with it.
--]]

local _, F = ...
local T = F.Theme
local Skin = T.Skin
local UF = F.UnitFrames

local RING_ATLAS = "UI-HUD-UnitFrame-Target-PortraitOn"
-- the ring's box in that atlas, to the outer edge of its shadow (fractions: left, right, top, bottom)
local RING_BOX = {252.78 / 384, 375.0 / 384, 1.67 / 134, 123.89 / 134}
local CIRCLE_MASK = "Interface\\CHARACTERFRAME\\TempPortraitAlphaMask"
local DISC_ATLAS = "UI-HUD-UnitFrame-SmallCircle"
local SKULL_ATLAS = "UI-HUD-UnitFrame-Target-HighLevelTarget_Icon"
local MASK_NEAR, MASK_OUTER = 0.49, 0.585
local PORTRAIT_SHARE, PORTRAIT_BACK_SHARE = 0.86, 0.94
local TINT_SHARE = 1.04 -- the ring's glow, of its size (the rim's outer edge)
local PLATE_START = 0.6 -- where the plate starts, of the ring's size from the frame's ring end
local BAR_TEXTURE = "Interface\\Buttons\\WHITE8X8"
-- the bars' texts, names and numbers alike, in the theme's main font (Friz on Latin clients) with
-- a full shadow and no outline: at these sizes ARIALN with OUTLINE (plus a shadow) smeared into
-- blurry, low-res looking glyphs, while Friz stays crisp and reads on any bar colour
local BODY_FONT = T.font.Body:GetFont()
local COMBAT_SHARE = 0.56 -- the combat swords, of the level disc's size: inside its dark middle
local SQUARE_MASK = "Interface\\Buttons\\WHITE8x8" -- a mask that keeps the whole square
local SQUARE_CROP = 0.1 -- the square picture's edges cropped off (the render's empty border)
local SQUARE_CROP_PLAYER = 0.17 -- a player's picture: zoomed in more (UF.SquareCrop)
local LEVEL_SLOT = 1.5 -- the level's place in the name row, of the name's size (two digits)
local GLOW_OUT = 16 -- how far the glow art sits out of the plate (its shape starts 20 px in)
local GLOW_CALM, GLOW_LOW, GLOW_BEAT = 0.45, 0.3, 0.7 -- the glow's alpha: calm; pulsing from low to 1
local TEXT_PAD = 7 -- the values from the bars' outer end (clear of the plate's round corner)
local SHADE_ALPHA = 0.4 -- the flat bars' shade at their bottom (none at the top)

-- The game's frames at 1x (Camelot's target and player frames): the ring's diameter, the target
-- frame's ring centre and width (the elite art hangs from its top right corner), and the player
-- frame's ring centre and level disc anchor (BOTTOMLEFT 14.5, -91.5, FlareUI's measure)
local BLIZZ = {D = 61.1, target = {176.9, -47.9}, frameW = 232, player = {55.1, -47.9}, disc = {14.5, -91.5}}

UF.SIZES = {
	-- (the texts as the party frames': the values at 12, the name a size over theirs)
	-- (gap: the gold line between health and power; the big power bar with room around its text)
	big = {D = 64, H = 40, inset = 3, gap = 1, power = 14, name = 12, value = 12, powerText = 10},
	small = {D = 40, H = 24, inset = 2, gap = 1, power = 6, name = 11, value = 10, width = 104},
	-- the focus' compact look (its focusSize option): between the two, its own bar width
	compact = {D = 48, H = 30, inset = 2, gap = 1, power = 9, name = 11, value = 11, width = 136},
	-- the boss frames (Core.lua: boss1..boss5, stacked)
	boss = {D = 44, H = 30, inset = 2, gap = 1, power = 7, name = 11, value = 11, width = 150},
}

-- The square portrait (the frame's "style" option) instead of the ring.
function UF.IsSquare(f)
	return UF.Opt(f, "style") == "square"
end

-- The size a frame is drawn at: its own (info.size), or the focus' option.
function UF.SizeKey(f)
	if f.fuiUnit == "focus" and UF.Opt("focus", "focusSize") == "compact" then return "compact" end
	return f.info.size
end

-- {angle, distance, size}: see the header
local SPOTS = {
	pvp = {-125, 0.52, 0.30},
	raid = {100, 0.52, 0.34},
	leader = {128, 0.56, 0.26},
	quest = {128, 0.56, 0.30},
	rest = {52, 0.62, 0.34},
}

local PLATE_STYLE = {normal = {"window", "rim"}, hover = {"window", "rimStrong"}}
local HEAL_COLOR = {0.35, 1.0, 0.55, 0.45} -- incoming heals, over the bar's dark empty part
local COST_COLOR = {0, 0, 0, 0.5} -- the spell's cost, dimming the fill under it


--[[ Pieces ]]--

local function HasAtlas(atlas)
	return atlas ~= nil and C_Texture.GetAtlasInfo(atlas) ~= nil
end
UF.HasAtlas = HasAtlas

-- our rounded fill (every bar's look, Kit.RoundFill) in the colour set on the bar
local function PaintRound(bar, r, g, b)
	F.SkinKit.PaintRoundFill(bar.round, r, g, b)
end

-- A bar in every bar's look: a rounded dark track, our rounded fill over the bar's own (held at
-- alpha 0, followed by anchors: the values may be secret) in the colour SetStatusBarColor gives.
-- flat (the unit frames'): square corners, the bar's own fill in that colour (a secret one
-- too) on a flat dark track, a shade over both darker towards the bottom.
local function NewBar(parent, level, flat)
	local Kit = F.SkinKit
	local bar = CreateFrame("StatusBar", nil, parent)
	bar:SetFrameLevel(level)
	bar:SetStatusBarTexture(BAR_TEXTURE)
	bar:SetMinMaxValues(0, 1)
	bar:SetValue(0)
	if flat then
		bar.flat = true
		bar.bg = bar:CreateTexture(nil, "BACKGROUND")
		bar.bg:SetColorTexture(T.RGBA("track"))
		bar.bg:SetAllPoints()
		local shade = bar:CreateTexture(nil, "ARTWORK", nil, 3)
		shade:SetAllPoints()
		if shade.SetGradient and CreateColor then
			shade:SetColorTexture(1, 1, 1, 1)
			shade:SetGradient("VERTICAL", CreateColor(T.RGBA("shadow", SHADE_ALPHA)), CreateColor(T.RGBA("shadow", 0)))
		else
			shade:Hide()
		end
		bar.shade = shade
		return bar
	end
	bar.bg = Kit.Sliced(bar, "fill", "BACKGROUND", 0, "track")
	bar.bg:SetAllPoints()
	bar.round = Kit.RoundFill(bar, "ARTWORK", 1)
	Kit.RoundFillOn(bar.round, bar:GetStatusBarTexture())
	hooksecurefunc(bar, "SetStatusBarColor", PaintRound)
	return bar
end
UF.NewBar = NewBar

-- An overlay on bar that never compares (secret) values (FlareUI's approach): a clip frame from
-- the fill's end to the bar's end (after = true: incoming heals) or from the bar's start to the
-- fill's end (the spell's cost), holding a status bar as long as the whole bar that starts at
-- the fill's end (filling away from it, or back towards the start). Fed the raw values, the clip
-- cuts whatever runs past the bar. Its width is set with the frame's layout (LayoutBars).
-- The overlay's outer corners rounded as the bar's track (its nine-slice "fill", corners of
-- T.slice.box px): a mask per corner, cut from that same art (Theme/Media/corner_*), anchored on the
-- bar's own corners and white outside itself (CLAMPTOWHITE: the rest of the overlay untouched). The
-- clip alone cut a heal that reaches the bar's end square, over the track's round end.
-- (art: tools/make_bar_corners.py, from Theme/Media/fill.tga)
local CORNER_SIZE = T.slice.box
local function RoundCorners(owner, texture, bar, corners)
	if not (texture and texture.AddMaskTexture and owner.CreateMaskTexture) then return end
	for _, corner in ipairs(corners) do
		local mask = owner:CreateMaskTexture()
		mask:SetTexture(T.Texture("corner_" .. corner[1]), "CLAMPTOWHITE", "CLAMPTOWHITE")
		mask:SetSize(CORNER_SIZE, CORNER_SIZE)
		mask:SetPoint(corner[2], bar, corner[2])
		texture:AddMaskTexture(mask)
	end
end
local RIGHT_CORNERS = {{"tr", "TOPRIGHT"}, {"br", "BOTTOMRIGHT"}}
local LEFT_CORNERS = {{"tl", "TOPLEFT"}, {"bl", "BOTTOMLEFT"}}

-- The seam of the heal with the health: the health's fill ends rounded (the same nine-slice), so
-- its two right corners leave bits of bare track between it and the heal (18/11: two dark notches
-- at every heal). Filled in the heal's colour by the notch art (the opposite of the fill's corner:
-- only where the fill is not), over the fill's last CORNER_SIZE px. Shown only as far as the heal
-- goes, never compared (secret amounts): a clip frame from the fill's end, CORNER_SIZE back, to
-- the heal's end, CORNER_SIZE back (the heal's status texture, the width the game gives it: none
-- with no heal), so its width is min(heal, CORNER_SIZE). At the bar's end the notches take its
-- rounded corners too (where the fill reaches the bar's end, nothing of them is left).
local function Seam(bar, fill, over, color)
	local seam = CreateFrame("Frame", nil, bar)
	seam:SetFrameLevel(bar:GetFrameLevel() + 1)
	seam:SetClipsChildren(true)
	local healEnd = over:GetStatusBarTexture()
	seam:SetPoint("TOPLEFT", fill, "TOPRIGHT", -CORNER_SIZE, 0)
	seam:SetPoint("BOTTOMRIGHT", healEnd, "BOTTOMRIGHT", -CORNER_SIZE, 0)
	for _, corner in ipairs(RIGHT_CORNERS) do
		local notch = seam:CreateTexture(nil, "ARTWORK")
		notch:SetTexture(T.Texture("notch_" .. corner[1]))
		notch:SetVertexColor(color[1], color[2], color[3], color[4])
		notch:SetSize(CORNER_SIZE, CORNER_SIZE)
		notch:SetPoint(corner[2], fill, corner[2])
		RoundCorners(seam, notch, bar, RIGHT_CORNERS)
	end
	return seam
end

-- The flat bars' outer ends rounded as the plate (30/11: their square ends poked into the plate's
-- round corners): the health's top corner and the power's bottom corner on the side away from the
-- ring (the other end is under the ring, or against the square portrait's line). A mask of the
-- fill's corner art per owner frame (a mask serves the textures of its own frame), anchored on
-- the bar's corner, white outside itself, at the art's own size: the bars reach the plate's
-- edge, so their corner is the plate's (its rim drawn over them, f.RimOver).
local CORNER_POINT = {tl = "TOPLEFT", tr = "TOPRIGHT", bl = "BOTTOMLEFT", br = "BOTTOMRIGHT"}
local function CornerMask(list, owner, corner, bar, textures)
	if not owner.CreateMaskTexture then return end
	local mask = owner:CreateMaskTexture()
	mask:SetTexture(T.Texture("corner_" .. corner), "CLAMPTOWHITE", "CLAMPTOWHITE")
	mask:SetSize(CORNER_SIZE, CORNER_SIZE)
	mask:SetPoint(CORNER_POINT[corner], bar, CORNER_POINT[corner])
	for _, texture in ipairs(textures) do
		if texture and texture.AddMaskTexture then texture:AddMaskTexture(mask) end
	end
	table.insert(list, mask)
end

local function BarCorners(f)
	local outer = f.info.side == "LEFT" and "r" or "l"
	local list = {}
	local health, power = f.Health, f.Power
	CornerMask(list, health, "t" .. outer, health, {health.bg, health:GetStatusBarTexture(), health.shade})
	CornerMask(list, f.HealBar, "t" .. outer, health, {f.HealBar:GetStatusBarTexture()})
	CornerMask(list, power, "b" .. outer, power, {power.bg, power:GetStatusBarTexture(), power.shade})
	if f.CostBar then CornerMask(list, f.CostBar, "b" .. outer, power, {f.CostBar:GetStatusBarTexture()}) end
	f.barCorners = list
end

local function NewOverlay(bar, after, color)
	local clip = CreateFrame("Frame", nil, bar)
	clip:SetFrameLevel(bar:GetFrameLevel() + 1)
	clip:SetClipsChildren(true)
	local fill = bar:GetStatusBarTexture()
	local over = CreateFrame("StatusBar", nil, clip)
	over:SetStatusBarTexture(BAR_TEXTURE)
	over:SetStatusBarColor(color[1], color[2], color[3], color[4])
	over:SetMinMaxValues(0, 1)
	over:SetValue(0)
	if after then
		clip:SetPoint("TOPLEFT", fill, "TOPRIGHT")
		clip:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT")
		over:SetPoint("TOPLEFT", clip, "TOPLEFT")
		over:SetPoint("BOTTOMLEFT", clip, "BOTTOMLEFT")
	else
		clip:SetPoint("TOPLEFT", bar, "TOPLEFT")
		clip:SetPoint("BOTTOMRIGHT", fill, "BOTTOMRIGHT")
		over:SetPoint("TOPRIGHT", clip, "TOPRIGHT")
		over:SetPoint("BOTTOMRIGHT", clip, "BOTTOMRIGHT")
		over:SetReverseFill(true)
	end
	-- (the heal runs to the bar's end, the cost from its start; a flat bar has square ends)
	local round = not bar.flat
	if round then RoundCorners(over, over:GetStatusBarTexture(), bar, after and RIGHT_CORNERS or LEFT_CORNERS) end
	over.clip = clip
	if after and round then
		-- (shown and hidden with the overlay: the healPrediction option)
		local seam = Seam(bar, fill, over, color)
		seam:SetShown(false)
		clip:HookScript("OnShow", function() seam:Show() end)
		clip:HookScript("OnHide", function() seam:Hide() end)
	end
	clip:Hide()
	return over
end
UF.NewOverlay = NewOverlay
UF.HEAL_COLOR = HEAL_COLOR

local function Shadowed(text)
	-- a font from the start: a text the layout leaves hidden (the small frames' power text)
	-- still gets SetText from the updaters and Edit Mode's samples ("Font not set" otherwise)
	-- (our font file as its first write, as the party frames' texts: T.SharpText)
	text:SetFont(BODY_FONT, 12, "")
	text:SetShadowColor(0, 0, 0, 1)
	text:SetShadowOffset(1, -1)
	text:SetWordWrap(false)
	-- whole screen pixels where the client can (no smearing at fractional positions)
	if text.SetSnapToPixelGrid then
		text:SetSnapToPixelGrid(true)
		if text.SetTexelSnappingBias then text:SetTexelSnappingBias(0) end
	end
	return text
end

local function Masked(parent, texture)
	local mask = parent:CreateMaskTexture()
	mask:SetTexture(CIRCLE_MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
	texture:AddMaskTexture(mask)
	return mask
end

-- The ring out of its atlas, mirrored for a ring on the left
local function CropRing(tex, left)
	local info = C_Texture.GetAtlasInfo(RING_ATLAS)
	local file = info and (info.file or info.filename)
	if not (file and info.leftTexCoord and info.rightTexCoord and info.topTexCoord and info.bottomTexCoord) then
		return false
	end
	local l, r = info.leftTexCoord, info.rightTexCoord
	local x1, x2 = l + RING_BOX[1] * (r - l), r
	if left then x1, x2 = x2, x1 end
	tex:SetTexture(file)
	tex:SetTexCoord(x1, x2, info.topTexCoord, info.bottomTexCoord)
	return true
end


--[[ Building (once per frame) ]]--

function UF.Build(f)
	local level = f:GetFrameLevel()

	-- the plate: ForeverUI's box, with a soft shadow
	local plate = CreateFrame("Frame", nil, f)
	plate:SetFrameLevel(level + 1)
	Skin.Shadow(plate, 0.55)
	-- the threat's glow round it (UF.SetGlow): the theme's shadow art, tinted and added
	local glow = plate:CreateTexture(nil, "BACKGROUND", nil, -7)
	glow:SetTexture(T.Texture("shadow"))
	Skin.Slice(glow, T.slice.shadow)
	glow:SetPoint("TOPLEFT", plate, "TOPLEFT", -GLOW_OUT, GLOW_OUT)
	glow:SetPoint("BOTTOMRIGHT", plate, "BOTTOMRIGHT", GLOW_OUT, -GLOW_OUT)
	glow:SetBlendMode("ADD")
	glow:Hide()
	glow.Pulse = plate:CreateAnimationGroup()
	glow.Pulse:SetLooping("BOUNCE")
	local beat = glow.Pulse:CreateAnimation("Alpha")
	beat:SetTarget(glow)
	beat:SetFromAlpha(GLOW_LOW)
	beat:SetToAlpha(1)
	beat:SetDuration(GLOW_BEAT)
	beat:SetSmoothing("IN_OUT")
	f.Glow = glow
	Skin.Box(plate, "card")
	plate.fuiStyle = PLATE_STYLE
	Skin.SetState(plate, "normal")
	f.Plate = plate

	f.Health = NewBar(f, level + 2, true)
	f.Power = NewBar(f, level + 2, true)
	f.HealBar = NewOverlay(f.Health, true, HEAL_COLOR)
	if f.fuiUnit == "player" then f.CostBar = NewOverlay(f.Power, false, COST_COLOR) end
	BarCorners(f)

	-- (over the overlays, which sit a level above the bars)
	local texts = CreateFrame("Frame", nil, f)
	texts:SetAllPoints()
	texts:SetFrameLevel(level + 5)
	f.Texts = texts
	f.Name = Shadowed(texts:CreateFontString(nil, "OVERLAY"))
	f.HealthText = Shadowed(texts:CreateFontString(nil, "OVERLAY"))
	f.PowerText = Shadowed(texts:CreateFontString(nil, "OVERLAY"))
	f.Name:SetTextColor(T.RGBA("text"))
	f.HealthText:SetTextColor(T.RGBA("text"))
	f.PowerText:SetTextColor(T.RGBA("text"))

	-- the portrait, on a black disc so nothing shows through the ring's opening
	local portrait = CreateFrame("Frame", nil, f)
	portrait:SetFrameLevel(level + 5)
	portrait.Back = portrait:CreateTexture(nil, "BACKGROUND")
	portrait.Back:SetColorTexture(0, 0, 0, 1)
	portrait.BackMask = Masked(portrait, portrait.Back)
	portrait.Tex = portrait:CreateTexture(nil, "ARTWORK")
	portrait.Mask = Masked(portrait, portrait.Tex)
	-- (the square style: the line between the picture and the bars, in the rim's colour)
	portrait.Divider = portrait:CreateTexture(nil, "OVERLAY")
	portrait.Divider:SetColorTexture(1, 1, 1, 1)
	portrait.Divider:Hide()
	f.Portrait = portrait

	-- the square style's rim: the plate's, drawn again over the portrait (which fills the plate's
	-- corner, cut to the plate's own shape), so the rounded corner is the plate's exactly
	local rimOver = CreateFrame("Frame", nil, f)
	-- (its level: UF.Layout, over the portrait in the square style, under it in the ring's)
	rimOver:SetFrameLevel(level + 4)
	rimOver:SetAllPoints(plate)
	rimOver.Tex = Skin.Sliced(rimOver, "rim", "OVERLAY", 0)
	rimOver.Tex:SetAllPoints()
	-- the line between health and power in the rim's gold (was the plate's dark showing through)
	rimOver.Line = rimOver:CreateTexture(nil, "OVERLAY", nil, -1)
	rimOver.Line:SetColorTexture(1, 1, 1, 1)
	f.RimOver = rimOver

	-- the ring, its glow (the art again, grey and tinted, pulsing) and the elite art over it
	local ring = CreateFrame("Frame", nil, f)
	ring:SetFrameLevel(level + 6)
	ring.Art = ring:CreateTexture(nil, "ARTWORK")
	ring.Mask = Masked(ring, ring.Art)
	ring.Tint = ring:CreateTexture(nil, "ARTWORK", nil, 7)
	ring.Tint:SetDesaturated(true)
	ring.Tint:Hide()
	ring.TintMask = Masked(ring, ring.Tint)
	ring.Pulse = ring:CreateAnimationGroup()
	ring.Pulse:SetLooping("BOUNCE")
	local fade = ring.Pulse:CreateAnimation("Alpha")
	fade:SetTarget(ring.Tint)
	fade:SetFromAlpha(0.15)
	fade:SetToAlpha(0.6)
	fade:SetDuration(1.2)
	ring.Boss = ring:CreateTexture(nil, "OVERLAY")
	ring.Boss:Hide()
	f.Ring = ring

	-- the icons around the ring
	local icons = CreateFrame("Frame", nil, f)
	icons:SetAllPoints()
	icons:SetFrameLevel(level + 7)
	f.Icons = icons
	f.RaidIcon = icons:CreateTexture(nil, "OVERLAY", nil, 2)
	f.RaidIcon:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcons")
	f.RaidIcon:Hide()
	f.LeaderIcon = icons:CreateTexture(nil, "OVERLAY")
	f.LeaderIcon:Hide()
	f.PvPIcon = icons:CreateTexture(nil, "OVERLAY")
	f.PvPIcon:Hide()
	f.QuestIcon = icons:CreateTexture(nil, "OVERLAY", nil, 1)
	f.QuestIcon:Hide()

	-- the level disc, its number, the skull of a unit far above and the player's combat swords
	local disc = CreateFrame("Frame", nil, f)
	disc:SetFrameLevel(level + 8)
	disc.Tex = disc:CreateTexture(nil, "ARTWORK")
	disc.Tex:SetAllPoints()
	if HasAtlas(DISC_ATLAS) then
		disc.Tex:SetAtlas(DISC_ATLAS, false)
	else
		disc.Tex:SetTexture(CIRCLE_MASK)
		disc.Tex:SetVertexColor(0, 0, 0, 0.9)
	end
	disc.Skull = disc:CreateTexture(nil, "OVERLAY")
	disc.Skull:SetPoint("CENTER")
	disc.Skull:Hide()
	disc.Combat = disc:CreateTexture(nil, "OVERLAY", nil, 1)
	disc.Combat:SetPoint("CENTER")
	disc.Combat:Hide()
	f.Level = Shadowed(disc:CreateFontString(nil, "OVERLAY"))
	f.Level:SetPoint("CENTER", disc, "CENTER", 0, 0)
	f.Level:SetJustifyH("CENTER")
	f.Disc = disc
end

-- The plate's rim, always gold (the threat shows as the glow round it, UF.SetGlow): brighter
-- under the mouse; the line after the square portrait and the one between the bars with it.
function UF.PaintRim(f)
	local plate = f.Plate
	Skin.SetState(plate, f.hovered and "hover" or "normal")
	local r, g, b, a = plate.fuiRim:GetVertexColor()
	f.Portrait.Divider:SetVertexColor(r, g, b, a)
	-- (the rim over the bars, and over the square portrait, instead of the plate's own under them)
	f.RimOver.Tex:SetVertexColor(r, g, b, a)
	f.RimOver.Line:SetVertexColor(r, g, b, a)
	plate.fuiRim:SetVertexColor(r, g, b, 0)
end

-- The glow round the plate: nil (none), "calm" (a soft steady glow: you are close to pulling
-- it, or your own threat on something) or "pulse" (it is on you: attacking or targeting you),
-- in color ({r, g, b}).
function UF.SetGlow(f, color, mode)
	local glow = f.Glow
	if not (color and mode) then
		glow.Pulse:Stop()
		glow:Hide()
		return
	end
	glow:SetVertexColor(color[1], color[2], color[3], 1)
	glow:Show()
	if mode == "pulse" then
		if not glow.Pulse:IsPlaying() then glow.Pulse:Play() end
	else
		glow.Pulse:Stop()
		glow:SetAlpha(GLOW_CALM)
	end
end

function UF.SetHover(f, on)
	f.hovered = on and true or nil
	UF.PaintRim(f)
end


--[[ Layout (out of combat) ]]--

local function Sizes(f)
	local s = UF.SIZES[UF.SizeKey(f)]
	local width = s.width or UF.Opt(f, "width")
	return s, width
end

-- dx, dy from the ring's centre and the size of a spot
local function Spot(f, spot)
	local D = f.ringSize
	local angle = math.rad(spot[1])
	local dx = math.cos(angle) * spot[2] * D * f.outward
	local dy = math.sin(angle) * spot[2] * D
	return dx, dy, spot[3] * D
end

local function PlaceAtSpot(f, region, spot)
	local dx, dy, size = Spot(f, spot)
	region:ClearAllPoints()
	region:SetSize(size, size)
	region:SetPoint("CENTER", f.Ring, "CENTER", dx, dy)
end

-- A point on the game's target frame (1x, from its top left) -> from our ring's centre
function UF.FromBlizzardTarget(f, x, y)
	local k = f.ringSize / BLIZZ.D
	local dx, dy = (x - BLIZZ.target[1]) * k, (y - BLIZZ.target[2]) * k
	if f.info.side == "LEFT" then dx = -dx end
	return dx, dy, k
end
UF.BLIZZARD_FRAME_WIDTH = BLIZZ.frameW

-- The portrait's masks round (the ring) or square (the square style).
local function SetMasks(f, square)
	if f.squareMasks == square then return end
	f.squareMasks = square
	local file = square and SQUARE_MASK or CIRCLE_MASK
	f.Portrait.Mask:SetTexture(file, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
	f.Portrait.BackMask:SetTexture(file, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
end

-- The square picture's crop: a player's render (head and shoulders, small in the middle, made
-- for the ring's circle) zoomed in further than a creature's. Elements.lua UpdatePortrait again
-- with each unit.
function UF.SquareCrop(f, player)
	if not f.square then return end
	local crop = player and SQUARE_CROP_PLAYER or SQUARE_CROP
	f.Portrait.Tex:SetTexCoord(crop, 1 - crop, crop, 1 - crop)
end

-- The square portrait's two outer corners rounded as the plate's (its fill's corner art, white
-- outside the curve: the rest of the picture untouched), on (square) or off (the ring).
local function SquareCorners(f, on)
	local portrait = f.Portrait
	if not portrait.Corners then
		if not (on and portrait.CreateMaskTexture and portrait.Tex.AddMaskTexture) then return end
		portrait.Corners = {}
		for _, corner in ipairs(f.info.side == "LEFT" and LEFT_CORNERS or RIGHT_CORNERS) do
			local mask = portrait:CreateMaskTexture()
			mask:SetTexture(T.Texture("corner_" .. corner[1]), "CLAMPTOWHITE", "CLAMPTOWHITE")
			mask:SetSize(CORNER_SIZE, CORNER_SIZE)
			mask:SetPoint(corner[2], portrait, corner[2])
			table.insert(portrait.Corners, mask)
		end
	end
	if portrait.cornersOn == on then return end
	portrait.cornersOn = on
	for _, mask in ipairs(portrait.Corners) do
		for _, region in ipairs({portrait.Tex, portrait.Back}) do
			if on then region:AddMaskTexture(mask) else region:RemoveMaskTexture(mask) end
		end
	end
end

local function LayoutRing(f, D)
	local left = f.info.side == "LEFT"
	SetMasks(f, false)
	SquareCorners(f, false)
	f.Portrait.Tex:SetTexCoord(0, 1, 0, 1)
	f.Portrait.Divider:Hide()
	f.Disc.Tex:Show()
	local ring = f.Ring
	local edge = left and "LEFT" or "RIGHT"
	ring:ClearAllPoints()
	ring:SetSize(D, D)
	ring:SetPoint("CENTER", f, edge, left and D / 2 or -D / 2, 0)

	-- the art at the atlas's own scale, out to its edge on the outer side
	local w = D / (RING_BOX[2] - RING_BOX[1])
	local h = D / (RING_BOX[4] - RING_BOX[3])
	local past = (1 - RING_BOX[2]) * w
	local art, tint = ring.Art, ring.Tint
	art:ClearAllPoints()
	art:SetPoint("TOPLEFT", ring, "TOPLEFT", left and -past or 0, RING_BOX[3] * h)
	art:SetPoint("BOTTOMRIGHT", ring, "BOTTOMRIGHT", left and 0 or past, -(1 - RING_BOX[4]) * h)
	ring.hasArt = CropRing(art, left)
	ring:SetShown(ring.hasArt)
	local size = (MASK_NEAR + MASK_OUTER) * D
	local shift = (MASK_OUTER - MASK_NEAR) / 2 * D
	ring.Mask:ClearAllPoints()
	ring.Mask:SetSize(size, size)
	ring.Mask:SetPoint("CENTER", ring, "CENTER", left and -shift or shift, 0)

	-- the glow follows the art exactly, cut to the rim's circle
	tint:SetTexture(art:GetTexture())
	tint:SetTexCoord(art:GetTexCoord())
	tint:ClearAllPoints()
	tint:SetAllPoints(art)
	ring.TintMask:ClearAllPoints()
	ring.TintMask:SetSize(D * TINT_SHARE, D * TINT_SHARE)
	ring.TintMask:SetPoint("CENTER", ring, "CENTER")

	-- the portrait inside it
	local portrait = f.Portrait
	portrait:ClearAllPoints()
	portrait:SetAllPoints(ring)
	local back, face = D * PORTRAIT_BACK_SHARE, D * PORTRAIT_SHARE
	portrait.Back:ClearAllPoints()
	portrait.Back:SetSize(back, back)
	portrait.Back:SetPoint("CENTER")
	portrait.BackMask:ClearAllPoints()
	portrait.BackMask:SetAllPoints(portrait.Back)
	portrait.Tex:ClearAllPoints()
	portrait.Tex:SetSize(face, face)
	portrait.Tex:SetPoint("CENTER")
	portrait.Mask:ClearAllPoints()
	portrait.Mask:SetAllPoints(portrait.Tex)
end

-- The square style: the portrait P x P (the plate's height) on the ring's side, its outer
-- corners cut as the plate's and the rim over it, a line in the rim's colour after it; the level's slot
-- in the name row (placed by LayoutBars). The ring frame stays (hidden) on the square: the
-- icons and the combo points are placed around it.
local function LayoutSquare(f, s, P)
	local left = f.info.side == "LEFT"
	local edge = left and "LEFT" or "RIGHT"
	local ring = f.Ring
	ring:ClearAllPoints()
	ring:SetSize(P, P)
	ring:SetPoint(edge, f, edge, 0, 0)
	ring.hasArt = false
	ring:Hide()

	local portrait = f.Portrait
	portrait:ClearAllPoints()
	portrait:SetAllPoints(ring)
	SetMasks(f, true)
	for _, region in ipairs({portrait.Back, portrait.Tex}) do
		region:ClearAllPoints()
		region:SetAllPoints(ring)
	end
	portrait.BackMask:ClearAllPoints()
	portrait.BackMask:SetAllPoints(portrait.Back)
	portrait.Mask:ClearAllPoints()
	portrait.Mask:SetAllPoints(portrait.Tex)
	UF.SquareCrop(f, f.portraitPlayer)
	SquareCorners(f, true)
	local divider = portrait.Divider
	divider:ClearAllPoints()
	divider:SetWidth(1)
	divider:SetPoint(left and "TOPLEFT" or "TOPRIGHT", ring, left and "TOPRIGHT" or "TOPLEFT")
	divider:SetPoint(left and "BOTTOMLEFT" or "BOTTOMRIGHT", ring, left and "BOTTOMRIGHT" or "BOTTOMLEFT")
	divider:Show()

	-- the level: a slot (two digits wide) at the name's start, in the name's size; the skull and
	-- the combat swords in it
	local disc = f.Disc
	disc:SetSize(math.floor(s.name * LEVEL_SLOT + 0.5), s.name + 4)
	disc.Tex:Hide()
	if HasAtlas(SKULL_ATLAS) then disc.Skull:SetAtlas(SKULL_ATLAS, false) end
	disc.Skull:SetSize(s.name + 2, s.name + 2)
	disc.Combat:SetSize(s.name + 4, s.name + 4)
	f.Level:SetFont(BODY_FONT, s.name, "")
	f.Level:SetShadowOffset(1, -1)
end

local function LayoutDisc(f, D)
	local k = D / BLIZZ.D
	local info = C_Texture.GetAtlasInfo(DISC_ATLAS)
	local w = info and info.width or 28
	local h = info and info.height or 28
	-- the game's player frame: the disc's centre from its ring's centre, mirrored with the ring
	local cx, cy = BLIZZ.disc[1] + w / 2, BLIZZ.disc[2] + h / 2
	local dx = (BLIZZ.player[1] - cx) * k * f.outward
	local dy = (cy - BLIZZ.player[2]) * k
	local scale = 0.94 * k -- a little under the art's size, as the game draws it
	local disc = f.Disc
	disc:ClearAllPoints()
	disc:SetSize(w * scale, h * scale)
	disc:SetPoint("CENTER", f.Ring, "CENTER", dx, dy)
	local skull = C_Texture.GetAtlasInfo(SKULL_ATLAS)
	if skull then
		disc.Skull:SetAtlas(SKULL_ATLAS, false)
		disc.Skull:SetSize((skull.width or 16) * scale, (skull.height or 16) * scale)
	end
	-- the swords run corner to corner: a square of COMBAT_SHARE keeps them inside the disc's rim
	local swords = math.min(w, h) * scale * COMBAT_SHARE
	disc.Combat:SetSize(swords, swords)
	f.Level:SetFont(BODY_FONT, math.max(8, math.floor(14 * scale + 0.5)), "")
	f.Level:SetShadowOffset(1, -1)
end

local function LayoutBars(f, s, width, square)
	local left = f.info.side == "LEFT"
	local D, H, inset = s.D, s.H, s.inset
	local near = D - 2 -- the ring's rim on the bars' side: where the texts start
	-- (30/11: the bars run to the plate's edge, no dark margin; its rim is drawn over them,
	-- f.RimOver, their outer corners cut to its shape)
	local healthHeight = H - s.gap - s.power
	-- the bars start under the ring: where the portrait's black disc (round) still covers the
	-- bars' top and bottom corners, 1 px in, so the ring's curve never shows the plate
	local r, y = D * PORTRAIT_BACK_SHARE / 2, H / 2
	local start = math.floor(D / 2 + math.sqrt(math.max(0, r * r - y * y))) - 1
	local pad = 4 + near - start -- the texts' offset from the bars' start
	local frameWidth = D + width
	if square then
		-- right after the portrait (to H) and its line (to H + 1)
		start, pad, frameWidth = H + 1, 4, H + width
	end
	-- (the cast bar's edge on the ring's side: CastBar.lua)
	f.castNear = square and inset or near

	local plate = f.Plate
	plate:ClearAllPoints()
	if square then
		plate:SetAllPoints(f)
	elseif left then
		plate:SetPoint("TOPLEFT", f, "LEFT", D * PLATE_START, H / 2)
		plate:SetPoint("BOTTOMRIGHT", f, "RIGHT", 0, -H / 2)
	else
		plate:SetPoint("TOPRIGHT", f, "RIGHT", -D * PLATE_START, H / 2)
		plate:SetPoint("BOTTOMLEFT", f, "LEFT", 0, -H / 2)
	end

	local health, power = f.Health, f.Power
	health:ClearAllPoints()
	if left then
		health:SetPoint("TOPLEFT", f, "LEFT", start, H / 2)
		health:SetPoint("TOPRIGHT", f, "RIGHT", 0, H / 2)
	else
		health:SetPoint("TOPRIGHT", f, "RIGHT", -start, H / 2)
		health:SetPoint("TOPLEFT", f, "LEFT", 0, H / 2)
	end
	health:SetHeight(healthHeight)
	power:ClearAllPoints()
	power:SetPoint("TOPLEFT", health, "BOTTOMLEFT", 0, -s.gap)
	power:SetPoint("TOPRIGHT", health, "BOTTOMRIGHT", 0, -s.gap)
	power:SetHeight(s.power)
	local line = f.RimOver.Line
	line:ClearAllPoints()
	line:SetPoint("TOPLEFT", health, "BOTTOMLEFT")
	line:SetPoint("BOTTOMRIGHT", power, "TOPRIGHT")
	-- (the outer corners: the plate's own, the masks at the art's size, BarCorners)
	-- the overlays are as long as the bars
	local length = frameWidth - start
	f.barWidth = square and length or (width + D - near)
	f.HealBar:SetWidth(length)
	if f.CostBar then f.CostBar:SetWidth(length) end

	-- texts: the name on the ring's side, the health text on the other, the power value outside
	local name, value, powerText = f.Name, f.HealthText, f.PowerText
	-- (the theme's sharp small text: T.SharpText, as the party frames')
	T.SharpText(name, BODY_FONT, s.name)
	T.SharpText(value, BODY_FONT, s.value)
	name:ClearAllPoints()
	value:ClearAllPoints()
	powerText:ClearAllPoints()
	-- (the square style: the level's slot opens the row, the name after it)
	local disc = f.Disc
	if square then disc:ClearAllPoints() end
	if left then
		value:SetPoint("RIGHT", health, "RIGHT", -TEXT_PAD, 0)
		value:SetJustifyH("RIGHT")
		if square then
			disc:SetPoint("LEFT", health, "LEFT", 2, 0)
			name:SetPoint("LEFT", disc, "RIGHT", 2, 0)
		else
			name:SetPoint("LEFT", health, "LEFT", pad, 0)
		end
		name:SetPoint("RIGHT", value, "LEFT", -4, 0)
		name:SetJustifyH("LEFT")
	else
		value:SetPoint("LEFT", health, "LEFT", TEXT_PAD, 0)
		value:SetJustifyH("LEFT")
		if square then
			disc:SetPoint("RIGHT", health, "RIGHT", -2, 0)
			name:SetPoint("RIGHT", disc, "LEFT", -2, 0)
		else
			name:SetPoint("RIGHT", health, "RIGHT", -pad, 0)
		end
		name:SetPoint("LEFT", value, "RIGHT", 4, 0)
		name:SetJustifyH("RIGHT")
	end
	if s.powerText then
		T.SharpText(powerText, BODY_FONT, s.powerText)
		if left then
			powerText:SetPoint("RIGHT", power, "RIGHT", -TEXT_PAD, 0)
		else
			powerText:SetPoint("LEFT", power, "LEFT", TEXT_PAD, 0)
		end
		powerText:Show()
	else
		powerText:Hide()
	end
end

function UF.Layout(f)
	local s, width = Sizes(f)
	local D = s.D
	local square = UF.IsSquare(f)
	f.outward = f.info.side == "LEFT" and -1 or 1
	f.sizes = s
	f.square = square
	if square then
		local P = s.H -- the portrait: the plate's whole height (its rim drawn over it)
		f.ringSize = P
		f:SetSize(s.H + width, s.H)
		LayoutSquare(f, s, P)
	else
		f.ringSize = D
		f:SetSize(D + width, D)
		LayoutRing(f, D)
		LayoutDisc(f, D)
	end
	LayoutBars(f, s, width, square)
	-- the rim over the bars: over the square portrait too, under the ring's portrait and ring
	f.RimOver:SetFrameLevel(f:GetFrameLevel() + (square and 6 or 4))
	UF.PaintRim(f)

	PlaceAtSpot(f, f.RaidIcon, SPOTS.raid)
	PlaceAtSpot(f, f.LeaderIcon, SPOTS.leader)
	PlaceAtSpot(f, f.QuestIcon, SPOTS.quest)
	PlaceAtSpot(f, f.PvPIcon, SPOTS.pvp)
	if f.RestIcon then PlaceAtSpot(f, f.RestIcon, SPOTS.rest) end

	UF.LayoutCast(f)
	UF.LayoutAuras(f)
	UF.LayoutCombo(f)
	UF.LayoutExtras(f)
end

-- /foui uffont: the font each text really shows (file, size, flags, font object, shadow), the
-- player's and target's beside the first party member's, to compare their looks. (english: a
-- diagnostic)
local function FontLine(label, text)
	if not text then
		print("  " .. label .. ": (none)")
		return
	end
	local file, size, flags = text:GetFont()
	local object = text:GetFontObject()
	local r, g, b, a = text:GetShadowColor()
	local dx, dy = text:GetShadowOffset()
	print(("  %s: %s %s [%s] object=%s shadow=(%.1f,%.1f,%.1f,%.1f) offset=(%s,%s)"):format(label,
		tostring(file), tostring(size), tostring(flags), object and object.GetName and tostring(object:GetName()) or "-",
		r or 0, g or 0, b or 0, a or 0, tostring(dx), tostring(dy)))
end

F:RegisterCommand("uffont", function()
	F:Print("uffont: the texts' fonts")
	for _, unit in ipairs({"player", "target"}) do
		local f = UF.frames[unit]
		FontLine(unit .. " name", f and f.Name)
		FontLine(unit .. " health", f and f.HealthText)
	end
	local party = _G.ForeverUIParty1Frame
	FontLine("party1 name", party and party.name)
	FontLine("party1 value", party and party.value)
end, "unit frames: the font each text shows (player, target, first party member)")
