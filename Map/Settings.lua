--[[
	Options of the Map part (world map and minimap), declared for the options window
	(Settings/Registry.lua explains the rows; Settings/Panel.lua draws them). The commands
	and the data credit are on the General page.

	Every option of the old pages is here, with the same saved key and the same effect.
--]]

local _, F = ...
local ns = F.Map
local L = ns.L

F.AddStrings({
	-- settings
	SEC_ICONS = "Icons",
	SEC_INFO = "Information",
	SEC_WINDOW = "Window",
	SEC_SHAPE = "Shape and buttons",
	SEC_ZOOM = "Zoom",
	SEC_MINI_EXTRAS = "Icons and information",
	OPT_MINI_CLUTTER_TIP = "The corner buttons (tracking, calendar, errors, group finder, addon menu) appear when the mouse is over the minimap.",
	OPT_MINI_BUTTONS_TIP = "They stay in the game's addon menu, on the bottom right corner.",
	OPT_MINI_WHEEL_TIP = "Hides the zoom buttons.",
	OPT_MINI_PINS_TIP = "The same as on the world map (entrances, boats, flight masters, quest givers, rares), as chosen there.",
	OPT_COORDS_MINIMAP_TIP = "The game already writes them below the minimap.",
	OPT_FADE_TIP = "Opaque with the mouse over it.",
	PINS_DESC = "Click a pin to set a waypoint (the game's marker and arrow); click again to remove it.",
	OPT_FLIGHTS_DESC = "The ones not discovered yet appear gray after you talk to a flight master on that continent.",
	OPT_QUESTS_DESC = "Only quests this character can take now: level, faction, race, class, previous quests, professions, reputation and spells.",
	OPT_TURNINS_DESC = "Only where the game itself does not mark it already.",
	OPT_REPEATABLES_DESC = "Bounties and reputation turn-ins that can be done again. Some ask for items you collect first. Dailies and other repeatables already in your log are blue as well.",
	OPT_CONVERGENCES_DESC = "Where a Skyborne draws power from: elemental convergences for the Horde, ley lines for the Alliance.",
	OPT_CONVERGENCES_ALL = "Also on characters that are not Skyborne",
	OPT_GRAVEYARDS_DESC = "Where the spirit healers are, on the world map and, with the map's icons, on the minimap.",
	OPT_CORPSE_DESC = "On your own map and on the minimap, until you are alive again. The game's map already marks the corpse itself.",
	OPT_PLAYER_ARROW = "Painted arrow for your character (own map and minimap)",
	OPT_GAME_PINS = "Painted icons for the game's quest and capital pins",
	OPT_GAME_PINS_DESC = "The quests of your log on the world map ('...' in progress, gold '?' when ready to hand in, a ring on the tracked one) and the capitals. Clicking them works as before.",
	OPT_QUEST_LOG = "Quest panel beside the map with more about each quest",
	OPT_QUEST_LOG_DESC = "In the details: level, zone and the share of your level the XP is worth, and the text in the game's standard font. In the list: a green band on the quests ready to hand in and the objectives done.",
	OPT_PIN_SCALE = "Pin size",
	OPT_PIN_ALPHA = "Pin opacity",
	OPT_COORDS_MAP = "Coordinates of the player and the cursor at the bottom of the map",
	OPT_ZONE_LEVELS = "Level range of the zones",
	OPT_ZONE_FISHING = "Fishing skill of the zones",
	OPT_ZONE_FISHING_TIP = "After the level range: the minimum Fishing skill to fish in the zone and the skill from which no fish gets away. Red: not yet; yellow: fish get away; green: none does. Subzones with their own range on a second line.",
	OPT_COORDS_MINIMAP = "Coordinates on the minimap",
	SECTION_MAP = "World map",
	OPT_FADE = "Transparent while moving",
	OPT_FADE_ALPHA = "Opacity while moving",
	OPT_SCALE = "Map scale",
	RESET_MAP = "Reset position and scale",
	MAP_BY_HUB = "Moving and scaling the map are done by ForeverUI: drag the map, Ctrl+Wheel for the scale.",
	SEC_MAP_ZOOM = "Zoom and size",
	OPT_MAP_MAX_ZOOM = "Maximum zoom",
	OPT_MAP_DETAIL = "Minimap detail when zoomed in",
	OPT_MAP_DETAIL_TIP = "As you zoom in on the map, the game's minimap of the same ground (tree cover, rocks, roads, buildings) is blended over the painted map, more the closer you are. Not over caves, dungeons, Ironforge and Undercity (their minimap is the surface above).",
	OPT_MAP_DETAIL_ALPHA = "Strength of the detail",
	OPT_MAP_DETAIL_ALWAYS = "Always the 3D map (the minimap's pictures, at any zoom)",
	OPT_MAP_REVEAL = "Map without fog",
	OPT_MAP_REVEAL_TIP = "The parts of a zone you have not explored yet show too, darker (from the game's own map pieces).",
	OPT_MAP_REVEAL_DIM = "Brightness of the unexplored parts",
	OPT_MAP_LEVELS_TIP = "Each area of a zone painted by its level against yours, in the colors of quest difficulty: green, yellow, orange, red. Areas far below you stay as they are. Levels from the game's own tables; the zone, not each quest.",
	OPT_MAP_LEVELS_ALPHA = "Strength of the color",
	SEC_DUNGEON_MAP = "Dungeons",
	OPT_DUNGEON_MAP = "Dungeon map when the map is opened inside one",
	OPT_DUNGEON_MAP_TIP = "Inside a dungeon the game gives no map and no position. Opening the map there shows the dungeon's drawn map, floor by floor, with its bosses (defeated ones checked), or its 3D map (the dungeon from above, as the minimap draws it). Where you are, only the minimap shows. Off while OpenMap is loaded.",
	OPT_MAP_BUTTONS = "Zoom in, zoom out and center buttons on the map",
	OPT_MAP_FOLLOW = "Follow the character while zoomed",
	OPT_MAP_OPEN_ZOOM = "Open at the last zoom, around you",
	OPT_MAP_OPEN_ZOOM_TIP = "When the map opens on the map you are in, it comes back at the zoom it was closed at there, with you in the middle (shown whole, it opens whole). Off: it always opens whole.",
	OPT_MAP_FOLLOW_TIP = "Zoomed in on the map you are in, the view keeps you in the middle as you walk. It stops once you take the map over: zooming with the wheel somewhere else, dragging the map or clicking on it (zooming with the cursor over your arrow keeps following). It comes back with the center button, when you open the map again or when you go to another map.",
	OPT_MAP_RESIZE = "Resize grip in the bottom right corner",
	OPT_MAP_RESIZE_TIP = "Drag the corner to make the window bigger or smaller; the height follows, keeping the map's shape. The quest log beside the map still opens and closes as usual.",
	RESET_MAP_SIZE = "Reset size",
	MAP_ZOOM_OPENMAP = "OpenMap is loaded and zooms and sizes the map its own way: these options are off while it is on.",
	MARKERS_DESC = "Markers of your own, with an icon and a name, as many as you want (the game's pin is a single waypoint). They show on the world map and on the minimap, for every character of the account.",
	OPT_MARKERS = "Show my markers and their button on the map",
	MARKERS_CLEAR = "Remove all markers (%d)",
	OPT_MARKERS_SCOPE = "Markers kept for",
	OPT_MARKERS_SCOPE_TIP = "The whole account: every character sees the same markers. Each character: each has its own list. Both lists are kept: switching back shows the other again.",
	MARKERS_SCOPE_ACCOUNT = "The whole account",
	MARKERS_SCOPE_CHARACTER = "Each character",
	OWN_MAP_DESC = "ForeverUI draws the map itself, over the game's: the same art and explored areas, smooth zoom, and the game's quests, points of interest, waypoint and group in our look. The window, the navigation bar and the quest log stay the game's. Turn it off to get the game's map back.",
	OPT_OWN_MAP = "Draw our own map over the game's",
	OPT_OWN_MAP_BUTTON = "Button to switch it, by the zoom buttons",
	OWN_MINIMAP = "Own minimap",
	OWN_MINIMAP_DESC = "ForeverUI draws the minimap itself, over the game's, from the same images: our pins, the arrow, the group, the waypoint (on the edge when farther) and the town services in our icons, in place of the game's old dots. The game's comes back by itself indoors, in dungeons and while you are a ghost.",
	OPT_OWN_MINIMAP = "Draw our own minimap over the game's",
	OPT_OWN_MINIMAP_TRACKING = "The game's minimap while tracking herbs, minerals or creatures",
	OPT_OWN_MINIMAP_TRACKING_TIP = "Those dots are drawn only by the game's minimap: with this on, it comes back while a tracking spell is on.",
	SERVICES_DESC = "Innkeepers, bankers, mailboxes, trainers and vendors of your side on zone and city maps (QuestieDB's Forever data). On the minimap they follow the tracking menu.",
	OPT_MAP_SERVICES = "Show town services on the world map",
	OPT_QUEST_AREA_INSIDE = "Stronger while you are inside",
	OPT_QUEST_AREA_INSIDE_TIP = "The area of a quest you are standing in is drawn stronger on the map and the minimap, as the selected quest's (the game tells when you go in and out).",
	OPT_QUEST_AREA_INSIDE_SOUND = "A sound on the way in",
	OPT_QUEST_AREAS_TIP = "The shaded zones where the objectives are, of every quest of the log not complete yet (the game's map shows only the tracked one). On our own map and minimap; not on a turning minimap.",
	OPT_QUEST_AREA_ALPHA = "Strength",
	MAP_ZOOM_OWN = "Zoom, drag and following you are the own map's (the game's map is not zoomed by ForeverUI: the game would block its icons in combat).",
	OPT_MAP_FILTER_BUTTON = "Filter button on the map (what it shows)",
	SECTION_MINIMAP = "Minimap",
	OPT_MINI_SQUARE = "Square minimap with the border of the game windows",
	OPT_MINI_COMPASS = "Compass (N, E, S, W)",
	OPT_MINI_COMPASS_TIP = "The cardinal points inside the edges of the square minimap, north in yellow. With the game's \"Rotate minimap\" option on, they turn with the map.",
	OPT_MINI_SCALE = "Minimap size",
	OPT_MINI_PIN_SCALE = "Icon size on the minimap",
	OPT_MINI_PIN_ALPHA = "Icon opacity on the minimap",
	OPT_MINI_CLUTTER = "Corner buttons only with the mouse over",
	OPT_MINI_BUTTONS = "Hide the addon buttons",
	OPT_MINI_WHEEL = "Zoom with the mouse wheel",
	OPT_MINI_ZOOM_RESET = "Zoom goes back after",
	OPT_MINI_TRACKING = "Right-click: tracking menu",
	OPT_MINI_OWN_FLIGHTS = "Flight masters only with ForeverUI's icon",
	OPT_MINI_OWN_FLIGHTS_TIP = "Turns off the game's flight master tracking, which drew its old icon under ours, while the flight masters show on the minimap. Turned off here, the tracking menu can turn the game's back on.",
	OPT_MINI_OWN_SERVICES = "Town services (innkeeper, banker, mailbox, repair...) with ForeverUI's icons",
	OPT_MINI_OWN_SERVICES_TIP = "Shown on the minimap, indoors too, for what is on in the tracking menu (places from QuestieDB's Forever data). The game's tracking of these services is turned off so its own icons are not drawn; turned off here, it comes back as you had it in the menu.",
	OPT_MINI_PINS = "Map icons nearby",
	OPT_MINI_PING = "Name of who pinged the minimap",
	MINI_NEVER = "never",
	MINI_SECONDS = "%d s",
	-- rares
	SEC_RARES = "Rares",
	RARES_DESC = "The game only reveals creatures near you, so these are the rares you have seen: alive or dead, and how long ago. Enemy nameplates help to spot them sooner.",
	OPT_RARES_TIP = "On the world map and the minimap. Alive ones stay for 30 minutes after last seen, dead ones for an hour. |cffffd200/foui map raros|r lists them.",
	OPT_RARES_ALERT = "Warn on screen when one is seen alive",
	OPT_RARES_SOUND = "Warning sound",
	RARES_CLEAR = "Forget the rares seen",
}, {
	SEC_ICONS = "Ícones",
	SEC_INFO = "Informações",
	SEC_WINDOW = "Janela",
	SEC_SHAPE = "Formato e botões",
	SEC_ZOOM = "Zoom",
	SEC_MINI_EXTRAS = "Ícones e informações",
	OPT_MINI_CLUTTER_TIP = "Os botões dos cantos (rastreamento, calendário, erros, procurar grupo, menu de addons) aparecem com o mouse sobre o minimapa.",
	OPT_MINI_BUTTONS_TIP = "Eles ficam no menu de addons do jogo, no canto inferior direito.",
	OPT_MINI_WHEEL_TIP = "Esconde os botões de zoom.",
	OPT_MINI_PINS_TIP = "Os mesmos do mapa-múndi (entradas, barcos, mestres de voo, NPCs de missão, raros), conforme as escolhas de lá.",
	OPT_COORDS_MINIMAP_TIP = "O jogo já escreve as suas embaixo do minimapa.",
	OPT_FADE_TIP = "Opaco com o mouse em cima.",
	PINS_DESC = "Clique num ícone para marcar o destino (marcador e seta do jogo); clique de novo para tirar.",
	OPT_FLIGHTS_DESC = "Os ainda não descobertos aparecem em cinza depois que você fala com um mestre de voo naquele continente.",
	OPT_QUESTS_DESC = "Só missões que este personagem pode pegar agora: nível, facção, raça, classe, missões anteriores, profissões, reputação e magias.",
	OPT_TURNINS_DESC = "Só onde o próprio jogo ainda não marca.",
	OPT_REPEATABLES_DESC = "Recompensas e entregas de reputação que podem ser feitas de novo. Algumas pedem itens que você junta antes. Diárias e outras repetíveis que já estão no seu registro também ficam azuis.",
	OPT_CONVERGENCES_DESC = "Onde um Skyborne extrai poder: convergências elementais para a Horda, linhas de Ley para a Aliança.",
	OPT_CONVERGENCES_ALL = "Também em personagens que não são Skyborne",
	OPT_GRAVEYARDS_DESC = "Onde ficam os curandeiros espirituais, no mapa-múndi e, com os ícones do mapa, no minimapa.",
	OPT_CORPSE_DESC = "No mapa próprio e no minimapa, até você voltar à vida. O mapa do jogo já marca o corpo por conta própria.",
	OPT_PLAYER_ARROW = "Seta pintada do seu personagem (mapa próprio e minimapa)",
	OPT_GAME_PINS = "Ícones pintados nos pontos de missão e capitais do jogo",
	OPT_GAME_PINS_DESC = "As missões do seu registro no mapa-múndi ('...' em andamento, '?' dourado quando prontas para entregar, anel na rastreada) e as capitais. O clique funciona como antes.",
	OPT_QUEST_LOG = "Painel de missões ao lado do mapa com mais sobre cada missão",
	OPT_QUEST_LOG_DESC = "Nos detalhes: nível, zona e quanto do seu nível a XP vale, e o texto na fonte padrão do jogo. Na lista: faixa verde nas prontas para entregar e objetivos feitos.",
	OPT_PIN_SCALE = "Tamanho dos ícones",
	OPT_PIN_ALPHA = "Opacidade dos ícones",
	OPT_COORDS_MAP = "Coordenadas do jogador e do cursor embaixo do mapa",
	OPT_ZONE_LEVELS = "Faixa de nível das zonas",
	OPT_ZONE_FISHING = "Nível de pesca das zonas",
	OPT_ZONE_FISHING_TIP = "Depois da faixa de nível: a perícia mínima de Pesca para pescar na zona e a partir de quanto nenhum peixe foge. Vermelho: ainda não; amarelo: os peixes fogem; verde: nenhum foge. As subzonas com faixa própria ficam numa segunda linha.",
	OPT_COORDS_MINIMAP = "Coordenadas no minimapa",
	SECTION_MAP = "Mapa-múndi",
	OPT_FADE = "Transparente enquanto anda",
	OPT_FADE_ALPHA = "Opacidade enquanto anda",
	OPT_SCALE = "Escala do mapa",
	RESET_MAP = "Restaurar posição e escala",
	MAP_BY_HUB = "Mover e escalar o mapa ficam com o ForeverUI: arraste o mapa e use Ctrl+Roda para a escala.",
	SEC_MAP_ZOOM = "Zoom e tamanho",
	OPT_MAP_MAX_ZOOM = "Zoom máximo",
	OPT_MAP_DETAIL = "Detalhe do minimapa ao aproximar",
	OPT_MAP_DETAIL_TIP = "Conforme você aproxima o mapa, o minimapa do jogo do mesmo lugar (árvores, pedras, estradas, construções) aparece misturado ao mapa pintado, mais forte quanto mais perto. Não aparece em cavernas, masmorras, Altaforja e Cidade Baixa (o minimapa delas é a superfície acima).",
	OPT_MAP_DETAIL_ALPHA = "Intensidade do detalhe",
	OPT_MAP_DETAIL_ALWAYS = "Sempre o mapa 3D (as imagens do minimapa, em qualquer zoom)",
	OPT_MAP_REVEAL = "Mapa sem névoa",
	OPT_MAP_REVEAL_TIP = "As partes da zona que você ainda não explorou também aparecem, mais escuras (a partir das peças de mapa do próprio jogo).",
	OPT_MAP_REVEAL_DIM = "Brilho das partes não exploradas",
	OPT_MAP_LEVELS_TIP = "Cada área da zona pintada pelo nível dela frente ao seu, nas cores de dificuldade das missões: verde, amarelo, laranja, vermelho. As áreas bem abaixo de você ficam como estão. Níveis das tabelas do próprio jogo; vale para a área, não para cada missão.",
	OPT_MAP_LEVELS_ALPHA = "Intensidade da cor",
	SEC_DUNGEON_MAP = "Masmorras",
	OPT_DUNGEON_MAP = "Mapa da masmorra ao abrir o mapa dentro dela",
	OPT_DUNGEON_MAP_TIP = "Dentro da masmorra o jogo não dá mapa nem posição. Abrindo o mapa lá dentro, aparece o mapa desenhado da masmorra, andar por andar, com os chefes (os derrotados marcados), ou o mapa 3D (a masmorra vista de cima, como o minimapa a desenha). Onde você está, só o minimapa mostra. Desligado com o OpenMap carregado.",
	OPT_MAP_BUTTONS = "Botões de aproximar, afastar e centralizar no mapa",
	OPT_MAP_FOLLOW = "Seguir o personagem com o mapa aproximado",
	OPT_MAP_OPEN_ZOOM = "Abrir no último zoom, em volta de você",
	OPT_MAP_OPEN_ZOOM_TIP = "Quando o mapa abre no mapa em que você está, ele volta no zoom em que foi fechado ali, com você no meio (fechado inteiro, abre inteiro). Desligado: abre sempre inteiro.",
	OPT_MAP_FOLLOW_TIP = "Aproximado no mapa em que você está, ele mantém você no meio enquanto anda. Para assim que você mexe no mapa: dar zoom com a rodinha em outro ponto, arrastar ou clicar no mapa (dar zoom com o cursor sobre a sua seta continua seguindo). Volta com o botão de centralizar, ao abrir o mapa de novo ou ao trocar de mapa.",
	OPT_MAP_RESIZE = "Alça de redimensionar no canto inferior direito",
	OPT_MAP_RESIZE_TIP = "Arraste o canto para deixar a janela maior ou menor; a altura acompanha, mantendo o formato do mapa. O registro de missões ao lado continua abrindo e fechando normalmente.",
	RESET_MAP_SIZE = "Restaurar tamanho",
	MAP_ZOOM_OPENMAP = "O OpenMap está carregado e cuida do zoom e do tamanho do mapa do jeito dele: estas opções ficam desligadas enquanto ele estiver ativo.",
	MARKERS_DESC = "Marcadores seus, com ícone e nome, quantos quiser (o marcador do jogo é um destino só). Aparecem no mapa-múndi e no minimapa, para todos os personagens da conta.",
	OPT_MARKERS = "Mostrar meus marcadores e o botão deles no mapa",
	MARKERS_CLEAR = "Remover todos os marcadores (%d)",
	OPT_MARKERS_SCOPE = "Marcadores guardados para",
	OPT_MARKERS_SCOPE_TIP = "A conta toda: todos os personagens veem os mesmos marcadores. Cada personagem: cada um tem a sua própria lista. As duas listas ficam guardadas: voltar mostra a outra de novo.",
	MARKERS_SCOPE_ACCOUNT = "A conta toda",
	MARKERS_SCOPE_CHARACTER = "Cada personagem",
	OWN_MAP_DESC = "O ForeverUI desenha o mapa ele mesmo, por cima do do jogo: a mesma arte e as mesmas áreas exploradas, zoom suave, e as missões, pontos de interesse, destino e grupo do jogo no nosso visual. A janela, a barra de navegação e o registro de missões continuam sendo os do jogo. Desligue para voltar ao mapa do jogo.",
	OPT_OWN_MAP = "Desenhar nosso próprio mapa por cima do do jogo",
	OPT_OWN_MAP_BUTTON = "Botão para alternar, junto dos botões de zoom",
	OWN_MINIMAP = "Minimapa próprio",
	OWN_MINIMAP_DESC = "O ForeverUI desenha o minimapa ele mesmo, por cima do do jogo, com as mesmas imagens: os nossos ícones, a seta, o grupo, o destino (na borda quando está longe) e os serviços das cidades nos nossos ícones, no lugar dos pontinhos antigos do jogo. O do jogo volta sozinho em lugares fechados, em masmorras e enquanto você é um fantasma.",
	OPT_OWN_MINIMAP = "Desenhar nosso próprio minimapa por cima do do jogo",
	OPT_OWN_MINIMAP_TRACKING = "Minimapa do jogo ao rastrear ervas, minérios ou criaturas",
	OPT_OWN_MINIMAP_TRACKING_TIP = "Esses pontos só o minimapa do jogo desenha: com esta opção, ele volta enquanto um rastreamento de magia estiver ligado.",
	SERVICES_DESC = "Estalajadeiros, banqueiros, correios, instrutores e vendedores do seu lado nos mapas das zonas e cidades (dados do QuestieDB para o Forever). No minimapa eles seguem o menu de rastreamento.",
	OPT_MAP_SERVICES = "Mostrar os serviços das cidades no mapa-múndi",
	OPT_QUEST_AREA_INSIDE = "Mais forte enquanto você está dentro",
	OPT_QUEST_AREA_INSIDE_TIP = "A área da missão em que você está é desenhada mais forte no mapa e no minimapa, como a da missão selecionada (o jogo avisa quando você entra e sai).",
	OPT_QUEST_AREA_INSIDE_SOUND = "Um som ao entrar",
	OPT_QUEST_AREAS_TIP = "As zonas sombreadas onde ficam os objetivos, de todas as missões do registro ainda não concluídas (o mapa do jogo mostra só a rastreada). No mapa e no minimapa próprios; não no minimapa que gira.",
	OPT_QUEST_AREA_ALPHA = "Intensidade",
	MAP_ZOOM_OWN = "O zoom, arrastar e seguir você são do mapa próprio (o mapa do jogo não é aproximado pelo ForeverUI: o jogo bloquearia os pontos dele em combate).",
	OPT_MAP_FILTER_BUTTON = "Botão de filtro no mapa (o que ele mostra)",
	SECTION_MINIMAP = "Minimapa",
	OPT_MINI_SQUARE = "Minimapa quadrado com a borda das janelas do jogo",
	OPT_MINI_COMPASS = "Bússola (N, L, S, O)",
	OPT_MINI_COMPASS_TIP = "Os pontos cardeais dentro das bordas do minimapa quadrado, o norte em amarelo. Com a opção \"Girar minimapa\" do jogo ligada, eles giram junto com o mapa.",
	OPT_MINI_SCALE = "Tamanho do minimapa",
	OPT_MINI_PIN_SCALE = "Tamanho dos ícones no minimapa",
	OPT_MINI_PIN_ALPHA = "Opacidade dos ícones no minimapa",
	OPT_MINI_CLUTTER = "Botões dos cantos só com o mouse em cima",
	OPT_MINI_BUTTONS = "Esconder os botões de addons",
	OPT_MINI_WHEEL = "Zoom com a roda do mouse",
	OPT_MINI_ZOOM_RESET = "Zoom volta depois de",
	OPT_MINI_TRACKING = "Clique direito: menu de rastreamento",
	OPT_MINI_OWN_FLIGHTS = "Mestres de voo só com o ícone do ForeverUI",
	OPT_MINI_OWN_FLIGHTS_TIP = "Desliga o rastreamento de mestres de voo do jogo, que desenhava o ícone antigo por trás do nosso, enquanto os mestres de voo aparecem no minimapa. Desligado aqui, o menu de rastreamento pode religar o do jogo.",
	OPT_MINI_OWN_SERVICES = "Serviços das cidades (estalajadeiro, banqueiro, correio, reparo...) com os ícones do ForeverUI",
	OPT_MINI_OWN_SERVICES_TIP = "Aparecem no minimapa, inclusive em lugares fechados, conforme o que estiver ligado no menu de rastreamento (locais dos dados do QuestieDB para o Forever). O rastreamento desses serviços no jogo fica desligado para que os ícones dele não apareçam; ao desligar esta opção, ele volta como estava no menu.",
	OPT_MINI_PINS = "Ícones do mapa por perto",
	OPT_MINI_PING = "Nome de quem deu ping no minimapa",
	MINI_NEVER = "nunca",
	MINI_SECONDS = "%d s",
	SEC_RARES = "Raros",
	RARES_DESC = "O jogo só revela criaturas perto de você, então aqui ficam os raros que você viu: vivos ou mortos, e há quanto tempo. Placas de nome de inimigos ajudam a vê-los antes.",
	OPT_RARES_TIP = "No mapa-múndi e no minimapa. Vivos ficam 30 minutos depois da última vez vistos, mortos ficam uma hora. |cffffd200/foui map raros|r lista todos.",
	OPT_RARES_ALERT = "Avisar na tela quando um for visto vivo",
	OPT_RARES_SOUND = "Som do aviso",
	RARES_CLEAR = "Esquecer os raros vistos",
})

