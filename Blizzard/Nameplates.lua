--[[
	ForeverUI - Nameplates: the game's nameplates in ForeverUI's look (see Blizzard/Core.lua for the rules)

	Each plate's health bar sits in our dark rounded box with the thin soft rim and gets a flat
	fill. The rim tells the threat the way the game does (red: it attacks you; orange / yellow:
	high threat, or it fights someone of your group; soft gold: no threat); with no threat the
	target's rim is white and the focus' gold, and the target always has a soft white halo.
	The fill of an NPC is recoloured in our unit frames' palette (hostile / neutral / friendly,
	grey when tapped); players keep the game's (class) colours, threat-coloured bars the game's.
	The name, the health texts, the level and the cast texts are in the game's nameplate font
	(Friz Quadrata, outlined, slug-rendered) with a full shadow, the name larger, in a light
	tint of its reaction and a little higher than the game puts it (clear of our rim; its points
	are set again by every UpdateAnchors, which is followed). The health value is on the left of the bar, the percent (gold, as on
	our unit frames) on the right. Raid marks, threat glow and flash, auras and widgets stay the game's.

	What the game does with them (read from this client's Blizzard_NamePlates, Camelot build):
	  * NamePlateDriverFrame (NamePlateDriverMixin) takes NAME_PLATE_UNIT_ADDED and its
	    FORBIDDEN_ twin in OnNamePlateAdded(token): the plate (C_NamePlate) acquires a unit frame
	    from a pool (NamePlateUnitFrameTemplate, or ForbiddenNamePlateUnitFrameTemplate: those
	    are forbidden and skipped) and SetUnit runs ApplyFrameOptions -> UpdateAnchors, then
	    OnUnitSet. Unit frames are recycled between plates: we dress a unit frame once
	  * ApplyFrameOptions sets the font objects of name and health texts (SystemFont_NamePlate or
	    SystemFont_NamePlate_Outlined: FontFamilies with slug="true", so they stay sharp at any
	    scale) and their heights, the level and cast texts' heights; it ends with UpdateAnchors,
	    which sets the fill texture again (healthBar.barTexture: an atlas, or
	    UI-TargetingFrame-BarFill for the Classic style), the bar's back (bgTexture: an atlas,
	    or the Classic Nameplate-Border) and the name's font height, and runs the cast bar's
	    ApplyStyleAndAnchoring (Background, Spark, Border). UpdateAnchors is followed to put our
	    fonts and fill back
	  * fonts: a plain SetFont(file, size) drops the slug rendering; plates are drawn scaled
	    (distance, nameplate size), and the raster glyphs, minified, lose their thin stems
	    ("Croco sco do R o"). So our texts keep the game's slug font object (outlined) and only
	    get its height (SetTextHeight + SetFontHeight, as the game does) and a shadow
	  * the health texts (TextStatusBarMixin, UpdateTextStringWithValues): with value and
	    percent, the percent goes to healthBar.LeftText (anchored at the bar's right end) and the
	    value to healthBar.RightText, just left of it (the mixin swaps the two keys on load). When
	    the texts are inside the bar we fade RightText and show its text (secret-safe: GetText /
	    SetText) in our own font string at the bar's left end; UpdateTextStringWithValues is followed
	  * the fill colour comes from CompactUnitFrame_UpdateHealthColor (SetStatusBarColor; it
	    compares with GetStatusBarColor, so it sets its colour again each time): followed, and an
	    NPC's fill set again in our palette. The name's colour (SetVertexColor) comes from
	    CompactUnitFrame_UpdateName: followed the same way
	  * threat: the game reads UnitThreatSituation("player", unit) for enemy plates; we read the
	    same on UNIT_THREAT_LIST_UPDATE / UNIT_TARGET of a plate unit and on the player's
	    UNIT_THREAT_SITUATION_UPDATE / leaving combat (our own event frame; the plates an event
	    marks are painted once, on the next frame). The reaction colour is kept per frame and
	    read again only on a new unit, UNIT_FACTION / UNIT_FLAGS (tapped, reaction), leaving
	    combat and a threat event that took the unit on or off the threat list: the colour hooks
	    run on every health change
	  * the target / focus border (healthBar.selectedBorder, PlayerLevelDiffFrame.selectedBorder)
	    is only shown / hidden / tinted: alpha 0 holds. UpdateIsTarget / UpdateIsFocus are
	    followed to tint our rims (isTarget / isFocus read, never written)
	  * the level (Camelot: PlayerLevelDiffFrame, anchored 5 px right of the bar, 3 above and 2
	    below it, sized by ApplyFrameOptions; its box an atlas, its text centred on it and
	    coloured with a colour code by CompactUnitFrame_UpdatePlayerLevelDiff, followed): our box
	    is anchored to the bar itself (as tall as the bar's box, 2 px after it, the game's width),
	    the game's text faded and shown in our own font string centred in our box (GetText /
	    SetText: secret-safe). Our textures live on the level frame, so they hide with it
	  * the auras (AurasFrame, NamePlateAurasMixin): its pool makes NameplateAuraItemTemplate
	    frames (Icon masked, an unnamed OVERLAY ring atlas, Cooldown, CountFrame.Count) lazily;
	    RefreshList is followed to dress the new ones in F.AuraLook (Blizzard/Auras.lua: box, rim,
	    cropped icon; the ring faded) and each item's SetAura(aura) to tint the rim (a buff: soft
	    gold; a debuff: its dispel type's colour when readable, else the plain debuff colour).
	    The count gets the plate's slug font (a raster number font loses glyphs on scaled plates)
	  * the cast bar (CastBarsContainer.castBar, a CastingBarMixin) sets its fill per state in
	    UpdateBarFillTexture (followed) and its spark in ShowSpark / HideSpark (followed). Its
	    state may be secret: then the fill is gold. The interrupt shield and the important /
	    targeted-cast glows stay the game's (the shield is the only sign of a secret state). Fill, spark and icon: the
	    player's cast bar's look (F.CastBarLook, Blizzard/CastBars.lua)

	Taint: our textures and font strings are made on the game's frames but kept in our own weak
	table keyed by the unit frame (and its health and cast bars); hooks are hooksecurefunc only;
	nothing of the game's is shown, hidden, moved, sized or scripted. Values the game may keep
	secret (target state, cast state, threat, reaction, unit flags) are checked with
	canaccessvalue before any test.
--]]

