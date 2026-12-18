--[[
	Glow: lights up the object you are about to use (ore, herbs, quest objects, chests,
	the fishing bobber, corpses with loot...).

	The game's soft targeting picks, at any moment, one object to interact with (the unit
	"softinteract") and can give it a nameplate. The glow rides that nameplate: one light,
	colored by the kind of object (read from its interaction cursor), drawn by the chosen
	effect (Effects.lua) and shaded by its state: out of reach, in reach, or refused for now
	(skill too low...). Above it, the object's name and action icon.

	"Exclusive" mode only lets the game show its nameplate and icon for the objects that
	glow: NPCs, mailboxes and the rest still work with the interact key, unmarked.

	Settings live in ns.db.glow. The game's soft targeting settings are held while the glow
	is on (CVars.lua); the player's own values come back when it is switched off and at
	logout, so turning ForeverUI off leaves nothing behind.

	This file: the target and its nameplate, the light on it, the decision, the driver, the
	settings API, the ignored objects, the interact key and the module. The rest is in the
	other files of the glow (listed in Core.lua).

	Written for ForeverHub from scratch; the addon Lueur (same idea) was only used as a
	reference for the game's behaviour.
--]]

local _, F = ...
local ns = F.Hub
local L = F.L
local FX = ns.GlowFX

local Glow = ns.Glow
local G = Glow.shared
local Ask, Clamp, Fold, Look, Notify = G.Ask, G.Clamp, G.Fold, G.Look, G.Notify
local state, current, fontFiles = G.state, G.current, G.fontFiles
local quests, cache, unnamed, silhouette = G.quests, G.cache, G.unnamed, G.silhouette
local ReadCursor, ClassifyObject, HasLoot, Trained, ReadState = G.ReadCursor, G.ClassifyObject, G.HasLoot, G.Trained,
	G.ReadState
local LearnFromTooltip, LearnContainers, Fishing = G.LearnFromTooltip, G.LearnContainers, G.Fishing
local ApplySilhouette, ReadCVar = G.ApplySilhouette, G.ReadCVar
local SetGate, ApplyCVars, RestoreCVars, ApplyRange, Range = G.SetGate, G.ApplyCVars, G.RestoreCVars, G.ApplyRange,
	G.Range

local SOFT = "softinteract"
-- seconds between checks: while an object glows (its reach can change) or its nameplate is
-- awaited, and otherwise (a new target comes with PLAYER_SOFT_INTERACT_CHANGED anyway)
local POLL_ACTIVE, POLL_IDLE = 0.1, 0.5
local STATE_HOLD, LOCK_HOLD = 0.15, 0.6 -- a state shows once it held this long (no flicker)
local LIMITS = Glow.LIMITS
local LOOK = Glow.LOOK
local DEFAULT_COLORS = ns.defaults.glow.colors

local db
local IsSecret = F.IsSecret

