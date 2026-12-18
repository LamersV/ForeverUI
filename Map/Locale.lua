--[[
	ForeverUI - Map: the strings more than one file reads. Each file keeps its own strings with
	F.AddStrings (they all go to F.L, and ns.L is F.L).
--]]

local _, F = ...

F.AddStrings({
	HELP = "|cffffd200/foui map|r options  ·  |cffffd200/foui map way 45.2 33.1|r waypoint (or |cffffd200/way|r)  ·  |cffffd200/foui map way clear|r  ·  |cffffd200/foui map rares|r  ·  |cffffd200/foui map dungeon|r dungeon tracker  ·  |cffffd200/foui map history|r dungeon runs  ·  |cffffd200/foui map gather|r gathering places  ·  |cffffd200/foui map map|r / |cffffd200minimap|r own map / minimap on/off  ·  diagnostics: |cffffd200/foui map pins|r, |cffffd200buttons|r, |cffffd200frames|r, |cffffd200radius|r, |cffffd200destination|r",
	WAY_INVALID = "a waypoint cannot be set on this map.",
	-- pins
	DUNGEON_ENTRANCE = "Dungeon entrance",
	-- map window
	DRAG_MAP = "Drag the map by its title to move it.",
	-- settings
	OPT_DUNGEONS = "Dungeon and raid entrances",
	OPT_PIERS = "Boats, zeppelins and the tram",
	OPT_FLIGHTS = "Flight masters",
	OPT_QUESTS = "Quest givers",
	OPT_TURNINS = "Where to turn in completed quests",
	OPT_TURNINS_PENDING = "Where to turn in quests still in progress (gray)",
	OPT_REPEATABLES = "Repeatable quests (blue)",
	OPT_CONVERGENCES = "Elemental convergences and ley lines",
	OPT_GRAVEYARDS = "Graveyards (spirit healers)",
	OPT_CORPSE = "Tombstone on your corpse while dead",
	WAY_HELP = "Waypoint by coordinates (a name after them is shown in the world): |cffffd200/way 45.2 33.1 Copper vein|r  ·  remove: |cffffd200/way clear|r",
	OPT_MAP_LEVELS = "Areas in the color of their level",
	DETAIL_ALWAYS_TIP = "Shows the game's minimap pictures of the ground (trees, rocks, roads, buildings) in full over the map, at any zoom. Not under the ground (Ironforge, Undercity) nor on the continents' whole maps.",
	MARKERS = "Markers",
	OWN_MAP = "Own map",
	SEC_SERVICES = "Town services",
	OPT_QUEST_AREAS = "Areas of the quests in progress (map and minimap)",
	FILTER_TITLE = "Show on the map",
	FILTER_TIP = "Choose which icons and areas the world map shows. The same switches as in the options.",
	DATA_CREDIT = "Entrance, pier, graveyard and quest giver locations from MapUtils (D4KiR); town services from QuestieDB (Questie, GPL-3.0). For personal use.",
	MINI_TRACKING = "Tracking",
	MINI_PIN_HINT = "Click: waypoint",
	-- rares
	OPT_RARES = "Rares seen nearby",
	RARE_MINUTES = "%d min ago",
	RARE_HOURS = "%dh %02dmin ago",
}, {
	HELP = "|cffffd200/foui map|r opções  ·  |cffffd200/foui map way 45,2 33,1|r destino (ou |cffffd200/way|r)  ·  |cffffd200/foui map way clear|r  ·  |cffffd200/foui map raros|r  ·  |cffffd200/foui map masmorra|r painel da masmorra  ·  |cffffd200/foui map historico|r runs de masmorra  ·  |cffffd200/foui map coleta|r lugares de coleta  ·  |cffffd200/foui map mapa|r / |cffffd200minimapa|r liga/desliga o mapa / minimapa próprio  ·  diagnóstico: |cffffd200/foui map pinos|r, |cffffd200botoes|r, |cffffd200quadros|r, |cffffd200raio|r, |cffffd200destino|r",
	WAY_INVALID = "não é possível marcar um destino neste mapa.",
	DUNGEON_ENTRANCE = "Entrada da masmorra",
	DRAG_MAP = "Arraste o mapa pelo título para movê-lo.",
	OPT_DUNGEONS = "Entradas de masmorras e raides",
	OPT_PIERS = "Barcos, zepelins e o metrô",
	OPT_FLIGHTS = "Mestres de voo",
	OPT_QUESTS = "NPCs com missões",
	OPT_TURNINS = "Onde entregar missões concluídas",
	OPT_TURNINS_PENDING = "Onde entregar missões ainda em andamento (em cinza)",
	OPT_REPEATABLES = "Missões repetíveis (em azul)",
	OPT_CONVERGENCES = "Convergências elementais e linhas de Ley",
	OPT_GRAVEYARDS = "Cemitérios (curandeiros espirituais)",
	OPT_CORPSE = "Lápide no seu corpo enquanto está morto",
	WAY_HELP = "Destino por coordenadas (um nome depois delas aparece no mundo): |cffffd200/way 45,2 33,1 Veio de cobre|r  ·  tirar: |cffffd200/way clear|r",
	OPT_MAP_LEVELS = "Áreas na cor do nível",
	DETAIL_ALWAYS_TIP = "Mostra por inteiro, sobre o mapa, as imagens do minimapa do jogo (árvores, pedras, estradas, construções), em qualquer zoom. Não vale embaixo da terra (Altaforja, Cidade Baixa) nem no mapa inteiro dos continentes.",
	MARKERS = "Marcadores",
	OWN_MAP = "Mapa próprio",
	SEC_SERVICES = "Serviços das cidades",
	OPT_QUEST_AREAS = "Áreas das missões em andamento (mapa e minimapa)",
	FILTER_TITLE = "Mostrar no mapa",
	FILTER_TIP = "Escolha quais ícones e áreas o mapa-múndi mostra. As mesmas opções da página de opções.",
	DATA_CREDIT = "Locais de entradas, portos, cemitérios e NPCs de missão vindos do MapUtils (D4KiR); serviços das cidades do QuestieDB (Questie, GPL-3.0). Para uso pessoal.",
	MINI_TRACKING = "Rastreamento",
	MINI_PIN_HINT = "Clique: marcar destino",
	OPT_RARES = "Raros vistos por perto",
	RARE_MINUTES = "há %d min",
	RARE_HOURS = "há %dh%02d",
})
