--[[
	Options of the group finder, declared for the options window (Settings/Registry.lua
	explains the rows; Settings/Panel.lua draws them). The minimap button's options are on the
	General page, with the addon's other minimap buttons (Launcher/Launcher.lua).

	Every other option of the old page is here, with the same saved key and the same effect.
--]]

local _, F = ...
local ns = F.Groups
local L = ns.L

F.AddStrings({
	-- messages
	SET_MESSAGE_LANGUAGE = "Language",
	-- settings
	SET_MESSAGES = "Messages",
	SET_ASK_WHISPER = "\"Ask to join\" whispers the message to the group leader",
	SET_ASK_WHISPER_TIP = "Off: the button only opens a whisper to the leader.",
	SET_ASK_MESSAGE = "\"Ask to join\" message",
	SET_ASK_PLACEHOLDERS = "|cffffd200%class%|r class  ·  |cffffd200%level%|r level  ·  |cffffd200%talents%|r main talent tree  ·  |cffffd200%points%|r talent points (11/5/35)  ·  |cffffd200%role%|r roles chosen in the finder  ·  |cffffd200%name%|r leader",
	SET_INVITE_WHISPER = "\"Invite\" also whispers the message to the player",
	SET_INVITE_WHISPER_TIP = "Only when you lead the group or are alone.",
	SET_INVITE_MESSAGE = "\"Invite\" message",
	SET_INVITE_PLACEHOLDERS = "|cffffd200%dungeon%|r activities of your listing (or ticked in the filters)  ·  |cffffd200%name%|r player",
	SET_PER_CHARACTER = "Messages are saved per character and per language: the boxes show the language chosen above (also at the bottom of the window). Clear a box to go back to the default message. Activity names (%dungeon%) stay in the game's language.",
	SET_SEARCH = "Search",
	SET_ALL_LEVELS = "Show activities of every level",
	SET_ALL_LEVELS_TIP = "Off: only activities whose suggested level range includes yours.",
	SET_LEVEL_RANGES = "Show level ranges in the activity list",
	SET_MARK_GUILD = "Mark and list guild members first",
	SET_MARK_FRIENDS = "Mark and list friends first",
	SET_SORT = "Sort players by",
	SORT_NEWEST = "newest first",
	SORT_OLDEST = "oldest first",
	SORT_LEVELHIGH = "highest level",
	SORT_LEVELLOW = "lowest level",
	SORT_CLASS = "class",
	SET_LOG_SIZE = "Whispers kept in the log",
	SET_INTERFACE = "Interface",
	SET_RESET_WINDOW = "Reset window position and size",
	SET_KEYBIND = "Key to open the window: Options > Keybindings > ForeverUI.",
}, {
	SET_MESSAGE_LANGUAGE = "Idioma",
	SET_MESSAGES = "Mensagens",
	SET_ASK_WHISPER = "\"Pedir para entrar\" sussurra a mensagem ao líder do grupo",
	SET_ASK_WHISPER_TIP = "Desligado: o botão só abre um sussurro para o líder.",
	SET_ASK_MESSAGE = "Mensagem de \"Pedir para entrar\"",
	SET_ASK_PLACEHOLDERS = "|cffffd200%class%|r classe  ·  |cffffd200%level%|r nível  ·  |cffffd200%talents%|r árvore principal  ·  |cffffd200%points%|r pontos (11/5/35)  ·  |cffffd200%role%|r funções escolhidas no localizador  ·  |cffffd200%name%|r líder",
	SET_INVITE_WHISPER = "\"Convidar\" também sussurra a mensagem ao jogador",
	SET_INVITE_WHISPER_TIP = "Só quando você lidera o grupo ou está sozinho.",
	SET_INVITE_MESSAGE = "Mensagem de \"Convidar\"",
	SET_INVITE_PLACEHOLDERS = "|cffffd200%dungeon%|r atividades do seu anúncio (ou marcadas nos filtros)  ·  |cffffd200%name%|r jogador",
	SET_PER_CHARACTER = "As mensagens são salvas por personagem e por idioma: as caixas mostram o idioma escolhido acima (também no rodapé da janela). Apague o texto para voltar à mensagem padrão. Os nomes das atividades (%dungeon%) ficam no idioma do jogo.",
	SET_SEARCH = "Busca",
	SET_ALL_LEVELS = "Mostrar atividades de todos os níveis",
	SET_ALL_LEVELS_TIP = "Desligado: só atividades cuja faixa de nível sugerida inclui o seu.",
	SET_LEVEL_RANGES = "Mostrar a faixa de nível na lista de atividades",
	SET_MARK_GUILD = "Marcar e listar primeiro membros da guilda",
	SET_MARK_FRIENDS = "Marcar e listar primeiro amigos",
	SET_SORT = "Ordenar jogadores por",
	SORT_NEWEST = "mais recentes",
	SORT_OLDEST = "mais antigos",
	SORT_LEVELHIGH = "maior nível",
	SORT_LEVELLOW = "menor nível",
	SORT_CLASS = "classe",
	SET_LOG_SIZE = "Sussurros guardados no registro",
	SET_INTERFACE = "Interface",
	SET_RESET_WINDOW = "Restaurar posição e tamanho da janela",
	SET_KEYBIND = "Tecla para abrir a janela: Opções > Teclas de atalho > ForeverUI.",
})