F.AddStrings({
	GLOW_KEY_COMBAT = "key bindings cannot change in combat.",
	GLOW_KEY_REFUSED = "the game refused the key %s.",
	GLOW_IGNORE_NONE = "no object targeted to ignore: walk up to it first.",
	GLOW_IGNORED = "%s will no longer glow.",
	GLOW_UNIGNORED = "%s glows again.",
	GLOW_DEBUG_PREFIX = "glow: ",
	GLOW_DEBUG_OBJECT = "%s → %s (cursor %s, object %s, %s)",
	GLOW_DEBUG_IGNORED = "%s is ignored.",
	GLOW_DEBUG_UNTRAINED = "%s: this character cannot gather it.",
	GLOW_DEBUG_STATE = "glow debug: %s.",
	GLOW_ON = "on",
	GLOW_OFF = "off",
	GLOW_ENABLED = "object glow on.",
	GLOW_DISABLED = "object glow off; the game's settings are back.",
	GLOW_STATUS = "glow: active %s, gate %s, exclusive %s, range %d, direction %d. Settings (yours in brackets):",
	GLOW_STATUS_TRAINED = "Herbalism: %s, Mining: %s",
	GLOW_STATUS_SILHOUETTE = "Silhouette: %s",
	-- /foui commands (the help of each in the command list)
	CMD_GLOW = "Object glow: window · debug · status · ignore · quest · on/off",
}, {
	GLOW_KEY_COMBAT = "as teclas não podem mudar em combate.",
	GLOW_KEY_REFUSED = "o jogo recusou a tecla %s.",
	GLOW_IGNORE_NONE = "nenhum objeto no alvo para ignorar: chegue perto dele antes.",
	GLOW_IGNORED = "%s não vai mais brilhar.",
	GLOW_UNIGNORED = "%s volta a brilhar.",
	GLOW_DEBUG_PREFIX = "brilho: ",
	GLOW_DEBUG_OBJECT = "%s → %s (cursor %s, objeto %s, %s)",
	GLOW_DEBUG_IGNORED = "%s está ignorado.",
	GLOW_DEBUG_UNTRAINED = "%s: este personagem não sabe colher.",
	GLOW_DEBUG_STATE = "diagnóstico do brilho: %s.",
	GLOW_ON = "ligado",
	GLOW_OFF = "desligado",
	GLOW_ENABLED = "brilho dos objetos ligado.",
	GLOW_DISABLED = "brilho dos objetos desligado; os ajustes do jogo voltaram.",
	GLOW_STATUS = "brilho: ativo %s, placa %s, exclusivo %s, alcance %d, direção %d. Ajustes (os seus entre parênteses):",
	GLOW_STATUS_TRAINED = "Herborismo: %s, Mineração: %s",
	GLOW_STATUS_SILHOUETTE = "Silhueta: %s",
	CMD_GLOW = "Brilho dos objetos: janela · debug · status · ignore · quest · on/off",
})

--[[ The target and its nameplate ]]--

local plates = {} -- nameplate unit tokens on screen

local function GetPlate(unit)
	return C_NamePlate and Ask(C_NamePlate.GetNamePlateForUnit, unit)
end

-- true, false, or nil when the game does not say (a world object does not "exist").
local function SoftExists()
	local isUnit, isObject = Ask(UnitExists, SOFT), Ask(UnitIsGameObject, SOFT)
	if isUnit or isObject then return true end
	if isUnit == false and isObject == false then return false end
end

-- The unit to ask, its nameplate (nil until the game shows it), and whether the target
-- is unknown rather than absent.
local function Resolve()
	local exists = SoftExists()
	if exists == false then return end
	local plate = GetPlate(SOFT)
	if plate then
		state.direct = true
		return SOFT, plate
	end
	-- some clients only answer for the "nameplateN" token of the same object; once the
	-- direct way worked, the plate is just not there yet
	if state.direct then
		if exists then return SOFT end
		return nil, nil, true
	end
	-- the target's own plate first; any object's plate only when none answers as the target
	local fallback, fallbackPlate
	for token in pairs(plates) do
		if Ask(UnitIsUnit, token, SOFT) == true then
			plate = GetPlate(token)
			if plate then return token, plate end
		elseif not fallback and Ask(UnitIsGameObject, token) == true then
			fallbackPlate = GetPlate(token)
			if fallbackPlate then fallback = token end
		end
	end
	if fallback then return fallback, fallbackPlate end
	if exists then return SOFT end
	return nil, nil, true
end


--[[ The light on the target ]]--

local glow, label -- the light (G.glow too: the silhouette cuts it) and the name above it
local native, muted -- nameplate frames hidden: the one the light rides, the one of an unlit target in combat

local function SetFrameAlpha(frame, alpha)
	pcall(frame.SetAlpha, frame, alpha)
end

local function UnitFrameOf(plate)
	return plate.UnitFrame
end

-- (a forbidden nameplate errors when read: pcall, without making a closure every check)
local function PlateFrame(plate)
	local ok, frame = pcall(UnitFrameOf, plate)
	if ok and type(frame) == "table" then return frame end
end

local function RestoreNative()
	if native then
		SetFrameAlpha(native, 1)
		native = nil
	end
end

-- Hides what the game draws on the nameplate the light rides: our name replaces it.
local function HideNative(plate)
	local frame = PlateFrame(plate)
	if frame ~= native then RestoreNative() end
	if frame and pcall(frame.SetAlpha, frame, 0) then native = frame end
end

local function Unmute()
	if muted and muted ~= native then SetFrameAlpha(muted, 1) end
	muted = nil
