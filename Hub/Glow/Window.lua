--[[
	Glow window. Two pages, picked by the tabs under its title bar:

	Look: at the top, the kinds of objects that glow, each with its icon, its box and its
	color; below, on the left, the preview of the kind picked there (Preview.lua) and, on
	the right, its look: effect, size, intensity, height, name and icon. "All" sets the look
	of every object; a kind may have its own.

	Settings: detection (range, direction, exclusive mode, interact key, ignored objects),
	general switches, when to hide the light, and the area cut out around the character.

	The window only shows settings and asks Glow.lua to change them; it rebuilds nothing
	when they change, it refreshes its controls. Drawn with the design system (F.UI,
	F.Theme): tiles for the kinds and the effects, the picked one lit in the accent.
--]]

local _, F = ...
local ns = F.Hub
local L = F.L
local FX = ns.GlowFX
local T = F.Theme
local Skin = T.Skin
local UI = F.UI

F.AddStrings({
	GLOW_TITLE = "ForeverUI · Object glow",
	GLOW_TAB_LOOK = "Look",
	GLOW_SETTINGS = "Settings",
	GLOW_LOOK_OF = "Look: %s",
	GLOW_ALL = "All",
	GLOW_FOOTER = "ForeverUI %s  ·  /foui glow debug · status · ignore",
	GLOW_OPEN = "Open the object glow window",
	GLOW_OPEN_TIP = "Effects, colors and sizes for each kind of object, with a 3D preview.",
	GLOW_SECTION_HINT = "Lights up the object you are about to use (ore, herbs, quest objects, chests, the fishing bobber, corpses with loot), using the game's own soft targeting.",
	GLOW_SCOPE_ALL_TIP = "Sets the look of every kind of object. A kind with its own look keeps it until you set it here.",
	GLOW_SCOPE_ONE_TIP = "Sets the look of this kind only. The box turns its light on or off; the swatch is its color.",
	GLOW_SHARED = "Use the look of all objects",
	GLOW_SHARED_TIP = "This kind loses its own look and takes the one set under All.",
	GLOW_EFFECT = "Effect",
	GLOW_FX_MARKER = "Marker",
	GLOW_FX_MARKER_TIP = "A quiet ring on the ground under the object, tightening a little when it is in reach.",
	GLOW_FX_OUTLINE = "Outline",
	GLOW_FX_OUTLINE_TIP = "A soft light around the object and the same ring on the ground under it.",
	GLOW_FX_AURA = "Aura",
	GLOW_FX_AURA_TIP = "A ring of light with comets and motes turning around the object.",
	GLOW_FX_SUBTLE = "Subtle",
	GLOW_FX_SUBTLE_TIP = "A soft halo that breathes, nothing more.",
	GLOW_FX_SIGIL = "Sigil",
	GLOW_FX_SIGIL_TIP = "A circle of runes and a star turning opposite ways.",
	GLOW_FX_BRACKETS = "Brackets",
	GLOW_FX_BRACKETS_TIP = "Corners searching as a diamond, locking on as a square when in reach.",
	GLOW_FX_VORTEX = "Vortex",
	GLOW_FX_VORTEX_TIP = "Arms of light winding into the object, like a portal opening.",
	GLOW_FX_RIFT = "Rift",
	GLOW_FX_RIFT_TIP = "A black hole ringed with light, pulling shards in.",
	GLOW_FX_FLAME = "Flame",
	GLOW_FX_FLAME_TIP = "Tongues of fire, embers and smoke rising from the object.",
	GLOW_FX_STORM = "Storm",
	GLOW_FX_STORM_TIP = "A dark cloud above the object, lightning striking it.",
	GLOW_FX_BEAM = "Beam",
	GLOW_FX_BEAM_TIP = "A column of light rising from the object: seen from afar.",
	GLOW_FX_GEYSER = "Geyser",
	GLOW_FX_GEYSER_TIP = "A fountain of sparks thrown up and falling around the object.",
	GLOW_FX_BEACON = "Beacon",
	GLOW_FX_BEACON_TIP = "A crystal floating above the object.",
	GLOW_FX_ORBIT = "Orbit",
	GLOW_FX_ORBIT_TIP = "Three motes on tilted orbits, like around a nucleus.",
	GLOW_FX_SPIRIT = "Spirit",
	GLOW_FX_SPIRIT_TIP = "Two wisps dancing around the object, trailing light.",
	GLOW_FX_RIPPLE = "Ripple",
	GLOW_FX_RIPPLE_TIP = "Rings spreading on the ground around the object.",
	GLOW_FX_SPARKLE = "Sparkles",
	GLOW_FX_SPARKLE_TIP = "Stars lighting up and going out all around the object.",
	GLOW_SIZE = "Size",
	GLOW_SIZE_TIP = "Size of the light, in pixels at the nameplate's scale.",
	GLOW_INTENSITY = "Intensity",
	GLOW_INTENSITY_TIP = "How bright the light is. The name stays readable.",
	GLOW_OFFSET = "Vertical offset",
	GLOW_OFFSET_TIP = "Height of the light against the object's nameplate. Negative: lower, on the object.",
	GLOW_SILHOUETTE = "Pass behind my character",
	GLOW_SILHOUETTE_TIP = "The light is cut out around your character when the object is farther away, so it seems to pass behind. Its area is set under Settings.",
	GLOW_FADE = "Fade with the nameplate",
	GLOW_FADE_TIP = "The light fades when the game fades the object's nameplate (object behind scenery...).",
	GLOW_SHOW_NAME = "Show the name",
	GLOW_SHOW_NAME_TIP = "The object's name above the light, in its color.",
	GLOW_SHOW_ICON = "Show the icon",
	GLOW_SHOW_ICON_TIP = "The icon of the kind of object (ore, herb, quest...) beside the name.",
	GLOW_TEXT_SIZE = "Text size",
	GLOW_TEXT_SIZE_TIP = "Size of the name, against the interface's font.",
	GLOW_FONT = "Font",
	GLOW_FONT_GAME = "Interface font",
	GLOW_FONT_TIP = "Font of the name.",
	GLOW_COLOR = "Color",
	GLOW_COLOR_TIP = "Color of the light for this kind of object.",
	GLOW_COLOR_SET = "Left-click: choose",
	GLOW_COLOR_RESET = "Right-click: original color",
	GLOW_HEADER_DETECTION = "Detection",
	GLOW_RANGE = "Range",
	GLOW_RANGE_TIP = "How far the game looks for an object. It never goes past 15 yards (the fishing bobber excepted).",
	GLOW_YARDS = "%d yd",
	GLOW_DIRECTION = "Direction",
	GLOW_DIRECTION_TIP = "Where the game looks for an object around you.",
	GLOW_ARC_0 = "Straight ahead",
	GLOW_ARC_1 = "In front",
	GLOW_ARC_2 = "All around",
	GLOW_EXCLUSIVE = "Mark only what glows",
	GLOW_EXCLUSIVE_TIP = "The game shows its nameplate and icon only on objects that glow. NPCs, mailboxes and the rest still work with the interact key.",
	GLOW_KEY = "Interact key",
	GLOW_KEY_TIP = "The game's \"Interact with target\" key: it uses the object that glows (gather, open, loot).",
	GLOW_KEY_LISTEN = "Press a key...",
	GLOW_KEY_LISTEN_TIP = "Press a key, a mouse button or turn the wheel. Escape cancels.",
	GLOW_KEY_NONE = "Not set",
	GLOW_KEY_SET = "Left-click: set",
	GLOW_KEY_CLEAR = "Right-click: remove",
	GLOW_KEY_TAKEN = "%s already serves \"%s\": press it again to take it.",
	GLOW_KEY_REPLACED = "%s no longer serves \"%s\".",
	GLOW_CONFIRM = "Confirm?",
	GLOW_IGNORED_COUNT = "Ignored objects: %d",
	GLOW_IGNORED_TIP = "Objects that never glow, by name. Shift+right-click here forgets them all.",
	GLOW_IGNORE_TARGET = "Ignore the target",
	GLOW_IGNORE_TARGET_TIP = "Ignores the object targeted now (every object of that name), or stops ignoring it. Also /foui glow ignore.",
	GLOW_HEADER_GENERAL = "General",
	GLOW_ENABLE = "Light up objects",
	GLOW_ENABLE_TIP = "Switches the glow on or off. The game's own settings come back when it is off.",
	GLOW_ONLY = "Light only",
	GLOW_ONLY_TIP = "No name or icon of ours: the game's nameplate stays as it is.",
	GLOW_OPT_DEBUG = "Debug messages",
	GLOW_OPT_DEBUG_TIP = "Writes in the chat what each targeted object was taken for, and why.",
	GLOW_MODULE_OFF = "The \"Object glow\" module is off in the ForeverUI options (page Screen and glow).",
	GLOW_HEADER_HIDE = "Hide the light",
	GLOW_HIDE_COMBAT = "In combat",
	GLOW_HIDE_COMBAT_TIP = "No light while you are in combat.",
	GLOW_HIDE_INSTANCE = "In dungeons, raids and battlegrounds",
	GLOW_HIDE_INSTANCE_TIP = "No light inside instances.",
	GLOW_HIDE_LOCKED = "On objects you cannot use yet",
	GLOW_HIDE_LOCKED_TIP = "Otherwise the light turns grey and dim (skill too low, locked...).",
	GLOW_HIDE_UNTRAINED = "On ore and herbs you cannot gather",
	GLOW_HIDE_UNTRAINED_TIP = "No light on veins without Mining, or on herbs without Herbalism.",
	GLOW_HEADER_SILHOUETTE = "Area around the character",
	GLOW_ZONE_SIZE = "Size",
	GLOW_ZONE_SIZE_TIP = "Size of the area cut out of the light around your character.",
	GLOW_ZONE_HEIGHT = "Height",
	GLOW_ZONE_HEIGHT_TIP = "Moves the area up or down, in % of the character's height.",
	GLOW_ZONE_SHOW = "Show the area",
	GLOW_ZONE_SHOW_TIP = "Draws the area in red while this window is open, to fit it to your character.",
	GLOW_DEFAULTS = "Defaults",
	GLOW_DEFAULTS_TIP = "Every setting back to its original value (click twice). Ignored objects are kept.",
}, {
	GLOW_TITLE = "ForeverUI · Brilho dos objetos",
	GLOW_TAB_LOOK = "Aparência",
	GLOW_SETTINGS = "Ajustes",
	GLOW_LOOK_OF = "Aparência: %s",
	GLOW_ALL = "Todos",
	GLOW_FOOTER = "ForeverUI %s  ·  /foui glow debug · status · ignore",
	GLOW_OPEN = "Abrir a janela do brilho dos objetos",
	GLOW_OPEN_TIP = "Efeitos, cores e tamanhos para cada tipo de objeto, com prévia em 3D.",
	GLOW_SECTION_HINT = "Ilumina o objeto que você está prestes a usar (minério, ervas, objetos de missão, baús, a boia de pesca, corpos com saque), usando o alvo suave do próprio jogo.",
	GLOW_SCOPE_ALL_TIP = "Ajusta a aparência de todos os tipos de objeto. Um tipo com aparência própria a mantém até ser ajustado aqui.",
	GLOW_SCOPE_ONE_TIP = "Ajusta a aparência só deste tipo. A caixa liga ou desliga a luz dele; o quadradinho é a cor.",
	GLOW_SHARED = "Usar a aparência de todos",
	GLOW_SHARED_TIP = "Este tipo perde a aparência própria e passa a usar a de Todos.",
	GLOW_EFFECT = "Efeito",
	GLOW_FX_MARKER = "Marcador",
	GLOW_FX_MARKER_TIP = "Um anel discreto no chão embaixo do objeto, que se fecha um pouco quando está ao alcance.",
	GLOW_FX_OUTLINE = "Contorno",
	GLOW_FX_OUTLINE_TIP = "Uma luz suave em volta do objeto e o mesmo anel no chão embaixo dele.",
	GLOW_FX_AURA = "Aura",
	GLOW_FX_AURA_TIP = "Um anel de luz com cometas e faíscas girando em volta do objeto.",
	GLOW_FX_SUBTLE = "Sutil",
	GLOW_FX_SUBTLE_TIP = "Só um halo suave que respira.",
	GLOW_FX_SIGIL = "Selo",
	GLOW_FX_SIGIL_TIP = "Um círculo de runas e uma estrela girando em sentidos opostos.",
	GLOW_FX_BRACKETS = "Mira",
	GLOW_FX_BRACKETS_TIP = "Cantos procurando em losango, que travam em quadrado quando está ao alcance.",
	GLOW_FX_VORTEX = "Vórtice",
	GLOW_FX_VORTEX_TIP = "Braços de luz se enrolando no objeto, como um portal abrindo.",
	GLOW_FX_RIFT = "Fenda",
	GLOW_FX_RIFT_TIP = "Um buraco negro cercado de luz, puxando estilhaços.",
	GLOW_FX_FLAME = "Chama",
	GLOW_FX_FLAME_TIP = "Línguas de fogo, brasas e fumaça subindo do objeto.",
	GLOW_FX_STORM = "Tempestade",
	GLOW_FX_STORM_TIP = "Uma nuvem escura em cima do objeto, com raios caindo nele.",
	GLOW_FX_BEAM = "Feixe",
	GLOW_FX_BEAM_TIP = "Uma coluna de luz subindo do objeto: dá para ver de longe.",
	GLOW_FX_GEYSER = "Gêiser",
	GLOW_FX_GEYSER_TIP = "Um chafariz de faíscas que sobem e caem em volta do objeto.",
	GLOW_FX_BEACON = "Farol",
	GLOW_FX_BEACON_TIP = "Um cristal flutuando acima do objeto.",
	GLOW_FX_ORBIT = "Órbita",
	GLOW_FX_ORBIT_TIP = "Três luzes em órbitas inclinadas, como em volta de um núcleo.",
	GLOW_FX_SPIRIT = "Espírito",
	GLOW_FX_SPIRIT_TIP = "Dois fogos-fátuos dançando em volta do objeto, deixando um rastro.",
	GLOW_FX_RIPPLE = "Ondas",
	GLOW_FX_RIPPLE_TIP = "Anéis se espalhando pelo chão em volta do objeto.",
	GLOW_FX_SPARKLE = "Faíscas",
	GLOW_FX_SPARKLE_TIP = "Estrelas acendendo e apagando em volta do objeto.",
	GLOW_SIZE = "Tamanho",
	GLOW_SIZE_TIP = "Tamanho da luz, em pixels na escala da placa de nome.",
	GLOW_INTENSITY = "Intensidade",
	GLOW_INTENSITY_TIP = "O quanto a luz brilha. O nome continua legível.",
	GLOW_OFFSET = "Altura",
	GLOW_OFFSET_TIP = "Altura da luz em relação à placa de nome do objeto. Negativo: mais baixo, em cima do objeto.",
	GLOW_SILHOUETTE = "Passar atrás do personagem",
	GLOW_SILHOUETTE_TIP = "A luz é recortada em volta do seu personagem quando o objeto está mais longe, e parece passar por trás. A área é ajustada em Ajustes.",
	GLOW_FADE = "Sumir junto com a placa",
	GLOW_FADE_TIP = "A luz enfraquece quando o jogo esmaece a placa de nome do objeto (atrás do cenário...).",
	GLOW_SHOW_NAME = "Mostrar o nome",
	GLOW_SHOW_NAME_TIP = "O nome do objeto acima da luz, na cor dele.",
	GLOW_SHOW_ICON = "Mostrar o ícone",
	GLOW_SHOW_ICON_TIP = "O ícone do tipo de objeto (minério, erva, missão...) ao lado do nome.",
	GLOW_TEXT_SIZE = "Tamanho do texto",
	GLOW_TEXT_SIZE_TIP = "Tamanho do nome, em relação à fonte da interface.",
	GLOW_FONT = "Fonte",
	GLOW_FONT_GAME = "Fonte da interface",
	GLOW_FONT_TIP = "Fonte do nome.",
	GLOW_COLOR = "Cor",
	GLOW_COLOR_TIP = "Cor da luz deste tipo de objeto.",
	GLOW_COLOR_SET = "Clique esquerdo: escolher",
	GLOW_COLOR_RESET = "Clique direito: cor original",
	GLOW_HEADER_DETECTION = "Detecção",
	GLOW_RANGE = "Alcance",
	GLOW_RANGE_TIP = "Até onde o jogo procura um objeto. Nunca passa de 15 jardas (fora a boia de pesca).",
	GLOW_YARDS = "%d jd",
	GLOW_DIRECTION = "Direção",
	GLOW_DIRECTION_TIP = "Onde o jogo procura um objeto em volta de você.",
	GLOW_ARC_0 = "Bem à frente",
	GLOW_ARC_1 = "À frente",
	GLOW_ARC_2 = "Em volta",
	GLOW_EXCLUSIVE = "Marcar só o que brilha",
	GLOW_EXCLUSIVE_TIP = "O jogo mostra a placa de nome e o ícone só nos objetos que brilham. PNJs, caixas de correio e o resto continuam funcionando com a tecla de interagir.",
	GLOW_KEY = "Tecla de interagir",
	GLOW_KEY_TIP = "A tecla \"Interagir com o alvo\" do jogo: usa o objeto que está brilhando (colher, abrir, saquear).",
	GLOW_KEY_LISTEN = "Aperte uma tecla...",
	GLOW_KEY_LISTEN_TIP = "Aperte uma tecla, um botão do mouse ou gire a roda. Esc cancela.",
	GLOW_KEY_NONE = "Nenhuma",
	GLOW_KEY_SET = "Clique esquerdo: definir",
	GLOW_KEY_CLEAR = "Clique direito: remover",
	GLOW_KEY_TAKEN = "%s já serve para \"%s\": aperte de novo para trocar.",
	GLOW_KEY_REPLACED = "%s não serve mais para \"%s\".",
	GLOW_CONFIRM = "Confirmar?",
	GLOW_IGNORED_COUNT = "Objetos ignorados: %d",
	GLOW_IGNORED_TIP = "Objetos que nunca brilham, pelo nome. Shift+clique direito aqui esquece todos.",
	GLOW_IGNORE_TARGET = "Ignorar o alvo",
	GLOW_IGNORE_TARGET_TIP = "Ignora o objeto que está no alvo agora (todos com esse nome), ou volta a mostrá-lo. Também /foui glow ignore.",
	GLOW_HEADER_GENERAL = "Geral",
	GLOW_ENABLE = "Iluminar objetos",
	GLOW_ENABLE_TIP = "Liga ou desliga o brilho. Os ajustes do próprio jogo voltam quando ele é desligado.",
	GLOW_ONLY = "Só a luz",
	GLOW_ONLY_TIP = "Sem nome nem ícone nossos: a placa de nome do jogo fica como está.",
	GLOW_OPT_DEBUG = "Mensagens de diagnóstico",
	GLOW_OPT_DEBUG_TIP = "Escreve no chat como cada objeto no alvo foi classificado, e por quê.",
	GLOW_MODULE_OFF = "O módulo \"Brilho dos objetos\" está desligado nas opções do ForeverUI (página Tela e brilho).",
	GLOW_HEADER_HIDE = "Esconder a luz",
	GLOW_HIDE_COMBAT = "Em combate",
	GLOW_HIDE_COMBAT_TIP = "Sem luz enquanto você está em combate.",
	GLOW_HIDE_INSTANCE = "Em masmorras, raides e campos de batalha",
	GLOW_HIDE_INSTANCE_TIP = "Sem luz dentro de instâncias.",
	GLOW_HIDE_LOCKED = "Em objetos que ainda não dá para usar",
	GLOW_HIDE_LOCKED_TIP = "Senão a luz fica cinza e fraca (perícia baixa, trancado...).",
	GLOW_HIDE_UNTRAINED = "Em minério e ervas que você não colhe",
	GLOW_HIDE_UNTRAINED_TIP = "Sem luz em veios sem Mineração, nem em ervas sem Herborismo.",
	GLOW_HEADER_SILHOUETTE = "Área em volta do personagem",
	GLOW_ZONE_SIZE = "Tamanho",
	GLOW_ZONE_SIZE_TIP = "Tamanho da área recortada da luz em volta do seu personagem.",
	GLOW_ZONE_HEIGHT = "Altura",
	GLOW_ZONE_HEIGHT_TIP = "Sobe ou desce a área, em % da altura do personagem.",
	GLOW_ZONE_SHOW = "Mostrar a área",
	GLOW_ZONE_SHOW_TIP = "Desenha a área em vermelho enquanto esta janela está aberta, para ajustá-la ao seu personagem.",
	GLOW_DEFAULTS = "Padrões",
	GLOW_DEFAULTS_TIP = "Todos os ajustes de volta ao valor original (clique duas vezes). Os objetos ignorados ficam.",
})

