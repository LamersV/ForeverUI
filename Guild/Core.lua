--[[
	ForeverUI - Guild: our own guild window, in place of the game's Guild & Communities window
	while the guild is what it shows (docs/interfaces/guilda.html).

	Files:
	  Core.lua      this one: the domain, its strings and saved data, the roster (read once per
	                change while the window is open), the guild's chat streams, the member
	                actions, taking the game's window over, the command
	  Window.lua    the window: the message of the day, the pages (Members, Chat, Guild), a
	                member's card and menu
	  Settings.lua  the options page (Social > Guild)

	Why a window of our own: the game's is a communities browser with the guild inside (a list
	of one entry eating a fifth of the width, a page of its own for two dropdowns only the guild
	master uses, truncated columns, four scroll bars with nothing to scroll); dressing it kept
	all of that. Ours is the guild only: who is in it (search, sort, a member's card), the chat
	and what the guild says (message of the day, information, news, who plays what).

	Taking over: the game opens its window (J, the micro button, a link) and selects a club. When
	the club is the guild and the option is on, its window is made invisible at once and hidden
	the next frame (no flicker), and ours opens; opened again while ours is open, ours closes (J
	still toggles). Communities, the finder, the benefits, the guild log and control stay the
	game's: "Game window" in our title bar opens it as it is (dressed by Blizzard/Guild.lua) and
	leaves it alone until it closes.

	Performance: while the window is closed nothing runs (no event is registered). Open, the
	guild's events are listened to, the roster is read at once and asked of the server every
	ROSTER_EVERY seconds (the server answers at most every 10), and read once per burst of
	GUILD_ROSTER_UPDATE (ROSTER_DELAY later) into member tables reused from one read to the next;
	the chat listens only while its page shows.

	Values from the game pass F.Readable* first: a secret one is left out (in an instance the
	chat can be secret: those lines are not shown, as the rest of the addon never keeps them). In
	the chat's lockdown (ns.ChatLocked: an instance, an encounter) the club is not asked at all,
	and "Game window" is refused then and in combat, with the game's own error line: the game's
	window opened from our click would hand the club's secret data on under our taint.
--]]

local _, F = ...
local ns = F:NewDomain("Guild", {defer = "timer"})
ns.L = F.L
local L = ns.L
local T = F.Theme

local type, ipairs, pairs, pcall = type, ipairs, pairs, pcall
local floor = math.floor
local ReadableText, ReadableNumber, Readable = F.ReadableText, F.ReadableNumber, F.Readable

