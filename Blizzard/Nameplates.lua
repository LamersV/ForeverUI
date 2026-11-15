--[[
	ForeverUI - Nameplates: the game's nameplates in ForeverUI's look (see Blizzard/Core.lua for the rules)

	Each plate's health bar sits in our dark rounded box with the thin soft rim (the accent rim
	on the target, gold on the focus) and gets a flat fill; the colour of the fill stays the
	game's (reaction, class, tapped, threat). The name and the health text are in the theme's
	main font with a full shadow (as on our unit frames), the level in a small matching box
	(its difficulty colour is the game's, written into the text), and the cast bar in the look
	of Blizzard/CastBars.lua. Raid marks, threat glow and flash, auras and widgets stay the game's.

	What the game does with them (read from this client's Blizzard_NamePlates, Camelot build):
	  * NamePlateDriverFrame (NamePlateDriverMixin) takes NAME_PLATE_UNIT_ADDED and its
	    FORBIDDEN_ twin in OnNamePlateAdded(token): the plate (C_NamePlate) acquires a unit frame
	    from a pool (NamePlateUnitFrameTemplate, or ForbiddenNamePlateUnitFrameTemplate: those
	    are forbidden and skipped) and SetUnit runs ApplyFrameOptions -> UpdateAnchors, then
	    OnUnitSet. Unit frames are recycled between plates: we dress a unit frame once
	  * ApplyFrameOptions sets the font objects of name and health texts and their heights, the
	    level and cast texts' heights; it ends with UpdateAnchors, which sets the fill texture
	    again (healthBar.barTexture: an atlas, or UI-TargetingFrame-BarFill for the Classic
	    style), the bar's back (bgTexture: an atlas, or the Classic Nameplate-Border) and the
	    name's font height, and runs the cast bar's ApplyStyleAndAnchoring (Background,
	    Spark, Border). UpdateAnchors is followed to put our fonts and fill back
	  * the fill colour comes from CompactUnitFrame_UpdateHealthColor (SetStatusBarColor, kept);
	    the target / focus border (healthBar.selectedBorder, PlayerLevelDiffFrame.selectedBorder)
	    is only shown / hidden / tinted: alpha 0 holds. UpdateIsTarget / UpdateIsFocus are
	    followed to tint our rims (isTarget / isFocus read, never written)
	  * the level (Camelot: PlayerLevelDiffFrame, its box an atlas, its text coloured with a
	    colour code by CompactUnitFrame_UpdatePlayerLevelDiff) keeps our font
	  * the cast bar (CastBarsContainer.castBar, a CastingBarMixin) sets its fill per state in
	    UpdateBarFillTexture (followed) and its spark in ShowSpark / HideSpark (followed). Its
	    state may be secret: then the fill is gold. The interrupt shield and the important /
	    targeted-cast glows stay the game's (the shield is the only sign of a secret state)

	Taint: our textures are made on the game's frames but kept in our own weak table keyed by
	the unit frame; hooks are hooksecurefunc only; nothing of the game's is shown, hidden,
	moved, sized or scripted. Values the game may keep secret (target state, cast state) are
	checked with canaccessvalue before any test.
--]]

local _, F = ...
local T = F.Theme

F.AddStrings({
	OPT_SKIN_NAMEPLATES = "Nameplates in ForeverUI's look",
	OPT_SKIN_NAMEPLATES_TIP = "The nameplates over units in a dark rounded box with a thin rim (cyan on your target), a clean fill in the game's colours, the theme's font and a matching level box and cast bar. Which plates show and their colours stay the game's.",
}, {
	OPT_SKIN_NAMEPLATES = "Placas de nome no visual do ForeverUI",
	OPT_SKIN_NAMEPLATES_TIP = "As placas de nome sobre as unidades numa caixa escura arredondada com filete fino (ciano no seu alvo), preenchimento limpo nas cores do jogo, a fonte do tema e caixa de nível e barra de lançamento combinando. Quais placas aparecem e suas cores continuam como no jogo.",
})

local OUT_X, OUT_Y = 3, 3 -- our box past a bar (the fill clears the rounded corners)
local BAR_TEXTURE = "Interface\\Buttons\\WHITE8x8"
local SPARK_WIDTH = 2
local FLASH_ALPHA = 0.6
local BODY_FONT = T.font.Body:GetFont()

local CAST_TOKENS = {
	standard = "gold", applyingcrafting = "gold", applyingtalents = "gold",
	channel = "accent", uninterruptable = "textMuted", interrupted = "danger",
}
local EMPOWERED = "empowered"
local CAST_ART = {"Background", "Border"}
local CAST_FX = {"Spark", "StandardGlow", "CraftGlow", "ChannelShadow", "EnergyGlow", "Flakes01", "Flakes02",
	"Flakes03", "BaseGlow", "WispGlow", "Sparkles01", "Sparkles02", "Shine", "InterruptGlow"}

local Nameplates = {}
local parts = setmetatable({}, {__mode = "k"}) -- a unit frame (or its cast bar) -> what we drew on it


--[[ Pieces ]]--

local function Usable(value)
	return F.SkinKit.IsFrame(value)
end

local function Fade(region, vertex)
	if Usable(region) and region.SetAlpha then F.SkinKit.Fade(region, vertex) end
end

-- a plain boolean, or false for a value the game keeps secret
local function Bool(value)
	if canaccessvalue and not canaccessvalue(value) then return false end
	return value and true or false
end

-- our box (fill and rim) over region, outset past its edges; returns the rim
local function Box(owner, region, outX, outY, bottom)
	local Kit = F.SkinKit
	local box = Kit.Sliced(owner, "fill", "BACKGROUND", -8, "control")
	local rim = Kit.Sliced(owner, "rim", "OVERLAY", 7, "rimSoft")
	for _, texture in ipairs({box, rim}) do
		texture:SetPoint("TOPLEFT", region, "TOPLEFT", -outX, outY)
		texture:SetPoint("BOTTOMRIGHT", region, "BOTTOMRIGHT", outX, -(bottom or outY))
	end
	return rim
end

-- text in the theme's main font at size (the game's when it gives none), no outline, full shadow
local function Font(text, size)
	if not (Usable(text) and text.SetFont) then return end
	if type(size) ~= "number" or size <= 0 then
		local _, own = text:GetFont()
		size = own
	end
	if type(size) ~= "number" or size <= 0 or not BODY_FONT then return end
	text:SetFont(BODY_FONT, size, "")
	text:SetShadowColor(0, 0, 0, 1)
	text:SetShadowOffset(1, -1)
