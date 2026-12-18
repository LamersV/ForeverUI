--[[
	ForeverUI - unit frames: what each frame shows

	Name, level (in the disc: the difficulty colour on enemies, gold on friends, white for you
	and your pet, the game's skull for a unit far above you or a corpse), health (class colour
	for players, reaction colour for creatures, grey when tapped by others or offline; the text
	reads Dead / Ghost / Offline when so), power (the game's power colours), the portrait (grey
	when tapped), and the icons: raid mark, group leader or assistant, PvP crest, quest boss,
	the elite / rare / boss art around the ring, and for the player the resting zzz and the
	combat swords over the level.

	Reaction colour (UF.ReactionColor, also used by Blizzard/Nameplates.lua): red only for a unit
	the game calls hostile; unfriendly or neutral (it can be attacked but does not attack on
	sight) yellow; friendly green. The game's own reading decides (UnitSelectionType, what its
	target frame and nameplates paint with UnitSelectionColor) together with UnitReaction:
	yellow when either says unfriendly / neutral. UnitReaction alone (reaction <= 3 red) made
	every "unfriendly" creature red, though it does not attack on sight.

	The portrait is a picture SetPortraitTexture takes of the unit's model at that moment, so it
	is taken again only when the game says it changed, as the game's own frames do
	(UnitFramePortrait_Update): a new unit behind the token, UNIT_PORTRAIT_UPDATE and
	PORTRAITS_UPDATED. Other updates (flags, faction) only tint it. Taking it also on
	UNIT_MODEL_CHANGED (sent as the model changes, before the game says the new picture is
	ready) and on every flag or faction change gave the same creature other crops and poses; a
	token with no unit behind it leaves the picture as it is (it used to draw the player's
	portrait there).

	The ring glows (its own art, grey and tinted): steady in the threat colour while the player
	has threat on the unit (on the player frame: on anything; brighter while tanking than with
	high threat only), otherwise pulsing softly, red in combat and gold while resting on the
	player frame. With threat the player frame's plate also takes a rim and a halo in the threat
	colour (Extras.lua), and target and focus show the player's threat percent (Extras.lua).

	Predictions: the incoming heals (everyone's) as a translucent bar after the health's end,
	and on the player's power bar the cost of the spell being cast, dimmed at the fill's end
	(the bars are in Layout.lua; the cast is followed in Extras.lua).

	Secret values: health, power, level, name and the raid mark index go straight into the
	widgets (StatusBar:SetValue / SetMinMaxValues, SetText, SetFormattedText, the game's
	AbbreviateNumbers and UnitHealthPercent take them); every value tested in Lua goes through
	UF.Yes / UF.Readable first (FlareUI's approach).
--]]

-- luacheck: read globals UnitSelectionType

local _, F = ...
local T = F.Theme
local L = F.L
local UF = F.UnitFrames

local Yes, Readable = UF.Yes, UF.Readable
local canaccess = canaccessvalue or function() return true end
local QUEST_BADGE = F.media .. "Map\\Media\\Pins\\quest_poi_complete" -- (our "?" badge, as on the nameplates)

-- unit colours (the game's meanings): reaction, tapped / offline, mana a little brighter than
-- the game's deep blue so it reads on the dark plate
local HOSTILE = T.reaction.hostile
local FRIENDLY, GREY = T.reaction.friendly, T.reaction.grey
local MANA = {0.18, 0.48, 1.0}
local GOLD = {1, 0.82, 0}
local RESTING = {1.0, 0.82, 0.35}
local COMBAT = {1.0, 0.22, 0.18}
local ON_YOU = T.color.danger -- a creature targeting you, no threat read yet
-- the ring's glow with threat, steady: high threat (1), tanking (2 insecurely, 3 securely)
local THREAT_ALPHA = {0.5, 0.9, 0.9}

local DEAD_TEXT = _G.DEAD or "Dead"
local OFFLINE_TEXT = _G.PLAYER_OFFLINE or "Offline"
-- the health texts: the value in the text colour (the font string's), the percent in the theme's gold
local PERCENT_FORMAT = T.Hex("gold") .. "%.0f%%|r"
local BOTH_FORMAT = "%s  " .. PERCENT_FORMAT


--[[ Small readers ]]--

-- dead or a ghost, but not a hunter feigning death
function UF.IsDead(unit)
	if not Yes(UnitIsDeadOrGhost(unit)) then return false end
	return not (UnitIsFeignDeath and Yes(UnitIsFeignDeath(unit)))
end

-- A number for the bars' texts, shortened the game's way (12.3K); secret values go in as they are
local function Short(value)
	local ok, text = pcall(AbbreviateNumbers, value)
	if ok then return text end
	return canaccess(value) and tostring(value or "") or ""
end
UF.Short = Short

-- A health or power value as the option says: shortened (Short), else whole with a thousands
-- separator (the game's LARGE_NUMBER_SEPERATOR, "." when it has none: 2.130). Ours, not the
-- game's BreakUpLargeNumbers, which left 2130 whole on this client.
local SEPARATOR = type(LARGE_NUMBER_SEPERATOR) == "string" and LARGE_NUMBER_SEPERATOR ~= ""
	and LARGE_NUMBER_SEPERATOR or "."

local function Grouped(value)
	local digits = tostring(math.floor(math.abs(value) + 0.5))
	local grouped = digits:reverse():gsub("(%d%d%d)", "%1\001"):reverse():gsub("^\001", "")
	grouped = grouped:gsub("\001", SEPARATOR)
	return (value < 0 and "-" or "") .. grouped
end

-- A secret value (the player's and the party's health and power on this client) can't be read
-- here, but the game's C formatters take it from addon code (AbbreviateNumbers and
-- BreakUpLargeNumbers: SecretArguments AllowedWhenTainted) and hand back a secret text the font
-- strings show. AbbreviateNumbers with one breakpoint at 1,000 whose fraction is 1/1000 and whose
-- abbreviation is empty writes 2059 as "2" + separator + "059". Which of these the client formats
-- exactly as Grouped is found once, on plain numbers (SAMPLES); none: the secret goes in as it is.
local SAMPLES = {7, 999, 1000, 2005, 2059, 2130, 10050, 12345, 999999}
local secretGrouped -- nil: not looked for yet; false: none found

local function Candidates()
	local data = {{breakpoint = 1000, abbreviation = "", significandDivisor = 1, fractionDivisor = 1000,
		abbreviationIsGlobal = false}}
	local list = {}
	if CreateAbbreviateConfig then
		local ok, config = pcall(CreateAbbreviateConfig, data)
		if ok and config then
			local options = {config = config}
			list[#list + 1] = function(value) return AbbreviateNumbers(value, options) end
		end
	end
	local options = {breakpointData = data}
	list[#list + 1] = function(value) return AbbreviateNumbers(value, options) end
	list[#list + 1] = function(value) return BreakUpLargeNumbers(value) end
	list[#list + 1] = function(value) return BreakUpLargeNumbers(value, true) end
	return list
end

local function FindSecretGrouped()
	for _, format in ipairs(Candidates()) do
		local good = true
		for _, sample in ipairs(SAMPLES) do
			local ok, text = pcall(format, sample)
			if not ok or text ~= Grouped(sample) then
				good = false
				break
			end
		end
		if good then return format end
	end
	return false
end

-- owner: the frame (or "party") whose "short numbers" option counts
local function Value(value, owner)
	if UF.Opt(owner, "shortNumbers") ~= false then return Short(value) end
	if canaccess(value) then
		return type(value) == "number" and Grouped(value) or ""
	end
	if secretGrouped == nil then secretGrouped = FindSecretGrouped() end
	if secretGrouped then
		local ok, text = pcall(secretGrouped, value)
		if ok then return text end
	end
	return value
end
UF.Value = Value

-- 0..100 for "%.0f%%" (the game's curve takes a secret health)
local function HealthPercent(unit)
	if UnitHealthPercent and CurveConstants and CurveConstants.ScaleTo100 then
		local ok, value = pcall(UnitHealthPercent, unit, true, CurveConstants.ScaleTo100)
		if ok and not (canaccess(value) and value == nil) then return value end
	end
	local current, max = UnitHealth(unit), UnitHealthMax(unit)
	if canaccess(current) and canaccess(max) and current and max and max > 0 then
		return current / max * 100
	end
	return 0
end

-- A class colour from a secret class: the game's colour object takes it and returns secret
-- r, g, b, which the bar takes (pcall: a missing colour)
local function SecretClassRGB(class)
	return C_ClassColor.GetClassColor(class):GetRGB()
end

-- UnitSelectionType (the game's selection colour, as on its target frame and nameplates): 0
-- hostile, 1 unfriendly, 2 neutral, 3 friendly; the others (players, dead, ...) are not read
local SELECTION = {[0] = "hostile", [1] = "neutral", [2] = "neutral", [3] = "friendly"}

-- A creature's reaction in the palette's terms (see the header): "hostile", "neutral" or
-- "friendly", or nil when nothing can be read. UnitReaction: 1-2 hostile, 3 unfriendly and 4
-- neutral (yellow: it can be attacked but does not attack on sight), 5+ friendly. Secret or
-- missing values fall back to the game's yes / no answers (UnitIsFriend, UnitIsEnemy,
-- UnitCanAttack). The bestiary's reaction label reads it too (Bestiary/Core.lua).
function UF.ReactionKind(unit)
	local selection = UnitSelectionType and Readable(UnitSelectionType(unit))
	selection = type(selection) == "number" and SELECTION[selection] or nil
	local reaction = Readable(UnitReaction(unit, "player"))
	if type(reaction) == "number" then
		reaction = reaction <= 2 and "hostile" or reaction <= 4 and "neutral" or "friendly"
	else
		reaction = nil
	end
	if selection == "friendly" or reaction == "friendly" then return "friendly" end
	if selection == "neutral" or reaction == "neutral" then return "neutral" end
	if selection or reaction then return "hostile" end
	if Yes(UnitIsFriend("player", unit)) then return "friendly" end
	if Yes(UnitIsEnemy("player", unit)) then return "hostile" end
	if Yes(UnitCanAttack("player", unit)) then return "neutral" end
end

-- Its colour in the reaction palette (T.reaction), or nil when nothing can be read.
function UF.ReactionColor(unit)
	local kind = UF.ReactionKind(unit)
	return kind and T.reaction[kind] or nil
end

-- classColor: the frame's own class colour option
local function HealthColor(unit, classColor)
	if UF.IsOffline(unit) then return GREY[1], GREY[2], GREY[3] end
	if Yes(UnitIsPlayer(unit)) then
		if classColor then
			local _, class = UnitClass(unit)
			if not canaccess(class) then
				local ok, r, g, b = pcall(SecretClassRGB, class)
				if ok then return r, g, b end
			elseif class then
				local color = C_ClassColor.GetClassColor(class)
				if color then return color:GetRGB() end
			end
		end
		return T.RGBA("success")
	end
	if Yes(UnitIsTapDenied(unit)) then return GREY[1], GREY[2], GREY[3] end
	local c = UF.ReactionColor(unit) or FRIENDLY
	return c[1], c[2], c[3]
end

UF.HealthColor = HealthColor
UF.HealthPercent = HealthPercent

local function PowerColor(unit)
	local powerType, token = UnitPowerType(unit)
	token = Readable(token)
	powerType = Readable(powerType)
	if token == "MANA" or (token == nil and powerType == 0) then return MANA[1], MANA[2], MANA[3] end
	local colors = _G.PowerBarColor
	local c = colors and ((token and colors[token]) or (powerType and colors[powerType]))
	if c and c.r then return c.r, c.g, c.b end
	return MANA[1], MANA[2], MANA[3]
end
UF.PowerColor = PowerColor


--[[ Updaters ]]--

-- A player who logged off. Only players: this client gives no readable "connected" for a pet or
-- a creature (30/11: the hunter's pet showed "Offline", its bar grey).
function UF.IsOffline(unit)
	if not Yes(UnitIsPlayer(unit)) then return false end
	local connected = UnitIsConnected(unit)
	return canaccess(connected) and not connected
end

function UF.UpdateName(f)
	local name = UnitName(f.fuiUnit)
	if canaccess(name) and not name then name = "" end
	f.Name:SetText(name)
end

function UF.UpdateLevel(f)
	local unit, disc = f.fuiUnit, f.Disc
	local level = UnitEffectiveLevel and UnitEffectiveLevel(unit) or UnitLevel(unit)
	f.Level:SetTextColor(1, 1, 1)
	if not canaccess(level) then
		disc.Skull:Hide()
		f.Level:SetText(level)
		return
	end
	local mine = unit == "player" or unit == "pet"
	local skull = not mine and (Yes(UnitIsCorpse(unit)) or not level or level <= 0)
	if skull and disc.Skull:GetAtlas() then
		disc.Skull:Show()
		f.Level:SetText("")
		return
	end
	disc.Skull:Hide()
	if not level or level <= 0 then
		f.Level:SetText("??")
		f.Level:SetTextColor(T.RGBA("danger"))
		return
	end
	f.Level:SetText(level)
	if mine then return end
	if Yes(UnitCanAttack("player", unit)) then
		-- the game's difficulty for this creature, the level formula when that can't be read
		local color
		local api = C_PlayerInfo and C_PlayerInfo.GetContentDifficultyCreatureForPlayer
		if api and GetDifficultyColor then
			local ok, difficulty = pcall(api, unit)
			if ok and canaccess(difficulty) and difficulty ~= nil then color = GetDifficultyColor(difficulty) end
		end
		color = color or (GetQuestDifficultyColor and GetQuestDifficultyColor(level))
		if color then f.Level:SetTextColor(color.r, color.g, color.b) end
	else
		f.Level:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
	end
end

-- The bars' colours, only when they can change: a new unit behind the token or a redraw
-- (UpdateAll), UNIT_FACTION / UNIT_FLAGS / UNIT_CONNECTION (reaction, tapped, PvP, offline) and,
-- for the power, UNIT_DISPLAYPOWER; never on a health or power tick (Core.lua's OnEvent). Each
-- SetStatusBarColor repaints the rounded fill too (Layout.lua's NewBar).
function UF.UpdateHealthColor(f)
	local unit = f.fuiUnit
	if not UF.Exists(unit) then return end
	f.Health:SetStatusBarColor(HealthColor(unit, UF.Opt(f, "classColor")))
end

function UF.UpdatePowerColor(f)
	local unit = f.fuiUnit
	if not UF.Exists(unit) then return end
	f.Power:SetStatusBarColor(PowerColor(unit))
end

function UF.UpdateHealth(f)
	local unit = f.fuiUnit
	if not UF.Exists(unit) then return end
	local bar = f.Health
	bar:SetMinMaxValues(0, UnitHealthMax(unit))
	bar:SetValue(UnitHealth(unit))

	local text = f.HealthText
	local mode = UF.Opt(f, "healthText")
	if UF.IsOffline(unit) then
		text:SetText(OFFLINE_TEXT)
	elseif UF.IsDead(unit) then
		text:SetText(Yes(UnitIsGhost(unit)) and L.UF_GHOST or DEAD_TEXT)
	elseif mode == "none" then
		text:SetText("")
	elseif mode == "value" or (mode == "both" and UF.SizeKey(f) == "small") then
		text:SetText(Value(UnitHealth(unit), f))
	elseif mode == "both" then
		text:SetFormattedText(BOTH_FORMAT, Value(UnitHealth(unit), f), HealthPercent(unit))
	else
		text:SetFormattedText(PERCENT_FORMAT, HealthPercent(unit))
	end
	UF.UpdateHealPrediction(f)
end

-- Incoming heals (yours and others') after the health's end. The game's calculator hands back
-- (maybe secret) amounts that SetValue takes as they are; UnitGetIncomingHeals without it.
function UF.UpdateHealPrediction(f)
	local heal = f.HealBar
	if not heal then return end
	if not UF.Opt(f, "healPrediction") then heal.clip:Hide() return end
	heal.clip:Show()
	if f.sample then
		heal:SetMinMaxValues(0, 1)
		heal:SetValue(0.12)
		return
	end
	local unit = f.fuiUnit
	heal:SetMinMaxValues(0, UnitHealthMax(unit))
	if f.healCalc == nil then
		local ok, calc = false, nil
		if CreateUnitHealPredictionCalculator then ok, calc = pcall(CreateUnitHealPredictionCalculator) end
		f.healCalc = ok and calc or false
	end
	local calc = f.healCalc
	if calc and UnitGetDetailedHealPrediction and pcall(UnitGetDetailedHealPrediction, unit, "player", calc) then
		local ok, incoming = pcall(calc.GetIncomingHeals, calc)
		if ok and pcall(heal.SetValue, heal, incoming) then return end
	end
	local ok, incoming = false, nil
	if UnitGetIncomingHeals then ok, incoming = pcall(UnitGetIncomingHeals, unit) end
	if not (ok and pcall(heal.SetValue, heal, incoming)) then heal:SetValue(0) end
end

function UF.UpdatePower(f)
	local unit = f.fuiUnit
	if not UF.Exists(unit) then return end
	local bar = f.Power
	local powerType = UnitPowerType(unit)
	local max = UnitPowerMax(unit, powerType)
	bar:SetMinMaxValues(0, max)
	bar:SetValue(UnitPower(unit, powerType))
	local text = f.PowerText
	if not f.sizes or not f.sizes.powerText then return end
	local empty = canaccess(max) and (not max or max == 0)
	local current = UnitPower(unit, powerType)
	-- (no "0" on an empty bar: the rage or energy at rest)
	local none = canaccess(current) and current == 0
	if not UF.Opt(f, "powerText") or empty or none or UF.IsDead(unit) or UF.IsOffline(unit) then
		text:SetText("")
	else
		text:SetText(Value(current, f))
	end
	if f.CostBar then UF.UpdatePowerCost(f) end
end

-- The player's spell being cast (f.costType, f.powerCost: Extras.lua): its cost dimmed at the end
-- of the power fill, when it is in the bar's own power
function UF.UpdatePowerCost(f)
	local cost = f.CostBar
	if not cost then return end
	if not f.costType or f.sample or not UF.Opt(f, "powerCost") then cost.clip:Hide() return end
	local powerType = UnitPowerType("player")
	if not (canaccess(powerType) and powerType == f.costType) then cost.clip:Hide() return end
	cost:SetMinMaxValues(0, UnitPowerMax("player", powerType))
	if not pcall(cost.SetValue, cost, f.powerCost) then cost.clip:Hide() return end
	cost.clip:Show()
end

-- redraw: take the picture again (a new unit, UNIT_PORTRAIT_UPDATE, PORTRAITS_UPDATED); without
-- it only the tint follows (see the header). Never another unit's picture: no unit, no change.
function UF.UpdatePortrait(f, redraw)
	local unit = f.fuiUnit
	if f.sample or not UF.Exists(unit) then return end
	local tex = f.Portrait.Tex
	if redraw then SetPortraitTexture(tex, unit, true) end
	f.portraitPlayer = Yes(UnitIsPlayer(unit))
	UF.SquareCrop(f, f.portraitPlayer)
	-- tapped by someone else: grey, as on the game's target frame
	local tapped = unit ~= "player" and not Yes(UnitPlayerControlled(unit)) and Yes(UnitIsTapDenied(unit))
	tex:SetVertexColor(tapped and 0.5 or 1, tapped and 0.5 or 1, tapped and 0.5 or 1)
end

-- GetRaidTargetIndex can be secret; a secret is never nil, so it still means a mark is set, and
-- SetRaidTargetIconTexture takes it as it is
function UF.UpdateRaidIcon(f)
	local index = GetRaidTargetIndex(f.fuiUnit)
	local show
	if not canaccess(index) then
		show = true
	else
		show = index ~= nil and index > 0
	end
	if show and f.sample then show = false end
	if show then SetRaidTargetIconTexture(f.RaidIcon, index) end
	f.RaidIcon:SetShown(show)
end


--[[ Icons ]]--

-- the atlas when the client has it, else the classic texture
local function Art(tex, atlas, file, coords)
	if UF.HasAtlas(atlas) then
		tex:SetAtlas(atlas, false)
	elseif file then
		tex:SetTexture(file)
		if coords then tex:SetTexCoord(coords[1], coords[2], coords[3], coords[4]) else tex:SetTexCoord(0, 1, 0, 1) end
	else
		return false
	end
	return true
end
UF.Art = Art

local function UpdateLeader(f, unit)
	local icon = f.LeaderIcon
	if not Yes(UnitIsPlayer(unit)) then icon:Hide() return end
	if Yes(UnitIsGroupLeader(unit)) then
		Art(icon, "UI-HUD-UnitFrame-Player-Group-LeaderIcon", "Interface\\GroupFrame\\UI-Group-LeaderIcon")
		icon:Show()
	elseif Yes(UnitIsGroupAssistant(unit)) then
		Art(icon, nil, "Interface\\GroupFrame\\UI-Group-AssistantIcon")
		icon:Show()
	else
		icon:Hide()
	end
end

local function PvPRuleOff()
	local rules, rule = C_GameRules, Enum.GameRule and Enum.GameRule.UnitFramePvPContextualDisabled
	if not (rules and rules.IsGameRuleActive and rule) then return false end
	local ok, active = pcall(rules.IsGameRuleActive, rule)
	return ok and Yes(active)
end

local function UpdatePvP(f, unit)
	local icon = f.PvPIcon
	if PvPRuleOff() then icon:Hide() return end
	local faction = Readable(UnitFactionGroup(unit))
	if Yes(UnitIsPVPFreeForAll(unit)) then
		Art(icon, "UI-HUD-UnitFrame-Player-PVP-FFAIcon", "Interface\\TargetingFrame\\UI-PVP-FFA")
		icon:Show()
	elseif Yes(UnitIsPVP(unit)) and faction == "Horde" then
		Art(icon, "UI-HUD-UnitFrame-SmallCircle-Horde", "Interface\\TargetingFrame\\UI-PVP-Horde")
		icon:Show()
	elseif Yes(UnitIsPVP(unit)) and faction == "Alliance" then
		Art(icon, "UI-HUD-UnitFrame-SmallCircle-Alliance", "Interface\\TargetingFrame\\UI-PVP-Alliance")
		icon:Show()
	else
		icon:Hide()
	end
end

-- The elite / rare / boss art around the ring, as the game picks it (GetBossPortraitFrameData,
-- Camelot TargetFrameUtils.lua: gold, silver winged for rares, gold winged for bosses), hung
-- from where the game hangs it on its target frame and scaled to our ring. Our target and focus
-- rings are on the right like the game's, so the art is not mirrored.
local function UpdateElite(f, unit)
	local boss = f.Ring.Boss
	boss:Hide()
	if not f.info.elite or type(GetBossPortraitFrameData) ~= "function" then return end
	local classification = Readable(UnitClassification(unit))
	local ok, atlas, ox, oy = pcall(GetBossPortraitFrameData, unit, classification)
	if not (ok and type(atlas) == "string") then return end
	local info = C_Texture.GetAtlasInfo(atlas)
	if not (info and info.width and info.height) then return end
	boss:SetAtlas(atlas, false)
	local w, h = info.width, info.height
	local dx, dy, k = UF.FromBlizzardTarget(f, UF.BLIZZARD_FRAME_WIDTH + (ox or 0) - w / 2, (oy or 0) - h / 2)
	boss:ClearAllPoints()
	boss:SetSize(w * k, h * k)
	boss:SetPoint("CENTER", f.Ring, "CENTER", dx, dy)
	boss:Show()
end

local function UpdateQuest(f, unit)
	local show = not Yes(UnitIsPlayer(unit)) and Yes(UnitIsQuestBoss(unit))
	if show then
		-- (a creature a quest needs: our "?" badge, as on its nameplate)
		f.QuestIcon:SetTexture(QUEST_BADGE)
		f.QuestIcon:SetTexCoord(0, 1, 0, 1)
	end
	f.QuestIcon:SetShown(show and true or false)
end

-- the player: zzz while resting, the combat swords over the level in a fight
local function UpdatePlayerState(f)
	local inCombat = Yes(UnitAffectingCombat("player"))
	local rest = f.RestIcon
	if rest then
		local resting = Yes(IsResting()) and not inCombat
		rest:SetShown(resting)
		if rest.anim then
			if resting and not rest.anim:IsPlaying() then rest.anim:Play()
			elseif not resting and rest.anim:IsPlaying() then rest.anim:Stop() end
		end
	end
	local swords = f.Disc.Combat
	local shown = inCombat and Art(swords, "UI-HUD-UnitFrame-Player-CombatIcon", "Interface\\CharacterFrame\\UI-StateIcon",
		{0.5, 1, 0, 0.484375})
	swords:SetShown(shown and true or false)
	f.Level:SetAlpha(shown and 0 or 1)
end

-- The ring's glow: threat first (steady), then (player) combat and resting (pulsing); the
-- player's plate and the threat percent follow
function UF.UpdateTint(f)
	local ring = f.Ring
	local unit = f.fuiUnit
	local color, steady, threat
	if not f.sample then
		local status
		if unit == "player" then
			status = Readable(UnitThreatSituation("player"))
		elseif f.info.threat and UF.Exists(unit) then
			status = Readable(UnitThreatSituation("player", unit))
		end
		if type(status) == "number" and status > 0 and GetThreatStatusColor then
			local r, g, b = GetThreatStatusColor(status)
			f.threatRGB = f.threatRGB or {}
			f.threatRGB[1], f.threatRGB[2], f.threatRGB[3] = r, g, b
			color, threat = f.threatRGB, status
			steady = THREAT_ALPHA[status] or THREAT_ALPHA[3]
		elseif unit == "player" then
			if Yes(UnitAffectingCombat("player")) then
				color = COMBAT
			elseif Yes(IsResting()) then
				color = RESTING
			end
		end
	end
	-- the glow round the plate (30/11: was the rim itself turning red, hard and flat): the
	-- threat's colour, pulsing while a creature is on you (you hold it, or it targets you),
	-- calm while you only come close; your own frame calm with your threat on anything
	local onYou = false
	if not f.sample and unit ~= "player" and f.info.threat and UF.Exists(unit) and Yes(UnitCanAttack("player", unit)) then
		onYou = Yes(UnitIsUnit(unit .. "target", "player"))
	end
	if threat then
		UF.SetGlow(f, color, unit ~= "player" and (threat >= 2 or onYou) and "pulse" or "calm")
	elseif onYou then
		UF.SetGlow(f, ON_YOU, "pulse")
	else
		UF.SetGlow(f, nil)
	end
	if color and ring.hasArt then
		ring.Tint:SetVertexColor(color[1], color[2], color[3])
		ring.Tint:Show()
		if steady then
			ring.Pulse:Stop()
			ring.Tint:SetAlpha(steady)
		elseif not ring.Pulse:IsPlaying() then
			ring.Tint:SetAlpha(1)
			ring.Pulse:Play()
		end
	else
		ring.Tint:Hide()
		ring.Pulse:Stop()
	end
	if f.Threat then UF.UpdateThreatBadge(f) end
end

function UF.UpdateIndicators(f)
	local unit = f.fuiUnit
	if f.sample or not UF.Exists(unit) then return end
	UF.UpdateRaidIcon(f)
	UpdateLeader(f, unit)
	UpdatePvP(f, unit)
	UpdateQuest(f, unit)
	UpdateElite(f, unit)
	if unit == "player" then UpdatePlayerState(f) end
	UF.UpdateTint(f)
end

-- the quest boss mark alone (QUEST_LOG_UPDATE)
function UF.UpdateQuest(f)
	if f.sample or not UF.Exists(f.fuiUnit) then return end
	UpdateQuest(f, f.fuiUnit)
end


--[[ Edit Mode samples (a frame with no unit while Edit Mode is open) ]]--

function UF.ApplySample(f)
	f.sample = true
	f.Name:SetText(f.info.index and (L[f.info.label] .. " " .. f.info.index) or L[f.info.label])
	f.Level:SetText(Readable(UnitLevel("player")) or "")
	f.Level:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
	f.Level:SetAlpha(1)
	f.Disc.Skull:Hide()
	f.Disc.Combat:Hide()
	f.Health:SetMinMaxValues(0, 1)
	f.Health:SetValue(0.75)
	f.Health:SetStatusBarColor(f.info.side == "LEFT" and FRIENDLY[1] or HOSTILE[1],
		f.info.side == "LEFT" and FRIENDLY[2] or HOSTILE[2], f.info.side == "LEFT" and FRIENDLY[3] or HOSTILE[3])
	f.HealthText:SetText(UF.Opt(f, "healthText") == "none" and "" or T.Paint("gold", "75%"))
	f.Power:SetMinMaxValues(0, 1)
	f.Power:SetValue(0.6)
	f.Power:SetStatusBarColor(MANA[1], MANA[2], MANA[3])
	f.PowerText:SetText(UF.Opt(f, "powerText") and "1234" or "")
	UF.UpdateHealPrediction(f)
	UF.UpdatePowerCost(f)
	SetPortraitTexture(f.Portrait.Tex, "player", true)
	f.Portrait.Tex:SetVertexColor(1, 1, 1)
	for _, icon in ipairs({f.RaidIcon, f.LeaderIcon, f.PvPIcon, f.QuestIcon, f.Ring.Boss}) do icon:Hide() end
	if f.RestIcon then f.RestIcon:Hide() end
	UF.UpdateTint(f)
end
