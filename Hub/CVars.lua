--[[
	Graphics and camera console variables.

	Only values the player changed here are managed: they are stored in the saved
	variables, applied at login and re-applied when the game's graphics presets
	overwrite them. Untouched variables keep whatever the game decides.

	Held variables (CVars:Hold / CVars:Release, at the end): a part of ours that needs a
	variable at its own value for a while (the glow's soft targeting, the fishing volumes, the
	quest sparkle) holds it, and the player's value comes back when the last owner lets go
	and at every logout.
--]]

local _, F = ...
local ns = F.Hub
local L = ns.L

F.AddStrings({
	-- /foui commands (the help of each in the command list)
	CMD_CVARS = "Show graphics/camera values (\"/foui cvars reset\" restores the game defaults)",
	CMD_TAINTLOG = "Turn the game's taint log (Logs\\taint.log) on or off",
	-- graphics and camera
	MODULE_GRAPHICS = "Graphics, camera and interface",
	CV_DENSITY = "Grass density",
	CV_DENSITY_DESC = "How much grass and small plants are drawn on the ground.",
	CV_DIST = "Grass draw distance",
	CV_DIST_DESC = "How far away grass is still drawn.",
	CV_FADE = "Vegetation fade distance",
	CV_FADE_DESC = "Where grass starts fading out, for a smooth transition at the horizon.",
	CV_TERRAIN = "Terrain detail distance",
	CV_TERRAIN_DESC = "How far away the terrain keeps its full detail.",
	CV_OBJFADE = "Object draw distance",
	CV_OBJFADE_DESC = "Scale (in %) of how far trees, rocks and other objects stay visible before fading out.",
	CV_OBJCULL = "Smallest object drawn far away",
	CV_OBJCULL_DESC = "Objects smaller than this are hidden at a distance. Lower values show more small details.",
	CV_REFLECTION = "Water reflections",
	CV_REFLECTION_DESC = "0: none · 1: terrain · 2: terrain and objects · 3: everything.",
	CV_WEATHER = "Weather density",
	CV_WEATHER_DESC = "How much rain, snow and other weather particles are drawn (0 to 3).",
	CV_SHARPEN = "Always sharpen the image",
	CV_SHARPEN_DESC = "Applies the image sharpening filter even when the render scale is 100%.",
	CV_ZOOM = "Max camera distance",
	CV_ZOOM_DESC = "How far the camera can zoom out. The game may limit this value.",
	CV_GAME = "%s (default %s)",
	CVARS_RESET = "the graphics and camera values changed here are back to the game defaults.",
	TAINTLOG_ON = "taint log |cff00ff00on|r. Play until the error happens again, then /reload or log out: the details are in Logs\\taint.log.",
	TAINTLOG_OFF = "taint log |cffff6060off|r.",
	CV_NAMEPLATES = "Nameplate distance",
	CV_NAMEPLATES_DESC = "How far away nameplates are shown. The game may limit this value.",
	CV_COOLDOWNS = "Cooldown numbers on action buttons",
	CV_COOLDOWNS_DESC = "Shows the remaining time as numbers on buttons that are cooling down (built into the game).",
	CV_BGSOUND = "Sound while the game is in the background",
	CV_BGSOUND_DESC = "Keeps playing sounds when you alt-tab out of the game.",
	CV_AUTOLOOT = "Auto loot",
	CV_AUTOLOOT_DESC = "Loots everything with a click. Holding Shift does the opposite.",
	CV_KEYDOWN = "Cast on key press",
	CV_KEYDOWN_DESC = "Action buttons fire when the key is pressed instead of released.",
	-- graphics: sections, captions and performance values
	GRAPHICS_PERF = "Performance (lighter on the CPU)",
	GRAPHICS_PERF_NOTE = "WoW runs almost everything on one main thread, so on most PCs the processor limits the frame rate, not the video card. These values decide how much work each frame gives that thread.",
	GRAPHICS_WORLD = "Scenery and distance",
	CAMERA_SECTION = "Camera and nameplates",
	GAMEPLAY_SECTION = "Buttons, loot and sound",
	CV_NOLIMIT = "No limit",
	CV_SHADOWS = "Shadow quality",
	CV_SHADOWS_DESC = "Resolution and reach of the shadows. Outside raids; inside them the game's raid settings apply.",
	CV_SHADOWS_IMPACT = "Every level up draws the scene again for the shadows: one of the heaviest values in cities and raids.",
	CV_SHADOW_0 = "Low", CV_SHADOW_1 = "Fair", CV_SHADOW_2 = "Good",
	CV_SHADOW_3 = "High", CV_SHADOW_4 = "Ultra", CV_SHADOW_5 = "Ultra High",
	CV_DOODAD = "Object detail at a distance",
	CV_DOODAD_DESC = "How far trees, rocks and props keep their detailed model before switching to a simpler one (100 = game default).",
	CV_DOODAD_IMPACT = "Above 100, more full models every frame: more work for the main thread.",
	CV_OBJFADE_IMPACT = "Above 100, more objects stay on screen at once; each one is one more draw call for the CPU.",
	CV_PHYSICS = "Character physics",
	CV_PHYSICS_DESC = "Cloaks, hair and accessories swinging as characters move.",
	CV_PHYSICS_IMPACT = "With NPCs on, it simulates every character nearby: heavy where there are crowds.",
	CV_PHYSICS_0 = "None", CV_PHYSICS_1 = "Player only", CV_PHYSICS_2 = "Player and NPCs",
	CV_RENDERSCALE = "Render scale",
	CV_RENDERSCALE_DESC = "The game's internal resolution compared to the screen. Above 100% it draws more pixels and shrinks them to the screen (sharper).",
	CV_RENDERSCALE_IMPACT = "Video card only: 110% is about 21% more pixels. Frees the GPU, not the CPU.",
	CV_MAXFPS = "Frame rate limit",
	CV_MAXFPS_DESC = "Highest frames per second while the game is in the foreground. 0 = no limit.",
	CV_MAXFPS_IMPACT = "A cap a bit under the monitor's rate (157 for 160 Hz) stops work on frames the screen never shows: less heat and steadier frame times.",
	CV_DENSITY_IMPACT = "More grass tufts every frame; in open fields it weighs on both.",
	CV_DIST_IMPACT = "The farther, the more grass drawn at the same time.",
	CV_FADE_IMPACT = "Small cost: it only smooths the transition.",
	CV_TERRAIN_IMPACT = "More terrain in high detail; costs the most while running and flying.",
	CV_OBJCULL_IMPACT = "Lower values draw more small objects far away: more work for the CPU.",
	CV_REFLECTION_IMPACT = "Reflections draw part of the scene again on the water; 3 is expensive near rivers and lakes.",
	CV_WEATHER_IMPACT = "More particles in rain and snow; it only costs while there is weather.",
	CV_SHARPEN_IMPACT = "Almost free.",
	CV_NAMEPLATES_IMPACT = "More nameplates on screen to update; weighs in cities and raids.",
}, {
	CMD_CVARS = "Mostra os valores de gráficos e câmera (\"/foui cvars reset\" volta aos padrões do jogo)",
	CMD_TAINTLOG = "Liga ou desliga o registro de taint do jogo (Logs\\taint.log)",
	MODULE_GRAPHICS = "Gráficos, câmera e interface",
	CV_DENSITY = "Densidade da grama",
	CV_DENSITY_DESC = "Quanta grama e vegetação rasteira é desenhada no chão.",
	CV_DIST = "Distância da grama",
	CV_DIST_DESC = "Até que distância a grama continua sendo desenhada.",
	CV_FADE = "Transição da vegetação",
	CV_FADE_DESC = "Onde a grama começa a sumir, para uma transição suave no horizonte.",
	CV_TERRAIN = "Distância de detalhe do terreno",
	CV_TERRAIN_DESC = "Até que distância o terreno mantém o detalhe completo.",
	CV_OBJFADE = "Distância dos objetos",
	CV_OBJFADE_DESC = "Escala (em %) de até onde árvores, pedras e outros objetos continuam visíveis antes de sumir.",
	CV_OBJCULL = "Menor objeto desenhado ao longe",
	CV_OBJCULL_DESC = "Objetos menores que isso somem à distância. Valores menores mostram mais detalhes pequenos.",
	CV_REFLECTION = "Reflexos na água",
	CV_REFLECTION_DESC = "0: nenhum · 1: terreno · 2: terreno e objetos · 3: tudo.",
	CV_WEATHER = "Densidade do clima",
	CV_WEATHER_DESC = "Quanta chuva, neve e outras partículas de clima são desenhadas (0 a 3).",
	CV_SHARPEN = "Sempre aplicar nitidez",
	CV_SHARPEN_DESC = "Aplica o filtro de nitidez na imagem mesmo com a escala de renderização em 100%.",
	CV_ZOOM = "Distância máxima da câmera",
	CV_ZOOM_DESC = "Até onde a câmera pode se afastar. O jogo pode limitar esse valor.",
	CV_GAME = "%s (padrão %s)",
	CVARS_RESET = "os valores de gráficos e câmera mudados aqui voltaram ao padrão do jogo.",
	TAINTLOG_ON = "registro de taint |cff00ff00ligado|r. Jogue até o erro acontecer de novo e depois dê /reload ou saia: os detalhes ficam em Logs\\taint.log.",
	TAINTLOG_OFF = "registro de taint |cffff6060desligado|r.",
	CV_NAMEPLATES = "Distância das placas de nome",
	CV_NAMEPLATES_DESC = "Até que distância as placas de nome aparecem. O jogo pode limitar esse valor.",
	CV_COOLDOWNS = "Números de recarga nos botões de ação",
	CV_COOLDOWNS_DESC = "Mostra o tempo restante em números nos botões em recarga (recurso do próprio jogo).",
	CV_BGSOUND = "Som com o jogo em segundo plano",
	CV_BGSOUND_DESC = "Continua tocando os sons quando você sai do jogo com Alt+Tab.",
	CV_AUTOLOOT = "Saque automático",
	CV_AUTOLOOT_DESC = "Saqueia tudo com um clique. Segurar Shift faz o contrário.",
	CV_KEYDOWN = "Ação ao apertar a tecla",
	CV_KEYDOWN_DESC = "Os botões de ação disparam ao apertar a tecla, não ao soltar.",
	GRAPHICS_PERF = "Desempenho (aliviar a CPU)",
	GRAPHICS_PERF_NOTE = "O WoW roda quase tudo numa única thread principal, então na maioria dos PCs quem limita o FPS é o processador, não a placa de vídeo. Estes valores decidem quanto trabalho cada quadro dá a essa thread.",
	GRAPHICS_WORLD = "Paisagem e distância",
	CAMERA_SECTION = "Câmera e placas de nome",
	GAMEPLAY_SECTION = "Botões, saque e som",
	CV_NOLIMIT = "Sem limite",
	CV_SHADOWS = "Qualidade das sombras",
	CV_SHADOWS_DESC = "Resolução e alcance das sombras. Vale fora de raides; dentro delas vale o ajuste de raide do jogo.",
	CV_SHADOWS_IMPACT = "Cada nível acima redesenha a cena para as sombras: um dos valores que mais pesam em cidades e raides.",
	CV_SHADOW_0 = "Baixo", CV_SHADOW_1 = "Razoável", CV_SHADOW_2 = "Bom",
	CV_SHADOW_3 = "Alto", CV_SHADOW_4 = "Ultra", CV_SHADOW_5 = "Ultra Alto",
	CV_DOODAD = "Detalhe dos objetos à distância",
	CV_DOODAD_DESC = "Até onde árvores, pedras e enfeites mantêm o modelo detalhado antes de trocar por um mais simples (100 = padrão do jogo).",
	CV_DOODAD_IMPACT = "Acima de 100, mais modelos completos a cada quadro: mais trabalho para a thread principal.",
	CV_OBJFADE_IMPACT = "Acima de 100, mais objetos ficam na tela ao mesmo tempo; cada um é uma chamada de desenho a mais para a CPU.",
	CV_PHYSICS = "Física dos personagens",
	CV_PHYSICS_DESC = "Capas, cabelos e acessórios balançando quando os personagens se movem.",
	CV_PHYSICS_IMPACT = "Com os PNJs, simula todos os personagens por perto: pesa onde há multidão.",
	CV_PHYSICS_0 = "Nenhuma", CV_PHYSICS_1 = "Só o jogador", CV_PHYSICS_2 = "Jogador e PNJs",
	CV_RENDERSCALE = "Escala de renderização",
	CV_RENDERSCALE_DESC = "A resolução interna do jogo em relação à tela. Acima de 100% desenha mais pixels e os reduz para a tela (mais nítido).",
	CV_RENDERSCALE_IMPACT = "Só na placa de vídeo: 110% são uns 21% a mais de pixels. Libera a GPU, não a CPU.",
	CV_MAXFPS = "Limite de FPS",
	CV_MAXFPS_DESC = "Máximo de quadros por segundo com o jogo em primeiro plano. 0 = sem limite.",
	CV_MAXFPS_IMPACT = "Um teto um pouco abaixo da taxa do monitor (157 para 160 Hz) evita trabalho em quadros que a tela nunca mostra: menos calor e tempo de quadro mais estável.",
	CV_DENSITY_IMPACT = "Mais tufos de grama a cada quadro; em campos abertos pesa nas duas.",
	CV_DIST_IMPACT = "Quanto mais longe, mais grama desenhada ao mesmo tempo.",
	CV_FADE_IMPACT = "Custo pequeno: só suaviza a transição.",
	CV_TERRAIN_IMPACT = "Mais terreno em alto detalhe; pesa mais ao correr e voar.",
	CV_OBJCULL_IMPACT = "Valores menores desenham mais objetos pequenos ao longe: mais trabalho para a CPU.",
	CV_REFLECTION_IMPACT = "Os reflexos redesenham parte da cena na água; 3 é caro perto de rios e lagos.",
	CV_WEATHER_IMPACT = "Mais partículas na chuva e na neve; só pesa quando há clima.",
	CV_SHARPEN_IMPACT = "Custo quase nulo.",
	CV_NAMEPLATES_IMPACT = "Mais placas na tela para atualizar; pesa em cidades e raides.",
})