local S = F.Settings
local UI = F.UI

local function Page(key, title, icon, order)
	return {key = key, title = title, icon = "Interface\\Icons\\" .. icon, order = order, group = "map",
		domain = "map", db = function() return ns.db end, defaults = ns.defaults}
end

local function Pins() ns.Pins:MarkDirty() end


--[[ World map ]]--

S:AddPage(Page("worldmap", L.SECTION_MAP, "INV_Misc_Map_01", 10), function(P)
	P:Section(L.SEC_ICONS, {note = L.PINS_DESC})
	P:Check{"dungeons", L.OPT_DUNGEONS, half = true, apply = Pins}
	P:Check{"piers", L.OPT_PIERS, half = true, apply = Pins}
	-- (the game's flight master tracking is off only while ours are drawn: back at once when not)
	P:Check{"flights", L.OPT_FLIGHTS, tip = L.OPT_FLIGHTS_DESC, half = true, apply = function()
		Pins()
		ns.Minimap:ApplyOwnTracking()
	end}
	local quests = P:Check{"quests", L.OPT_QUESTS, tip = L.OPT_QUESTS_DESC, half = true, apply = Pins}
	local turnins = P:Check{"turnins", L.OPT_TURNINS, tip = L.OPT_TURNINS_DESC, half = true, apply = Pins}
	P:Check{"graveyards", L.OPT_GRAVEYARDS, tip = L.OPT_GRAVEYARDS_DESC, half = true, apply = Pins}
	P:Check{"corpse", L.OPT_CORPSE, tip = L.OPT_CORPSE_DESC, half = true, apply = Pins}
	-- (the gray turn-ins are a kind of turn-in; the blue repeatables, of the quests to take)
	P:Check{"turninsPending", L.OPT_TURNINS_PENDING, parent = turnins, apply = Pins}
	P:Check{"repeatables", L.OPT_REPEATABLES, parent = quests, tip = L.OPT_REPEATABLES_DESC,
		apply = function() ns.Quests:Reset() end}
	local convergences = P:Check{"convergences", L.OPT_CONVERGENCES, tip = L.OPT_CONVERGENCES_DESC, apply = Pins}
	P:Check{"convergencesAll", L.OPT_CONVERGENCES_ALL, parent = convergences, apply = Pins}
	P:Check{"playerArrow", L.OPT_PLAYER_ARROW, apply = function() ns.Arrow:Apply() end}
	P:Check{"gamePins", L.OPT_GAME_PINS, tip = L.OPT_GAME_PINS_DESC, apply = function() ns.GamePins:Apply() end}
	P:Check{"questLog", L.OPT_QUEST_LOG, tip = L.OPT_QUEST_LOG_DESC, apply = function() ns.QuestLog:Apply() end}
	P:Check{"mapFilterButton", L.OPT_MAP_FILTER_BUTTON, tip = L.FILTER_TIP, apply = function() ns.MapZoom:RefreshButtons() end}
	P:Slider{"pinScale", L.OPT_PIN_SCALE, 0.6, 1.6, 0.1, percent = true, live = true, half = true,
		apply = function() ns.Pins:Layout() end}
	P:Slider{"pinAlpha", L.OPT_PIN_ALPHA, 0.3, 1, 0.05, percent = true, live = true, half = true,
		apply = function() ns.Pins:Layout() end}

	P:Section(L.SEC_SERVICES, {note = L.SERVICES_DESC})
	local services = P:Check{"mapServices", L.OPT_MAP_SERVICES, apply = Pins}
	for _, kind in ipairs(ns.ServicePins.KINDS) do
		P:Check{"svc_" .. kind, ns.ServicePins.LABELS[kind], half = true, parent = services, apply = Pins}
	end

	P:Section(L.SEC_RARES, {note = L.RARES_DESC})
	local rares = P:Check{"rares", L.OPT_RARES, tip = L.OPT_RARES_TIP, apply = function() ns.Rares:Apply() end}
	P:Check{"raresAlert", L.OPT_RARES_ALERT, parent = rares}
	P:Check{"raresSound", L.OPT_RARES_SOUND, parent = rares}
	P:Button{L.RARES_CLEAR, parent = rares, onClick = function() ns.Rares:Clear() end}

	P:Section(L.SEC_GATHER, {note = L.GATHER_DESC})
	P:Button{L.GATHER_OPEN, onClick = function() ns.Gathering:Open() end}
	local gather = P:Check{"gather", L.OPT_GATHER, tip = L.OPT_GATHER_TIP, apply = Pins}
	P:Check{"gatherOnlyMine", L.OPT_GATHER_MINE, tip = L.OPT_GATHER_MINE_TIP, parent = gather, apply = Pins}
	P:Button{L.GATHER_CLEAR, parent = gather, onClick = function()
		UI.Confirm({text = L.GATHER_CLEAR_ASK, onAccept = function() ns.Gathering:Clear() end})
	end}

	P:Section(L.MARKERS, {note = L.MARKERS_DESC})
	local markers = P:Check{"markersShown", L.OPT_MARKERS, apply = function()
		ns.Pins:MarkDirty()
		ns.MapZoom:RefreshButtons() -- (only the markers button: no rebuild of the game's map)
	end}
	-- the account's list or each character's own (the clear button then counts the one in use)
	local clearButton
	P:Choice{"markersScope", L.OPT_MARKERS_SCOPE, {
		{"account", L.MARKERS_SCOPE_ACCOUNT}, {"character", L.MARKERS_SCOPE_CHARACTER},
	}, tip = L.OPT_MARKERS_SCOPE_TIP, parent = markers, apply = function()
		ns.Pins:MarkDirty()
		if clearButton then clearButton:Refresh() end
	end}
	-- the button says how many there are
	P:Custom{label = L.MARKERS_CLEAR:format(0), parent = markers, build = function(parent)
		local button
		button = UI.Button(parent, {text = L.MARKERS_CLEAR:format(ns.Markers:Count()), onClick = function()
			ns.Markers:RemoveAll()
			button:Refresh()
		end})
		function button:Refresh()
			self:SetText(L.MARKERS_CLEAR:format(ns.Markers:Count()))
			self:SetWidth(math.max(80, math.ceil(self.fuiLabel:GetUnboundedStringWidth()) + 2 * F.Theme.space.lg))
		end
		button:Refresh()
		clearButton = button
		return button
	end}

	P:Section(L.SEC_INFO)
	P:Check{"coordsMap", L.OPT_COORDS_MAP, apply = function() ns.Coords:Refresh() end}
	local levels = P:Check{"zoneLevels", L.OPT_ZONE_LEVELS, apply = function() ns.ZoneLevels:Refresh() end}
	P:Check{"zoneFishing", L.OPT_ZONE_FISHING, tip = L.OPT_ZONE_FISHING_TIP, parent = levels,
		apply = function() ns.ZoneLevels:Refresh() end}
	local flight = P:Check{"flightTimer", L.OPT_FLIGHT_TIMER, tip = L.OPT_FLIGHT_TIMER_TIP,
		apply = function() ns.FlightTimer:Apply() end}
	P:Button{L.FLIGHT_FORGET, parent = flight, onClick = function() ns.FlightTimer:Forget() end}
	P:Check{"flightList", L.OPT_FLIGHT_LIST, tip = L.OPT_FLIGHT_LIST_TIP, apply = function() ns.FlightList:Apply() end}
	P:Check{"worldMarker", L.OPT_WORLD_MARKER, tip = L.OPT_WORLD_MARKER_TIP, apply = function() ns.WorldMarker:Apply() end}

	P:Section(L.SEC_WINDOW)
	local fade = P:Check{"fade", L.OPT_FADE, tip = L.OPT_FADE_TIP, apply = function() ns.MapFrame:ApplyGameFade() end}
	P:Slider{"fadeAlpha", L.OPT_FADE_ALPHA, 0.1, 0.9, 0.05, percent = true, live = true, parent = fade}
	-- the window's place and scale: the Hub's frame mover has it when it is on
	local function HubMoves() return ns.MapFrame:HubMovesMap() end
	local function OwnMoves() return not ns.MapFrame:HubMovesMap() end
	P:Note{L.MAP_BY_HUB, hidden = OwnMoves}
	P:Note{L.DRAG_MAP, hidden = HubMoves}
	P:Slider{"scale", L.OPT_SCALE, 0.5, 1.5, 0.05, percent = true, live = true, hidden = HubMoves,
		apply = function() ns.MapFrame:ApplySettings() end}
	P:Button{L.RESET_MAP, hidden = HubMoves, onClick = function() ns.MapFrame:ResetPosition() end}

	P:Section(L.OWN_MAP, {note = L.OWN_MAP_DESC})
	local own = P:Check{"ownMap", L.OPT_OWN_MAP, apply = function() ns.OwnMap:Apply() end}
	P:Check{"ownMapButton", L.OPT_OWN_MAP_BUTTON, parent = own, apply = function() ns.MapZoom:RefreshButtons() end}
	-- (not under the own map: the areas are on the own minimap too)
	local areas = P:Check{"questAreas", L.OPT_QUEST_AREAS, tip = L.OPT_QUEST_AREAS_TIP,
		apply = function() ns:Fire("QuestAreasChanged") end}
	P:Slider{"questAreaAlpha", L.OPT_QUEST_AREA_ALPHA, 0.15, 0.9, 0.05, percent = true, live = true, parent = areas,
		apply = function() ns.QuestAreas:Restyle() end}
	local inside = P:Check{"questAreaInside", L.OPT_QUEST_AREA_INSIDE, tip = L.OPT_QUEST_AREA_INSIDE_TIP,
		apply = function() ns.QuestAreas:ApplyInside() end}
	P:Check{"questAreaInsideSound", L.OPT_QUEST_AREA_INSIDE_SOUND, parent = inside}

	-- (the zoom is our own map's: the game's map is not zoomed from our code, MapZoom.lua)
	P:Section(L.SEC_MAP_ZOOM)
	local function Blocked() return ns.MapZoom:IsBlocked() end
	local function Open() return not ns.MapZoom:IsBlocked() end
	P:Note{L.MAP_ZOOM_OPENMAP, hidden = Open}
	P:Note{L.MAP_ZOOM_OWN, hidden = Blocked}
	P:Slider{"mapMaxZoom", L.OPT_MAP_MAX_ZOOM, 2, 8, 1, format = "%dx", hidden = Blocked}
	local detail = P:Check{"mapDetail", L.OPT_MAP_DETAIL, tip = L.OPT_MAP_DETAIL_TIP, hidden = Blocked,
		apply = function() ns.MapDetail:Apply() end}
	P:Slider{"mapDetailAlpha", L.OPT_MAP_DETAIL_ALPHA, 0.2, 1, 0.05, percent = true, live = true, parent = detail,
		hidden = Blocked, apply = function() ns.MapDetail:Apply() end}
	P:Check{"mapDetailAlways", L.OPT_MAP_DETAIL_ALWAYS, tip = L.DETAIL_ALWAYS_TIP, parent = detail, hidden = Blocked,
		apply = function() ns.MapDetail:Apply() end}
	local reveal = P:Check{"mapReveal", L.OPT_MAP_REVEAL, tip = L.OPT_MAP_REVEAL_TIP, hidden = Blocked,
		apply = function() ns.OwnMap:RefreshExplored() end}
	P:Slider{"mapRevealDim", L.OPT_MAP_REVEAL_DIM, 0.2, 0.9, 0.05, percent = true, live = true, parent = reveal,
		hidden = Blocked, apply = function() ns.OwnMap:RefreshExplored() end}
	local levelColors = P:Check{"mapLevels", L.OPT_MAP_LEVELS, tip = L.OPT_MAP_LEVELS_TIP, hidden = Blocked,
		apply = function() ns.OwnMap:RefreshExplored() end}
	P:Slider{"mapLevelsAlpha", L.OPT_MAP_LEVELS_ALPHA, 0.1, 0.7, 0.05, percent = true, live = true, parent = levelColors,
		hidden = Blocked, apply = function() ns.OwnMap:RefreshExplored() end}
	P:Check{"mapButtons", L.OPT_MAP_BUTTONS, hidden = Blocked, apply = function() ns.MapZoom:RefreshButtons() end}
	P:Check{"mapFollow", L.OPT_MAP_FOLLOW, tip = L.OPT_MAP_FOLLOW_TIP, hidden = Blocked}
	P:Check{"mapOpenZoom", L.OPT_MAP_OPEN_ZOOM, tip = L.OPT_MAP_OPEN_ZOOM_TIP, hidden = Blocked}
	local resize = P:Check{"mapResize", L.OPT_MAP_RESIZE, tip = L.OPT_MAP_RESIZE_TIP, hidden = Blocked,
		apply = function() ns.MapZoom:Apply() end}
	P:Button{L.RESET_MAP_SIZE, parent = resize, hidden = Blocked, onClick = function() ns.MapZoom:ResetSize() end}

	P:Section(L.SEC_DUNGEON_MAP)
	P:Check{"dungeonMap", L.OPT_DUNGEON_MAP, tip = L.OPT_DUNGEON_MAP_TIP, apply = function() ns.DungeonMap:Apply() end}
	P:Check{"dungeonTracker", L.OPT_DUNGEON_TRACKER, tip = L.OPT_DUNGEON_TRACKER_TIP,
		apply = function() ns.DungeonTracker:Refresh() end}
	P:Button{L.HISTORY_OPEN, onClick = function() ns.DungeonTracker:OpenHistory() end}
end)


--[[ Minimap ]]--

S:AddPage(Page("minimap", L.SECTION_MINIMAP, "Ability_Hunter_Pathfinding", 20), function(P)
	local Mini = ns.Minimap
	P:Section(L.SEC_SHAPE)
	local square = P:Check{"miniSquare", L.OPT_MINI_SQUARE, reload = true}
	P:Check{"miniCompass", L.OPT_MINI_COMPASS, parent = square, tip = L.OPT_MINI_COMPASS_TIP,
		apply = function() Mini:ApplyCompass() end}
	P:Slider{"miniScale", L.OPT_MINI_SCALE, 0.7, 1.6, 0.05, percent = true, live = true, half = true,
		apply = function() Mini:ApplyScale() end}
	P:Slider{"miniPinScale", L.OPT_MINI_PIN_SCALE, 0.5, 1.5, 0.05, percent = true, live = true, half = true,
		apply = function() Mini:UpdatePins(true) end}
	P:Slider{"miniPinAlpha", L.OPT_MINI_PIN_ALPHA, 0.3, 1, 0.05, percent = true, live = true, half = true,
		apply = function() Mini:UpdatePins(true) end}
	P:Check{"miniClutter", L.OPT_MINI_CLUTTER, reload = true, tip = L.OPT_MINI_CLUTTER_TIP}
	P:Check{"miniButtons", L.OPT_MINI_BUTTONS, reload = true, tip = L.OPT_MINI_BUTTONS_TIP}

	P:Section(L.OWN_MINIMAP, {note = L.OWN_MINIMAP_DESC})
	local own = P:Check{"ownMinimap", L.OPT_OWN_MINIMAP, apply = function() ns.OwnMinimap:Apply() end}
	P:Check{"ownMinimapTracking", L.OPT_OWN_MINIMAP_TRACKING, parent = own, tip = L.OPT_OWN_MINIMAP_TRACKING_TIP}

	P:Section(L.SEC_ZOOM)
	local wheel = P:Check{"miniWheel", L.OPT_MINI_WHEEL, reload = true, tip = L.OPT_MINI_WHEEL_TIP}
	P:Slider{"miniZoomReset", L.OPT_MINI_ZOOM_RESET, 0, 60, 5, parent = wheel, format = function(value)
		return value == 0 and L.MINI_NEVER or L.MINI_SECONDS:format(value)
	end}

	P:Section(L.SEC_MINI_EXTRAS)
	P:Check{"miniPins", L.OPT_MINI_PINS, tip = L.OPT_MINI_PINS_TIP, apply = function()
		Mini:RefreshPins()
		Mini:ApplyOwnTracking() -- (our flight masters go with the pins: the game's back, or off)
	end}
	P:Check{"miniTracking", L.OPT_MINI_TRACKING}
	P:Check{"miniOwnFlights", L.OPT_MINI_OWN_FLIGHTS, tip = L.OPT_MINI_OWN_FLIGHTS_TIP,
		apply = function() Mini:ApplyOwnTracking() end}
	P:Check{"miniOwnServices", L.OPT_MINI_OWN_SERVICES, tip = L.OPT_MINI_OWN_SERVICES_TIP,
		apply = function()
			Mini:ApplyOwnTracking(true)
			Mini:RefreshPins()
		end}
	P:Check{"miniPing", L.OPT_MINI_PING}
	P:Check{"coordsMinimap", L.OPT_COORDS_MINIMAP, tip = L.OPT_COORDS_MINIMAP_TIP,
		apply = function() ns.Coords:Refresh() end}
end)


-- Opens the options on the world map's page, or the minimap's ("minimap"). The window is
-- ours: it opens in combat too (its page waits for the fight to end).
function ns:OpenSettings(page)
	F:OpenOptions(page == "minimap" and "minimap" or "worldmap")
end