end

-- Nameplates the player shows anyway for this kind of unit are left alone.
local PLATE_CVARS = {enemy = {"nameplateShowEnemies"}, player = {"nameplateShowFriendlyPlayers", "nameplateShowFriends"},
	npc = {"nameplateShowFriendlyNpcs", "nameplateShowFriends"}}

local function PlateOwed(unit)
	if Ask(UnitIsGameObject, unit) == true or Ask(UnitIsDead, unit) == true then return false end
	local hostile = Ask(UnitCanAttack, "player", unit)
	if hostile == nil then return true end
	local kind = hostile and "enemy" or Ask(UnitIsPlayer, unit) == true and "player" or "npc"
	local known = false
	for _, name in ipairs(PLATE_CVARS[kind]) do
		local value = ReadCVar(name)
		if value == "1" then return true end
		known = known or value ~= nil
	end
	return not known
end

-- In combat the gate stays open (settings are locked): the nameplate of a target that
-- does not glow is hidden while it is the target.
local function Mute(plate)
	local frame = PlateFrame(plate)
	if frame ~= muted then Unmute() end
	if frame and frame ~= native and pcall(frame.SetAlpha, frame, 0) then muted = frame end
end



--[[ Attaching ]]--

-- Gives a glow the look of a category (nil: the look of every object) and the color of
-- colorCategory (default: the same).
function Glow:Style(instance, category, instant, colorCategory)
	instance:SetEffect(Look(category, "effect"))
	instance:SetSize(Look(category, "size"))
	instance:SetIntensity(Look(category, "intensity"))
	local r, g, b = self:GetColor(colorCategory or category or "quest")
	instance:SetColor(r, g, b, instant)
end

local function Release(withGhost)
	RestoreNative()
	if not current.anchor then return end
	if withGhost then FX.Ghost(glow) end
	glow:Detach()
	label:Hide()
	current.anchor, current.category, current.pending = nil, nil, nil
	ApplySilhouette()
end

local function Attach(plate, unit, category, stateName)
	if not glow then
		glow = FX.New()
		G.glow = glow
	end
	label = label or Glow.NewLabel()
	local r, g, b = Glow:GetColor(category)
	glow:Setup(Look(category, "effect"), Look(category, "size"), Look(category, "intensity"), r, g, b, stateName)
	glow:Attach(plate, Look(category, "offsetY"), Look(category, "followAlpha"))
	current.anchor, current.unit, current.category, current.state, current.pending = plate, unit, category, stateName, nil
	ApplySilhouette()
end

local function ShowLabel(unit)
	label:Show(current.anchor, unit, current.name, current.category, current.progress, Look(current.category, "followAlpha"))
	label:SetState(current.state, Glow:GetColor(current.category))
end

-- A new state shows once it held a moment (no flicker at the edge of reach).
local function ProposeState(stateName)
	if stateName == current.state then
		current.pending = nil
		return
	end
	local now = GetTime()
	if current.pending ~= stateName then
		current.pending, current.since = stateName, now
	elseif now - current.since >= (stateName == "locked" and LOCK_HOLD or STATE_HOLD) then
		current.pending = nil
		current.state = stateName
		glow:SetState(stateName)
		label:SetState(stateName, Glow:GetColor(current.category))
	end
end

local function Present(plate, unit, name, category, stateName, progress, guid)
	local fresh = current.anchor ~= plate or current.category ~= category or current.guid ~= guid
	if fresh then
		Release(current.anchor ~= nil and current.anchor ~= plate)
		Attach(plate, unit, category, stateName)
	else
		ProposeState(stateName)
	end
	current.guid = guid
	-- the game may give the frame its alpha back: hidden again on every check
	if db.glowOnly then RestoreNative() else HideNative(plate) end
	if fresh or name ~= current.name or progress ~= current.progress then
		current.name, current.progress = name, progress
		ShowLabel(unit)
	end
end


--[[ Deciding ]]--

local lastReport

local function Report(text)
	if not db.debug or text == lastReport then return end
	lastReport = text
	ns:Print(L.GLOW_DEBUG_PREFIX .. text)
end