end

local function Option(key)
	local options = _G.NamePlateSetupOptions
	local value = type(options) == "table" and options[key]
	return type(value) == "number" and value or nil
end


--[[ The cast bar ]]--

local function CastToken(bar)
	local barType = bar.barType
	if canaccessvalue and not canaccessvalue(barType) then return "gold" end
	if barType == EMPOWERED then return end
	return CAST_TOKENS[barType] or "gold"
end

-- after bar:UpdateBarFillTexture(isFull)
local function PaintCast(bar)
	local refs = parts[bar]
	if not refs then return end
	local token = CastToken(bar)
	if not token then
		refs.spark:Hide()
		return
	end
	local r, g, b = T.RGBA(token)
	bar:SetStatusBarTexture(BAR_TEXTURE)
	bar:SetStatusBarColor(r, g, b, 1)
	if Usable(bar.Flash) and bar.Flash.SetVertexColor then bar.Flash:SetVertexColor(r, g, b, FLASH_ALPHA) end
end

-- after bar:ShowSpark() / bar:HideSpark()
local function SyncCastSpark(bar)
	local refs = parts[bar]
	if not refs then return end
	Fade(bar.Spark, true)
	local shown = Usable(bar.Spark) and bar.Spark:IsShown() and CastToken(bar) ~= nil
	refs.spark:SetShown(shown and true or false)
end

-- after the game's ApplyStyleAndAnchoring (in UpdateAnchors): its art and fonts again
local function StyleCast(bar)
	for _, key in ipairs(CAST_ART) do Fade(bar[key]) end
	for _, key in ipairs(CAST_FX) do Fade(bar[key], true) end
	local size = Option("castBarFontHeight")
	Font(bar.Text, size)
	Font(bar.CastTargetNameText, size)
end

local function DressCast(bar)
	if parts[bar] or not (Usable(bar) and type(bar.UpdateBarFillTexture) == "function") then return end
	local fill = bar:GetStatusBarTexture()
	if not fill then return end
	local spark = bar:CreateTexture(nil, "OVERLAY", nil, 6)
	spark:SetColorTexture(T.RGBA("text", 0.9))
	spark:SetWidth(SPARK_WIDTH)
	spark:SetPoint("TOP", fill, "TOPRIGHT", 0, 0)
	spark:SetPoint("BOTTOM", fill, "BOTTOMRIGHT", 0, 0)
	spark:Hide()
	parts[bar] = {rim = Box(bar, bar, OUT_X, OUT_Y), spark = spark}
	if Usable(bar.Icon) and bar.Icon.SetTexCoord then
		local crop = F.SkinKit.CROP
		bar.Icon:SetTexCoord(crop, 1 - crop, crop, 1 - crop)
	end

	StyleCast(bar)
	PaintCast(bar)
	SyncCastSpark(bar)
	hooksecurefunc(bar, "UpdateBarFillTexture", PaintCast)
	if type(bar.ShowSpark) == "function" then hooksecurefunc(bar, "ShowSpark", SyncCastSpark) end
	if type(bar.HideSpark) == "function" then hooksecurefunc(bar, "HideSpark", SyncCastSpark) end
