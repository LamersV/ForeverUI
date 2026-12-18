--[[
	ForeverUI - unit frames: the party frames (party1 to party4)

	Ours in place of the game's old-style party frames (PartyFrame, parked as the player and
	target frames are: Core.lua's Park). Each member is a secure unit button (click targets,
	right-click opens the game's unit menu, as on our other frames), PARTY_W x PARTY_H:
	  * a square portrait on the left (the game's 2D picture of the unit, cropped a little) in
	    a thin rim of ours
	  * on the right the health bar and the power bar together the frame's full height, in every
	    bar's look (UF.NewBar), coloured as the target frame's (UF.HealthColor / UF.PowerColor);
	    incoming heals as a light green stretch after the health's end (the healPrediction option)
	  * over the health bar: the role icon (our round badge with a gold rim, Media/GroupFinder)
	    and the name on its top line (no class icon: the bar's colour and the portrait tell the
	    class; 18/11, a narrower frame); the percent (gold) and the value on its bottom line, as
	    the healthText option says; the power value on the power bar
	  * the level in a small rounded square on the portrait's bottom left corner, in the
	    difficulty colour for you; the leader's crown (ours, Media/Classes: group_leader, or the
	    assistant's group_assist) on the portrait's top corner, the raid mark over it
	  * the frame's rim tells the state: cyan on your target, red while the member has aggro,
	    else gold (the plates' rim); a member out of range is faded (UNIT_IN_RANGE_UPDATE, the
	    secret answer straight to SetAlphaFromBoolean); dead or offline: a grey portrait and
	    the state written over the health bar
	The four sit in one column (PARTY_GAP apart) in a holder moved with the HUD boxes (Edit Mode,
	/foui hud) and saved as the other frames (positions.party, UIParent units); the frames'
	scale is the unit frames' Size option. Hidden in a raid (the raid frames take over) and for
	an empty slot (state drivers).

	Secret values: health, power and their maximums go straight into the bars and the texts
	(UF.Value, UF.HealthPercent); every other value read in Lua goes through UF.Yes /
	canaccessvalue first.
--]]

local _, F = ...
local T = F.Theme
local L = F.L
local UF = F.UnitFrames

local Yes = UF.Yes
local canaccess = canaccessvalue or function() return true end

local PARTY_W, PARTY_H, PARTY_GAP = 196, 52, 8
local INSET = 2 -- the portrait and the bars from the frame's edge
local BAR_GAP = 3 -- portrait to bars, health to power
local POWER_H = 12
local ICON = 14 -- the raid mark (2 px more)
local MARK = 16 -- the leader's / assistant's mark
local ROLE = 14 -- the role's round badge, before the name
-- the top line (badge, name) and the bottom one (percent, value) from the health bar's edges: the
-- bar is 34 px high, so 2 + 14 on top and 3 + the text below leave a few px between the lines
-- (18/11: with a 16 px badge 3 px down and the texts 4 px up, the badge touched the percent)
local TOP_PAD, TEXT_PAD = 2, 3
local NAME_SIZE, VALUE_SIZE = 11, 12
local LEVEL_W, LEVEL_H, LEVEL_SIZE = 22, 16, 11 -- the level's rounded square (even: its center on a pixel)
local FAR_ALPHA = 0.45 -- a member out of range
local PERCENT_FORMAT = T.Hex("gold") .. "%.0f%%|r"
local DEAD_TEXT, OFFLINE_TEXT = _G.DEAD or "Dead", _G.PLAYER_OFFLINE or "Offline"
local BODY_FONT = T.font.Body:GetFont()

local holder
local members = {}


--[[ Pieces ]]--

-- The theme's sharp small text (T.SharpText: a font family, no outline, a full shadow, whole screen
-- pixels with no texel bias): with the snapping alone, a text between two pixels was still drawn
-- smeared, and the names of other alphabets need the family.
local function Text(parent, size, justify)
	local text = parent:CreateFontString(nil, "OVERLAY")
	text:SetFont(BODY_FONT, size, "") -- (a font from the start: SetText before the family is set)
	text:SetWordWrap(false)
	text:SetJustifyH(justify or "LEFT")
	T.SharpText(text, BODY_FONT, size)
	return text
