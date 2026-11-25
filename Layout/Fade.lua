--[[
	ForeverUI - one fade for the whole HUD

	Out of a fight, with nothing to do, the HUD fades: the same rules for every area (when, how
	far, after how long, back under the mouse), each area only says which frames are its own.
	Alpha only: nothing is hidden, moved or made unclickable, so a faded bar still works.

	Shown in full while any of these holds (the rest of the time it fades to "alpha" after
	"delay" seconds):
	  * in combat (PLAYER_REGEN_DISABLED, which comes just before the lockdown: every area is
	    put back to full at once, then nothing is touched until the fight ends)
	  * a target (whenTarget), health or power not full (whenHurt), a cast (whenCasting). This
	    client hands addons the player's own health and power as secret values (see
	    UnitFrames/Elements.lua): then "not full" is told by their change (they climb back while
	    resting): changed in the last QUIET seconds. Read as "can't tell, so hurt", the HUD
	    never faded at all.
	  * the game's Edit Mode or /foui hud open (Layout/EditMode.lua's HUD:Refresh says so)
	  * the mouse over the area (mouseOver): checked a few times a second, only while faded
	The fades glide (FADE_TIME) on one driver that only runs while something moves.

	F.Fade:Register(key, label, frames)  an area: frames() -> the frames it fades (any missing
	                                      or nil is skipped); its switch is db.areas[key]
	Areas known here: the player and pet frames, the party, the action bars, the buffs and
	the experience bar (each only when its frame exists).
--]]

local _, F = ...
local S = F.Settings
local L = F.L

local Fade = {}
F.Fade = Fade

F.AddStrings({
	PAGE_FADE = "Fade out of combat",
	FADE_DESC = "Out of a fight, with nothing to do, the HUD fades; it comes back in a fight, with a target, while hurt or casting, and under the mouse. Alpha only: everything keeps working.",
	FADE_ENABLED = "Fade the HUD out of combat",
	FADE_ALPHA = "Opacity when faded",
	FADE_DELAY = "Seconds before fading",
	FADE_MOUSE = "Back under the mouse",
	FADE_TARGET = "Back with a target",
	FADE_HURT = "Back while health or power is not full",
	FADE_CASTING = "Back while casting",
	SEC_FADE_AREAS = "What fades",
	FADE_AREA_player = "Your frame",
	FADE_AREA_pet = "Pet frame",
	FADE_AREA_party = "Party frames",
	FADE_AREA_bars = "Action bars",
	FADE_AREA_buffs = "Buffs and debuffs",
	FADE_AREA_xp = "Experience bar",
}, {
	PAGE_FADE = "Esmaecer fora de combate",
	FADE_DESC = "Fora de combate, sem nada acontecendo, o HUD fica transparente; volta em combate, com um alvo, ferido ou conjurando, e com o mouse por cima. Só a transparência muda: tudo continua funcionando.",
	FADE_ENABLED = "Esmaecer o HUD fora de combate",
	FADE_ALPHA = "Opacidade quando esmaecido",
	FADE_DELAY = "Segundos antes de esmaecer",
	FADE_MOUSE = "Voltar com o mouse por cima",
	FADE_TARGET = "Voltar com um alvo",
	FADE_HURT = "Voltar com vida ou mana incompletas",
	FADE_CASTING = "Voltar ao conjurar",
	SEC_FADE_AREAS = "O que esmaece",
	FADE_AREA_player = "Seu quadro",
	FADE_AREA_pet = "Quadro do ajudante",
	FADE_AREA_party = "Quadros do grupo",
	FADE_AREA_bars = "Barras de ação",
	FADE_AREA_buffs = "Bônus e penalidades",
	FADE_AREA_xp = "Barra de experiência",
})

local FADE_TIME = 0.3 -- seconds a fade takes
local MOUSE_EVERY = 0.2 -- seconds between mouse checks while faded
local QUIET = 3 -- seconds without a change of (secret) health or power: full

local defaults = {
	enabled = false, alpha = 0.3, delay = 2,
	mouseOver = true, whenTarget = true, whenHurt = true, whenCasting = true,
	areas = {player = true, pet = true, party = true, bars = true, buffs = true, xp = true},
}

local db
local areas = {} -- in order: {key, label, frames}
local current = {} -- frame -> the alpha we last gave it
local goal = {} -- frame -> the alpha it glides to
local touched = setmetatable({}, {__mode = "k"}) -- frames we changed (given back 1 when off)
local fighting, editing = false, false
local wantFaded = false -- the rules say fade (the delay may still run)
local faded = false -- faded now (the delay has run)
local lastChange = 0 -- GetTime() of the last change of the player's health or power
local driver -- glides the alphas; also the mouse checks while faded

