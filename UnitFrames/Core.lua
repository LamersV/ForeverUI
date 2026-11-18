--[[
	ForeverUI - unit frames: player, pet, target, target of target, focus and focus target (core)

	Our own frames in place of the game's: a round portrait in the game's bronze ring with a
	small level disc under it, and beside the ring a dark rounded plate (ForeverUI's box, thin
	gold rim) holding the health bar (name and percent) and a thinner power bar. The player's
	ring is on the left; target and focus are mirrored (ring on the right); pet, target of target
	and focus target are smaller versions.

	Files (UnitFrames/, in load order):
		Core.lua      this file: strings, saved data, the units, parking the game's frames, the
		              secure frames and their events, visibility, Edit Mode, positions, login
		Layout.lua    the ring, portrait, level disc, plate, bars and texts, and where each
		              icon sits
		Elements.lua  what the frame shows: name, level, health, power, portrait, the icons
		              (leader, raid mark, PvP, elite, quest, rest, combat) and the ring's glow
		Auras.lua     target and focus buffs and debuffs (the game's aura containers)
		CastBar.lua   target and focus cast bars
		Extras.lua    combo points, pet happiness, the player frame's bottom container (totems)
		              moved under ours, the player cast bar when locked to the player frame,
		              druid mana in forms, the player's aggro look and spell cost, the threat
		              percent on target and focus, range fading
		Settings.lua  the options page

	Adapted from FlareUI's unit frames (MIT, by Malkkav; see LICENSE-FlareUI.txt): parking the
	game's frames, the secret-safe updaters, the aura containers, the cast bar timer, the range
	fading and the ring geometry. No FlareUI art: the ring (UI-HUD-UnitFrame-Target-PortraitOn,
	cropped and masked) and the level disc (UI-HUD-UnitFrame-SmallCircle) are the game's atlases,
	drawn at run time.

	Decisions:
	  * The game's frames are parked, not skinned: their events are unregistered and they go to a
	    hidden parent (out of combat; after a /reload in combat everything waits for the end of
	    the fight, the game's frames stay until then). Turning the module off brings them back
	    after a reload. The game's target of target and focus target are children of the target
	    and focus frames: they go with them. The pet frame is always parked (it lives in the
	    player frame, and Edit Mode can move it out to UIParent: its SetParent is followed and it
	    is parked again on the next frame, out of combat). FocusFrame is parked only with our
	    focus frame on. The player frame's bottom container (totems) is moved out under our
	    player frame first (Extras.lua).
	  * Parking order: pet frame, then the bottom container moved out, then the player, target
	    and focus frames. Hiding them from our code still runs their OnHide chains (the pet
	    frame's TotemFrame:Update and the managed-frame layout, which calls
	    PlayerFrame_AdjustAttachments); this happens once, at login, out of combat. That is the
	    remaining taint risk of parking (FlareUI does the same); watch for blocked actions
	    around the player cast bar and totems.
	  * The game's TargetFrame plays the "lost target" sound in its OnHide: parking it while a
	    target is selected (a /reload with a target) plays it once. Not avoidable without
	    writing its scripts, so left as it is.
	  * Our frames are SecureUnitButtonTemplate buttons: left click targets, right click opens
	    the game's unit menu ("togglemenu"), the mouse shows the unit tooltip. Visibility by
	    state drivers. Sizes, points and attributes change only out of combat; a fight queues
	    them (UF.Protected, also guarded by a flag set at PLAYER_REGEN_DISABLED, where
	    InCombatLockdown() can still be false).
	  * Secret values (dungeons, raids) go straight into widget setters (StatusBar values,
	    SetFormattedText); nothing compares them. UF.Yes / UF.Readable read the ones that may
	    be secret.
	  * Moved in the game's Edit Mode through F.HUD (Layout/EditMode.lua); while it is open the
	    frames without a unit show sample values (their state driver shows them out of combat).
	    Positions are saved in UIParent units (the Size option doesn't move the frames).
	  * Building is per unit (an error in one leaves the others working); the parking, the
	    extras and the events run regardless.
	  * Unit colours (class, reaction, power) are the game's meanings, not interface chrome, so
	    they live in Elements.lua and not in the theme tokens.
--]]

local _, F = ...
local L = F.L

F.AddStrings({
	UF_PAGE = "Unit frames",
	UF_DESC = "Your character, target, focus and their companions in ForeverUI's look: round portrait in the bronze ring, level disc and the bars on a dark plate.",
	UF_GAMEPAD_RELOAD = "the gamepad interface changed: /reload so the target's menu works with it.",
	UF_ENABLE = "Use ForeverUI's unit frames",
	UF_ENABLE_TIP = "Replaces the game's player, pet, target and focus frames. Turned off, the game's frames come back after reloading.",
	UF_SEC_FRAMES = "Frames",
	UF_PLAYER = "Player",
	UF_PET = "Pet",
	UF_PARTY = "Party",
	UF_OPT_PARTY_COLOR = "Party health colour",
	UF_OPT_PARTY_COLOR_TIP = "The party frames' health bar: as the other frames (the class colour option above), always the member's class colour, or always green.",
	UF_PARTY_COLOR_SAME = "As the other frames",
	UF_PARTY_COLOR_CLASS = "Class colour",
	UF_PARTY_COLOR_GREEN = "Green",
	UF_PARTY_TIP = "Our party frames: a square portrait, health and power bars the frame's full height, the class icon, name and role over the health bar. They replace the game's old-style party frames (not the raid-style ones); hidden in a raid. Takes a reload.",
	UF_TARGET = "Target",
	UF_TARGETTARGET = "Target of target",
	UF_FOCUS = "Focus",
	UF_FOCUSTARGET = "Focus target",
	UF_UNIT_TIP = "Turned off, there is no frame for it: the game's own does not come back either.",
	UF_FOCUS_TIP = "Turned off, the game's own focus frame stays.",
	UF_SEC_LOOK = "Look",
	UF_OPT_SCALE = "Size",
	UF_OPT_WIDTH = "Bar width",
	UF_OPT_CLASS = "Players' health in their class colour",
	UF_OPT_CLASS_TIP = "Off, players' health is green. Creatures always use their reaction colour: red hostile, yellow neutral, green friendly.",
	UF_OPT_HEALTH_TEXT = "Health text",
	UF_TEXT_PERCENT = "Percent",
	UF_TEXT_VALUE = "Value",
	UF_TEXT_BOTH = "Value and percent",
	UF_TEXT_NONE = "None",
	UF_OPT_POWER_TEXT = "Mana, rage or energy value on its bar",
	UF_OPT_SHORT_NUMBERS = "Shortened numbers (2.1K)",
	UF_OPT_SHORT_NUMBERS_TIP = "Health and power values shortened the game's way (2.1K). Off: the whole number (2,140).",
	UF_SEC_TARGET = "Target and focus",
	UF_OPT_AURAS = "Buffs and debuffs",
	UF_OPT_AURAS_TIP = "Yours are larger. Debuffs have a border in their type's colour; the mouse shows the tooltip.",
	UF_OPT_AURAS_BELOW = "Buffs and debuffs below the frame",
	UF_OPT_AURAS_BELOW_TIP = "Off, they go above it, out of the way of the target of target. The cast bar, in its automatic place, takes the other side.",
	UF_OPT_CAST = "Cast bar",
	UF_OPT_AURA_SIZE_MINE = "Size of yours",
	UF_OPT_AURA_SIZE_OTHER = "Size of the others'",
	UF_OPT_AURA_PER_LINE = "Icons per line",
	UF_OPT_AURA_PER_LINE_TIP = "Counted with your icons (the larger ones): the others', smaller, fit a few more. At the start, as many as the bars' width holds.",
	UF_AURA_PER_LINE_AUTO = "bars' width",
	UF_OPT_AURA_MAX_DEBUFFS = "Most debuffs",
	UF_OPT_AURA_MAX_BUFFS = "Most buffs",
	UF_OPT_AURA_MAX_TIP = "In each group: yours and the others' are counted apart (who cast an aura can be hidden in dungeons, so no total across both).",
	UF_OPT_AURA_OTHERS_DEBUFFS = "Debuffs from others",
	UF_OPT_AURA_OTHERS_DEBUFFS_TIP = "Off, only yours and your pet's. On a hostile creature the other players' debuffs are already left out, as on the game's target frame.",
	UF_OPT_AURA_OTHERS_BUFFS = "Buffs from others",
	UF_OPT_AURA_OTHERS_BUFFS_TIP = "Off, only the ones you or your pet cast.",
	UF_OPT_CAST_HEIGHT = "Cast bar height",
	UF_OPT_CAST_SIDE = "Cast bar place",
	UF_CAST_AUTO = "Opposite the buffs and debuffs",
	UF_CAST_ABOVE = "Above the frame",
	UF_CAST_BELOW = "Below the frame",
	UF_OPT_FOCUS_OWN = "Focus with its own settings",
	UF_OPT_FOCUS_OWN_TIP = "Off, the focus uses the buffs, debuffs and cast bar settings above. On, the ones of the Focus section below.",
	UF_SEC_FOCUS = "Focus: buffs, debuffs and cast bar",
	UF_OPT_COMBO = "Combo points around the target's portrait",
	UF_OPT_RANGE = "Fade target and focus when out of range",
	UF_SEC_MOVE = "Place",
	UF_MOVE_NOTE = "Move them in the game's Edit Mode (or with /foui hud). Right-click a box to put it back in its place.",
	UF_CREDIT = "Based on FlareUI's unit frames (MIT license, by Malkkav).",
	UF_GHOST = "Ghost",
	UF_COMBAT_WAIT = "the unit frames will appear when the fight ends.",
	UF_SAMPLE_CAST = "Sample spell",
	UF_OPT_HEAL = "Incoming heals on the health bar",
	UF_OPT_HEAL_TIP = "A lighter stretch after the health shows the heals on their way to the unit, yours and everyone else's.",
	UF_OPT_COST = "Cost of the spell you are casting on your power bar",
	UF_OPT_COST_TIP = "While you cast, the mana (or rage, energy) the spell will spend is dimmed at the end of your bar.",
	UF_OPT_THREAT = "Your threat percent beside target and focus",
	UF_OPT_THREAT_TIP = "In a group or with a pet: how close you are to pulling it, 100% when it is on you. Yellow, orange and red as your threat rises.",
}, {
	UF_PAGE = "Quadros de unidade",
	UF_DESC = "Seu personagem, alvo, foco e os ajudantes deles no visual do ForeverUI: retrato redondo no aro de bronze, disco de nível e as barras numa placa escura.",
	UF_GAMEPAD_RELOAD = "a interface de controle mudou: use /reload para o menu do alvo funcionar com ela.",
	UF_ENABLE = "Usar os quadros de unidade do ForeverUI",
	UF_ENABLE_TIP = "Substitui os quadros do jogo de personagem, ajudante, alvo e foco. Desligado, os do jogo voltam depois de recarregar.",
	UF_SEC_FRAMES = "Quadros",
	UF_PLAYER = "Personagem",
	UF_PET = "Ajudante",
	UF_PARTY = "Grupo",
	UF_OPT_PARTY_COLOR = "Cor da vida no grupo",
	UF_OPT_PARTY_COLOR_TIP = "A barra de vida dos quadros de grupo: igual aos outros quadros (a opção de cor da classe acima), sempre na cor da classe do membro, ou sempre verde.",
	UF_PARTY_COLOR_SAME = "Igual aos outros quadros",
	UF_PARTY_COLOR_CLASS = "Cor da classe",
	UF_PARTY_COLOR_GREEN = "Verde",
	UF_PARTY_TIP = "Os nossos quadros de grupo: retrato quadrado, barras de vida e poder na altura toda do quadro, ícone de classe, nome e função sobre a barra de vida. Substituem os quadros de grupo antigos do jogo (não os de estilo de raide); somem numa raide. Pede /reload.",
	UF_TARGET = "Alvo",
	UF_TARGETTARGET = "Alvo do alvo",
	UF_FOCUS = "Foco",
	UF_FOCUSTARGET = "Alvo do foco",
	UF_UNIT_TIP = "Desligado, ele fica sem quadro: o do jogo também não volta.",
	UF_FOCUS_TIP = "Desligado, o quadro de foco do jogo continua.",
	UF_SEC_LOOK = "Visual",
	UF_OPT_SCALE = "Tamanho",
	UF_OPT_WIDTH = "Largura das barras",
	UF_OPT_CLASS = "Vida dos jogadores na cor da classe",
	UF_OPT_CLASS_TIP = "Desligado, a vida dos jogadores fica verde. Criaturas sempre usam a cor da reação: vermelho hostil, amarelo neutro, verde amigável.",
	UF_OPT_HEALTH_TEXT = "Texto da vida",
	UF_TEXT_PERCENT = "Porcentagem",
	UF_TEXT_VALUE = "Valor",
	UF_TEXT_BOTH = "Valor e porcentagem",
	UF_TEXT_NONE = "Nenhum",
	UF_OPT_POWER_TEXT = "Valor da mana, raiva ou energia na barra",
	UF_OPT_SHORT_NUMBERS = "Números resumidos (2.1K)",
	UF_OPT_SHORT_NUMBERS_TIP = "Os valores de vida e de poder resumidos como o jogo faz (2.1K). Desligado: o número inteiro (2.140).",
	UF_SEC_TARGET = "Alvo e foco",
	UF_OPT_AURAS = "Bônus e penalidades",
	UF_OPT_AURAS_TIP = "Os seus aparecem maiores. As penalidades têm a borda na cor do tipo; o mouse mostra a dica.",
	UF_OPT_AURAS_BELOW = "Bônus e penalidades abaixo do quadro",
	UF_OPT_AURAS_BELOW_TIP = "Desligado, ficam acima dele, longe do alvo do alvo. A barra de lançamento, no lugar automático, fica do outro lado.",
	UF_OPT_CAST = "Barra de lançamento",
	UF_OPT_AURA_SIZE_MINE = "Tamanho dos seus",
	UF_OPT_AURA_SIZE_OTHER = "Tamanho dos de outros",
	UF_OPT_AURA_PER_LINE = "Ícones por linha",
	UF_OPT_AURA_PER_LINE_TIP = "Contados pelos seus ícones (os maiores): os de outros, menores, cabem alguns a mais. No começo da escala, quantos couberem na largura das barras.",
	UF_AURA_PER_LINE_AUTO = "largura das barras",
	UF_OPT_AURA_MAX_DEBUFFS = "Máximo de penalidades",
	UF_OPT_AURA_MAX_BUFFS = "Máximo de bônus",
	UF_OPT_AURA_MAX_TIP = "Em cada grupo: os seus e os de outros contam separados (quem lançou uma aura pode ficar escondido nas masmorras, então não há um total dos dois).",
	UF_OPT_AURA_OTHERS_DEBUFFS = "Penalidades de outros",
	UF_OPT_AURA_OTHERS_DEBUFFS_TIP = "Desligado, só as suas e as do seu ajudante. Numa criatura hostil as penalidades de outros jogadores já ficam de fora, como no quadro do jogo.",
	UF_OPT_AURA_OTHERS_BUFFS = "Bônus de outros",
	UF_OPT_AURA_OTHERS_BUFFS_TIP = "Desligado, só os que você ou o seu ajudante lançaram.",
	UF_OPT_CAST_HEIGHT = "Altura da barra de lançamento",
	UF_OPT_CAST_SIDE = "Lugar da barra de lançamento",
	UF_CAST_AUTO = "Do lado oposto aos bônus e penalidades",
	UF_CAST_ABOVE = "Acima do quadro",
	UF_CAST_BELOW = "Abaixo do quadro",
	UF_OPT_FOCUS_OWN = "Foco com ajustes próprios",
	UF_OPT_FOCUS_OWN_TIP = "Desligado, o foco usa os ajustes de bônus, penalidades e barra de lançamento acima. Ligado, os da seção Foco abaixo.",
	UF_SEC_FOCUS = "Foco: bônus, penalidades e lançamento",
	UF_OPT_COMBO = "Pontos de combo em volta do retrato do alvo",
	UF_OPT_RANGE = "Apagar alvo e foco fora de alcance",
	UF_SEC_MOVE = "Lugar",
	UF_MOVE_NOTE = "Mova-os no Modo de Edição do jogo (ou com /foui hud). Clique com o botão direito numa caixa para voltar ao lugar.",
	UF_CREDIT = "Baseado nos quadros de unidade do FlareUI (licença MIT, de Malkkav).",
	UF_GHOST = "Fantasma",
	UF_COMBAT_WAIT = "os quadros de unidade aparecem quando a luta acabar.",
	UF_SAMPLE_CAST = "Feitiço de exemplo",
	UF_OPT_HEAL = "Curas a caminho na barra de vida",
	UF_OPT_HEAL_TIP = "Um trecho mais claro depois da vida mostra as curas que estão chegando à unidade, suas e de todos os outros.",
	UF_OPT_COST = "Custo do feitiço em lançamento na sua barra de poder",
	UF_OPT_COST_TIP = "Enquanto você lança, a mana (ou raiva, energia) que o feitiço vai gastar fica apagada no fim da sua barra.",
	UF_OPT_THREAT = "Sua porcentagem de ameaça ao lado do alvo e do foco",
	UF_OPT_THREAT_TIP = "Em grupo ou com ajudante: o quanto falta para você puxar a atenção dele; 100% quando ele está em você. Amarelo, laranja e vermelho conforme a sua ameaça sobe.",
})

local UF = {frames = {}}
F.UnitFrames = UF

local canaccess = canaccessvalue or function() return true end


--[[ Helpers shared by the files ]]--

-- true only for a readable true (a secret counts as false, and is never tested)
function UF.Yes(value)
	return canaccess(value) and value and true or false
end

-- value when it can be read, else nil
UF.Readable = F.Readable

function UF.Exists(unit)
	return UF.Yes(UnitExists(unit))
end


--[[ Saved data: F.saved.unitframes (account) ]]--

UF.defaults = {
	enabled = true,
	scale = 1,
	width = 196, -- the big frames' bars, from the ring to the plate's end
	classColor = true,
	partyHealthColor = "same", -- same (classColor) | class | green
	healthText = "percent", -- percent | value | both | none
	powerText = true,
	shortNumbers = true, -- health / power values shortened (2.1K); off: whole (2.140)
	rangeFade = true,
	combo = true,
	healPrediction = true,
	powerCost = true,
	threatPercent = true,
	units = {pet = true, targettarget = true, focus = true, focustarget = true, party = true},
	positions = {}, -- unit -> {point, relPoint, x, y} on UIParent
	focusOwn = false, -- the focus frame reads UF.TARGET_DEFAULTS' keys from focus = {...} (UF.Opt)
}

-- The target's auras and cast bar: on the saved table itself (the target, and the focus unless
-- focusOwn) and again under focus (the focus' own). Read through UF.Opt.
UF.TARGET_DEFAULTS = {
	auras = true,
	aurasBelow = false,
	auraSizeMine = 21, -- the game's target frame's sizes
	auraSizeOther = 17,
	auraPerLine = 0, -- 0: as many as the bars' width holds
	auraMaxDebuffs = 12, -- in each group: yours, the others'
	auraMaxBuffs = 16,
	auraOthersDebuffs = true,
	auraOthersBuffs = true,
	castbar = true,
	castHeight = 12,
	castSide = "auto", -- auto (the side the auras don't take) | above | below
}
UF.defaults.focus = {}
for key, value in pairs(UF.TARGET_DEFAULTS) do
	UF.defaults[key] = value
	UF.defaults.focus[key] = value
end

-- One of UF.TARGET_DEFAULTS' options for a frame (or a unit: "focus"): the focus' own when it
-- has them.
function UF.Opt(f, key)
	local db = UF:DB()
	local unit = type(f) == "table" and f.fuiUnit or f
	if unit == "focus" and db.focusOwn and type(db.focus) == "table" and db.focus[key] ~= nil then
		return db.focus[key]
	end
	return db[key]
end

-- The cast bar's side ("above" / "below"): the option, or the side the auras don't take.
function UF.CastAbove(f)
	local side = UF.Opt(f, "castSide")
	if side == "above" then return true end
	if side == "below" then return false end
	return UF.Opt(f, "aurasBelow") and true or false
end

-- Merged with the defaults once; again when the saved table is replaced or after a reset
-- (UF.InvalidateDB, Settings.lua)
local cachedDB
function UF:DB()
	local saved = F.saved
	if not saved then return self.defaults end
	if cachedDB and saved.unitframes == cachedDB then return cachedDB end
	saved.unitframes = F.MergeDefaults(type(saved.unitframes) == "table" and saved.unitframes or {}, self.defaults)
	cachedDB = saved.unitframes
	return cachedDB
end

function UF.InvalidateDB()
	cachedDB = nil
end


--[[ The units ]]--

-- size: "big" or "small"; side: where the ring is; blizzard: the game's frames this one replaces;
-- driver: the visibility state driver (none: always shown); poll: no unit events for it
UF.UNITS = {
	player = {key = "Player", label = "UF_PLAYER", size = "big", side = "LEFT", blizzard = {"PlayerFrame"},
		point = {"CENTER", "CENTER", -280, -200}},
	pet = {key = "Pet", label = "UF_PET", size = "small", side = "LEFT", blizzard = {"PetFrame"}, optional = true,
		driver = "[@pet,exists] show; hide", happiness = true, point = {"CENTER", "CENTER", -318, -262}},
	target = {key = "Target", label = "UF_TARGET", size = "big", side = "RIGHT", blizzard = {"TargetFrame"},
		driver = "[@target,exists] show; hide", auras = true, cast = true, combo = true, range = true, threat = true,
		elite = true, point = {"CENTER", "CENTER", 280, -200}},
	targettarget = {key = "TargetTarget", label = "UF_TARGETTARGET", size = "small", side = "RIGHT", optional = true,
		driver = "[@targettarget,exists] show; hide", poll = true, point = {"CENTER", "CENTER", 338, -282}},
	focus = {key = "Focus", label = "UF_FOCUS", size = "big", side = "RIGHT", blizzard = {"FocusFrame"}, optional = true,
		driver = "[@focus,exists] show; hide", auras = true, cast = true, range = true, threat = true, elite = true,
		point = {"CENTER", "CENTER", -520, 60}},
	focustarget = {key = "FocusTarget", label = "UF_FOCUSTARGET", size = "small", side = "RIGHT", optional = true,
		driver = "[@focustarget,exists] show; hide", poll = true, point = {"CENTER", "CENTER", -462, -2}},
}
UF.ORDER = {"player", "pet", "target", "targettarget", "focus", "focustarget"}

function UF.Wanted(unit)
	local db = UF:DB()
	if not UF.UNITS[unit].optional then return true end
	return db.units[unit] ~= false
end


--[[ Combat: protected changes wait for the end of the fight ]]--

-- (the core's combat queue: Core/Core.lua)
function UF.InCombat()
	return F:InCombat()
end

-- func now, or after the fight (a newer request with the same key replaces the older one)
function UF.Protected(key, func)
	F:RunOutOfCombat(key, func)
end


--[[ The game's frames, parked ]]--

-- Each goes to a hidden parent with its events (and its bars', cast bar's, target of target's)
-- unregistered; Show is followed to hide it again. Edit Mode systems override Hide with Lua that
-- spreads taint from addon code, so the engine's HideBase is used when there is one. Our own
-- table remembers what is parked (no field is written on the game's frames).
local parked = {}
local hiddenParent = CreateFrame("Frame", nil, UIParent)
hiddenParent:Hide()
local CHILD_KEYS = {"healthbar", "manabar", "spellbar", "castBar", "totFrame", "petFrame", "powerBarAlt"}

local function RawHide(frame)
	local hide = frame.HideBase or frame.Hide
	pcall(hide, frame)
end

local function Silence(frame, nested)
	pcall(frame.UnregisterAllEvents, frame)
	for _, key in ipairs(CHILD_KEYS) do
		local child = frame[key]
		if type(child) == "table" and type(child.UnregisterAllEvents) == "function" then
			pcall(child.UnregisterAllEvents, child)
			-- (the target of target's own health and mana bars listen too)
			if not nested and key == "totFrame" then Silence(child, true) end
		end
	end
	-- the target / focus aura container (a native widget fed a unit): no unit, no aura work
	local container = type(frame.GetAuraContainer) == "function" and select(2, pcall(frame.GetAuraContainer, frame))
	if type(container) == "table" and type(container.SetUnit) == "function" then
		pcall(container.SetUnit, container, nil)
	end
end

local function Park(name)
	local frame = _G[name]
	if type(frame) ~= "table" or parked[frame] then return end
	parked[frame] = true
	Silence(frame)
	RawHide(frame)
	pcall(frame.SetParent, frame, hiddenParent)
	hooksecurefunc(frame, "Show", function(self)
		if not InCombatLockdown() then RawHide(self) end
	end)
	-- Edit Mode can take a moved frame out to UIParent (BreakFromFrameManager), and a managed
	-- frame is re-parented on show: back to the hidden parent on the next frame (outside the
	-- game's call), out of combat
	hooksecurefunc(frame, "SetParent", function(self, parent)
		if parent == hiddenParent then return end
		F:NextFrame("uf:repark:" .. name, function()
			UF.Protected("uf:repark:" .. name, function()
				if self:GetParent() ~= hiddenParent then
					RawHide(self)
					pcall(self.SetParent, self, hiddenParent)
				end
			end)
		end)
	end)
end

UF.Park = Park -- (Party.lua parks the game's party frames the same way)

-- Gamepad interface: the game opens the target's menu on TargetFrame and closes it when that
-- frame hides, so TargetFrame stays shown, silent, invisible and deaf to the mouse, pinned over
-- our target frame (FlareUI's KeepAsMenuOwner).
local function IsGamepadUI()
	local style = C_InputInterfaceStyle
	return style ~= nil and type(style.GetCurrentStyle) == "function" and Enum.InputDeviceInterfaceType ~= nil
		and style.GetCurrentStyle() == Enum.InputDeviceInterfaceType.Gamepad
end

local function Deafen(frame)
	if frame.IsMouseEnabled and frame:IsMouseEnabled() then frame:EnableMouse(false) end
	if frame.IsMouseClickEnabled and frame:IsMouseClickEnabled() then frame:SetMouseClickEnabled(false) end
	for _, child in ipairs({frame:GetChildren()}) do Deafen(child) end
end

local function KeepAsMenuOwner(name, over)
	local frame = _G[name]
	if type(frame) ~= "table" or parked[frame] then return end
	parked[frame] = true
	Silence(frame)
	frame:SetAlpha(0)
	Deafen(frame)
	local placing = false
	local function Pin()
		if placing or InCombatLockdown() then return end
		placing = true
		local clear, setPoint = frame.ClearAllPointsBase or frame.ClearAllPoints, frame.SetPointBase or frame.SetPoint
		clear(frame)
		setPoint(frame, "TOPLEFT", over, "TOPLEFT")
		setPoint(frame, "BOTTOMRIGHT", over, "BOTTOMRIGHT")
		placing = false
	end
	Pin()
	hooksecurefunc(frame, "SetPoint", Pin)
	-- shown always (the menu closes when its owner hides), as FlareUI does
	frame:Show()
	hooksecurefunc(frame, "Hide", function(self)
		if not InCombatLockdown() then self:Show() end
	end)
end

-- The parked TargetFrame no longer plays the target sounds: they play here (Mainline
-- TargetFrame.lua's rules: soft target changes stay silent).
local hadTarget = false
local function TargetSounds()
	local had = hadTarget
	hadTarget = UF.Exists("target")
	if not hadTarget then
		if had and not (IsTargetLoose and IsTargetLoose()) then
			PlaySound(SOUNDKIT.INTERFACE_SOUND_LOST_TARGET_UNIT, nil, true)
		end
		return
	end
	local interaction = C_PlayerInteractionManager
	if interaction and interaction.IsReplacingUnit and interaction.IsReplacingUnit() then return end
	if UF.Yes(UnitIsEnemy("target", "player")) then
		PlaySound(SOUNDKIT.IG_CREATURE_AGGRO_SELECT)
	elseif UF.Yes(UnitIsFriend("player", "target")) then
		PlaySound(SOUNDKIT.IG_CHARACTER_NPC_SELECT)
	else
		PlaySound(SOUNDKIT.IG_CREATURE_NEUTRAL_SELECT)
	end
end


--[[ Updating ]]--

-- Everything the frame shows, for the unit behind it now
function UF.UpdateAll(f)
	if not UF.Exists(f.fuiUnit) then
		if UF.previewing then UF.ApplySample(f) end
		UF.UpdateCast(f)
		return
	end
	f.sample = nil
	UF.UpdateName(f)
	UF.UpdateLevel(f)
	UF.UpdateHealth(f)
	UF.UpdatePower(f)
	UF.UpdatePortrait(f, true)
	UF.UpdateIndicators(f)
	UF.UpdateCast(f)
	UF.UpdateCombo(f)
	UF.UpdateHappiness(f)
	UF.UpdateMana(f)
	UF.UpdateRange(f)
end

function UF.UpdateAllFrames()
	for _, f in pairs(UF.frames) do UF.UpdateAll(f) end
end

local POWER_EVENTS = {UNIT_POWER_UPDATE = true, UNIT_POWER_FREQUENT = true, UNIT_MAXPOWER = true, UNIT_DISPLAYPOWER = true}

-- A class with combo points (read once it is known: the player's class never changes)
local comboClass
local function ComboClass()
	if comboClass == nil then
		local _, class = UnitClass("player")
		if type(class) == "string" and canaccess(class) then comboClass = class == "ROGUE" or class == "DRUID" end
	end
	return comboClass ~= false
end
local INDICATOR_EVENTS = {
	PLAYER_UPDATE_RESTING = true, GROUP_ROSTER_UPDATE = true, PARTY_LEADER_CHANGED = true,
	PLAYER_REGEN_DISABLED = true, PLAYER_REGEN_ENABLED = true, PLAYER_FLAGS_CHANGED = true,
}

-- UNIT_POWER_UPDATE right after UNIT_POWER_FREQUENT in the same frame (GetTime is the frame's
-- time) repeats the change already drawn (FlareUI's check)
-- key: the unit's own power or the player's (a target frame's combo points)
local function RepeatedPower(f, event, key)
	if event == "UNIT_POWER_UPDATE" then
		return f[key] == GetTime()
	elseif event == "UNIT_POWER_FREQUENT" then
		f[key] = GetTime()
	end
	return false
end

-- the most frequent events first
local function OnEvent(f, event, arg1, arg2, _, arg4, arg5)
	local unit = f.fuiUnit
	if event == "UNIT_HEAL_PREDICTION" then
		UF.UpdateHealPrediction(f)
	elseif event == "UNIT_HEALTH" or event == "UNIT_MAXHEALTH" then
		UF.UpdateHealth(f)
		-- death and release come as health ticks: the power text and the level follow
		local dead = UF.IsDead(unit)
		if dead ~= f.wasDead then
			f.wasDead = dead
			UF.UpdatePower(f)
			UF.UpdateLevel(f)
		end
	elseif POWER_EVENTS[event] then
		if arg1 == "player" and unit ~= "player" then
			-- the target's combo points are the player's power (and a druid's form decides them):
			-- only a rogue's or a druid's, and only its combo points or its form (every mana, rage
			-- or energy tick of every class came here); a secret power type is not compared
			if not ComboClass() then return end
			if event ~= "UNIT_DISPLAYPOWER" and canaccess(arg2) and arg2 ~= "COMBO_POINTS" then return end
			if event == "UNIT_DISPLAYPOWER" or not RepeatedPower(f, event, "comboFrequentAt") then UF.UpdateCombo(f) end
			return
		end
		if RepeatedPower(f, event, "powerFrequentAt") then return end
		if unit == "player" and event ~= "UNIT_DISPLAYPOWER" and canaccess(arg2) and arg2 == "MANA" then
			UF.UpdateMana(f) -- a druid's mana in a form
		end
		UF.UpdatePower(f)
		if event == "UNIT_DISPLAYPOWER" then UF.UpdateMana(f) end
	elseif event:find("^UNIT_SPELLCAST") then
		UF.UpdateCast(f, event, arg4, arg5)
	elseif event == "UNIT_THREAT_SITUATION_UPDATE" then
		UF.UpdateTint(f)
	elseif event == "UNIT_THREAT_LIST_UPDATE" then
		UF.UpdateThreatBadge(f)
	elseif INDICATOR_EVENTS[event] then
		UF.UpdateIndicators(f)
	elseif event == "UNIT_NAME_UPDATE" then
		UF.UpdateName(f)
	elseif event == "UNIT_LEVEL" and arg1 == "player" and unit ~= "player" then
		UF.UpdateLevel(f) -- your level changes the unit's difficulty colour
	elseif event == "UNIT_LEVEL" or event == "UNIT_CLASSIFICATION_CHANGED" then
		UF.UpdateLevel(f)
		UF.UpdateIndicators(f)
	elseif event == "QUEST_LOG_UPDATE" then
		UF.UpdateQuest(f)
	elseif event == "UNIT_FACTION" or event == "UNIT_CONNECTION" or event == "UNIT_FLAGS" then
		UF.UpdateHealth(f)
		UF.UpdatePower(f)
		UF.UpdateLevel(f)
		UF.UpdateIndicators(f)
		UF.UpdatePortrait(f) -- (the tint: tapped)
		UF.UpdateCombo(f)
		UF.UpdateAuraSide(f) -- a unit turning hostile or friendly
	elseif event == "RAID_TARGET_UPDATE" then
		UF.UpdateRaidIcon(f)
	elseif event == "UNIT_PORTRAIT_UPDATE" then
		UF.UpdatePortrait(f, true)
	elseif event == "COMBO_TARGET_CHANGED" then
		UF.UpdateCombo(f) -- points moved to a new target keep their count: no power event
	else
		-- the unit behind the token changed (target, focus, pet, a target's target) or a loading
		-- screen ended: everything again, and the auras rebuilt for the new unit
		UF.UpdateAll(f)
		UF.UpdateAuraSide(f)
		UF.RefreshAuras(f)
	end
end

local UNIT_EVENTS = {
	"UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_HEAL_PREDICTION", "UNIT_POWER_UPDATE", "UNIT_POWER_FREQUENT", "UNIT_MAXPOWER",
	"UNIT_DISPLAYPOWER", "UNIT_NAME_UPDATE", "UNIT_LEVEL", "UNIT_CONNECTION", "UNIT_FLAGS",
	"UNIT_CLASSIFICATION_CHANGED", "UNIT_PORTRAIT_UPDATE",
}
local CAST_EVENTS = {
	"UNIT_SPELLCAST_START", "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_FAILED", "UNIT_SPELLCAST_INTERRUPTED",
	"UNIT_SPELLCAST_DELAYED", "UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_CHANNEL_UPDATE",
	"UNIT_SPELLCAST_CHANNEL_STOP", "UNIT_SPELLCAST_INTERRUPTIBLE", "UNIT_SPELLCAST_NOT_INTERRUPTIBLE",
}
-- the unit behind the token changed (refreshes everything); a unit filter or true
local CHANGE_EVENTS = {
	player = {},
	pet = {UNIT_PET = "player"},
	target = {PLAYER_TARGET_CHANGED = true},
	targettarget = {PLAYER_TARGET_CHANGED = true, UNIT_TARGET = "target"},
	focus = {PLAYER_FOCUS_CHANGED = true},
	focustarget = {PLAYER_FOCUS_CHANGED = true, UNIT_TARGET = "focus"},
}

local function RegisterEvents(f)
	local unit, info = f.fuiUnit, f.info
	for _, event in ipairs(UNIT_EVENTS) do pcall(f.RegisterUnitEvent, f, event, unit) end
	-- the player's faction (a PvP flag) can change how the unit reads
	pcall(f.RegisterUnitEvent, f, "UNIT_FACTION", unit, "player")
	for event, filter in pairs(CHANGE_EVENTS[unit]) do
		if filter == true then pcall(f.RegisterEvent, f, event) else pcall(f.RegisterUnitEvent, f, event, filter) end
	end
	for _, event in ipairs({"PLAYER_ENTERING_WORLD", "RAID_TARGET_UPDATE", "GROUP_ROSTER_UPDATE", "PARTY_LEADER_CHANGED"}) do
		pcall(f.RegisterEvent, f, event)
	end
	pcall(f.RegisterUnitEvent, f, "PLAYER_FLAGS_CHANGED", unit)
	if unit ~= "player" then
		-- your level changes the unit's difficulty colour
		pcall(f.RegisterUnitEvent, f, "UNIT_LEVEL", unit, "player")
	end
	if unit == "target" or unit == "focus" then
		pcall(f.RegisterEvent, f, "QUEST_LOG_UPDATE") -- the quest boss mark
	end
	if unit == "player" then
		for _, event in ipairs({"PLAYER_UPDATE_RESTING", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED"}) do
			pcall(f.RegisterEvent, f, event)
		end
		pcall(f.RegisterUnitEvent, f, "UNIT_THREAT_SITUATION_UPDATE", "player")
	end
	if info.threat then
		-- the glow reads UnitThreatSituation (the situation event); the percent changes with the
		-- unit's threat list
		pcall(f.RegisterUnitEvent, f, "UNIT_THREAT_SITUATION_UPDATE", "player", unit)
		pcall(f.RegisterUnitEvent, f, "UNIT_THREAT_LIST_UPDATE", unit)
	end
	if info.cast then
		for _, event in ipairs(CAST_EVENTS) do pcall(f.RegisterUnitEvent, f, event, unit) end
	end
	if info.combo then
		-- the player's power (combo points), for the target and the player both
		for _, event in ipairs({"UNIT_POWER_UPDATE", "UNIT_POWER_FREQUENT", "UNIT_MAXPOWER", "UNIT_DISPLAYPOWER"}) do
			pcall(f.RegisterUnitEvent, f, event, unit, "player")
		end
		pcall(f.RegisterEvent, f, "COMBO_TARGET_CHANGED")
	end
	f:SetScript("OnEvent", OnEvent)
end

-- Target of target and focus target: the game sends no unit events for them, so they are read
-- five times a second while shown (as the game's own frames do); a new unit behind the token is
-- told by its GUID when readable, else at most once a second.
local function Poll(f, elapsed)
	f.pollWait = (f.pollWait or 0) - elapsed
	if f.pollWait > 0 then return end
	f.pollWait = 0.2
	local unit = f.fuiUnit
	if not UF.Exists(unit) then return end
	UF.UpdateHealth(f)
	UF.UpdatePower(f)
	local guid = UnitGUID(unit)
	local readable = canaccess(guid)
	local same = readable and guid == f.polledGuid
	f.polledGuid = readable and guid or nil
	local now = GetTime()
	if not same and (readable or now - (f.polledAt or 0) >= 1) then
		f.polledAt = now
		UF.UpdateName(f)
		UF.UpdateLevel(f)
		UF.UpdatePortrait(f, true)
		UF.UpdateIndicators(f)
	end
end

local function OnEnter(f)
	UF.SetHover(f, true)
	if GameTooltip:IsForbidden() then return end
	GameTooltip_SetDefaultAnchor(GameTooltip, f)
	GameTooltip:SetUnit(f.fuiUnit)
	GameTooltip:Show()
end

local function OnLeave(f)
	UF.SetHover(f, false)
	if not GameTooltip:IsForbidden() then GameTooltip:Hide() end
end

local function CreateUnitFrame(unit)
	local info = UF.UNITS[unit]
	local f = CreateFrame("Button", "ForeverUI" .. info.key .. "Frame", UIParent, "SecureUnitButtonTemplate,PingableUnitFrameTemplate")
	f.fuiUnit, f.info = unit, info
	f:SetFrameStrata("LOW")
	f:SetFrameLevel(info.size == "small" and 30 or 10)
	f:SetAttribute("unit", unit)
	f:SetAttribute("*type1", "target")
	f:SetAttribute("*type2", "togglemenu")
	f:RegisterForClicks("AnyUp")
	if type(f.SetRolesets) == "function" then pcall(f.SetRolesets, f, "unitFrames") end
	f:SetClampedToScreen(true)
	f:SetScript("OnEnter", OnEnter)
	f:SetScript("OnLeave", OnLeave)
	if info.poll then f:SetScript("OnUpdate", Poll) end
	-- shown by its state driver with no event of ours (a focus coming back into view): read
	-- again at once; hidden: back to full alpha, so it never comes back with the range fade of
	-- a unit it no longer shows (Extras.lua)
	f:HookScript("OnShow", function(self)
		if not UF.started then return end
		UF.UpdateAll(self)
		UF.UpdateAuraSide(self)
		UF.RefreshAuras(self)
	end)
	f:HookScript("OnHide", function(self) self:SetAlpha(1); if self.Portrait.Shade then self.Portrait.Shade:SetAlpha(0) end end)

	UF.Build(f) -- Layout.lua: ring, portrait, plate, bars, texts, icons
	if info.cast then UF.CreateCastBar(f) end
	if info.auras then UF.CreateAuras(f) end
	if info.combo then UF.CreateCombo(f) end
	if info.threat then UF.CreateThreatBadge(f) end
	if info.happiness then UF.CreateHappiness(f) end
	if unit == "player" then UF.CreatePlayerExtras(f) end
	RegisterEvents(f)
	UF.frames[unit] = f
	return f
end


--[[ Visibility and Edit Mode ]]--

-- While Edit Mode is open the frames without a unit show out of combat, with sample values; in
-- a fight the driver goes back to the unit's rule by itself.
UF.previewing = false

local function ApplyDriver(f)
	local driver = f.info.driver
	if not driver then return end
	if UF.previewing then
		RegisterStateDriver(f, "visibility", "[nocombat] show; " .. driver)
	else
		RegisterStateDriver(f, "visibility", driver)
	end
end

local function SetPreview(on)
	UF.previewing = on and true or false
	UF.Protected("uf:drivers", function()
		for _, f in pairs(UF.frames) do ApplyDriver(f) end
	end)
	for _, f in pairs(UF.frames) do
		UF.SetAuraPreview(f, UF.previewing)
		UF.UpdateAll(f)
		if f.fuiUnit == "target" or f.fuiUnit == "focus" then
			f:SetAlpha(1)
			if f.Portrait.Shade then f.Portrait.Shade:SetAlpha(0) end
		end
	end
end


--[[ Positions (F.HUD moves them in the game's Edit Mode) ]]--

-- Saved and defaulted in UIParent units ({point, relPoint, x, y}): the frame's own offsets are in
-- its scaled units, so the Size option would otherwise move the frames. Applied divided by the
-- frame's scale, saved multiplied by it.
local function ApplyPosition(f)
	local saved = UF:DB().positions[f.fuiUnit]
	local p = type(saved) == "table" and saved or f.info.point
	local scale = f:GetScale()
	f:ClearAllPoints()
	f:SetPoint(p[1], UIParent, p[2], p[3] / scale, p[4] / scale)
end

-- (F.HUD's save path, after its drop moved the frame)
local function SavePosition(f)
	local point, _, relPoint, x, y = f:GetPoint(1)
	if type(point) == "string" and type(relPoint) == "string" and type(x) == "number" and type(y) == "number" then
		local scale = f:GetScale()
		UF:DB().positions[f.fuiUnit] = {point, relPoint, x * scale, y * scale}
	end
end

-- Size, scale, layout and place of every frame (out of combat)
function UF.Relayout()
	UF.Protected("uf:layout", function()
		local scale = UF:DB().scale
		for _, f in pairs(UF.frames) do
			f:SetScale(scale)
			UF.Layout(f)
			ApplyPosition(f)
		end
		UF.LayoutBottomContainer()
		UF.UpdateAllFrames()
	end)
end

local function RegisterHUD(f)
	if not F.HUD then return end
	F.HUD:Register(f, {key = "ForeverUIUnit" .. f.info.key, label = L[f.info.label],
		save = SavePosition,
		reset = function()
			UF:DB().positions[f.fuiUnit] = nil
			UF.Protected("uf:position:" .. f.fuiUnit, function() ApplyPosition(f) end)
		end})
end


--[[ Login ]]--

local function BuildUnit(unit, scale)
	local f = CreateUnitFrame(unit)
	f:SetScale(scale)
	UF.Layout(f)
	ApplyPosition(f)
	ApplyDriver(f)
	RegisterHUD(f)
end

-- The game's frames, in this order: the pet frame (always: it lives in the player frame), the
-- player frame's bottom container moved out under ours (Extras.lua), then the player, target
-- and focus frames that ours replace (FocusFrame only with our focus frame on).
local function ParkAll()
	Park("PetFrame")
	if UF.frames.player then
		F.Call(UF.AdoptBottomContainer)
		Park("PlayerFrame")
	end
	if UF.frames.target then
		-- (chosen once: the game's target frame is parked or kept as the menu's owner; a switch of
		-- the interface later asks for a reload, said when it happens)
		local gamepad = IsGamepadUI()
		if gamepad then KeepAsMenuOwner("TargetFrame", UF.frames.target) else Park("TargetFrame") end
		local told = false
		F:RegisterEvent("GAME_PAD_ACTIVE_CHANGED", function()
			if not told and IsGamepadUI() ~= gamepad then
				told = true
				F:Print(F.L.UF_GAMEPAD_RELOAD)
			end
		end)
	end
	if UF.frames.focus then Park("FocusFrame") end
end

-- Each unit on its own (an error in one leaves the others working); the rest runs regardless
local function Start()
	local scale = UF:DB().scale
	for _, unit in ipairs(UF.ORDER) do
		if UF.Wanted(unit) then F.Call(BuildUnit, unit, scale) end
	end
	F.Call(ParkAll)
	if UF.frames.target then
		hadTarget = UF.Exists("target")
		F:RegisterEvent("PLAYER_TARGET_CHANGED", TargetSounds)
	end
	F.Call(UF.StartExtras) -- Extras.lua: the player's cast bar, range fading
	if UF.StartParty then F.Call(UF.StartParty) end -- Party.lua: our party frames
	UF.started = true
	F.Call(UF.UpdateAllFrames)
	F:RegisterEvent("PORTRAITS_UPDATED", function()
		for _, f in pairs(UF.frames) do UF.UpdatePortrait(f, true) end
	end)
	if EventRegistry and EventRegistry.RegisterCallback then
		EventRegistry:RegisterCallback("EditMode.Enter", function() SetPreview(true) end, UF)
		EventRegistry:RegisterCallback("EditMode.Exit", function() SetPreview(false) end, UF)
	end
end

F:RegisterEventOnce("PLAYER_LOGIN", function()
	if not UF:DB().enabled then return end
	-- the aura containers now, even in a fight: made after login they would be access-restricted
	-- (FlareUI's finding); our frames adopt them when they are built
	F.Call(UF.PrepareAuras)
	if InCombatLockdown() then
		-- a /reload in a fight: secure frames can't be set up now, the game's stay until it ends
		F:Print(L.UF_COMBAT_WAIT)
		F:RegisterEventOnce("PLAYER_REGEN_ENABLED", function() F.Call(Start) end)
		return
	end
	Start()
end)
