--[[
	Quest glow: a beacon of light on what a quest still needs.

	The game only tells where something is on the screen through nameplates, so the beacon
	rides them: every creature nameplate on screen whose unit has an objective of this
	character's quests not yet complete (read from the unit's tooltip; kill objectives are
	also matched by name, for when the tooltip says nothing).
	Objects a quest needs get the object glow instead (Glow\Glow.lua), which reads them with
	QuestGlow.Read below.

	Two looks (settings.questStyle):
	  * "icon" (the default): our quest badge (Map/Media/Pins/quest_poi_complete, the "?" on the dark disc) just right of the
	    plate's level box, the progress small beside it. It is anchored to the plate base (the
	    unit frame fills it, SetAllPoints), at the health bar's height read from
	    NamePlateSetupOptions (the cast bars' height, the spacing, the bar's height, the inset):
	    the unit frames are pooled and change plates, the plate base does not
	    With settings.questHalo, a soft light in the quest colour (settings.questColor) lies
	    around the plate's box (Blizzard/Nameplates.lua's F.NameplateBox: only on dressed
	    plates), on a frame of ours at the plate base's level, so the unit frame (one level up)
	    draws its bar over it; its strength is settings.questHaloAlpha
	  * "beacon": an aura on the body with a turning star, our quest badge above the name with
	    the progress beside it, and a beam of light rising from the mark, seen from afar.
	    All motion is done by animation groups inside the game engine (no Lua runs per frame);
	    they stop by themselves when the nameplate leaves the screen.
--]]

local _, F = ...
local ns = F.Hub

F.AddStrings({
	-- automation
	GLOW_DEBUG = "quest beacon: %d kill objectives in the quest log.",
	GLOW_DEBUG_PLATES = "%d creatures lit among %d nameplates.",
	GLOW_DEBUG_NO_TARGET = "target a creature (or stand near an object) to see what its tooltip says.",
	GLOW_DEBUG_TARGET = "%s: needed = %s, progress = %s. Tooltip lines:",
}, {
	GLOW_DEBUG = "farol de missão: %d objetivos de matar no registro de missões.",
	GLOW_DEBUG_PLATES = "%d criaturas acesas entre %d placas de nome.",
	GLOW_DEBUG_NO_TARGET = "selecione uma criatura (ou fique perto de um objeto) para ver o que a dica dela diz.",
	GLOW_DEBUG_TARGET = "%s: precisa = %s, progresso = %s. Linhas da dica:",
})

local QuestGlow = ns:NewModule("QuestGlow")

local GLOW = "Interface\\GLUES\\Models\\UI_Draenei\\GenericGlow64"
local STAR = "Interface\\Cooldown\\star4"
local BODY = -46 -- the creature's body, below its nameplate
local TAPPED = 0.35 -- alpha of a creature someone else tagged
local RESCAN_DELAY = 0.4 -- quest updates come in bursts
local BADGE_ICON = F.media .. "Map\\Media\\Pins\\quest_poi_complete" -- (the quest badge with the "?")
local BADGE_SIZE = 16
local MARK_SIZE = 24 -- the beacon's mark above the name (the same badge, larger)
local BADGE_LIFT = 20 -- the badge's frame level over the plate's unit frame (its auras, CC icons)

local function IsFrameish(value)
	return type(value) == "table" and type(value.GetFrameLevel) == "function"
end
local BADGE_GAP = 3 -- from the plate's right end (the level box's, or the bar's)
local BADGE_TEXT = 10
local PLATE_FONT = "SystemFont_NamePlate_Outlined" -- slug: sharp on scaled plates
local HALO_TEXTURE = F.media .. "Theme\\Media\\glow"
local HALO_SPREAD_X, HALO_SPREAD_Y = 10, 8 -- the halo past the plate's box
local HALO_ALPHA = 0.7 -- at 100% (settings.questHaloAlpha)

QuestGlow.COLORS = {
	{"gold", 1, 0.78, 0.2},
	{"green", 0.35, 1, 0.4},
	{"blue", 0.35, 0.7, 1},
	{"purple", 0.78, 0.45, 1},
	{"red", 1, 0.32, 0.22},
}
local colorOf = {}
for _, color in ipairs(QuestGlow.COLORS) do
	colorOf[color[1]] = color
end

