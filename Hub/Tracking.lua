--[[
	Keep tracking: what the character tracks with a spell (Find Herbs, Find Minerals, Find
	Treasure, Track Beasts...) comes back on when the game drops it: after dying, a loading
	screen or logging out. Turning one off by hand sticks.

	The minimap's tracking list (C_Minimap.GetTrackingInfo) gives a spell-based entry its
	spellID. Every change while the character is up and in the world is the player's: the
	active spell entries become the wish (per character, automation.tracking[key] = {spellID =
	true}). From PLAYER_DEAD or PLAYER_LEAVING_WORLD until the character is back (alive, in the
	world, a moment later) changes are the game's and are ignored; then each wished entry that
	is off is turned on again with C_Minimap.SetTracking, which addon code may call. Not in
	combat (it waits) and not while dead or a ghost.
--]]

local _, F = ...
local ns = F.Hub

local Tracking = ns:NewModule("Tracking")

F.AddStrings({
	OPT_KEEP_TRACKING = "Keep tracking on (Find Herbs, Find Minerals...)",
	OPT_KEEP_TRACKING_TIP = "What you track with a spell comes back on after dying, a loading screen or logging out. Turning it off yourself sticks.",
}, {
	OPT_KEEP_TRACKING = "Manter o rastreamento (Achar Ervas, Achar Minérios...)",
	OPT_KEEP_TRACKING_TIP = "O que você rastreia com uma magia volta a ligar depois de morrer, de uma tela de carregamento ou de sair do jogo. Desligar por conta própria fica valendo.",
})

local SETTLE = 2 -- seconds after coming back before the game's own changes are over

local settings
local wish -- spellID -> true, this character's (session table until the GUID is known)
local away = true -- dead, a ghost or between worlds: tracking changes are the game's
local issecretvalue = issecretvalue or function() return false end

-- spell-based entries of the tracking list: index, spellID, active
local function EachSpell(func)
	if not (C_Minimap and C_Minimap.GetNumTrackingTypes and C_Minimap.GetTrackingInfo) then return end
	for index = 1, C_Minimap.GetNumTrackingTypes() or 0 do
		local ok, info = pcall(C_Minimap.GetTrackingInfo, index)
		if ok and type(info) == "table" then
			local spellID = info.spellID
			if type(spellID) == "number" and not issecretvalue(spellID) and spellID > 0 then
				func(index, spellID, info.active == true)
			end
		end
	end
end

local function Down()
	return UnitIsDeadOrGhost("player") and true or false
end

local function Remember()
	if away or Down() or not wish then return end
	wipe(wish)
	EachSpell(function(_, spellID, active)
		if active then wish[spellID] = true end
	end)
end

local function Restore()
	if not settings.keepTracking or not wish then return end
	if Down() then return end -- (back on when alive: PLAYER_UNGHOST / PLAYER_ALIVE)
	if F:InCombat() then
		F:RunOutOfCombat("Hub:tracking", Restore)
		return
	end
	EachSpell(function(index, spellID, active)
		if wish[spellID] and not active then pcall(C_Minimap.SetTracking, index, true) end
	end)
end

local function Leave()
	away = true
end

local function Arrive()
	if Down() then return end
	away = true
	F:After("Hub:tracking-arrive", function()
		Restore()
		-- (a moment more: the changes of that restore are the wish itself)
		F:After("Hub:tracking-settle", function()
			if not Down() then away = false end
		end, SETTLE)
	end, SETTLE)
end

function Tracking:OnInitialize()
	settings = ns.db.automation
end

function Tracking:OnLogin()
	local all = settings.tracking
	wish = F:CharData(all) or {}
	ns:RegisterEvent("MINIMAP_UPDATE_TRACKING", Remember)
	ns:RegisterEvent("PLAYER_DEAD", Leave)
	ns:RegisterEvent("PLAYER_LEAVING_WORLD", Leave)
	ns:RegisterEvent("PLAYER_ENTERING_WORLD", Arrive)
	ns:RegisterEvent("PLAYER_ALIVE", Arrive)
	ns:RegisterEvent("PLAYER_UNGHOST", Arrive)
	Arrive()
end