end

local function Rim(f, color)
	f.rim:SetVertexColor(T.RGBA(color))
end

local function Build(f)
	local Kit = F.SkinKit
	f:SetSize(PARTY_W, PARTY_H)
	-- the frame's box as the player and target frames' plate (Layout.lua: Skin.Box "card" and a
	-- soft shadow): dark body, the gold rim (its colour: the state), the shadow around it
	T.Skin.Shadow(f, 0.55) -- (made first: under the body)
	local fill = Kit.Sliced(f, "fill", "BACKGROUND", -8, "window")
	fill:SetAllPoints()
	f.rim = Kit.Sliced(f, "rim", "BORDER", -8, "rim")
	f.rim:SetAllPoints()
	f.hover = Kit.Sliced(f, "rim", "HIGHLIGHT", 0, "rimStrong")
	f.hover:SetAllPoints()

	-- the portrait, square, in a rim of ours
	local side = PARTY_H - INSET * 2
	f.portrait = f:CreateTexture(nil, "ARTWORK")
	f.portrait:SetSize(side, side)
	f.portrait:SetPoint("LEFT", f, "LEFT", INSET, 0)
	f.portrait:SetTexCoord(0.12, 0.88, 0.12, 0.88)
	local frame = Kit.Sliced(f, "rim", "OVERLAY", 0, "edge")
	frame:SetAllPoints(f.portrait)

	-- the bars, the frame's full height right of the portrait
	f.Health = UF.NewBar(f, f:GetFrameLevel() + 1)
	f.Health:SetPoint("TOPLEFT", f.portrait, "TOPRIGHT", BAR_GAP, 0)
	f.Health:SetPoint("TOPRIGHT", f, "TOPRIGHT", -INSET - 1, -INSET)
	f.Health:SetPoint("BOTTOM", f, "BOTTOM", 0, INSET + POWER_H + BAR_GAP - 1)
	-- incoming heals (yours and others'): a light green stretch after the health's end, as on
	-- the other frames (UF.NewOverlay, fed by UF.UpdateHealPrediction; the healPrediction option)
	f.HealBar = UF.NewOverlay(f.Health, true, UF.HEAL_COLOR)
	f.HealBar:SetWidth(PARTY_W - INSET - side - BAR_GAP - INSET - 1)
	f.Power = UF.NewBar(f, f:GetFrameLevel() + 1)
	f.Power:SetPoint("TOPLEFT", f.Health, "BOTTOMLEFT", 0, -(BAR_GAP - 1))
	f.Power:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -INSET - 1, INSET)

	-- the texts and icons, over the bars
	local over = CreateFrame("Frame", nil, f)
	over:SetAllPoints()
	over:SetFrameLevel(f:GetFrameLevel() + 6)
	f.over = over
	f.roleIcon = over:CreateTexture(nil, "OVERLAY")
	f.roleIcon:SetSize(ROLE, ROLE)
	f.roleIcon:SetPoint("TOPLEFT", f.Health, "TOPLEFT", 3, -TOP_PAD)
	f.name = Text(over, NAME_SIZE) -- (its left: after the role, or the bar's start: UpdateRole)
	f.name:SetPoint("TOP", f.roleIcon, "TOP", 0, 0)
	f.name:SetPoint("BOTTOM", f.roleIcon, "BOTTOM", 0, 0)
	f.name:SetPoint("RIGHT", f.Health, "RIGHT", -4, 0)
	f.percent = Text(over, VALUE_SIZE)
	f.percent:SetPoint("BOTTOMLEFT", f.Health, "BOTTOMLEFT", 4, TEXT_PAD)
	f.value = Text(over, VALUE_SIZE, "RIGHT")
	f.value:SetPoint("BOTTOMRIGHT", f.Health, "BOTTOMRIGHT", -4, TEXT_PAD)
	f.status = Text(over, VALUE_SIZE, "CENTER")
	f.status:SetPoint("BOTTOM", f.Health, "BOTTOM", 0, TEXT_PAD)
	f.status:SetTextColor(T.RGBA("textMuted"))
	f.powerText = Text(over, VALUE_SIZE - 1, "RIGHT")
	f.powerText:SetPoint("RIGHT", f.Power, "RIGHT", -4, 0)
	f.leader = over:CreateTexture(nil, "OVERLAY")
	f.leader:SetSize(MARK, MARK)
	f.leader:SetPoint("CENTER", f.portrait, "TOPLEFT", 3, -1)
	-- the level in a small rounded square on the portrait's bottom left corner (dark fill, gold rim)
	local levelBox = CreateFrame("Frame", nil, over)
	levelBox:SetSize(LEVEL_W, LEVEL_H)
	levelBox:SetPoint("BOTTOMLEFT", f.portrait, "BOTTOMLEFT", -3, -3)
	levelBox:SetFrameLevel(over:GetFrameLevel() + 1)
	Kit.Sliced(levelBox, "fill", "BACKGROUND", 0, "window"):SetAllPoints()
	Kit.Sliced(levelBox, "rim", "BORDER", 0, "rim"):SetAllPoints()
	f.level = Text(levelBox, LEVEL_SIZE, "CENTER")
	f.level:SetPoint("CENTER", levelBox, "CENTER", 0, 0)
	f.levelBox = levelBox
	f.raidIcon = over:CreateTexture(nil, "OVERLAY")
	f.raidIcon:SetSize(ICON + 2, ICON + 2)
	f.raidIcon:SetPoint("CENTER", f.portrait, "TOP", 0, -1)
	f.raidIcon:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcons")
	f.raidIcon:Hide()
end


--[[ Updaters ]]--

local function Exists(unit)
	return Yes(UnitExists(unit))
end

-- the name as the game shows it (on Forever the full one, "Name Surname", when it gives it)
local function UpdateName(f)
	local name = GetUnitName and GetUnitName(f.fuiUnit, false) or UnitName(f.fuiUnit)
	if canaccess(name) and not name then name = "" end
	f.name:SetText(name)
end

-- the level in the difficulty colour for you (as on the target frame); a secret level is written
-- as it is, in the theme's text colour
local function UpdateLevel(f)
	local level = UnitLevel(f.fuiUnit)
	if canaccess(level) then
		if type(level) ~= "number" or level <= 0 then
			f.level:SetText("??")
			f.level:SetTextColor(T.RGBA("danger"))
			return
		end
		local color = GetQuestDifficultyColor(level)
		f.level:SetText(level)
		f.level:SetTextColor(color.r, color.g, color.b)
		return
	end
	f.level:SetText(level)
	f.level:SetTextColor(T.RGBA("text"))
end

-- our painted round role badges with a gold rim (Media/GroupFinder: the group finder's own); the
-- bare pictures of F.RoleIcon (Media/Classes) stay the raid cells'
local ROLE_BADGES = {TANK = "role_tank", HEALER = "role_healer", DAMAGER = "role_dps"}

local function UpdateRole(f)
	local role = UnitGroupRolesAssigned and UnitGroupRolesAssigned(f.fuiUnit)
	local name = canaccess(role) and ROLE_BADGES[role]
	local file = name and F.media .. "Media\\GroupFinder\\" .. name
	if file then f.roleIcon:SetTexture(file, nil, nil, "TRILINEAR") end
	f.roleIcon:SetShown(file and true or false)
	-- the name right after the badge, or from the bar's start with no role
	f.name:SetPoint("LEFT", file and f.roleIcon or f.Health, file and "RIGHT" or "LEFT", file and 3 or 4, 0)
end

-- our painted marks (Media/Classes: group_leader, group_assist)
local LEADER_ICON = F.media .. "Media\\Classes\\group_leader"
local ASSIST_ICON = F.media .. "Media\\Classes\\group_assist"

local function UpdateLeader(f)
	local unit = f.fuiUnit
	if Yes(UnitIsGroupLeader(unit)) then
		f.leader:SetTexture(LEADER_ICON)
		f.leader:Show()
	elseif Yes(UnitIsGroupAssistant(unit)) then
		f.leader:SetTexture(ASSIST_ICON)
		f.leader:Show()
	else
		f.leader:Hide()
	end
end

local function UpdateRaidIcon(f)
	local index = GetRaidTargetIndex(f.fuiUnit)
	local show = not canaccess(index) or (index ~= nil and index > 0)
	if show then SetRaidTargetIconTexture(f.raidIcon, index) end
	f.raidIcon:SetShown(show)
end

local function UpdatePortrait(f)
	SetPortraitTexture(f.portrait, f.fuiUnit, true)
end

local function Gone(f)
	local unit = f.fuiUnit
	if not Yes(UnitIsConnected(unit)) then return OFFLINE_TEXT end
	if UF.IsDead(unit) then return Yes(UnitIsGhost(unit)) and L.UF_GHOST or DEAD_TEXT end
end

-- The bars' colours only when they can change (a new member, a redraw, UNIT_CONNECTION /
-- UNIT_FLAGS; the power's on UNIT_DISPLAYPOWER), never on a health or power tick.
local function UpdateColors(f)
	local unit = f.fuiUnit
	f.Health:SetStatusBarColor(UF.HealthColor(unit, UF.Opt("party", "classColor")))
	f.Power:SetStatusBarColor(UF.PowerColor(unit))
end

local function UpdateHealth(f)
	local unit = f.fuiUnit
	local bar = f.Health
	bar:SetMinMaxValues(0, UnitHealthMax(unit))
	bar:SetValue(UnitHealth(unit))
	UF.UpdateHealPrediction(f)
	local gone = Gone(f)
	f.portrait:SetDesaturated(gone and true or false)
	if gone then
		f.status:SetText(gone)
		f.status:Show()
		f.percent:SetText("")
		f.value:SetText("")
		return
	end
	f.status:Hide()
	local mode = UF.Opt("party", "healthText")
	if mode == "percent" or mode == "both" then
		f.percent:SetFormattedText(PERCENT_FORMAT, UF.HealthPercent(unit))
	else
		f.percent:SetText("")
	end
	if mode == "value" or mode == "both" then
		f.value:SetText(UF.Value(UnitHealth(unit), "party"))
	else
		f.value:SetText("")
	end
end

local function UpdatePower(f)
	local unit = f.fuiUnit
	local powerType = UnitPowerType(unit)
	local max = UnitPowerMax(unit, powerType)
	local bar = f.Power
	bar:SetMinMaxValues(0, max)
	bar:SetValue(UnitPower(unit, powerType))
	local empty = canaccess(max) and (not max or max == 0)
	if not UF.Opt("party", "powerText") or empty or Gone(f) then
		f.powerText:SetText("")
	else
		f.powerText:SetText(UF.Value(UnitPower(unit, powerType), "party"))
	end
end

-- the rim: cyan on your target, red while the member has aggro, else the plates' gold
local function UpdateRim(f)
	local unit = f.fuiUnit
	if Yes(UnitIsUnit(unit, "target")) then
		Rim(f, "accent")
		return
	end
	local threat = UnitThreatSituation(unit)
	if canaccess(threat) and threat and threat >= 2 then
		Rim(f, "danger")
	else
		Rim(f, "rim")
	end
end

-- UnitInRange's answer is always secret on this client: it goes straight to SetAlphaFromBoolean,
-- never compared (a readable "not checked" stays opaque, as the game's frames do; a frame that
-- can't take the answer too)
local function UpdateRange(f)
	local inRange, checked = UnitInRange(f.fuiUnit)
	if canaccess(checked) and not checked then
		f:SetAlpha(1)
	elseif not (f.SetAlphaFromBoolean and pcall(f.SetAlphaFromBoolean, f, inRange, 1, FAR_ALPHA)) then
		f:SetAlpha(1)
	end
end

local function UpdateAll(f)
	if not Exists(f.fuiUnit) then return end
	UpdateName(f)
	UpdateLevel(f)
	UpdateRole(f)
	UpdateLeader(f)
	UpdateRaidIcon(f)
	UpdatePortrait(f)
	UpdateHealth(f)
	UpdatePower(f)
	UpdateColors(f)
	UpdateRim(f)
	UpdateRange(f)
end


--[[ Events ]]--

local POWER_EVENTS = {UNIT_POWER_UPDATE = true, UNIT_POWER_FREQUENT = true, UNIT_MAXPOWER = true, UNIT_DISPLAYPOWER = true}

local function OnEvent(f, event)
	if not Exists(f.fuiUnit) then return end
	if event == "UNIT_HEAL_PREDICTION" then
		UF.UpdateHealPrediction(f)
	elseif event == "UNIT_HEALTH" or event == "UNIT_MAXHEALTH" then
		UpdateHealth(f)
	elseif POWER_EVENTS[event] then
		UpdatePower(f)
		if event == "UNIT_DISPLAYPOWER" then UpdateColors(f) end
	elseif event == "UNIT_THREAT_SITUATION_UPDATE" or event == "PLAYER_TARGET_CHANGED" then
		UpdateRim(f)
	elseif event == "UNIT_IN_RANGE_UPDATE" then
		UpdateRange(f)
	elseif event == "UNIT_PORTRAIT_UPDATE" then
		UpdatePortrait(f)
	elseif event == "UNIT_NAME_UPDATE" then
		UpdateName(f)
	elseif event == "UNIT_LEVEL" then
		UpdateLevel(f) -- (theirs, or yours: the difficulty colour is relative to you)
	elseif event == "RAID_TARGET_UPDATE" then
		UpdateRaidIcon(f)
	elseif event == "PARTY_LEADER_CHANGED" then
		UpdateLeader(f)
	elseif event == "PLAYER_ROLES_ASSIGNED" then
		UpdateRole(f)
	elseif event == "UNIT_CONNECTION" or event == "UNIT_FLAGS" then
		UpdateHealth(f)
		UpdatePower(f)
		UpdateColors(f)
	else
		-- the member behind the token changed (roster), or a loading screen ended
		UpdateAll(f)
	end
end

local UNIT_EVENTS = {
	"UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_HEAL_PREDICTION", "UNIT_POWER_UPDATE", "UNIT_POWER_FREQUENT", "UNIT_MAXPOWER",
	"UNIT_DISPLAYPOWER", "UNIT_NAME_UPDATE", "UNIT_PORTRAIT_UPDATE", "UNIT_CONNECTION", "UNIT_FLAGS",
	"UNIT_THREAT_SITUATION_UPDATE", "UNIT_IN_RANGE_UPDATE", -- (the range: the game's event, no polling)
}
local EVENTS = {
	"GROUP_ROSTER_UPDATE", "PARTY_LEADER_CHANGED", "PLAYER_ROLES_ASSIGNED", "PLAYER_TARGET_CHANGED",
	"PLAYER_ENTERING_WORLD", "RAID_TARGET_UPDATE",
}

local function OnEnter(f)
	if GameTooltip:IsForbidden() then return end
	GameTooltip_SetDefaultAnchor(GameTooltip, f)
	GameTooltip:SetUnit(f.fuiUnit)
	GameTooltip:Show()
end

local function OnLeave()
	if not GameTooltip:IsForbidden() then GameTooltip:Hide() end
end


--[[ Frames, place, start ]]--

local function CreateMember(index)
	local unit = "party" .. index
	local f = CreateFrame("Button", "ForeverUIParty" .. index .. "Frame", holder,
		"SecureUnitButtonTemplate,PingableUnitFrameTemplate")
	f.fuiUnit = unit
	f:SetFrameStrata("LOW")
	f:SetFrameLevel(10)
	f:SetAttribute("unit", unit)
	f:SetAttribute("*type1", "target")
	f:SetAttribute("*type2", "togglemenu")
	f:RegisterForClicks("AnyUp")
	if type(f.SetRolesets) == "function" then pcall(f.SetRolesets, f, "unitFrames") end
	Build(f)
	f:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, -(index - 1) * (PARTY_H + PARTY_GAP))
	f:SetScript("OnEnter", OnEnter)
	f:SetScript("OnLeave", OnLeave)
	for _, event in ipairs(UNIT_EVENTS) do pcall(f.RegisterUnitEvent, f, event, unit) end
	pcall(f.RegisterUnitEvent, f, "UNIT_LEVEL", unit, "player")
	for _, event in ipairs(EVENTS) do pcall(f.RegisterEvent, f, event) end
	f:SetScript("OnEvent", OnEvent)
	f:HookScript("OnShow", UpdateAll)
	-- shown with a member in that slot, never in a raid (the raid frames take over)
	RegisterStateDriver(f, "visibility", ("[group:raid] hide; [@%s,exists] show; hide"):format(unit))
	members[index] = f
	return f
end

-- Saved and defaulted in UIParent units, as the other frames (Core.lua's ApplyPosition)
local DEFAULT_POINT = {"TOPLEFT", "TOPLEFT", 24, -220}

local function ApplyPosition()
	local saved = UF:DB().positions.party
	local p = type(saved) == "table" and saved or DEFAULT_POINT
	local scale = holder:GetScale()
	holder:ClearAllPoints()
	holder:SetPoint(p[1], UIParent, p[2], p[3] / scale, p[4] / scale)
end

local function SavePosition()
	local point, _, relPoint, x, y = holder:GetPoint(1)
	if type(point) == "string" and type(relPoint) == "string" and type(x) == "number" and type(y) == "number" then
		local scale = holder:GetScale()
		UF:DB().positions.party = {point, relPoint, x * scale, y * scale}
	end
end

local function ApplyScale()
	holder:SetScale(UF.Opt("party", "scale"))
	ApplyPosition()
end

function UF.UpdateParty()
	for _, f in ipairs(members) do
		if f:IsShown() then UpdateAll(f) end
	end
end

function UF.StartParty()
	local db = UF:DB()
	if holder or type(db.units) ~= "table" or db.units.party == false then return end
	holder = CreateFrame("Frame", "ForeverUIPartyHolder", UIParent)
	holder:SetSize(PARTY_W, 4 * PARTY_H + 3 * PARTY_GAP)
	holder:SetFrameStrata("LOW")
	holder:SetClampedToScreen(true)
	for index = 1, 4 do CreateMember(index) end
	ApplyScale()
	-- the game's old-style party frames (raid-style ones stay the game's)
	UF.Park("PartyFrame")
	for index = 1, 4 do UF.Park("PartyMemberFrame" .. index) end
	if F.HUD then
		F.HUD:Register(holder, {key = "ForeverUIUnitParty", label = L.UF_PARTY, save = SavePosition,
			options = UF.HudOptions and UF.HudOptions("party"),
			reset = function()
				UF:DB().positions.party = nil
				UF.Protected("uf:position:party", ApplyPosition)
			end})
	end
	-- the Size option and the redraw options (colours, texts) reach ours too
	local relayout, redraw = UF.Relayout, UF.UpdateAllFrames
	UF.Relayout = function(...)
		relayout(...)
		UF.Protected("uf:layout:party", ApplyScale)
	end
	UF.UpdateAllFrames = function(...)
		redraw(...)
		UF.UpdateParty()
	end
	UF.UpdateParty()
end