local settings
local enabled -- the sparkles module runs (no conflicting addon)

local function Secret(value)
	return issecretvalue ~= nil and issecretvalue(value)
end

-- Unit calls can error or answer with secret values in instances: both mean "unknown".
local function Ask(func, ...)
	if not func then return nil end
	local ok, value = pcall(func, ...)
	if ok and not Secret(value) then
		return value
	end
end


--[[ What a quest needs ]]--

local LINE = Enum and Enum.TooltipDataLineType

-- "3/8" or "45%" out of an objective, and whether it is already full.
local function Progress(text)
	if Secret(text) or type(text) ~= "string" then return end
	local have, need = text:match("(%d+)%s*/%s*(%d+)")
	if have then
		return have .. "/" .. need, tonumber(have) >= tonumber(need)
	end
	local percent = text:match("(%d+)%s*%%")
	if percent then
		return percent .. "%", tonumber(percent) >= 100
	end
end

-- Kill objectives not yet done, from the quest log: {lowercase text, progress, lowercase
-- creature name when the text has the game's own form, the text as written}.
local kills = {}

-- The game writes a kill objective as QUEST_MONSTERS_KILLED ("%s slain: %d/%d"; its own words
-- in each language): that form as a pattern whose capture is the creature's name.
local killPattern
local function KillPattern()
	if killPattern ~= nil then return killPattern end
	local format = type(_G.QUEST_MONSTERS_KILLED) == "string" and _G.QUEST_MONSTERS_KILLED or "%s slain: %d/%d"
	format = format:gsub("%%%d+%$", "%%") -- (numbered arguments: "%1$s")
	local pattern = format:gsub("[%(%)%.%+%-%*%?%[%]%^%$]", "%%%0")
	pattern = pattern:gsub("%%s", "(.-)"):gsub("%%d", "%%d+")
	killPattern = "^" .. pattern .. "$"
	return killPattern
end

-- A byte of a letter (accented letters are several bytes, all 128 and up).
local function IsLetter(char)
	return char ~= "" and (char:find("%a") ~= nil or char:byte() >= 128)
end

-- Whether name is in text (lowercase; original: the same text as written) as whole words (an
-- "s" / "es" plural allowed) and not part of a longer name: the next word capitalized
-- ("pantera" is not in "Pantera Jovem morta"), or the word before capitalized when it is not the
-- first word of the text ("panther" is not in "0/10 Young Panther slain"; "kobold miner" is in
-- "Slay Kobold Miners", "young panther" in "Kill 10 Young Panthers").
local function HasWholeName(text, original, name)
	local start = 1
	while true do
		local first, last = text:find(name, start, true)
		if not first then return false end
		local before = first > 1 and text:sub(first - 1, first - 1) or ""
		local rest = text:sub(last + 1)
		local tail = rest:match("^es") and 3 or rest:match("^s") and 2 or 1
		local after = rest:sub(tail, tail)
		local nextWord = original:sub(last + tail, last + tail + 1)
		local longer = nextWord:match("^ %u") ~= nil
		if not longer and before == " " then
			local head = original:sub(1, first - 2)
			local previous = head:match("(%S+)$")
			local firstWord = head:match("^%s*%S+$") ~= nil
			longer = previous ~= nil and not firstWord and previous:match("^%u") ~= nil
		end
		if not IsLetter(before) and not IsLetter(after) and not longer then return true end
		start = first + 1
	end
end

-- Rebuilds the kill objectives and returns two signatures of the log: its structure (the
-- quests and which objectives are done: which creatures are needed changes only with it) and
-- its counts (the progress shown beside a mark: loot objectives too, read from the tooltips).
local signature, counts = {}, {}

local function BuildKills()
	wipe(kills)
	wipe(signature)
	wipe(counts)
	local log = C_QuestLog
	if not (log and log.GetNumQuestLogEntries and log.GetInfo and log.GetQuestObjectives) then return "", "" end
	for i = 1, Ask(log.GetNumQuestLogEntries) or 0 do
		local info = Ask(log.GetInfo, i)
		if type(info) == "table" and not info.isHeader and info.questID then
			signature[#signature + 1] = info.questID
			for _, objective in ipairs(Ask(log.GetQuestObjectives, info.questID) or {}) do
				local fulfilled = objective.numFulfilled
				signature[#signature + 1] = objective.finished and "x" or "o"
				counts[#counts + 1] = Secret(fulfilled) and "?" or tostring(fulfilled)
				local text = objective.text
				if objective.type == "monster" and not objective.finished
					and not Secret(text) and type(text) == "string" and text ~= "" then
					local progress = Progress(text)
					if not progress and objective.numRequired then
						progress = (objective.numFulfilled or 0) .. "/" .. objective.numRequired
					end
					local creature = text:match(KillPattern())
					kills[#kills + 1] = {text:lower(), progress, creature and creature:lower(), text}
				end
			end
		end
	end
	return table.concat(signature, ","), table.concat(counts, ",")
end

-- Whether a unit (creature or object) is still needed by a quest of this character, and
-- the progress of the first objective it serves. The tooltip lists the quest, then the
-- objectives; in a group, each player's name comes before their own objectives.
function QuestGlow.Read(unit, isObject)
	local data = LINE and C_TooltipInfo and Ask(C_TooltipInfo.GetUnit, unit)
	local any, objectives, mine = false, 0, true
	if type(data) == "table" and type(data.lines) == "table" then
		for _, line in ipairs(data.lines) do
			local kind = line.type
			if not Secret(kind) then
				if kind == LINE.QuestTitle then
					any, mine = true, true
				elseif kind == LINE.QuestPlayer then
					any = true
					local name = line.leftText
					mine = not Secret(name) and name == ns.playerName
				elseif kind == LINE.QuestObjective then
					any, objectives = true, objectives + 1
					if mine then
						local progress, full = Progress(line.leftText)
						local done = line.completed
						if not Secret(done) and done ~= true and not full then
							return true, progress
						end
					end
				end
			end
		end
	end
	-- a quest with no objective listed (talk to, use an item on...) still counts
	if any then return objectives == 0 end
	if isObject or #kills == 0 then return false end
	local name = Ask(UnitName, unit)
	if type(name) ~= "string" or #name < 3 then return false end
	name = name:lower()
	-- the game's own form names the creature: that name, whole; a quest's own wording: the name
	-- as whole words in it (a shorter name inside a longer one does not count)
	for _, kill in ipairs(kills) do
		local creature = kill[3]
		if (creature and creature == name) or (not creature and HasWholeName(kill[1], kill[4], name)) then
			return true, kill[2]
		end
	end
	return false
end


--[[ The beacon ]]--

local function AddGroup(beacon, region, looping)
	local group = region:CreateAnimationGroup()
	group:SetLooping(looping)
	beacon.groups[#beacon.groups + 1] = group
	return group
end

-- Fades between two alphas (at full intensity) and, with grow, swells a little at the same time.
local function Breathe(beacon, region, low, high, seconds, grow)
	local group = AddGroup(beacon, region, "BOUNCE")
	local fade = group:CreateAnimation("Alpha")
	beacon.fades[#beacon.fades + 1] = {fade, low, high}
	fade:SetDuration(seconds)
	fade:SetSmoothing("IN_OUT")
	if grow then
		local scale = group:CreateAnimation("Scale")
		if scale.SetScaleTo then
			scale:SetScaleFrom(1, 1)
			scale:SetScaleTo(grow, grow)
		else
			scale:SetScale(grow, grow)
		end
		scale:SetDuration(seconds)
		scale:SetSmoothing("IN_OUT")
	end
end

-- A still light: its alpha at full intensity.
local function Still(beacon, region, alpha)
	beacon.stills[#beacon.stills + 1] = {region, alpha}
end

local function Light(beacon, layer, sublevel, texture, width, height)
	local region = beacon:CreateTexture(nil, layer, nil, sublevel)
	region:SetTexture(texture)
	region:SetBlendMode("ADD")
	region:SetSize(width, height)
	beacon.tinted[#beacon.tinted + 1] = region
	return region
end

local function PlayAll(self)
	for _, group in ipairs(self.groups) do group:Play() end
end

local function StopAll(self)
	for _, group in ipairs(self.groups) do group:Stop() end
end

local function CreateBeacon()
	local beacon = CreateFrame("Frame")
	beacon:SetSize(1, 1)
	beacon:Hide()
	beacon.groups, beacon.tinted, beacon.fades, beacon.stills = {}, {}, {}, {}

	-- on the body: a wide breathing aura, a turning star and a bright core
	local aura = Light(beacon, "BACKGROUND", 0, GLOW, 130, 100)
	aura:SetPoint("CENTER", beacon, "CENTER", 0, BODY)
	Breathe(beacon, aura, 0.35, 0.8, 1.1, 1.12)

	local star = Light(beacon, "BORDER", 0, STAR, 80, 80)
	star:SetPoint("CENTER", beacon, "CENTER", 0, BODY)
	Still(beacon, star, 0.5)
	local spin = AddGroup(beacon, star, "REPEAT"):CreateAnimation("Rotation")
	spin:SetDegrees(-360)
	spin:SetDuration(9)

	local core = Light(beacon, "ARTWORK", 0, GLOW, 54, 42)
	core:SetPoint("CENTER", beacon, "CENTER", 0, BODY)
	Breathe(beacon, core, 0.45, 0.85, 0.75)

	-- above the name: the quest mark (our badge, as on the icon look and the quest list) on a
	-- glow, the progress, and the beam; the mark, its glow and the progress stay still (they
	-- bobbed up and down, hard to read beside the plate)
	local mark = beacon:CreateTexture(nil, "OVERLAY")
	mark:SetSize(MARK_SIZE, MARK_SIZE)
	mark:SetTexture(BADGE_ICON)
	beacon.mark = mark

	local halo = Light(beacon, "ARTWORK", 1, GLOW, 46, 46)
	halo:SetPoint("CENTER", mark, "CENTER")
	Still(beacon, halo, 0.7)

	local beam = Light(beacon, "BACKGROUND", 1, GLOW, 24, 240)
	beam:SetPoint("BOTTOM", mark, "CENTER")
	Breathe(beacon, beam, 0.25, 0.6, 1.4)
	beacon.beam = beam

	local text = beacon:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
	text:SetPoint("LEFT", mark, "RIGHT", 1, 0)
	text:SetTextColor(1, 1, 1)
	beacon.text = text

	beacon:SetScript("OnShow", PlayAll)
	beacon:SetScript("OnHide", StopAll)
	return beacon
end

local function Style(beacon)
	local color = colorOf[settings.questColor] or QuestGlow.COLORS[1]
	for _, region in ipairs(beacon.tinted) do
		region:SetVertexColor(color[2], color[3], color[4])
	end
	beacon:SetScale(math.max(settings.questScale or 100, 30) / 100)
	-- intensity dims only the light: the mark and the progress stay sharp
	local intensity = math.min(math.max(settings.questIntensity or 50, 10), 100) / 100
	for _, fade in ipairs(beacon.fades) do
		fade[1]:SetFromAlpha(fade[2] * intensity)
		fade[1]:SetToAlpha(fade[3] * intensity)
	end
	for _, still in ipairs(beacon.stills) do
		still[1]:SetAlpha(still[2] * intensity)
	end
	beacon.beam:SetShown(settings.questBeam)
	beacon.text:SetShown(settings.questProgress)
end

local function SetProgress(beacon, progress)
	beacon.text:SetText(progress or "")
end

local function Attach(beacon, plate)
	beacon:SetParent(plate)
	beacon:ClearAllPoints()
	beacon:SetPoint("CENTER", plate, "CENTER")
	beacon.mark:ClearAllPoints()
	beacon.mark:SetPoint("BOTTOM", plate, "TOP", 0, 2)
	-- full light even on the faded nameplates of creatures that are not the target
	beacon:SetIgnoreParentAlpha(true)
	local ok, level = pcall(plate.GetFrameLevel, plate)
	if ok and type(level) == "number" and not Secret(level) then
		beacon:SetFrameLevel(math.max(level - 1, 0)) -- under the nameplate, which stays readable
	end
	beacon.plate = plate
	beacon:Show()
end

local function Detach(beacon)
	beacon:Hide()
	beacon:ClearAllPoints()
	beacon.mark:ClearAllPoints()
	beacon:SetParent(nil)
	beacon.plate = nil
end

local pool = {}

local function Acquire()
	local beacon = table.remove(pool) or CreateBeacon()
	Style(beacon)
	return beacon
end


--[[ The icon ]]--

local function CreateBadge()
	local badge = CreateFrame("Frame")
	badge:SetSize(BADGE_SIZE, BADGE_SIZE)
	badge:Hide()
	badge.isBadge = true
	local icon = badge:CreateTexture(nil, "OVERLAY")
	icon:SetAllPoints()
	icon:SetTexture(BADGE_ICON)
	local text = badge:CreateFontString(nil, "OVERLAY")
	if pcall(text.SetFontObject, text, PLATE_FONT) then
		text:SetTextHeight(BADGE_TEXT)
		if text.SetFontHeight then text:SetFontHeight(text:GetLineHeight()) end
	else
		text:SetFontObject("NumberFontNormal")
	end
	text:SetTextColor(1, 1, 1)
	text:SetShadowColor(0, 0, 0, 1)
	text:SetShadowOffset(1, -1)
	text:SetPoint("LEFT", icon, "RIGHT", 1, 0)
	badge.text = text
	-- the halo: its own frame, placed under the plate's unit frame by PlaceHalo
	local halo = CreateFrame("Frame")
	halo:Hide()
	local light = halo:CreateTexture(nil, "BACKGROUND")
	light:SetTexture(HALO_TEXTURE)
	light:SetBlendMode("ADD")
	badge.halo, badge.light = halo, light
	return badge
end

local function Number(options, key)
	local value = options[key]
	return type(value) == "number" and not Secret(value) and value or nil
end

-- right of the plate's level box (or bar), at the health bar's height
local function PlaceBadge(badge, plate)
	badge:ClearAllPoints()
	-- over the plate's unit frame and what hangs from it (the game anchors its crowd-control and
	-- loss-of-control icons right of the level box too: they covered the badge)
	local unitFrame = plate.UnitFrame
	local level = IsFrameish(unitFrame) and Ask(unitFrame.GetFrameLevel, unitFrame) or Ask(plate.GetFrameLevel, plate)
	if type(level) == "number" then badge:SetFrameLevel(level + BADGE_LIFT) end
	-- after our level box (Blizzard/Nameplates.lua), when the nameplate skin dressed the plate
	local rightEnd = F.NameplateRightEnd and F.NameplateRightEnd(plate)
	if rightEnd then
		badge:SetPoint("LEFT", rightEnd, "RIGHT", BADGE_GAP, 0)
		return
	end
	local options = _G.NamePlateSetupOptions
	if type(options) == "table" then
		local inset, cast, icon = Number(options, "insetWidth"), Number(options, "castBarHeight"), Number(options, "castIconHeight")
		local spacing, bar = Number(options, "castBarToHealthBarSpacing"), Number(options, "healthBarHeight")
		if inset and cast and spacing and bar then
			if not options.spellNameInsideCastBar then cast = cast + (icon or 0) end
			badge:SetPoint("LEFT", plate, "BOTTOMRIGHT", BADGE_GAP - inset, cast + spacing + bar / 2)
			return
		end
	end
	badge:SetPoint("LEFT", plate, "RIGHT", BADGE_GAP, 0)
end

-- the soft light around the plate's box, when on and the plate is dressed
local function PlaceHalo(badge, plate)
	local halo, light = badge.halo, badge.light
	local box = settings.questHalo and plate and F.NameplateBox and F.NameplateBox(plate)
	local level = box and Ask(plate.GetFrameLevel, plate)
	if not (box and type(level) == "number") then
		halo:Hide()
		return
	end
	halo:SetParent(plate)
	halo:SetFrameLevel(level)
	halo:SetAllPoints(plate)
	light:ClearAllPoints()
	light:SetPoint("TOPLEFT", box, "TOPLEFT", -HALO_SPREAD_X, HALO_SPREAD_Y)
	light:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", HALO_SPREAD_X, -HALO_SPREAD_Y)
	local color = colorOf[settings.questColor] or QuestGlow.COLORS[1]
	local strength = math.min(math.max(settings.questHaloAlpha or 50, 10), 100) / 100
	light:SetVertexColor(color[2], color[3], color[4], HALO_ALPHA * strength)
	halo:SetAlpha(badge:GetAlpha())
	halo:Show()
end

-- a beacon's alpha (a creature someone else tagged is dimmer), its halo with it
local function SetBeaconAlpha(beacon, alpha)
	beacon:SetAlpha(alpha)
	if beacon.halo then beacon.halo:SetAlpha(alpha) end
end

local badges = {}

local function AcquireBadge()
	local badge = table.remove(badges) or CreateBadge()
	badge.text:SetShown(settings.questProgress and true or false)
	return badge
end

local function Release(object)
	if object.isBadge then
		object.halo:Hide()
		object.halo:ClearAllPoints()
		object.halo:SetParent(nil)
		object:Hide()
		object:ClearAllPoints()
		object:SetParent(nil)
		object.plate = nil
		badges[#badges + 1] = object
		return
	end
	Detach(object)
	pool[#pool + 1] = object
end

local function IconStyle()
	return settings.questStyle ~= "beacon"
end


--[[ Creatures ]]--

local shown = {} -- nameplate unit tokens on screen
local lit = {} -- unit token -> beacon
local cache = {} -- creature ID -> {needed, progress}; cleared when the quest log changes

local function CreatureID(unit)
	local guid = Ask(UnitGUID, unit)
	if type(guid) ~= "string" then return end
	local kind, _, _, _, _, id = strsplit("-", guid)
	if kind == "Creature" or kind == "Vehicle" then
		return id
	end
end

local function Needed(unit)
	if Ask(UnitIsPlayer, unit) ~= false or Ask(UnitIsGameObject, unit) == true
		or Ask(UnitIsDead, unit) == true then
		return false
	end
	-- (a secret GUID, in instances: its tooltip lines and name are secret too, nothing to read; a
	-- full tooltip read for every plate of a pull found nothing)
	local ok, guid = pcall(UnitGUID, unit)
	if ok and Secret(guid) then return false end
	local id = CreatureID(unit)
	local entry = id and cache[id]
	if not entry then
		local needed, progress = QuestGlow.Read(unit)
		entry = {needed == true, progress}
		if id then cache[id] = entry end
	end
	return entry[1], entry[2]
end

local function Tapped(unit)
	return Ask(UnitIsTapDenied, unit) == true
end

-- someone else tagged a creature: its light dims. UNIT_FLAGS fires for every unit around (in a
-- raid, all the time), so it is listened to only while some creature is lit.
local flagsOn = false
local function OnFlags(_, unit)
	local beacon = lit[unit]
	if beacon then
		SetBeaconAlpha(beacon, Tapped(unit) and TAPPED or 1)
	end
end
local function ListenFlags()
	local want = next(lit) ~= nil
	if want == flagsOn then return end
	flagsOn = want
	if want then
		ns:RegisterEvent("UNIT_FLAGS", OnFlags)
	else
		ns:UnregisterEvent("UNIT_FLAGS", OnFlags)
	end
end

local function Unlight(unit)
	local beacon = lit[unit]
	if beacon then
		lit[unit] = nil
		Release(beacon)
		ListenFlags()
	end
end

local function Update(unit)
	if not (enabled and settings.questMobs) then return Unlight(unit) end
	local needed, progress = Needed(unit)
	local plate = needed and C_NamePlate and Ask(C_NamePlate.GetNamePlateForUnit, unit)
	if not plate then return Unlight(unit) end
	local icon = IconStyle()
	local beacon = lit[unit]
	if beacon and (beacon.plate ~= plate or (beacon.isBadge or false) ~= icon) then
		Unlight(unit)
		beacon = nil
	end
	if not beacon then
		if icon then
			beacon = AcquireBadge()
			beacon:SetParent(plate)
			beacon.plate = plate
			beacon:Show()
		else
			beacon = Acquire()
			Attach(beacon, plate)
		end
		lit[unit] = beacon
		ListenFlags()
	end
	SetBeaconAlpha(beacon, Tapped(unit) and TAPPED or 1)
	if icon then
		PlaceBadge(beacon, plate)
		PlaceHalo(beacon, plate)
	end
	SetProgress(beacon, progress)
end

local pending

local lastStructure, lastCounts, forced

-- QUEST_LOG_UPDATE fires often without any progress: the creatures on the screen are read
-- again only when the log really changed (or the group did, or a setting).
local function Rescan(force)
	pending = nil
	force, forced = force or forced, nil
	if not (enabled and settings.questMobs) then
		-- off: no list to keep; turned on again, the next scan sees a new signature
		lastStructure, lastCounts = nil, nil
		for unit in pairs(lit) do Unlight(unit) end
		return
	end
	local structure, progress = BuildKills()
	if force or structure ~= lastStructure then
		-- quests or done objectives changed: which creatures are needed may have changed
		lastStructure, lastCounts = structure, progress
		wipe(cache)
		for unit in pairs(shown) do
			Update(unit)
		end
	elseif progress ~= lastCounts then
		-- only counts: a creature not needed stays so; the marked ones show their new progress
		lastCounts = progress
		for id, entry in pairs(cache) do
			if entry[1] then cache[id] = nil end
		end
		for unit in pairs(lit) do
			Update(unit)
		end
	end
end

local TrackedRescan = ns:Track("questglow:rescan", Rescan) -- /foui mem

local function Schedule(event)
	if event == "GROUP_ROSTER_UPDATE" then forced = true end
	if pending then return end
	pending = true
	C_Timer.After(RESCAN_DELAY, TrackedRescan)
end


--[[ Module ]]--

local lastStyle

function QuestGlow:Refresh()
	enabled = ns:IsModuleActive("sparkles")
	for _, beacon in pairs(lit) do
		if beacon.isBadge then
			beacon.text:SetShown(settings.questProgress and true or false)
			PlaceHalo(beacon, beacon.plate)
		else
			Style(beacon)
		end
	end
	-- the look alone (sliders, colors) needs no new reading of the creatures; turning the
	-- beacon on finds the signature cleared and reads them; another style: all again
	local style = IconStyle()
	if lastStyle ~= nil and style ~= lastStyle then
		for unit in pairs(lit) do Unlight(unit) end
		lastStyle = style
		Rescan(true)
		return
	end
	lastStyle = style
	Rescan(false)
end

function QuestGlow:Debug()
	local L = ns.L
	ns:Print(L.GLOW_DEBUG:format(#kills))
	local count, plates = 0, 0
	for _ in pairs(lit) do count = count + 1 end
	for _ in pairs(shown) do plates = plates + 1 end
	ns:Print(L.GLOW_DEBUG_PLATES:format(count, plates))
	local unit = Ask(UnitExists, "target") and "target" or (Ask(UnitExists, "softinteract") and "softinteract")
	if not unit then
		ns:Print(L.GLOW_DEBUG_NO_TARGET)
		return
	end
	local needed, progress = QuestGlow.Read(unit, Ask(UnitIsGameObject, unit) == true)
	ns:Print(L.GLOW_DEBUG_TARGET:format(tostring(Ask(UnitName, unit)), tostring(needed), tostring(progress)))
	local data = LINE and C_TooltipInfo and Ask(C_TooltipInfo.GetUnit, unit)
	for i, line in ipairs(type(data) == "table" and data.lines or {}) do
		if i > 10 then break end
		local kind, text = line.type, line.leftText
		print(("  %d. type %s: %s%s"):format(i, Secret(kind) and "?" or tostring(kind),
			Secret(text) and "?" or tostring(text),
			(not Secret(line.completed) and line.completed == true) and " (ok)" or ""))
	end
end

function QuestGlow:OnInitialize()
	settings = ns.db.sparkles
end

function QuestGlow:OnLogin()
	ns:RegisterEvent("NAME_PLATE_UNIT_ADDED", function(_, unit)
		shown[unit] = true
		Update(unit)
		-- placed again a frame later: the game (and our nameplate skin) may set the plate's unit
		-- frame up after this handler, and the badge then hung from the bare plate, over the name
		-- (only a lit one: no timer for every plate of a crowded city)
		if not lit[unit] then return end
		C_Timer.After(0, function()
			if shown[unit] and lit[unit] then Update(unit) end
		end)
	end)
	ns:RegisterEvent("NAME_PLATE_UNIT_REMOVED", function(_, unit)
		shown[unit] = nil
		Unlight(unit)
	end)
	-- an objective done: what it needed stops glowing; one taken: what it needs starts
	for _, event in ipairs({"QUEST_LOG_UPDATE", "QUEST_REMOVED", "GROUP_ROSTER_UPDATE"}) do
		ns:RegisterEvent(event, Schedule)
	end
	-- nameplates already on the screen (after /reload)
	for _, plate in ipairs(C_NamePlate and Ask(C_NamePlate.GetNamePlates) or {}) do
		local unit = plate.unitToken or plate.namePlateUnitToken
		if type(unit) == "string" and not Secret(unit) then
			shown[unit] = true
		end
	end
	self:Refresh()
end
