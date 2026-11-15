--[[
	ForeverUI - TimerBars: the game's timer bars in our look (see Blizzard/Core.lua for the rules)

	Two kinds of "duration bar", each in the look of Blizzard/StatusBars.lua: a dark track in our
	box with the soft gold rim, a rounded (nine-sliced) fill with a soft vertical gradient in the
	bar's own colour a little muted, a faint highlight line along its top, a thin cyan spark at
	its end and sharp text (the theme's font, no outline, a full shadow, on the pixel grid):

	  * the mirror timers: breath, fatigue, feign death (Blizzard_MirrorTimer, loaded with
	    FrameXML on this client; Mainline/MirrorTimer.xml / .lua). MirrorTimerContainer holds
	    three unnamed MirrorTimerTemplate frames (container.mirrorTimers): each a StatusBar
	    (195 x 13, lowered to its frame's level; its fill atlas set per kind in Setup from
	    MirrorTimerAtlas, its value set every frame) and the frame's art (TextBorder, an
	    unnamed background, Border: never touched by code after the XML) and Text (the label,
	    under the bar; SetText in Setup). The art and the game's label go to alpha 0; our label
	    sits centred on the bar (a text of ours on the StatusBar, so it draws over our fill),
	    its text copied from the game's (hooksecurefunc on its SetText). Setup is followed to
	    paint the fill in the kind's colour (by its atlas) and fade the game's fill again
	  * the Cooldown Manager's tracked buff bars (Blizzard_CooldownViewer, BuffBarCooldownViewer;
	    loaded only where the client allows it, so everything waits for it and is guarded).
	    Its items (CooldownViewerBuffBarItemTemplate, from a frame pool: acquired in
	    RefreshLayout, then OnAcquireItemFrame) hold Icon (a frame: Icon texture with a round
	    mask, an overlay ring, Applications) and Bar (a StatusBar, 19 high, fill atlas tinted
	    1, 0.5, 0.25 in the XML; BarBG, Pip anchored on the fill's right, Name, Duration).
	    OnAcquireItemFrame and RefreshLayout are followed: each item is dressed once (pooled
	    frames are reused). The icon goes in our box (mask removed, cropped, the overlay ring
	    faded); BarBG and Pip fade, our spark follows the Pip (its SetShown); Name and Duration
	    get sharp text. The icon-only viewers (Essential, Utility, BuffIcon) are left alone

	Our fill is a texture of ours anchored from the bar's left to the right edge of the game's
	fill texture (faded to alpha 0): the StatusBar sizes its fill itself, so no value (secret or
	not) is read, compared or computed here.

	Taint: only looks. Our textures and texts are made on the game's bars but kept in our own
	weak table (no field written on a game frame); hooks are hooksecurefunc only (each mirror
	timer's Setup and its Text's SetText; the viewer's OnAcquireItemFrame and RefreshLayout;
	each item's Pip SetShown); nothing of the game's is shown, hidden, moved, sized or scripted.
	Our coloured textures get their alpha in their colour (never SetAlpha). The first pass waits
	for the end of combat; an item acquired later in combat is dressed then (no geometry of the
	game's is touched).
--]]

local _, F = ...
local T = F.Theme

F.AddStrings({
	OPT_SKIN_TIMERBARS = "Timer bars in ForeverUI's look",
	OPT_SKIN_TIMERBARS_TIP = "The breath, fatigue and feign death bars and the Cooldown Manager's tracked buff bars in a dark rounded box with a thin gold rim, a soft rounded fill in the bar's own colour, icons in our boxes and sharp text. When and where they show stay the game's.",
}, {
	OPT_SKIN_TIMERBARS = "Barras de duração no visual do ForeverUI",
	OPT_SKIN_TIMERBARS_TIP = "As barras de fôlego, fadiga e fingir de morto e as barras de bônus rastreados do Gerenciador de Recargas numa caixa escura arredondada com filete dourado fino, preenchimento arredondado suave na cor da própria barra, ícones nas nossas caixas e texto nítido. Quando e onde aparecem continuam como no jogo.",
})

local OUT = 2 -- our box past the bar (the fill inside its rim)
local BUFF_LEFT = 2 -- a buff bar's box starts this far inside the bar (a gap after the icon's box)
local TOP_LIFT, BOTTOM_DIM = 0.12, 0.3 -- the fill's gradient: toward white at the top, darker at the bottom
local MUTE = 0.82 -- the bar's colour toned down
local GLOSS_ALPHA = 0.1 -- the highlight line along the fill's top
local SPARK_ALPHA = 0.85
local SPARK_WIDTH = 1
local TRACK = {0.045, 0.048, 0.056} -- the track (opaque)
local MIRROR_TEXT_SIZE = 11
local BAR_TEXT_SIZE = 12 -- a buff bar's texts when the game's size cannot be read
local BODY_FONT = T.font.Body:GetFont()
local NUMBER_FONT = T.font.Number:GetFont()

-- The mirror timers' colours by the game's fill atlas ("ui-castingbar-filling-<kind>"): data
-- colours, so they live here and not in the theme's tokens.
local MIRROR_COLOURS = {
	standard = {1.00, 0.72, 0.18}, -- fatigue (and the spirit timer): the cast bar's gold
	applyingcrafting = {0.27, 0.60, 1.00}, -- breath: blue
	channel = {0.36, 0.80, 0.42}, -- feign death: the channel's green
}
local MIRROR_DEFAULT = MIRROR_COLOURS.standard
local BUFF_DEFAULT = {1.0, 0.5, 0.25} -- the buff bar's tint in the game's XML

local TimerBars = {}
local parts = setmetatable({}, {__mode = "k"}) -- a game bar / item / viewer -> what we drew on it


--[[ Pieces ]]--

local function Kit() return F.SkinKit end

local function IsFrame(value)
	return type(value) == "table" and type(value.GetObjectType) == "function"
		and not (value.IsForbidden and value:IsForbidden())
end

local function Readable(value)
	return type(value) == "number" and not (F.IsSecret and F.IsSecret(value))
end

-- the fill's gradient in colour (r, g, b), muted, the alpha in the colour
local function PaintFill(fill, r, g, b)
	r, g, b = r * MUTE, g * MUTE, b * MUTE
	local function Lift(c) return math.min(c + (1 - c) * TOP_LIFT, 1) end
	local dim = 1 - BOTTOM_DIM
	if fill.SetGradient and CreateColor then
		fill:SetGradient("VERTICAL", CreateColor(r * dim, g * dim, b * dim, 1), CreateColor(Lift(r), Lift(g), Lift(b), 1))
	else
		fill:SetVertexColor(r, g, b, 1)
	end
end

-- text sharp: our font at size, no outline, a full shadow, on whole screen pixels
local function Sharp(text, path, size)
	if not (IsFrame(text) and text.SetFont and path) then return end
	text:SetFont(path, size, "")
	text:SetShadowColor(0, 0, 0, 1)
	text:SetShadowOffset(1, -1)
	if text.SetSnapToPixelGrid then
		text:SetSnapToPixelGrid(true)
		if text.SetTexelSnappingBias then text:SetTexelSnappingBias(0) end
	end
end

-- the game's whole font size of text, or fallback
local function SizeOf(text, fallback)
	if not (IsFrame(text) and text.GetFont) then return fallback end
	local _, size = text:GetFont()
	if not Readable(size) or size <= 0 then return fallback end
	return math.floor(size + 0.5)
end

-- Our box, track, fill, gloss and spark on a game StatusBar; left: the box's left edge from the
-- bar's (negative: past it). Returns the refs (kept in parts by the caller).
local function BarBox(bar, left)
	local K = Kit()
	local refs = {bar = bar}
	local track = K.Sliced(bar, "fill", "BACKGROUND", -8)
	track:SetVertexColor(TRACK[1], TRACK[2], TRACK[3], 1)
	local rim = K.Sliced(bar, "rim", "BORDER", 0, "rimSoft")
	for _, texture in ipairs({track, rim}) do
		texture:SetPoint("TOPLEFT", bar, "TOPLEFT", left, OUT)
		texture:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", OUT, -OUT)
	end
	refs.left = left + OUT -- the fill's left edge from the bar's
	refs.fill = K.Sliced(bar, "fill", "ARTWORK", 5)
	local gloss = bar:CreateTexture(nil, "ARTWORK", nil, 6)
	gloss:SetColorTexture(1, 1, 1, GLOSS_ALPHA)
	gloss:SetHeight(1)
	gloss:SetPoint("TOPLEFT", refs.fill, "TOPLEFT", 3, -1)
	gloss:SetPoint("TOPRIGHT", refs.fill, "TOPRIGHT", -3, -1)
	refs.gloss = gloss
	local spark = bar:CreateTexture(nil, "ARTWORK", nil, 7)
	spark:SetColorTexture(T.RGBA("accent", SPARK_ALPHA))
	spark:SetWidth(SPARK_WIDTH)
	refs.spark = spark
	return refs
end

-- Our fill from the bar's left to the right edge of the game's fill (faded), the spark on that
-- edge. Again whenever the game may have set a new fill texture.
local function AnchorFill(refs)
	local bar = refs.bar
	local game = bar.GetStatusBarTexture and bar:GetStatusBarTexture()
	if not IsFrame(game) then
		refs.fill:Hide()
		refs.gloss:Hide()
		refs.spark:Hide()
		return
	end
	Kit().Fade(game)
	local fill = refs.fill
	fill:ClearAllPoints()
	fill:SetPoint("TOPLEFT", bar, "TOPLEFT", refs.left, 0)
	fill:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", refs.left, 0)
	fill:SetPoint("RIGHT", game, "RIGHT", 0, 0)
	fill:Show()
	refs.gloss:Show()
	local spark = refs.spark
	spark:ClearAllPoints()
	spark:SetPoint("TOP", game, "TOPRIGHT", 0, 0)
	spark:SetPoint("BOTTOM", game, "BOTTOMRIGHT", 0, 0)
end


--[[ A. The mirror timers ]]--

-- the colour of a mirror timer kind ("BREATH", ...): by the game's atlas for it
local function MirrorColour(timer)
	if type(timer) ~= "string" or (F.IsSecret and F.IsSecret(timer)) then return MIRROR_DEFAULT end
	local atlases = _G.MirrorTimerAtlas
	local atlas = type(atlases) == "table" and atlases[timer]
	local kind = type(atlas) == "string" and atlas:lower():match("filling%-(.+)$")
	if kind and MIRROR_COLOURS[kind] then return MIRROR_COLOURS[kind] end
	if timer == "BREATH" then return MIRROR_COLOURS.applyingcrafting end
	if timer == "FEIGNDEATH" then return MIRROR_COLOURS.channel end
	return MIRROR_DEFAULT
end

-- after frame:Setup(timer, value, maxvalue, paused, label)
local function SetupMirror(frame, timer)
	local refs = parts[frame]
	if not refs then return end
	AnchorFill(refs) -- (Setup set the fill's atlas again)
	local colour = MirrorColour(timer)
	PaintFill(refs.fill, colour[1], colour[2], colour[3])
	refs.spark:Show()
end

local function DressMirror(frame)
	if not IsFrame(frame) or parts[frame] then return end
	local bar = frame.StatusBar
	if not (IsFrame(bar) and bar.GetStatusBarTexture) then return end
	local K = Kit()
	K.FadeRegions(frame) -- TextBorder, the background, Border (never set by code)

	local refs = BarBox(bar, -OUT)
	parts[frame] = refs

	-- our label centred on the bar, the game's (under the bar) faded and copied
	local label = bar:CreateFontString(nil, "OVERLAY")
	Sharp(label, BODY_FONT, MIRROR_TEXT_SIZE)
	label:SetTextColor(0.92, 0.92, 0.92, 1)
	label:SetJustifyH("CENTER")
	label:SetWordWrap(false)
	label:SetPoint("CENTER", bar, "CENTER", 0, 0)
	refs.label = label
	local text = frame.Text
	if IsFrame(text) and text.GetText then
		text:SetAlpha(0)
		label:SetText(text:GetText()) -- (whatever it holds, straight to the setter)
		hooksecurefunc(text, "SetText", function(_, value) label:SetText(value) end)
	end

	AnchorFill(refs)
	PaintFill(refs.fill, MIRROR_DEFAULT[1], MIRROR_DEFAULT[2], MIRROR_DEFAULT[3])
	refs.spark:SetShown(frame.timer ~= nil) -- (an empty bar in Edit Mode: no spark at its left edge)
	if type(frame.Setup) == "function" then
		hooksecurefunc(frame, "Setup", function(...) F.Call(SetupMirror, ...) end)
	end
end

local function DressMirrors()
	local container = _G.MirrorTimerContainer
	local list = IsFrame(container) and type(container.mirrorTimers) == "table" and container.mirrorTimers
	if list then
		for _, frame in ipairs(list) do F.Call(DressMirror, frame) end
	end
	for i = 1, 3 do F.Call(DressMirror, _G["MirrorTimer" .. i]) end -- (older clients: named frames)
end


--[[ B. The Cooldown Manager's tracked buff bars ]]--

-- the buff bar's colour (the game's StatusBar colour), or the XML's tint
local function BuffColour(bar)
	if not bar.GetStatusBarColor then return BUFF_DEFAULT end
	local r, g, b = bar:GetStatusBarColor()
	if Readable(r) and Readable(g) and Readable(b) then return {r, g, b} end
	return BUFF_DEFAULT
end

-- the icon in our box: the round mask off, the overlay ring faded, cropped evenly
local function DressBuffIcon(iconFrame)
	if not IsFrame(iconFrame) or parts[iconFrame] then return end
	local icon = iconFrame.Icon
	if not (IsFrame(icon) and icon.SetTexCoord) then return end
	local K = Kit()
	for _, region in ipairs({iconFrame:GetRegions()}) do
		if region ~= icon then
			if region:IsObjectType("MaskTexture") then
				if icon.RemoveMaskTexture then icon:RemoveMaskTexture(region) end
			elseif region:IsObjectType("Texture") then
				region:SetAlpha(0) -- (the overlay ring: never set by code)
			end
		end
	end
	icon:SetTexCoord(K.CROP, 1 - K.CROP, K.CROP, 1 - K.CROP)
	parts[iconFrame] = K.IconBox(iconFrame, icon)
	local count = iconFrame.Applications
	if IsFrame(count) and T.IconText then T.IconText(count, 12) end
end

-- after the Pip's SetShown(shown): our spark along
local function SyncBuffSpark(pip, shown)
	local refs = parts[pip]
	if refs then refs.spark:SetShown(shown) end -- (straight to the setter)
end

local function DressBuffBar(item)
	if not IsFrame(item) or parts[item] then return end
	local bar = item.Bar
	if not (IsFrame(bar) and bar.GetStatusBarTexture) then return end
	local K = Kit()
	local refs = BarBox(bar, BUFF_LEFT)
	parts[item] = refs

	K.Fade(bar.BarBG) -- (never set by code)
	local colour = BuffColour(bar)
	AnchorFill(refs)
	PaintFill(refs.fill, colour[1], colour[2], colour[3])
	if bar.SetStatusBarColor then
		hooksecurefunc(bar, "SetStatusBarColor", function(_, r, g, b)
			if Readable(r) and Readable(g) and Readable(b) then PaintFill(refs.fill, r, g, b) end
		end)
	end

	local pip = bar.Pip
	if IsFrame(pip) and pip.SetShown then
		pip:SetAlpha(0) -- (the game only shows / hides it)
		parts[pip] = refs
		refs.spark:SetShown(pip:IsShown())
		hooksecurefunc(pip, "SetShown", SyncBuffSpark)
	else
		refs.spark:Hide()
	end

	Sharp(bar.Name, BODY_FONT, SizeOf(bar.Name, BAR_TEXT_SIZE))
	Sharp(bar.Duration, NUMBER_FONT, SizeOf(bar.Duration, BAR_TEXT_SIZE))
	for _, text in ipairs({bar.Name, bar.Duration}) do
		if IsFrame(text) and text.SetTextColor then text:SetTextColor(0.92, 0.92, 0.92, 1) end
	end

	F.Call(DressBuffIcon, item.Icon)
end

-- every item the viewer's pool holds now
local function SweepViewer(viewer)
	local pool = viewer.itemFramePool
	if type(pool) ~= "table" or type(pool.EnumerateActive) ~= "function" then return end
	for item in pool:EnumerateActive() do F.Call(DressBuffBar, item) end
end

local function DressViewer()
	local viewer = _G.BuffBarCooldownViewer
	if not IsFrame(viewer) or parts[viewer] then return end
	parts[viewer] = true
	if type(viewer.OnAcquireItemFrame) == "function" then
		hooksecurefunc(viewer, "OnAcquireItemFrame", function(_, item) F.Call(DressBuffBar, item) end)
	end
	if type(viewer.RefreshLayout) == "function" then
		hooksecurefunc(viewer, "RefreshLayout", function(self) F.Call(SweepViewer, self) end)
	end
	F.Call(SweepViewer, viewer)
end


--[[ Module ]]--

function TimerBars.Apply()
	local K = Kit()
	if not K then return end
	K.OutOfCombat(function()
		K.WhenLoaded("Blizzard_MirrorTimer", DressMirrors)
		DressMirrors() -- (loaded with FrameXML: the container may be there under another addon's name)
		K.WhenLoaded("Blizzard_CooldownViewer", DressViewer)
	end)
end

F.Skins:Register("timerbars", TimerBars)
