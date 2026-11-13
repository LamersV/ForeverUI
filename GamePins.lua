--[[
	ForeverMap: some of the game's own pins on the world map in our painted look.

	The game's pins stay the game's (click, tooltip, tracking); only their art is
	faded and ours drawn over it, at a fixed size on screen like our own pins (the
	game's shrink as the map zooms in), with the selection ring on the tracked quest
	and under the mouse:
	  * quests of the log (QuestPinTemplate): "..." in progress, gold "?" when complete
	  * capitals and towns (AreaPOIPinTemplate whose art is a town or a city): a house
	A pin is looked at when the game hands it out, restyles it, or the map zooms.
--]]

local _, ns = ...

local GamePins = {}
ns.GamePins = GamePins

local SIZE = 22 -- on screen, times the pin size option (our own pins are 26)

local ICONS = {
	progress = ns.PIN_MEDIA .. "quest_progress",
	complete = ns.PIN_MEDIA .. "quest_turnin",
	capital = ns.PIN_MEDIA .. "capital",
}

local function Tracked(questID)
	local tracked = C_SuperTrack and C_SuperTrack.GetSuperTrackedQuestID and C_SuperTrack.GetSuperTrackedQuestID()
	return tracked == questID
end

-- Our art for a pin: icon, whether it is selected (nil: the game's art).
local function QuestArt(pin)
	local questID = pin.questID
	if type(questID) ~= "number" then return end
	local icon = C_QuestLog.IsComplete(questID) and ICONS.complete or ICONS.progress
	return icon, Tracked(questID)
end

-- The old point-of-interest art (Interface\Minimap\POIIcons) has no name, only its
-- place in the image: the places drawing a town or a city (/fmap pinos todos shows them).
local TOWN_INDEXES = {
	[5] = true, -- capitals (Orgrimmar, Darnassus, Thunder Bluff... on the continents)
}

local function PoiArt(pin)
	local info = pin.poiInfo
	if not info then return end
	local atlas = info.atlasName
	if type(atlas) == "string" and not ns.issecret(atlas) then
		atlas = atlas:lower()
		if atlas:find("town", 1, true) or atlas:find("city", 1, true) or atlas:find("capital", 1, true) then
			return ICONS.capital, false
		end
	elseif TOWN_INDEXES[info.textureIndex] then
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
	local alphas = pin.fmapAlphas
	if not fade then
		if not pin.fmapFaded then return end
		pin.fmapFaded = false
		for object, alpha in pairs(alphas) do
			object:SetAlpha(alpha)
		end
		wipe(alphas)
		return
	end
	if not alphas then
		alphas = {}
		pin.fmapAlphas = alphas
	end
	pin.fmapFaded = true
	local function Each(object)
		if object == pin.fmapArt or object == pin.fmapRing then return end
		if alphas[object] == nil then
			alphas[object] = object:GetAlpha()
		end
		if object:GetAlpha() ~= 0 then
			object:SetAlpha(0)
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
	local icon, selected
	if art and ns.db.gamePins then
		icon, selected = art(pin)
	end
	if not icon then
		styled[pin] = nil
		FadeGame(pin, false)
		if pin.fmapArt then pin.fmapArt:Hide() end
		ns.ShowRing(pin, false)
		return
	end
	if not pin.fmapArt then
		pin.fmapArt = pin:CreateTexture(nil, "OVERLAY", nil, 7)
		pin.fmapArt:SetPoint("CENTER")
	end
	styled[pin] = true
	FadeGame(pin, true)
	local side = Side(pin)
	pin.fmapArt:SetSize(side, side)
	pin.fmapArt:SetTexture(icon)
	pin.fmapArt:Show()
	ns.ShowRing(pin, selected or pin.fmapHover, side * ns.RING_SIZE)
	if pin.fmapRing then pin.fmapRing:SetDrawLayer("OVERLAY", 6) end
end

-- The game restyles a pin on hover, selection and updates: ours follows.
local RESTYLED_BY = {"UpdateButtonStyle", "Refresh", "RefreshVisuals", "OnAcquired", "SetStyle", "ApplyCurrentScale"}

local function Watch(pin)
	if pin.fmapWatched then return end
	pin.fmapWatched = true
	for _, method in ipairs(RESTYLED_BY) do
		if type(pin[method]) == "function" then
			hooksecurefunc(pin, method, Restyle)
		end
	end
	pin:HookScript("OnSizeChanged", Restyle)
	pin:HookScript("OnEnter", function(self)
		self.fmapHover = true
		if styled[self] then Restyle(self) end
	end)
	pin:HookScript("OnLeave", function(self)
		self.fmapHover = nil
		if styled[self] then Restyle(self) end
	end)
end

local function ScanAll()
	if not WorldMapFrame:IsShown() then return end
	for template in pairs(ART) do
		for pin in WorldMapFrame:EnumeratePinsByTemplate(template) do
			Watch(pin)
			Restyle(pin)
		end
	end
end

-- The map zoomed: the game resized its pins, ours keep their size on screen.
local function Resize()
	for pin in pairs(styled) do
		if pin:IsShown() then Restyle(pin) end
	end
end

-- Pins are handed out in bursts: one look once the burst is over.
local queued = false
local function Queue()
	if queued then return end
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