local _, F = ...
local T = F.Theme
local Safe = F.SkinKit.Safe -- (hooks on hot paths)

F.AddStrings({
	OPT_SKIN_NAMEPLATES = "Nameplates in ForeverUI's look",
	OPT_SKIN_NAMEPLATES_TIP = "The nameplates over units in a dark rounded box whose rim shows threat (red: attacking you; orange / yellow: high threat or attacking your group), a white halo on your target, a clean fill in the colours of the unit frames, the health value and percent at the two ends of the bar, a larger name and a matching level box and cast bar. Which plates show stays the game's.",
}, {
	OPT_SKIN_NAMEPLATES = "Placas de nome no visual do ForeverUI",
	OPT_SKIN_NAMEPLATES_TIP = "As placas de nome sobre as unidades numa caixa escura arredondada cujo filete mostra a ameaça (vermelho: atacando você; laranja / amarelo: ameaça alta ou atacando seu grupo), halo branco no seu alvo, preenchimento nas cores dos quadros de unidade, vida e porcentagem nas duas pontas da barra, nome maior e caixa de nível e barra de lançamento combinando. Quais placas aparecem continua como no jogo.",
})

local OUT_X, OUT_Y = 3, 3 -- our box past a bar (the fill clears the rounded corners)
local FONT_OBJECT = "SystemFont_NamePlate_Outlined" -- the game's: Friz Quadrata, outlined, slug
local BODY_FONT = T.font.Body:GetFont() -- only if that font object is missing
local NAME_BONUS = 1 -- the name this much larger than the health texts
local TEXT_DELTA = -1 -- the health texts (value, percent) and the level against the game's size
local NAME_LIGHT = 0.55 -- the name's tint: its reaction colour this far toward white
-- the name above the bar: this much higher than the game puts it (2 above the bar, which is our
-- box's rim: OUT_Y), so it clears the rim
local NAME_LIFT = 3
local TEXT_INSET = 4 -- our value text from the bar's left end (the game's percent: 4 from the right)
local GLOW_SPREAD = 5
local LEVEL_GAP = 2 -- between the bar's box and the level box
local LEVEL_WIDTH = 22 -- the level box when the game's frame gives no width

-- the unit frames' colours (Theme/Tokens.lua)
local HOSTILE, NEUTRAL = T.reaction.hostile, T.reaction.neutral
local GREY = T.reaction.grey

-- the cast bar: the look of Blizzard/CastBars.lua (F.CastBarLook); the interrupt shield kept
local CAST_ART = {"Background", "Border"}

local Nameplates = {}
local parts = setmetatable({}, {__mode = "k"}) -- a unit frame (or its health / cast bar) -> what we drew on it
local auras = setmetatable({}, {__mode = "k"}) -- a plate aura item -> its rim
local auraData = setmetatable({}, {__mode = "k"}) -- ... -> the aura it shows (SetAura)
local auraOwners = setmetatable({}, {__mode = "k"}) -- ... -> its plate's auras frame