function Fade:Register(key, label, frames)
	areas[#areas + 1] = {key = key, label = label, frames = frames}
end

local function EachFrame(func)
	for _, area in ipairs(areas) do
		if db.areas[area.key] then
			local ok, list = pcall(area.frames)
			if ok and type(list) == "table" then
				for _, frame in pairs(list) do
					if F.IsFrame(frame) then func(frame, area) end
				end
			end
		end
	end
end

local function Readable(value)
	return F.ReadableNumber(value)
end

-- Health or power below full: compared when readable; when secret, still changing (they climb
-- back while resting, and stop once full: no more UNIT_HEALTH / UNIT_POWER_UPDATE).
local function Hurt()
	local health, maxHealth = Readable(UnitHealth("player")), Readable(UnitHealthMax("player"))
	local powerType = UnitPowerType("player")
	local power, maxPower = Readable(UnitPower("player", powerType)), Readable(UnitPowerMax("player", powerType))
	if health and maxHealth and power and maxPower then
		if health < maxHealth then return true end
		-- (rage and runic power fill up in a fight: empty is their rest)
		if powerType == 1 or powerType == 6 then return power > 0 end
		return power < maxPower
	end
	return GetTime() - lastChange < QUIET
end

-- A cast or channel under way (its name may come secret: present all the same).
local function Present(func)
	local ok, name = pcall(func, "player")
	if not ok then return false end
	if F.IsSecret(name) then return true end
	return name ~= nil
end

local function Busy()
	if fighting or editing then return true end
	if db.whenTarget and UnitExists("target") then return true end
	if db.whenCasting and (Present(UnitCastingInfo) or Present(UnitChannelInfo)) then return true end
	if db.whenHurt and Hurt() then return true end
	return false
end

local function MouseOver(area)
	local ok, list = pcall(area.frames)
	if not ok or type(list) ~= "table" then return false end
	for _, frame in pairs(list) do
		if F.IsFrame(frame) and frame:IsVisible() and frame:IsMouseOver() then return true end
	end
	return false
end

-- Each frame's goal now: full, or the faded alpha (an area under the mouse stays full).
local function SetGoals(faded)
	wipe(goal)
	EachFrame(function(frame, area)
		local alpha = 1
		if faded and not (db.mouseOver and MouseOver(area)) then alpha = db.alpha end
		goal[frame] = alpha
	end)
	driver:Show()
end

local function Instant(alpha)
	for frame in pairs(touched) do
		frame:SetAlpha(alpha)
		current[frame] = alpha
	end
	wipe(goal)
end

local function Evaluate()
	if not db or not driver then return end
	if not db.enabled then
		wantFaded, faded = false, false
		F:CancelAfter("Fade:delay")
		Instant(1)
		wipe(touched)
		driver:Hide()
		return
	end
	if fighting then return end -- (full since PLAYER_REGEN_DISABLED; nothing moves in a fight)
	local quiet = not Busy()
	if quiet and not wantFaded then
		-- the delay first: a short pause between pulls doesn't blink the HUD
		wantFaded = true
		F:After("Fade:delay", function()
			if wantFaded and not fighting then
				faded = true
				SetGoals(true)
			end
		end, db.delay)
	elseif not quiet then
		wantFaded, faded = false, false
		F:CancelAfter("Fade:delay")
		SetGoals(false)
	elseif faded then
		SetGoals(true) -- (an area turned on or off, or the alpha changed)
	end
end

local function Later()
	F:NextFrame("Fade:evaluate", Evaluate)
end

local function BuildDriver()
	driver = CreateFrame("Frame")
	driver:Hide()
	local mouseWait = 0
	driver:SetScript("OnUpdate", function(self, elapsed)
		local moving = false
		local step = elapsed / FADE_TIME
		for frame, target in pairs(goal) do
			local alpha = current[frame] or frame:GetAlpha()
			if alpha ~= target then
				if alpha < target then alpha = math.min(target, alpha + step) else alpha = math.max(target, alpha - step) end
				frame:SetAlpha(alpha)
				current[frame] = alpha
				touched[frame] = true
				moving = moving or alpha ~= target
			end
		end
		-- while faded the mouse is looked at now and then; otherwise the driver rests
		if faded and db.mouseOver then
			mouseWait = mouseWait - elapsed
			if mouseWait <= 0 then
				mouseWait = MOUSE_EVERY
				SetGoals(true)
			end
		elseif not moving then
			self:Hide()
		end
	end)
end


--[[ Areas ]]--

local BARS = {"MainActionBar", "MultiBarBottomLeft", "MultiBarBottomRight", "MultiBarRight", "MultiBarLeft",
	"MultiBar5", "MultiBar6", "MultiBar7", "StanceBar", "PetActionBar"}

Fade:Register("player", "FADE_AREA_player", function() return {_G.ForeverUIPlayerFrame} end)
Fade:Register("pet", "FADE_AREA_pet", function() return {_G.ForeverUIPetFrame} end)
Fade:Register("party", "FADE_AREA_party", function() return {_G.ForeverUIPartyHolder} end)
Fade:Register("bars", "FADE_AREA_bars", function()
	local list = {}
	for _, name in ipairs(BARS) do list[#list + 1] = _G[name] end
	return list
end)
Fade:Register("buffs", "FADE_AREA_buffs", function() return {_G.BuffFrame, _G.DebuffFrame} end)
Fade:Register("xp", "FADE_AREA_xp", function() return {_G.ForeverHubExperience, _G.MainStatusTrackingBarContainer} end)


--[[ Events ]]--

F:OnLoad(function()
	F.saved.fade = F.MergeDefaults(type(F.saved.fade) == "table" and F.saved.fade or {}, defaults)
	db = F.saved.fade
end)

local function Start()
	BuildDriver()
	F:RegisterEvent("PLAYER_REGEN_DISABLED", function()
		fighting = true
		wantFaded, faded = false, false
		F:CancelAfter("Fade:delay")
		if db.enabled then Instant(1) end
		driver:Hide()
	end)
	F:RegisterEvent("PLAYER_REGEN_ENABLED", function()
		fighting = false
		Later()
	end)
	for _, event in ipairs({"PLAYER_TARGET_CHANGED", "PLAYER_ENTERING_WORLD", "UNIT_PET"}) do
		F:RegisterEvent(event, Later)
	end
	-- a change of health or power: looked at again now and once it has been quiet for QUIET
	local function Changed()
		lastChange = GetTime()
		Later()
		F:After("Fade:quiet", Later, QUIET + 0.1)
	end
	for _, event in ipairs({"UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_POWER_UPDATE", "UNIT_MAXPOWER"}) do
		F:RegisterUnitEvent(event, Changed, "player")
	end
	for _, event in ipairs({"UNIT_SPELLCAST_START", "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_CHANNEL_START",
		"UNIT_SPELLCAST_CHANNEL_STOP"}) do
		F:RegisterUnitEvent(event, Later, "player")
	end
	fighting = InCombatLockdown()
	Later()
end

F:RegisterEventOnce("PLAYER_LOGIN", function()
	-- (after the parts made their frames at their own PLAYER_LOGIN)
	C_Timer.After(1, function() F.Call(Start) end)
end)

-- /foui hud on or off (Layout/EditMode.lua): shown in full while its boxes are up.
function Fade:SetEditing(on)
	on = on and true or false
	if on == editing then return end
	editing = on
	if driver then Later() end
end


--[[ Options ]]--

S:AddPage({key = "fade", title = L.PAGE_FADE, icon = "Interface\\Icons\\Spell_Shadow_Twilight", group = "interface",
	order = 61, domain = "core", desc = L.FADE_DESC,
	db = function() return F.saved.fade end, defaults = defaults},
	function(P)
		local function Apply() Later() end
		local on = P:Check{"enabled", L.FADE_ENABLED, apply = Apply}
		P:Slider{"alpha", L.FADE_ALPHA, 0, 0.9, 0.05, percent = true, live = true, parent = on, apply = Apply}
		P:Slider{"delay", L.FADE_DELAY, 0, 10, 1, parent = on, apply = Apply}
		P:Check{"mouseOver", L.FADE_MOUSE, half = true, parent = on, apply = Apply}
		P:Check{"whenTarget", L.FADE_TARGET, half = true, parent = on, apply = Apply}
		P:Check{"whenHurt", L.FADE_HURT, half = true, parent = on, apply = Apply}
		P:Check{"whenCasting", L.FADE_CASTING, half = true, parent = on, apply = Apply}
		P:Section(L.SEC_FADE_AREAS)
		for _, area in ipairs(areas) do
			P:Check{"areas." .. area.key, L[area.label], half = true, parent = on, apply = Apply}
		end
	end)
