local _, ns = ...

local L = {
	HELP = "|cffffd200/fmap|r options  ·  |cffffd200/fmap way 45.2 33.1|r waypoint (or |cffffd200/way|r)  ·  |cffffd200/fmap way clear|r",
	WAY_USAGE = "usage: /way 45.2 33.1 (in your zone) or /way <map ID> 45.2 33.1",
	WAY_SET = "waypoint: %s %.1f, %.1f",
	WAY_INVALID = "a waypoint cannot be set on this map.",

	-- pins
	PIN_HINT = "Click: waypoint  ·  Right-click: back",
	PIER_HINT = "Right-click: map of the destination",
	DUNGEON_ENTRANCE = "Dungeon entrance",
	RAID_ENTRANCE = "Raid entrance",
	DUNGEON_RAID_ENTRANCE = "Dungeon and raid entrance",
	DUNGEON_PATH = "Way to the entrance",
	BOAT = "Boat",
	ZEPPELIN = "Zeppelin",
	TRAM = "Tram",
	TO = "To %s",
	FLIGHT = "Flight master",
	FLIGHT_UNKNOWN = "Flight master (not discovered)",
	TURN_IN = "Turn in: %s",
	MORE_GIVERS = "+%d more",

	-- coordinates
	PLAYER = "Player",
	CURSOR = "Cursor",

	-- map window
	DRAG_MAP = "Drag the map by its title to move it.",

	-- settings
	SECTION_PINS = "On the map",
	PINS_DESC = "Click a pin to set a waypoint (the game's marker and arrow); click again to remove it.",
	OPT_DUNGEONS = "Dungeon and raid entrances",
	OPT_PIERS = "Boats, zeppelins and the tram",
	OPT_FLIGHTS = "Flight masters",
	OPT_FLIGHTS_DESC = "The ones not discovered yet appear faded after you talk to a flight master on that continent.",
	OPT_QUESTS = "Quest givers",
	OPT_QUESTS_DESC = "Only quests this character can take now: level, faction, race, class, previous quests and professions.",
	OPT_TURNINS = "Where to turn in completed quests",
	OPT_TURNINS_DESC = "Only where the game itself does not mark it already.",
	OPT_PIN_SCALE = "Pin size",
	SECTION_COORDS = "Coordinates",
	OPT_COORDS_MAP = "On the world map (player and cursor)",
	OPT_COORDS_MINIMAP = "On the minimap",
	WAY_HELP = "Waypoint by coordinates: |cffffd200/way 45.2 33.1|r  ·  remove: |cffffd200/way clear|r",
	SECTION_MAP = "World map",
	OPT_FADE = "Fade the map while moving (opaque under the mouse)",
	OPT_FADE_ALPHA = "Opacity while moving",
	OPT_SCALE = "Map scale",
	RESET_MAP = "Reset position and scale",
	MAP_BY_HUB = "Moving and scaling the map are done by ForeverHub: drag the map, Ctrl+Wheel for the scale.",
	DATA_CREDIT = "Entrance, pier and quest giver locations from MapUtils (D4KiR). For personal use.",
}

if GetLocale() == "ptBR" then
	local pt = {
		HELP = "|cffffd200/fmap|r opções  ·  |cffffd200/fmap way 45,2 33,1|r destino (ou |cffffd200/way|r)  ·  |cffffd200/fmap way clear|r",
		WAY_USAGE = "uso: /way 45,2 33,1 (na sua zona) ou /way <ID do mapa> 45,2 33,1",
		WAY_SET = "destino: %s %.1f, %.1f",
		WAY_INVALID = "não é possível marcar um destino neste mapa.",

		PIN_HINT = "Clique: marcar destino  ·  Clique direito: voltar",
		PIER_HINT = "Clique direito: mapa do destino",
		DUNGEON_ENTRANCE = "Entrada da masmorra",
		RAID_ENTRANCE = "Entrada da raide",
		DUNGEON_RAID_ENTRANCE = "Entrada de masmorra e raide",
		DUNGEON_PATH = "Caminho até a entrada",
		BOAT = "Barco",
		ZEPPELIN = "Zepelim",
		TRAM = "Metrô",
		TO = "Para %s",
		FLIGHT = "Mestre de voo",
		FLIGHT_UNKNOWN = "Mestre de voo (não descoberto)",
		TURN_IN = "Entregar: %s",
		MORE_GIVERS = "+%d outros",

		PLAYER = "Jogador",
		CURSOR = "Cursor",

		DRAG_MAP = "Arraste o mapa pelo título para movê-lo.",

		SECTION_PINS = "No mapa",
		PINS_DESC = "Clique num ícone para marcar o destino (marcador e seta do jogo); clique de novo para tirar.",
		OPT_DUNGEONS = "Entradas de masmorras e raides",
		OPT_PIERS = "Barcos, zepelins e o metrô",
		OPT_FLIGHTS = "Mestres de voo",
		OPT_FLIGHTS_DESC = "Os ainda não descobertos aparecem apagados depois que você fala com um mestre de voo naquele continente.",
		OPT_QUESTS = "NPCs com missões",
		OPT_QUESTS_DESC = "Só missões que este personagem pode pegar agora: nível, facção, raça, classe, missões anteriores e profissões.",
		OPT_TURNINS = "Onde entregar missões concluídas",
		OPT_TURNINS_DESC = "Só onde o próprio jogo ainda não marca.",
		OPT_PIN_SCALE = "Tamanho dos ícones",
		SECTION_COORDS = "Coordenadas",
		OPT_COORDS_MAP = "No mapa-múndi (jogador e cursor)",
		OPT_COORDS_MINIMAP = "No minimapa",
		WAY_HELP = "Destino por coordenadas: |cffffd200/way 45,2 33,1|r  ·  tirar: |cffffd200/way clear|r",
		SECTION_MAP = "Mapa-múndi",
		OPT_FADE = "Mapa transparente enquanto anda (opaco com o mouse em cima)",
		OPT_FADE_ALPHA = "Opacidade enquanto anda",
		OPT_SCALE = "Escala do mapa",
		RESET_MAP = "Restaurar posição e escala",
		MAP_BY_HUB = "Mover e redimensionar o mapa ficam com o ForeverHub: arraste o mapa e use Ctrl+Roda para a escala.",
		DATA_CREDIT = "Locais de entradas, portos e NPCs de missão vindos do MapUtils (D4KiR). Para uso pessoal.",
	}
	for key, value in pairs(pt) do
		L[key] = value
	end
end

ns.L = L