local Window = {}
ns.GlowWindow = Window

local WIDTH, BODY = 860, 662 -- (UI.Window makes a medallion window taller by its title bar's extra)
local PAD = T.space.md -- side margin of the window (its padding)
local GAP = T.space.sm -- between cards
local TABS_TOP = UI.WindowContentTop(true)
local PAGE_TOP = TABS_TOP - T.size.tab - T.space.sm
local FOOT = PAD + T.size.control + T.space.sm -- room for the footer
local STRIP = 72 -- height of the band of object kinds
local VIEW = 300 -- width of the preview panel
local SLOT = 40 -- side of an effect tile
local ICON = 32 -- side of a kind's icon
local PER_ROW = 6 -- effects per row
local UPPER = 248 -- height of the upper cards of the settings page
local CHECK_GAP, ROW_GAP = T.space.sm, T.space.md
local CONFIRM_TIME = 4

-- tiles (kinds of objects, effects): a card, lit in the accent when picked
local TILE = {normal = {"surface", "edge"}, hover = {"surface", "edgeHover"}, pressed = {"pressed", "edgeHover"}}
local TILE_PICKED = {normal = {"accentSoft", "accent"}}

local frame
local pages = {}
local refreshers = {}
local refreshing = false
local openPage, scope = "look", "all" -- scope: a category, or "all"
local previewCategory = "ore"
local stopListening

local function Glow()
	return ns.Glow
end

local function ScopeCategory()
	return scope ~= "all" and scope or nil
end

local function CategoryName(category)
	return L["GLOW_CAT_" .. category:upper()]
end


--[[ Pieces ]]--

local function Tile(owner, picked)
	owner.fuiStyle = picked and TILE_PICKED or TILE
	UI.Refresh(owner)
end

local function Tooltip(owner, title, text, ...)
	local lines = {...}
	owner:HookScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		-- (the title in the theme's gold: this client paints an uncoloured title white)
		GameTooltip_SetTitle(GameTooltip, type(title) == "function" and title() or title, CreateColor(T.RGBA("title")))
		local body = type(text) == "function" and text() or text
		if body then GameTooltip_AddNormalLine(GameTooltip, body) end
		for _, line in ipairs(lines) do GameTooltip_AddInstructionLine(GameTooltip, line) end
		GameTooltip:Show()
	end)
	owner:HookScript("OnLeave", function() GameTooltip:Hide() end)
end

local function Dim(fontString, available)
	fontString:SetTextColor(T.RGBA(available and "text" or "textDisabled"))
end

-- the first number in a slider's box ("15 yd", "120%", "1,5")
local function ParseNumber(text)
	local number = ((text or ""):gsub(",", ".")):match("%-?%d+%.?%d*")
	return tonumber(number)
end

-- A column of controls: each control goes at column.y, which then goes down.
local function Place(column, widget, height, gap)
	widget:SetPoint("TOPLEFT", column.parent, "TOPLEFT", column.x, column.y)
	column.y = column.y - height - (gap or ROW_GAP)
	return widget
end

-- A card with a title; returns the column of controls inside it.
local function NewCard(page, x, y, width, height, title)
	local card = UI.Card(page, {width = width, height = height, title = title})
	card:SetPoint("TOPLEFT", x, y)
	return {parent = card.content, x = 0, y = 0, width = width - 2 * T.space.md, card = card}
end

local function Getter(key, scoped)
	return function() return Glow():Get(key, scoped and ScopeCategory() or nil) end
end

local function Setter(key, scoped)
	return function(value) Glow():Set(key, value, scoped and ScopeCategory() or nil) end
end

local function AddCheck(column, text, tip, get, set)
	local check = UI.Check(column.parent, {label = text, tooltip = {text, tip}, onChange = function(value)
		if not refreshing then set(value) end
	end})
	Place(column, check, check:GetHeight(), CHECK_GAP)
	function check:SetAvailable(available)
		self:SetEnabled(available)
	end
	refreshers[#refreshers + 1] = function() check:SetValue(get() and true or false, true) end
	return check
end

local function AddOption(column, text, tip, key, scoped)
	return AddCheck(column, text, tip, Getter(key, scoped), Setter(key, scoped))
end

-- Slider: name and value box on top, the bar below; the value follows while dragging.
local function AddSlider(column, text, tip, key, format, scoped)
	local limits = Glow().LIMITS[key]
	local get, set = Getter(key, scoped), Setter(key, scoped)
	local slider = UI.Slider(column.parent, {
		label = text, min = limits[1], max = limits[2], step = 1, width = column.width, value = get(),
		format = function(number) return (format or "%d"):format(number) end,
		parse = ParseNumber,
		tooltip = {text, tip},
		onChange = function(number)
			if not refreshing and number ~= get() then set(number) end
		end,
	})
	Place(column, slider, slider:GetHeight())
	slider:EnableMouse(true) -- (the tooltip over the name too)
	UI.AttachTooltip(slider, {text, tip})
	local was
	function slider:SetAvailable(available)
		if available == was then return end -- never while a slider is being dragged
		was = available
		self:SetEnabled(available)
	end
	refreshers[#refreshers + 1] = function() slider:SetValue(get(), true) end
	return slider
end

-- The font of the name, picked in a list; the box shows the name in the font itself.
local function AddFont(column)
	local get, set = Getter("font", true), Setter("font", true)
	local fonts = Glow().FONTS
	local options = {}
	for index, font in ipairs(fonts) do options[index] = {font[1], font[2] or L.GLOW_FONT_GAME} end
	local row = CreateFrame("Frame", nil, column.parent)
	local label = UI.Label(row, L.GLOW_FONT, "Body")
	label:SetPoint("TOPLEFT", 0, -2)
	local dropdown = UI.Dropdown(row, {options = options, width = column.width, tooltip = {L.GLOW_FONT, L.GLOW_FONT_TIP},
		onChange = function(value)
			if not refreshing and value ~= get() then set(value) end
		end})
	dropdown:SetPoint("BOTTOMLEFT")
	row:SetSize(column.width, 18 + T.space.xs + dropdown:GetHeight())
	row:EnableMouse(true)
	UI.AttachTooltip(row, {L.GLOW_FONT, L.GLOW_FONT_TIP})
	Place(column, row, row:GetHeight())
	local file, height, flags = T.font.Body:GetFont()
	local function ShowFont()
		local key = get()
		for _, font in ipairs(fonts) do
			if font[1] == key and dropdown.fuiText then dropdown.fuiText:SetFont(font[3] or file, height, flags) end
		end
	end
	local was
	function row:SetAvailable(available)
		if available == was then return end
		was = available
		dropdown:SetEnabled(available)
		Dim(label, available)
		ShowFont() -- (in case the dropdown's own state change reset its text)
	end
	refreshers[#refreshers + 1] = function()
		dropdown:SetValue(get(), true)
		ShowFont()
	end
	return row
end

-- Radio buttons side by side, under the choice's name. choices: {value, text}.
local function AddChoice(column, text, tip, choices, get, set)
	local row = CreateFrame("Frame", nil, column.parent)
	local label = UI.Label(row, text, "Body")
	label:SetPoint("TOPLEFT", 0, -2)
	local group = UI.RadioGroup(row, {options = choices, onChange = function(value)
		if not refreshing then set(value) end
	end})
	group:SetPoint("BOTTOMLEFT")
	for index, radio in ipairs(group.fuiRadios) do UI.AttachTooltip(radio, {choices[index][2], tip}) end
	row:SetSize(column.width, 18 + T.space.xs + group:GetHeight())
	row:EnableMouse(true)
	UI.AttachTooltip(row, {text, tip})
	Place(column, row, row:GetHeight())
	refreshers[#refreshers + 1] = function() group:SetValue(get(), true) end
	return row
end

local function AddButton(parent, text, tip, width, onClick)
	return UI.Button(parent, {text = text, width = width, tooltip = tip and {text, tip} or nil,
		onClick = function() onClick() end})
end

local function LookColor()
	local category = ScopeCategory()
	if category then return Glow():GetColor(category) end
	return T.RGBA("title")
end

-- Effect grid: a tile per effect with its drawing, tinted with the color of the objects
-- the page sets, and its name below.
local function AddEffects(column)
	local cell = column.width / PER_ROW
	local order = FX.ORDER
	local lines = math.ceil(#order / PER_ROW)
	local top, pitch = 20, SLOT + 18
	local row = CreateFrame("Frame", nil, column.parent)
	row:SetSize(column.width, top + lines * pitch - 4)
	Place(column, row, row:GetHeight())
	local title = UI.Label(row, L.GLOW_EFFECT, "Body")
	title:SetPoint("TOPLEFT", 0, -2)
	local get, set = Getter("effect", true), Setter("effect", true)
	local buttons, names, drawings = {}, {}, {}
	for index, key in ipairs(order) do
		local name = L["GLOW_FX_" .. key:upper()]
		local button = CreateFrame("Button", nil, row)
		button:SetSize(SLOT, SLOT)
		button:SetPoint("TOP", row, "TOPLEFT", ((index - 1) % PER_ROW + 0.5) * cell, -top - math.floor((index - 1) / PER_ROW) * pitch)
		Skin.Box(button, "card")
		UI.Interactive(button)
		drawings[#drawings + 1] = FX.DrawIcon(button, key, SLOT - 8)
		local caption = UI.Label(button, name, "Small")
		caption:SetPoint("TOP", button, "BOTTOM", 0, -2)
		caption:SetWidth(cell - 4)
		caption:SetJustifyH("CENTER")
		button:SetScript("OnClick", function()
			T.Play("checkOn")
			set(key)
		end)
		UI.AttachTooltip(button, {name, L["GLOW_FX_" .. key:upper() .. "_TIP"]})
		buttons[key], names[key] = button, caption
	end
	refreshers[#refreshers + 1] = function()
		local current = get()
		for key, button in pairs(buttons) do
			Tile(button, key == current)
			names[key]:SetTextColor(T.RGBA(key == current and "text" or "textMuted"))
		end
		local r, g, b = LookColor()
		for _, drawing in ipairs(drawings) do FX.TintIcon(drawing, r, g, b) end
	end
end

-- Color swatch: left-click opens the color picker, right-click gives the original back.
local function AddSwatch(parent, category)
	local swatch = UI.ColorSwatch(parent, {color = {Glow():GetColor(category)}})
	swatch:SetWidth(T.size.check + 2)
	swatch:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	swatch:SetScript("OnClick", function(_, button)
		T.Play("click")
		if button == "RightButton" then
			Glow():SetColor(category)
			return
		end
		if not (ColorPickerFrame and ColorPickerFrame.SetupColorPickerAndShow) then return end
		local r, g, b = Glow():GetColor(category)
		ColorPickerFrame:SetupColorPickerAndShow({
			r = r, g = g, b = b, hasOpacity = false,
			swatchFunc = function() Glow():SetColor(category, ColorPickerFrame:GetColorRGB()) end,
			cancelFunc = function() Glow():SetColor(category, r, g, b) end, -- the color at opening
		})
	end)
	Tooltip(swatch, L.GLOW_COLOR, L.GLOW_COLOR_TIP, L.GLOW_COLOR_SET, L.GLOW_COLOR_RESET)
	refreshers[#refreshers + 1] = function() swatch:SetValue({Glow():GetColor(category)}, true) end
	return swatch
end

local Open

-- Tile of the band of objects: icon and name; for a category, its box and its color too.
local function AddEntry(parent, x, width, text, icon, category)
	local entryScope = category or "all"
	local row = CreateFrame("Button", nil, parent)
	row:SetSize(width, STRIP)
	row:SetPoint("TOPLEFT", x, 0)
	Skin.Box(row, "card")
	UI.Interactive(row)
	local content = ICON + (category and (T.space.sm + T.size.check + T.space.xs + T.size.check + 2) or 0)
	local slot = CreateFrame("Frame", nil, row)
	slot:SetSize(ICON, ICON)
	slot:SetPoint("TOPLEFT", math.floor((width - content) / 2), -T.space.sm)
	Skin.Box(slot, "control")
	local image = slot:CreateTexture(nil, "ARTWORK")
	image:SetPoint("TOPLEFT", 2, -2)
	image:SetPoint("BOTTOMRIGHT", -2, 2)
	if type(icon) == "string" and icon:lower():find("^interface\\icons\\") then
		image:SetTexCoord(0.07, 0.93, 0.07, 0.93) -- (a game icon: its border cut)
	end
	if image:SetTexture(icon) == false then image:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark") end
	local title = UI.Label(row, text, "SmallText")
	title:SetPoint("BOTTOMLEFT", T.space.xs, T.space.sm)
	title:SetPoint("BOTTOMRIGHT", -T.space.xs, T.space.sm)
	title:SetJustifyH("CENTER")
	row:SetScript("OnClick", function()
		T.Play("tab")
		Open("look", entryScope)
	end)
	UI.AttachTooltip(row, {text, category and L.GLOW_SCOPE_ONE_TIP or L.GLOW_SCOPE_ALL_TIP})
	local toggle
	if category then
		toggle = UI.Check(row, {tooltip = {text, L["GLOW_CAT_" .. category:upper() .. "_TIP"]},
			onChange = function(value) Glow():SetCategoryShown(category, value) end})
		toggle:SetWidth(T.size.check)
		toggle:SetPoint("LEFT", slot, "RIGHT", T.space.sm, 0)
		AddSwatch(row, category):SetPoint("LEFT", toggle, "RIGHT", T.space.xs, 0)
	end
	refreshers[#refreshers + 1] = function()
		local selected = scope == entryScope
		local shown = not category or Glow():IsCategoryShown(category)
		Tile(row, selected)
		image:SetDesaturated(not shown)
		title:SetTextColor(T.RGBA(not shown and "textDisabled" or (selected and "text" or "textMuted")))
		if toggle then toggle:SetValue(shown, true) end
	end
end

-- Interact key: a button showing it. Left-click waits for the next key (or mouse button,
-- or wheel), Escape cancels; right-click removes it. A key already used elsewhere must be
-- pressed twice. Returns a function that stops listening.
local MODIFIERS = {LALT = true, RALT = true, LCTRL = true, RCTRL = true, LSHIFT = true, RSHIFT = true, LMETA = true,
	RMETA = true, UNKNOWN = true}

local function AddKeybind(column)
	local row = CreateFrame("Frame", nil, column.parent)
	row:SetSize(column.width, T.size.control)
	row:EnableMouse(true)
	Place(column, row, row:GetHeight(), CHECK_GAP)
	local label = UI.Label(row, L.GLOW_KEY, "Body")
	label:SetPoint("LEFT")
	UI.AttachTooltip(row, {L.GLOW_KEY, L.GLOW_KEY_TIP})
	local listening, contested = false, nil
	local Click
	local button = UI.Button(row, {width = 150, onClick = function(_, mouse) Click(mouse) end})
	button:SetPoint("RIGHT")
	button:RegisterForClicks("AnyUp")

	local function Update()
		local key = Glow():GetInteractKey()
		button:SetText(contested and L.GLOW_CONFIRM or listening and L.GLOW_KEY_LISTEN
			or key and (GetBindingText and GetBindingText(key) or key) or L.GLOW_KEY_NONE)
		-- while it listens it looks like a field with the focus (rim in the accent)
		button.fuiFocused = listening or nil
		Skin.SetStyle(button, listening and "control" or "button")
		UI.Refresh(button)
	end

	local function Listen(on)
		listening, contested = on, nil
		button:EnableKeyboard(on)
		button:EnableMouseWheel(on)
		Update()
	end

	local function Assign(key)
		local owner = key and Glow():KeyOwner(key)
		local ok, reason = Glow():SetInteractKey(key)
		if not ok then
			ns:Print(reason)
		elseif owner then
			ns:Print(L.GLOW_KEY_REPLACED:format(key, owner))
		end
	end

	local function Press(key)
		if key == "ESCAPE" then
			Listen(false)
			return
		end
		if MODIFIERS[key] then return end
		local chord = (IsAltKeyDown() and "ALT-" or "") .. (IsControlKeyDown() and "CTRL-" or "")
			.. (IsShiftKeyDown() and "SHIFT-" or "") .. key
		local owner = Glow():KeyOwner(chord)
		if owner and chord ~= contested then
			contested = chord
			ns:Print(L.GLOW_KEY_TAKEN:format(chord, owner))
			Update()
			return
		end
		Listen(false)
		Assign(chord)
	end

	button:SetScript("OnKeyDown", function(_, key)
		if listening then Press(key) end
	end)
	button:SetScript("OnMouseWheel", function(_, delta)
		if listening then Press(delta > 0 and "MOUSEWHEELUP" or "MOUSEWHEELDOWN") end
	end)
	-- setting these scripts turns the keyboard and the wheel on: off until the button listens
	button:EnableKeyboard(false)
	button:EnableMouseWheel(false)
	function Click(mouse)
		if listening then
			local extra = mouse == "MiddleButton" and "BUTTON3" or mouse:match("^Button(%d+)$") and "BUTTON" .. mouse:match("(%d+)")
			if extra then Press(extra) else Listen(false) end
		elseif mouse == "RightButton" then
			Assign(nil)
		elseif InCombatLockdown() then
			ns:Print(L.GLOW_KEY_COMBAT)
		else
			Listen(true)
		end
	end
	Tooltip(button, L.GLOW_KEY, function() return listening and L.GLOW_KEY_LISTEN_TIP or L.GLOW_KEY_TIP end,
		L.GLOW_KEY_SET, L.GLOW_KEY_CLEAR)
	button:SetScript("OnEvent", Update)
	button:RegisterEvent("UPDATE_BINDINGS")
	refreshers[#refreshers + 1] = Update
	return function()
		if listening then Listen(false) end
	end
end

-- Ignored objects: how many (their names on mouse over), and a button that ignores the
-- object targeted now, or stops ignoring it.
local function AddIgnore(column)
	local row = CreateFrame("Frame", nil, column.parent)
	row:SetSize(column.width, T.size.control)
	row:EnableMouse(true)
	Place(column, row, row:GetHeight(), CHECK_GAP)
	local label = UI.Label(row, nil, "Body")
	label:SetPoint("LEFT")
	row:SetScript("OnEnter", function(self)
		local names = Glow():IgnoredNames()
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip_SetTitle(GameTooltip, L.GLOW_IGNORED_COUNT:format(#names), CreateColor(T.RGBA("title")))
		GameTooltip_AddNormalLine(GameTooltip, L.GLOW_IGNORED_TIP)
		for i = 1, math.min(#names, 15) do GameTooltip_AddInstructionLine(GameTooltip, names[i]) end
		GameTooltip:Show()
	end)
	row:SetScript("OnLeave", function() GameTooltip:Hide() end)
	row:SetScript("OnMouseUp", function(_, button)
		if button == "RightButton" and IsShiftKeyDown() then Glow():ClearIgnored() end
	end)
	local button = AddButton(row, L.GLOW_IGNORE_TARGET, L.GLOW_IGNORE_TARGET_TIP, 150, function() Glow():IgnoreTarget() end)
	button:SetPoint("RIGHT")
	refreshers[#refreshers + 1] = function() label:SetText(L.GLOW_IGNORED_COUNT:format(#Glow():IgnoredNames())) end
end


--[[ Window ]]--

local function Refresh()
	if not (frame and frame:IsShown()) then return end
	refreshing = true
	for _, refresh in ipairs(refreshers) do refresh() end
	refreshing = false
	if ns.GlowPreview then ns.GlowPreview:Refresh() end
end

function Open(name, newScope)
	openPage = name
	if newScope then
		scope = newScope
		if newScope ~= "all" then previewCategory = newScope end
		if ns.GlowPreview then ns.GlowPreview:SetCategory(previewCategory, ScopeCategory()) end
	end
	for key, page in pairs(pages) do page:SetShown(key == name) end
	Refresh()
end

local function Build()
	frame = UI.Window({name = "ForeverHubGlowWindow", store = ns.db.positions, medallion = "Hub/Glow/Media/icon",
		title = L.GLOW_TITLE, width = WIDTH, height = BODY, point = {"LEFT", 30, 20}})
	local HEIGHT = frame:GetHeight()

	-- the two pages, picked by tabs
	local tabs = UI.Tabs(frame, {tabs = {{"look", L.GLOW_TAB_LOOK}, {"settings", L.GLOW_SETTINGS}}, selected = openPage,
		onSelect = function(key) Open(key) end})
	tabs:SetPoint("TOPLEFT", PAD, TABS_TOP)
	tabs:SetPoint("TOPRIGHT", -PAD, TABS_TOP)
	refreshers[#refreshers + 1] = function() tabs:Select(openPage, true) end

	local width, height = WIDTH - 2 * PAD, HEIGHT + PAGE_TOP - FOOT
	for _, name in ipairs({"look", "settings"}) do
		local page = CreateFrame("Frame", nil, frame)
		page:SetSize(width, height)
		page:SetPoint("TOPLEFT", PAD, PAGE_TOP)
		pages[name] = page
	end

	-- Look page: the band of objects
	local page = pages.look
	local categories = Glow().CATEGORIES
	local cell = (width - #categories * GAP) / (#categories + 1)
	AddEntry(page, 0, cell, L.GLOW_ALL, FX.MEDIA .. "icon.tga")
	for index, category in ipairs(categories) do
		AddEntry(page, index * (cell + GAP), cell, CategoryName(category), Glow().ICONS[category], category)
	end

	-- below on the left, the preview
	local lower = height - STRIP - GAP
	local stage = UI.Card(page, {width = VIEW, height = lower})
	stage:SetPoint("TOPLEFT", 0, -STRIP - GAP)
	ns.GlowPreview:Create(stage, VIEW - 12, lower - 44):SetPoint("TOPLEFT", 6, -6)

	-- on the right, the look; its title names what it sets
	local column = NewCard(page, VIEW + GAP, -STRIP - GAP, width - VIEW - GAP, lower, " ")
	local look = column.card
	refreshers[#refreshers + 1] = function()
		local category = ScopeCategory()
		look.fuiHeader:SetLabel(L.GLOW_LOOK_OF:format(category and CategoryName(category) or L.GLOW_ALL))
	end
	local shared = AddButton(frame, L.GLOW_SHARED, L.GLOW_SHARED_TIP, nil, function() Glow():ClearOwn(ScopeCategory()) end)
	shared:SetHeight(T.size.controlSmall)
	shared:SetPoint("RIGHT", tabs, "RIGHT", 0, 1)
	refreshers[#refreshers + 1] = function()
		shared:SetShown(openPage == "look" and Glow():HasOwn(ScopeCategory()))
	end
	AddEffects(column)

	-- under the effects: the light on the left, the name on the right
	local half = (column.width - T.space.xl) / 2
	local light = {parent = column.parent, x = 0, y = column.y, width = half}
	local name = {parent = column.parent, x = half + T.space.xl, y = column.y, width = half}
	local split = Skin.Line(column.parent, "line", true)
	split:SetPoint("TOP", column.parent, "TOPLEFT", half + T.space.xl / 2, column.y)
	split:SetPoint("BOTTOM", column.parent, "BOTTOMLEFT", half + T.space.xl / 2, 0)

	AddSlider(light, L.GLOW_SIZE, L.GLOW_SIZE_TIP, "size", nil, true)
	AddSlider(light, L.GLOW_INTENSITY, L.GLOW_INTENSITY_TIP, "intensity", "%d%%", true)
	AddSlider(light, L.GLOW_OFFSET, L.GLOW_OFFSET_TIP, "offsetY", nil, true)
	AddCheck(light, L.GLOW_SILHOUETTE, L.GLOW_SILHOUETTE_TIP, Getter("silhouette", true), function(value)
		Glow():Set("silhouette", value, ScopeCategory())
		local failure = Glow():SilhouetteFailure()
		if value and failure then ns:Print(failure) end
	end)
	AddOption(light, L.GLOW_FADE, L.GLOW_FADE_TIP, "followAlpha", true)

	local showName = AddOption(name, L.GLOW_SHOW_NAME, L.GLOW_SHOW_NAME_TIP, "showName", true)
	local showIcon = AddOption(name, L.GLOW_SHOW_ICON, L.GLOW_SHOW_ICON_TIP, "showIcon", true)
	name.y = name.y - (ROW_GAP - CHECK_GAP)
	local textSize = AddSlider(name, L.GLOW_TEXT_SIZE, L.GLOW_TEXT_SIZE_TIP, "textSize", "%d%%", true)
	local font = AddFont(name)
	refreshers[#refreshers + 1] = function()
		local bare = Glow():Get("glowOnly")
		local named = Glow():Get("showName", ScopeCategory())
		showName:SetAvailable(not bare)
		showIcon:SetAvailable(not bare)
		textSize:SetAvailable(not bare and named)
		font:SetAvailable(not bare and named)
	end

	-- Settings page: four cards
	page = pages.settings
	local wide = (width - GAP) / 2
	column = NewCard(page, 0, 0, wide, UPPER, L.GLOW_HEADER_DETECTION)
	AddSlider(column, L.GLOW_RANGE, L.GLOW_RANGE_TIP, "range", L.GLOW_YARDS, false)
	AddChoice(column, L.GLOW_DIRECTION, L.GLOW_DIRECTION_TIP,
		{{0, L.GLOW_ARC_0}, {1, L.GLOW_ARC_1}, {2, L.GLOW_ARC_2}}, Getter("arc"), Setter("arc"))
	AddOption(column, L.GLOW_EXCLUSIVE, L.GLOW_EXCLUSIVE_TIP, "exclusive")
	stopListening = AddKeybind(column)
	AddIgnore(column)

	column = NewCard(page, wide + GAP, 0, wide, UPPER, L.GLOW_HEADER_GENERAL)
	AddOption(column, L.GLOW_ENABLE, L.GLOW_ENABLE_TIP, "enabled")
	AddOption(column, L.GLOW_ONLY, L.GLOW_ONLY_TIP, "glowOnly")
	local sparkles = ns.db.sparkles
	AddCheck(column, L.OPT_SPARKLE_QUEST, L.OPT_SPARKLE_QUEST_TIP, function() return sparkles.questLoot end,
		function(value) ns.Sparkles:SetQuestLoot(value) end)
	AddCheck(column, L.OPT_QUEST_MOBS, L.OPT_QUEST_MOBS_TIP, function() return sparkles.questMobs end, function(value)
		sparkles.questMobs = value
		ns.QuestGlow:Refresh()
	end)
	AddOption(column, L.GLOW_OPT_DEBUG, L.GLOW_OPT_DEBUG_TIP, "debug")
	local status = UI.Note(column.parent, "", column.width)
	status:SetPoint("TOPLEFT", column.x, column.y - T.space.xs)
	refreshers[#refreshers + 1] = function()
		status:SetLabel(not ns.db.modules.sparkles and T.Paint("warning", L.GLOW_MODULE_OFF) or "")
	end

	local bottom = height - UPPER - GAP
	column = NewCard(page, 0, -UPPER - GAP, wide, bottom, L.GLOW_HEADER_HIDE)
	AddOption(column, L.GLOW_HIDE_COMBAT, L.GLOW_HIDE_COMBAT_TIP, "hideInCombat")
	AddOption(column, L.GLOW_HIDE_INSTANCE, L.GLOW_HIDE_INSTANCE_TIP, "hideInInstance")
	AddOption(column, L.GLOW_HIDE_LOCKED, L.GLOW_HIDE_LOCKED_TIP, "hideLocked")
	AddOption(column, L.GLOW_HIDE_UNTRAINED, L.GLOW_HIDE_UNTRAINED_TIP, "hideUntrained")

	column = NewCard(page, wide + GAP, -UPPER - GAP, wide, bottom, L.GLOW_HEADER_SILHOUETTE)
	local zone = {
		AddSlider(column, L.GLOW_ZONE_SIZE, L.GLOW_ZONE_SIZE_TIP, "bodyScale", "%d%%"),
		AddSlider(column, L.GLOW_ZONE_HEIGHT, L.GLOW_ZONE_HEIGHT_TIP, "bodyShift", "%d%%"),
		AddCheck(column, L.GLOW_ZONE_SHOW, L.GLOW_ZONE_SHOW_TIP, function() return Glow():IsZoneShown() end,
			function(value) Glow():ShowZone(value) end),
	}
	refreshers[#refreshers + 1] = function()
		local available = not Glow():SilhouetteFailure()
		for _, control in ipairs(zone) do control:SetAvailable(available) end
	end

	-- footer: version and reset
	-- the first click asks to confirm for CONFIRM_TIME seconds (a timer, no code per frame)
	local confirmLeft, confirmToken, reset = nil, 0, nil
	local function SetConfirm(on)
		confirmLeft = on or nil
		confirmToken = confirmToken + 1
		reset:SetText(on and L.GLOW_CONFIRM or L.GLOW_DEFAULTS)
		reset.fuiLabelColor = on and "warning" or "text"
		UI.Refresh(reset)
		if on then
			local token = confirmToken
			C_Timer.After(CONFIRM_TIME, function()
				if token == confirmToken then SetConfirm(false) end
			end)
		end
	end
	reset = AddButton(frame, L.GLOW_DEFAULTS, L.GLOW_DEFAULTS_TIP, 150, function()
		if confirmLeft then
			SetConfirm(false)
			Glow():Reset()
		else
			SetConfirm(true)
		end
	end)
	reset:SetPoint("BOTTOMRIGHT", -PAD, PAD)
	local version = UI.Label(frame, L.GLOW_FOOTER:format(ns.version), "Small")
	version:SetPoint("LEFT", frame, "BOTTOMLEFT", PAD + T.space.xs, PAD + T.size.control / 2)

	-- (the window plays its own open and close sounds)
	frame:HookScript("OnShow", Refresh)
	frame:HookScript("OnHide", function()
		if confirmLeft then SetConfirm(false) end
		if Glow():IsZoneShown() then Glow():ShowZone(false) end
		stopListening()
	end)
	for key, shown in pairs(pages) do shown:SetShown(key == openPage) end
	Glow():OnChange(Refresh)
end

function Window:Toggle(show)
	if not frame then Build() end
	if show == nil then show = not frame:IsShown() end
	frame:SetShown(show)
end

function Window:Open(page)
	self:Toggle(true)
	Open(page or openPage)
end
