--[[
	Experience: a small movable line with level progress, XP per hour, the time
	left to the next level and rested XP. Rates count from login (right-click
	resets them). Hidden at the level cap.
--]]

local _, F = ...
local ns = F.Hub
local L = ns.L

F.AddStrings({
	-- progress
	XP_TITLE = "Experience",
	XP_LEVEL = "Level %d · %.1f%%",
	XP_RATE = "%s XP/h",
	XP_TO_LEVEL = "%s to level",
	XP_RESTED = "Rested %.0f%%",
	XP_CURRENT = "Current",
	XP_MISSING = "Missing",
	XP_SESSION = "Gained this session",
	XP_SESSION_TIME = "Session time",
	-- automation
	XP_READY = "Ready +%.0f%%",
	XP_READY_TIP = "Quests ready to hand in (%d)",
	XP_READY_AFTER = "Missing after handing them in",
	XP_READY_LEVEL = "level up!",
}, {
	XP_TITLE = "Experiência",
	XP_LEVEL = "Nível %d · %.1f%%",
	XP_RATE = "%s XP/h",
	XP_TO_LEVEL = "%s p/ o nível",
	XP_RESTED = "Descanso %.0f%%",
	XP_CURRENT = "Atual",
	XP_MISSING = "Faltam",
	XP_SESSION = "Ganho na sessão",
	XP_SESSION_TIME = "Tempo de sessão",
	XP_READY = "Prontas +%.0f%%",
	XP_READY_TIP = "Missões prontas para entregar (%d)",
	XP_READY_AFTER = "Faltando depois de entregar",
	XP_READY_LEVEL = "sobe de nível!",
})

local T = F.Theme
local Skin = T.Skin

local Experience = ns:NewModule("Experience")

local frame, settings, ticker
-- the HUD's box: the theme's surface with a soft gold rim, brighter under the mouse
local HUD_STYLE = {normal = {"surface", "rimSoft"}, hover = {"surface", "rim"}}
local sessionStart, gained = 0, 0
local lastXP, lastMax

local function MaxLevel()
	if GetMaxLevelForPlayerExpansion then
		return GetMaxLevelForPlayerExpansion()
	end
	return MAX_PLAYER_LEVEL or 60
end

local function AtCap()
	return UnitLevel("player") >= MaxLevel() or (IsXPUserDisabled and IsXPUserDisabled())
end

local function FormatTime(seconds)
	seconds = math.floor(seconds)
	if seconds >= 3600 then
		return ("%dh %02dm"):format(math.floor(seconds / 3600), math.floor(seconds % 3600 / 60))
	end
	return ("%d min"):format(math.max(1, math.floor(seconds / 60)))
end

local function Number(value)
	return BreakUpLargeNumbers and BreakUpLargeNumbers(math.floor(value)) or tostring(math.floor(value))
end

local function Rate()
	local elapsed = GetTime() - sessionStart
	if gained <= 0 or elapsed < 30 then return end
	return gained / elapsed * 3600
end

