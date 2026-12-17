--[[
	ForeverUI - unit frames: target and focus buffs and debuffs

	Aura data can be secret (dungeons, raids), so the game draws the icons: one of its aura
	containers (Blizzard_AuraContainer, CustomAuraContainerTemplate) per frame, tracking the unit
	itself. The containers are made at PLAYER_LOGIN even when a /reload in a fight delays our
	frames (made later they would be access-restricted: FlareUI's finding), on a plain holder of
	ours that the frame adopts when it is built. Their buttons take our look in initializeFrame
	(the player's buffs' look, Blizzard/Auras.lua): the icon cropped on our rounded dark box, the
	cooldown swipe, the stack count in the number font and a thin rim, in the debuff type's
	colour on debuffs (set by the game, so secret auras keep it). The game's own code gives every button
	its tooltip (and keeps it working with secret auras). Adapted from FlareUI (InitAuraButton,
	ConfigureAuraCorner, AuraPolicy.UpdateSide).

	Groups, in order, each starting its own line (forceNewLine: a group that has auras starts a
	new line when anything was placed before it, so the two sizes never share a line):
		your debuffs, the others' debuffs, your buffs, the others' buffs
	Every group takes the plain filter ("HELPFUL" / "HARMFUL"). Not the PLAYER filter string: the
	whole-list way ignores it, and "!PLAYER" too (seen 21/11 with /foui ufauras on a party member:
	both lists held their Ghost Wolf and an NPC's Warchief's Blessing), so each aura showed twice,
	once at each size. Nor isFromPlayerOrPlayerPet: it is any player's aura (the game's target
	frame reads it as "the caster is a player"), not only yours. So we read each aura's sourceUnit
	(UF.SortAuras, at every aura change and new unit): the spells you, your pet or your vehicle
	cast go to the candidate filters, includeSpellIDs on your groups and excludeSpellIDs on the
	others', which never both pass an aura. While the auras are secret (dungeons, raids) the caster
	can't be read: all of them go to the others' groups (one size, still once each). Another
	player's aura of a spell you also cast on the unit counts as yours.
	Options (UF.Opt: the focus may have its own): the sizes of yours and of the others' (21 and
	17 at first, as the game's target frame), icons per line, the most in each group (debuffs,
	buffs) and the others' groups on or off. They change the container made at login through its
	own setters (SetAuraGroupLayout / MaxFrameCount / Enabled); the buttons made so far are
	resized, those made later take the size of the moment.

	Place: above the plate (default) or below it (option), starting at the bars' outer end and
	running towards the ring, at most the bars' width per line (or the option's icons). The cast
	bar takes the other side, unless placed on theirs (CastBar.lua): then they go past it. Nothing is anchored to the container: once it has groups the game
	forbids untrusted layout scripts on frames anchored to it. Turning them on or off waits for
	the end of a fight (FlareUI only lays them out out of combat); rebuilding them for a new
	unit and the candidate filters run any time (not protected). No field is written on the
	containers or their buttons: our references live in local tables.
--]]

local _, F = ...
local UF = F.UnitFrames

local SPACING = 3
local GAP = 4 -- from the plate (or from the cast bar, when it takes the same side)
local TEMPLATE = "CustomAuraContainerTemplate"
local NONE = 0 -- (no spell has it: an "include" set is never empty, which might read as no filter)

-- A debuff's rim in the debuff type's colour, set by the game (also for a secret aura): our rim
-- art with the PreserveAsset style (the game only colours it), or, on a client without that
-- style, the game's own border (Border). true when it is our rim.
local function DebuffRim(button, overlay, icon, look)
	local styles = Enum.CustomAuraButtonDispelTypeTextureStyle
	if not styles then return false end
	if styles.PreserveAsset and look then
		local rim = look.Sliced(overlay, icon, "rim", "OVERLAY", 1, look.OUTSET)
		local r, g, b = look.TypeRGB(nil)
		rim:SetVertexColor(r, g, b, look.DEBUFF_ALPHA)
		if pcall(button.AddDispelTypeTexture, button, rim, {
			style = styles.PreserveAsset,
			showWhenHarmful = true,
			showWhenHelpful = false,
			showWithoutDispelType = true,
		}) then return true end
		rim:Hide()
	end
	local dispel = overlay:CreateTexture(nil, "OVERLAY", nil, 1)
	dispel:SetPoint("TOPLEFT", -1, 1)
	dispel:SetPoint("BOTTOMRIGHT", 1, -1)
	pcall(button.AddDispelTypeTexture, button, dispel, {
		style = styles.Border,
		showWhenHarmful = true,
		showWhenHelpful = false,
	})
	return false
