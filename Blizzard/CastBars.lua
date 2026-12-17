--[[
	ForeverUI - CastBars: the player's cast bar and the weapon swing bars in our look (see
	Blizzard/Core.lua for the rules)

	The player's cast bar (PlayerCastingBarFrame) and the swing bars of this client
	(SwingTimerMainHandFrame / SwingTimerOffHandFrame / SwingTimerRangedFrame, the "Mão
	principal" bar) get the look of Blizzard/StatusBars.lua: our dark rounded box with the thin
	soft rim, our rounded fill (Kit.RoundFill: every bar's look) in our colours (a cast gold, a
	channel cyan, a cast that cannot be interrupted grey, an interrupted / failed one red; the
	swings calm blues and greens), a thin spark of ours at the fill's end, the texts in the theme's fonts and the game's art
	faded. When and where the bars show, their timing, texts, fades and colours of the
	texts stay the game's.

	What the game does with them (read from this client's files):
	  * the cast bar (Blizzard_UIPanels_Game: Shared/CastingBarFrame.lua,
	    Mainline/CastingBarFrame.xml, PlayerCastingBarFrameTemplate 208 x 11) is a StatusBar
	    whose fill is set per state by CastingBarMixin:UpdateBarFillTexture(isFull) (on cast
	    start, delay, the interruptible state changing, stop, interrupt / failure and finish:
	    SetStatusBarTexture(atlas) and SetStatusBarColor(1, 1, 1), the state in self.barType).
	    It is followed (hooksecurefunc on the bar) to put our rounded fill over the game's (held at
	    alpha 0) in the state's colour. The empowered state (an empty atlas: the stage tiers draw
	    it) is left to the game: its fill shows
	  * its art (Border, Background, TextBorder, DropShadow, BorderShield) is never touched by
	    code after the XML; the spark (Spark: SetAtlas in ShowSpark, an alpha animation on
	    interrupt), the end flash (Flash: SetAtlas and alpha animations) and the cast effects
	    (StandardGlow, CraftGlow, ChannelShadow, EnergyGlow, Flakes, Sparkles, wisps, Shine,
	    InterruptGlow: alpha animations) have their region alpha set by the game, so they go
	    to vertex alpha 0 (the flash: tinted in the state's colour instead). ShowSpark /
	    HideSpark are followed to show our spark with the game's
	  * the spell name (Text) gets its font object again from SetLook (edit mode attaching the
	    bar to the player frame or not): followed to set our font again; the time
	    (CastTimeText) and the target name (CastTargetNameText) keep the font we set
	  * the swing bars (Blizzard_SwingTimer, Camelot only, loaded at login) are frames with
	    Background and Border (BACKGROUND, whose alpha ApplyRangePresentation sets on every
	    swing: vertex alpha 0 holds) and a StatusBar (5 / 4 px in) with the fill (its atlas
	    set once in OnLoad), the Pip (shown / hidden by ResetSwingTimer / ClearSwingTimer),
	    TypeLabelShadow, TypeLabel and TimeLabel (fonts never set by code; the text colours,
	    white or red out of range, stay the game's). ApplyRangePresentation ends both Reset
	    and Clear: followed to show our spark with the pip. Out of range the game dims the
	    StatusBar, so our box (on it) dims along
	The StatusBar keeps its fill texture object when the texture changes, so our spark is
	anchored to the fill's right edge. Our box reaches CAST_OUT_X / CAST_OUT_Y px past each
	bar so that a full-height fill stays inside its rounded corners (radius 6) and rim.

	Taint: our textures are made on the game's bars but kept in our own weak table (no field
	is written on a game frame); hooks are hooksecurefunc only (the cast bar's
	UpdateBarFillTexture, ShowSpark, HideSpark and SetLook; each swing bar's
	ApplyRangePresentation); nothing of the game's is shown, hidden, moved, sized or
	scripted. The first pass runs at once, in combat too (none of these bars is protected).
--]]

local _, F = ...
local T = F.Theme
local Safe = F.SkinKit.Safe -- (hooks on hot paths)
local Kit = F.SkinKit

F.AddStrings({
	OPT_SKIN_CASTBARS = "Cast bar and swing bars in ForeverUI's look",
	OPT_SKIN_CASTBARS_TIP = "Your cast bar and the weapon swing bars in a dark rounded box with a thin rim, a clean fill (casts in gold, channels in cyan, interrupted in red) and the theme's fonts. When and where they show stay the game's.",
}, {
	OPT_SKIN_CASTBARS = "Barra de lançamento e barras de golpe no visual do ForeverUI",
	OPT_SKIN_CASTBARS_TIP = "Sua barra de lançamento e as barras de golpe da arma numa caixa escura arredondada com filete fino, preenchimento limpo (lançamentos em dourado, canalizações em ciano, interrompidos em vermelho) e as fontes do tema. Quando e onde aparecem continuam como no jogo.",
})