-- What a plate's right end is now, for Hub/QuestGlow.lua's quest icon: our level box while the
-- game's level frame shows, else the bar's box; nil when the plate is not dressed.
function F.NameplateRightEnd(plate)
	local frame = type(plate) == "table" and plate.UnitFrame
	local refs = frame and parts[frame]
	if not refs then return end
	local level = frame.PlayerLevelDiffFrame
	if refs.levelRim and level and level.IsShown and level:IsShown() then return refs.levelRim end
	return refs.rim
end

-- The bar's box (our rim) of a plate, for Hub/QuestGlow.lua's halo; nil when not dressed.
function F.NameplateBox(plate)
	local frame = type(plate) == "table" and plate.UnitFrame
	local refs = frame and parts[frame]
	return refs and refs.rim
end


--[[ Pieces ]]--

local IsFrame = F.IsFrame

local function Fade(region, vertex)
	if IsFrame(region) and region.SetAlpha then F.SkinKit.Fade(region, vertex) end
end

-- a plain boolean, or false for a value the game keeps secret
local function Bool(value)
	if canaccessvalue and not canaccessvalue(value) then return false end
	return value and true or false
end

local Readable = F.Readable -- (value when it can be read, else nil)

-- our box (fill and rim) over region, outset past its edges; returns the rim
local function Box(owner, region, outX, outY)
	local _, rim = T.Bars.Track(owner, region, outX, outY)
	return rim
end

-- our level box on the level frame, anchored to the bar: as tall as the bar's box, LEVEL_GAP after it
local function LevelBox(level, healthBar)
	local Kit = F.SkinKit
	local box = Kit.Sliced(level, "fill", "BACKGROUND", -8, "track")
	local rim = Kit.Sliced(level, "rim", "OVERLAY", 7, "rimSoft")
	local x = OUT_X + LEVEL_GAP
	for _, texture in ipairs({box, rim}) do
		texture:SetPoint("TOPLEFT", healthBar, "TOPRIGHT", x, OUT_Y)
		texture:SetPoint("BOTTOMLEFT", healthBar, "BOTTOMRIGHT", x, -OUT_Y)
		texture:SetWidth(LEVEL_WIDTH)
	end
	return box, rim
end

-- text in the game's nameplate font (slug, outlined) at size (the text's own when none is
-- given), with a full shadow; a plain SetFont would drop the slug rendering (see the header)
local function Font(text, size)
	if not (IsFrame(text) and text.SetFontObject) then return end
	if type(size) ~= "number" or size <= 0 then
		local _, own = text:GetFont()
		size = Readable(own)
	end
	if type(size) ~= "number" or size <= 0 then return end
	if pcall(text.SetFontObject, text, FONT_OBJECT) then
		text:SetTextHeight(size)
		if text.SetFontHeight then text:SetFontHeight(text:GetLineHeight()) end
	elseif BODY_FONT then
		text:SetFont(BODY_FONT, size, "OUTLINE")
	else
		return
	end
	text:SetShadowColor(0, 0, 0, 1)
	text:SetShadowOffset(1, -1)
end

local function Option(key)
	local options = _G.NamePlateSetupOptions
	local value = type(options) == "table" and options[key]
	return type(value) == "number" and value or nil
end

-- the health texts inside the bar (the name above it): room for the value at the left end
local function SplitHealthText()
	local options, constants = _G.NamePlateSetupOptions, _G.NamePlateConstants
	local styles = type(constants) == "table" and constants.NAME_ANCHOR_STYLES
	if type(options) ~= "table" or type(styles) ~= "table" then return false end
	local style = options.unitNameAnchorStyle
	if style == nil or style == styles.InsideHealthBar then return false end
	return style == styles.CenteredAboveHealthBar or options.healthTextInsideBarWhenNameAboveHealthBar == true
end


--[[ Unit readers (secret-safe) ]]--

local function OnThreatList(unit)
	return Readable(UnitThreatSituation("player", unit)) ~= nil
end

-- an NPC's colour in our palette, or nil to keep the game's (players, dead, unreadable). The
-- reaction is read as the unit frames read it (UnitFrames/Elements.lua UF.ReactionColor: the
-- game's selection type with UnitReaction; an unfriendly or neutral creature is yellow, red
-- only for a hostile one; UnitReaction alone made every "unfriendly" creature red).
local function ReactionColor(unit)
	if Bool(UnitIsPlayer(unit)) or Bool(UnitIsDead(unit)) then return end
	local treatAsPlayer = _G.UnitTreatAsPlayerForDisplay
	if treatAsPlayer and Bool(treatAsPlayer(unit)) then return end
	if Bool(UnitIsTapDenied(unit)) then return GREY end
	local UF = F.UnitFrames
	local c = UF and UF.ReactionColor and UF.ReactionColor(unit)
	-- the game's considerSelectionInCombatAsHostile: a neutral one fighting you is hostile
	if c == NEUTRAL and OnThreatList(unit) then return HOSTILE end
	return c
