--[[
	ForeverUI - Meter: our own damage meter, optional (off by default), in place of the game's
	(the idea: docs/ANALISE-DAYLIGHTUI.md 3; nothing of DaylightUI's is used).

	Files:
	  Core.lua      this one: the domain, its strings and saved data, the game's meter data read
	                (C_DamageMeter), its events, hiding the game's meter, the command
	  Window.lua    the panel on the HUD: the header (mode, session, time), the bars, the tooltip
	  Settings.lua  the options page (Interface > Damage meter)

	The data is the game's own (C_DamageMeter, the same Blizzard_DamageMeter reads):
	  GetCombatSessionFromType(sessionType, type) / GetCombatSessionFromID(sessionID, type): the
	    session's sources (units) already in the game's order (the game's window numbers them as
	    they come and never sorts), with the session's maxAmount and totalAmount
	  GetCombatSessionSourceFromType / FromID: one source's spells (our tooltip)
	  GetAvailableCombatSessions (the past fights), GetSessionDurationSeconds,
	  ResetAllCombatSessions, IsDamageMeterAvailable
	  events DAMAGE_METER_COMBAT_SESSION_UPDATED (type, sessionID),
	  DAMAGE_METER_CURRENT_SESSION_UPDATED, DAMAGE_METER_RESET

	Secrets (temp/jogo/.../damagemeterdocumentation.lua): the session functions are
	SecretWhenInCombat. Per source, classFilename, isLocalPlayer and deathRecapID are
	NeverSecret; the name and the GUID ConditionalSecret; the amounts secret in combat; the spec
	icon always secret. So in combat the panel still shows every row in the game's order: the
	name and the amounts go straight to SetText / SetFormattedText (through
	AbbreviateLargeNumbers, which takes secrets from addon code: localizationdocumentation.lua),
	the bar's value to SetMinMaxValues / SetValue (both take secrets), the colour comes from the
	class, the player from isLocalPlayer. Nothing secret is compared or computed here: the share
	in % and the spells (the source's GUID is an argument that must not be secret from addon
	code: SecretArguments "AllowedWhenUntainted") wait for the end of the fight. A session table
	the game made unreadable (canaccesstable) shows a line instead, until the fight ends.

	The game's meter: hidden by its own switch, the console variable damageMeterEnabled (the
	game's Options checkbox; Blizzard_DamageMeter's ShouldBeShown reads it), set to 0 while ours
	is on (option hideGame) and put back as the player had it when ours goes off. Out of combat
	only. Blizzard/DamageMeter.lua (the skin of the game's meter) needs nothing for this.

	Performance: off, nothing is registered. On, the session events are filtered by the mode and
	the session shown and redrawn at most every Window.lua's REFRESH seconds; a one-second
	ticker runs only in combat while the panel shows (the fight's time).
--]]

local _, F = ...
local ns = F:NewDomain("Meter", {defer = "timer"})
ns.L = F.L
local L = ns.L

local type, pcall = type, pcall
local ReadableNumber, ReadableText, Readable, IsSecret = F.ReadableNumber, F.ReadableText, F.Readable, F.IsSecret

F.AddStrings({
	MTR_CMD = "your damage meter: /foui meter turns it on or off, /foui meter reset clears the fights, /foui meter place puts it back in its place",
	MTR_TITLE = "Damage meter",
	MTR_PAGE = "Damage meter",
	MTR_C_DAMAGE = "Damage",
	MTR_C_HEALING = "Healing",
	MTR_C_ACTIONS = "Actions",
	MTR_M_DAMAGE = "Damage done",
	MTR_M_DPS = "Damage per second",
	MTR_M_HEALING = "Healing done",
	MTR_M_HPS = "Healing per second",
	MTR_M_ABSORBS = "Absorbs",
	MTR_M_INTERRUPTS = "Interrupts",
	MTR_M_DISPELS = "Dispels",
	MTR_M_TAKEN = "Damage taken",
	MTR_M_AVOIDABLE = "Avoidable damage taken",
	MTR_M_DEATHS = "Deaths",
	MTR_M_ENEMY = "Damage to enemies",
	MTR_S_CURRENT = "Current",
	MTR_S_OVERALL = "Overall",
	MTR_S_CURRENT_LONG = "Current fight",
	MTR_S_OVERALL_LONG = "Overall",
	MTR_S_FIGHT = "Fight %d",
	MTR_SESSIONS = "Fights",
	MTR_MODES = "What to show",
	MTR_RESET = "Clear every fight",
	MTR_RESET_ASK = "Clear every fight of the damage meter (the game's too)?",
	MTR_OPTIONS = "Options",
	MTR_SESSION_TIP = "Which fight: the current one, all together, or one of the last ones. Clear every fight is here too.",
	MTR_MODE_TIP = "Click: what the meter shows (damage, healing, per second, interrupts, deaths...).",
	MTR_EMPTY = "Nothing in this fight yet.",
	MTR_HIDDEN = "In this fight the game hides this list from addons: it comes back when the fight ends.",
	MTR_UNAVAILABLE = "The game's damage meter is not available now.",
	MTR_NO_API = "This client has no damage meter data (C_DamageMeter).",
	MTR_NO_DATA_HINT = "If it stays empty after a fight, turn \"Hide the game's meter\" off in the options (and hide the game's in Edit Mode instead).",
	MTR_UNKNOWN = "Unknown",
	MTR_TIP_TOTAL = "Total",
	MTR_TIP_PER_SECOND = "Per second",
	MTR_TIP_SHARE = "Share",
	MTR_TIP_SPELLS = "Spells",
	MTR_TIP_MORE = "... and %d more",
	MTR_TIP_COMBAT = "The share and the spells show after the fight (the game hides them from addons during it).",
	MTR_TIP_DEATH = "Died at %s of the fight.",
	MTR_TIP_DEATH_CLICK = "Click: the death's recap.",
	MTR_TIP_HINT = "Right-click: what to show. Wheel: scroll.",
	MTR_TURNED_ON = "Damage meter on.",
	MTR_TURNED_OFF = "Damage meter off: the game's is back.",
	MTR_SET_DESC = "ForeverUI's own damage meter, in place of the game's: damage, healing, per second, interrupts, dispels, deaths, damage taken, by fight or overall, bars in the class colours, your own row marked, the spells of each one in the tooltip after the fight. It reads the game's own meter data.",
	MTR_SET_ENABLED = "ForeverUI's damage meter",
	MTR_SET_ENABLED_TIP = "Shows our meter on the HUD (moved and sized in Edit Mode or by its header and corner). Off: the game's meter, dressed by its skin if that is on.",
	MTR_SET_HIDE_GAME = "Hide the game's meter",
	MTR_SET_HIDE_GAME_TIP = "While ours is on, turns the game's meter off by its own switch (the damageMeterEnabled console variable), and back on as it was when ours goes off. Changed out of combat.",
	MTR_SET_SEC_LOOK = "Look",
	MTR_SET_VISIBILITY = "Show",
	MTR_V_ALWAYS = "Always",
	MTR_V_GROUP = "In a group",
	MTR_V_COMBAT = "In combat (and a moment after)",
	MTR_SET_MODE = "What to show",
	MTR_SET_SESSION = "Fight",
	MTR_SET_BAR = "Bar height",
	MTR_SET_ALPHA = "Background opacity",
	MTR_SET_ALPHA_TIP = "How solid the meter's background and rim are. The bars and texts stay solid.",
	MTR_SET_ICONS = "Class icons",
	MTR_SET_LOCKED = "Lock in place",
	MTR_SET_LOCKED_TIP = "The header no longer drags it and the corner no longer sizes it (Edit Mode still moves it).",
	MTR_SET_RESET_POS = "Put the meter back in its place and size",
	MTR_SET_NOTE = "In combat the game hides the numbers from addons: the meter shows them as the game gives them (names, amounts, bars and order still show), and the share and the spells of each one come after the fight.",
}, {
	MTR_CMD = "o seu medidor de dano: /foui meter liga ou desliga, /foui meter reset zera as lutas, /foui meter place volta ao lugar",
	MTR_TITLE = "Medidor de dano",
	MTR_PAGE = "Medidor de dano",
	MTR_C_DAMAGE = "Dano",
	MTR_C_HEALING = "Cura",
	MTR_C_ACTIONS = "Ações",
	MTR_M_DAMAGE = "Dano causado",
	MTR_M_DPS = "Dano por segundo",
	MTR_M_HEALING = "Cura realizada",
	MTR_M_HPS = "Cura por segundo",
	MTR_M_ABSORBS = "Absorções",
	MTR_M_INTERRUPTS = "Interrupções",
	MTR_M_DISPELS = "Dissipações",
	MTR_M_TAKEN = "Dano sofrido",
	MTR_M_AVOIDABLE = "Dano evitável sofrido",
	MTR_M_DEATHS = "Mortes",
	MTR_M_ENEMY = "Dano nos inimigos",
	MTR_S_CURRENT = "Atual",
	MTR_S_OVERALL = "Geral",
	MTR_S_CURRENT_LONG = "Luta atual",
	MTR_S_OVERALL_LONG = "Geral",
	MTR_S_FIGHT = "Luta %d",
	MTR_SESSIONS = "Lutas",
	MTR_MODES = "O que mostrar",
	MTR_RESET = "Zerar todas as lutas",
	MTR_RESET_ASK = "Zerar todas as lutas do medidor de dano (as do jogo também)?",
	MTR_OPTIONS = "Opções",
	MTR_SESSION_TIP = "Qual luta: a atual, todas juntas ou uma das últimas. Zerar todas as lutas também fica aqui.",
	MTR_MODE_TIP = "Clique: o que o medidor mostra (dano, cura, por segundo, interrupções, mortes...).",
	MTR_EMPTY = "Nada nesta luta ainda.",
	MTR_HIDDEN = "Nesta luta o jogo esconde esta lista dos addons: ela volta quando a luta acabar.",
	MTR_UNAVAILABLE = "O medidor de dano do jogo não está disponível agora.",
	MTR_NO_API = "Este cliente não tem os dados do medidor de dano (C_DamageMeter).",
	MTR_NO_DATA_HINT = "Se continuar vazio depois de uma luta, desligue \"Esconder o medidor do jogo\" nas opções (e esconda o do jogo pelo Modo de Edição).",
	MTR_UNKNOWN = "Desconhecido",
	MTR_TIP_TOTAL = "Total",
	MTR_TIP_PER_SECOND = "Por segundo",
	MTR_TIP_SHARE = "Parte",
	MTR_TIP_SPELLS = "Magias",
	MTR_TIP_MORE = "... e mais %d",
	MTR_TIP_COMBAT = "A parte e as magias aparecem depois da luta (o jogo as esconde dos addons durante ela).",
	MTR_TIP_DEATH = "Morreu aos %s da luta.",
	MTR_TIP_DEATH_CLICK = "Clique: o resumo da morte.",
	MTR_TIP_HINT = "Botão direito: o que mostrar. Roda do mouse: rolar.",
	MTR_TURNED_ON = "Medidor de dano ligado.",
	MTR_TURNED_OFF = "Medidor de dano desligado: o do jogo voltou.",
	MTR_SET_DESC = "O medidor de dano próprio do ForeverUI, no lugar do do jogo: dano, cura, por segundo, interrupções, dissipações, mortes, dano sofrido, por luta ou geral, barras na cor da classe, a sua linha marcada, as magias de cada um na dica depois da luta. Ele lê os dados do próprio medidor do jogo.",
	MTR_SET_ENABLED = "Medidor de dano do ForeverUI",
	MTR_SET_ENABLED_TIP = "Mostra o nosso medidor no HUD (movido e redimensionado no Modo de Edição ou pelo cabeçalho e pelo canto). Desligado: o medidor do jogo, com a skin dele se ela estiver ligada.",
	MTR_SET_HIDE_GAME = "Esconder o medidor do jogo",
	MTR_SET_HIDE_GAME_TIP = "Enquanto o nosso está ligado, desliga o medidor do jogo pela chave do próprio jogo (a variável damageMeterEnabled), e volta como estava quando o nosso desliga. Muda fora de combate.",
	MTR_SET_SEC_LOOK = "Aparência",
	MTR_SET_VISIBILITY = "Mostrar",
	MTR_V_ALWAYS = "Sempre",
	MTR_V_GROUP = "Em grupo",
	MTR_V_COMBAT = "Em combate (e um pouco depois)",
	MTR_SET_MODE = "O que mostrar",
	MTR_SET_SESSION = "Luta",
	MTR_SET_BAR = "Altura das barras",
	MTR_SET_ALPHA = "Opacidade do fundo",
	MTR_SET_ALPHA_TIP = "Quão sólidos são o fundo e o filete do medidor. As barras e os textos continuam sólidos.",
	MTR_SET_ICONS = "Ícones de classe",
	MTR_SET_LOCKED = "Travar no lugar",
	MTR_SET_LOCKED_TIP = "O cabeçalho não arrasta mais e o canto não redimensiona (o Modo de Edição ainda move).",
	MTR_SET_RESET_POS = "Voltar o medidor ao lugar e tamanho iniciais",
	MTR_SET_NOTE = "Em combate o jogo esconde os números dos addons: o medidor os mostra como o jogo dá (nomes, valores, barras e ordem continuam aparecendo), e a parte e as magias de cada um vêm depois da luta.",
})


--[[ The game's kinds (Enum values; the numbers of damagemeterconstantsdocumentation.lua when missing) ]]--

local TYPE = (Enum and Enum.DamageMeterType) or {DamageDone = 0, Dps = 1, HealingDone = 2, Hps = 3, Absorbs = 4,
	Interrupts = 5, Dispels = 6, DamageTaken = 7, AvoidableDamageTaken = 8, Deaths = 9, EnemyDamageTaken = 10}
local SESSION = (Enum and Enum.DamageMeterSessionType) or {Overall = 0, Current = 1, Expired = 2}
ns.TYPE = TYPE

-- what the header's menu offers, as the game's window groups them (Absorbs is not in its menu)
ns.CATEGORIES = {
	{L.MTR_C_DAMAGE, {TYPE.DamageDone, TYPE.Dps, TYPE.DamageTaken, TYPE.AvoidableDamageTaken, TYPE.EnemyDamageTaken}},
	{L.MTR_C_HEALING, {TYPE.HealingDone, TYPE.Hps}},
	{L.MTR_C_ACTIONS, {TYPE.Interrupts, TYPE.Dispels, TYPE.Deaths}},
}
ns.modeNames = {
	[TYPE.DamageDone] = L.MTR_M_DAMAGE, [TYPE.Dps] = L.MTR_M_DPS, [TYPE.HealingDone] = L.MTR_M_HEALING,
	[TYPE.Hps] = L.MTR_M_HPS, [TYPE.Absorbs] = L.MTR_M_ABSORBS, [TYPE.Interrupts] = L.MTR_M_INTERRUPTS,
	[TYPE.Dispels] = L.MTR_M_DISPELS, [TYPE.DamageTaken] = L.MTR_M_TAKEN,
	[TYPE.AvoidableDamageTaken] = L.MTR_M_AVOIDABLE, [TYPE.Deaths] = L.MTR_M_DEATHS,
	[TYPE.EnemyDamageTaken] = L.MTR_M_ENEMY,
}
-- the game's own rules for each kind (damagemetersessionwindow.lua)
ns.perSecondFirst = {[TYPE.Dps] = true, [TYPE.Hps] = true}
ns.noPerSecond = {[TYPE.Interrupts] = true, [TYPE.Dispels] = true, [TYPE.Deaths] = true}
ns.alwaysPlayer = {
	[TYPE.DamageDone] = true, [TYPE.Dps] = true, [TYPE.HealingDone] = true, [TYPE.Hps] = true,
	[TYPE.Absorbs] = true, [TYPE.Interrupts] = true, [TYPE.Dispels] = true, [TYPE.DamageTaken] = true,
	[TYPE.AvoidableDamageTaken] = true,
}
ns.noIcon = {[TYPE.EnemyDamageTaken] = true}


--[[ Saved data ]]--

ns.defaults = {
	enabled = false, -- our meter on the HUD, in place of the game's (opt-in)
	hideGame = true, -- the game's meter off by its own switch while ours is on
	mode = TYPE.DamageDone,
	session = "current", -- "current" / "overall" (a past fight is chosen for the session only)
	visibility = "always", -- "always" / "group" / "combat"
	barHeight = 18,
	classIcons = true,
	alpha = 0.85, -- the body's and rim's opacity
	locked = false,
	positions = {}, -- its place and size (F.SavePoint with the size)
	-- gameCVar (no default): the game's damageMeterEnabled as the player had it, while ours keeps it at 0
}

ns:OnLoad(function()
	local saved = F.saved
	saved.meter = F.MergeDefaults(type(saved.meter) == "table" and saved.meter or {}, ns.defaults)
	ns.db = saved.meter
	if not ns.modeNames[ns.db.mode] then ns.db.mode = TYPE.DamageDone end
end)

F.Settings:On("Reset", function()
	if ns.db then F.MergeDefaults(ns.db, ns.defaults) end
end)


--[[ Reading the game's data (nothing secret is compared here: Window.lua shows it as it comes) ]]--

local function Api()
	local api = _G.C_DamageMeter
	return type(api) == "table" and api or nil
end

-- A table that can be indexed, else nil (a secret one: indexing it is an error for addon code).
function ns.ReadableTable(value)
	if IsSecret(value) or type(value) ~= "table" then return nil end
	if _G.canaccesstable and not _G.canaccesstable(value) then return nil end
	return value
end
local ReadableTable = ns.ReadableTable

-- true, or false and the reason to show
function ns.Available()
	local api = Api()
	if not (api and type(api.GetCombatSessionFromType) == "function") then return false, L.MTR_NO_API end
	if type(api.IsDamageMeterAvailable) ~= "function" then return true end
	local ok, available, reason = pcall(api.IsDamageMeterAvailable)
	if not ok then return true end
	if Readable(available) == false then return false, ReadableText(reason) or L.MTR_UNAVAILABLE end
	return true
end

-- a past fight chosen in the header's menu (for the session only: the game numbers them anew)
ns.sessionID = nil

function ns.SessionType()
	if ns.sessionID then return nil end
	return ns.db.session == "overall" and SESSION.Overall or SESSION.Current
end

-- The session shown, as the game returns it (its values may be secret), or nil.
function ns.ReadSession()
	local api = Api()
	if not api then return nil end
	local ok, session
	if ns.sessionID then
		ok, session = pcall(api.GetCombatSessionFromID, ns.sessionID, ns.db.mode)
	else
		ok, session = pcall(api.GetCombatSessionFromType, ns.SessionType(), ns.db.mode)
	end
	if ok then return session end
end

-- One source's spells (the tooltip), or nil: its GUID and creature ID must be readable (the
-- game refuses secret arguments from addon code).
function ns.ReadSource(guid, creatureID)
	local api = Api()
	if not api or IsSecret(guid) or IsSecret(creatureID) then return nil end
	if guid == nil and creatureID == nil then return nil end
	local ok, source
	if ns.sessionID then
		if type(api.GetCombatSessionSourceFromID) ~= "function" then return nil end
		ok, source = pcall(api.GetCombatSessionSourceFromID, ns.sessionID, ns.db.mode, guid, creatureID)
	else
		if type(api.GetCombatSessionSourceFromType) ~= "function" then return nil end
		ok, source = pcall(api.GetCombatSessionSourceFromType, ns.SessionType(), ns.db.mode, guid, creatureID)
	end
	return ok and ReadableTable(source) or nil
end

-- the past fights: {{id, name, seconds}, ...} (readable ones only)
function ns.PastSessions()
	local api = Api()
	local list = {}
	if not (api and type(api.GetAvailableCombatSessions) == "function") then return list end
	local ok, sessions = pcall(api.GetAvailableCombatSessions)
	sessions = ok and ReadableTable(sessions)
	if not sessions then return list end
	for _, session in ipairs(sessions) do
		session = ReadableTable(session)
		local id = session and ReadableNumber(session.sessionID)
		if id then
			list[#list + 1] = {id = id, name = ReadableText(session.name) or L.MTR_S_FIGHT:format(id),
				seconds = ReadableNumber(session.durationSeconds)}
		end
	end
	return list
end

-- the session's length in seconds, or nil
function ns.Duration(session)
	local api = Api()
	if not api then return nil end
	if ns.sessionID then
		session = ReadableTable(session)
		local seconds = session and ReadableNumber(session.durationSeconds)
		if seconds then return seconds end
		for _, past in ipairs(ns.PastSessions()) do
			if past.id == ns.sessionID then return past.seconds end
		end
		return nil
	end
	if type(api.GetSessionDurationSeconds) ~= "function" then return nil end
	local ok, seconds = pcall(api.GetSessionDurationSeconds, ns.SessionType())
	return ok and ReadableNumber(seconds) or nil
end

-- "1:05", "1:02:03"
function ns.Clock(seconds)
	seconds = math.max(0, math.floor(seconds))
	local hours, minutes = math.floor(seconds / 3600), math.floor(seconds % 3600 / 60)
	if hours > 0 then return ("%d:%02d:%02d"):format(hours, minutes, seconds % 60) end
	return ("%d:%02d"):format(minutes, seconds % 60)
end

function ns.SetMode(mode)
	if not ns.modeNames[mode] then return end
	ns.db.mode = mode
	ns:Fire("Changed", true)
end

-- "current", "overall" or a past fight's ID
function ns.SetSession(value)
	if type(value) == "number" then
		ns.sessionID = value
	else
		ns.sessionID = nil
		ns.db.session = value == "overall" and "overall" or "current"
	end
	ns:Fire("Changed", true)
end

function ns.ResetAll()
	local api = Api()
	if api and type(api.ResetAllCombatSessions) == "function" then pcall(api.ResetAllCombatSessions) end
	ns.sessionID = nil
	ns:Fire("Changed", true)
end

function ns.AskReset()
	F.UI.Confirm({text = L.MTR_RESET_ASK, danger = true, accept = L.MTR_RESET, onAccept = ns.ResetAll})
end


--[[ Events (only while ours is on) ]]--

local function OnSessionUpdated(_, kind, sessionID)
	if IsSecret(kind) or IsSecret(sessionID) then
		ns:Fire("Dirty")
		return
	end
	if kind ~= ns.db.mode then return end
	-- (the game sends one for the overall data, sessionID 0, and one for the current fight with
	-- its ID; a window on a session type handles the first, one on a past fight its own: as the
	-- game's window does)
	if ns.sessionID then
		if sessionID ~= ns.sessionID then return end
	elseif sessionID ~= 0 then
		return
	end
	ns:Fire("Dirty")
end

local function OnCurrentUpdated()
	if ns.SessionType() == SESSION.Current then ns:Fire("Changed", true) end
end

local function OnReset()
	ns.sessionID = nil
	ns:Fire("Changed", true)
end

local function OnCombatStart() ns:Fire("Combat", true) end
local function OnCombatEnd() ns:Fire("Combat", false) end
local function OnGroup() ns:Fire("Visibility") end
local function OnWorld() ns:Fire("Changed", false) end

local HANDLERS = {
	DAMAGE_METER_COMBAT_SESSION_UPDATED = OnSessionUpdated,
	DAMAGE_METER_CURRENT_SESSION_UPDATED = OnCurrentUpdated,
	DAMAGE_METER_RESET = OnReset,
	PLAYER_REGEN_DISABLED = OnCombatStart,
	PLAYER_REGEN_ENABLED = OnCombatEnd,
	GROUP_ROSTER_UPDATE = OnGroup,
	PLAYER_ENTERING_WORLD = OnWorld,
}
local registered = false

local function Register(on)
	if on == registered then return end
	registered = on
	for event, handler in pairs(HANDLERS) do
		if on then F:RegisterEvent(event, handler) else F:UnregisterEvent(event, handler) end
	end
end


--[[ The game's meter: its own switch ]]--

local CVAR = "damageMeterEnabled"

local function GameSwitch()
	if C_CVar and C_CVar.GetCVar then return C_CVar.GetCVar(CVAR) end
	return GetCVar and GetCVar(CVAR)
end

local function SetGameSwitch(value)
	if C_CVar and C_CVar.SetCVar then return pcall(C_CVar.SetCVar, CVAR, value) end
	if SetCVar then return pcall(SetCVar, CVAR, value) end
end

-- ours on with hideGame: the switch at 0, the player's value kept; else the kept value back.
-- Held by the Hub's CVars:Hold (Hub/CVars.lua): the player's value comes back at every logout too
-- (and at the next login after a crash), so turning ForeverUI off never leaves the game's meter off
-- (Camelot has no box in the game's options to turn it on again).
local OWNER = "meter"
local function ApplyGameNow()
	local db = ns.db
	if not db then return end
	local current = GameSwitch()
	if type(current) ~= "string" or IsSecret(current) then return end -- (no such variable on this client)
	local hide = db.enabled and db.hideGame
	local cvars = F.Hub and F.Hub.CVars
	if cvars and cvars.Hold then
		if db.gameCVar ~= nil then -- (an earlier build kept the player's value here)
			local before = db.gameCVar
			db.gameCVar = nil
			if type(before) == "string" then
				if hide then
					cvars:Leftover(CVAR, before, "0")
				elseif current ~= before then
					SetGameSwitch(before)
				end
			end
		end
		if hide then
			if cvars:Hold(OWNER, CVAR, "0") then return end
		else
			cvars:Release(OWNER, CVAR)
			return
		end
	end
	if hide then
		if current ~= "0" then
			db.gameCVar = current
			SetGameSwitch("0")
		end
	elseif db.gameCVar ~= nil then
		local before = db.gameCVar
		db.gameCVar = nil
		if type(before) == "string" and current ~= before then SetGameSwitch(before) end
	end
end

function ns.ApplyGame()
	F:RunOutOfCombat("meter:game", ApplyGameNow)
end


--[[ On and off ]]--

-- the option, the command and the login: events, the panel (Window.lua) and the game's meter
function ns:Apply()
	local on = self.db and self.db.enabled and true or false
	Register(on)
	self:Fire("Apply", on)
	self.ApplyGame()
end

F:RegisterEventOnce("PLAYER_LOGIN", function()
	if ns.db then ns:Apply() end
end)

F:RegisterCommand("meter", function(rest)
	if not ns.db then return end
	local word = type(rest) == "string" and rest:lower():match("^%s*(%S+)") or nil
	if word == "reset" then
		ns.AskReset()
	elseif word == "place" or word == "pos" then
		ns:Fire("ResetPosition")
	else
		ns.db.enabled = not ns.db.enabled
		ns:Apply()
		F:Print(ns.db.enabled and L.MTR_TURNED_ON or L.MTR_TURNED_OFF)
	end
end, function() return L.MTR_CMD end)
