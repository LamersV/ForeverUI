--[[
	ForeverUI - unit frames: combo points, pet happiness, totems, the player's extras, range fading

	Combo points (target): five pips on an arc around the outer side of the target's ring, where
	the game's ComboFrame puts them (Camelot ComboFrame.lua: radius 66 at the points' 0.6 scale
	round a 61.1 px ring, from -10 degrees in 21 degree steps; the top ones light first). The
	game's ComboFrame lives in the parked TargetFrame, so ours replace it. Each pip is a status
	bar over [i-1, i] fed the raw count, so a secret count still lights them. Shown for rogues,
	and druids in cat form (energy), on a target they can attack.

	Pet happiness (hunters): the game's own indicator (PetFrameHappinessTemplate, FrameXML
	PetHappiness.lua: its own events, tooltip, shown only for a hunter's pet) at the end of the
	pet's plate; clicks pass through to the frame.

	Player: the resting zzz (the game's flipbook), and for druids in a form a thin mana strip
	under the plate (the game's alternate mana bar is in the parked player frame).

	Aggro (player): while the player has threat (UnitThreatSituation, the highest on anything)
	the plate takes a rim in the threat colour and a soft halo round it (the theme's shadow art,
	tinted and added), steady: strong while tanking (2, 3), calmer with high threat only (1). The
	ring's glow goes steady with it (Elements.lua UpdateTint, which drives this).

	Threat percent (target, focus): the player's scaled threat on the unit
	(UnitDetailedThreatSituation: 100% is where it turns on you) in a small badge at the plate's
	far end, in the threat colour; only in a group or with a pet, and only when the game gives a
	readable value above 0. Updated on the threat events, no polling.

	Spell cost (player): the cast's start (UNIT_SPELLCAST_START) reads the spell's cost in the
	bar's power (C_Spell.GetSpellPowerCost, a cost needing an aura the player lacks skipped);
	it is dropped once no cast runs (an instant spell during a cast keeps it). Elements.lua
	draws it. FlareUI's mana cost preview, for any power.

	Totems: the game's TotemFrame is a managed frame of the player frame's bottom container
	(PlayerBottomManagedFrameContainer, a child of PlayerFrame). Before the player frame is
	parked, that container is moved, once and out of combat, onto UIParent under our player
	plate (FlareUI's AttachExtras, plus the re-parent); the game re-anchors it to PlayerFrame in
	PlayerFrame_ToPlayerArt / _UpdateArt / _ToVehicleArt, so those are followed and it is
	anchored again (out of combat). TotemFrame is created on PlayerFrame and enters the container
	only through its OnShow (ManagedFrameMixin -> AddManagedFrame); OnShow fires when a frame
	becomes visible, never under the parked (hidden) PlayerFrame, where it stayed shown but
	invisible. So it is handed once to the container (it is not protected); from then on the
	game shows, lays out and runs it there (right-click to dismiss, timers, tooltips). The pet
	frame is managed by the same container but stays parked (Core.lua).

	The player cast bar stays the game's, except when Edit Mode locks it to the player frame:
	the game then parents it to PlayerFrame (parked), so it is put on UIParent under the bottom
	container, following the game's re-anchoring (PlayerFrame_AttachCastBar /
	_AdjustAttachments). Engine methods (SetPointBase) are used where Edit Mode overrides them.

	Range fading (target and focus only, the option "Fade target and focus when out of range"):
	group members answer UnitInRange; anyone else is measured with the player's own spells, a
	harmful one for what it can attack and a helpful one for what it can assist (any spell in
	range counts); a unit that is neither (a creature that can't be attacked) is not measured
	and stays bright. Secret answers go to SetAlphaFromBoolean; the lists are longest reach
	first, so the secret answer followed is the farthest-reaching spell's. Checked five times a
	second while shown (no event tells range), again whenever the frame shows (Core.lua), and a
	hidden frame goes back to full alpha, so no frame shows the fade of a unit it no longer
	shows. FlareUI's spell lists and approach.
--]]

-- luacheck: read globals UnitCanAssist

local _, F = ...
local T = F.Theme
local UF = F.UnitFrames

local Skin = T.Skin
local Yes, Readable = UF.Yes, UF.Readable
local BODY_FONT = T.font.Body:GetFont()
local canaccess = canaccessvalue or function() return true end

local MAX_COMBO = 5
local AGGRO = {[1] = {rim = 0.6, halo = 0.35}, [2] = {rim = 1, halo = 0.85, double = true}} -- 3 as 2
local AGGRO_HALO = 16 -- how far the halo art sits out of the plate (its shape starts 20 px in)
local COMBO = {radius = 66 * 0.6 / 61.1, start = -10, step = 21, size = 0.19, shift = 2 / 61.1}
local RANGE_ALPHA = 0.45


--[[ Combo points ]]--

local function PlayerClass()
	local _, class = UnitClass("player")
	return Readable(class)
end

function UF.CreateCombo(f)
	local holder = CreateFrame("Frame", nil, f)
	holder:SetFrameLevel(f:GetFrameLevel() + 9)
	holder:SetAllPoints(f.Ring)
	holder.pips = {}
	for i = 1, MAX_COMBO do
		local pip = CreateFrame("StatusBar", nil, holder)
		pip.back = pip:CreateTexture(nil, "BACKGROUND")
		pip.back:SetTexture(T.Texture("dot"))
		pip.back:SetAllPoints()
		pip.back:SetVertexColor(0, 0, 0, 0.75)
		pip.rim = pip:CreateTexture(nil, "OVERLAY")
		pip.rim:SetTexture(T.Texture("ring"))
		pip.rim:SetAllPoints()
		pip.rim:SetVertexColor(T.RGBA("rim"))
		pip:SetStatusBarTexture(T.Texture("dot"))
		pip:SetStatusBarColor(T.RGBA("gold"))
		holder.pips[i] = pip
	end
	holder:Hide()
	f.Combo = holder
end

function UF.LayoutCombo(f)
	local holder = f.Combo
	if not holder then return end
	local D = f.ringSize
	local size = COMBO.size * D
	for i, pip in ipairs(holder.pips) do
		local angle = math.rad(COMBO.start + (i - 1) * COMBO.step)
		local dx = (math.cos(angle) * COMBO.radius + COMBO.shift) * D * f.outward
		local dy = (math.sin(angle) * COMBO.radius + COMBO.shift) * D
		pip:ClearAllPoints()
		pip:SetSize(size, size)
		pip:SetPoint("CENTER", f.Ring, "CENTER", dx, dy)
	end
end

local function ComboShown()
	if not UF:DB().combo then return false end
	local class = PlayerClass()
	if class ~= "ROGUE" and class ~= "DRUID" then return false end
	if class == "DRUID" then
		local powerType = UnitPowerType("player")
		if not (canaccess(powerType) and Enum.PowerType and powerType == Enum.PowerType.Energy) then return false end
	end
	return Yes(UnitCanAttack("player", "target"))
end

function UF.UpdateCombo(f)
	local holder = f.Combo
	if not holder then return end
	if f.sample or not UF.Exists("target") or not ComboShown() then holder:Hide() return end
	local max = Enum.PowerType and Readable(UnitPowerMax("player", Enum.PowerType.ComboPoints))
	if not max or max < 1 then max = MAX_COMBO end -- (0 or unreadable: the usual five)
	max = math.min(MAX_COMBO, max)
	local points = GetComboPoints("player", "target")
	for i, pip in ipairs(holder.pips) do
		if i <= max then
			-- the top pip lights first, as on the game's arc
			local slot = max - i + 1
			pip:SetMinMaxValues(slot - 1, slot)
			pip:SetValue(points)
			pip:Show()
		else
			pip:Hide()
		end
	end
	holder:Show()
end


-- the theme's nine-sliced art (square corners where the client can't slice): the Kit's
local function Sliced(texture, margin)
	F.SkinKit.Slice(texture, margin)
end


--[[ Pet happiness ]]--

function UF.CreateHappiness(f)
	local ok, face = pcall(CreateFrame, "Frame", nil, f.Icons, "PetFrameHappinessTemplate")
	if not (ok and face) then return end
	pcall(face.SetPropagateMouseClicks, face, true)
	face:Hide()
	f.Happiness = face
end

function UF.UpdateHappiness(f)
	local face = f.Happiness
	if not face then return end
	if type(face.UpdateHappiness) == "function" then pcall(face.UpdateHappiness, face) end
end


--[[ Player: resting, druid mana ]]--

function UF.CreatePlayerExtras(f)
	local rest = CreateFrame("Frame", nil, f.Icons)
	local tex = rest:CreateTexture(nil, "OVERLAY")
	tex:SetAllPoints()
	if UF.HasAtlas("UI-HUD-UnitFrame-Player-Rest-Flipbook") then
		tex:SetAtlas("UI-HUD-UnitFrame-Player-Rest-Flipbook", false)
		local anim = rest:CreateAnimationGroup()
		anim:SetLooping("REPEAT")
		local ok, flip = pcall(anim.CreateAnimation, anim, "FlipBook")
		if ok and flip then
			flip:SetTarget(tex)
			flip:SetDuration(1.5)
			pcall(flip.SetFlipBookRows, flip, 7)
			pcall(flip.SetFlipBookColumns, flip, 6)
			pcall(flip.SetFlipBookFrames, flip, 42)
			rest.anim = anim
		end
	else
		tex:SetTexture("Interface\\CharacterFrame\\UI-StateIcon")
		tex:SetTexCoord(0, 0.5, 0, 0.421875)
	end
	rest:Hide()
	f.RestIcon = rest

	-- aggro: two rims over the plate's own (the outer one alone with high threat only) and the halo
	local plate = f.Plate
	local aggro = {rims = {}}
	local halo = plate:CreateTexture(nil, "BACKGROUND", nil, -7)
	halo:SetTexture(T.Texture("shadow"))
	Sliced(halo, T.slice.shadow)
	halo:SetPoint("TOPLEFT", plate, "TOPLEFT", -AGGRO_HALO, AGGRO_HALO)
	halo:SetPoint("BOTTOMRIGHT", plate, "BOTTOMRIGHT", AGGRO_HALO, -AGGRO_HALO)
	halo:SetBlendMode("ADD")
	halo:Hide()
	aggro.halo = halo
	for i = 1, 2 do
		local rim = plate:CreateTexture(nil, "BORDER", nil, 2)
		rim:SetTexture(T.Texture("rim"))
		Sliced(rim, T.slice.box)
		rim:SetPoint("TOPLEFT", plate.fuiFill, "TOPLEFT", i - 1, 1 - i)
		rim:SetPoint("BOTTOMRIGHT", plate.fuiFill, "BOTTOMRIGHT", 1 - i, i - 1)
		rim:Hide()
		aggro.rims[i] = rim
	end
	f.Aggro = aggro

	if PlayerClass() == "DRUID" then
		f.Mana = UF.NewBar(f, f:GetFrameLevel() + 2)
		f.Mana:SetStatusBarColor(0.18, 0.48, 1.0)
		f.Mana:Hide()
	end
end

-- status: the player's threat (1..3) or nil; color: its {r, g, b} (Elements.lua UpdateTint)
function UF.SetAggro(f, status, color)
	local aggro = f.Aggro
	local look = status and color and (AGGRO[status] or AGGRO[2])
	if not look then
		aggro.halo:Hide()
		for _, rim in ipairs(aggro.rims) do rim:Hide() end
		return
	end
	local r, g, b = color[1], color[2], color[3]
	aggro.halo:SetVertexColor(r, g, b, look.halo)
	aggro.halo:Show()
	for i, rim in ipairs(aggro.rims) do
		rim:SetVertexColor(r, g, b, look.rim)
		rim:SetShown(i == 1 or look.double)
	end
end

-- a druid in a form: the mana under the plate
function UF.UpdateMana(f)
	local bar = f.Mana
	if not bar then return end
	local powerType = UnitPowerType("player")
	local inForm = canaccess(powerType) and powerType ~= 0
	if not inForm or f.sample then bar:Hide() return end
	bar:SetMinMaxValues(0, UnitPowerMax("player", 0))
	bar:SetValue(UnitPower("player", 0))
	bar:Show()
end


--[[ Threat percent (target, focus) ]]--

function UF.CreateThreatBadge(f)
	local badge = CreateFrame("Frame", nil, f)
	badge:SetFrameLevel(f:GetFrameLevel() + 8)
	Skin.Shadow(badge, 0.5)
	Skin.Box(badge, "card")
	badge.fuiFill:SetVertexColor(T.RGBA("window"))
	badge.Text = badge:CreateFontString(nil, "OVERLAY")
	badge.Text:SetPoint("CENTER", 0, 0)
	badge.Text:SetShadowColor(0, 0, 0, 1)
	badge.Text:SetShadowOffset(1, -1)
	badge.Text:SetWordWrap(false)
	badge:Hide()
	f.Threat = badge
end

-- (Elements.lua UpdateTint, UNIT_THREAT_LIST_UPDATE)
function UF.UpdateThreatBadge(f)
	local badge = f.Threat
	if not badge then return end
	local percent, status
	if not UF:DB().threatPercent then
		percent = nil
	elseif f.sample then
		percent, status = 75, 1
	elseif UF.Exists(f.fuiUnit) and (Yes(IsInGroup()) or UF.Exists("pet")) then
		local ok, _, detailed, scaled = pcall(UnitDetailedThreatSituation, "player", f.fuiUnit)
		if ok then percent, status = Readable(scaled), Readable(detailed) end
	end
	if type(percent) ~= "number" or percent <= 0 then badge:Hide() return end
	local r, g, b = 1, 1, 1
	if type(status) == "number" and status > 0 and GetThreatStatusColor then r, g, b = GetThreatStatusColor(status) end
	badge.Text:SetTextColor(r, g, b)
	badge.Text:SetFormattedText("%.0f%%", percent)
	badge.fuiRim:SetVertexColor(r, g, b, 0.9)
	badge:Show()
end


--[[ Layout of the extras (out of combat, with the frame's layout) ]]--

function UF.LayoutExtras(f)
	if f.Happiness then
		f.Happiness:ClearAllPoints()
		local size = f.ringSize * 0.45
		f.Happiness:SetSize(size, size)
		f.Happiness:SetPoint("LEFT", f.Plate, "RIGHT", 2, 0)
	end
	if f.Threat then
		-- at the plate's far end, outside it (auras and the cast bar take above and below)
		local badge, H = f.Threat, f.sizes.H
		badge:ClearAllPoints()
		badge:SetSize(H * 1.1, H * 0.5)
		if f.info.side == "RIGHT" then
			badge:SetPoint("RIGHT", f.Plate, "LEFT", -3, 0)
		else
			badge:SetPoint("LEFT", f.Plate, "RIGHT", 3, 0)
		end
		badge.Text:SetFont(BODY_FONT, f.sizes.value, "")
	end
	if f.Mana then
		f.Mana:ClearAllPoints()
		f.Mana:SetPoint("TOPLEFT", f.Power, "BOTTOMLEFT", 0, -(f.sizes.inset + 3))
		f.Mana:SetPoint("TOPRIGHT", f.Power, "BOTTOMRIGHT", 0, -(f.sizes.inset + 3))
		f.Mana:SetHeight(4)
	end
end


--[[ The player frame's bottom container (totems) ]]--

local container -- PlayerBottomManagedFrameContainer, once moved

function UF.LayoutBottomContainer()
	local player = UF.frames.player
	if not (container and player) then return end
	UF.Protected("uf:bottom", function()
		container:SetScale(UF:DB().scale)
		container:ClearAllPoints()
		container:SetPoint("TOP", player.Plate, "BOTTOM", 0, -10)
	end)
end

-- TotemFrame off PlayerFrame onto its container (see the header): while hidden, so that the
-- game's own Show (PLAYER_TOTEM_UPDATE) fires its OnShow there, in the game's call
local function AdoptTotems()
	local totems = _G.TotemFrame
	if type(totems) ~= "table" or not container then return end
	local parent = totems:GetParent()
	if parent == container or (parent and parent:GetParent() == container) then return end
	pcall(totems.SetParent, totems, container)
end

-- Core.lua, at login, out of combat, after the pet frame and before the player frame is parked
function UF.AdoptBottomContainer()
	local frame = _G.PlayerBottomManagedFrameContainer
	if type(frame) ~= "table" or container then return end
	container = frame
	pcall(frame.SetParent, frame, UIParent)
	AdoptTotems()
	UF.LayoutBottomContainer()
	for _, name in ipairs({"PlayerFrame_ToPlayerArt", "PlayerFrame_UpdateArt", "PlayerFrame_ToVehicleArt"}) do
		if type(_G[name]) == "function" then hooksecurefunc(name, UF.LayoutBottomContainer) end
	end
end


--[[ The game's player cast bar, when locked to the player frame ]]--

local function FixPlayerCastBar()
	local bar = _G.PlayerCastingBarFrame
	local player = UF.frames.player
	if type(bar) ~= "table" or not player or not bar.attachedToPlayerFrame then return end
	if bar:GetParent() ~= UIParent then pcall(bar.SetParent, bar, UIParent) end
	local clear, setPoint = bar.ClearAllPointsBase or bar.ClearAllPoints, bar.SetPointBase or bar.SetPoint
	clear(bar)
	if container then
		setPoint(bar, "TOP", container, "BOTTOM", 0, -6)
	else
		setPoint(bar, "TOP", player.Plate, "BOTTOM", 0, -14)
	end
end


--[[ Range fading ]]--

-- rank-1 spell IDs; only the ones the player knows are used (best rank, found by name)
local RANGE_SPELLS = {
	WARRIOR = {harm = {78, 100}}, -- Heroic Strike, Charge
	ROGUE = {harm = {1752, 2764}}, -- Sinister Strike, Throw
	HUNTER = {harm = {75, 2973}}, -- Auto Shot, Raptor Strike
	PALADIN = {harm = {20271, 853}, help = {635}}, -- Judgement, Hammer of Justice; Holy Light
	PRIEST = {harm = {585, 589}, help = {2050, 1243}}, -- Smite, Shadow Word: Pain; Lesser Heal, Fortitude
	SHAMAN = {harm = {403, 8042}, help = {331}}, -- Lightning Bolt, Earth Shock; Healing Wave
	MAGE = {harm = {133, 116, 2136}, help = {1459}}, -- Fireball, Frostbolt, Fire Blast; Arcane Intellect
	WARLOCK = {harm = {686, 348, 172}, help = {5697}}, -- Shadow Bolt, Immolate, Corruption; Unending Breath
	DRUID = {harm = {5176, 8921}, help = {5185, 774, 1126}, melee = {1082, 6807}}, -- (melee: Claw, Maul)
}
local RANGE_UNITS = {"target", "focus"} -- checked five times a second while one exists
local MELEE_FORMS = {[1] = true, [5] = true, [8] = true} -- Cat, Bear, Dire Bear
local known -- kind -> {spellID}, rebuilt when the spellbook changes

local function IsKnown(id)
	if C_SpellBook and C_SpellBook.IsSpellKnown and Enum.SpellBookSpellBank then
		return C_SpellBook.IsSpellKnown(id, Enum.SpellBookSpellBank.Player) and true or false
	end
	return IsPlayerSpell and IsPlayerSpell(id) or false
end

local function RankOf(id)
	local subtext = C_Spell.GetSpellSubtext and C_Spell.GetSpellSubtext(id)
	return type(subtext) == "string" and tonumber(subtext:match("(%d+)")) or 0
end

-- the player's spells by name, each at its best rank (a rank-1 ID stops counting as known once a
-- higher rank is learned)
local function BookByName()
	local best, rankOf = {}, {}
	if not (C_SpellBook and C_SpellBook.GetNumSpellBookSkillLines and Enum.SpellBookSpellBank) then return best end
	local bank = Enum.SpellBookSpellBank.Player
	for line = 1, C_SpellBook.GetNumSpellBookSkillLines() do
		local info = C_SpellBook.GetSpellBookSkillLineInfo(line)
		local count = (info and not info.offSpecID) and info.numSpellBookItems or 0
		for offset = 1, count do
			local item = C_SpellBook.GetSpellBookItemInfo(info.itemIndexOffset + offset, bank)
			local id = item and item.spellID
			local name = id and IsKnown(id) and C_Spell.GetSpellName(id)
			if name then
				local rank = RankOf(id)
				if not rankOf[name] or rank > rankOf[name] then best[name], rankOf[name] = id, rank end
			end
		end
	end
	return best
end

-- a spell's reach in yards (0 when it can't be read)
local function MaxRange(id)
	local info = C_Spell.GetSpellInfo and C_Spell.GetSpellInfo(id)
	local range = type(info) == "table" and Readable(info.maxRange)
	return type(range) == "number" and range or 0
end

-- each list longest reach first: a secret answer can't be combined with the others, so the one
-- the frame follows is the farthest-reaching spell's (faded only when even that one is out)
local function Known(kind)
	if not known then
		known = {harm = {}, help = {}, melee = {}}
		local lists = RANGE_SPELLS[PlayerClass() or ""] or {}
		local book = BookByName()
		for key, list in pairs(known) do
			local reach = {}
			for _, id in ipairs(lists[key] or {}) do
				local name = C_Spell.GetSpellName(id)
				local found = name and book[name]
				if not found and IsKnown(id) then found = id end
				if found and not reach[found] then
					list[#list + 1] = found
					reach[found] = MaxRange(found)
				end
			end
			table.sort(list, function(a, b) return reach[a] > reach[b] end)
		end
	end
	return known[kind]
end

-- The spells that can measure the unit: harmful ones on what the player can attack (a cat or
-- bear: its melee ones), helpful ones on what it can assist; none on a unit that is neither
-- (a creature that can't be attacked and isn't friendly: helpful spells can't tell on it)
local function RangeSpells(unit)
	local canAttack = UnitCanAttack("player", unit)
	if not canaccess(canAttack) then return end
	if canAttack then
		-- a cat or bear fights in melee: its casting spells would keep it bright at 30 yards
		if MELEE_FORMS[GetShapeshiftFormID and GetShapeshiftFormID() or 0] and #Known("melee") > 0 then
			return Known("melee")
		end
		return Known("harm")
	end
	if Yes(UnitCanAssist("player", unit)) then return Known("help") end
end

-- The ring, the portrait and the level disc cover the bars' start: faded with the frame, the
-- bars would show through the portrait's black disc. They keep their alpha (ignore the
-- frame's), and a dark shade over the picture (its round mask) tells the unit is out of range.
local SHADE_ALPHA = 0.5

local function Shade(f)
	local portrait = f.Portrait
	if portrait.Shade then return portrait.Shade end
	for _, part in ipairs({f.Portrait, f.Ring, f.Disc}) do
		if part and part.SetIgnoreParentAlpha then part:SetIgnoreParentAlpha(true) end
	end
	local shade = portrait:CreateTexture(nil, "ARTWORK", nil, 7)
	shade:SetColorTexture(0, 0, 0, 1)
	shade:SetAllPoints(portrait.Tex)
	if portrait.Mask and shade.AddMaskTexture then shade:AddMaskTexture(portrait.Mask) end
	shade:SetAlpha(0)
	portrait.Shade = shade
	return shade
end

-- in range (true / false) or a secret answer of the game's (the frame and the shade follow it)
local function Fade(f, inRange, secret)
	local shade = Shade(f)
	if secret ~= nil then
		if f.SetAlphaFromBoolean and pcall(f.SetAlphaFromBoolean, f, secret, 1, RANGE_ALPHA) then
			if not (shade.SetAlphaFromBoolean and pcall(shade.SetAlphaFromBoolean, shade, secret, 0, SHADE_ALPHA)) then
				shade:SetAlpha(0)
			end
			return true
		end
		return false
	end
	f:SetAlpha(inRange and 1 or RANGE_ALPHA)
	shade:SetAlpha(inRange and 0 or SHADE_ALPHA)
	return true
end

function UF.UpdateRange(f)
	if not f.info.range then return end
	local unit = f.fuiUnit
	if UF.previewing or not UF:DB().rangeFade or not UF.Exists(unit) or Yes(UnitIsUnit(unit, "player")) then
		Fade(f, true)
		return
	end
	if Yes(UnitInParty(unit)) or Yes(UnitInRaid(unit)) then
		local inRange, checked = UnitInRange(unit)
		if not (canaccess(checked) and checked == false) and Fade(f, nil, inRange) then
			return
		end
		Fade(f, true)
		return
	end
	local list = RangeSpells(unit)
	if not list then Fade(f, true) return end
	local out, secret, hasSecret = false, nil, false
	for _, id in ipairs(list) do
		local answer = C_Spell.IsSpellInRange(id, unit)
		if not canaccess(answer) then
			if not hasSecret then hasSecret, secret = true, answer end
		elseif answer == true then
			Fade(f, true)
			return
		elseif answer == false then
			out = true
		end
	end
	if hasSecret and Fade(f, nil, secret) then return end
	Fade(f, not out)
end


--[[ Player: the cost of the spell being cast ]]--

-- the spell's cost in the player's bar power: that power and the (maybe secret) amount
local function SpellCost(spellID)
	if not (canaccess(spellID) and spellID) then return end
	local ok, costs = pcall(C_Spell.GetSpellPowerCost, spellID)
	if not (ok and type(costs) == "table") then return end
	local powerType = Readable(UnitPowerType("player"))
	for _, cost in ipairs(costs) do
		local kind, aura = Readable(cost.type), Readable(cost.requiredAuraID)
		local lacking = type(aura) == "number" and aura ~= 0 and not Yes(cost.hasRequiredAura)
		if kind ~= nil and kind == powerType and not lacking then
			local amount = cost.cost
			if canaccess(amount) and not (type(amount) == "number" and amount > 0) then return end
			return kind, amount
		end
	end
end

local function OnPlayerCast(_, event, _, _, spellID)
	local f = UF.frames.player
	if not f then return end
	local had = f.costType ~= nil
	if event == "UNIT_SPELLCAST_START" then
		f.costType, f.powerCost = SpellCost(spellID)
	elseif select("#", UnitCastingInfo("player")) == 0 then -- (the count: the values may be secret)
		f.costType, f.powerCost = nil, nil
	end
	if had or f.costType ~= nil then UF.UpdatePowerCost(f) end
end


--[[ Start (Core.lua, at login) ]]--

-- Core.lua, at login (after the parking)
function UF.StartExtras()
	local player = UF.frames.player
	if player then
		if type(PlayerFrame_AttachCastBar) == "function" then hooksecurefunc("PlayerFrame_AttachCastBar", FixPlayerCastBar) end
		if type(PlayerFrame_AdjustAttachments) == "function" then hooksecurefunc("PlayerFrame_AdjustAttachments", FixPlayerCastBar) end
		FixPlayerCastBar()
		local casts = CreateFrame("Frame")
		for _, event in ipairs({"UNIT_SPELLCAST_START", "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_FAILED",
			"UNIT_SPELLCAST_INTERRUPTED", "UNIT_SPELLCAST_SUCCEEDED"}) do
			casts:RegisterUnitEvent(event, "player")
		end
		casts:SetScript("OnEvent", OnPlayerCast)
	end
	if UF.frames.target or UF.frames.focus then
		local ticker
		local function Tick()
			for _, unit in ipairs(RANGE_UNITS) do
				local f = UF.frames[unit]
				if f and f:IsShown() then UF.UpdateRange(f) end
			end
		end
		-- the range is checked only while there is a target or a focus (it used to tick the
		-- whole session, with nothing to check most of the time out of a fight)
		local function Watch()
			local any = UnitExists("target") or UnitExists("focus")
			if any and not ticker then
				ticker = C_Timer.NewTicker(0.2, Tick)
			elseif not any and ticker then
				ticker:Cancel()
				ticker = nil
			end
		end
		F:RegisterEvent("PLAYER_TARGET_CHANGED", Watch)
		F:RegisterEvent("PLAYER_FOCUS_CHANGED", Watch)
		Watch()
		F:RegisterEvent("SPELLS_CHANGED", function() known = nil end)
	end
end