end

-- the rim's threat colour (r, g, b), or nothing when there is no threat to show
local function ThreatColor(unit)
	local status = Readable(UnitThreatSituation("player", unit))
	if type(status) == "number" and status > 0 and GetThreatStatusColor then
		return GetThreatStatusColor(status)
	end
	-- not on you: does it fight someone of your group?
	if not IsInGroup() or not Bool(UnitAffectingCombat(unit)) then return end
	local target = unit .. "target"
	if Bool(UnitIsUnit(target, "player")) then return end
	if Bool(UnitInParty(target)) or Readable(UnitInRaid(target)) then return T.RGBA("warning") end
end

local function FrameUnit(frame)
	local unit = Readable(frame.unit)
	return type(unit) == "string" and unit or nil
end


--[[ The cast bar ]]--

-- after bar:UpdateBarFillTexture(isFull)
local function PaintCast(bar)
	local refs = parts[bar]
	if refs then F.CastBarLook.Paint(bar, refs) end
end

-- after bar:ShowSpark() / bar:HideSpark()
local function SyncCastSpark(bar)
	local refs = parts[bar]
	if refs then F.CastBarLook.SyncSpark(bar, refs) end
end

-- after the game's ApplyStyleAndAnchoring (in UpdateAnchors): its art and fonts again
local function StyleCast(bar)
	for _, key in ipairs(CAST_ART) do Fade(bar[key]) end
	for _, key in ipairs(F.CastBarLook.FX) do Fade(bar[key], true) end
	local size = Option("castBarFontHeight")
	Font(bar.Text, size)
	Font(bar.CastTargetNameText, size)
end

local function DressCast(bar)
	if parts[bar] or not (IsFrame(bar) and type(bar.UpdateBarFillTexture) == "function") then return end
	local spark = F.CastBarLook.Spark(bar)
	if not spark then return end
	parts[bar] = {rim = Box(bar, bar, OUT_X, OUT_Y), spark = spark, round = F.SkinKit.RoundFill(bar, "ARTWORK", 1)}
	F.CastBarLook.CropIcon(bar)

	StyleCast(bar)
	PaintCast(bar)
	SyncCastSpark(bar)
	hooksecurefunc(bar, "UpdateBarFillTexture", Safe(PaintCast))
	if type(bar.ShowSpark) == "function" then hooksecurefunc(bar, "ShowSpark", Safe(SyncCastSpark)) end
	if type(bar.HideSpark) == "function" then hooksecurefunc(bar, "HideSpark", Safe(SyncCastSpark)) end
end


--[[ Auras ]]--

-- after item:SetAura(aura): the rim by the aura's kind
-- An item's rim by the list it is in (the flags of a secret aura cannot be read one by one): a
-- buff soft gold; a debuff or crowd control in its dispel type's colour, a secret type through
-- the colour curve (F.AuraLook.SecretDebuffRim) with the plate's unit. Out of any list (a loss
-- of control aura) the flags decide when readable.
local function PaintAuraRim(item)
	local rim, aura, aurasFrame = auras[item], auraData[item], auraOwners[item]
	if not rim then return end
	local look = F.AuraLook
	local readable = type(aura) == "table" and not (_G.canaccesstable and not _G.canaccesstable(aura))
		and Readable(aura) ~= nil
	local parent = item:GetParent()
	local isBuff
	if aurasFrame and parent == aurasFrame.BuffListFrame then
		isBuff = true
	elseif aurasFrame and (parent == aurasFrame.DebuffListFrame or parent == aurasFrame.CrowdControlListFrame) then
		isBuff = false
	elseif readable then
		isBuff = Readable(aura.isHarmful) == false or Readable(aura.isHelpful) == true
	end
	if isBuff or isBuff == nil and not readable then
		rim:SetVertexColor(T.RGBA("rimSoft"))
		return
	end
	local name = readable and aura.dispelName
	if readable and name ~= nil and F.IsSecret(name) then
		look.SecretDebuffRim(rim, aura, aurasFrame and Readable(aurasFrame.unitToken))
		return
	end
	local r, g, b = look.TypeRGB(type(name) == "string" and name ~= "" and name or nil)
	rim:SetVertexColor(r, g, b, look.DEBUFF_ALPHA)