F.AddStrings({
	CMD_GUILD = "your guild's window: members, chat, information; /foui guild game opens the game's",
	GLD_TITLE = "Guild",
	GLD_NO_GUILD = "You are not in a guild.",
	GLD_TAB_ROSTER = "Members",
	GLD_TAB_CHAT = "Chat",
	GLD_TAB_INFO = "Guild",
	GLD_ONLINE_COUNT = "%d / %d online",
	GLD_ONLINE_TIP = "Who is online now, by class",
	GLD_GAME_WINDOW = "Game window",
	GLD_GAME_WINDOW_TIP = "The game's Guild & Communities window: communities, the guild log, guild control, recruitment, benefits and play settings.",
	GLD_MOTD = "Message of the day",
	GLD_MOTD_EMPTY = "No message of the day.",
	GLD_MOTD_COPY = "Click to copy it (links cannot be opened from the game).",
	GLD_MOTD_EDIT = "Edit",
	GLD_MOTD_EDIT_Q = "The guild's message of the day:",
	GLD_COPY_Q = "Copy with Ctrl+C:",
	GLD_SAVE = "Save",
	GLD_FAILED = "The game did not allow it now (in combat or in an instance?).",
	-- members
	GLD_SEARCH = "Name, zone, rank or note",
	GLD_OFFLINE = "Offline",
	GLD_OFFLINE_TIP = "Members who are not playing now, after those who are.",
	GLD_INVITE = "Invite",
	GLD_INVITE_Q = "Invite to the guild (full name, with the surname):",
	GLD_SHOWING = "%d of %d",
	GLD_COL_NAME = "Name",
	GLD_COL_LEVEL = "Lvl",
	GLD_COL_ZONE = "Zone",
	GLD_COL_RANK = "Rank",
	GLD_COL_NOTE = "Note",
	GLD_COL_SEEN = "Seen",
	GLD_NO_MATCH = "No member matches the search.",
	GLD_LOADING = "Reading the roster...",
	GLD_AFK = "away",
	GLD_DND = "busy",
	GLD_YOU = "you",
	GLD_ONLINE = "online",
	GLD_MOBILE = "on the app",
	GLD_AGO_NOW = "< 1 h",
	GLD_AGO_HOURS = "%d h",
	GLD_AGO_DAYS = "%d d",
	GLD_AGO_MONTHS = "%d mo",
	GLD_AGO_YEARS = "%d y",
	GLD_SEEN_AGO = "Last seen %s ago",
	GLD_OFFLINE_ONE = "Offline",
	GLD_LEVEL_CLASS = "Level %d %s",
	GLD_NOTE = "Note",
	GLD_OFFICER_NOTE = "Officer note",
	GLD_NOTE_EMPTY = "No note.",
	GLD_NOTE_EDIT_Q = "Note of %s:",
	GLD_OFFICER_NOTE_EDIT_Q = "Officer note of %s:",
	GLD_WHISPER = "Whisper",
	GLD_PARTY_INVITE = "Invite to group",
	GLD_COPY_NAME = "Copy name",
	GLD_PROMOTE = "Promote",
	GLD_DEMOTE = "Demote",
	GLD_REMOVE = "Remove",
	GLD_REMOVE_Q = "Remove %s from the guild?",
	GLD_CARD_HINT = "Click a member for their card; right-click for the menu.",
	-- chat
	GLD_STREAM_GUILD = "Guild",
	GLD_STREAM_OFFICER = "Officers",
	GLD_CHAT_SAY = "Write to the guild and press Enter",
	GLD_CHAT_SAY_OFFICER = "Write to the officers and press Enter",
	GLD_CHAT_EMPTY = "No messages yet.",
	GLD_CHAT_LOCKED = "The game hides the chat here (instance): it comes back outside.",
	GLD_CHAT_CANT = "Your rank cannot speak in this chat.",
	GLD_ONLINE_NOW = "Online now (%d)",
	-- guild page
	GLD_INFO = "Guild information",
	GLD_INFO_EMPTY = "The guild wrote no information.",
	GLD_ROSTER = "Who plays what",
	GLD_ROSTER_SUMMARY = "%d members  ·  %d online  ·  %d at level %d",
	GLD_CLASS_COUNT = "%d  ·  %d online",
	GLD_NEWS = "News",
	GLD_NEWS_EMPTY = "No news from the guild.",
	-- options
	PAGE_GUILD = "Guild",
	GLD_SET_DESC = "ForeverUI's own guild window, in place of the game's Guild & Communities window while it shows the guild.",
	GLD_SET_ENABLED = "Our guild window",
	GLD_SET_ENABLED_TIP = "J, the micro button and the guild links open ForeverUI's window. Off: the game's window (dressed by the skin, if on). Communities always open in the game's.",
	GLD_SET_SCALE = "Window size",
	GLD_SET_SCALE_TIP = "The whole window, texts and rows included, larger or smaller.",
	GLD_SET_RESET = "Reset the window's place and size",
}, {
	CMD_GUILD = "a janela da sua guilda: membros, chat, informações; /foui guild game abre a do jogo",
	GLD_TITLE = "Guilda",
	GLD_NO_GUILD = "Você não está numa guilda.",
	GLD_TAB_ROSTER = "Membros",
	GLD_TAB_CHAT = "Chat",
	GLD_TAB_INFO = "Guilda",
	GLD_ONLINE_COUNT = "%d / %d online",
	GLD_ONLINE_TIP = "Quem está online agora, por classe",
	GLD_GAME_WINDOW = "Janela do jogo",
	GLD_GAME_WINDOW_TIP = "A janela Guilda e Comunidades do jogo: comunidades, registro da guilda, controle da guilda, recrutamento, benefícios e preferências de jogo.",
	GLD_MOTD = "Mensagem do dia",
	GLD_MOTD_EMPTY = "Sem mensagem do dia.",
	GLD_MOTD_COPY = "Clique para copiar (o jogo não abre links).",
	GLD_MOTD_EDIT = "Editar",
	GLD_MOTD_EDIT_Q = "A mensagem do dia da guilda:",
	GLD_COPY_Q = "Copie com Ctrl+C:",
	GLD_SAVE = "Salvar",
	GLD_FAILED = "O jogo não deixou agora (em combate ou numa instância?).",
	GLD_SEARCH = "Nome, zona, posto ou nota",
	GLD_OFFLINE = "Desconectados",
	GLD_OFFLINE_TIP = "Quem não está jogando agora, depois de quem está.",
	GLD_INVITE = "Convidar",
	GLD_INVITE_Q = "Convidar para a guilda (nome completo, com o sobrenome):",
	GLD_SHOWING = "%d de %d",
	GLD_COL_NAME = "Nome",
	GLD_COL_LEVEL = "Nv",
	GLD_COL_ZONE = "Zona",
	GLD_COL_RANK = "Posto",
	GLD_COL_NOTE = "Nota",
	GLD_COL_SEEN = "Visto",
	GLD_NO_MATCH = "Nenhum membro com essa busca.",
	GLD_LOADING = "Lendo a lista de membros...",
	GLD_AFK = "ausente",
	GLD_DND = "ocupado",
	GLD_YOU = "você",
	GLD_ONLINE = "online",
	GLD_MOBILE = "no app",
	GLD_AGO_NOW = "< 1 h",
	GLD_AGO_HOURS = "%d h",
	GLD_AGO_DAYS = "%d d",
	GLD_AGO_MONTHS = "%d mês",
	GLD_AGO_YEARS = "%d a",
	GLD_SEEN_AGO = "Visto há %s",
	GLD_OFFLINE_ONE = "Desconectado",
	GLD_LEVEL_CLASS = "Nível %d %s",
	GLD_NOTE = "Nota",
	GLD_OFFICER_NOTE = "Nota de oficial",
	GLD_NOTE_EMPTY = "Sem nota.",
	GLD_NOTE_EDIT_Q = "Nota de %s:",
	GLD_OFFICER_NOTE_EDIT_Q = "Nota de oficial de %s:",
	GLD_WHISPER = "Sussurrar",
	GLD_PARTY_INVITE = "Convidar para o grupo",
	GLD_COPY_NAME = "Copiar nome",
	GLD_PROMOTE = "Promover",
	GLD_DEMOTE = "Rebaixar",
	GLD_REMOVE = "Remover",
	GLD_REMOVE_Q = "Remover %s da guilda?",
	GLD_CARD_HINT = "Clique num membro para ver a ficha; botão direito abre o menu.",
	GLD_STREAM_GUILD = "Guilda",
	GLD_STREAM_OFFICER = "Oficiais",
	GLD_CHAT_SAY = "Escreva para a guilda e tecle Enter",
	GLD_CHAT_SAY_OFFICER = "Escreva para os oficiais e tecle Enter",
	GLD_CHAT_EMPTY = "Nenhuma mensagem ainda.",
	GLD_CHAT_LOCKED = "O jogo esconde o chat aqui (instância): ele volta lá fora.",
	GLD_CHAT_CANT = "Seu posto não pode falar neste chat.",
	GLD_ONLINE_NOW = "Online agora (%d)",
	GLD_INFO = "Informações da guilda",
	GLD_INFO_EMPTY = "A guilda não escreveu informações.",
	GLD_ROSTER = "Quem joga o quê",
	GLD_ROSTER_SUMMARY = "%d membros  ·  %d online  ·  %d no nível %d",
	GLD_CLASS_COUNT = "%d  ·  %d online",
	GLD_NEWS = "Notícias",
	GLD_NEWS_EMPTY = "Nenhuma notícia da guilda.",
	PAGE_GUILD = "Guilda",
	GLD_SET_DESC = "A janela de guilda própria do ForeverUI, no lugar da janela Guilda e Comunidades do jogo quando ela mostra a guilda.",
	GLD_SET_ENABLED = "Nossa janela de guilda",
	GLD_SET_ENABLED_TIP = "J, o microbotão e os links de guilda abrem a janela do ForeverUI. Desligado: a janela do jogo (com a skin, se ligada). As comunidades sempre abrem na do jogo.",
	GLD_SET_SCALE = "Tamanho da janela",
	GLD_SET_SCALE_TIP = "A janela inteira, com textos e linhas, maior ou menor.",
	GLD_SET_RESET = "Voltar a janela ao lugar e tamanho iniciais",
})

