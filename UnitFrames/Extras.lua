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

	Totems: the game's TotemFrame is a managed frame of the player frame's bottom container
	(PlayerBottomManagedFrameContainer, a child of PlayerFrame). Before the player frame is
	parked, that container is moved, once and out of combat, onto UIParent under our player
	plate (FlareUI's AttachExtras, plus the re-parent); the game re-anchors it to PlayerFrame in
	PlayerFrame_ToPlayerArt / _UpdateArt / _ToVehicleArt, so those are followed and it is
	anchored again (out of combat). TotemFrame itself is never touched: the game shows, lays out
	and runs it inside the container (right-click to dismiss, timers, tooltips). The pet frame
	is managed by the same container but stays parked (Core.lua).

	The player cast bar stays the game's, except when Edit Mode locks it to the player frame:
	the game then parents it to PlayerFrame (parked), so it is put on UIParent under the bottom
	container, following the game's re-anchoring (PlayerFrame_AttachCastBar /
	_AdjustAttachments). Engine methods (SetPointBase) are used where Edit Mode overrides them.

	Range fading (target and focus): group members answer UnitInRange; anyone else is measured
	with the player's own spells, a harmful one for enemies and a helpful one for friends (any
	spell in range counts). Secret answers go to SetAlphaFromBoolean. Checked five times a
	second (no event tells range). FlareUI's spell lists and approach.
--]]

local _, F = ...
local T = F.Theme
local UF = F.UnitFrames

local Yes, Readable = UF.Yes, UF.Readable
local canaccess = canaccessvalue or function() return true end

local MAX_COMBO = 5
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

	if PlayerClass() == "DRUID" then
		f.Mana = UF.NewBar(f, f:GetFrameLevel() + 2)
		f.Mana:SetStatusBarColor(0.18, 0.48, 1.0)
		f.Mana:Hide()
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


--[[ Layout of the extras (out of combat, with the frame's layout) ]]--

function UF.LayoutExtras(f)
	if f.Happiness then
		f.Happiness:ClearAllPoints()
		local size = f.ringSize * 0.45
		f.Happiness:SetSize(size, size)
		f.Happiness:SetPoint("LEFT", f.Plate, "RIGHT", 2, 0)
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

-- Core.lua, at login, out of combat, after the pet frame and before the player frame is parked
function UF.AdoptBottomContainer()
	local frame = _G.PlayerBottomManagedFrameContainer
	if type(frame) ~= "table" or container then return end
	container = frame
	pcall(frame.SetParent, frame, UIParent)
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
local RANGE_UNITS = {"target", "focus"} -- checked five times a second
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

local function Known(kind)
	if not known then
		known = {harm = {}, help = {}, melee = {}}
		local lists = RANGE_SPELLS[PlayerClass() or ""] or {}
		local book = BookByName()
		for key, list in pairs(known) do
			for _, id in ipairs(lists[key] or {}) do
				local name = C_Spell.GetSpellName(id)
				local found = name and book[name]
				if not found and IsKnown(id) then found = id end
				if found then list[#list + 1] = found end
			end
		end
	end
	return known[kind]
end

function UF.UpdateRange(f)
	if not f.info.range then return end
	local unit = f.fuiUnit
	if UF.previewing or not UF:DB().rangeFade or not UF.Exists(unit) or Yes(UnitIsUnit(unit, "player")) then
		f:SetAlpha(1)
		return
	end
	if Yes(UnitInParty(unit)) or Yes(UnitInRaid(unit)) then
		local inRange, checked = UnitInRange(unit)
		if not (canaccess(checked) and checked == false) and f.SetAlphaFromBoolean
			and pcall(f.SetAlphaFromBoolean, f, inRange, 1, RANGE_ALPHA) then
			return
		end
		f:SetAlpha(1)
		return
	end
	local canAttack = UnitCanAttack("player", unit)
	if not canaccess(canAttack) then f:SetAlpha(1) return end
	local list = Known(canAttack and "harm" or "help")
	-- a cat or bear fights in melee: its casting spells would keep it bright at 30 yards
	if canAttack and MELEE_FORMS[GetShapeshiftFormID and GetShapeshiftFormID() or 0] and #Known("melee") > 0 then
		list = Known("melee")
	end
	local out, secret, hasSecret = false, nil, false
	for _, id in ipairs(list) do
		local answer = C_Spell.IsSpellInRange(id, unit)
		if not canaccess(answer) then
			if not hasSecret then hasSecret, secret = true, answer end
		elseif answer == true then
			f:SetAlpha(1)
			return
		elseif answer == false then
			out = true
		end
	end
	if hasSecret and f.SetAlphaFromBoolean and pcall(f.SetAlphaFromBoolean, f, secret, 1, RANGE_ALPHA) then return end
	f:SetAlpha(out and RANGE_ALPHA or 1)
end


--[[ Start (Core.lua, at login) ]]--

-- Core.lua, at login (after the parking)
function UF.StartExtras()
	local player = UF.frames.player
	if player then
		if type(PlayerFrame_AttachCastBar) == "function" then hooksecurefunc("PlayerFrame_AttachCastBar", FixPlayerCastBar) end
		if type(PlayerFrame_AdjustAttachments) == "function" then hooksecurefunc("PlayerFrame_AdjustAttachments", FixPlayerCastBar) end
		FixPlayerCastBar()
	end
	if UF.frames.target or UF.frames.focus then
		C_Timer.NewTicker(0.2, function()
			for _, unit in ipairs(RANGE_UNITS) do
				local f = UF.frames[unit]
				if f and f:IsShown() then UF.UpdateRange(f) end
			end
		end)
		F:RegisterEvent("SPELLS_CHANGED", function() known = nil end)
	end
end