end

-- after item:SetAura(aura): kept, painted now (in RefreshList the item is put in its list after
-- SetAura: painted again then, DressAuras)
local function PaintAura(item, aura)
	auraData[item] = aura
	PaintAuraRim(item)
end

local function DressAura(item, aurasFrame)
	if auras[item] or not (IsFrame(item) and IsFrame(item.Icon)) then return end
	local look = F.AuraLook
	local _, rim = look.Box(item, item.Icon)
	auras[item] = rim
	item.Icon:SetTexCoord(look.CROP, 1 - look.CROP, look.CROP, 1 - look.CROP)
	for _, region in ipairs({item:GetRegions()}) do
		if region ~= item.Icon and region:GetObjectType() == "Texture" and region:GetDrawLayer() == "OVERLAY" then
			region:SetAlpha(0) -- the game's round ring
		end
	end
	local countFrame = item.CountFrame
	if IsFrame(countFrame) then Font(countFrame.Count) end
	auraOwners[item] = aurasFrame -- (the pool's items stay with their plate's auras frame)
	if type(item.SetAura) == "function" then hooksecurefunc(item, "SetAura", Safe(PaintAura)) end
end

-- after aurasFrame:RefreshList(listFrame, auraList): the pool's new items dressed, and the items
-- of that list painted (now in it: SetAura ran before RefreshList put them there); the other
-- lists' items were painted by their own RefreshList. Without a list (the first pass): all.
local function DressAuras(aurasFrame, listFrame)
	local pool = aurasFrame.auraItemFramePool
	if not (F.AuraLook and type(pool) == "table" and type(pool.EnumerateActive) == "function") then return end
	local only = IsFrame(listFrame) and listFrame or nil
	for item in pool:EnumerateActive() do
		if not auras[item] then DressAura(item, aurasFrame) end
		if not only or item:GetParent() == only then PaintAuraRim(item) end
	end
end