local CVars = ns:NewModule("CVars")

local GetCVar = C_CVar and C_CVar.GetCVar or GetCVar
local SetCVar = C_CVar and C_CVar.SetCVar or SetCVar
local GetCVarDefault = C_CVar and C_CVar.GetCVarDefault or GetCVarDefault

local function Choices(prefix)
	return function(value)
		return L[prefix .. math.floor(value + 0.5)] or tostring(value)
	end
end

local function Percent(value)
	return ("%d%%"):format(math.floor(value * 100 + 0.5))
end

local function FpsLimit(value)
	return value == 0 and L.CV_NOLIMIT or ("%d"):format(value)
end

--[[
	Ranges follow the usual console values; the client may clamp them further,
	which is why every write is read back.

	group:   section of the options pages (CVars.groups below)
	desc:    what it does; impact: what it costs, shown with its cost tag
	cost:    "cpu", "gpu" or "both"
	suggest: value applied by "Apply suggested values" (lighter on the CPU)
	toggle:  on/off variable that enables this one (0 here turns it off)
--]]
CVars.list = {
	-- performance: what weighs on the main thread, the usual bottleneck of the game
	{name = "graphicsShadowQuality", group = "perf", label = "CV_SHADOWS", desc = "CV_SHADOWS_DESC",
		impact = "CV_SHADOWS_IMPACT", cost = "both", suggest = 4, min = 0, max = 5, step = 1, format = Choices("CV_SHADOW_")},
	{name = "doodadLodScale", group = "perf", label = "CV_DOODAD", desc = "CV_DOODAD_DESC",
		impact = "CV_DOODAD_IMPACT", cost = "cpu", suggest = 100, min = 50, max = 200, step = 10, format = "%d"},
	{name = "lodObjectFadeScale", group = "perf", label = "CV_OBJFADE", desc = "CV_OBJFADE_DESC",
		impact = "CV_OBJFADE_IMPACT", cost = "cpu", suggest = 100, min = 50, max = 300, step = 10, format = "%d"},
	{name = "physicsLevel", group = "perf", label = "CV_PHYSICS", desc = "CV_PHYSICS_DESC",
		impact = "CV_PHYSICS_IMPACT", cost = "cpu", suggest = 1, min = 0, max = 2, step = 1, format = Choices("CV_PHYSICS_")},
	{name = "RenderScale", group = "perf", label = "CV_RENDERSCALE", desc = "CV_RENDERSCALE_DESC",
		impact = "CV_RENDERSCALE_IMPACT", cost = "gpu", suggest = 1, min = 0.5, max = 2, step = 0.05, format = Percent},
	{name = "maxFPS", group = "perf", toggle = "useMaxFPS", label = "CV_MAXFPS", desc = "CV_MAXFPS_DESC",
		impact = "CV_MAXFPS_IMPACT", cost = "both", min = 0, max = 300, step = 1, format = FpsLimit},

	-- scenery and distance
	{name = "groundEffectDensity", group = "world", label = "CV_DENSITY", desc = "CV_DENSITY_DESC",
		impact = "CV_DENSITY_IMPACT", cost = "both", min = 16, max = 256, step = 8, format = "%d"},
	{name = "groundEffectDist", group = "world", label = "CV_DIST", desc = "CV_DIST_DESC",
		impact = "CV_DIST_IMPACT", cost = "both", min = 10, max = 500, step = 10, format = "%d"},
	{name = "groundEffectFade", group = "world", label = "CV_FADE", desc = "CV_FADE_DESC",
		impact = "CV_FADE_IMPACT", cost = "gpu", min = 0, max = 500, step = 10, format = "%d"},
	{name = "terrainLodDist", group = "world", label = "CV_TERRAIN", desc = "CV_TERRAIN_DESC",
		impact = "CV_TERRAIN_IMPACT", cost = "both", min = 100, max = 1000, step = 25, format = "%d"},
	{name = "lodObjectCullSize", group = "world", label = "CV_OBJCULL", desc = "CV_OBJCULL_DESC",
		impact = "CV_OBJCULL_IMPACT", cost = "cpu", min = 0, max = 40, step = 1, format = "%d"},
	{name = "reflectionMode", group = "world", label = "CV_REFLECTION", desc = "CV_REFLECTION_DESC",
		impact = "CV_REFLECTION_IMPACT", cost = "both", min = 0, max = 3, step = 1, format = "%d"},
	{name = "weatherDensity", group = "world", label = "CV_WEATHER", desc = "CV_WEATHER_DESC",
		impact = "CV_WEATHER_IMPACT", cost = "gpu", min = 0, max = 3, step = 1, format = "%d"},
	{name = "ResampleAlwaysSharpen", group = "world", label = "CV_SHARPEN", desc = "CV_SHARPEN_DESC",
		impact = "CV_SHARPEN_IMPACT", cost = "gpu", bool = true},

	-- camera and nameplates
	{name = "cameraDistanceMaxZoomFactor", group = "camera", label = "CV_ZOOM", desc = "CV_ZOOM_DESC", min = 1, max = 4, step = 0.1, format = "%.1f"},
	{name = "nameplateMaxDistance", group = "camera", label = "CV_NAMEPLATES", desc = "CV_NAMEPLATES_DESC",
		impact = "CV_NAMEPLATES_IMPACT", cost = "cpu", min = 10, max = 60, step = 1, format = "%d"},

	-- buttons, loot and sound
	{name = "ActionButtonUseKeyDown", group = "gameplay", label = "CV_KEYDOWN", desc = "CV_KEYDOWN_DESC", bool = true},
	{name = "countdownForCooldowns", group = "gameplay", label = "CV_COOLDOWNS", desc = "CV_COOLDOWNS_DESC", bool = true},
	{name = "autoLootDefault", group = "gameplay", label = "CV_AUTOLOOT", desc = "CV_AUTOLOOT_DESC", bool = true},
	{name = "Sound_EnableSoundWhenGameIsInBG", group = "gameplay", label = "CV_BGSOUND", desc = "CV_BGSOUND_DESC", bool = true},
}
-- page: the options page each section goes to (Options.lua)
CVars.groups = {
	{key = "perf", page = "graphics", title = "GRAPHICS_PERF", note = "GRAPHICS_PERF_NOTE"},
	{key = "world", page = "graphics", title = "GRAPHICS_WORLD"},
	{key = "camera", page = "camera", title = "CAMERA_SECTION"},
	{key = "gameplay", page = "camera", title = "GAMEPLAY_SECTION"},
}
for _, info in ipairs(CVars.list) do
	if info.bool then
		info.min, info.max, info.step, info.format = 0, 1, 1, "%d"
	end
