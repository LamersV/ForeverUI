--[[
	ForeverUI - Mailbox: our own mail window, in place of the game's at a mailbox
	(docs/interfaces/correio.html).

	Files:
	  Core.lua      this one: the domain, its strings and saved data, the inbox (read once per
	                burst of MAIL_INBOX_UPDATE while open), the letter actions, "Take all", the
	                recipients (Hub/Mail.lua's), standing in for the game's window, the command
	  Window.lua    the window: title bar, side tabs, the pages' frame, open / close
	  Inbox.lua     the Inbox page: every letter in one list, search, quick filters, the open letter
	  Send.lua      the Send page: recipient, subject, text, attachments, gold / C.O.D.
	  Settings.lua  the options page (Social > Mailbox)

	Standing in for the game's window. The mail session lives as long as MailFrame is shown: its
	OnHide calls CloseMail (and the interaction manager hides it when the player walks away). So
	the game's window is never hidden while ours is open: it is made invisible (alpha 0) and
	deaf (mouse, clicks and wheel off on it and every child that had them; the list of those kept
	here, in a weak table, and given back as it was). Nothing is written on its frames.
	  * MailFrame shows (MAIL_SHOW) and the option is on: made invisible at once, ours opens the
	    next frame (after the game's MailFrame_Show set its first tab).
	  * Escape, walking away, MAIL_CLOSED: the game's window hides (CloseMail) and ours closes.
	  * Ours closed (its X, Escape): the game's window is hidden (HideUIPanel): the session ends.
	  * "Game window" (title bar, /foui mail game): ours closes without ending the session, the
	    game's comes back as it was (dressed by Blizzard/Mail.lua) until it closes; /foui mail
	    brings ours back.

	Attachments are the game's own state (ClickSendMailItemButton, GetSendMailItem...). While
	the Send page shows, SetSendMailShowing(true) tells the client that a right click on an item
	in the bags (the game's item buttons and ours, Blizzard's template: C_Container.UseContainerItem)
	attaches it, as with the game's Send tab; no bag is touched here.

	"Take all" follows the game's OpenAllMail (Blizzard_MailFrame): one click starts it; one
	take at a time, OPEN_DELAY apart and only while no mail command is pending; C.O.D. and GM
	letters skipped; stops when the bags are full (gold is still taken); a chat summary at the
	end (gold by GetMoney before / after, the items taken).

	Performance: closed, nothing runs but two hooks on MailFrame and MAIL_SHOW / MAIL_CLOSED.
	Open, the inbox is read once per burst of MAIL_INBOX_UPDATE (READ_DELAY later) into letter
	tables reused from one read to the next. Values from the game pass F.Readable* first.
--]]

local _, F = ...
local ns = F:NewDomain("Mailbox", {defer = "timer"})
ns.L = F.L
local L = ns.L

local type, ipairs, pairs, pcall, tostring = type, ipairs, pairs, pcall, tostring
local max = math.max
local ReadableText, ReadableNumber, Readable = F.ReadableText, F.ReadableNumber, F.Readable

F.AddStrings({
	MBX_CMD = "your mail window (at a mailbox): every letter in one list, take all, send; /foui mail game opens the game's",
	MBX_TITLE = "Mailbox",
	MBX_TAB_INBOX = "Inbox",
	MBX_TAB_SEND = "Send",
	MBX_GAME_WINDOW = "Game window",
	MBX_GAME_WINDOW_TIP = "The game's mailbox as it is (dressed by the skin, if on). /foui mail brings this one back.",
	MBX_NOT_AT_MAILBOX = "Open a mailbox first.",
	MBX_UNKNOWN = "Unknown",
	MBX_FAILED = "The game did not allow it now.",
	-- inbox
	MBX_SEARCH = "Sender or subject",
	MBX_F_MONEY = "Gold",
	MBX_F_MONEY_TIP = "Only the letters with gold attached.",
	MBX_F_ITEMS = "Items",
	MBX_F_ITEMS_TIP = "Only the letters with items attached.",
	MBX_F_AUCTION = "Auctions",
	MBX_F_AUCTION_TIP = "Only the auction house's letters (sold, won, outbid, expired, cancelled).",
	MBX_F_UNREAD = "Unread",
	MBX_F_UNREAD_TIP = "Only the letters not opened yet.",
	MBX_COUNT = "%d letters",
	MBX_COUNT_ONE = "1 letter",
	MBX_COUNT_MORE = "%d of %d",
	MBX_COUNT_MORE_TIP = "The server keeps %d letters; the mailbox holds %d at a time. The others come in as you take these (or the next time you open it).",
	MBX_EMPTY = "No mail.",
	MBX_NO_MATCH = "No letter matches.",
	MBX_TAKE_ALL = "Take all",
	MBX_TAKE_ALL_TIP = "The gold and the items of every letter, one at a time, as the game's Open All does. C.O.D. letters and the Game Masters' are left to open by hand; it stops when the bags are full. A summary in the chat at the end.",
	MBX_STOP = "Stop",
	MBX_TAKING = "Taking... %d",
	MBX_DAYS = "%d d",
	MBX_HOURS = "%d h",
	MBX_EXPIRES_DELETE = "Deleted in %s",
	MBX_EXPIRES_RETURN = "Returned to the sender in %s",
	MBX_COD = "C.O.D.",
	MBX_ITEMS_N = "%d items",
	MBX_RETURNED = "returned",
	-- the open letter
	MBX_PICK_LETTER = "Click a letter to read it.",
	MBX_TAKE = "Take",
	MBX_TAKE_TIP = "The gold and the items of this letter.",
	MBX_REPLY = "Reply",
	MBX_RETURN = "Return",
	MBX_RETURN_TIP = "Sends the letter back, with what is attached.",
	MBX_DELETE = "Delete",
	MBX_DELETE_Q = "Delete the letter from %s?",
	MBX_DELETE_LOSE_Q = "Delete the letter from %s? What is still attached is lost: %s.",
	MBX_RETURN_Q = "Return the letter to %s? The gold and the items go back with it.",
	MBX_COD_Q = "This letter is C.O.D.: pay %s to %s and take it?",
	MBX_COD_PAY = "Pay",
	MBX_COD_POOR = "Not enough gold for this C.O.D. (%s).",
	MBX_COD_LINE = "C.O.D.: %s to pay",
	MBX_GOLD_LINE = "Gold attached: %s",
	MBX_NO_TEXT = "No text.",
	MBX_ATTACHED = "Attached",
	MBX_ATTACH_TIP = "Click: take it. Shift-click: link it in the chat.",
	MBX_INV_BOUGHT = "Bought: %s",
	MBX_INV_SOLD = "Sold: %s",
	MBX_INV_SELLER = "Seller: %s",
	MBX_INV_BUYER = "Buyer: %s",
	MBX_INV_PAID = "Paid",
	MBX_INV_PRICE = "Sale price",
	MBX_INV_DEPOSIT = "Deposit",
	MBX_INV_CUT = "Auction house cut",
	MBX_INV_RECEIVED = "Received",
	MBX_INV_PENDING = "Coming at %02d:%02d",
	MBX_INV_SEVERAL = "several",
	-- take all: the summary
	MBX_SUM = "Mail: taken %s.",
	MBX_SUM_ITEMS = "%d items (%s)",
	MBX_SUM_AND = " and ",
	MBX_SUM_MORE = "+%d more",
	MBX_SUM_NONE = "Mail: nothing to take.",
	MBX_SUM_FULL = "Mail: the bags are full, stopped.",
	MBX_SUM_SKIPPED = "Mail: %d C.O.D. or GM letters left to open by hand.",
	-- send
	MBX_TO = "To",
	MBX_TO_HINT = "Name Surname",
	MBX_NEED_SURNAME = "The full name, with the surname",
	MBX_PICK = "Recipients",
	MBX_PICK_TIP = "Your characters on this realm and the latest recipients.",
	MBX_ALTS = "Your characters",
	MBX_RECENT = "Recent",
	MBX_NONE = "No names yet",
	MBX_SUBJECT = "Subject",
	MBX_BODY = "Write the letter here",
	MBX_ATTACH_HINT = "Drop an item on a slot, or right-click it in the bags. Right-click a slot to take it back.",
	MBX_SEND_MONEY = "Send gold",
	MBX_SEND_COD = "C.O.D.",
	MBX_COD_TIP = "The recipient pays this to take the items: only with items attached, at most 10,000 gold.",
	MBX_POSTAGE = "Postage: %s",
	MBX_YOU_HAVE = "You have %s",
	MBX_TOO_MUCH = "More gold than you have",
	MBX_COD_MAX = "At most 10,000 gold",
	MBX_SEND = "Send",
	MBX_CLEAR = "Clear",
	MBX_SENT = "Mail: sent to %s.",
	MBX_REPLY_PREFIX = "Re:",
	MBX_GOLD = "g",
	MBX_SILVER = "s",
	MBX_COPPER = "c",
	-- options
	MBX_PAGE = "Mailbox",
	MBX_SET_DESC = "ForeverUI's own mail window, in place of the game's at a mailbox: every letter in one list, search, filters, take all, and a send page with your characters' names.",
	MBX_SET_ENABLED = "Our mail window",
	MBX_SET_ENABLED_TIP = "A mailbox opens ForeverUI's window. Off: the game's window (dressed by the skin, if on).",
	MBX_SET_SUMMARY = "Summary in the chat after Take all",
	MBX_SET_SUMMARY_TIP = "The gold and the items taken, in one line.",
	MBX_SET_SCALE = "Window size",
	MBX_SET_SCALE_TIP = "The whole window, texts and rows included, larger or smaller.",
	MBX_SET_RESET = "Reset the window's place and size",
}, {
	MBX_CMD = "a sua janela de correio (na caixa de correio): todas as cartas numa lista, pegar tudo, enviar; /foui mail game abre a do jogo",
	MBX_TITLE = "Correio",
	MBX_TAB_INBOX = "Caixa de entrada",
	MBX_TAB_SEND = "Enviar",
	MBX_GAME_WINDOW = "Janela do jogo",
	MBX_GAME_WINDOW_TIP = "A caixa de correio do jogo como ela é (com a skin, se ligada). /foui mail volta para esta.",
	MBX_NOT_AT_MAILBOX = "Abra uma caixa de correio primeiro.",
	MBX_UNKNOWN = "Desconhecido",
	MBX_FAILED = "O jogo não deixou agora.",
	MBX_SEARCH = "Remetente ou assunto",
	MBX_F_MONEY = "Ouro",
	MBX_F_MONEY_TIP = "Só as cartas com ouro anexado.",
	MBX_F_ITEMS = "Itens",
	MBX_F_ITEMS_TIP = "Só as cartas com itens anexados.",
	MBX_F_AUCTION = "Leilão",
	MBX_F_AUCTION_TIP = "Só as cartas da casa de leilões (vendido, arrematado, superado, expirado, cancelado).",
	MBX_F_UNREAD = "Não lidas",
	MBX_F_UNREAD_TIP = "Só as cartas ainda não abertas.",
	MBX_COUNT = "%d cartas",
	MBX_COUNT_ONE = "1 carta",
	MBX_COUNT_MORE = "%d de %d",
	MBX_COUNT_MORE_TIP = "O servidor guarda %d cartas; a caixa mostra %d de cada vez. As outras chegam ao pegar estas (ou na próxima vez que abrir).",
	MBX_EMPTY = "Nenhuma carta.",
	MBX_NO_MATCH = "Nenhuma carta com essa busca.",
	MBX_TAKE_ALL = "Pegar tudo",
	MBX_TAKE_ALL_TIP = "O ouro e os itens de todas as cartas, um de cada vez, como o Abrir Tudo do jogo. Cartas com cobrança (COD) e as dos Mestres de Jogo ficam para abrir à mão; para com a bolsa cheia. Um resumo no chat no fim.",
	MBX_STOP = "Parar",
	MBX_TAKING = "Pegando... %d",
	MBX_DAYS = "%d d",
	MBX_HOURS = "%d h",
	MBX_EXPIRES_DELETE = "Apagada em %s",
	MBX_EXPIRES_RETURN = "Volta ao remetente em %s",
	MBX_COD = "COD",
	MBX_ITEMS_N = "%d itens",
	MBX_RETURNED = "devolvida",
	MBX_PICK_LETTER = "Clique numa carta para ler.",
	MBX_TAKE = "Pegar",
	MBX_TAKE_TIP = "O ouro e os itens desta carta.",
	MBX_REPLY = "Responder",
	MBX_RETURN = "Devolver",
	MBX_RETURN_TIP = "Manda a carta de volta, com o que está anexado.",
	MBX_DELETE = "Apagar",
	MBX_DELETE_Q = "Apagar a carta de %s?",
	MBX_DELETE_LOSE_Q = "Apagar a carta de %s? O que ainda está anexado se perde: %s.",
	MBX_RETURN_Q = "Devolver a carta para %s? O ouro e os itens voltam com ela.",
	MBX_COD_Q = "Esta carta é cobrança na entrega (COD): pagar %s para %s e pegar?",
	MBX_COD_PAY = "Pagar",
	MBX_COD_POOR = "Ouro insuficiente para esta cobrança (%s).",
	MBX_COD_LINE = "COD: %s a pagar",
	MBX_GOLD_LINE = "Ouro anexado: %s",
	MBX_NO_TEXT = "Sem texto.",
	MBX_ATTACHED = "Anexos",
	MBX_ATTACH_TIP = "Clique: pega. Shift-clique: põe o link no chat.",
	MBX_INV_BOUGHT = "Comprado: %s",
	MBX_INV_SOLD = "Vendido: %s",
	MBX_INV_SELLER = "Vendedor: %s",
	MBX_INV_BUYER = "Comprador: %s",
	MBX_INV_PAID = "Pago",
	MBX_INV_PRICE = "Preço de venda",
	MBX_INV_DEPOSIT = "Depósito",
	MBX_INV_CUT = "Taxa do leilão",
	MBX_INV_RECEIVED = "Recebido",
	MBX_INV_PENDING = "Chega às %02d:%02d",
	MBX_INV_SEVERAL = "vários",
	MBX_SUM = "Correio: recebido %s.",
	MBX_SUM_ITEMS = "%d itens (%s)",
	MBX_SUM_AND = " e ",
	MBX_SUM_MORE = "+%d",
	MBX_SUM_NONE = "Correio: nada para pegar.",
	MBX_SUM_FULL = "Correio: a bolsa encheu, parei.",
	MBX_SUM_SKIPPED = "Correio: %d cartas com COD ou de Mestre de Jogo ficaram para abrir à mão.",
	MBX_TO = "Para",
	MBX_TO_HINT = "Nome Sobrenome",
	MBX_NEED_SURNAME = "O nome completo, com o sobrenome",
	MBX_PICK = "Destinatários",
	MBX_PICK_TIP = "Seus personagens neste reino e os últimos destinatários.",
	MBX_ALTS = "Seus personagens",
	MBX_RECENT = "Recentes",
	MBX_NONE = "Nenhum nome ainda",
	MBX_SUBJECT = "Assunto",
	MBX_BODY = "Escreva a carta aqui",
	MBX_ATTACH_HINT = "Solte um item num espaço, ou clique com o botão direito nele na bolsa. Botão direito num espaço devolve o item.",
	MBX_SEND_MONEY = "Enviar ouro",
	MBX_SEND_COD = "Cobrar (COD)",
	MBX_COD_TIP = "O destinatário paga isto para pegar os itens: só com itens anexados, até 10.000 de ouro.",
	MBX_POSTAGE = "Postagem: %s",
	MBX_YOU_HAVE = "Você tem %s",
	MBX_TOO_MUCH = "Mais ouro do que você tem",
	MBX_COD_MAX = "No máximo 10.000 de ouro",
	MBX_SEND = "Enviar",
	MBX_CLEAR = "Limpar",
	MBX_SENT = "Correio: enviado para %s.",
	MBX_REPLY_PREFIX = "Re:",
	MBX_GOLD = "o",
	MBX_SILVER = "p",
	MBX_COPPER = "c",
	MBX_PAGE = "Correio",
	MBX_SET_DESC = "A janela de correio própria do ForeverUI, no lugar da do jogo na caixa de correio: todas as cartas numa lista, busca, filtros, pegar tudo e uma página de envio com os nomes dos seus personagens.",
	MBX_SET_ENABLED = "Nossa janela de correio",
	MBX_SET_ENABLED_TIP = "A caixa de correio abre a janela do ForeverUI. Desligado: a janela do jogo (com a skin, se ligada).",
	MBX_SET_SUMMARY = "Resumo no chat depois de Pegar tudo",
	MBX_SET_SUMMARY_TIP = "O ouro e os itens recebidos, numa linha.",
	MBX_SET_SCALE = "Tamanho da janela",
	MBX_SET_SCALE_TIP = "A janela inteira, com textos e linhas, maior ou menor.",
	MBX_SET_RESET = "Voltar a janela ao lugar e tamanho iniciais",
})

-- our painted icon (the window's medallion, the options page). Provisional: the inbox tab's
-- (temp/prompts/icons/73-mailbox.md asks for a mailbox of its own)
ns.icon = "Media/Tabs/mail_inbox"

ns.RECEIVE = ATTACHMENTS_MAX_RECEIVE or 16 -- attachments a letter can bring
ns.SEND = ATTACHMENTS_MAX_SEND or 12 -- attachments a letter can take
ns.MAX_COD = 10000 * 10000 -- copper: the game's MAX_COD_AMOUNT gold

local READ_DELAY = 0.1 -- a burst of inbox events read once, this long after the last
local OPEN_DELAY = 0.15 -- between two takes (the game's OPEN_ALL_MAIL_MIN_DELAY)
local MAX_TRIES = 3 -- the same take tried at most this often (a take that fails silently)
local SUMMARY_LINKS = 8 -- item links in the summary line


--[[ Saved data ]]--

ns.defaults = {
	enabled = true, -- our window in place of the game's at a mailbox
	summary = true, -- a chat line after Take all
	scale = 1,
	positions = {},
}

ns:OnLoad(function()
	local saved = F.saved
	saved.mailbox = F.MergeDefaults(type(saved.mailbox) == "table" and saved.mailbox or {}, ns.defaults)
	ns.db = saved.mailbox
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

-- a text lower case and without accents (the search)
function ns.Fold(text)
	if type(text) ~= "string" then return "" end
	return (text:gsub("[\192-\223][\128-\191]", ACCENTS):lower())
end

-- an amount of copper as coins ("" for none)
function ns.Coins(amount)
	return F.SkinKit.Coins(amount)
end

-- "3 d" or, under a day, "5 h"
function ns.Left(days)
	if type(days) ~= "number" then return "" end
	if days >= 1 then return L.MBX_DAYS:format(math.floor(days)) end
	return L.MBX_HOURS:format(max(1, math.floor(days * 24)))
end

-- a call of the game's that may be refused: false and a line in the chat when it was
local function Try(func, ...)
	if type(func) ~= "function" then return false end
	local ok = pcall(func, ...)
	if not ok then F:Print(L.MBX_FAILED) end
	return ok
end
ns.Try = Try


--[[ The inbox ]]--

-- Inbox.list: the letters (tables reused from one read to the next), in the game's order:
--   index, icon, sender, subject, money, cod, days, items (count), read, returned, canReply,
--   gm, firstCount, firstLink, auction, fold (the search text, built when needed)
-- Inbox.shown: letters in the mailbox now; Inbox.total: letters the server keeps.
local Inbox = {list = {}, shown = 0, total = 0, version = 0}
ns.Inbox = Inbox

-- the auction house's subjects ("Auction successful: %s"...) as patterns, made once
local AUCTION_SUBJECTS = {"AUCTION_SOLD_MAIL_SUBJECT", "AUCTION_WON_MAIL_SUBJECT", "AUCTION_OUTBID_MAIL_SUBJECT",
	"AUCTION_EXPIRED_MAIL_SUBJECT", "AUCTION_REMOVED_MAIL_SUBJECT"}
local auctionPatterns

local function AuctionPatterns()
	if auctionPatterns then return auctionPatterns end
	auctionPatterns = {}
	for _, key in ipairs(AUCTION_SUBJECTS) do
		local text = _G[key]
		if type(text) == "string" and text ~= "" then
			local pattern = text:gsub("%%%d?%$?[sd]", "\001")
			pattern = pattern:gsub("[%%%(%)%.%+%-%*%?%[%]%^%$]", "%%%0")
			auctionPatterns[#auctionPatterns + 1] = "^" .. pattern:gsub("\001", ".+") .. "$"
		end
	end
	return auctionPatterns
end

local function IsAuction(sender, subject)
	for _, pattern in ipairs(AuctionPatterns()) do
		if subject:find(pattern) then return true end
	end
	local who = ns.Fold(sender)
	return who:find("leil", 1, true) ~= nil or who:find("auction", 1, true) ~= nil
end

-- sender and subject of the letter at index, as the list keeps them
local function HeaderKey(index)
	local _, _, sender, subject = GetInboxHeaderInfo(index)
	return ReadableText(sender) or L.MBX_UNKNOWN, ReadableText(subject) or ""
end

local function Count()
	local shown, total = GetInboxNumItems()
	return ReadableNumber(shown) or 0, ReadableNumber(total) or 0
end

function Inbox:Read()
	local list = self.list
	local shown, total = Count()
	for i = 1, shown do
		local packageIcon, stationeryIcon, sender, subject, money, cod, days, items, wasRead, returned, _, canReply, isGM, firstCount, firstLink = GetInboxHeaderInfo(i)
		local m = list[i]
		if not m then
			m = {}
			list[i] = m
		end
		m.index = i
		m.sender, m.subject = ReadableText(sender) or L.MBX_UNKNOWN, ReadableText(subject) or ""
		m.money, m.cod = ReadableNumber(money) or 0, ReadableNumber(cod) or 0
		m.days, m.items = ReadableNumber(days) or 0, ReadableNumber(items) or 0
		m.read, m.returned = Readable(wasRead) and true or false, Readable(returned) and true or false
		m.canReply, m.gm = Readable(canReply) and true or false, Readable(isGM) and true or false
		m.icon = (not m.gm and Readable(packageIcon)) or Readable(stationeryIcon)
		m.firstCount, m.firstLink = ReadableNumber(firstCount), ReadableText(firstLink)
		m.auction = IsAuction(m.sender, m.subject)
		m.fold = nil
	end
	for i = #list, shown + 1, -1 do list[i] = nil end
	self.shown, self.total = shown, max(total, shown)
	self.version = self.version + 1
	ns:Fire("Inbox")
end

-- the folded text a search looks in
function ns.SearchText(m)
	if not m.fold then m.fold = ns.Fold(m.sender .. " " .. m.subject) end
	return m.fold
end

function ns.ReadSoon()
	ns:Defer("inbox", function() F.Call(Inbox.Read, Inbox) end, READ_DELAY)
end

-- A copy of what an action needs of a letter (the list's tables are reused, and the indices
-- move when a letter goes away).
function ns.Ref(m)
	return {index = m.index, sender = m.sender, subject = m.subject, money = m.money, cod = m.cod,
		items = m.items, canReply = m.canReply}
end

-- the letter's index now (the same sender and subject: at its old index, else the first such),
-- or nil when it is gone
function ns.Locate(ref)
	if not ref then return nil end
	local shown = Count()
	local function Same(i)
		local sender, subject = HeaderKey(i)
		return sender == ref.sender and subject == ref.subject
	end
	if ref.index and ref.index <= shown and Same(ref.index) then return ref.index end
	for i = 1, shown do
		if Same(i) then return i end
	end
end


--[[ The open letter ]]--

-- What the open letter shows: {body, canDelete, attachments = {{slot, name, texture, count,
-- quality, canUse, link}}, invoice = {lines = {{label, coins?}}} or nil}. Reading the text marks
-- the letter read (as opening it in the game's window does).
function ns.Details(index)
	local body, _, _, _, isInvoice = GetInboxText(index)
	local d = {body = ReadableText(body) or "", attachments = {}}
	d.canDelete = Readable(InboxItemCanDelete(index)) and true or false
	for slot = 1, ns.RECEIVE do
		if HasInboxItem(index, slot) then
			local name, _, texture, count, quality, canUse = GetInboxItem(index, slot)
			d.attachments[#d.attachments + 1] = {slot = slot, name = ReadableText(name), texture = Readable(texture),
				count = ReadableNumber(count) or 1, quality = ReadableNumber(quality),
				canUse = Readable(canUse) ~= false, link = GetInboxItemLink and ReadableText(GetInboxItemLink(index, slot))}
		end
	end
	if Readable(isInvoice) and GetInboxInvoiceInfo then
		local ok, kind, item, player, bid, _, deposit, cut, _, etaHour, etaMin, count = pcall(GetInboxInvoiceInfo, index)
		kind = ok and ReadableText(kind)
		if kind then
			item = ReadableText(item) or ""
			count = ReadableNumber(count)
			if count and count > 1 then item = item .. " x" .. count end
			player = ReadableText(player) or L.MBX_INV_SEVERAL
			bid, deposit, cut = ReadableNumber(bid) or 0, ReadableNumber(deposit) or 0, ReadableNumber(cut) or 0
			local lines = {}
			if kind == "buyer" then
				lines[1] = {L.MBX_INV_BOUGHT:format(item)}
				lines[2] = {L.MBX_INV_SELLER:format(player)}
				lines[3] = {L.MBX_INV_PAID, bid}
			else
				lines[1] = {L.MBX_INV_SOLD:format(item)}
				lines[2] = {L.MBX_INV_BUYER:format(player)}
				if kind == "seller_temp_invoice" then
					local hour, minute = ReadableNumber(etaHour), ReadableNumber(etaMin)
					lines[3] = {hour and minute and L.MBX_INV_PENDING:format(hour, minute) or L.MBX_INV_RECEIVED, bid + deposit - cut}
				else
					lines[3] = {L.MBX_INV_PRICE, bid}
					lines[4] = {L.MBX_INV_DEPOSIT, deposit}
					lines[5] = {L.MBX_INV_CUT, -cut}
					lines[6] = {L.MBX_INV_RECEIVED, bid + deposit - cut}
				end
			end
			d.invoice = {lines = lines}
		end
	end
	return d
end


--[[ Letter actions (each from a click; the letter found again by sender and subject first) ]]--

local function NotEnough(cod)
	if cod > (ReadableNumber(GetMoney()) or 0) then
		F:Print(L.MBX_COD_POOR:format(ns.Coins(cod)))
		return true
	end
end

-- one attachment (slot), or the gold (slot nil); C.O.D. asks first
function ns.TakeOne(ref, slot)
	local index = ns.Locate(ref)
	if not index then return end
	if not slot then
		Try(TakeInboxMoney, index)
		return
	end
	local _, _, _, _, _, cod = GetInboxHeaderInfo(index)
	cod = ReadableNumber(cod) or 0
	if cod <= 0 then
		Try(TakeInboxItem, index, slot)
		return
	end
	if NotEnough(cod) then return end
	F.UI.Confirm({text = L.MBX_COD_Q:format(ns.Coins(cod), ref.sender), accept = L.MBX_COD_PAY,
		onAccept = function()
			local now = ns.Locate(ref)
			if now then Try(TakeInboxItem, now, slot) end
		end})
end

-- everything in the letter: the gold and the items one after the other (as Take all, for this
-- letter only); a C.O.D. letter asks first, then its first item is taken (the payment)
function ns.TakeLetter(ref)
	local index = ns.Locate(ref)
	if not index then return end
	local _, _, _, _, _, cod = GetInboxHeaderInfo(index)
	if (ReadableNumber(cod) or 0) > 0 then
		for slot = 1, ns.RECEIVE do
			if HasInboxItem(index, slot) then
				ns.TakeOne(ref, slot)
				return
			end
		end
		return
	end
	ns.Run:Start(ref)
end

-- what is still attached, as words for a question ("12g, 3 items")
local function Attached(ref)
	local parts = {}
	if (ref.money or 0) > 0 then parts[#parts + 1] = ns.Coins(ref.money) end
	if (ref.items or 0) > 0 then parts[#parts + 1] = L.MBX_ITEMS_N:format(ref.items) end
	return table.concat(parts, ", ")
end

function ns.Delete(ref)
	local what = Attached(ref)
	local text = what ~= "" and L.MBX_DELETE_LOSE_Q:format(ref.sender, what) or L.MBX_DELETE_Q:format(ref.sender)
	F.UI.Confirm({text = text, accept = L.MBX_DELETE, danger = true,
		onAccept = function()
			local index = ns.Locate(ref)
			if index and Readable(InboxItemCanDelete(index)) then Try(DeleteInboxItem, index) end
		end})
end

function ns.Return(ref)
	F.UI.Confirm({text = L.MBX_RETURN_Q:format(ref.sender), accept = L.MBX_RETURN,
		onAccept = function()
			local index = ns.Locate(ref)
			if index then Try(ReturnInboxItem, index) end
		end})
end


--[[ Take all (and one letter's Take): one take at a time, as the game's OpenAllMail ]]--

local Run = {active = false}
ns.Run = Run

local function FreeSlots()
	local container = C_Container
	if not (container and container.CalculateTotalNumberOfFreeBagSlots) then return 1 end
	return ReadableNumber(container.CalculateTotalNumberOfFreeBagSlots()) or 1
end

local function Pending()
	return C_Mail and C_Mail.IsCommandPending and C_Mail.IsCommandPending() or false
end

-- The next take: index, slot (nil: the gold), key; nil when nothing is left. Skipped: C.O.D. and
-- GM letters, items the server refused (MAIL_FAILED), takes already tried MAX_TRIES times.
local function NextTake()
	local first, last = 1, (Count())
	if Run.only then
		first = ns.Locate(Run.only)
		if not first then return nil end
		last = first
	end
	local skipped = 0
	for i = first, last do
		local _, _, sender, subject, money, cod, _, items, _, _, _, _, isGM = GetInboxHeaderInfo(i)
		local base = tostring(ReadableText(sender)) .. "\001" .. tostring(ReadableText(subject)) .. "\001"
		money, cod, items = ReadableNumber(money) or 0, ReadableNumber(cod) or 0, ReadableNumber(items) or 0
		if Readable(isGM) or cod > 0 then
			if money > 0 or items > 0 then skipped = skipped + 1 end
		else
			if money > 0 and (Run.tries[base .. "money"] or 0) < MAX_TRIES then return i, nil, base .. "money", skipped end
			if items > 0 then
				for slot = ns.RECEIVE, 1, -1 do
					if HasInboxItem(i, slot) then
						local _, itemID = GetInboxItem(i, slot)
						local key = base .. slot
						if not (itemID and Run.failed[itemID]) and (Run.tries[key] or 0) < MAX_TRIES then
							return i, slot, key, skipped
						end
					end
				end
			end
		end
	end
	return nil, nil, nil, skipped
end

-- the item asked for last counts as taken (no MAIL_FAILED came for it)
local function Settle()
	local item = Run.pending
	if not item then return end
	Run.pending = nil
	local got = Run.got[item.link]
	if not got then
		got = {link = item.link, count = 0}
		Run.got[item.link] = got
		Run.order[#Run.order + 1] = got
	end
	got.count = got.count + item.count
	Run.taken = Run.taken + 1
end

local Step, Stop

local function Schedule(delay)
	Run.timer = C_Timer.NewTimer(delay or OPEN_DELAY, function() F.Call(Step) end)
end

Step = function()
	Run.timer = nil
	if not Run.active then return end
	if Pending() then return Schedule() end
	Settle()
	local index, slot, key, skipped = NextTake()
	Run.skipped = skipped or 0
	if not index then return Stop() end
	Run.tries[key] = (Run.tries[key] or 0) + 1
	if slot then
		if FreeSlots() <= 0 then return Stop("full") end
		local name, _, _, count = GetInboxItem(index, slot)
		local link = GetInboxItemLink and ReadableText(GetInboxItemLink(index, slot)) or ReadableText(name)
		if link then Run.pending = {link = link, count = ReadableNumber(count) or 1} end
		if not Try(TakeInboxItem, index, slot) then
			Run.pending = nil
			return Stop()
		end
	elseif not Try(TakeInboxMoney, index) then
		return Stop()
	end
	ns:Fire("Run")
	Schedule()
end

local function OnFailed(_, itemID)
	itemID = ReadableNumber(itemID)
	if itemID then Run.failed[itemID] = true end
	Run.pending = nil
end

local function OnSuccess()
	Settle()
end

local function OnCanceled()
	Stop()
end

local function Listen(on)
	local fn = on and ns.RegisterEvent or ns.UnregisterEvent
	fn(ns, "MAIL_FAILED", OnFailed)
	fn(ns, "MAIL_SUCCESS", OnSuccess)
	fn(ns, "MAIL_OPEN_ALL_CANCELED", OnCanceled)
end

-- The summary line: gold (GetMoney after - before) and the items taken.
local function Summary(reason)
	if reason == "full" then F:Print(L.MBX_SUM_FULL) end
	local gold = (ReadableNumber(GetMoney()) or 0) - Run.money
	local parts = {}
	if gold > 0 then parts[#parts + 1] = ns.Coins(gold) end
	if Run.taken > 0 then
		local links = {}
		for i, got in ipairs(Run.order) do
			if i > SUMMARY_LINKS then
				links[#links + 1] = L.MBX_SUM_MORE:format(#Run.order - SUMMARY_LINKS)
				break
			end
			links[#links + 1] = got.count > 1 and (got.link .. " x" .. got.count) or got.link
		end
		local count = 0
		for _, got in ipairs(Run.order) do count = count + got.count end
		parts[#parts + 1] = L.MBX_SUM_ITEMS:format(count, table.concat(links, ", "))
	end
	if #parts > 0 then
		F:Print(L.MBX_SUM:format(table.concat(parts, L.MBX_SUM_AND)))
	elseif reason ~= "full" then
		F:Print(L.MBX_SUM_NONE)
	end
	if Run.skipped > 0 then F:Print(L.MBX_SUM_SKIPPED:format(Run.skipped)) end
end

Stop = function(reason)
	if not Run.active then return end
	Run.active = false
	if Run.timer then
		Run.timer:Cancel()
		Run.timer = nil
	end
	Listen(false)
	if C_Mail and C_Mail.SetOpeningAll then pcall(C_Mail.SetOpeningAll, false) end
	if reason ~= "closed" then Settle() end
	if not Run.only and reason ~= "closed" and ns.db.summary then F.Call(Summary, reason) end
	Run.only = nil
	ns:Fire("Run")
end

-- only: a letter's ref (that letter's Take) or nil (every letter: Take all, with the summary)
function Run:Start(only)
	if self.active then return end
	self.active, self.only = true, only
	self.tries, self.failed, self.got, self.order = {}, {}, {}, {}
	self.taken, self.skipped, self.pending = 0, 0, nil
	self.money = ReadableNumber(GetMoney()) or 0
	if not only and C_Mail and C_Mail.SetOpeningAll then pcall(C_Mail.SetOpeningAll, true) end
	Listen(true)
	ns:Fire("Run")
	F.Call(Step)
end

function Run:Stop(reason)
	Stop(reason)
end


--[[ Recipients: Hub/Mail.lua's (your characters, the latest names, the surname rule) ]]--

local function HubMail()
	return F.Hub and F.Hub.Mail
end

-- your characters and the recent names (two lists, maybe empty)
function ns.Recipients()
	local mail = HubMail()
	if mail and mail.Recipients then return mail.Recipients() end
	return {}, {}
end

function ns.FullName(name)
	local mail = HubMail()
	if mail and mail.FullName then return mail.FullName(name) end
	return name
end

-- "Name Surname": the server refuses the first name alone
function ns.IsFullName(name)
	local mail = HubMail()
	if mail and mail.IsFullName then return mail.IsFullName(name) end
	return type(name) == "string" and name:match("^%S+%s+%S") ~= nil
end

function ns.LastRecipient()
	local mail = HubMail()
	return mail and mail.Last and mail.Last() or nil
end


--[[ Standing in for the game's window ]]--

local passthrough = false -- the game's window was asked for (Game window): left alone until it closes
local switching = false -- ours closes for the game's: the session goes on
local concealed -- while the game's window is invisible: {alpha, frames = {frame -> {click, motion, wheel}}}

local function GameFrame()
	local frame = _G.MailFrame
	return F.IsFrame(frame) and frame or nil
end

-- at a mailbox now (the game's window up, visible or not)
function ns.AtMailbox()
	local frame = GameFrame()
	return frame ~= nil and frame:IsShown()
end

-- what of the mouse a frame takes: click, motion, wheel
local function MouseOf(frame)
	local click, motion
	if frame.IsMouseClickEnabled then
		click, motion = frame:IsMouseClickEnabled(), frame:IsMouseMotionEnabled()
	else
		click = frame:IsMouseEnabled()
		motion = click
	end
	return click, motion, frame:IsMouseWheelEnabled()
end

local function SetMouse(frame, click, motion, wheel)
	if frame.SetMouseClickEnabled then
		frame:SetMouseClickEnabled(click)
		frame:SetMouseMotionEnabled(motion)
	else
		frame:EnableMouse(click or motion)
	end
	frame:EnableMouseWheel(wheel)
end

-- every frame under frame that takes the mouse: off, kept in frames to be given back
local function Deafen(frame, frames)
	if not F.IsFrame(frame) or frame.IsMouseEnabled == nil then return end
	if not frames[frame] then
		local click, motion, wheel = MouseOf(frame)
		if click or motion or wheel then
			frames[frame] = {click, motion, wheel}
			SetMouse(frame, false, false, false)
		end
	end
	for _, child in ipairs({frame:GetChildren()}) do Deafen(child, frames) end
end

-- the game's window invisible and deaf (again: frames made since are caught too)
local function Conceal(frame)
	if not concealed then
		concealed = {alpha = frame:GetAlpha(), frames = setmetatable({}, {__mode = "k"})}
	end
	frame:SetAlpha(0)
	Deafen(frame, concealed.frames)
end

-- the game's window as it was
local function Reveal(frame)
	if not concealed then return end
	for each, mouse in pairs(concealed.frames) do
		if F.IsFrame(each) then pcall(SetMouse, each, mouse[1], mouse[2], mouse[3]) end
	end
	frame:SetAlpha(concealed.alpha)
	concealed = nil
end

-- the client's "a right click in the bags attaches" state, as the game's tabs set it
function ns.SendShowing(on)
	if SetSendMailShowing then pcall(SetSendMailShowing, on and true or false) end
end

local function Take(frame)
	if passthrough or not (ns.db and ns.db.enabled) then return end
	Conceal(frame)
	-- (the next frame: MailFrame_Show goes on after ShowUIPanel, its first tab set last)
	C_Timer.After(0, function()
		if passthrough or not frame:IsShown() then return end
		Conceal(frame)
		ns:Open()
	end)
end

local function Hook()
	local frame = GameFrame()
	if not frame then return end
	frame:HookScript("OnShow", function(self) F.Call(Take, self) end)
	frame:HookScript("OnHide", function(self)
		passthrough = false
		Reveal(self)
		Run:Stop("closed")
		if ns.IsShown and ns.IsShown() then ns:Close() end
	end)
end

-- Ours closed (Window.lua's onClose): the session ends with it, unless the game's window takes over.
function ns.Closed()
	Run:Stop("closed")
	ns.SendShowing(false)
	if switching then return end
	local frame = GameFrame()
	if frame and frame:IsShown() and HideUIPanel then
		pcall(HideUIPanel, frame)
	elseif not frame and CloseMail then
		pcall(CloseMail)
	end
end

-- The game's window as it is, until it closes (ours closes, the session goes on).
function ns.OpenGameWindow()
	local frame = GameFrame()
	if not (frame and frame:IsShown()) then
		F:Print(L.MBX_NOT_AT_MAILBOX)
		return
	end
	passthrough = true
	switching = true
	ns:Close()
	switching = false
	Reveal(frame)
	local send = _G.SendMailFrame
	ns.SendShowing(F.IsFrame(send) and send:IsShown())
end

-- Ours again, over the game's window (/foui mail while the game's shows, or the option was off).
function ns.TakeBack()
	local frame = GameFrame()
	if not (frame and frame:IsShown()) then
		F:Print(L.MBX_NOT_AT_MAILBOX)
		return
	end
	passthrough = false
	local letter = _G.OpenMailFrame
	if F.IsFrame(letter) and letter:IsShown() and HideUIPanel then pcall(HideUIPanel, letter) end
	Conceal(frame)
	ns:Open()
end

ns:RegisterEvent("MAIL_CLOSED", function()
	Run:Stop("closed")
	if ns.IsShown and ns.IsShown() then ns:Close() end
end)

ns:On("Loaded", function()
	F.SkinKit.WhenLoaded("Blizzard_MailFrame", Hook)
end)


--[[ The command ]]--

-- (ns:Open, ns:Close, ns.IsShown are the window's: Window.lua)

ns:RegisterCommand("mail", function(rest)
	rest = (rest or ""):lower():match("^%s*(.-)%s*$")
	if rest == "game" or rest == "jogo" then
		ns.OpenGameWindow()
	elseif not ns.AtMailbox() then
		F:Print(L.MBX_NOT_AT_MAILBOX)
	elseif ns.IsShown() then
		ns:Close()
	else
		ns.TakeBack()
	end
end, function() return L.MBX_CMD end)