--[[ A plate's unit frame ]]--

-- the rims: threat first; else white on the target, gold on the focus, soft gold; the halo on the target
local function PaintState(frame)
	local refs = parts[frame]
	if not refs then return end
	local isTarget = Bool(frame.isTarget)
	local unit = FrameUnit(frame)
	local r, g, b, a
	if unit then r, g, b = ThreatColor(unit) end
	if r then
		a = 1
	elseif isTarget then
		r, g, b, a = T.RGBA("text", 0.9)
	elseif Bool(frame.isFocus) then
		r, g, b, a = T.RGBA("gold")
	else
		r, g, b, a = T.RGBA("rimSoft")
	end
	refs.rim:SetVertexColor(r, g, b, a)
	if refs.levelRim then refs.levelRim:SetVertexColor(r, g, b, a) end
	refs.glow:SetShown(isTarget)
end

-- The reaction colour of a frame's unit, read in full (5-6 unit calls) only when it can have
-- changed: a new unit, its UNIT_FACTION / UNIT_FLAGS (tapped, reaction), threat (a neutral one
-- fighting you). CompactUnitFrame_UpdateHealth runs both hooks below on every health change,
-- so per change only death is asked again.
local KEEP = {} -- (cached: keep the game's colour)
local function CachedColor(refs, unit)
	local c = refs.color
	if not c or refs.colorUnit ~= unit then
		c = ReactionColor(unit) or KEEP
		-- (onList: the threat list state this colour was read with; a threat event reads the
		-- colour again only when it changes: Flush)
		refs.color, refs.colorUnit, refs.onList = c, unit, OnThreatList(unit)
	end
	if c == KEEP or Bool(UnitIsDead(unit)) then return end
	return c
end

-- an NPC's colour in our palette on the game's fill (SetStatusBarColor: the game's threat and
-- override colours win)
local function ApplyReaction(frame)
	local refs = parts[frame]
	if not refs then return end
	local unit = FrameUnit(frame)
	if not unit then return end
	local options = frame.optionTable
	if type(options) == "table" and options.healthBarColorOverride then return end
	-- the game's threat-coloured bars (nameplateThreatDisplay) win
	if Bool(frame.displayThreatHealthBarColor) then
		local status = Readable(UnitThreatSituation("player", unit))
		if type(status) == "number" and status > 0 then return end
	end
	local c = CachedColor(refs, unit)
	if c then refs.healthBar:SetStatusBarColor(c[1], c[2], c[3]) end
end

-- after CompactUnitFrame_UpdateHealthColor(frame): our palette, then our rounded fill in the
-- bar's colour as it ends up (repainted only when it changes; a secret one: the game's fill)
local function RecolorHealth(frame)
	ApplyReaction(frame)
	local refs = parts[frame]
	if refs then F.SkinKit.PaintRoundFill(refs.round, refs.healthBar:GetStatusBarColor()) end
end

-- after CompactUnitFrame_UpdateName(frame): an NPC's name in a light tint of its colour
local function RecolorName(frame)
	local refs = parts[frame]
	if not refs or not IsFrame(frame.name) then return end
	local unit = FrameUnit(frame)
	if not unit then return end
	local options = frame.optionTable
	if type(options) == "table" and options.nameMouseoverColor and Bool(UnitIsUnit(unit, "mouseover")) then return end
	local c = CachedColor(refs, unit)
	if not c or c == GREY then return end
	frame.name:SetVertexColor(c[1] + (1 - c[1]) * NAME_LIGHT, c[2] + (1 - c[2]) * NAME_LIGHT,
		c[3] + (1 - c[3]) * NAME_LIGHT)
end

-- the reaction read again (it may have changed) and the fill and name painted with it
local function Recolor(frame)
	local refs = parts[frame]
	if not refs then return end
	refs.color = nil
	RecolorHealth(frame)
	RecolorName(frame)
end

-- after CompactUnitFrame_UpdatePlayerLevelDiff(frame): the level in our box
local function MirrorLevel(frame)
	local refs = parts[frame]
	if not (refs and refs.levelText) then return end
	local source = frame.PlayerLevelDiffFrame.playerLevelDiffText
	if not IsFrame(source) then return end
	refs.levelText:SetText(source:GetText()) -- a colour code and the level; may be secret
	refs.levelText:SetShown(source:IsShown())
end

-- after healthBar:UpdateTextStringWithValues(): the value at the bar's left end
local function MirrorValue(healthBar)
	local refs = parts[healthBar]
	if not refs then return end
	local source = healthBar.RightText
	if not (refs.split and IsFrame(source)) then
		refs.value:Hide()
		return
	end
	refs.value:SetText(source:GetText()) -- may be secret: SetText takes it
	refs.value:SetShown(source:IsShown())
end

-- The name, when the game puts it above the bar, NAME_LIFT higher. Its points are set again from
-- scratch by every UpdateAnchors (Blizzard_NamePlateUnitFrame.lua): CenteredAboveHealthBar puts
-- its BOTTOM on HealthBarsContainer's TOP, AboveHealthBar its BOTTOMLEFT on its TOPLEFT (and a
-- RIGHT point, kept: SetPoint replaces only the same point), both healthBarToNameAboveSpacing up.
-- The same point is set again from those rules: a plate's regions cannot be measured (GetPoint
-- fails on a restricted plate), so nothing is read from the name. Inside the bar, or a plate
-- showing only the name, it stays.
local function LiftName(frame)
	local name, container = frame.name, frame.HealthBarsContainer
	local options, constants = _G.NamePlateSetupOptions, _G.NamePlateConstants
	local styles = type(constants) == "table" and constants.NAME_ANCHOR_STYLES
	if not (IsFrame(name) and IsFrame(container) and type(options) == "table" and type(styles) == "table") then return end
	if type(frame.IsShowOnlyName) == "function" then
		local ok, only = pcall(frame.IsShowOnlyName, frame)
		if not ok or (canaccessvalue and not canaccessvalue(only)) or only then return end
	end
	local y = (Option("healthBarToNameAboveSpacing") or 2) + NAME_LIFT
	local style = options.unitNameAnchorStyle
	if style == styles.CenteredAboveHealthBar then
		pcall(name.SetPoint, name, "BOTTOM", container, "TOP", 0, y)
	elseif style == styles.AboveHealthBar then
		pcall(name.SetPoint, name, "BOTTOMLEFT", container, "TOPLEFT", 0, y)
	end
end