local function Update()
	if not frame or not frame:IsShown() then return end
	local current, maximum = UnitXP("player"), UnitXPMax("player")
	if maximum <= 0 then return end

	local parts = {L.XP_LEVEL:format(UnitLevel("player"), current / maximum * 100)}
	local rate = Rate()
	if rate then
		parts[#parts + 1] = L.XP_RATE:format(Number(rate))
		parts[#parts + 1] = L.XP_TO_LEVEL:format(FormatTime((maximum - current) / rate * 3600))
	end
	local rested = GetXPExhaustion() or 0
	if rested > 0 then
		parts[#parts + 1] = L.XP_RESTED:format(rested / maximum * 100)
	end
	-- quests already done: what handing them in would give
	if ns.db.qol.readyXP and ns.Quests then
		local xp = ns.Quests:ReadyXP()
		if xp > 0 then
			parts[#parts + 1] = L.XP_READY:format(xp / maximum * 100)
		end
	end
	frame.Text:SetText(table.concat(parts, "  ·  "))
	frame:SetSize(math.ceil(frame.Text:GetStringWidth()) + 2 * T.space.sm, T.size.controlSmall)
end

local function OnXPUpdate()
	local current, maximum = UnitXP("player"), UnitXPMax("player")
	if lastXP then
		if current >= lastXP then
			gained = gained + (current - lastXP)
		else
			-- leveled up: the rest of the old level plus the new progress
			gained = gained + (lastMax - lastXP) + current
		end
	end
	lastXP, lastMax = current, maximum
	Update()
end

-- a tooltip line: label in the text colour, value in a token's (default text)
local function Pair(label, value, token)
	local r, g, b = T.RGBA("text")
	local vr, vg, vb = T.RGBA(token or "text")
	GameTooltip:AddDoubleLine(label, value, r, g, b, vr, vg, vb)
end

local function OnEnter(self)
	Skin.SetState(self, "hover")
	GameTooltip:SetOwner(self, "ANCHOR_TOP")
	GameTooltip:SetText(L.XP_TITLE)
	local current, maximum = UnitXP("player"), UnitXPMax("player")
	Pair(L.XP_CURRENT, ("%s / %s"):format(Number(current), Number(maximum)))
	Pair(L.XP_MISSING, Number(maximum - current))
	Pair(L.XP_SESSION, Number(gained))
	Pair(L.XP_SESSION_TIME, FormatTime(GetTime() - sessionStart))
	if ns.db.qol.readyXP and ns.Quests then
		local xp, count = ns.Quests:ReadyXP()
		if count > 0 then
			local after = current + xp >= maximum and L.XP_READY_LEVEL or Number(maximum - current - xp)
			Pair(L.XP_READY_TIP:format(count), Number(xp), "success")
			Pair(L.XP_READY_AFTER, after)
		end
	end
	local r, g, b = T.RGBA("textMuted")
	GameTooltip:AddLine(L.XP_HINT, r, g, b, true)
	GameTooltip:Show()
end

local function OnLeave(self)
	Skin.SetState(self, "normal")
	GameTooltip_Hide()
end

local function Create()
	frame = CreateFrame("Frame", "ForeverHubExperience", UIParent)
	frame:SetFrameStrata("MEDIUM")
	frame:SetClampedToScreen(true)
	frame:SetMovable(true)
	frame:EnableMouse(true)
	frame:RegisterForDrag("LeftButton")
	Skin.Box(frame, "card")
	frame.fuiStyle = HUD_STYLE
	Skin.SetState(frame, "normal")

	frame.Text = T.Text(frame, "SmallText")
	frame.Text:SetPoint("CENTER")

	if not F.ApplyPoint(ns.db.positions, "ForeverHubExperience", frame) then
		frame:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 130)
	end

	frame:SetScript("OnDragStart", frame.StartMoving)
	frame:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		self:SetUserPlaced(false)
		F.SavePoint(ns.db.positions, "ForeverHubExperience", self)
	end)
	frame:SetScript("OnMouseUp", function(self, mouse)
		if mouse == "RightButton" then
			Experience:ResetSession()
		end
	end)
	frame:SetScript("OnEnter", OnEnter)
	frame:SetScript("OnLeave", OnLeave)
	-- also moved in the game's Edit Mode (Layout/EditMode.lua): same key, save and reset
	if F.HUD then
		F.HUD:Register(frame, {key = "ForeverHubExperience", label = L.XP_TITLE,
			options = {page = "character", paths = {"xp.show", "qol.readyXP"}},
			save = function(self) F.SavePoint(ns.db.positions, "ForeverHubExperience", self) end,
			reset = function() Experience:ResetPosition() end,
			shown = function(self) return self:IsShown() end})
	end
	frame:SetScript("OnShow", function()
		Update()
		ticker = ticker or C_Timer.NewTicker(5, ns:Track("experience:tick", Update))
	end)
	frame:SetScript("OnHide", function()
		if ticker then
			ticker:Cancel()
			ticker = nil
		end
	end)
	frame:Hide()
end

function Experience:UpdateText()
	Update()
end

function Experience:ResetSession()
	sessionStart, gained = GetTime(), 0
	lastXP, lastMax = UnitXP("player"), UnitXPMax("player")
	Update()
end

function Experience:ResetPosition()
	ns.db.positions.ForeverHubExperience = nil
	if frame then
		frame:ClearAllPoints()
		frame:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 130)
	end
end

function Experience:Refresh()
	local show = settings.show and not AtCap()
	if show and not frame then
		Create()
	end
	if frame then
		frame:SetShown(show)
	end
end

function Experience:OnInitialize()
	settings = ns.db.xp
end

function Experience:OnLogin()
	self:ResetSession()
	ns:RegisterEvent("PLAYER_XP_UPDATE", OnXPUpdate)
	ns:RegisterEvent("UPDATE_EXHAUSTION", Update)
	ns:RegisterEvent("PLAYER_LEVEL_UP", function() C_Timer.After(0, function() Experience:Refresh() end) end)
	self:Refresh()
end