end


--[[ A plate's unit frame ]]--

-- after frame:UpdateIsTarget() / UpdateIsFocus(): the rims in the accent (target) or gold (focus)
local function PaintState(frame)
	local refs = parts[frame]
	if not refs then return end
	local token = Bool(frame.isTarget) and "accent" or Bool(frame.isFocus) and "gold" or "rimSoft"
	if refs.token == token then return end
	refs.token = token
	local r, g, b, a = T.RGBA(token)
	refs.rim:SetVertexColor(r, g, b, a)
	if refs.levelRim then refs.levelRim:SetVertexColor(r, g, b, a) end
end

-- after frame:UpdateAnchors() (the end of ApplyFrameOptions): fill, art and fonts again
local function Paint(frame)
	local refs = parts[frame]
	if not refs then return end
	local healthBar = refs.healthBar
	local fill = healthBar.barTexture or healthBar:GetStatusBarTexture()
	if Usable(fill) then fill:SetTexture(BAR_TEXTURE) end
	Fade(healthBar.bgTexture)
	Fade(healthBar.selectedBorder)

	local size = Option("healthBarFontHeight")
	Font(frame.name, size)
	Font(healthBar.Text, size)
	Font(healthBar.LeftText, size)
	Font(healthBar.RightText, size)

	local levelSize = Option("levelFontHeight")
	local level = frame.PlayerLevelDiffFrame
	if Usable(level) then
		Fade(level.playerLevelDiffIcon)
		Fade(level.selectedBorder)
		Font(level.playerLevelDiffText, levelSize)
	end
	if Usable(frame.LevelFrame) then Font(frame.LevelFrame.LevelText, levelSize) end

	if refs.castBar then StyleCast(refs.castBar) end
end

local function Dress(frame)
	if parts[frame] or not Usable(frame) then return end
	local container = frame.HealthBarsContainer
	local healthBar = Usable(container) and container.healthBar
	if not (Usable(healthBar) and type(frame.UpdateAnchors) == "function") then return end

	local refs = {healthBar = healthBar, rim = Box(healthBar, healthBar, OUT_X, OUT_Y)}
	-- the level box: the game's frame starts 5 px right of the bar, 3 above, 2 below
	local level = frame.PlayerLevelDiffFrame
	if Usable(level) then refs.levelRim = Box(level, level, 0, 0, 1) end
	parts[frame] = refs

	local castContainer = frame.CastBarsContainer
	local castBar = Usable(castContainer) and castContainer.castBar
	if Usable(castBar) then
		DressCast(castBar)
		if parts[castBar] then refs.castBar = castBar end
	end

	Paint(frame)
	PaintState(frame)
	hooksecurefunc(frame, "UpdateAnchors", Paint)
	if type(frame.UpdateIsTarget) == "function" then hooksecurefunc(frame, "UpdateIsTarget", PaintState) end
	if type(frame.UpdateIsFocus) == "function" then hooksecurefunc(frame, "UpdateIsFocus", PaintState) end
end

-- a plate (not forbidden: C_NamePlate gives those to the game's code only)
local function DressPlate(plate)
	if not Usable(plate) then return end
	local frame = plate.UnitFrame
	if not Usable(frame) then return end
	if parts[frame] then
		PaintState(frame)
	else
		Dress(frame)
	end
end

-- after NamePlateDriverFrame:OnNamePlateAdded(token)
local function OnAdded(_, token)
	if type(token) ~= "string" or not (C_NamePlate and C_NamePlate.GetNamePlateForUnit) then return end
	DressPlate(C_NamePlate.GetNamePlateForUnit(token))
end

local function Hook()
	local driver = _G.NamePlateDriverFrame
	if not (Usable(driver) and type(driver.OnNamePlateAdded) == "function") then return end
	hooksecurefunc(driver, "OnNamePlateAdded", OnAdded)
	if C_NamePlate and C_NamePlate.GetNamePlates then
		for _, plate in ipairs(C_NamePlate.GetNamePlates()) do F.Call(DressPlate, plate) end
	end
end


--[[ Module ]]--

function Nameplates.Apply()
	F.SkinKit.WhenLoaded("Blizzard_NamePlates", Hook)
end

F.Skins:Register("nameplates", Nameplates)