local function Paused()
	if db.hideInCombat and (state.combat or InCombatLockdown()) then return true end
	return db.hideInInstance and state.instance
end

-- The target is not lit: the gate closes. When it cannot (combat), the nameplate the game
-- shows is returned so it can be hidden.
local function Shut(unit, plate)
	SetGate(false)
	if plate and db.exclusive and state.gate ~= false and not PlateOwed(unit) then return plate end
end

local function CategoryName(category)
	return L["GLOW_CAT_" .. (category or "none"):upper()] or tostring(category)
end

-- What the interaction target is and whether it glows. Returns a nameplate to hide.
local function Decide()
	if not state.active or state.leaving then
		Release()
		return
	end
	if Paused() then
		Release()
		local unit, plate = Resolve()
		if unit then return Shut(unit, plate) end
		SetGate(false)
		return
	end
	local unit, plate, unknown = Resolve()
	if not unit then
		SetGate(unknown == true) -- not knowing, let the game show its target
		Release(true)
		current.guid = nil
		return
	end
	local category, unable, progress, guid, why, name
	if Ask(UnitIsGameObject, unit) == true then
		local hasCursor, cursorCategory, greyed, cursor = ReadCursor(unit)
		local entry = ClassifyObject(unit, cursorCategory, hasCursor)
		name, guid = entry.name, entry.guid
		if entry.ignored then
			if db.debug then Report(L.GLOW_DEBUG_IGNORED:format(tostring(name))) end
			Release(true)
			return Shut(unit, plate)
		end
		category, unable, progress, why = entry.category, greyed, entry.progress, entry.why
		if db.debug then
			Report(L.GLOW_DEBUG_OBJECT:format(tostring(name), CategoryName(category), tostring(cursor), tostring(entry.id),
				tostring(why)))
		end
	elseif HasLoot(unit) then
		category, guid, name = "loot", Ask(UnitGUID, unit), Ask(UnitName, unit)
	else
		Release(true)
		return Shut(unit, plate)
	end
	if not category or not db.categories[category] then
		Release(true)
		return Shut(unit, plate)
	end
	if db.hideUntrained and Trained(category) == false then
		if db.debug then Report(L.GLOW_DEBUG_UNTRAINED:format(tostring(name))) end
		Release(true)
		return Shut(unit, plate)
	end
	local stateName = ReadState(unit, unable)
	if stateName == "locked" and db.hideLocked then
		-- the lit object just refused: held like any change of state, since at the edge of
		-- reach it flips between refused and far
		local lit = current.anchor ~= nil and current.guid == guid and current.state ~= "locked"
		if lit then
			local now = GetTime()
			if current.pending ~= "locked" then current.pending, current.since = "locked", now end
			if now - current.since < LOCK_HOLD then
				SetGate(true)
				return
			end
		end
		Release(true)
		return Shut(unit, plate)
	end
	SetGate(true)
	if not plate then
		Release() -- the nameplate comes a moment after the gate opens
		state.awaiting = true
		return
	end
	Present(plate, unit, name, category, stateName, progress, guid)
end

--[[ Driver ]]--

-- The checks run only while there is something to follow: a lit object (its reach changes),
-- a nameplate awaited, or an interaction target. With none, the driver sleeps until
-- PLAYER_SOFT_INTERACT_CHANGED (a new target) or anything else that calls Evaluate.
local driver = CreateFrame("Frame")
driver:Hide()
driver.wait = 0

local function Watching()
	if current.anchor or state.awaiting then return true end
	-- an object targeted but not lit (refused, untrained, not yet a quest object...) is still
	-- followed: stepping away or the quest log can change it without a new target
	return SoftExists() ~= false -- (unknown: keep checking)
end

local function Evaluate()
	if not db then return end
	state.awaiting = false
	local plate = Decide()
	if plate then Mute(plate) else Unmute() end
	if state.active and not driver:IsShown() and Watching() then
		driver.wait = POLL_ACTIVE
		driver:Show()
	end
end
G.Evaluate = Evaluate -- (CVars.lua: after the settings are held)

local TrackedEvaluate = ns:Track("glow:check", function() Evaluate() end) -- /foui mem
driver:SetScript("OnUpdate", function(self, elapsed)
	self.wait = self.wait - elapsed
	if self.wait > 0 then return end
	TrackedEvaluate()
	if not Watching() then
		self:Hide()
		return
	end
	self.wait = (current.anchor or state.awaiting) and POLL_ACTIVE or POLL_IDLE
end)

