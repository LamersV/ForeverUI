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
	"Yours" is the PLAYER filter (cast by you, your pet or your vehicle); the others are
	"!PLAYER" (the negation is accepted by this client's AuraUtil.IsValidFilterString). Every
	aura change has the container read the whole list again (UF.WatchAuras: its one-by-one
	sorting is suspected of putting each aura in both).
	Options (UF.Opt: the focus may have its own): the sizes of yours and of the others' (21 and
	17 at first, as the game's target frame), icons per line, the most in each group (debuffs,
	buffs) and the others' groups on or off. They change the container made at login through its
	own setters (SetAuraGroupLayout / MaxFrameCount / Enabled); the buttons made so far are
	resized, those made later take the size of the moment. Like the game's target frame (TargetFrameAuraContainer
	ShouldShowAuraAsDebuff), on a hostile creature the other players' debuffs are left out: the
	others' debuffs group then takes the isFromPlayerOrPlayerPet = false candidate filter, set
	again when the unit changes or turns hostile or friendly (UF.UpdateAuraSide).

	Place: above the plate (default) or below it (option), starting at the bars' outer end and
	running towards the ring, at most the bars' width per line (or the option's icons). The cast
	bar takes the other side, unless placed on theirs (CastBar.lua): then they go past it. Nothing is anchored to the container: once it has groups the game
	forbids untrusted layout scripts on frames anchored to it. Turning them on or off waits for
	the end of a fight (FlareUI only lays them out out of combat); rebuilding them for a new
	unit and the hostile rule run any time (not protected). No field is written on the
	containers or their buttons: our references live in local tables.
--]]

local _, F = ...
local UF = F.UnitFrames

local SPACING = 3
local GAP = 4 -- from the plate (or from the cast bar, when it takes the same side)
local TEMPLATE = "CustomAuraContainerTemplate"
local NO_FILTER = {}
local NOT_PLAYERS = {isFromPlayerOrPlayerPet = false}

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

-- key, filter, debuff, size option, most option, option that shows it (nil: always)
local GROUPS = {
	{"debuffsMine", "HARMFUL|PLAYER", true, "auraSizeMine", "auraMaxDebuffs"},
	{"debuffs", "HARMFUL|!PLAYER", true, "auraSizeOther", "auraMaxDebuffs", "auraOthersDebuffs"},
	{"buffsMine", "HELPFUL|PLAYER", false, "auraSizeMine", "auraMaxBuffs"},
	{"buffs", "HELPFUL|!PLAYER", false, "auraSizeOther", "auraMaxBuffs", "auraOthersBuffs"},
}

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
			f.auraHostile = nil
			UF.UpdateAuraSide(f)
			pcall(container.UpdateAllAuras, container)
		end
	end)
end

