--[[
	ForeverUI - one fade for the whole HUD

	Out of a fight, with nothing to do, the HUD fades: the same rules for every area (when, how
	far, after how long, back under the mouse), each area only says which frames are its own.
	Alpha only: nothing is hidden, moved or made unclickable, so a faded bar still works.

	Shown in full while any of these holds (the rest of the time it fades to "alpha" after
	"delay" seconds):
	  * in combat (PLAYER_REGEN_DISABLED, which comes just before the lockdown: every area is
	    put back to full at once, then nothing is touched until the fight ends)
	  * a target (whenTarget), a cast (whenCasting)
	  * health or power not full, only in the first HURT_AFTER seconds after a fight (whenHurt):
	    out of a fight they take minutes to refill, and the HUD stayed full all that time. This
	    client hands addons the player's own health and power as secret values (see
	    UnitFrames/Elements.lua): then "not full" is told by their change (they climb back while
	    resting): changed in the last QUIET seconds. Read as "can't tell, so hurt", the HUD
	    never faded at all.
	  * the game's Edit Mode or /foui hud open (Layout/EditMode.lua's HUD:Refresh says so)
	  * the mouse over the area (mouseOver): checked a few times a second (a C_Timer ticker), only
	    while faded
	The fades glide (FADE_TIME) on one driver that only runs while something moves. Each step
	starts from the frame's alpha as it is (read, not remembered): something else may set it in
	between (a unit frame goes back to full when it hides), and a remembered value "already at the
	goal" left a frame stuck. Entering a fight puts every area's frame back to full; a frame of an
	area turned off goes back to full too. /foui fade shows the state, /foui fade log each change.

	F.Fade:Register(key, label, frames [, options])  an area: frames() -> the frames it fades
	    (any missing or nil is skipped; regions too); its switch is db.areas[key] (on unless
	    options.default is false); options.keep() -> true keeps it full while faded (the chat
	    while typing), looked at with the mouse
	Areas known here: the player and pet frames, the party, the action bars (with the totem bar),
	the buffs, the experience and reputation bars (both status bar containers) and the Hub's
	reminders (each only when its frame exists). The chat registers its own (Hub/ChatSkin.lua).
--]]

local _, F = ...
local S = F.Settings
local L = F.L

local Fade = {}
F.Fade = Fade

F.AddStrings({
	PAGE_FADE = "Fade out of combat",
	FADE_DESC = "Out of a fight, with nothing to do, the HUD fades; it comes back in a fight (and a few seconds after it while health or power refill), with a target, while casting, and under the mouse. Alpha only: everything keeps working.",
	FADE_ENABLED = "Fade the HUD out of combat",
	FADE_ALPHA = "Opacity when faded",
	FADE_DELAY = "Seconds before fading",
	FADE_MOUSE = "Back under the mouse",
	FADE_TARGET = "Back with a target",
	FADE_HURT = "Right after a fight, while health or power refill (10 s)",
	FADE_CASTING = "Back while casting",
	SEC_FADE_AREAS = "What fades",
	FADE_AREA_player = "Your frame",
	FADE_AREA_pet = "Pet frame",
	FADE_AREA_party = "Party frames",
	FADE_AREA_bars = "Action bars and totems",
	FADE_AREA_buffs = "Buffs and debuffs",
	FADE_AREA_xp = "Experience and reputation bars",
	FADE_AREA_reminders = "Reminders (missing buffs, pet)",
	FADE_CMD_HELP = "the HUD fade's state now (diagnostic); \"log\" prints each change",
}, {
	PAGE_FADE = "Esmaecer fora de combate",
	FADE_DESC = "Fora de combate, sem nada acontecendo, o HUD fica transparente; volta em combate (e uns segundos depois dele, enquanto vida e mana sobem), com um alvo, conjurando e com o mouse por cima. Só a transparência muda: tudo continua funcionando.",
	FADE_ENABLED = "Esmaecer o HUD fora de combate",
	FADE_ALPHA = "Opacidade quando esmaecido",
	FADE_DELAY = "Segundos antes de esmaecer",
	FADE_MOUSE = "Voltar com o mouse por cima",
	FADE_TARGET = "Voltar com um alvo",
	FADE_HURT = "Logo após o combate, enquanto vida e mana sobem (10 s)",
	FADE_CASTING = "Voltar ao conjurar",
	SEC_FADE_AREAS = "O que esmaece",
	FADE_AREA_player = "Seu quadro",
	FADE_AREA_pet = "Quadro do ajudante",
	FADE_AREA_party = "Quadros do grupo",
	FADE_AREA_bars = "Barras de ação e totens",
	FADE_AREA_buffs = "Bônus e penalidades",
	FADE_AREA_xp = "Barras de experiência e reputação",
	FADE_AREA_reminders = "Lembretes (bônus faltando, ajudante)",
	FADE_CMD_HELP = "estado do esmaecer do HUD agora (diagnóstico); \"log\" mostra cada mudança",
})

