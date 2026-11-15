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
		your debuffs (LARGE), the others' debuffs (SMALL), your buffs (LARGE), the others' buffs
	"Yours" is the PLAYER filter (cast by you, your pet or your vehicle); the others are
	"!PLAYER" (the negation is accepted by this client's AuraUtil.IsValidFilterString). Sizes 21
	and 17 as the game's target frame. Like the game's target frame (TargetFrameAuraContainer
	ShouldShowAuraAsDebuff), on a hostile creature the other players' debuffs are left out: the
	others' debuffs group then takes the isFromPlayerOrPlayerPet = false candidate filter, set
	again when the unit changes or turns hostile or friendly (UF.UpdateAuraSide).

	Place: above the plate (default) or below it (option), starting at the bars' outer end and
	running towards the ring, at most the bars' width per line. The cast bar takes the other
	side (CastBar.lua). Nothing is anchored to the container: once it has groups the game
	forbids untrusted layout scripts on frames anchored to it. Turning them on or off waits for
	the end of a fight (FlareUI only lays them out out of combat); rebuilding them for a new
	unit and the hostile rule run any time (not protected). No field is written on the
	containers or their buttons: our references live in local tables.
--]]

local _, F = ...
local UF = F.UnitFrames

local SMALL, LARGE, SPACING = 17, 21, 3
local GAP = 4 -- from the plate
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
local function InitButton(button, size, isDebuff)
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
	count:SetFont(look.NUMBER_FONT, math.max(8, math.floor(size * 0.55)), "OUTLINE")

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

-- key, filter, size, max, debuff
local GROUPS = {
	{"debuffsMine", "HARMFUL|PLAYER", LARGE, 8, true},
	{"debuffs", "HARMFUL|!PLAYER", SMALL, 12, true},
	{"buffsMine", "HELPFUL|PLAYER", LARGE, 8, false},
	{"buffs", "HELPFUL|!PLAYER", SMALL, 16, false},
}

local containers, holders = {}, {} -- unit -> container (false: none on this client) / its holder

local function NewContainer(unit)
	local holder = CreateFrame("Frame", nil, UIParent)
	holder:Hide()
	local ok, container = pcall(CreateFrame, "AuraContainer", nil, holder, TEMPLATE)
	if not (ok and container and type(container.AddAuraGroup) == "function") then return false end
	pcall(container.SetUnit, container, unit)
	local sortMethod = AuraContainerSortMethod and AuraContainerSortMethod.Default
	for index, group in ipairs(GROUPS) do
		local size, isDebuff = group[3], group[5]
		local added, err = pcall(container.AddAuraGroup, container, group[1], group[2], {
			maxFrameCount = group[4],
			sortMethod = sortMethod,
			initializeFrame = function(button) InitButton(button, size, isDebuff) end,
			layout = {
				elementWidth = size, elementHeight = size,
				elementSpacing = SPACING, lineSpacing = SPACING,
				groupSpacing = SPACING, groupLineSpacing = SPACING,
				layoutIndex = index, forceNewLine = true,
			},
		})
		if not added then geterrorhandler()("ForeverUI unit frames: aura group " .. group[1] .. ": " .. tostring(err)) end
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
	local above = not UF:DB().aurasBelow
	-- the bars' outer end: the left for a ring on the right
	local outerLeft = f.info.side == "RIGHT"
	local h = outerLeft and "LEFT" or "RIGHT"
	local v, rv = above and "BOTTOM" or "TOP", above and "TOP" or "BOTTOM"
	local inset = f.sizes.inset
	container:ClearAllPoints()
	container:SetPoint(v .. h, f.Plate, rv .. h, outerLeft and inset or -inset, above and GAP or -GAP)
	pcall(container.SetFlowLayoutAnchorPoint, container, v .. h)
	pcall(container.SetFlowLayoutGrowthDirection, container,
		outerLeft and AnchorUtil.FlowDirection.Right or AnchorUtil.FlowDirection.Left,
		above and AnchorUtil.FlowDirection.Up or AnchorUtil.FlowDirection.Down)
	pcall(container.SetFlowLayoutMaximumLineSize, container, math.max(LARGE, f.barWidth or 150))
	UF.ShowAuras(f)
end

-- on or off (the option), out of combat
function UF.ShowAuras(f)
	local container = f.Auras
	if not container then return end
	UF.Protected("uf:auras:" .. f.fuiUnit, function()
		local on = UF:DB().auras and true or false
		pcall(container.SetEnabled, container, on)
		container:SetShown(on)
		if on then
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
end

-- Edit Mode: the container shows the game's sample auras
function UF.SetAuraPreview(f, on)
	if f.Auras then pcall(f.Auras.SetEditModePreviewEnabled, f.Auras, on and true or false) end
end
