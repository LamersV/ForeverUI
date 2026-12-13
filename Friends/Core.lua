--[[
	ForeverUI - Friends: our own friends window, in place of the game's social window while it
	shows friends, recent allies, friend requests or the ignore list (docs/interfaces/amigos.html).

	Files:
	  Core.lua      this one: the domain, its strings and saved data, the lists (friends of the
	                game and of Battle.net, recent allies, friend requests, ignored players: read
	                once per burst of events while the window is open), the actions, taking the
	                game's window over, the command
	  Window.lua    the window: the Battle.net bar (status, BattleTag, message), the pages
	                (Friends, Recent, Requests, Ignored), a friend's card and menu
	  Settings.lua  the options page (Social > Friends)

	The game's window on Forever is Blizzard_SocialUI (SocialUIFrame), in place of FriendsFrame:
	FriendsFrame.lua's Toggle* functions (O, the micro button, the key bindings, /raidinfo) call
	SocialUIControl when it is enabled. ToggleFriendsFrame() with no tab ends in
	SocialUIControl.Toggle (ToggleUIPanel); a tab asked for goes through ToggleToTab / OpenToTab /
	ToggleToTabAndSideWindow, which show the window first (its tab is chosen in OnShow) and return.

	Taking over: when SocialUIFrame shows and the option is on, it is made invisible at once and,
	the next frame, what was asked is known (our hooks on SocialUIControl run after the window
	showed): a tab of ours (friends, recent allies, requests, the ignore list) or nothing (O):
	the game's window is hidden and ours opens on that page (opened again while ours is open on
	that page: ours closes, so O still toggles). The raid tab, quick join, recruit a friend: the
	game's window stays as it is (alpha back). In combat, when the game's window is protected (it
	holds the raid's secure buttons), it is left alone too. This is no interaction with an NPC:
	hiding it closes nothing. "Game window" in our title bar opens it as it is (dressed by
	Blizzard/Social.lua) and leaves it alone until it closes.

	Performance: while the window is closed nothing runs (no event is registered). Open, the
	events of each list are listened to and each list read once per burst (READ_DELAY after the
	last event) into entry tables reused from one read to the next.

	Values from the game pass F.Readable* first.
--]]

local _, F = ...
local ns = F:NewDomain("Friends", {defer = "timer"})
ns.L = F.L
local L = ns.L
local T = F.Theme

local type, ipairs, pairs, pcall, select = type, ipairs, pairs, pcall, select
local floor, max = math.floor, math.max
local ReadableText, ReadableNumber, Readable = F.ReadableText, F.ReadableNumber, F.Readable