local CAST_OUT_X, CAST_OUT_Y = 4, 3 -- our box past the bar (the fill clears the 6 px corners and the rim)
local FLASH_ALPHA = 0.6 -- the end flash, tinted

-- The cast bar's states (CastingBarType on this client) -> a theme token.
local CAST_TOKENS = T.castColor
local EMPOWERED = "empowered"

local SWING_TIME_BONUS = 3 -- the swing time a little larger than the game's (read at a glance)

-- The swing bars: calm data colours (not theme tokens), one per hand.
local SWING = {
	{name = "SwingTimerMainHandFrame", colour = {0.45, 0.66, 0.82}}, -- steel blue
	{name = "SwingTimerOffHandFrame", colour = {0.42, 0.72, 0.62}}, -- sage
	{name = "SwingTimerRangedFrame", colour = {0.62, 0.58, 0.84}}, -- lavender
}

-- The cast bar's regions faded: static art (alpha holds) and animated ones (vertex alpha).
local CAST_ART = {"Border", "Background", "TextBorder", "DropShadow", "BorderShield"}
local CAST_FX = {"Spark", "StandardGlow", "CraftGlow", "ChannelShadow", "EnergyGlow", "Flakes01", "Flakes02",
	"Flakes03", "BaseGlow", "WispGlow", "Sparkles01", "Sparkles02", "Shine", "InterruptGlow"}

local CastBars = {}
local parts = setmetatable({}, {__mode = "k"}) -- a game bar -> {box, rim, spark}


--[[ Pieces ]]--

local function Fade(region, vertex)
	if type(region) == "table" and region.SetAlpha then Kit.Fade(region, vertex) end
end

-- Our box (fill and rim) around a bar, on owner.
local function Box(owner, bar)
	return T.Bars.Track(owner, bar, CAST_OUT_X, CAST_OUT_Y)
end

-- text in one of our fonts at the game's size (plus bonus px), outlined (it sits on the fill or
-- on the world)
local function Font(text, font, bonus)
	if type(text) ~= "table" or not text.GetFont then return end
	local _, size = text:GetFont()
	local path = T.font[font]:GetFont()
	if type(size) ~= "number" or size <= 0 or not path then return end
	text:SetFont(path, size + (bonus or 0), "OUTLINE")
end


--[[ The cast bar's look: shared with the nameplates' cast bars (Blizzard/Nameplates.lua) ]]--

-- What a CastingBarMixin bar gets on both: our rounded fill (Kit.RoundFill: every bar's look)
-- in the state's colour (T.castColor), the end flash tinted the same, our thin spark in place
-- of the game's, the icon cropped. The empowered state stays the game's own fill. The
-- box, the art faded and the fonts are each file's own (the plates keep the interrupt shield,
-- the only sign of a secret state, and their slug font).
local Look = {FX = CAST_FX}
F.CastBarLook = Look

-- The state's token, or nil for the empowered state (left to the game); a secret state: gold.
function Look.Token(bar)
	local barType = bar.barType
	if canaccessvalue and not canaccessvalue(barType) then return "gold" end
	if barType == EMPOWERED then return end
	return CAST_TOKENS[barType] or "gold"
end

-- A thin spark of ours at the right edge of statusBar's fill (hidden until the game shows its
-- own), or nil when the bar has no fill yet.
function Look.Spark(statusBar)
	local fill = statusBar:GetStatusBarTexture()
	if not fill then return end
	return Kit.FillSpark(statusBar, fill)
end

-- after bar:UpdateBarFillTexture(isFull); refs.round: our fill (Kit.RoundFill), refs.spark: ours
function Look.Paint(bar, refs)
	local token = Look.Token(bar)
	if not token then
		if refs.spark then refs.spark:Hide() end
		Kit.RoundFillOff(refs.round)
		return
	end
	local r, g, b = T.RGBA(token)
	Kit.RoundFillOn(refs.round, bar:GetStatusBarTexture()) -- (the game may have made a new one)
	Kit.PaintRoundFill(refs.round, r, g, b)
	if Kit.IsFrame(bar.Flash) and bar.Flash.SetVertexColor then bar.Flash:SetVertexColor(r, g, b, FLASH_ALPHA) end
end

-- after bar:ShowSpark() / bar:HideSpark(): ours shown with the game's (faded: ShowSpark sets
-- its atlas again)
function Look.SyncSpark(bar, refs)
	if not refs.spark then return end
	Fade(bar.Spark, true)
	local shown = Kit.IsFrame(bar.Spark) and bar.Spark:IsShown() and Look.Token(bar) ~= nil
	refs.spark:SetShown(shown and true or false)