-- A hostile creature (not a player or a player's pet, not friendly): the other players' debuffs
-- are left out, as on the game's target frame. Anything secret reads as not hostile (all shown).
function UF.UpdateAuraSide(f)
	local container = f.Auras
	if not container then return end
	local unit = f.fuiUnit
	local hostile = UF.Exists(unit) and not UF.Yes(UnitIsFriend("player", unit))
		and UF.Readable(UnitPlayerControlled(unit)) == false or false
	if f.auraHostile == hostile then return end
	f.auraHostile = hostile
	pcall(container.SetAuraGroupCandidateFilters, container, "debuffs", hostile and NOT_PLAYERS or NO_FILTER)
end

-- The unit behind the token changed: the container only follows UNIT_AURA, so it rebuilds (not
-- protected: fine in combat; it only marks itself dirty)
function UF.RefreshAuras(f)
	local container = f.Auras
	if container and container:IsShown() then pcall(container.UpdateAllAuras, container) end
	if resizeDue[f.fuiUnit] then ResizeButtons(f) end
end

-- Every aura change rebuilds the groups from the whole list. The container sorts an aura into a
-- group two ways (Blizzard_AuraContainer): when it reads the whole list, by the game's list for
-- each group's filter (C_UnitAuras.GetUnitAuraInstanceIDs: "HELPFUL|PLAYER", "HELPFUL|!PLAYER"...);
-- when an aura comes or changes (UNIT_AURA), by C_UnitAuras.IsAuraFilteredOutByInstanceID against
-- the same filter. Ours tell yours from the others' by PLAYER / !PLAYER. Seen 18/11, a party
-- member as the target, "at times": each buff and debuff in both groups, once at each size. "At
-- times" points at the one-by-one way (a new target reads the whole list); to be confirmed in
-- game: /foui ufauras compares the two. Here the whole list decides:
-- marked dirty after each UNIT_AURA, the container reads the whole list at its next
-- update, in the same frame as the one-by-one pass, which it overrides (nothing drawn in between).
local auraWatch = CreateFrame("Frame")
auraWatch:SetScript("OnEvent", function(_, _, unit)
	local f = UF.frames[unit]
	local container = f and f.Auras
	if container and container:IsShown() then pcall(container.UpdateAllAuras, container) end
end)

function UF.WatchAuras()
	local units = {}
	for unit, container in pairs(containers) do
		if container then units[#units + 1] = unit end
	end
	auraWatch:UnregisterAllEvents()
	if #units > 0 then pcall(auraWatch.RegisterUnitEvent, auraWatch, "UNIT_AURA", unpack(units)) end
end

-- /foui ufauras [target|focus]: for each aura of the unit, whether the game's list for each of our
-- filters has it (the whole-list way) and whether IsAuraFilteredOutByInstanceID passes it (the
-- one-by-one way). Where they differ, the line is marked "<<". (english: a diagnostic)
local DIAG_FILTERS = {"PLAYER", "!PLAYER"}

local function InList(unit, filter)
	local set = {}
	local ok, ids = pcall(C_UnitAuras.GetUnitAuraInstanceIDs, unit, filter)
	if ok and type(ids) == "table" then
		for _, id in ipairs(ids) do
			if not F.IsSecret(id) then set[id] = true end
		end
	end
	return set
end

-- one aura's line; true when the two ways differ for it
local function DiagnoseAura(unit, kind, id, lists)
	local data = C_UnitAuras.GetAuraDataByAuraInstanceID(unit, id)
	local name = data and data.name
	if name == nil or F.IsSecret(name) then name = "(secret)" end
	local parts, mismatch = {}, false
	for i, filter in ipairs(DIAG_FILTERS) do
		local fine, out = pcall(C_UnitAuras.IsAuraFilteredOutByInstanceID, unit, id, kind .. "|" .. filter)
		local pass
		if not fine then pass = "error"
		elseif F.IsSecret(out) then pass = "secret"
		else pass = tostring(not out) end
		local listed = lists[i][id] and true or false
		if pass ~= tostring(listed) then mismatch = true end
		parts[#parts + 1] = ("%s list=%s pass=%s"):format(filter, tostring(listed), pass)
	end
	print(("  %s %s: %s%s"):format(kind, name, table.concat(parts, ", "), mismatch and "  <<" or ""))
	return mismatch
end

local function Diagnose(unit)
	if not (C_UnitAuras and C_UnitAuras.GetUnitAuraInstanceIDs and C_UnitAuras.IsAuraFilteredOutByInstanceID) then
		F:Print("ufauras: this client lacks the aura APIs")
		return
	end
	if not UnitExists(unit) then
		F:Print("ufauras: no " .. unit)
		return
	end
	F:Print("ufauras " .. unit .. ": list = in GetUnitAuraInstanceIDs, pass = not IsAuraFilteredOutByInstanceID")
	local differ = 0
	for _, kind in ipairs({"HELPFUL", "HARMFUL"}) do
		local lists = {}
		for i, filter in ipairs(DIAG_FILTERS) do lists[i] = InList(unit, kind .. "|" .. filter) end
		local ok, ids = pcall(C_UnitAuras.GetUnitAuraInstanceIDs, unit, kind)
		for _, id in ipairs(ok and type(ids) == "table" and ids or {}) do
			if F.IsSecret(id) then
				print("  " .. kind .. ": an aura with a secret id (not compared)")
			elseif DiagnoseAura(unit, kind, id, lists) then
				differ = differ + 1
			end
		end
	end
	F:Print(("ufauras: %d aura(s) where the two ways differ"):format(differ))
end

F:RegisterCommand("ufauras", function(rest)
	local unit = (rest or ""):lower():match("%a+") or "target"
	Diagnose(unit == "focus" and "focus" or "target")
end, "unit frames: how the target's (or focus') auras sort into yours and the others'")

-- Edit Mode: the container shows the game's sample auras
function UF.SetAuraPreview(f, on)
	if f.Auras then pcall(f.Auras.SetEditModePreviewEnabled, f.Auras, on and true or false) end
end