end

function CVars:Format(info, value)
	local format = info.format
	return type(format) == "function" and format(value) or format:format(value)
end

-- Changing one of these makes the game reset the variables above (ground effects,
-- view distance, objects, shadows, water and weather).
local presets = {}
for _, preset in ipairs({"graphicsQuality", "graphicsGroundEffects", "graphicsGroundClutter", "graphicsViewDistance",
	"graphicsEnvironmentDetail", "graphicsLiquidDetail", "graphicsParticleDensity"}) do
	presets[preset] = true
	presets["RAID" .. preset] = true
end

local managed = {} -- name -> info for the variables in CVars.list
local toggles = {} -- on/off variable -> info of the variable it enables
for _, info in ipairs(CVars.list) do
	managed[info.name] = info
	if info.toggle then
		toggles[info.toggle] = info
	end
end

local saved -- ns.db.cvars: name -> value chosen by the player
local writing -- set while this module writes, so its own writes are not adopted
local Held -- (below) the player's value of a variable one of our parts holds now, or nil

function CVars:Exists(name)
	return GetCVar(name) ~= nil
end

-- A variable with an on/off toggle reads 0 while the toggle is off.
local function ToggledOff(info, getter)
	return info and info.toggle and GetCVar(info.toggle) ~= nil and getter(info.toggle) == "0"