end

-- A pooled button's look, built once; the game fills it. The look of the player's buffs
-- (F.AuraLook, Blizzard/Auras.lua) and of the action buttons: the cropped icon on our rounded
-- dark box (1 px past the button: the icon's corners stay inside the rounded rim), a thin rim
-- above it (soft gold on buffs, the debuff type's colour on debuffs), the count in the number
-- font. Without F.AuraLook: FlareUI's plain aura style (a dark square).
-- Each button is kept (unit -> group key -> {button = count}) to be resized by the options.
local buttons = {}

local function CountSize(size)
	return math.max(8, math.floor(size * 0.55))
end

local function InitButton(button, size, isDebuff, list)
	button:SetSize(size, size)
	local look = F.AuraLook

	local icon = button:CreateTexture(nil, "ARTWORK")
	icon:SetPoint("TOPLEFT", 1, -1)
	icon:SetPoint("BOTTOMRIGHT", -1, 1)
	icon:SetTexCoord(look.CROP, 1 - look.CROP, look.CROP, 1 - look.CROP) -- (the buffs' crop: F.AuraLook)

	local cooldown = CreateFrame("Cooldown", nil, button, "CooldownFrameTemplate")
	cooldown:SetAllPoints(icon)
	cooldown:SetReverse(true)
	cooldown:SetDrawEdge(false)
	cooldown:SetDrawBling(false)
	cooldown:SetHideCountdownNumbers(true)

	local overlay = CreateFrame("Frame", nil, button)
	overlay:SetAllPoints()
	overlay:SetFrameLevel(cooldown:GetFrameLevel() + 5)
	local count = overlay:CreateFontString(nil, "OVERLAY")
	count:SetDrawLayer("OVERLAY", 3)
	count:SetPoint("BOTTOMRIGHT", 1, 0)
	count:SetJustifyH("RIGHT")
	count:SetFont(look.NUMBER_FONT, CountSize(size), "OUTLINE")
	list[button] = count

	pcall(button.SetIcon, button, icon)
	pcall(button.SetDurationCooldown, button, cooldown)
	pcall(button.SetApplicationCount, button, count, {})

	if look then
		look.Sliced(button, icon, "fill", "BACKGROUND", -8, look.OUTSET):SetVertexColor(F.Theme.RGBA("control"))
	else
		local bg = button:CreateTexture(nil, "BACKGROUND")
		bg:SetAllPoints()
		bg:SetColorTexture(0, 0, 0, 1)
	end
	local ours = isDebuff and DebuffRim(button, overlay, icon, look)
	if look and not ours then
		look.Sliced(overlay, icon, "rim", "OVERLAY", 0, look.OUTSET):SetVertexColor(F.Theme.RGBA("rimSoft"))
	end
end

-- key, filter, debuff, size option, most option, option that shows it (nil: always);
-- mine: yours (includeSpellIDs) or the others' (excludeSpellIDs)
local GROUPS = {
	{"debuffsMine", "HARMFUL", true, "auraSizeMine", "auraMaxDebuffs", mine = true},
	{"debuffs", "HARMFUL", true, "auraSizeOther", "auraMaxDebuffs", "auraOthersDebuffs", mine = false},
	{"buffsMine", "HELPFUL", false, "auraSizeMine", "auraMaxBuffs", mine = true},
	{"buffs", "HELPFUL", false, "auraSizeOther", "auraMaxBuffs", "auraOthersBuffs", mine = false},
}

-- A group's candidate filter for a set of your spells ({[spellID] = true}, NONE always in it)
local function Candidates(group, set)
	if group.mine then return {includeSpellIDs = set} end
	return {excludeSpellIDs = set}
end

local function Hidden(value)
	return F.IsSecret(value) or (canaccessvalue and not canaccessvalue(value)) or false
end

local function IsMe(source)
	if source == "player" or source == "pet" or source == "vehicle" then return true end
	return type(source) == "string" and UF.Yes(UnitIsUnit(source, "player")) or false
end

-- Your spells among the unit's auras of a kind ("HELPFUL" / "HARMFUL"): the set and its
-- signature (the sorted spell IDs). Anything secret (the list, an aura's caster or spell), or an
-- error: nil (then none of them is yours).
local function ReadMine(unit, kind)
	local list = C_UnitAuras.GetUnitAuraInstanceIDs(unit, kind)
	if Hidden(list) or type(list) ~= "table" then return nil end
	local set, ids = {[NONE] = true}, {}
	for _, id in ipairs(list) do
		if Hidden(id) then return nil end
		local data = C_UnitAuras.GetAuraDataByAuraInstanceID(unit, id)
		if data then
			if Hidden(data) then return nil end
			local source, spell = data.sourceUnit, data.spellId
			if Hidden(source) or Hidden(spell) then return nil end
			if spell and IsMe(source) and not set[spell] then
				set[spell] = true
				ids[#ids + 1] = spell
			end
		end
	end
	table.sort(ids)
	return set, table.concat(ids, ",")
end

local function MySpells(unit, kind)
	local ok, set, sig = pcall(ReadMine, unit, kind)
	if ok and set then return set, sig end
	return {[NONE] = true}, ""
end

local function GroupLayout(index, size)
	return {
		elementWidth = size, elementHeight = size,
		elementSpacing = SPACING, lineSpacing = SPACING,
		groupSpacing = SPACING, groupLineSpacing = SPACING,
		layoutIndex = index, forceNewLine = true,
	}
end

local containers, holders = {}, {} -- unit -> container (false: none on this client) / its holder

local function NewContainer(unit)
	local holder = CreateFrame("Frame", nil, UIParent)
	holder:Hide()
	local ok, container = pcall(CreateFrame, "AuraContainer", nil, holder, TEMPLATE)
	if not (ok and container and type(container.AddAuraGroup) == "function") then return false end
	pcall(container.SetUnit, container, unit)
	local sortMethod = AuraContainerSortMethod and AuraContainerSortMethod.Default
	buttons[unit] = {}
	for index, group in ipairs(GROUPS) do
		local key, isDebuff, sizeKey = group[1], group[3], group[4]
		local list = {}
		buttons[unit][key] = list
		local size = UF.Opt(unit, sizeKey)
		local added, err = pcall(container.AddAuraGroup, container, key, group[2], {
			maxFrameCount = UF.Opt(unit, group[5]),
			candidateFilters = Candidates(group, {[NONE] = true}), -- (UF.SortAuras fills it)
			sortMethod = sortMethod,
			-- (buttons made later, by a batch, take the size of the moment)
			initializeFrame = function(button) InitButton(button, UF.Opt(unit, sizeKey), isDebuff, list) end,
			layout = GroupLayout(index, size),
		})
		if not added then geterrorhandler()("ForeverUI unit frames: aura group " .. key .. ": " .. tostring(err)) end
	end
	pcall(container.SetFlowLayoutAxis, container, AnchorUtil.FlowLayoutAxis.Horizontal)
	pcall(container.SetFlowLayoutPadding, container, 0, 0, 0, 0)
	-- (the template turns the game's sample auras on for Edit Mode by itself: ours follow
	-- UF.previewing instead, when our frames show their samples)
	pcall(container.SetEditModePreviewEnabled, container, false)
	holders[unit] = holder
	return container
end

-- At PLAYER_LOGIN (Core.lua), before anything waits for a fight to end
function UF.PrepareAuras()
	if C_AddOns.DoesAddOnExist("Blizzard_AuraContainer") and not C_AddOns.IsAddOnLoaded("Blizzard_AuraContainer") then
		pcall(C_AddOns.LoadAddOn, "Blizzard_AuraContainer")
	end
	for unit, info in pairs(UF.UNITS) do
		if info.auras and UF.Wanted(unit) and containers[unit] == nil then
			containers[unit] = NewContainer(unit)
		end
	end
	if UF.WatchAuras then UF.WatchAuras() end -- (defined below)
end

-- the frame takes its container's holder (when it is built, out of combat)
function UF.CreateAuras(f)
	if containers[f.fuiUnit] == nil then UF.PrepareAuras() end
	local container = containers[f.fuiUnit]
	if not container then return end
	local holder = holders[f.fuiUnit]
	holder:SetParent(f)
	holder:SetAllPoints(f)
	holder:SetFrameLevel(f:GetFrameLevel() + 8)
	holder:Show()
	container:SetFrameLevel(f:GetFrameLevel() + 8)
	f.Auras = container
end

-- the container's spot and flow (out of combat, with the frame's layout)
function UF.LayoutAuras(f)
	local container = f.Auras
	if not container then return end
	local above = not UF.Opt(f, "aurasBelow")
	-- the bars' outer end: the left for a ring on the right
	local outerLeft = f.info.side == "RIGHT"
	local h = outerLeft and "LEFT" or "RIGHT"
	local v, rv = above and "BOTTOM" or "TOP", above and "TOP" or "BOTTOM"
	local inset = f.sizes.inset
	-- past the cast bar when it takes the same side (UF.CastAbove)
	local gap = GAP
	if f.Cast and UF.Opt(f, "castbar") and UF.CastAbove(f) == above then gap = UF.CastSpan(f) + GAP end
	container:ClearAllPoints()
	container:SetPoint(v .. h, f.Plate, rv .. h, outerLeft and inset or -inset, above and gap or -gap)
	pcall(container.SetFlowLayoutAnchorPoint, container, v .. h)
	pcall(container.SetFlowLayoutGrowthDirection, container,
		outerLeft and AnchorUtil.FlowDirection.Right or AnchorUtil.FlowDirection.Left,
		above and AnchorUtil.FlowDirection.Up or AnchorUtil.FlowDirection.Down)
	-- a line: the option's number of icons of the larger size (1 px of slack), else the bars'
	-- width; never wider than the frame (it would run over the ring and past it)
	local size = math.max(UF.Opt(f, "auraSizeMine"), UF.Opt(f, "auraSizeOther"))
	local perLine = UF.Opt(f, "auraPerLine")
	local line = perLine and perLine > 0 and perLine * size + (perLine - 1) * SPACING + 1 or f.barWidth or 150
	local widest = f:GetWidth()
	if widest and widest > 0 then line = math.min(line, widest) end
	pcall(container.SetFlowLayoutMaximumLineSize, container, math.max(size, line))
	UF.ShowAuras(f)
end

-- The buttons made so far at the options' sizes. A button can't be touched while its auras are
-- secret (DenyTaintedAccessWhenAurasAreSecret): the unit is then marked and tried again when
-- the unit changes, a fight ends or a loading screen does (the layout already places the icons
-- at the new size: until then an old button may overlap its neighbour).
local resizeDue = {} -- unit -> true

local function ResizeButtons(f)
	local unit = f.fuiUnit
	local font = F.AuraLook and F.AuraLook.NUMBER_FONT
	local failed = false
	for _, group in ipairs(GROUPS) do
		local size = UF.Opt(f, group[4])
		for button, count in pairs(buttons[unit] and buttons[unit][group[1]] or {}) do
			if not pcall(button.SetSize, button, size, size) then failed = true end
			if font and not pcall(count.SetFont, count, font, CountSize(size), "OUTLINE") then failed = true end
		end
	end
	resizeDue[unit] = failed or nil
end

F:RegisterEvent("PLAYER_REGEN_ENABLED", function()
	for unit in pairs(resizeDue) do
		local f = UF.frames[unit]
		if f then F.Call(ResizeButtons, f) else resizeDue[unit] = nil end
	end
end)
F:RegisterEvent("PLAYER_ENTERING_WORLD", function()
	for unit in pairs(resizeDue) do
		local f = UF.frames[unit]
		if f then F.Call(ResizeButtons, f) else resizeDue[unit] = nil end
	end
end)

-- The groups as the options say: sizes (the layout and the buttons), most icons, the others'
-- groups on or off. Not protected; run with the rest of ShowAuras.
local function ApplyGroups(f, container)
	for index, group in ipairs(GROUPS) do
		local key, size = group[1], UF.Opt(f, group[4])
		pcall(container.SetAuraGroupLayout, container, key, GroupLayout(index, size))
		pcall(container.SetAuraGroupMaxFrameCount, container, key, UF.Opt(f, group[5]))
		local shown = group[6] == nil or UF.Opt(f, group[6]) and true or false
		pcall(container.SetAuraGroupEnabled, container, key, shown)
	end
	ResizeButtons(f)
end

-- Yours and the others' (header): your spells on the unit, read again, go to the groups'
-- candidate filters when they changed (or always, with force). true when a filter changed. Not
-- protected.
local sortedBy = {} -- unit -> kind -> signature of the sets the groups hold
local KINDS = {"HELPFUL", "HARMFUL"}

function UF.SortAuras(f, force)
	local container, unit = f.Auras, f.fuiUnit
	if not container then return false end
	sortedBy[unit] = sortedBy[unit] or {}
	local sets
	for _, kind in ipairs(KINDS) do
		local set, sig = MySpells(unit, kind)
		if force or sortedBy[unit][kind] ~= sig then
			sortedBy[unit][kind] = sig
			sets = sets or {}
			sets[kind] = set
		end
	end
	if not sets then return false end
	for _, group in ipairs(GROUPS) do
		local set = sets[group[2]]
		if set then pcall(container.SetAuraGroupCandidateFilters, container, group[1], Candidates(group, set)) end
	end
	return true
end

-- on or off and the groups (the options), out of combat
function UF.ShowAuras(f)
	local container = f.Auras
	if not container then return end
	UF.Protected("uf:auras:" .. f.fuiUnit, function()
		local on = UF.Opt(f, "auras") and true or false
		pcall(container.SetEnabled, container, on)
		container:SetShown(on)
		if on then
			ApplyGroups(f, container)
			UF.SortAuras(f, true)
			pcall(container.UpdateAllAuras, container)
		end
	end)
end

-- The unit behind the token changed: the container only follows UNIT_AURA, so it rebuilds (not
-- protected: fine in combat; it only marks itself dirty)
function UF.RefreshAuras(f)
	local container = f.Auras
	if container and container:IsShown() then
		UF.SortAuras(f)
		pcall(container.UpdateAllAuras, container)
	end
	if resizeDue[f.fuiUnit] then ResizeButtons(f) end
end

-- An aura change that only updates auras already there (a stack, a duration): who cast what is
-- the same. A payload that can't be read (secret while auras are restricted) counts as a change.
local function OnlyUpdates(info)
	if Hidden(info) or type(info) ~= "table" or (_G.canaccesstable and not _G.canaccesstable(info)) then return false end
	local full, added, removed, updated = info.isFullUpdate, info.addedAuras, info.removedAuraInstanceIDs,
		info.updatedAuraInstanceIDs
	if Hidden(full) or Hidden(added) or Hidden(removed) or Hidden(updated) then return false end
	return not full and added == nil and removed == nil and updated ~= nil
end

-- Every aura change: your spells read again (UF.SortAuras); when that changed a filter, the
-- groups are rebuilt from the whole list (marked dirty, the container reads it at its next
-- update, in the same frame as its one-by-one pass), so an aura you just cast goes to your size,
-- never to both. With the filters as they were, the container's own pass is enough (it used to
-- rebuild at every event, also in dungeons, where the casters can't be read at all).
local auraWatch = CreateFrame("Frame")
auraWatch:SetScript("OnEvent", function(_, _, unit, info)
	local f = UF.frames[unit]
	local container = f and f.Auras
	if not (container and container:IsShown()) or OnlyUpdates(info) then return end
	if UF.SortAuras(f) then pcall(container.UpdateAllAuras, container) end
end)

function UF.WatchAuras()
	local units = {}
	for unit, container in pairs(containers) do
		if container then units[#units + 1] = unit end
	end
	auraWatch:UnregisterAllEvents()
	if #units > 0 then pcall(auraWatch.RegisterUnitEvent, auraWatch, "UNIT_AURA", unpack(units)) end
end

-- /foui ufauras [target|focus]: for each aura of the unit, who cast it (sourceUnit, which puts
-- it in yours or the others': UF.SortAuras) and its isFromPlayerOrPlayerPet. (english: a diagnostic)
local function Shown(value)
	if value == nil then return "nil" end
	if F.IsSecret(value) then return "secret" end
	return tostring(value)
end

local function Diagnose(unit)
	if not (C_UnitAuras and C_UnitAuras.GetUnitAuraInstanceIDs and C_UnitAuras.GetAuraDataByAuraInstanceID) then
		F:Print("ufauras: this client lacks the aura APIs")
		return
	end
	if not UnitExists(unit) then
		F:Print("ufauras: no " .. unit)
		return
	end
	F:Print("ufauras " .. unit .. ": group = yours or the others' (by source), from = isFromPlayerOrPlayerPet")
	for _, kind in ipairs({"HELPFUL", "HARMFUL"}) do
		local mine = MySpells(unit, kind)
		local ok, ids = pcall(C_UnitAuras.GetUnitAuraInstanceIDs, unit, kind)
		for _, id in ipairs(ok and type(ids) == "table" and ids or {}) do
			if F.IsSecret(id) then
				print("  " .. kind .. ": an aura with a secret id (the others')")
			else
				local data = C_UnitAuras.GetAuraDataByAuraInstanceID(unit, id)
				local name = data and data.name
				if name == nil or F.IsSecret(name) then name = "(secret)" end
				local spell = data and data.spellId
				local yours = spell ~= nil and not F.IsSecret(spell) and mine[spell] or false
				print(("  %s %s: group=%s source=%s from=%s"):format(kind, name, yours and "yours" or "others'",
					Shown(data and data.sourceUnit), Shown(data and data.isFromPlayerOrPlayerPet)))
			end
		end
	end
end

F:RegisterCommand("ufauras", function(rest)
	local unit = (rest or ""):lower():match("%a+") or "target"
	Diagnose(unit == "focus" and "focus" or "target")
end, "unit frames: who cast the target's (or focus') auras, and in which group they go")

-- Edit Mode: the container shows the game's sample auras
function UF.SetAuraPreview(f, on)
	if f.Auras then pcall(f.Auras.SetEditModePreviewEnabled, f.Auras, on and true or false) end
end