-- The events only the lit target needs (nameplates, the interaction target, the quest log,
-- tooltips, loot): listened to while the glow is on (Glow:OnLogin fills the list). Off, nothing
-- of them is kept, so turning it on reads the nameplates on screen again and classifies anew.
local onlyActive -- event -> handler
local listening = false

local function ReadPlates()
	wipe(plates)
	for _, plate in ipairs(C_NamePlate and Ask(C_NamePlate.GetNamePlates) or {}) do
		local unit = plate.unitToken or plate.namePlateUnitToken
		if type(unit) == "string" and not IsSecret(unit) then plates[unit] = true end
	end
end

local function Listen(on)
	on = on and true or false
	if not onlyActive or on == listening then return end
	listening = on
	for event, func in pairs(onlyActive) do
		if on then ns:RegisterEvent(event, func) else ns:UnregisterEvent(event, func) end
	end
	if on then
		ReadPlates() -- (also the ones already on the screen after a /reload)
		quests.dirty = true
		wipe(cache)
		wipe(unnamed)
	else
		wipe(plates)
	end
end

local function SetActive(value)
	value = value and true or false
	if value == state.active then return end
	state.active = value
	driver:SetShown(value)
	if value then
		ApplyCVars()
	else
		Release()
		Unmute()
		RestoreCVars()
	end
end

-- Settings that need more than the next check.
local APPLY = {}

local function Restyle()
	if current.anchor then
		Glow:Style(glow, current.category)
		glow:Move(current.anchor, Look(current.category, "offsetY"), Look(current.category, "followAlpha"))
		ShowLabel(current.unit)
		ApplySilhouette()
	end
end

for key in pairs(LOOK) do APPLY[key] = Restyle end
APPLY.glowOnly = function()
	if current.anchor then
		if db.glowOnly then RestoreNative() else HideNative(current.anchor) end
		ShowLabel(current.unit)
	end
end
APPLY.range = function() if state.active then ApplyCVars() end end
APPLY.arc = APPLY.range
APPLY.exclusive = function()
	state.gate = nil
	Evaluate()
end
APPLY.hideLocked = Evaluate
APPLY.hideUntrained = Evaluate
APPLY.hideInCombat = Evaluate
APPLY.hideInInstance = Evaluate
APPLY.enabled = function() Glow:Refresh() end
APPLY.bodyScale = function() end
APPLY.bodyShift = APPLY.bodyScale
APPLY.debug = function() lastReport = nil end

-- Changes a setting (clamped if numeric). A look setting changes for one category, which
-- then has its own value, or for every object (categories lose their own value of it).
function Glow:Set(key, value, category)
	local limits = LIMITS[key]
	if limits and type(value) == "number" then value = Clamp(math.floor(value + 0.5), limits[1], limits[2]) end
	if LOOK[key] and category then
		local own = db.own[category] or {}
		if value == db[key] then own[key] = nil else own[key] = value end
		db.own[category] = next(own) and own or nil
	else
		db[key] = value
		if LOOK[key] then
			for name, own in pairs(db.own) do
				own[key] = nil
				if not next(own) then db.own[name] = nil end
			end
		end
	end
	if APPLY[key] then APPLY[key]() end
	Notify()
end

function Glow:ClearOwn(category)
	db.own[category] = nil
	Restyle()
	Notify()
end

function Glow:SetCategoryShown(category, shown)
	db.categories[category] = shown and true or false
	Evaluate()
	Notify()
end

-- Without a color, the category gets its original one back.
function Glow:SetColor(category, r, g, b)
	local color, default = db.colors[category], DEFAULT_COLORS[category]
	color[1], color[2], color[3] = Clamp(r or default[1], 0, 1), Clamp(g or default[2], 0, 1), Clamp(b or default[3], 0, 1)
	if current.anchor and current.category == category then
		glow:SetColor(color[1], color[2], color[3])
		label:SetState(current.state, color[1], color[2], color[3])
	end
	Notify()
end