end

function CVars:Get(name)
	if ToggledOff(managed[name], GetCVar) then return 0 end
	return tonumber(GetCVar(name))
end

function CVars:GetDefault(name)
	if not GetCVarDefault then return end
	if ToggledOff(managed[name], GetCVarDefault) then return 0 end
	return tonumber(GetCVarDefault(name))
end

function CVars:IsManaged(name)
	return saved[name] ~= nil
end

local function Write(name, value)
	if not CVars:Exists(name) then return end
	-- held by one of our parts: the value it gets back when they let go
	if Held(name, value) then return end
	local toggle = managed[name] and managed[name].toggle
	ns:RunOutOfCombat("cvar:" .. name, function()
		writing = true
		if toggle and GetCVar(toggle) ~= nil then
			-- 0 turns the toggle off and leaves the value itself alone
			SetCVar(toggle, tonumber(value) == 0 and "0" or "1")
			if tonumber(value) ~= 0 then SetCVar(name, value) end
		else
			SetCVar(name, value)
		end
		writing = false
	end)
end

-- Stores and applies a value; returns the value the game actually kept.
function CVars:Set(name, value)
	saved[name] = value
	Write(name, value)
	return self:Get(name)
end

function CVars:Reset(name)
	saved[name] = nil
	if not GetCVarDefault or not self:Exists(name) then return end
	local toggle = managed[name] and managed[name].toggle
	if Held(name, GetCVarDefault(name)) then return end
	ns:RunOutOfCombat("cvar:" .. name, function()
		writing = true
		local default = GetCVarDefault(name)
		if default then SetCVar(name, default) end
		local toggleDefault = toggle and GetCVar(toggle) ~= nil and GetCVarDefault(toggle)
		if toggleDefault then SetCVar(toggle, toggleDefault) end
		writing = false
	end)