local FADE_TIME = 0.3 -- seconds a fade takes
local MOUSE_EVERY = 0.2 -- seconds between mouse checks while faded
local QUIET = 3 -- seconds without a change of (secret) health or power: full
local HURT_AFTER = 10 -- seconds after a fight that health or power not full keep the HUD full

local defaults = {
	enabled = false, alpha = 0.3, delay = 2,
	mouseOver = true, whenTarget = true, whenHurt = true, whenCasting = true,
	areas = {player = true, pet = true, party = true, bars = true, buffs = true, xp = true, reminders = true},
}

local db
local areas = {} -- in order: {key, label, frames}
local current = {} -- frame -> the alpha we last gave it
local goal = {} -- frame -> the alpha it glides to
local touched = setmetatable({}, {__mode = "k"}) -- frames we changed (given back 1 when off)
local lists = {} -- area -> its frames, read once per evaluation (frames() makes a new table each call)
local fighting, editing = false, false
local wantFaded = false -- the rules say fade (the delay may still run)
local faded = false -- faded now (the delay has run)
local lastChange = 0 -- GetTime() of the last change of the player's health or power
local fightEnded = -math.huge -- GetTime() of the last PLAYER_REGEN_ENABLED
local driver -- glides the alphas: shown only while one of them moves
local mouseTicker -- looks at the mouse (and the areas' keep) every MOUSE_EVERY s while faded, else nil
local keeping = false -- an area has its own reason to stay full (keep): looked at while faded
local watching = false -- the player's unit events are registered (from the first time the fade is on)

function Fade:Register(key, label, frames, options)
	options = options or {}
	areas[#areas + 1] = {key = key, label = label, frames = frames, keep = options.keep}
	defaults.areas[key] = options.default ~= false
	if options.keep then keeping = true end
end

-- An area's frames, read once per evaluation (SetGoals and Instant empty lists first); false when
-- it gives none.
local function ListOf(area)
	local list = lists[area]
	if list == nil then
		local ok, made = pcall(area.frames)
		list = ok and type(made) == "table" and made or false
		lists[area] = list
	end
	return list
end

local function EachFrame(func)
	for _, area in ipairs(areas) do
		local list = db.areas[area.key] and ListOf(area)
		if list then
			for _, frame in pairs(list) do
				if F.IsFrame(frame) then func(frame, area) end
			end
		end
	end
end

local function Readable(value)
	return F.ReadableNumber(value)
end

-- Health or power below full, in the first HURT_AFTER seconds after a fight: compared when
-- readable; when secret, still changing (they climb back while resting, and stop once full: no
-- more UNIT_HEALTH / UNIT_POWER_UPDATE).
local function Hurt()
	if GetTime() - fightEnded >= HURT_AFTER then return false end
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

-- why the HUD shows in full now ("combat", "edit", "target", "cast", "hurt"), or nil: it may fade
local function Busy()
	if fighting then return "combat" end
	if editing then return "edit" end
	if db.whenTarget and UnitExists("target") then return "target" end
	if db.whenCasting and (Present(UnitCastingInfo) or Present(UnitChannelInfo)) then return "cast" end
	if db.whenHurt and Hurt() then return "hurt" end
end

-- /foui fade log: each change of state printed (this session only)
local logging = false
local lastLogged
local function Log(state)
	if not logging or state == lastLogged then return end
	lastLogged = state
	F:Print(("fade: %s (%.1f)"):format(state, GetTime()))
end

local function MouseOver(area)
	local list = ListOf(area)
	if not list then return false end
	for _, frame in pairs(list) do
		if F.IsFrame(frame) and frame.IsMouseOver and frame:IsVisible() and frame:IsMouseOver() then return true end
	end
	return false
end

-- A frame's alpha as it is now: read from the frame, since something else may have set it since
-- (a unit frame goes back to full when it hides); what we last gave it when it can't be read.
local function AlphaOf(frame)
	return F.ReadableNumber(frame:GetAlpha()) or current[frame] or 1
end

-- Each frame's goal now: full, or the faded alpha (an area under the mouse stays full). A frame
-- we faded whose area is off now (or gone from its list) goes back to full. Each area's list and
-- mouse are looked at once; the driver is shown only when a frame is away from its goal.
local function SetGoals(faded)
	wipe(goal)
	wipe(lists)
	for _, area in ipairs(areas) do
		local list = db.areas[area.key] and ListOf(area)
		if list then
			local alpha = 1
			if faded and not (db.mouseOver and MouseOver(area)) and not (area.keep and area.keep()) then
				alpha = db.alpha
			end
			for _, frame in pairs(list) do
				if F.IsFrame(frame) then goal[frame] = alpha end
			end
		end
	end
	for frame in pairs(touched) do
		if goal[frame] == nil then goal[frame] = 1 end
	end
	for frame, target in pairs(goal) do
		if math.abs(AlphaOf(frame) - target) > 0.001 then
			driver:Show()
			return
		end
	end
end

-- every frame at alpha at once: the ones we changed, and with all, every area's frame too
local function Instant(alpha, all)
	local function Set(frame)
		frame:SetAlpha(alpha)
		current[frame] = alpha
	end
	for frame in pairs(touched) do Set(frame) end
	if all then
		wipe(lists)
		EachFrame(Set)
	end
	wipe(goal)
end

-- The mouse (and an area's keep) looked at every MOUSE_EVERY s while faded, on a ticker of its
-- own: the driver rests between fades. Started and stopped to match the state (WatchMouse after
-- each change of faded, fighting or the options).
local MouseTick = F:Track("fade:mouse", function()
	if faded and not fighting then F.Call(SetGoals, true) end
end)

local function WatchMouse()
	local want = faded and not fighting and db.enabled and (db.mouseOver or keeping)
	if want and not mouseTicker then
		mouseTicker = C_Timer.NewTicker(MOUSE_EVERY, MouseTick)
	elseif not want and mouseTicker then
		mouseTicker:Cancel()
		mouseTicker = nil
	end
end

local function Evaluate()
	if not db or not driver then return end
	if not db.enabled then
		wantFaded, faded = false, false
		F:CancelAfter("Fade:delay")
		Instant(1)
		wipe(touched)
		driver:Hide()
		WatchMouse()
		return
	end
	if fighting then return end -- (full since PLAYER_REGEN_DISABLED; nothing moves in a fight)
	local reason = Busy()
	local quiet = not reason
	if quiet and not wantFaded then
		-- the delay first: a short pause between pulls doesn't blink the HUD
		wantFaded = true
		Log("quiet, fading in " .. db.delay .. " s")
		F:After("Fade:delay", function()
			if wantFaded and not fighting then
				faded = true
				Log("faded")
				SetGoals(true)
				WatchMouse()
			end
		end, db.delay)
	elseif not quiet then
		wantFaded, faded = false, false
		Log("full: " .. reason)
		F:CancelAfter("Fade:delay")
		SetGoals(false)
		WatchMouse()
	elseif faded then
		SetGoals(true) -- (an area turned on or off, or the alpha changed)
		WatchMouse() -- (or the mouse option)
	end
end

local function Later()
	F:NextFrame("Fade:evaluate", Evaluate)
end

-- The driver: shown by SetGoals only while a frame is away from its goal, it hides itself once
-- every alpha got there (the mouse is looked at by its own ticker, WatchMouse).
local function BuildDriver()
	driver = CreateFrame("Frame")
	driver:Hide()
	driver:SetScript("OnUpdate", function(self, elapsed)
		local moving = false
		local step = elapsed / FADE_TIME
		for frame, target in pairs(goal) do
			local alpha = AlphaOf(frame)
			if math.abs(alpha - target) > 0.001 then
				if alpha < target then alpha = math.min(target, alpha + step) else alpha = math.max(target, alpha - step) end
				frame:SetAlpha(alpha)
				current[frame] = alpha
				touched[frame] = true
				moving = moving or alpha ~= target
			end
		end
		if not moving then self:Hide() end
	end)
end


--[[ Areas ]]--

local BARS = {"MainActionBar", "MultiBarBottomLeft", "MultiBarBottomRight", "MultiBarRight", "MultiBarLeft",
	"MultiBar5", "MultiBar6", "MultiBar7", "StanceBar", "PetActionBar", "MultiCastActionBarFrame"}

Fade:Register("player", "FADE_AREA_player", function() return {_G.ForeverUIPlayerFrame} end)
Fade:Register("pet", "FADE_AREA_pet", function() return {_G.ForeverUIPetFrame} end)
Fade:Register("party", "FADE_AREA_party", function() return {_G.ForeverUIPartyHolder} end)
Fade:Register("bars", "FADE_AREA_bars", function()
	local list = {}
	for _, name in ipairs(BARS) do list[#list + 1] = _G[name] end
	return list
end)
Fade:Register("buffs", "FADE_AREA_buffs", function() return {_G.BuffFrame, _G.DebuffFrame} end)
Fade:Register("xp", "FADE_AREA_xp", function()
	return {_G.ForeverHubExperience, _G.MainStatusTrackingBarContainer, _G.SecondaryStatusTrackingBarContainer}
end)
Fade:Register("reminders", "FADE_AREA_reminders", function() return {_G.ForeverHubReminders} end)


--[[ Events ]]--

F:OnLoad(function()
	F.saved.fade = F.MergeDefaults(type(F.saved.fade) == "table" and F.saved.fade or {}, defaults)
	db = F.saved.fade
end)

-- a change of health or power: looked at again now and once it has been quiet for QUIET (off:
-- nothing to look at; turning the option on looks again through its apply)
local function Changed()
	if not db.enabled then return end
	lastChange = GetTime()
	Later()
	F:After("Fade:quiet", Later, QUIET + 0.1)
end

local function CastChanged()
	if db.enabled then Later() end
end

-- The player's unit events, registered the first time the fade is on (at the start or by the
-- option): off, the default, they would wake the addon about ten times a second for nothing.
-- Turned off later, they stay registered and their handlers return at once.
local function WatchUnits()
	if watching or not (db and db.enabled) then return end
	watching = true
	for _, event in ipairs({"UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_POWER_UPDATE", "UNIT_MAXPOWER"}) do
		F:RegisterUnitEvent(event, Changed, "player")
	end
	for _, event in ipairs({"UNIT_SPELLCAST_START", "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_CHANNEL_START",
		"UNIT_SPELLCAST_CHANNEL_STOP"}) do
		F:RegisterUnitEvent(event, CastChanged, "player")
	end
end

local function Start()
	BuildDriver()
	F:RegisterEvent("PLAYER_REGEN_DISABLED", function()
		fighting = true
		wantFaded, faded = false, false
		F:CancelAfter("Fade:delay")
		if db.enabled then
			Log("full: combat")
			Instant(1, true)
		end
		driver:Hide()
		WatchMouse()
	end)
	F:RegisterEvent("PLAYER_REGEN_ENABLED", function()
		fighting = false
		fightEnded = GetTime()
		Log("combat over")
		Later()
		F:After("Fade:afterFight", Later, HURT_AFTER + 0.1) -- (the hurt rule ends then)
	end)
	for _, event in ipairs({"PLAYER_TARGET_CHANGED", "PLAYER_ENTERING_WORLD", "UNIT_PET"}) do
		F:RegisterEvent(event, Later)
	end
	WatchUnits()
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

-- /foui fade: the state now (why it is full or faded, each area's alpha); /foui fade log: each
-- change printed from now on (again: off). Diagnostic, in plain words.
local function Status()
	if not (db and driver) then
		F:Print("fade: not started")
		return
	end
	local health = F.ReadableNumber(UnitHealth("player")) and "readable" or "secret"
	F:Print(("fade: enabled=%s combat=%s edit=%s wantFaded=%s faded=%s driver=%s mouse=%s units=%s"):format(
		tostring(db.enabled), tostring(fighting), tostring(editing), tostring(wantFaded), tostring(faded),
		tostring(driver:IsShown()), tostring(mouseTicker ~= nil), tostring(watching)))
	F:Print(("fade: busy=%s health=%s lastChange=%.1f s ago fightEnded=%.1f s ago alpha=%.2f delay=%s"):format(
		tostring(Busy() or "no"), health, GetTime() - lastChange, math.min(GetTime() - fightEnded, 9999), db.alpha,
		tostring(db.delay)))
	for _, area in ipairs(areas) do
		local ok, list = pcall(area.frames)
		local parts, unnamed = {}, 0
		if ok and type(list) == "table" then
			for _, frame in pairs(list) do
				if F.IsFrame(frame) then
					local name = frame:GetName()
					if name then
						parts[#parts + 1] = ("%s=%.2f%s"):format(name, AlphaOf(frame),
							goal[frame] and ("->" .. ("%.2f"):format(goal[frame])) or "")
					else
						unnamed = unnamed + 1 -- (our pieces: counted, not listed)
					end
				end
			end
		end
		if unnamed > 0 then parts[#parts + 1] = ("+%d unnamed"):format(unnamed) end
		F:Print(("  %s [%s] %s"):format(area.key, db.areas[area.key] and "on" or "off", table.concat(parts, " ")))
	end
end

F:RegisterCommand("fade", function(rest)
	if type(rest) == "string" and rest:lower():match("^%s*log") then
		logging = not logging
		lastLogged = nil
		F:Print("fade log: " .. (logging and "on" or "off"))
		return
	end
	Status()
end, function() return L.FADE_CMD_HELP end)


--[[ Options ]]--

S:AddPage({key = "fade", title = L.PAGE_FADE, icon = "Interface\\Icons\\Spell_Shadow_Twilight", group = "interface",
	order = 61, domain = "core", desc = L.FADE_DESC,
	db = function() return F.saved.fade end, defaults = defaults},
	function(P)
		local function Apply()
			WatchUnits() -- (turned on: the player's health, power and casts from now on)
			Later()
		end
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