-- Back to the original settings. What was learned (quest objects, chests) and the ignored
-- objects stay.
local KEPT = {enabled = true, migrated = true, migratedMarker = true, ignored = true, containers = true, questObjects = true,
	window = true}

function Glow:Reset()
	for key, value in pairs(ns.defaults.glow) do
		if not KEPT[key] then
			if type(value) == "table" then
				db[key] = CopyTable(value)
			else
				db[key] = value
			end
		end
	end
	silhouette.show = nil
	lastReport = nil
	Release()
	ApplySilhouette() -- (Release does it only when something was lit)
	if state.active then ApplyCVars() end
	Notify()
end


--[[ Ignored objects ]]--

-- Name of the world object targeted now, lit or not.
function Glow:TargetName()
	local unit = Resolve()
	if unit and Ask(UnitIsGameObject, unit) == true then
		local name = Ask(UnitName, unit)
		if type(name) == "string" and name ~= "" then return name end
	end
end

-- Ignores an object by name (all objects of that name), or stops ignoring it. Returns
-- whether it is ignored now.
function Glow:ToggleIgnored(name)
	local key = Fold(name)
	if key == "" then return end
	db.ignored[key] = not db.ignored[key] and name or nil
	wipe(cache)
	wipe(unnamed)
	lastReport = nil
	Evaluate()
	Notify()
	return db.ignored[key] ~= nil
end

function Glow:IgnoreTarget()
	local name = self:TargetName()
	if not name then
		ns:Print(L.GLOW_IGNORE_NONE)
		return
	end
	ns:Print((self:ToggleIgnored(name) and L.GLOW_IGNORED or L.GLOW_UNIGNORED):format(name))
end