end

-- Applies every suggested value (the lighter ones for the CPU).
function CVars:ApplySuggested()
	for _, info in ipairs(self.list) do
		if info.suggest ~= nil and self:Exists(info.name) then
			self:Set(info.name, info.suggest)
		end
	end
end

-- Only what was changed here: the rest is the player's, from the game's own options.
function CVars:ResetAll()
	local names = {}
	for name in pairs(saved) do names[#names + 1] = name end
	for _, name in ipairs(names) do
		self:Reset(name)
	end
end

function CVars:ApplyAll()
	for name, value in pairs(saved) do
		local current, wanted = self:Get(name), tonumber(value)
		-- the game keeps floats with extra digits (1.1 reads back as 1.1000000238419)
		if managed[name] and wanted and (not current or math.abs(current - wanted) > 0.001) then
			Write(name, value)
		end
	end
end

local HeldWritten -- (below) someone else wrote a held variable

local function OnCVarSet(name, value)
	if writing or type(name) ~= "string" then return end
	HeldWritten(name)
	if managed[name] then
		-- changed by the game options or another addon: follow it when this one manages it
		if saved[name] ~= nil then
			saved[name] = tonumber(value) or saved[name]
		end
	elseif toggles[name] then
		local info = toggles[name]
		if saved[info.name] ~= nil then
			saved[info.name] = CVars:Get(info.name) or saved[info.name]
		end
	elseif presets[name] then
		ns:Defer("cvars-apply", function() CVars:ApplyAll() end)
	end
end

local function PrintValues()
	for _, info in ipairs(CVars.list) do
		local name = info.name
		local current = CVars:Get(name)
		local text
		if current == nil then
			text = L.CV_MISSING
		else
			text = L.CV_GAME:format(CVars:Format(info, current), CVars:Format(info, CVars:GetDefault(name) or current))
			if CVars:IsManaged(name) then
				text = text .. " " .. F.Theme.Paint("accent", L.CV_MANAGED)
			end
		end
		print(("  |cffffd200%s|r (%s): %s"):format(L[info.label], name, text))
	end
end


--[[ Held variables ]]--

--[[
	CVars:Hold(owner, name, value): one of our parts (owner: any key of its own, "glow",
	"fishing"...) needs name at value for a while. The player's value is kept at the first
	hold; while several owners hold the same variable, the latest hold's value counts.
	CVars:Release(owner[, name]): the owner lets go of name (of all it holds, without name).
	When the last owner lets go the player's value comes back, unless it is no longer ours
	(the player changed it meanwhile: then theirs stays).

	At every logout (a /reload too: the owners hold again after it) the player's values come
	back, so turning ForeverUI off never leaves ours behind. ns.db.cvarHolds keeps the player's
	value and ours in the saved data: at the next login a variable no one holds again is given
	back where the client still has ours (a crash, a logout in combat).

	A write by someone else to a held variable (the game's options, a graphics preset, another
	addon, the account settings arriving after login) is the player's new value, the one given
	back later; ours is written again on the next frame. Our own writes are marked (writing),
	so neither this nor the options above take them for the player's. A secure variable is
	not written in combat (it waits for the end of it), like the options' own writes.
--]]

local holds -- ns.db.cvarHolds: name -> {player = the player's value, held = ours} (saved)
local owners = {} -- name -> {{owner, value}, ...}, the latest hold last (this session only)
local byLower = {} -- lower-case name -> the name the holds use (variables ignore case)
local leaving = false -- after the logout gave everything back: no more holds
-- lower-case names the client reads only when the game starts: not given back at logout (the
-- player's value would be the one read at the next start, before ours is held again)
local atStartup = {}

local function ReadCVar(name)
	local ok, value = pcall(GetCVar, name)
	if ok and type(value) == "string" then return value end
end

local function Same(a, b)
	if a == b then return true end
	local x, y = tonumber(a), tonumber(b)
	return x ~= nil and y ~= nil and math.abs(x - y) < 0.001
end

-- Secure variables can't be written by addons in combat; one the client doesn't describe
-- counts as secure.
local function Secure(name)
	local info = C_CVar and C_CVar.GetCVarInfo
	if not info then return true end
	local ok, value, _, _, _, _, secure = pcall(info, name)
	return not ok or value == nil or secure ~= false
end

local function Put(name, value)
	writing = true
	pcall(SetCVar, name, value)
	writing = false
end

local function Canonical(name)
	return byLower[name:lower()] or name
end

-- Writes what a held variable should hold now: the latest owner's value, or the player's
-- when no one holds it any more (then the entry goes).
local function Sync(name)
	local hold = holds[name]
	if not hold then return end
	if InCombatLockdown() and Secure(name) then
		ns:RunOutOfCombat("cvarhold:" .. name, function() Sync(name) end)
		return
	end
	local list = owners[name]
	local top = list and list[#list]
	if top then
		if not Same(ReadCVar(name), top[2]) then Put(name, top[2]) end
		hold.held = ReadCVar(name) or top[2] -- (what the client kept: it may round or clamp)
	else
		if Same(ReadCVar(name), hold.held) then Put(name, hold.player) end
		holds[name] = nil
		owners[name] = nil
	end
end

-- Held now by one of our parts: value (when given) becomes the player's, the one given back
-- later. Returns whether it is held (the options' own writes then wait).
function Held(name, value)
	if type(name) ~= "string" then return false end
	name = Canonical(name)
	local hold, list = holds and holds[name], owners[name]
	if not (hold and list and list[1]) then return false end
	if value ~= nil then hold.player = tostring(value) end
	return true
end

function HeldWritten(name)
	if leaving or not holds or type(name) ~= "string" then return end
	name = Canonical(name)
	local hold, list = holds[name], owners[name]
	if not (hold and list and list[1]) then return end
	local now = ReadCVar(name)
	if now == nil or Same(now, hold.held) then return end
	hold.player = now
	ns:Defer("cvarhold:" .. name, function() Sync(name) end)
end

-- Returns whether the variable is held now (false: this client doesn't have it).
function CVars:Hold(owner, name, value)
	if leaving or not holds or type(name) ~= "string" or value == nil then return false end
	name = Canonical(name)
	local current = ReadCVar(name)
	if current == nil then return false end
	value = tostring(value)
	local list = owners[name]
	if not (list and list[1]) then
		list = {}
		owners[name] = list
		byLower[name:lower()] = name
		local hold = holds[name]
		if not hold then
			holds[name] = {player = current, held = current}
		elseif not Same(current, hold.held) then
			-- (left by the last session but given back since, or changed: the client's is the player's)
			hold.player = current
		end
	end
	for i = #list, 1, -1 do
		if list[i][1] == owner then table.remove(list, i) end
	end
	list[#list + 1] = {owner, value}
	Sync(name)
	return true
end

-- A variable the client reads only when the game starts: kept at logout while held (given back
-- when its last owner lets go, effective at the next start).
function CVars:ReadAtStartup(name)
	if type(name) == "string" then atStartup[name:lower()] = true end
end

function CVars:Release(owner, name)
	if not holds then return end
	if name == nil then
		for held in pairs(owners) do self:Release(owner, held) end
		return
	end
	name = Canonical(name)
	local list = owners[name]
	if not list then return end
	local found = false
	for i = #list, 1, -1 do
		if list[i][1] == owner then
			table.remove(list, i)
			found = true
		end
	end
	if found and not leaving then Sync(name) end
end

-- The player's value of a variable: the one kept while it is held (and true), else what the
-- client has now.
function CVars:PlayerValue(name)
	if Held(name) then return holds[Canonical(name)].player, true end
	return ReadCVar(name), false
end

-- Data of an older version: a variable it had written (ours; default: what the client has
-- now) and the player's value it kept. Taken as a hold of the last session: given back at
-- login if no one holds it again.
function CVars:Leftover(name, player, ours)
	if not holds or type(name) ~= "string" or player == nil or holds[Canonical(name)] then return end
	local current = ReadCVar(name)
	if current == nil then return end
	holds[name] = {player = tostring(player), held = ours ~= nil and tostring(ours) or current}
	byLower[name:lower()] = name
end

-- What the last session left (no owner holds it again by now): given back where the client
-- still has ours.
local function SettleLeftovers()
	local names = {}
	for name in pairs(holds) do
		if not (owners[name] and owners[name][1]) then names[#names + 1] = name end
	end
	for _, name in ipairs(names) do Sync(name) end
end

-- At the logout every held variable gets the player's value back (the entries stay in the
-- saved data until the next login settles them). A secure one can't be written in combat:
-- that login gives it back.
local function GiveBack()
	leaving = true
	local combat = InCombatLockdown()
	for name, list in pairs(owners) do
		local hold = holds[name]
		if hold and list[1] and not atStartup[name:lower()] and not (combat and Secure(name))
			and Same(ReadCVar(name), hold.held) then
			Put(name, hold.player)
		end
	end
end


--[[ Module ]]--

function CVars:OnInitialize()
	saved = ns.db.cvars
	holds = ns.db.cvarHolds
	for name in pairs(holds) do
		if type(holds[name]) ~= "table" or holds[name].player == nil then
			holds[name] = nil
		else
			byLower[name:lower()] = name
		end
	end
end

function CVars:OnLogin()
	if C_CVar and C_CVar.SetCVar then
		hooksecurefunc(C_CVar, "SetCVar", OnCVarSet)
	end
	if _G.SetCVar and _G.SetCVar ~= (C_CVar and C_CVar.SetCVar) then
		hooksecurefunc("SetCVar", OnCVarSet)
	end
	-- (the game's own changes: presets, account settings arriving)
	ns:RegisterEvent("CVAR_UPDATE", function(_, name)
		if not writing then HeldWritten(name) end
	end)
	ns:RegisterEvent("PLAYER_LOGOUT", GiveBack)
	SettleLeftovers()
	self:ApplyAll()

	ns:RegisterCommand("cvars", function(arg)
		if arg == "reset" then
			CVars:ResetAll()
			ns:Print(L.CVARS_RESET)
		else
			ns:Print(L.MODULE_GRAPHICS)
			PrintValues()
		end
	end, L.CMD_CVARS)

	-- The game's own taint log (Logs\taint.log) names which addon code tainted a blocked call.
	ns:RegisterCommand("taintlog", function()
		local on = GetCVar("taintLog") ~= "0"
		SetCVar("taintLog", on and "0" or "1")
		ns:Print(on and L.TAINTLOG_OFF or L.TAINTLOG_ON)
	end, L.CMD_TAINTLOG)
end
