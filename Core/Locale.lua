--[[
	ForeverUI - the core's own strings (each part keeps its own table: F.Hub.L, F.Map.L...).
	English is the base; a translation only replaces what it has, so a missing translated
	phrase shows in English instead of breaking.
--]]

local _, F = ...

local L = {
	COMMANDS = "available commands:",
	SETTINGS_COMBAT = "the options window cannot be opened in combat: it opens when the fight ends.",
	LOAD_INCOMPLETE = "some files did not load (an update in the middle of a session?). Restart the game to finish installing it.",

	-- parts, as named in the options and the command list
	PAGE_MAP = "Map",
	PAGE_WORLD_MAP = "World map",
	PAGE_MINIMAP = "Minimap",
	PAGE_GROUPS = "Group finder",
	CMD_MAP = "Map: options, or /foui map way|rares|map|minimap|pins|buttons|frames",
	CMD_GROUPS = "Group finder: open or close; /foui groups config|reset",
	CMD_MIGRATE = "What was brought over from ForeverHub, ForeverMap and ForeverGroups",
	CMD_UI = "Gallery of the interface widgets (design check)",

	-- addon compartment
	COMPARTMENT_HINT = "Left-click: errors  ·  Right-click: options  ·  Shift+click: group finder",

	-- migration from the old addons (Core/Data.lua)
	MIGRATE_DONE = "settings and data of %s brought over.",
	MIGRATE_HEADER = "data brought over from the old addons:",
	MIGRATE_ACCOUNT = "account",
	MIGRATE_CHARACTER = "this character",
	MIGRATE_YES = "|cff40ff40brought over|r (%s)",
	MIGRATE_EMPTY = "|cffaaaaaanothing to bring|r",
	MIGRATE_NO = "|cffff7070not yet|r",
	MIGRATE_BRIDGE = "%s folder: %s",
	MIGRATE_BRIDGE_OK = "present",
	MIGRATE_BRIDGE_MISSING = "missing",
	MIGRATE_FAILED = "could not open the old data of %s (%s).",
	MIGRATE_HINT = "Once every character has logged in once, the !ForeverHub, ForeverMap and ForeverGroups folders can be deleted.",
}

if GetLocale() == "ptBR" then
	local pt = {
		COMMANDS = "comandos disponíveis:",
		SETTINGS_COMBAT = "a janela de opções não abre em combate: ela abre quando a luta acabar.",
		LOAD_INCOMPLETE = "alguns arquivos não carregaram (uma atualização no meio da sessão?). Reinicie o jogo para terminar a instalação.",

		PAGE_MAP = "Mapa",
		PAGE_WORLD_MAP = "Mapa-múndi",
		PAGE_MINIMAP = "Minimapa",
		PAGE_GROUPS = "Procurar grupo",
		CMD_MAP = "Mapa: opções, ou /foui map way|raros|mapa|minimapa|pinos|botoes|quadros",
		CMD_GROUPS = "Procurar grupo: abre ou fecha; /foui groups config|reset",
		CMD_MIGRATE = "O que foi trazido do ForeverHub, ForeverMap e ForeverGroups",
		CMD_UI = "Galeria dos widgets da interface (conferir o visual)",

		COMPARTMENT_HINT = "Clique: erros  ·  Clique direito: opções  ·  Shift+clique: procurar grupo",

		MIGRATE_DONE = "configurações e dados do %s trazidos.",
		MIGRATE_HEADER = "dados trazidos dos addons antigos:",
		MIGRATE_ACCOUNT = "conta",
		MIGRATE_CHARACTER = "este personagem",
		MIGRATE_YES = "|cff40ff40trazido|r (%s)",
		MIGRATE_EMPTY = "|cffaaaaaanada a trazer|r",
		MIGRATE_NO = "|cffff7070ainda não|r",
		MIGRATE_BRIDGE = "pasta %s: %s",
		MIGRATE_BRIDGE_OK = "presente",
		MIGRATE_BRIDGE_MISSING = "ausente",
		MIGRATE_FAILED = "não foi possível abrir os dados antigos do %s (%s).",
		MIGRATE_HINT = "Depois que todos os personagens logarem uma vez, as pastas !ForeverHub, ForeverMap e ForeverGroups podem ser apagadas.",
	}
	for k, v in pairs(pt) do
		L[k] = v
	end
end

F.L = L