local S = F.Settings

local function Languages()
	local list = {}
	for _, code in ipairs(ns.Messages.order) do
		list[#list + 1] = {code, ns.Messages.languages[code].name}
	end
	return list
end

local function Sorts()
	local list = {}
	for _, key in ipairs(ns.Data.playerOrders) do
		list[#list + 1] = {key, L["SORT_" .. key:upper()]}
	end
	return list
end

S:AddPage({key = "groups", title = L.PAGE_GROUPS, icon = ns.icon, group = "social", order = 10,
	domain = "groups", db = function() return ns.db end, defaults = ns.defaults.account},
	function(P)
		-- messages, in the language chosen here or at the bottom of the window (per character)
		P:Section(L.SET_MESSAGES)
		P:Choice{label = L.SET_MESSAGE_LANGUAGE, options = Languages,
			get = function() return ns.Data:MessageLanguage() end,
			set = function(code) ns.Data:SetMessageLanguage(code) end}
		local ask = P:Check{"askWhisper", L.SET_ASK_WHISPER, tip = L.SET_ASK_WHISPER_TIP}
		P:Input{label = L.SET_ASK_MESSAGE, parent = ask, width = 560, maxLetters = 255,
			get = function() return ns.Data:AskMessage() end,
			set = function(text) ns.Data:SetMessage("ask", ns.Data:MessageLanguage(), text) end}
		P:Note{L.SET_ASK_PLACEHOLDERS, parent = ask}
		local invite = P:Check{"inviteWhisper", L.SET_INVITE_WHISPER, tip = L.SET_INVITE_WHISPER_TIP}
		P:Input{label = L.SET_INVITE_MESSAGE, parent = invite, width = 560, maxLetters = 255,
			get = function() return ns.Data:InviteMessage() end,
			set = function(text) ns.Data:SetMessage("invite", ns.Data:MessageLanguage(), text) end}
		P:Note{L.SET_INVITE_PLACEHOLDERS, parent = invite}
		P:Note(L.SET_PER_CHARACTER)

		P:Section(L.SET_SEARCH)
		P:Check{"showAllLevels", L.SET_ALL_LEVELS, tip = L.SET_ALL_LEVELS_TIP, apply = function() ns:Fire("LevelsChanged") end}
		P:Check{"showLevelRanges", L.SET_LEVEL_RANGES}
		P:Check{"markGuild", L.SET_MARK_GUILD, apply = function() ns:Fire("SortChanged") end}
		P:Check{"markFriends", L.SET_MARK_FRIENDS, apply = function() ns:Fire("SortChanged") end}
		P:Choice{"playerSort", L.SET_SORT, Sorts, width = 240, apply = function() ns:Fire("SortChanged") end}

		P:Section(L.WHISPERS)
		P:Slider{"whisperLogSize", L.SET_LOG_SIZE, 50, 1000, 50, apply = function() ns.Whispers:Trim() end}
		P:Check{"unreadCounter", L.SET_UNREAD, apply = function() F.Launcher:Refresh() end}

		P:Section(L.SET_INTERFACE)
		P:Button{L.SET_RESET_WINDOW, onClick = function() ns:ResetWindow() end}
		P:Note(L.SET_KEYBIND)
	end)

-- Another language chosen (here or in the window): its messages show.
ns:On("MessageLanguageChanged", function() S:RefreshShown() end)

function ns:OpenSettings()
	F:OpenOptions("groups")
end