F.AddStrings({
	FRN_CMD = "your friends window: friends, recent allies, requests, ignored; /foui friends game opens the game's",
	FRN_TITLE = "Friends",
	FRN_TAB_FRIENDS = "Friends",
	FRN_TAB_RECENT = "Recent allies",
	FRN_TAB_REQUESTS = "Friend requests",
	FRN_TAB_IGNORE = "Ignored",
	FRN_ONLINE_COUNT = "%d / %d online",
	FRN_GAME_WINDOW = "Game window",
	FRN_GAME_WINDOW_TIP = "The game's social window: the raid, quick join, recruit a friend and everything else it has.",
	FRN_FAILED = "The game did not allow it now.",
	FRN_COMBAT = "Not in combat: the game's social window is protected now.",
	-- Battle.net bar
	FRN_BNET_OFF = "Battle.net is unavailable: only your friends of the game are shown.",
	FRN_STATUS_ONLINE = "Available",
	FRN_STATUS_AFK = "Away",
	FRN_STATUS_DND = "Busy",
	FRN_STATUS_HIDDEN = "Appear offline",
	FRN_STATUS_TIP = "Your status on Battle.net, as your friends see it.",
	FRN_MESSAGE = "Battle.net message",
	FRN_MESSAGE_EMPTY = "No message. Click to write one for your Battle.net friends.",
	FRN_MESSAGE_Q = "Your message to your Battle.net friends:",
	FRN_MESSAGE_TIP = "Click to change it.",
	FRN_BATTLETAG_TIP = "Your BattleTag: click to copy it.",
	FRN_EDIT = "Edit",
	FRN_SAVE = "Save",
	FRN_COPY_Q = "Copy with Ctrl+C:",
	-- friends
	FRN_SEARCH = "Name, BattleTag, zone or note",
	FRN_OFFLINE = "Offline",
	FRN_OFFLINE_TIP = "Friends who are not playing now, after those who are.",
	FRN_ADD = "Add friend",
	FRN_ADD_Q = "Add a friend: a character's full name (with the surname) or a BattleTag (Name#1234).",
	FRN_ADD_DONE = "Request sent to %s.",
	FRN_SHOWING = "%d of %d",
	FRN_HEAD_ONLINE = "Online (%d)",
	FRN_HEAD_OFFLINE = "Offline (%d)",
	FRN_NO_FRIENDS = "No friends yet: \"Add friend\" sends a request.",
	FRN_NO_MATCH = "Nobody matches the search.",
	FRN_NONE_ONLINE = "None of your friends is online.",
	FRN_AFK = "away",
	FRN_DND = "busy",
	FRN_ONLINE = "online",
	FRN_OFFLINE_ONE = "Offline",
	FRN_SEEN_AGO = "Seen %s ago",
	FRN_AGO_NOW = "< 1 h",
	FRN_AGO_HOURS = "%d h",
	FRN_AGO_DAYS = "%d d",
	FRN_AGO_MONTHS = "%d mo",
	FRN_AGO_YEARS = "%d y",
	FRN_LEVEL_CLASS = "Level %d %s",
	FRN_BNET_FRIEND = "Battle.net friend",
	FRN_GAME_FRIEND = "Friend in the game",
	FRN_NOTE = "Note",
	FRN_NOTE_EMPTY = "No note.",
	FRN_NOTE_Q = "Note about %s:",
	FRN_BROADCAST = "Their message",
	FRN_WHISPER = "Whisper",
	FRN_PARTY_INVITE = "Invite to group",
	FRN_COPY_NAME = "Copy name",
	FRN_COPY_TAG = "Copy BattleTag",
	FRN_REMOVE = "Remove",
	FRN_REMOVE_Q = "Remove %s from your friends?",
	FRN_CARD_HINT = "Click for the card; right-click for the menu.",
	-- recent allies
	FRN_RECENT_SEARCH = "Name, zone, note or what you did together",
	FRN_RECENT_OFF = "Recent allies are not available in this client.",
	FRN_RECENT_EMPTY = "Nobody yet: players you group or play with appear here.",
	FRN_RECENT_LOADING = "Asking the server...",
	FRN_ADD_FRIEND = "Add as friend",
	FRN_PIN = "Pin",
	FRN_UNPIN = "Unpin",
	FRN_PINNED = "pinned",
	FRN_TOGETHER = "Together",
	-- requests
	FRN_REQUESTS_OFF = "Friend requests come through Battle.net, which is unavailable now.",
	FRN_REQUESTS_EMPTY = "No friend requests.",
	FRN_ACCEPT = "Accept",
	FRN_DECLINE = "Decline",
	FRN_SENT_AGO = "%s ago",
	-- ignored
	FRN_IGNORE_ADD = "Ignore a player",
	FRN_IGNORE_Q = "Ignore a player (full name, with the surname):",
	FRN_HEAD_IGNORED = "Ignored players (%d)",
	FRN_HEAD_BLOCKED = "Blocked on Battle.net (%d)",
	FRN_IGNORE_EMPTY = "Nobody is ignored.",
	FRN_UNIGNORE = "Stop ignoring",
	FRN_UNBLOCK = "Unblock",
	-- options
	FRN_PAGE = "Friends",
	FRN_SET_DESC = "ForeverUI's own friends window, in place of the game's social window for friends, recent allies, friend requests and the ignore list.",
	FRN_SET_ENABLED = "Our friends window",
	FRN_SET_ENABLED_TIP = "O, the micro button and the friends' key bindings open ForeverUI's window. Off: the game's social window (dressed by the skin, if on). The raid tab always opens in the game's.",
	FRN_SET_SCALE = "Window size",
	FRN_SET_SCALE_TIP = "The whole window, texts and rows included, larger or smaller.",
	FRN_SET_RESET = "Reset the window's place and size",
}, {
	FRN_CMD = "a sua janela de amigos: amigos, aliados recentes, pedidos, ignorados; /foui friends game abre a do jogo",
	FRN_TITLE = "Amigos",
	FRN_TAB_FRIENDS = "Amigos",
	FRN_TAB_RECENT = "Aliados recentes",
	FRN_TAB_REQUESTS = "Pedidos de amizade",
	FRN_TAB_IGNORE = "Ignorados",
	FRN_ONLINE_COUNT = "%d / %d online",
	FRN_GAME_WINDOW = "Janela do jogo",
	FRN_GAME_WINDOW_TIP = "A janela social do jogo: a raide, o entrar rápido, o recrute um amigo e o resto que ela tem.",
	FRN_FAILED = "O jogo não deixou agora.",
	FRN_COMBAT = "Em combate não: a janela social do jogo está protegida agora.",
	FRN_BNET_OFF = "O Battle.net está indisponível: só aparecem os seus amigos do jogo.",
	FRN_STATUS_ONLINE = "Disponível",
	FRN_STATUS_AFK = "Ausente",
	FRN_STATUS_DND = "Ocupado",
	FRN_STATUS_HIDDEN = "Aparecer offline",
	FRN_STATUS_TIP = "O seu status no Battle.net, como os seus amigos veem.",
	FRN_MESSAGE = "Mensagem do Battle.net",
	FRN_MESSAGE_EMPTY = "Sem mensagem. Clique para escrever uma para os seus amigos do Battle.net.",
	FRN_MESSAGE_Q = "A sua mensagem para os amigos do Battle.net:",
	FRN_MESSAGE_TIP = "Clique para mudar.",
	FRN_BATTLETAG_TIP = "O seu BattleTag: clique para copiar.",
	FRN_EDIT = "Editar",
	FRN_SAVE = "Salvar",
	FRN_COPY_Q = "Copie com Ctrl+C:",
	FRN_SEARCH = "Nome, BattleTag, zona ou nota",
	FRN_OFFLINE = "Desconectados",
	FRN_OFFLINE_TIP = "Os amigos que não estão jogando agora, depois de quem está.",
	FRN_ADD = "Adicionar amigo",
	FRN_ADD_Q = "Adicionar um amigo: o nome completo do personagem (com o sobrenome) ou um BattleTag (Nome#1234).",
	FRN_ADD_DONE = "Pedido enviado para %s.",
	FRN_SHOWING = "%d de %d",
	FRN_HEAD_ONLINE = "Online (%d)",
	FRN_HEAD_OFFLINE = "Desconectados (%d)",
	FRN_NO_FRIENDS = "Nenhum amigo ainda: \"Adicionar amigo\" envia um pedido.",
	FRN_NO_MATCH = "Ninguém com essa busca.",
	FRN_NONE_ONLINE = "Nenhum amigo online.",
	FRN_AFK = "ausente",
	FRN_DND = "ocupado",
	FRN_ONLINE = "online",
	FRN_OFFLINE_ONE = "Desconectado",
	FRN_SEEN_AGO = "Visto há %s",
	FRN_AGO_NOW = "< 1 h",
	FRN_AGO_HOURS = "%d h",
	FRN_AGO_DAYS = "%d d",
	FRN_AGO_MONTHS = "%d mês",
	FRN_AGO_YEARS = "%d a",
	FRN_LEVEL_CLASS = "Nível %d %s",
	FRN_BNET_FRIEND = "Amigo do Battle.net",
	FRN_GAME_FRIEND = "Amigo no jogo",
	FRN_NOTE = "Nota",
	FRN_NOTE_EMPTY = "Sem nota.",
	FRN_NOTE_Q = "Nota sobre %s:",
	FRN_BROADCAST = "Mensagem dele",
	FRN_WHISPER = "Sussurrar",
	FRN_PARTY_INVITE = "Convidar para o grupo",
	FRN_COPY_NAME = "Copiar nome",
	FRN_COPY_TAG = "Copiar BattleTag",
	FRN_REMOVE = "Remover",
	FRN_REMOVE_Q = "Remover %s dos seus amigos?",
	FRN_CARD_HINT = "Clique para ver a ficha; botão direito abre o menu.",
	FRN_RECENT_SEARCH = "Nome, zona, nota ou o que fizeram juntos",
	FRN_RECENT_OFF = "Os aliados recentes não existem neste cliente.",
	FRN_RECENT_EMPTY = "Ninguém ainda: quem joga em grupo com você aparece aqui.",
	FRN_RECENT_LOADING = "Perguntando ao servidor...",
	FRN_ADD_FRIEND = "Adicionar como amigo",
	FRN_PIN = "Fixar",
	FRN_UNPIN = "Soltar",
	FRN_PINNED = "fixado",
	FRN_TOGETHER = "Juntos",
	FRN_REQUESTS_OFF = "Os pedidos de amizade vêm pelo Battle.net, que está indisponível agora.",
	FRN_REQUESTS_EMPTY = "Nenhum pedido de amizade.",
	FRN_ACCEPT = "Aceitar",
	FRN_DECLINE = "Recusar",
	FRN_SENT_AGO = "há %s",
	FRN_IGNORE_ADD = "Ignorar um jogador",
	FRN_IGNORE_Q = "Ignorar um jogador (nome completo, com o sobrenome):",
	FRN_HEAD_IGNORED = "Jogadores ignorados (%d)",
	FRN_HEAD_BLOCKED = "Bloqueados no Battle.net (%d)",
	FRN_IGNORE_EMPTY = "Ninguém ignorado.",
	FRN_UNIGNORE = "Deixar de ignorar",
	FRN_UNBLOCK = "Desbloquear",
	FRN_PAGE = "Amigos",
	FRN_SET_DESC = "A janela de amigos própria do ForeverUI, no lugar da janela social do jogo para amigos, aliados recentes, pedidos de amizade e a lista de ignorados.",
	FRN_SET_ENABLED = "Nossa janela de amigos",
	FRN_SET_ENABLED_TIP = "O, o microbotão e as teclas de amigos abrem a janela do ForeverUI. Desligado: a janela social do jogo (com a skin, se ligada). A aba de raide sempre abre na do jogo.",
	FRN_SET_SCALE = "Tamanho da janela",
	FRN_SET_SCALE_TIP = "A janela inteira, com textos e linhas, maior ou menor.",
	FRN_SET_RESET = "Voltar a janela ao lugar e tamanho iniciais",
})

