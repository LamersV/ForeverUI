--[[
	ForeverMap: some of the game's own pins on the world map in our painted look.

	The game's pins stay the game's (click, tooltip, tracking); only their art is
	faded and ours drawn over it, at a fixed size on screen like our own pins (the
	game's shrink as the map zooms in), with dark quest badges and a light badge for the
	tracked quest (a ring remains on hover):
	  * quests of the log (QuestPinTemplate): three dots in progress, gold "?" when complete
	  * capitals and towns (AreaPOIPinTemplate whose art is a town or a city): a house
	A pin is looked at when the game hands it out, restyles it, or the map zooms.
--]]

local _, F = ...
local ns = F.Map

local GamePins = {}
ns.GamePins = GamePins

local SIZE = 22 -- on screen, times the pin size option (our own pins are 26)

local ICONS = {
	progress = ns.PIN_MEDIA .. "quest_poi_progress",
	progressSelected = ns.PIN_MEDIA .. "quest_poi_progress_selected",
	complete = ns.PIN_MEDIA .. "quest_poi_complete",
	completeSelected = ns.PIN_MEDIA .. "quest_poi_complete_selected",
	capital = ns.PIN_MEDIA .. "capital",
}

-- Our art for a pin: icon, whether it is selected (nil: the game's art).
local function QuestArt(pin)
	local questID = pin.questID
	if type(questID) ~= "number" then return end
	local complete = C_QuestLog.IsComplete(questID)
	local icon = complete and ICONS.complete or ICONS.progress
	local selectedIcon = complete and ICONS.completeSelected or ICONS.progressSelected
	return icon, ns.SuperTrackedQuest() == questID, selectedIcon
end

-- Towns and cities (ns.IsTownPOI, Core.lua; /foui map pinos todos shows the art of a pin).
local function PoiArt(pin)
	if ns.IsTownPOI(pin.poiInfo) then
		return ICONS.capital, false
	end
end

local ART = {
	QuestPinTemplate = QuestArt,
	AreaPOIPinTemplate = PoiArt,
}

local styled = setmetatable({}, {__mode = "k"}) -- pins showing our art

-- The game's art of a pin: faded (each part's alpha kept to give it back) or given back.
-- Fading again catches what the game showed since.
local function FadeGame(pin, fade)
	local alphas = ns.Own(pin).alphas
	if not fade then
		if not ns.Own(pin).faded then return end
		ns.Own(pin).faded = false
		-- (only the parts still faded: the game may have set others itself since, on a reused pin)
		for object, alpha in pairs(alphas) do
			if object:GetAlpha() == 0 then object:SetAlpha(alpha) end
		end
		wipe(alphas)
		return
	end
	if not alphas then
		alphas = {}
		ns.Own(pin).alphas = alphas
	end
	ns.Own(pin).faded = true
	local function Each(object)
		if object == ns.Own(pin).art or object == ns.Own(pin).ring then return end
		-- (the alpha it has now, each time it is faded again: the game may have changed it)
		local alpha = object:GetAlpha()
		if alpha ~= 0 then
			alphas[object] = alpha
			object:SetAlpha(0)
		elseif alphas[object] == nil then
			alphas[object] = 0
		end
	end
	for _, region in ipairs({pin:GetRegions()}) do
		if region:GetObjectType() == "Texture" then Each(region) end
	end
	for _, child in ipairs({pin:GetChildren()}) do
		Each(child)
	end
end

-- Size in the pin's units of SIZE pixels of the map's view.
local function Side(pin)
	local view = WorldMapFrame.ScrollContainer
	local scale = pin:GetEffectiveScale()
	if not view or scale <= 0 then return SIZE end
	return SIZE * ns.db.pinScale * view:GetEffectiveScale() / scale
end

local function Restyle(pin)
	local art = ART[pin.pinTemplate]
	local icon, selected, selectedIcon
	if art and ns.db.gamePins then
		icon, selected, selectedIcon = art(pin)
	end
	if not icon then
		styled[pin] = nil
		FadeGame(pin, false)
		if ns.Own(pin).art then ns.Own(pin).art:Hide() end
		ns.ShowRing(pin, false)
		return
	end
	if not ns.Own(pin).art then
		ns.Own(pin).art = pin:CreateTexture(nil, "OVERLAY", nil, 7)
		ns.Own(pin).art:SetPoint("CENTER")
	end
	styled[pin] = true
	FadeGame(pin, true)
	local side = Side(pin)
	local selectedArt = selected and selectedIcon
	if selectedArt then icon = selectedIcon end
	ns.Own(pin).art:SetSize(side, side)
	ns.Own(pin).art:SetTexture(icon)
	ns.Own(pin).art:Show()
	ns.ShowRing(pin, not selectedArt and (selected or ns.Own(pin).hover), side * ns.RING_SIZE)
	if ns.Own(pin).ring then ns.Own(pin).ring:SetDrawLayer("OVERLAY", 6) end
end

-- The game restyles a pin on hover, selection and updates: ours follows.
-- (not on ApplyCurrentScale, called for each pin at each step of a zoom: Resize below, once
-- per step, only resizes)
local RESTYLED_BY = {"UpdateButtonStyle", "Refresh", "RefreshVisuals", "OnAcquired", "SetStyle"}

local function Watch(pin)
	if ns.Own(pin).watched then return end
	ns.Own(pin).watched = true
	for _, method in ipairs(RESTYLED_BY) do
		if type(pin[method]) == "function" then
			hooksecurefunc(pin, method, Restyle)
		end
	end
	pin:HookScript("OnSizeChanged", Restyle)
	pin:HookScript("OnEnter", function(self)
		ns.Own(self).hover = true
		if styled[self] then Restyle(self) end
	end)
	pin:HookScript("OnLeave", function(self)
		ns.Own(self).hover = nil
		if styled[self] then Restyle(self) end
	end)
end

-- Our own map (OwnMap.lua) hides the game's canvas and its pins: nothing to do meanwhile.
local function OwnMapOn()
	return ns.OwnMap and ns.OwnMap:IsActive()
end

local function ScanAll()
	if not WorldMapFrame:IsShown() or OwnMapOn() then return end
	for template in pairs(ART) do
		for pin in WorldMapFrame:EnumeratePinsByTemplate(template) do
			Watch(pin)
			Restyle(pin)
		end
	end
end

-- The map zoomed: the game resized its pins, ours keep their size on screen (only the size:
-- the game's art is faded already).
local function Resize()
	if OwnMapOn() then return end
	for pin in pairs(styled) do
		if pin:IsShown() and ns.Own(pin).art then
			local side = Side(pin)
			ns.Own(pin).art:SetSize(side, side)
			if ns.Own(pin).ring and ns.Own(pin).ring:IsShown() then
				ns.Own(pin).ring:SetSize(side * ns.RING_SIZE, side * ns.RING_SIZE)
			end
		end
	end
end

-- Pins are handed out in bursts: one look once the burst is over.
local queued = false
local function Queue()
	if queued or OwnMapOn() then return end
	queued = true
	C_Timer.After(0, function()
		queued = false
		ScanAll()
	end)
end

function GamePins:Apply()
	ScanAll()
end

ns:On("Login", function()
	if not (WorldMapFrame and WorldMapFrame.EnumeratePinsByTemplate) then return end
	hooksecurefunc(WorldMapFrame, "AcquirePin", Queue)
	if WorldMapFrame.OnCanvasScaleChanged then
		hooksecurefunc(WorldMapFrame, "OnCanvasScaleChanged", Resize)
	end
	WorldMapFrame:HookScript("OnShow", Queue)
	ns:RegisterEvent("SUPER_TRACKING_CHANGED", Queue)
	ns:RegisterEvent("QUEST_LOG_UPDATE", function()
		if WorldMapFrame:IsShown() then Queue() end
	end)
end)