function Glow:IgnoredNames()
	local names = {}
	for _, name in pairs(db.ignored) do names[#names + 1] = name end
	table.sort(names)
	return names
end

function Glow:ClearIgnored()
	wipe(db.ignored)
	wipe(cache)
	wipe(unnamed)
	Evaluate()
	Notify()
end


--[[ Interact key ]]--

-- Using the targeted object is a protected action: only a key binding of the game can do
-- it. The glow window gives access to the game's own "Interact with target" binding.
local INTERACT = "INTERACTTARGET"

local function BindingContext()
	return C_KeyBindings and C_KeyBindings.GetBindingContextForAction and Ask(C_KeyBindings.GetBindingContextForAction, INTERACT)
end

function Glow:GetInteractKey()
	return (GetBindingKey(INTERACT, nil, BindingContext()))
end

-- The binding a key already serves, other than interacting.
function Glow:KeyOwner(key)
	local action = GetBindingAction(key, nil, BindingContext())
	if type(action) ~= "string" or action == "" or action == INTERACT then return end
	return _G["BINDING_NAME_" .. action] or action
end

-- Gives the key to "Interact with target" (nil removes it). Returns false and why.
function Glow:SetInteractKey(key)
	if InCombatLockdown() then return false, L.GLOW_KEY_COMBAT end
	local context = BindingContext()
	local first, second = GetBindingKey(INTERACT, nil, context)
	-- (already one of its keys: unbinding both and binding it again lost the other one)
	if key ~= nil and (key == first or key == second) then return true end
	if first then SetBinding(first, nil, context) end
	if second then SetBinding(second, nil, context) end
	local bound = key == nil or SetBinding(key, INTERACT, context)
	if not bound and first then SetBinding(first, INTERACT, context) end
	if second and key ~= nil and second ~= key then SetBinding(second, INTERACT, context) end
	local save = SaveBindings or AttemptToSaveBindings
	if save and GetCurrentBindingSet then pcall(save, GetCurrentBindingSet()) end
	Notify()
	if not bound then return false, L.GLOW_KEY_REFUSED:format(key) end
	return true
end


--[[ Module ]]--

function Glow:Refresh()
	local active = ns:IsModuleActive("sparkles") and db.enabled
	Listen(active) -- (first: SetActive's first check reads the nameplates and the quest log)
	SetActive(active)
	Notify()
end

function Glow:Status()
	ns:Print(L.GLOW_STATUS:format(tostring(state.active), tostring(state.gate), tostring(db.exclusive), Range(), db.arc))
	for _, name in ipairs(G.MANAGED) do
		local mine, held = ns.CVars:PlayerValue(name)
		print(("  %s = %s  |cff888888(%s)|r"):format(name, tostring(ReadCVar(name)), tostring(held and mine or nil)))
	end
	print("  " .. L.GLOW_STATUS_TRAINED:format(tostring(Trained("herb")), tostring(Trained("ore"))))
	print("  " .. L.GLOW_STATUS_SILHOUETTE:format(tostring(silhouette.failed or Look(nil, "silhouette"))))
end

-- Migrates the settings of the old sparkles (glints on ore, herbs and corpses).
local function Migrate()
	local old = ns.db.sparkles
	if db.migrated then return end
	db.migrated = true
	if type(old.saved) == "table" and not db.savedCVars then
		db.savedCVars = old.saved -- the player's own values, still to be given back
	end
	old.saved = nil
	if old.ore == false then db.categories.ore = false end
	if old.herbs == false then db.categories.herb = false end
	if old.corpses == false then db.categories.loot = false end
	if old.questObjects == false then db.categories.quest = false end
	old.ore, old.herbs, old.corpses, old.questObjects, old.interactIcons = nil, nil, nil, nil, nil
end

-- Once: the old default look (the "aura" effect, the old colors) becomes the new one. Colors
-- the player picked stay.
local OLD_COLORS = {
	ore = {1, 0.6, 0.18}, herb = {0.4, 1, 0.42}, quest = {1, 0.84, 0.15}, chest = {0.45, 0.78, 1},
	bobber = {1, 0.45, 0.4}, loot = {0.85, 0.55, 1}, other = {0.9, 0.9, 0.94},
}

local function MigrateMarker()
	if db.migratedMarker then return end
	db.migratedMarker = true
	if db.effect == "aura" then db.effect = "marker" end
	for _, own in pairs(db.own) do
		if type(own) == "table" and own.effect == "aura" then own.effect = "marker" end
	end
	for category, old in pairs(OLD_COLORS) do
		local color = db.colors[category]
		if type(color) == "table" and math.abs((color[1] or -1) - old[1]) + math.abs((color[2] or -1) - old[2])
			+ math.abs((color[3] or -1) - old[3]) < 0.003 then
			local new = DEFAULT_COLORS[category]
			color[1], color[2], color[3] = new[1], new[2], new[3]
		end
	end
end

-- Removes what makes no sense any more (a category or effect from a newer version...).
local function Validate()
	for category, own in pairs(db.own) do
		if not DEFAULT_COLORS[category] or type(own) ~= "table" then
			db.own[category] = nil
		else
			for key, value in pairs(own) do
				local limits = LIMITS[key]
				if not LOOK[key] or type(value) ~= type(ns.defaults.glow[key]) or (key == "effect" and not FX.EFFECTS[value]) then
					own[key] = nil
				elseif limits then
					own[key] = Clamp(value, limits[1], limits[2])
				end
			end
			if not next(own) then db.own[category] = nil end
		end
	end
	if not FX.EFFECTS[db.effect] then db.effect = "marker" end
	if not fontFiles[db.font] then db.font = "game" end
	for key, limits in pairs(LIMITS) do
		if type(db[key]) ~= "number" then db[key] = ns.defaults.glow[key] end
		db[key] = Clamp(db[key], limits[1], limits[2])
	end
end

function Glow:OnInitialize()
	db = ns.db.glow
	G.OpenData(db)
	Migrate()
	G.AdoptSaved() -- (after Migrate: the old sparkles' saved values are among them)
	MigrateMarker()
	Validate()
	G.PrepareCursors()
end

local function Command(rest)
	local word = (rest or ""):lower()
	if word == "debug" then
		Glow:Set("debug", not db.debug)
		ns:Print(L.GLOW_DEBUG_STATE:format(db.debug and L.GLOW_ON or L.GLOW_OFF))
	elseif word == "status" then
		Glow:Status()
	elseif word == "ignore" then
		Glow:IgnoreTarget()
	elseif word == "quest" then
		ns.QuestGlow:Debug()
	elseif word == "on" or word == "off" then
		Glow:Set("enabled", word == "on")
		ns:Print(word == "on" and L.GLOW_ENABLED or L.GLOW_DISABLED)
	elseif ns.GlowWindow then
		ns.GlowWindow:Toggle()
	end
end

function Glow:OnLogin()
	state.instance = Ask(IsInInstance) == true
	local events = {
		PLAYER_ENTERING_WORLD = function()
			state.instance = Ask(IsInInstance) == true
			if state.active then ApplyCVars() end
		end,
		ZONE_CHANGED_NEW_AREA = function()
			state.instance = Ask(IsInInstance) == true
		end,
		-- the camera's field of view, read by the silhouette
		CVAR_UPDATE = function(_, name)
			-- (a change of the player's to one of the glow's settings: CVars:Hold keeps it as theirs
			-- and writes the glow's again)
			if name == "cameraFov" or name == "CAMERA_FOV" then silhouette.fov = nil end
		end,
		-- account settings may arrive after login and overwrite these
		VARIABLES_LOADED = function()
			if state.active then ApplyCVars() end
		end,
		-- (the settings come back by themselves: CVars:Hold gives back everything at the logout)
		PLAYER_LOGOUT = function()
			Release()
			Unmute()
			state.leaving = true
		end,
		-- settings lock in combat: the gate opens just before, so the light still shows
		PLAYER_REGEN_DISABLED = function()
			state.combat = true
			if state.active then
				SetGate(not (db.hideInCombat or (db.hideInInstance and state.instance)))
			end
		end,
		PLAYER_REGEN_ENABLED = function()
			state.combat = false
			local pending = state.pending
			state.pending = nil
			if pending == "apply" and state.active then ApplyCVars() elseif pending == "restore" then RestoreCVars() end
			Evaluate()
		end,
	}
	for event, func in pairs(events) do
		ns:RegisterEvent(event, func)
	end
	-- the rest only while the glow is on (Listen, from Glow:Refresh)
	onlyActive = {
		-- only a nameplate we wait for matters (the lit object's, or an unlit target's in combat)
		NAME_PLATE_UNIT_ADDED = function(_, unit)
			plates[unit] = true
			if not state.active then return end
			-- in combat only the target's own plate matters (raids bring dozens of others)
			if state.awaiting or (state.combat and (Ask(UnitIsUnit, unit, SOFT) == true
				or Ask(UnitIsGameObject, unit) == true)) then
				Evaluate()
			end
		end,
		NAME_PLATE_UNIT_REMOVED = function(_, unit)
			plates[unit] = nil
			if current.anchor and GetPlate(unit) == current.anchor then Release(true) end
		end,
		PLAYER_SOFT_INTERACT_CHANGED = function()
			wipe(unnamed) -- (a new target: kept by name only for the one before)
			if state.active then
				Evaluate()
				driver.wait = POLL_ACTIVE -- (just checked: not again on the next frame)
			end
		end,
		QUEST_LOG_UPDATE = function()
			quests.dirty = true
			wipe(cache)
			wipe(unnamed)
			-- the target may have just become a quest object (once a frame: the event comes in bursts)
			if state.active then ns:Defer("glow-quests", Evaluate) end
		end,
		WORLD_CURSOR_TOOLTIP_UPDATE = function()
			if state.active and LearnFromTooltip() then
				wipe(cache)
				wipe(unnamed)
				Evaluate()
			end
		end,
		LOOT_OPENED = function()
			if state.active then LearnContainers(current.category) end
		end,
	}
	-- the bobber often lands past 15 yards: while the line is out the game searches farther
	local function Line(_, unit)
		if unit ~= "player" then return end
		local out = state.active and db.categories.bobber and Fishing() or false
		if out == state.line then return end
		state.line = out
		ApplyRange()
		wipe(cache)
		wipe(unnamed)
	end
	-- the player's channels only (registered for all units they would come for everyone around)
	local channels = CreateFrame("Frame")
	for _, event in ipairs({"UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_CHANNEL_STOP"}) do
		pcall(channels.RegisterUnitEvent, channels, event, "player")
	end
	channels:SetScript("OnEvent", function(_, event, unit) Line(event, unit) end)
	ns:RegisterCommand("glow", Command, L.CMD_GLOW)
	self:Refresh() -- (on: the nameplates already on the screen are read, Listen)
end