-- our painted icon (the window's medallion, the options page): the social window's emblem
ns.icon = "Media/Tabs/social_window"

local READ_DELAY = 0.2 -- a burst of a list's events read once, this long after the last


--[[ Saved data ]]--

ns.defaults = {
	enabled = true, -- our window in place of the game's for friends, recent allies, requests, ignored
	tab = "friends", -- the last page: friends, recent, requests or ignore
	offline = true, -- the friends list shows the offline friends too
	scale = 1,
	positions = {},
}

ns:OnLoad(function()
	local saved = F.saved
	saved.friends = F.MergeDefaults(type(saved.friends) == "table" and saved.friends or {}, ns.defaults)
	ns.db = saved.friends
	ns:Fire("Loaded")
end)

F.Settings:On("Reset", function()
	if ns.db then F.MergeDefaults(ns.db, ns.defaults) end
end)


--[[ Small helpers ]]--

local ACCENTS = {
	["á"] = "a", ["â"] = "a", ["ã"] = "a", ["à"] = "a", ["é"] = "e", ["ê"] = "e", ["í"] = "i",
	["ó"] = "o", ["ô"] = "o", ["õ"] = "o", ["ú"] = "u", ["ç"] = "c",
	["Á"] = "a", ["Â"] = "a", ["Ã"] = "a", ["É"] = "e", ["Ê"] = "e", ["Í"] = "i", ["Ó"] = "o",
	["Ô"] = "o", ["Õ"] = "o", ["Ú"] = "u", ["Ç"] = "c",
}

-- a text lower case and without accents (the searches; the same fold as Guild/Core.lua's)
function ns.Fold(text)
	if type(text) ~= "string" then return "" end
	return (text:gsub("[\192-\223][\128-\191]", ACCENTS):lower())
end

-- r, g, b of a class file name ("MAGE"), grey when unknown
function ns.ClassColor(class)
	local color = type(class) == "string" and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
	if color then return color.r, color.g, color.b end
	local r, g, b = T.RGBA("textMuted")
	return r, g, b
end

function ns.ClassName(class)
	local names = LOCALIZED_CLASS_NAMES_MALE
	return type(class) == "string" and names and names[class] or class or ""
end

-- the class file name of a localized class name ("Maga" -> "MAGE"), or nil
local byLocalName
local function ClassFile(localized)
	if type(localized) ~= "string" then return nil end
	if not byLocalName then
		byLocalName = {}
		for _, names in ipairs({LOCALIZED_CLASS_NAMES_MALE or {}, LOCALIZED_CLASS_NAMES_FEMALE or {}}) do
			for file, name in pairs(names) do byLocalName[name] = file end
		end
	end
	return byLocalName[localized]
end

-- the class file name of a class ID, or nil
local function ClassOfID(classID)
	classID = ReadableNumber(classID)
	if not (classID and GetClassInfo) then return nil end
	return ReadableText((select(2, GetClassInfo(classID))))
end

-- "3 d", "5 h"... from a number of hours ("" when unknown)
function ns.Ago(hours)
	if type(hours) ~= "number" then return "" end
	if hours < 1 then return L.FRN_AGO_NOW end
	if hours < 24 then return L.FRN_AGO_HOURS:format(hours) end
	local days = floor(hours / 24)
	if days < 30 then return L.FRN_AGO_DAYS:format(days) end
	local months = floor(days / 30)
	if months < 12 then return L.FRN_AGO_MONTHS:format(months) end
	return L.FRN_AGO_YEARS:format(floor(months / 12))
end

-- the hours since an epoch time (seconds), or nil
local function HoursSince(stamp)
	stamp = ReadableNumber(stamp)
	if not stamp or stamp <= 0 then return nil end
	return max(0, floor((time() - stamp) / 3600))
end
ns.HoursSince = HoursSince

local function Trim(text)
	return (text or ""):match("^%s*(.-)%s*$")
end

-- a call of the game's that may be refused: false and a line in the chat when it was
local function Try(func, ...)
	if type(func) ~= "function" then return false end
	local ok = pcall(func, ...)
	if not ok then F:Print(L.FRN_FAILED) end
	return ok
end
ns.Try = Try

-- Battle.net is on and connected
function ns.BNetOn()
	return BNFeaturesEnabled and BNConnected and BNFeaturesEnabled() and BNConnected() and true or false
end

-- the legacy (character) friend list is in use (true when the client does not say)
local function LegacyFriends()
	if C_FriendList and C_FriendList.IsLegacyFriendSystemEnabled then
		local ok, on = pcall(C_FriendList.IsLegacyFriendSystemEnabled)
		return ok and on and true or false
	end
	return true
end


--[[ The friends: of the game (C_FriendList) and of Battle.net, one list ]]--

-- Friends.list: the entries (tables reused from one read to the next):
--   key ("w:<name>" / "b:<bnet id>"), bnet, name (what a whisper and a menu need: the
--   character's full name; the Battle.net account name), shown (the line's name), tag (the
--   BattleTag), character, class (file name), level, zone, game (what a Battle.net friend
--   plays when it is not here), note, message (a Battle.net friend's own), online, status
--   ("afk" / "dnd" / nil), away (hours since seen; nil unknown), favorite, here (playing our game:
--   whisper by character and group invites), bnetID, gameID, guid, fold (the search text)
-- Friends.total, Friends.online; Friends.version grows with each read.
local Friends = {list = {}, total = 0, online = 0, version = 0, read = false}
ns.Friends = Friends

local function Entry(list, count)
	local e = list[count]
	if not e then
		e = {}
		list[count] = e
	end
	return e
end

local function ReadGameFriend(e, info)
	local name = ReadableText(info.name)
	if not name then return false end
	e.key, e.bnet, e.name, e.shown, e.tag = "w:" .. name, false, name, name, nil
	e.character = name
	e.online = Readable(info.connected) == true
	e.class = ClassFile(ReadableText(info.className))
	e.level = ReadableNumber(info.level) or 0
	e.zone = e.online and ReadableText(info.area) or ""
	e.game, e.message = nil, nil
	e.note = ReadableText(info.notes) or ""
	e.status = e.online and (Readable(info.afk) == true and "afk" or (Readable(info.dnd) == true and "dnd" or nil)) or nil
	e.away, e.favorite = nil, false
	e.here = e.online
	e.bnetID, e.gameID = nil, nil
	e.guid = ReadableText(info.guid)
	e.fold = nil
	return true
end

-- what a Battle.net friend's game account says when it is not our game: its presence text or
-- its program
local function GameText(game)
	return ReadableText(game.richPresence) or ReadableText(game.clientProgram) or ""
end

local function ReadBNetFriend(e, account)
	local id = ReadableNumber(account.bnetAccountID)
	if not id then return false end
	local game = type(account.gameAccountInfo) == "table" and account.gameAccountInfo or {}
	e.key, e.bnet, e.bnetID = "b:" .. id, true, id
	e.name = ReadableText(account.accountName) or ReadableText(account.battleTag) or "?"
	e.tag = ReadableText(account.battleTag)
	e.online = Readable(game.isOnline) == true
	local wow = ReadableText(game.clientProgram) == BNET_CLIENT_WOW
	local project = ReadableNumber(game.wowProjectID)
	e.here = e.online and wow and (project == nil or project == WOW_PROJECT_ID) and ReadableText(game.characterName) ~= nil
	if e.here then
		-- (shown and searched only: a Battle.net friend is whispered and invited by its accounts)
		e.character = ReadableText(game.characterName)
		e.class = ReadableText(game.classFilename) or ClassFile(ReadableText(game.className)) or ClassOfID(game.classID)
		e.level = ReadableNumber(game.characterLevel) or 0
		e.zone = ReadableText(game.areaName) or ""
		e.game = nil
	else
		e.character, e.class, e.level, e.zone = nil, nil, 0, ""
		e.game = e.online and GameText(game) or nil
	end
	e.shown = e.here and e.character or e.name
	e.note = ReadableText(account.note) or ""
	e.message = ReadableText(account.customMessage)
	if e.online then
		local afk = Readable(account.isAFK) == true or Readable(game.isGameAFK) == true
		local dnd = Readable(account.isDND) == true or Readable(game.isGameBusy) == true
		e.status = afk and "afk" or (dnd and "dnd" or nil)
		e.away = 0
	else
		e.status = nil
		e.away = HoursSince(account.lastOnlineTime)
	end
	e.favorite = Readable(account.isFavorite) == true
	e.gameID = ReadableNumber(game.gameAccountID)
	e.guid = ReadableText(game.playerGuid)
	e.fold = nil
	return true
end

function Friends:Read()
	local list, count, online = self.list, 0, 0
	if C_FriendList and LegacyFriends() then
		local total = ReadableNumber(C_FriendList.GetNumFriends()) or 0
		for i = 1, total do
			local info = C_FriendList.GetFriendInfoByIndex(i)
			if type(info) == "table" then
				local e = Entry(list, count + 1)
				if ReadGameFriend(e, info) then
					count = count + 1
					if e.online then online = online + 1 end
				end
			end
		end
	end
	if BNGetNumFriends and C_BattleNet and ns.BNetOn() then
		local total = ReadableNumber((BNGetNumFriends())) or 0
		for i = 1, total do
			local account = C_BattleNet.GetFriendAccountInfo(i)
			if type(account) == "table" then
				local e = Entry(list, count + 1)
				if ReadBNetFriend(e, account) then
					count = count + 1
					if e.online then online = online + 1 end
				end
			end
		end
	end
	for i = #list, count + 1, -1 do list[i] = nil end
	self.total, self.online = count, online
	self.version = self.version + 1
	self.read = true
	ns:Fire("Friends")
end

-- the folded text a search looks in
function ns.SearchText(e)
	if not e.fold then
		e.fold = ns.Fold(e.shown .. " " .. (e.bnet and e.name or "") .. " " .. (e.tag or "") .. " " .. e.zone .. " "
			.. (e.game or "") .. " " .. e.note .. " " .. ns.ClassName(e.class))
	end
	return e.fold
end

-- the entry whose key is key (after a read), or nil
function ns.Friend(key)
	for _, e in ipairs(Friends.list) do
		if e.key == key then return e end
	end
end


--[[ Recent allies (C_RecentAllies) ]]--

-- Recent.list: {guid, name (full), short, level, class, online, status, zone, note, last (what
-- you did together last), when (hours since), pinned, fold}; Recent.ready: the server answered
local Recent = {list = {}, version = 0, ready = false, asked = false}
ns.Recent = Recent

function ns.RecentOn()
	if not (C_RecentAllies and C_RecentAllies.IsSystemEnabled) then return false end
	local ok, on = pcall(C_RecentAllies.IsSystemEnabled)
	return ok and on and true or false
end

function Recent:Read()
	local list, count = self.list, 0
	self.ready = false
	if ns.RecentOn() then
		local ok, ready = pcall(C_RecentAllies.IsRecentAllyDataReady)
		self.ready = ok and ready and true or false
		-- (asked once per opening: its answer, RECENT_ALLIES_DATA_READY, reads the list again)
		if not self.ready and not self.asked then
			self.asked = true
			pcall(C_RecentAllies.TryRequestRecentAlliesData)
		end
		local got, data = pcall(C_RecentAllies.GetRecentAllies)
		if got and type(data) == "table" then
			for _, ally in ipairs(data) do
				local char = type(ally.characterData) == "table" and ally.characterData or {}
				local state = type(ally.stateData) == "table" and ally.stateData or {}
				local inter = type(ally.interactionData) == "table" and ally.interactionData or {}
				local name = ReadableText(char.fullName) or ReadableText(char.name)
				if name then
					count = count + 1
					local e = Entry(list, count)
					e.guid, e.name, e.short = ReadableText(char.guid), name, ReadableText(char.name) or name
					e.level = ReadableNumber(char.level) or 0
					e.class = ClassOfID(char.classID)
					e.online = Readable(state.isOnline) == true
					e.status = e.online and (Readable(state.isAFK) == true and "afk" or (Readable(state.isDND) == true and "dnd" or nil)) or nil
					e.zone = e.online and ReadableText(state.currentLocation) or ""
					e.pinned = ReadableNumber(state.pinExpirationDate) ~= nil
					e.note = ReadableText(inter.note) or ""
					local first = type(inter.interactions) == "table" and inter.interactions[1]
					e.last = first and ReadableText(first.description) or ""
					e.when = first and HoursSince(first.timestamp) or nil
					e.fold = nil
				end
			end
		end
	end
	for i = #list, count + 1, -1 do list[i] = nil end
	self.version = self.version + 1
	ns:Fire("Recent")
end

function ns.RecentSearchText(e)
	if not e.fold then e.fold = ns.Fold(e.short .. " " .. e.zone .. " " .. e.note .. " " .. e.last .. " " .. ns.ClassName(e.class)) end
	return e.fold
end


--[[ Friend requests (Battle.net) ]]--

-- Requests.list: {id (invite id), name, when (hours since)}
local Requests = {list = {}, version = 0}
ns.Requests = Requests

function Requests:Read()
	local list, count = self.list, 0
	if BNGetNumFriendInvites and C_BattleNet and ns.BNetOn() then
		local total = ReadableNumber((BNGetNumFriendInvites())) or 0
		for i = 1, total do
			local info = C_BattleNet.GetFriendInviteInfo(i)
			local id = type(info) == "table" and ReadableNumber(info.inviteID)
			if id then
				count = count + 1
				local e = Entry(list, count)
				e.id, e.name = id, ReadableText(info.accountName) or "?"
				e.when = HoursSince(info.creationTimestamp)
			end
		end
	end
	for i = #list, count + 1, -1 do list[i] = nil end
	self.version = self.version + 1
	ns:Fire("Requests")
end


--[[ Ignored players and Battle.net blocks ]]--

-- Ignored.players: {name}; Ignored.blocks: {id (bnet account), name}
local Ignored = {players = {}, blocks = {}, version = 0}
ns.Ignored = Ignored

function Ignored:Read()
	local players, blocks, count = self.players, self.blocks, 0
	if C_FriendList and C_FriendList.GetNumIgnores then
		local total = ReadableNumber(C_FriendList.GetNumIgnores()) or 0
		for i = 1, total do
			local name = ReadableText(C_FriendList.GetIgnoreName(i))
			if name then
				count = count + 1
				Entry(players, count).name = name
			end
		end
	end
	for i = #players, count + 1, -1 do players[i] = nil end
	count = 0
	if BNGetNumBlocked and BNGetBlockedInfo then
		local total = ReadableNumber((BNGetNumBlocked())) or 0
		for i = 1, total do
			local id, name = BNGetBlockedInfo(i)
			id = ReadableNumber(id)
			if id then
				count = count + 1
				local e = Entry(blocks, count)
				e.id, e.name = id, ReadableText(name) or "?"
			end
		end
	end
	for i = #blocks, count + 1, -1 do blocks[i] = nil end
	self.version = self.version + 1
	ns:Fire("Ignored")
end


--[[ Your own Battle.net state ]]--

-- {tag, message, status ("online" / "afk" / "dnd" / "hidden")}, or nil without Battle.net
function ns.Self()
	if not (BNGetInfo and ns.BNetOn()) then return nil end
	local _, tag, _, message, afk, busy, _, hidden = BNGetInfo()
	local status = "online"
	if Readable(hidden) == true then
		status = "hidden"
	elseif Readable(afk) == true then
		status = "afk"
	elseif Readable(busy) == true then
		status = "dnd"
	end
	return {tag = ReadableText(tag), message = ReadableText(message) or "", status = status}
end

-- the status chosen in the bar's dropdown (the game's own rule: SocialUIUtil)
function ns.SetStatus(status)
	if not C_BattleNet then return end
	if status == "online" then
		Try(C_BattleNet.SetAFK, false)
		Try(C_BattleNet.SetDND, false)
		Try(C_BattleNet.SetAppearOffline, false)
	elseif status == "afk" then
		Try(C_BattleNet.SetAFK, true)
	elseif status == "dnd" then
		Try(C_BattleNet.SetDND, true)
	elseif status == "hidden" then
		Try(C_BattleNet.SetAppearOffline, true)
	end
end

function ns.EditMessage()
	local me = ns.Self()
	if not me then return end
	F.UI.Confirm({text = L.FRN_MESSAGE_Q, input = true, maxLetters = 127, value = me.message, accept = L.FRN_SAVE,
		onAccept = function(text) Try(C_BattleNet.SetCustomMessage, text or "") end})
end


--[[ Actions (each on a copy of an entry taken when it is chosen: the lists are reused) ]]--

function ns.CopyText(text)
	F.UI.Confirm({text = L.FRN_COPY_Q, input = true, value = text, select = true, maxLetters = 0,
		accept = OKAY, cancel = false})
end

-- the whisper: by character for a friend of the game, by account for a Battle.net friend
function ns.Whisper(e)
	if not ChatFrameUtil then return end
	if e.bnet then
		if ChatFrameUtil.SendBNetTell then ChatFrameUtil.SendBNetTell(e.name) end
	elseif ChatFrameUtil.SendTell then
		ChatFrameUtil.SendTell(e.name)
	end
end

-- can be invited: online in our game (a Battle.net friend through its game account)
function ns.CanInvite(e)
	if e.bnet then return e.here and e.gameID ~= nil end
	return e.online
end

function ns.PartyInvite(e)
	if e.bnet then
		if not e.gameID then return end
		if FriendsListUtil and FriendsListUtil.InviteOrRequestToJoin then
			Try(FriendsListUtil.InviteOrRequestToJoin, e.guid, e.gameID)
		elseif C_BattleNet and C_BattleNet.InviteFriend then
			Try(C_BattleNet.InviteFriend, e.gameID)
		end
	elseif C_PartyInfo and C_PartyInfo.InviteUnit then
		Try(C_PartyInfo.InviteUnit, e.name)
	end
end

local function AskFriends()
	if C_FriendList and C_FriendList.ShowFriends and LegacyFriends() then pcall(C_FriendList.ShowFriends) end
end

function ns.EditNote(e)
	F.UI.Confirm({text = L.FRN_NOTE_Q:format(e.shown), input = true, maxLetters = e.bnet and 127 or 48,
		value = e.note, accept = L.FRN_SAVE,
		onAccept = function(text)
			text = text or ""
			if e.bnet then
				if BNSetFriendNote then Try(BNSetFriendNote, e.bnetID, text) end
			elseif Try(C_FriendList.SetFriendNotes, e.name, text) then
				AskFriends()
			end
		end})
end

function ns.Remove(e)
	F.UI.Confirm({text = L.FRN_REMOVE_Q:format(e.shown), accept = L.FRN_REMOVE, danger = true,
		onAccept = function()
			if e.bnet then
				if BNRemoveFriend then Try(BNRemoveFriend, e.bnetID) end
			else
				Try(C_FriendList.RemoveFriend, e.name)
			end
		end})
end

-- a request sent the way the game's "Add friend" sends it (AddFriendFrame_Accept): a BattleTag
-- (or an e-mail with Real ID) to Battle.net, a name as a friend of this game
local function SendFriendRequest(text)
	text = Trim(text)
	if text == "" then return end
	local tag, realID
	if BNGetInfo then
		local _
		_, tag, _, _, _, _, realID = BNGetInfo()
	end
	local isAccount = (tag and text:find("#", 1, true)) or (realID and text:find("@", 1, true))
	local ok
	if isAccount and ns.BNetOn() and BNSendFriendInvite then
		ok = Try(BNSendFriendInvite, text, "")
	elseif C_BattleNet and C_BattleNet.AreTitleFriendsEnabled and C_BattleNet.AreTitleFriendsEnabled() then
		ok = Try(C_BattleNet.SendTitleFriendInviteByName, text)
	elseif C_FriendList and LegacyFriends() then
		ok = Try(C_FriendList.AddFriend, text)
	end
	if ok then F:Print(L.FRN_ADD_DONE:format(text)) end
end
ns.SendFriendRequest = SendFriendRequest

function ns.AddFriend()
	F.UI.Confirm({text = L.FRN_ADD_Q, input = true, maxLetters = 77, accept = L.FRN_ADD,
		onAccept = SendFriendRequest})
end

-- requests: accept / decline (one click each)
function ns.Accept(id)
	if BNAcceptFriendInvite then Try(BNAcceptFriendInvite, id) end
end

function ns.Decline(id)
	if BNDeclineFriendInvite then Try(BNDeclineFriendInvite, id) end
end

-- recent allies
function ns.EditRecentNote(e)
	if not (e.guid and C_RecentAllies and C_RecentAllies.SetRecentAllyNote) then return end
	F.UI.Confirm({text = L.FRN_NOTE_Q:format(e.short), input = true, maxLetters = 127, value = e.note,
		accept = L.FRN_SAVE,
		onAccept = function(text) Try(C_RecentAllies.SetRecentAllyNote, e.guid, text or "") end})
end

function ns.CanNoteRecent(e)
	if not (e.guid and C_RecentAllies and C_RecentAllies.CanSetRecentAllyNote) then return false end
	local ok, can = pcall(C_RecentAllies.CanSetRecentAllyNote, e.guid)
	return ok and can and true or false
end

function ns.PinRecent(e, pinned)
	if e.guid and C_RecentAllies and C_RecentAllies.SetRecentAllyPinned then
		Try(C_RecentAllies.SetRecentAllyPinned, e.guid, pinned)
	end
end

-- ignored
function ns.AddIgnore()
	F.UI.Confirm({text = L.FRN_IGNORE_Q, input = true, maxLetters = 77, accept = L.FRN_IGNORE_ADD,
		onAccept = function(text)
			text = Trim(text)
			if text ~= "" then Try(C_FriendList.AddIgnore, text) end
		end})
end

function ns.Unignore(name)
	Try(C_FriendList.DelIgnore, name)
end

function ns.Unblock(id)
	if C_BattleNet and C_BattleNet.SetBlocked then Try(C_BattleNet.SetBlocked, id, false) end
end


--[[ Events, only while the window is open ]]--

local open = false

local function ReadSoon(key, list)
	ns:Defer(key, function() F.Call(list.Read, list) end, READ_DELAY)
end

local function OnFriends() ReadSoon("friends", Friends) end
local function OnRequests() ReadSoon("requests", Requests) end
local function OnIgnored() ReadSoon("ignored", Ignored) end
local function OnRecent() ReadSoon("recent", Recent) end
local function OnSelf() ns:Defer("self", function() ns:Fire("Self") end, READ_DELAY) end
local function OnConnection()
	OnFriends()
	OnRequests()
	OnSelf()
end

local EVENTS = {
	FRIENDLIST_UPDATE = OnFriends,
	BN_FRIEND_LIST_SIZE_CHANGED = OnFriends,
	BN_FRIEND_INFO_CHANGED = OnFriends,
	BN_FRIEND_ACCOUNT_ONLINE = OnFriends,
	BN_FRIEND_ACCOUNT_OFFLINE = OnFriends,
	BN_CONNECTED = OnConnection,
	BN_DISCONNECTED = OnConnection,
	BN_INFO_CHANGED = OnSelf,
	BN_CUSTOM_MESSAGE_CHANGED = OnFriends, -- (a friend's message; ours comes with BN_INFO_CHANGED)
	BN_FRIEND_INVITE_ADDED = OnRequests,
	BN_FRIEND_INVITE_REMOVED = OnRequests,
	BN_FRIEND_INVITE_LIST_INITIALIZED = OnRequests,
	IGNORELIST_UPDATE = OnIgnored,
	BN_BLOCK_LIST_UPDATED = OnIgnored,
	RECENT_ALLIES_CACHE_UPDATE = OnRecent,
	RECENT_ALLIES_DATA_READY = OnRecent,
	RECENT_ALLY_DATA_UPDATED = OnRecent,
}

-- the window opened or closed (Window.lua tells): the events listened to only while open, every
-- list read again on opening (closed, nothing was kept up to date)
function ns.SetOpen(value)
	if open == value then return end
	open = value
	local fn = value and ns.RegisterEvent or ns.UnregisterEvent
	for event, func in pairs(EVENTS) do fn(ns, event, func) end
	if not value then return end
	AskFriends()
	Recent.asked = false
	F.Call(Friends.Read, Friends)
	F.Call(Requests.Read, Requests)
	F.Call(Ignored.Read, Ignored)
	F.Call(Recent.Read, Recent)
end


--[[ Taking the game's window over ]]--

local passthrough = false -- the game's window was asked for (Game window, the raid tab): left alone
local pending = false
local requested -- what the last SocialUIControl call asked for: our page, false (a page of the game's), nil (none)

-- a SocialUIControl request -> our page, or false when it is one of the game's (raid...)
local function PageOf(tabType, sideType)
	local tabs, sides = SocialUITabType, SocialUISideWindowType
	if not tabs then return nil end
	if sides and sideType ~= nil then
		if sideType == sides.IgnoreListFrame then return "ignore" end
		return false
	end
	if tabType == tabs.Friends then return "friends" end
	if tabType == tabs.RecentAllies then return "recent" end
	if tabType == tabs.FriendRequests then return "requests" end
	return false
end

-- the game's page of ours, for "Game window"
local function GameTabOf(page)
	local tabs = SocialUITabType
	if not tabs then return nil end
	if page == "recent" then return tabs.RecentAllies end
	if page == "requests" then return tabs.FriendRequests end
	return tabs.Friends
end

local function Take(frame)
	if pending or passthrough or not (ns.db and ns.db.enabled) then return end
	if not frame:IsShown() then return end
	pending = true
	requested = nil -- (the hooks below run after this, when a tab was asked for)
	local wasOpen = ns.IsShown and ns.IsShown()
	local wasPage = ns.db.tab
	frame:SetAlpha(0) -- (hidden the next frame: the panel manager is busy showing it now)
	C_Timer.After(0, function()
		pending = false
		local want = requested
		requested = nil
		if want == false or (InCombatLockdown() and frame:IsProtected()) then
			-- a page of the game's (raid, quick join...), or a protected window in combat: left as it is
			frame:SetAlpha(1)
			if frame:IsShown() then
				passthrough = true
				if wasOpen then ns:Close() end
			end
			return
		end
		if frame:IsShown() and HideUIPanel then pcall(HideUIPanel, frame) end
		frame:SetAlpha(1)
		if wasOpen and (want == nil or want == wasPage) then
			ns:Close()
		else
			ns:Open(want)
		end
	end)
end

local function Note(tabType, sideType)
	if pending then requested = PageOf(tabType, sideType) end
end

local function HookGameWindow()
	local frame = _G.SocialUIFrame
	if not F.IsFrame(frame) then return end
	frame:HookScript("OnShow", function(self) F.Call(Take, self) end)
	frame:HookScript("OnHide", function() passthrough = false end)
	local control = _G.SocialUIControl
	if type(control) == "table" then
		if type(control.ToggleToTab) == "function" then
			hooksecurefunc(control, "ToggleToTab", function(tabType) Note(tabType) end)
		end
		if type(control.OpenToTab) == "function" then
			hooksecurefunc(control, "OpenToTab", function(tabType) Note(tabType) end)
		end
		if type(control.ToggleToTabAndSideWindow) == "function" then
			hooksecurefunc(control, "ToggleToTabAndSideWindow", function(tabType, sideType) Note(tabType, sideType) end)
		end
	end
end

-- The game's window as it is (on the page shown in ours), until it closes.
function ns.OpenGameWindow()
	local frame = _G.SocialUIFrame
	if InCombatLockdown() and F.IsFrame(frame) and frame:IsProtected() then
		F:Print(L.FRN_COMBAT)
		return
	end
	local page = ns.db and ns.db.tab
	passthrough = true
	if ns.IsShown and ns.IsShown() then ns:Close() end
	local control = _G.SocialUIControl
	if type(control) == "table" and control.IsEnabled and control.IsEnabled() then
		if page == "ignore" and SocialUISideWindowType then
			control.ToggleToTabAndSideWindow(SocialUITabType.Friends, SocialUISideWindowType.IgnoreListFrame)
		else
			control.OpenToTab(GameTabOf(page))
		end
	elseif ToggleFriendsFrame then
		ToggleFriendsFrame()
	end
	if not (F.IsFrame(frame) and frame:IsShown()) then passthrough = false end
end

ns:On("Loaded", function()
	F.SkinKit.WhenLoaded("Blizzard_SocialUI", HookGameWindow)
end)


--[[ The command ]]--

-- (ns:Open, ns:Close, ns:Toggle and ns.IsShown are the window's: Window.lua)

ns:RegisterCommand("friends", function(rest)
	rest = (rest or ""):lower():match("^%s*(.-)%s*$")
	if rest == "game" or rest == "jogo" then
		ns.OpenGameWindow()
	else
		ns:Toggle()
	end
end, function() return L.FRN_CMD end)