-- after frame:UpdateAnchors() (the end of ApplyFrameOptions): fill, art and fonts again
local function Paint(frame)
	local refs = parts[frame]
	if not refs then return end
	local healthBar = refs.healthBar
	-- our rounded fill over the game's (it may have set a new one), in its colour
	F.SkinKit.RoundFillOn(refs.round, healthBar.barTexture or healthBar:GetStatusBarTexture())
	F.SkinKit.PaintRoundFill(refs.round, healthBar:GetStatusBarColor())
	Fade(healthBar.bgTexture)
	Fade(healthBar.selectedBorder)

	local size = Option("healthBarFontHeight")
	local name = size and size + NAME_BONUS + TEXT_DELTA
	size = size and size + TEXT_DELTA
	Font(frame.name, name)
	F.Call(LiftName, frame) -- (never stops the rest of the paint; a bug of ours is reported)
	Font(healthBar.Text, size)
	Font(healthBar.LeftText, size)
	Font(healthBar.RightText, size)
	Font(refs.value, size)
	if IsFrame(healthBar.LeftText) then healthBar.LeftText:SetTextColor(T.RGBA("gold")) end
	refs.value:SetTextColor(T.RGBA("text"))
	refs.split = SplitHealthText()
	if IsFrame(healthBar.RightText) then healthBar.RightText:SetAlpha(refs.split and 0 or 1) end
	MirrorValue(healthBar)

	-- the level as large as the health texts (the game's level font is smaller)
	local levelSize = size or Option("levelFontHeight")
	local level = frame.PlayerLevelDiffFrame
	if IsFrame(level) and refs.levelText then
		Fade(level.playerLevelDiffIcon)
		Fade(level.selectedBorder)
		Fade(level.playerLevelDiffText)
		Font(refs.levelText, levelSize)
		local width = Readable(level:GetWidth())
		width = type(width) == "number" and width > 0 and width or LEVEL_WIDTH
		refs.levelBox:SetWidth(width)
		refs.levelRim:SetWidth(width)
		MirrorLevel(frame)
	end
	if IsFrame(frame.LevelFrame) then Font(frame.LevelFrame.LevelText, levelSize) end

	if refs.castBar then StyleCast(refs.castBar) end
end

local function Dress(frame)
	if parts[frame] or not IsFrame(frame) then return end
	local container = frame.HealthBarsContainer
	local healthBar = IsFrame(container) and container.healthBar
	if not (IsFrame(healthBar) and type(frame.UpdateAnchors) == "function") then return end

	local refs = {healthBar = healthBar, rim = Box(healthBar, healthBar, OUT_X, OUT_Y)}
	refs.round = F.SkinKit.RoundFill(healthBar, "ARTWORK", 1)
	refs.glow = T.Skin.Glow(container, "text", GLOW_SPREAD)
	local value = healthBar:CreateFontString(nil, "OVERLAY", nil, 7)
	value:SetFontObject(T.font.Body) -- a font from the start; Paint gives the plate's
	value:SetPoint("LEFT", healthBar, "LEFT", TEXT_INSET, 0)
	value:SetJustifyH("LEFT")
	value:SetWordWrap(false)
	value:Hide()
	refs.value = value
	local level = frame.PlayerLevelDiffFrame
	if IsFrame(level) then
		refs.levelBox, refs.levelRim = LevelBox(level, healthBar)
		local levelText = level:CreateFontString(nil, "OVERLAY", nil, 7)
		levelText:SetFontObject(T.font.Body) -- a font from the start; Paint gives the plate's
		levelText:SetPoint("CENTER", refs.levelRim, "CENTER", 0, 0)
		levelText:SetWordWrap(false)
		refs.levelText = levelText
	end
	parts[frame] = refs
	parts[healthBar] = refs

	local castContainer = frame.CastBarsContainer
	local castBar = IsFrame(castContainer) and castContainer.castBar
	if IsFrame(castBar) then
		DressCast(castBar)
		if parts[castBar] then refs.castBar = castBar end
	end

	Paint(frame)
	PaintState(frame)
	RecolorHealth(frame)
	RecolorName(frame)
	hooksecurefunc(frame, "UpdateAnchors", Safe(Paint))
	if type(frame.UpdateIsTarget) == "function" then hooksecurefunc(frame, "UpdateIsTarget", Safe(PaintState)) end
	if type(frame.UpdateIsFocus) == "function" then hooksecurefunc(frame, "UpdateIsFocus", Safe(PaintState)) end
	if type(healthBar.UpdateTextStringWithValues) == "function" then
		hooksecurefunc(healthBar, "UpdateTextStringWithValues", Safe(MirrorValue))
	end
	local aurasFrame = frame.AurasFrame
	if IsFrame(aurasFrame) and type(aurasFrame.RefreshList) == "function" then
		hooksecurefunc(aurasFrame, "RefreshList", Safe(DressAuras))
		DressAuras(aurasFrame)
	end
end

-- a plate (not forbidden: C_NamePlate gives those to the game's code only)
local function DressPlate(plate)
	if not IsFrame(plate) then return end
	local frame = plate.UnitFrame
	if not IsFrame(frame) then return end
	if parts[frame] then
		PaintState(frame)
		Recolor(frame) -- (a recycled frame: maybe another unit under the same token)
	else
		Dress(frame)
	end
end

-- after NamePlateDriverFrame:OnNamePlateAdded(token). Since 1.60.1.71139 the options panel's
-- preview plate comes this way too, under the token "preview" (a script plate the driver keeps in
-- scriptNamePlates; C_NamePlate refuses any token but a nameplateN): dressed from that table.
local function OnAdded(driver, token)
	if type(token) ~= "string" then return end
	local scripts = type(driver) == "table" and driver.scriptNamePlates
	local plate = type(scripts) == "table" and scripts[token] or nil
	if not plate then
		if token:sub(1, 9) ~= "nameplate" or not (C_NamePlate and C_NamePlate.GetNamePlateForUnit) then return end
		plate = C_NamePlate.GetNamePlateForUnit(token)
	end
	DressPlate(plate)
end


--[[ Threat events ]]--

-- An event marks its plate (all of them for the player's own) and the marks are painted once, on
-- the next frame (F:NextFrame): in a group pull the threat events come many times a second per
-- plate. What a mark asks for: RIMS (the rims only: UNIT_TARGET), THREAT (the rims, and the
-- reaction colour read again only when the unit came on or went off the threat list: a neutral
-- one fighting you turns hostile) or FULL (the colour read again: UNIT_FACTION / UNIT_FLAGS, tapped
-- or reaction, and leaving combat).
local RIMS, THREAT, FULL = 1, 2, 3
local EVENT_MARK = {
	UNIT_TARGET = RIMS, UNIT_THREAT_LIST_UPDATE = THREAT, UNIT_THREAT_SITUATION_UPDATE = THREAT,
	UNIT_FACTION = FULL, UNIT_FLAGS = FULL, PLAYER_REGEN_ENABLED = FULL,
}
local marked = setmetatable({}, {__mode = "k"}) -- unit frame -> what it waits for

local function PaintMarked(frame, mark)
	local refs = parts[frame]
	if not refs then return end
	PaintState(frame)
	local recolor = mark == FULL
	if mark == THREAT then
		local unit = FrameUnit(frame)
		local onList = unit ~= nil and OnThreatList(unit) or false
		recolor = refs.onList ~= onList
		refs.onList = onList
	end
	if recolor then Recolor(frame) end
end

local function Flush()
	for frame, mark in pairs(marked) do
		marked[frame] = nil -- (clearing a field while it is traversed: allowed)
		F.Call(PaintMarked, frame, mark)
	end
end

local function Mark(plate, mark)
	local frame = IsFrame(plate) and plate.UnitFrame
	if not (IsFrame(frame) and parts[frame]) then return end
	if (marked[frame] or 0) < mark then marked[frame] = mark end
	F:NextFrame("nameplates:paint", Flush)
end

local function OnUnitEvent(_, event, unit)
	local mark = EVENT_MARK[event]
	if not mark then return end
	unit = Readable(unit)
	if event == "PLAYER_REGEN_ENABLED" or unit == "player" then
		for _, plate in ipairs(C_NamePlate.GetNamePlates()) do Mark(plate, mark) end
	elseif type(unit) == "string" and unit:sub(1, 9) == "nameplate" then
		Mark(C_NamePlate.GetNamePlateForUnit(unit), mark)
	end
end

local function Hook()
	local driver = _G.NamePlateDriverFrame
	if not (IsFrame(driver) and type(driver.OnNamePlateAdded) == "function") then return end
	hooksecurefunc(driver, "OnNamePlateAdded", Safe(OnAdded))
	if type(_G.CompactUnitFrame_UpdateHealthColor) == "function" then
		hooksecurefunc("CompactUnitFrame_UpdateHealthColor", Safe(RecolorHealth))
	end
	if type(_G.CompactUnitFrame_UpdateName) == "function" then
		hooksecurefunc("CompactUnitFrame_UpdateName", Safe(RecolorName))
	end
	if type(_G.CompactUnitFrame_UpdatePlayerLevelDiff) == "function" then
		hooksecurefunc("CompactUnitFrame_UpdatePlayerLevelDiff", Safe(MirrorLevel))
	end
	if not (C_NamePlate and C_NamePlate.GetNamePlates) then return end
	local events = CreateFrame("Frame")
	for _, event in ipairs({"UNIT_THREAT_LIST_UPDATE", "UNIT_THREAT_SITUATION_UPDATE", "UNIT_TARGET",
		"UNIT_FACTION", "UNIT_FLAGS", "PLAYER_REGEN_ENABLED"}) do
		events:RegisterEvent(event)
	end
	events:SetScript("OnEvent", OnUnitEvent)
	for _, plate in ipairs(C_NamePlate.GetNamePlates()) do F.Call(DressPlate, plate) end
end


--[[ Module ]]--

function Nameplates.Apply()
	F.SkinKit.WhenLoaded("Blizzard_NamePlates", Hook)
end

F.Skins:Register("nameplates", Nameplates, {section = "hud"})