-- our painted icon (the window's medallion, the options page)
ns.icon = "Media/Micro/micro_guild"

local ROSTER_EVERY = 15 -- seconds between two roster requests while the window is open
local ROSTER_DELAY = 0.2 -- a burst of roster events read once, this long after the last


--[[ Saved data ]]--

ns.defaults = {
	enabled = true, -- our window in place of the game's for the guild
	tab = "roster", -- the last page: roster, chat or info
	offline = false, -- the roster shows the offline members too
	sort = "rank", -- the roster's column: name, level, zone, rank, note, seen
	desc = false,
	stream = "guild", -- the chat's stream: guild or officer
	scale = 1,
	positions = {},
}

ns:OnLoad(function()
	local saved = F.saved
	saved.guild = F.MergeDefaults(type(saved.guild) == "table" and saved.guild or {}, ns.defaults)
	ns.db = saved.guild
	ns:Fire("Loaded")
end)

F.Settings:On("Reset", function()
	if ns.db then F.MergeDefaults(ns.db, ns.defaults) end
end)


--[[ Small helpers ]]--

-- r, g, b of a class file name ("MAGE"): the game's class colours (data, as T.reaction), grey
-- when unknown
function ns.ClassColor(class)
	local color = type(class) == "string" and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
	if color then return color.r, color.g, color.b end
	local r, g, b = T.RGBA("textMuted")
	return r, g, b
end

-- the class's name in the client's language ("Mago")
function ns.ClassName(class)
	local names = LOCALIZED_CLASS_NAMES_MALE
	return type(class) == "string" and names and names[class] or class or ""
end

-- "3 d", "5 h"... from a number of hours ("" when unknown)
function ns.Ago(hours)
	if type(hours) ~= "number" then return "" end
	if hours < 1 then return L.GLD_AGO_NOW end
	if hours < 24 then return L.GLD_AGO_HOURS:format(hours) end
	local days = floor(hours / 24)
	if days < 30 then return L.GLD_AGO_DAYS:format(days) end
	local months = floor(days / 30)
	if months < 12 then return L.GLD_AGO_MONTHS:format(months) end
	return L.GLD_AGO_YEARS:format(floor(months / 12))
end

-- the name without the realm (the game's own rule for guild names)
local function Short(name)
	if Ambiguate then
		local ok, short = pcall(Ambiguate, name, "guild")
		if ok and type(short) == "string" and not F.IsSecret(short) then return short end
	end
	return name
end

-- the hours since an offline member was last seen (GetGuildRosterLastOnline), or nil when the
-- client does not tell
local function Away(index)
	if not GetGuildRosterLastOnline then return nil end
	local years, months, days, hours = GetGuildRosterLastOnline(index)
	years, months = ReadableNumber(years) or 0, ReadableNumber(months) or 0
	days, hours = ReadableNumber(days) or 0, ReadableNumber(hours) or 0
	return ((years * 12 + months) * 30 + days) * 24 + hours
end


--[[ The roster ]]--

-- Roster.list: the members (tables reused from one read to the next):
--   index (in the game's roster), name (full), short, rank, rankIndex (0 = guild master), level,
--   zone, note, officerNote, online, mobile, status ("afk" / "dnd" / nil), class (file name),
--   guid, away (hours since seen; 0 online; nil unknown), self, fold (the search text, built
--   when needed)
-- Roster.classes[class] = {total, online}; Roster.total, Roster.online, Roster.maxLevel (members
-- at the level cap); Roster.version grows with each read.
local Roster = {list = {}, classes = {}, total = 0, online = 0, maxLevel = 0, version = 0, read = false}
ns.Roster = Roster

local function StatusOf(status)
	status = Readable(status)
	if status == 1 or status == "<AFK>" then return "afk" end
	if status == 2 or status == "<DND>" then return "dnd" end
end

function Roster:Read()
	local count, online, cap = 0, 0, 0
	local list, classes = self.list, self.classes
	for _, entry in pairs(classes) do entry[1], entry[2] = 0, 0 end
	local top = GetMaxPlayerLevel and ReadableNumber(GetMaxPlayerLevel()) or 0
	local me = ReadableText(UnitGUID("player"))
	local total = IsInGuild() and ReadableNumber((GetNumGuildMembers())) or 0
	for i = 1, total do
		local name, rank, rankIndex, level, _, zone, note, officerNote, isOnline, status, class, _, _, isMobile, _, _, guid = GetGuildRosterInfo(i)
		name = ReadableText(name)
		if name then
			count = count + 1
			local m = list[count]
			if not m then
				m = {}
				list[count] = m
			end
			m.index, m.name, m.short = i, name, Short(name)
			m.rank, m.rankIndex = ReadableText(rank) or "", ReadableNumber(rankIndex) or 99
			m.level = ReadableNumber(level) or 0
			m.zone, m.note, m.officerNote = ReadableText(zone) or "", ReadableText(note) or "", ReadableText(officerNote) or ""
			m.online, m.mobile = Readable(isOnline) == true, Readable(isMobile) == true
			m.status = m.online and StatusOf(status) or nil
			m.class, m.guid = ReadableText(class), ReadableText(guid)
			m.away = m.online and 0 or Away(i)
			-- (by the GUID: the client's UnitName has no surname)
			m.self = me ~= nil and m.guid == me
			m.fold = nil
			if m.online then online = online + 1 end
			if top > 0 and m.level >= top then cap = cap + 1 end
			if m.class then
				local entry = classes[m.class]
				if not entry then
					entry = {0, 0}
					classes[m.class] = entry
				end
				entry[1] = entry[1] + 1
				if m.online then entry[2] = entry[2] + 1 end
			end
		end
	end
	for i = #list, count + 1, -1 do list[i] = nil end
	self.total, self.online, self.maxLevel, self.top = count, online, cap, top
	self.version = self.version + 1
	self.read = true
	ns:Fire("Roster")
end

-- the folded text a search looks in
function ns.SearchText(m)
	if not m.fold then m.fold = F.Fold(m.short .. " " .. m.zone .. " " .. m.rank .. " " .. m.note .. " " .. ns.ClassName(m.class)) end
	return m.fold
end

-- the member whose name is name (after a read), or nil
function ns.Member(name)
	for _, m in ipairs(Roster.list) do
		if m.name == name then return m end
	end
end

local open = false -- the window is open (Window.lua tells: ns.SetOpen)
local ticker

local function ReadSoon()
	ns:Defer("roster", function() F.Call(Roster.Read, Roster) end, ROSTER_DELAY)
end

local function Ask()
	if IsInGuild() and C_GuildInfo and C_GuildInfo.GuildRoster then C_GuildInfo.GuildRoster() end
end

local function OnGuild()
	if IsInGuild() then ReadSoon() else ns:Fire("LeftGuild") end
end

-- the guild's events, listened to only while the window is open
local EVENTS = {
	GUILD_ROSTER_UPDATE = ReadSoon,
	PLAYER_GUILD_UPDATE = OnGuild,
	GUILD_MOTD = function() ns:Fire("Motd") end,
	GUILD_NEWS_UPDATE = function() ns:Fire("News") end,
}

-- The window opened or closed: the events listened to only while open; on opening the roster is
-- read at once (closed, nothing kept it up to date) and asked now and every ROSTER_EVERY s.
function ns.SetOpen(value)
	if ticker then
		ticker:Cancel()
		ticker = nil
	end
	if open ~= value then
		open = value
		local fn = value and ns.RegisterEvent or ns.UnregisterEvent
		for event, func in pairs(EVENTS) do fn(ns, event, func) end
	end
	if not value then return end
	Ask()
	F.Call(Roster.Read, Roster)
	ticker = C_Timer.NewTicker(ROSTER_EVERY, Ask)
end


--[[ What the player may do ]]--

local function Can(func)
	return type(func) == "function" and func() and true or false
end

local function MyRank()
	local _, _, index = GetGuildInfo("player")
	return ReadableNumber(index) or 99
end

-- {whisper, party, promote, demote, remove, note, officerNote, viewOfficer} for a member
function ns.Rights(m)
	local mine = MyRank()
	local ranks = GuildControlGetNumRanks and ReadableNumber(GuildControlGetNumRanks()) or 0
	local rights = {}
	rights.whisper = m.online and not m.self
	rights.party = m.online and not m.self and not m.mobile
	rights.promote = not m.self and Can(CanGuildPromote) and m.rankIndex > mine + 1
	rights.demote = not m.self and Can(CanGuildDemote) and m.rankIndex > mine and m.rankIndex < ranks - 1
	rights.remove = not m.self and Can(CanGuildRemove) and m.rankIndex > mine
	rights.note = m.self or Can(CanEditPublicNote)
	rights.viewOfficer = C_GuildInfo and Can(C_GuildInfo.CanViewOfficerNote)
	rights.officerNote = rights.viewOfficer and Can(C_GuildInfo.CanEditOfficerNote)
	return rights
end

function ns.CanInvite()
	return Can(CanGuildInvite)
end

function ns.CanEditMotd()
	return Can(CanEditMOTD)
end

function ns.CanEditInfo()
	return Can(CanEditGuildInfo)
end

-- a call of the game's that may be refused (restricted in combat or in an instance): false and a
-- line in the chat when it was
local function Try(func, ...)
	if type(func) ~= "function" then return false end
	local ok = pcall(func, ...)
	if not ok then F:Print(L.GLD_FAILED) end
	return ok
end
ns.Try = Try

function ns.Whisper(m)
	if ChatFrameUtil and ChatFrameUtil.SendTell then ChatFrameUtil.SendTell(m.name) end
end

function ns.PartyInvite(m)
	if C_PartyInfo and C_PartyInfo.InviteUnit then Try(C_PartyInfo.InviteUnit, m.name) end
end

function ns.Promote(m)
	if Try(C_GuildInfo.Promote, m.name) then Ask() end
end

function ns.Demote(m)
	if Try(C_GuildInfo.Demote, m.name) then Ask() end
end

function ns.Remove(m)
	F.UI.Confirm({text = L.GLD_REMOVE_Q:format(m.short), accept = L.GLD_REMOVE, danger = true,
		onAccept = function()
			if Try(C_GuildInfo.Uninvite, m.name) then Ask() end
		end})
end

-- a note edited in our dialog (C_GuildInfo.SetNote, by the member's GUID)
function ns.EditNote(m, public)
	local question = public and L.GLD_NOTE_EDIT_Q or L.GLD_OFFICER_NOTE_EDIT_Q
	F.UI.Confirm({text = question:format(m.short), input = true, maxLetters = 31,
		value = public and m.note or m.officerNote, accept = L.GLD_SAVE,
		onAccept = function(text)
			if m.guid and Try(C_GuildInfo.SetNote, m.guid, text or "", public) then Ask() end
		end})
end

function ns.CopyText(text)
	F.UI.Confirm({text = L.GLD_COPY_Q, input = true, value = text, select = true, maxLetters = 0,
		accept = OKAY, cancel = false})
end

function ns.InviteToGuild()
	F.UI.Confirm({text = L.GLD_INVITE_Q, input = true, maxLetters = 48, accept = L.GLD_INVITE,
		onAccept = function(text)
			text = (text or ""):match("^%s*(.-)%s*$")
			if text ~= "" then Try(C_GuildInfo.Invite, text) end
		end})
end

function ns.EditMotd()
	F.UI.Confirm({text = L.GLD_MOTD_EDIT_Q, input = true, maxLetters = 128, value = ns.Motd(),
		accept = L.GLD_SAVE,
		onAccept = function(text) Try(C_GuildInfo.SetMOTD, text or "") end})
end

-- the guild's name, your rank's name
function ns.GuildName()
	local name, rank = GetGuildInfo("player")
	return ReadableText(name) or L.GLD_TITLE, ReadableText(rank) or ""
end

function ns.Motd()
	local ok, motd = pcall(C_GuildInfo.GetMOTD)
	return ok and ReadableText(motd) or ""
end

function ns.InfoText()
	local ok, text = pcall(C_GuildInfo.GetInfoText)
	return ok and ReadableText(text) or ""
end

-- the first link in a text (the message of the day's Discord, a site), or nil
function ns.FindLink(text)
	if type(text) ~= "string" then return nil end
	return text:match("https?://%S+") or text:match("discord%.gg/%S+") or text:match("www%.%S+")
end


--[[ News ]]--

-- {icon?, text, when} of each news (newest first), at most limit
function ns.News(limit)
	local items = {}
	local count = GetNumGuildNews and ReadableNumber(GetNumGuildNews()) or 0
	for i = 1, count do
		local info = C_GuildInfo.GetGuildNewsInfo and C_GuildInfo.GetGuildNewsInfo(i)
		if type(info) == "table" and not Readable(info.isHeader) then
			local who, what = ReadableText(info.whoText) or "", ReadableText(info.whatText) or ""
			local kind = ReadableNumber(info.newsType)
			local pattern = kind and _G["GUILD_NEWS_FORMAT" .. kind]
			local text
			if type(pattern) == "string" then
				local ok, made = pcall(string.format, pattern, who, what)
				text = ok and made or nil
			end
			text = text or (what ~= "" and (who .. ": " .. what) or who)
			local day, month = ReadableNumber(info.day), ReadableNumber(info.month)
			items[#items + 1] = {text = text, when = day and month and ("%d/%d"):format(day + 1, month + 1) or ""}
			if limit and #items >= limit then break end
		end
	end
	return items
end

function ns.AskNews()
	if QueryGuildNews then pcall(QueryGuildNews) end
end


--[[ Chat: the guild's streams of the club (history and live lines) ]]--

local Chat = {}
ns.Chat = Chat

-- In the chat's lockdown (an instance, an encounter: the game's API security for chat) the club
-- answers in secret values: true then (the chat page asks nothing of the club, Game window is
-- refused).
function ns.ChatLocked()
	local info = C_ChatInfo
	if not (info and info.InChatMessagingLockdown) then return false end
	local ok, locked = pcall(info.InChatMessagingLockdown)
	return ok and Readable(locked) == true
end

-- the guild club's id and the stream ids {guild =, officer =} (a secret one: left out)
function Chat.Streams()
	local club = C_Club and C_Club.GetGuildClubId and C_Club.GetGuildClubId()
	if F.IsSecret(club) or not club then return nil end
	local ok, streams = pcall(C_Club.GetStreams, club)
	local ids = {}
	if ok and not F.IsSecret(streams) and type(streams) == "table" then
		local kinds = Enum.ClubStreamType or {}
		for _, stream in ipairs(streams) do
			local kind = not F.IsSecret(stream) and type(stream) == "table" and Readable(stream.streamType)
			if kind and kind == kinds.Guild then
				ids.guild = Readable(stream.streamId)
			elseif kind and kind == kinds.Officer then
				ids.officer = Readable(stream.streamId)
			end
		end
	end
	return club, ids
end

-- The newest lines of a stream (oldest first), or nil when the history is still coming (asked
-- then: CLUB_MESSAGE_HISTORY_RECEIVED follows). count at most.
function Chat.History(club, stream, count)
	local ok, ranges = pcall(C_Club.GetMessageRanges, club, stream)
	if not ok or type(ranges) ~= "table" or F.IsSecret(ranges) then return {} end
	local range = ranges[#ranges]
	if not range then
		pcall(C_Club.RequestMoreMessagesBefore, club, stream, nil, count)
		return nil
	end
	local newest = range.newestMessageId
	local got, messages = pcall(C_Club.GetMessagesBefore, club, stream, newest, count)
	if not got or type(messages) ~= "table" then return {} end
	return messages
end

function Chat.Message(club, stream, id)
	local ok, message = pcall(C_Club.GetMessageInfo, club, stream, id)
	return ok and type(message) == "table" and message or nil
end

-- one line of text for a message: "12:34 Name: text" (the name a player link in its class
-- colour), or nil (destroyed, or secret: left out)
function Chat.Line(message)
	if Readable(message.destroyed) then return nil end
	local content = ReadableText(message.content)
	local author = type(message.author) == "table" and message.author or {}
	local name = ReadableText(author.name)
	if not content or not name then return nil end
	local class
	local classID = ReadableNumber(author.classID)
	if classID and GetClassInfo then class = select(2, GetClassInfo(classID)) end
	local r, g, b = ns.ClassColor(class)
	local stamp = ""
	local id = type(message.messageId) == "table" and message.messageId
	local epoch = id and ReadableNumber(id.epoch)
	if epoch and epoch > 0 then stamp = T.Paint("textMuted", date("%H:%M", floor(epoch / 1000000))) .. " " end
	local shown = Short(name)
	return ("%s|Hplayer:%s|h|cff%02x%02x%02x%s|r|h: %s"):format(stamp, name, floor(r * 255 + 0.5),
		floor(g * 255 + 0.5), floor(b * 255 + 0.5), shown, content)
end

-- sends text to the stream ("guild" / "officer"), the way the chat box does
function Chat.Send(kind, text)
	text = (text or ""):match("^%s*(.-)%s*$")
	if text == "" then return true end
	if kind ~= "officer" and C_GuildInfo and C_GuildInfo.CanSpeakInGuildChat and not C_GuildInfo.CanSpeakInGuildChat() then
		return false, L.GLD_CHAT_CANT
	end
	local send = C_ChatInfo and C_ChatInfo.SendChatMessage
	if type(send) ~= "function" then return false end
	local ok = pcall(send, text, kind == "officer" and "OFFICER" or "GUILD")
	return ok, not ok and L.GLD_FAILED or nil
end


--[[ Taking the game's window over ]]--

local passthrough = false -- the game's window was asked for (Game window): left alone
local pending = false

-- (ids may be secret in the chat's lockdown: compared only when readable)
local function GuildShown(frame)
	local club = C_Club and C_Club.GetGuildClubId and C_Club.GetGuildClubId()
	if F.IsSecret(club) or not club or type(frame.GetSelectedClubId) ~= "function" then return false end
	local ok, selected = pcall(frame.GetSelectedClubId, frame)
	return ok and not F.IsSecret(selected) and selected ~= nil and selected == club
end

local function Take(frame)
	if pending or passthrough or not (ns.db and ns.db.enabled) or not IsInGuild() then return end
	if not frame:IsShown() or not GuildShown(frame) then return end
	pending = true
	local wasOpen = ns.IsShown and ns.IsShown()
	frame:SetAlpha(0) -- (hidden the next frame: the panel manager is busy showing it now)
	C_Timer.After(0, function()
		pending = false
		if frame:IsShown() and HideUIPanel then pcall(HideUIPanel, frame) end
		frame:SetAlpha(1)
		if wasOpen then ns:Close() else ns:Open() end
	end)
end

local function HookGameWindow()
	local frame = _G.CommunitiesFrame
	if not F.IsFrame(frame) then return end
	frame:HookScript("OnShow", function(self) F.Call(Take, self) end)
	frame:HookScript("OnHide", function() passthrough = false end)
	if type(frame.SelectClub) == "function" then
		hooksecurefunc(frame, "SelectClub", function(self) F.Call(Take, self) end)
	end
end

-- A click of ours that would open the game's club window, refused in combat and in the chat's
-- lockdown with the game's own error line: opened from our code then, its OnShow would hand the
-- club's secret data on (C_Club.SetAvatarTexture) under our taint. True when refused.
local function Refused()
	local text
	if InCombatLockdown() then
		text = ERR_NOT_IN_COMBAT
	elseif ns.ChatLocked() then
		text = ERR_CLIENT_LOCKED_OUT
	else
		return false
	end
	text = text or L.GLD_FAILED
	if UIErrorsFrame then
		local r, g, b = T.RGBA("danger")
		UIErrorsFrame:AddMessage(text, r, g, b)
	else
		F:Print(text)
	end
	return true
end

-- The game's window as it is (communities, log, control...), until it closes.
function ns.OpenGameWindow()
	if Refused() then return end
	passthrough = true
	if ns.IsShown and ns.IsShown() then ns:Close() end
	if ToggleGuildFrame then
		ToggleGuildFrame()
	elseif ToggleCommunitiesFrame then
		ToggleCommunitiesFrame()
	end
	local frame = _G.CommunitiesFrame
	if not (F.IsFrame(frame) and frame:IsShown()) then passthrough = false end
end

ns:On("Loaded", function()
	F.SkinKit.WhenLoaded("Blizzard_Communities", HookGameWindow)
end)


--[[ The command ]]--

-- (ns:Open, ns:Close, ns:Toggle and ns.IsShown are the window's: Window.lua)

ns:RegisterCommand("guild", function(rest)
	rest = (rest or ""):lower():match("^%s*(.-)%s*$")
	if rest == "game" or rest == "jogo" then
		ns.OpenGameWindow()
	elseif not IsInGuild() then
		F:Print(L.GLD_NO_GUILD)
	else
		ns:Toggle()
	end
end, function() return L.CMD_GUILD end)