end

function Look.CropIcon(bar)
	local icon = bar.Icon
	if Kit.IsFrame(icon) and icon.SetTexCoord then
		icon:SetTexCoord(Kit.CROP, 1 - Kit.CROP, Kit.CROP, 1 - Kit.CROP)
	end
end

local Spark = Look.Spark


--[[ The cast bar ]]--

local function PaintCast(bar)
	local refs = parts[bar]
	if refs then Look.Paint(bar, refs) end
end

local function SyncCastSpark(bar)
	local refs = parts[bar]
	if refs then Look.SyncSpark(bar, refs) end
end

-- after bar:SetLook(look): the spell name's font object comes back
local function FontCast(bar)
	if not parts[bar] then return end
	Font(bar.Text, "Body")
	Font(bar.CastTimeText, "Number")
	Font(bar.CastTargetNameText, "Body")
end

local function DressCast(bar)
	if parts[bar] or type(bar) ~= "table" or type(bar.UpdateBarFillTexture) ~= "function" then return end
	local box, rim = Box(bar, bar)
	parts[bar] = {box = box, rim = rim, spark = Spark(bar), round = Kit.RoundFill(bar, "ARTWORK", 1)}
	for _, key in ipairs(CAST_ART) do Fade(bar[key]) end
	for _, key in ipairs(CAST_FX) do Fade(bar[key], true) end
	Look.CropIcon(bar)

	PaintCast(bar)
	SyncCastSpark(bar)
	FontCast(bar)
	hooksecurefunc(bar, "UpdateBarFillTexture", Safe(PaintCast))
	if type(bar.ShowSpark) == "function" then hooksecurefunc(bar, "ShowSpark", Safe(SyncCastSpark)) end
	if type(bar.HideSpark) == "function" then hooksecurefunc(bar, "HideSpark", Safe(SyncCastSpark)) end
	if type(bar.SetLook) == "function" then hooksecurefunc(bar, "SetLook", Safe(FontCast)) end
end


--[[ The swing bars ]]--

-- after frame:ApplyRangePresentation() (the end of ResetSwingTimer and ClearSwingTimer)
local function SyncSwingSpark(frame)
	local refs = parts[frame]
	local pip = refs and refs.statusBar.Pip
	if refs and refs.spark then refs.spark:SetShown(type(pip) == "table" and pip:IsShown() and true or false) end
end

local function DressSwing(frame, colour)
	if parts[frame] or type(frame) ~= "table" then return end
	local statusBar = frame.StatusBar
	if type(statusBar) ~= "table" or type(statusBar.SetStatusBarTexture) ~= "function" then return end
	Fade(frame.Background, true)
	Fade(frame.Border, true)
	Fade(statusBar.TypeLabelShadow, true)
	Fade(statusBar.Pip, true)

	-- the box on the StatusBar: the game dims it out of range, ours along
	local box, rim = Box(statusBar, statusBar)
	local round = Kit.RoundFill(statusBar, "ARTWORK", 1)
	Kit.RoundFillOn(round, statusBar:GetStatusBarTexture())
	Kit.PaintRoundFill(round, colour[1], colour[2], colour[3])
	parts[frame] = {box = box, rim = rim, statusBar = statusBar, spark = Spark(statusBar), round = round}
	Font(statusBar.TypeLabel, "Body")
	Font(statusBar.TimeLabel, "Number", SWING_TIME_BONUS) -- (once: the bar is dressed once)

	SyncSwingSpark(frame)
	if type(frame.ApplyRangePresentation) == "function" then
		hooksecurefunc(frame, "ApplyRangePresentation", Safe(SyncSwingSpark))
	end
end

local function DressSwings()
	local waiting = false
	for _, swing in ipairs(SWING) do
		local frame = _G[swing.name]
		if frame ~= nil and Kit.MustWait(frame) then
			waiting = true -- (a protected bar: after combat)
		else
			F.Call(DressSwing, frame, swing.colour)
		end
	end
	if waiting then Kit.OutOfCombat(DressSwings) end
end


--[[ Module ]]--

-- Dressed at once, in combat too (a /reload in combat no longer leaves the bars in the game's look
-- until it ends): only looks, on bars that are not protected (Kit.MustWait's rule: a protected one
-- alone would wait out combat).
function CastBars.Apply()
	local bar = _G.PlayerCastingBarFrame
	if Kit.MustWait(bar) then
		Kit.OutOfCombat(function() DressCast(_G.PlayerCastingBarFrame) end)
	else
		F.Call(DressCast, bar)
	end
	Kit.WhenLoaded("Blizzard_SwingTimer", DressSwings)
end

F.Skins:Register("castbars", CastBars, {section = "hud"})
