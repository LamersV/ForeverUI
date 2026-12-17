--[[
	ForeverUI - Guild: the window (docs/interfaces/guilda.html)

	880 x 540, resizable (UI.Window with our medallion: the painted guild icon). The title bar
	says the guild and your rank, with the online count (its tooltip: who is online by class) and
	"Game window" at its right. Under it, on every page, the message of the day as a banner (a
	gold mark on its left; a click copies it, links included; "Edit" for those who may), a hairline
	at its foot in the online members' class colours. The pages are bookmarks on the right edge, as
	the other windows' side tabs:

	  * Members: search (name, zone, rank, note, class), "Offline", "Invite", the count; the columns
	    that fit (UI.Columns: name, level, rank, zone, note, seen; note first to go), sorted by a
	    click on a header (again: the other way), online members first. A click opens the
	    member's card on the right (class, level, rank, where or when seen, notes, whisper, invite,
	    promote / demote / remove when your rank may); a right click, the same as a menu.
	  * Chat: the guild's chat (or the officers', a tab when you see it) as the game's club stream
	    keeps it: the history, then each new line; names in their class colour (a click
	    whispers), the text in our colour instead of a wall of green; the box under it sends. On the
	    right, who is online (a click whispers).
	  * Guild: the guild's information (editable in place for those who may), who plays what
	    (members by class: a bar for all, the brighter part online) and the news.

	Built the first time it opens. Nothing here writes on a game frame. Every member action works
	on a copy taken when it is chosen (the roster's tables are reused when it is read again).
--]]

local _, F = ...
local ns = F.Guild
local L = ns.L
local T = F.Theme
local Skin = T.Skin
local UI = F.UI
local Kit = F.SkinKit
local Roster, Chat = ns.Roster, ns.Chat

local ipairs, pairs, pcall = ipairs, pairs, pcall
local floor, ceil, max, min = math.floor, math.ceil, math.max, math.min
local sort, wipe = table.sort, wipe

local NAME = "ForeverUIGuildFrame"
local WIDTH, HEIGHT, MIN_W, MIN_H = 880, 540, 720, 440
local PAD, GAP, SMALL = T.space.md, T.space.sm, T.space.xs
local ICON = T.size.icon
local MOTD_H = 40 -- the banner: two lines of text and their margins
local MARK_W = 2 -- the banner's gold mark
local STRIPE_H = 2 -- the online members' class colours at the banner's foot
local ROW, HEAD_H = T.size.row, T.size.controlSmall -- a member's row, the columns' headers
local CARD_W = 240 -- a member's card
local CARD_ICON = 32
local CARD_LABEL_W = CARD_W - 2 * PAD -- a line of the card
local CARD_NAME_W = CARD_W - PAD - CARD_ICON - GAP - 28 -- the name, short of the close button
local SIDE_W = 200 -- the chat's online list
local SIDE_ROW = 20
local INFO_SIDE_W = 320 -- the guild page's right column
local CARD_HEAD = 30 -- a titled card's title band (the gold line under it)
local CLASS_ROWS = 9 -- the client's classes (Media/Classes)
local CLASS_ROW, CLASS_NAME_W, CLASS_COUNT_W = 20, 92, 92
local BAR_H = 6
local NEWS_ROW = 20
local MAX_LINES = 200 -- the chat's history and its scrollback
local DIM = 0.55 -- an offline member's row

-- the pages as bookmarks: key, string, our painted icon
local TABS = {
	{"roster", "GLD_TAB_ROSTER", "Media\\Tabs\\guild_roster"},
	{"chat", "GLD_TAB_CHAT", "Media\\Tabs\\guild_chat"},
	{"info", "GLD_TAB_INFO", "Media\\Tabs\\guild_info"},
}

-- the roster's columns, left to right: {key, width (0: the rest), kept (1 = last dropped), least}
local COLUMNS = UI.Columns({{"name", 176, 1}, {"level", 36, 2}, {"rank", 112, 3}, {"zone", 150, 4},
	{"note", 0, 6, 96}, {"seen", 72, 5}})
-- the order a column sorts by default (true: high first) and its value
local SORTS = {
	name = {false, function(m) return m.short end},
	level = {true, function(m) return m.level end},
	rank = {false, function(m) return m.rankIndex end},
	zone = {false, function(m) return m.zone end},
	note = {false, function(m) return m.note end},
	seen = {false, function(m) return m.away or math.huge end},
}

local frame
local pages = {}
local R = {view = {}} -- the members page
local C = {lines = 0} -- the chat page
local G = {} -- the guild page


--[[ Small pieces ]]--

local function Muted(label)
	label:SetTextColor(T.RGBA("textMuted"))
end

-- a label in the gold of titles, the small font (a section's name inside a card)
local function SmallTitle(parent, text)
	local label = UI.Label(parent, text, "Small")
	label:SetTextColor(T.RGBA("title"))
	return label
end

-- a copy of what an action needs of a member (the roster's tables are reused)
local function Snapshot(m)
	return {name = m.name, short = m.short, index = m.index, guid = m.guid, note = m.note,
		officerNote = m.officerNote, online = m.online, mobile = m.mobile, self = m.self,
		rankIndex = m.rankIndex}
end

-- the member's menu (right click on a row): the same actions as the card
local function OpenMenu(owner, m)
	if not (MenuUtil and MenuUtil.CreateContextMenu) then return end
	local who = Snapshot(m)
	local rights = ns.Rights(who)
	MenuUtil.CreateContextMenu(owner, function(_, root)
		root:CreateTitle(who.short)
		if rights.whisper then root:CreateButton(L.GLD_WHISPER, function() ns.Whisper(who) end) end
		if rights.party then root:CreateButton(L.GLD_PARTY_INVITE, function() ns.PartyInvite(who) end) end
		root:CreateButton(L.GLD_COPY_NAME, function() ns.CopyText(who.name) end)
		if rights.note or rights.officerNote then
			root:CreateDivider()
			if rights.note then root:CreateButton(L.GLD_NOTE, function() ns.EditNote(who, true) end) end
			if rights.officerNote then root:CreateButton(L.GLD_OFFICER_NOTE, function() ns.EditNote(who, false) end) end
		end
		if rights.promote or rights.demote or rights.remove then
			root:CreateDivider()
			if rights.promote then root:CreateButton(L.GLD_PROMOTE, function() ns.Promote(who) end) end
			if rights.demote then root:CreateButton(L.GLD_DEMOTE, function() ns.Demote(who) end) end
			if rights.remove then root:CreateButton(L.GLD_REMOVE, function() ns.Remove(who) end) end
		end
	end)
end

-- where a member is: "Orgrimmar" online, "Last seen 3 d ago" offline
local function WhereText(m)
	if m.online then
		if m.mobile then return L.GLD_MOBILE end
		return m.zone ~= "" and m.zone or L.GLD_ONLINE
	end
	if not m.away then return L.GLD_OFFLINE_ONE end
	return L.GLD_SEEN_AGO:format(ns.Ago(m.away))
end

local function MemberTip(owner, m)
	if not m then return end
	GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
	local r, g, b = ns.ClassColor(m.class)
	GameTooltip:SetText(m.short, r, g, b)
	local tr, tg, tb = T.RGBA("text")
	GameTooltip:AddLine(L.GLD_LEVEL_CLASS:format(m.level, ns.ClassName(m.class)) .. "  ·  " .. m.rank, tr, tg, tb)
	local mr, mg, mb = T.RGBA("textMuted")
	GameTooltip:AddLine(WhereText(m), mr, mg, mb)
	if m.note ~= "" then GameTooltip:AddLine(L.GLD_NOTE .. ": " .. m.note, tr, tg, tb, true) end
	if m.officerNote ~= "" then GameTooltip:AddLine(L.GLD_OFFICER_NOTE .. ": " .. m.officerNote, tr, tg, tb, true) end
	GameTooltip:AddLine(" ")
	GameTooltip:AddLine(L.GLD_CARD_HINT, mr, mg, mb, true)
	GameTooltip:Show()
end


--[[ Header: title, online count, message of the day, the class hairline ]]--

-- the online members' classes, most first: {class, online}
local function OnlineClasses()
	local list = {}
	for class, entry in pairs(Roster.classes) do
		if entry[2] > 0 then list[#list + 1] = {class, entry[2]} end
	end
	sort(list, function(a, b)
		if a[2] ~= b[2] then return a[2] > b[2] end
		return a[1] < b[1]
	end)
	return list
end

local function OnlineTip(owner)
	GameTooltip:SetOwner(owner, "ANCHOR_BOTTOM")
	GameTooltip:SetText(L.GLD_ONLINE_TIP, T.RGBA("title"))
	for _, each in ipairs(OnlineClasses()) do
		local r, g, b = ns.ClassColor(each[1])
		GameTooltip:AddDoubleLine(ns.ClassName(each[1]), each[2], r, g, b, T.RGBA("text"))
	end
	GameTooltip:Show()
end

-- the hairline: one piece per class online, as wide as its share
local function PaintStripe()
	local stripe = frame.Stripe
	local list = OnlineClasses()
	local width = stripe:GetWidth() or 0
	local x, total = 0, max(Roster.online, 1)
	for i, each in ipairs(list) do
		local piece = stripe.pieces[i]
		if not piece then
			piece = stripe:CreateTexture(nil, "ARTWORK")
			piece:SetHeight(STRIPE_H)
			stripe.pieces[i] = piece
		end
		local share = (i == #list) and (width - x) or floor(width * each[2] / total + 0.5)
		piece:ClearAllPoints()
		piece:SetPoint("LEFT", stripe, "LEFT", x, 0)
		piece:SetWidth(max(share, 1))
		piece:SetColorTexture(ns.ClassColor(each[1]))
		piece:Show()
		x = x + share
	end
	for i = #list + 1, #stripe.pieces do stripe.pieces[i]:Hide() end
end

local function UpdateTitle()
	local name, rank = ns.GuildName()
	frame:SetTitle(rank ~= "" and (name .. "  " .. T.Paint("textMuted", rank)) or name)
	local chip = frame.Online
	chip.text:SetText(L.GLD_ONLINE_COUNT:format(Roster.online, Roster.total))
	chip:SetWidth(ceil(chip.text:GetUnboundedStringWidth()) + 8 + SMALL + 2 * GAP)
	PaintStripe()
end

local function UpdateMotd()
	local banner = frame.Motd
	local text = ns.Motd()
	banner.text:SetText(text ~= "" and text or L.GLD_MOTD_EMPTY)
	banner.text:SetTextColor(T.RGBA(text ~= "" and "text" or "textMuted"))
	banner.motd = text
	banner.edit:SetShown(ns.CanEditMotd())
	banner.text:SetPoint("RIGHT", banner.edit:IsShown() and banner.edit or banner, banner.edit:IsShown() and "LEFT" or "RIGHT", -PAD, 0)
end

local function BuildHeader()
	-- title bar: "Game window" and the online count at its right, the title up to them
	local game = UI.Link(frame.titleBar, {text = L.GLD_GAME_WINDOW, onClick = function() ns.OpenGameWindow() end})
	game:SetPoint("RIGHT", frame.fuiClose, "LEFT", -PAD, 0)
	UI.AttachTooltip(game, {L.GLD_GAME_WINDOW, L.GLD_GAME_WINDOW_TIP}, "ANCHOR_BOTTOM")

	local chip = CreateFrame("Frame", nil, frame.titleBar)
	chip:SetHeight(T.size.controlSmall)
	Skin.Panel(chip, {fill = "control", rim = "edge"})
	local dot = Skin.Glyph(chip, "dot", 8, "OVERLAY", nil, "success")
	dot:SetPoint("LEFT", GAP, 0)
	chip.text = UI.Label(chip, nil, "Small")
	chip.text:SetPoint("LEFT", dot, "RIGHT", SMALL, 0)
	chip:SetPoint("RIGHT", game, "LEFT", -PAD, 0)
	chip:EnableMouse(true)
	chip:SetScript("OnEnter", OnlineTip)
	chip:SetScript("OnLeave", UI.HideTooltip)
	frame.Online = chip
	frame.fuiTitle:SetPoint("RIGHT", chip, "LEFT", -GAP, 0)
	frame.fuiTitle:SetWordWrap(false)

	-- the message of the day
	local banner = CreateFrame("Button", nil, frame.content)
	banner:SetPoint("TOPLEFT")
	banner:SetPoint("TOPRIGHT")
	banner:SetHeight(MOTD_H)
	local fill = Skin.Panel(banner, {fill = "surface", rim = "edge"})
	Skin.RowHover(banner, fill)
	local mark = banner:CreateTexture(nil, "ARTWORK")
	mark:SetColorTexture(T.RGBA("gold"))
	mark:SetPoint("TOPLEFT", GAP, -GAP)
	mark:SetPoint("BOTTOMLEFT", GAP, GAP)
	mark:SetWidth(MARK_W)
	banner.text = UI.Label(banner, nil, "Body")
	banner.text:SetPoint("LEFT", mark, "RIGHT", GAP + SMALL, 0)
	banner.text:SetJustifyH("LEFT")
	banner.text:SetWordWrap(true)
	if banner.text.SetMaxLines then banner.text:SetMaxLines(2) end
	banner.edit = UI.Link(banner, {text = L.GLD_MOTD_EDIT, onClick = function() ns.EditMotd() end})
	banner.edit:SetPoint("RIGHT", -PAD, 0)
	banner:SetScript("OnClick", function(self)
		if self.motd and self.motd ~= "" then ns.CopyText(ns.FindLink(self.motd) or self.motd) end
	end)
	banner:SetScript("OnEnter", function(self)
		UI.ShowTooltip(self, L.GLD_MOTD, (self.motd ~= "" and (self.motd .. "\n\n") or "") .. L.GLD_MOTD_COPY, "ANCHOR_BOTTOM")
	end)
	banner:SetScript("OnLeave", UI.HideTooltip)
	frame.Motd = banner

	-- the hairline at the banner's foot, inside its rounded corners
	local stripe = CreateFrame("Frame", nil, banner)
	stripe:SetPoint("BOTTOMLEFT", PAD, 1)
	stripe:SetPoint("BOTTOMRIGHT", -PAD, 1)
	stripe:SetHeight(STRIPE_H)
	stripe.pieces = {}
	stripe:SetScript("OnSizeChanged", function() F.Call(PaintStripe) end)
	frame.Stripe = stripe
end


--[[ Members page ]]--

local FillRoster, ShowCard

-- the shown members: online first, then the chosen column, then the name
local function SortView(view)
	local spec = SORTS[ns.db.sort] or SORTS.rank
	local value, desc = spec[2], ns.db.desc
	sort(view, function(a, b)
		if a.online ~= b.online then return a.online end
		local va, vb = value(a), value(b)
		if va ~= vb then
			if desc then return va > vb end
			return va < vb
		end
		return a.short < b.short
	end)
end

FillRoster = function()
	if not (frame and pages.roster:IsShown()) then return end
	local view, query, offline = R.view, R.query, ns.db.offline
	wipe(view)
	for _, m in ipairs(Roster.list) do
		if (offline or m.online) and (not query or query == "" or ns.SearchText(m):find(query, 1, true)) then
			view[#view + 1] = m
		end
	end
	SortView(view)
	R.list:SetData(view)
	R.list.fuiEmpty:SetText(Roster.read and L.GLD_NO_MATCH or L.GLD_LOADING)
	R.count:SetText(L.GLD_SHOWING:format(#view, Roster.total))
	R.invite:SetShown(ns.CanInvite())
	ShowCard()
end

-- the sorted column's chevron (pointing down: high first)
local function PaintHeaders()
	for key, button in pairs(R.heads) do
		local on = key == ns.db.sort
		button.label:SetTextColor(T.RGBA(on and "title" or "textMuted"))
	end
	local button = R.heads[ns.db.sort]
	local arrow = R.arrow
	arrow:ClearAllPoints()
	if button and button:IsShown() then
		arrow:SetPoint("LEFT", button.label, "RIGHT", 2, 0)
		if ns.db.desc then arrow:SetTexCoord(0, 1, 0, 1) else arrow:SetTexCoord(0, 1, 1, 0) end
		arrow:Show()
	else
		arrow:Hide()
	end
end

local function SortBy(key)
	if ns.db.sort == key then
		ns.db.desc = not ns.db.desc
	else
		ns.db.sort = key
		ns.db.desc = SORTS[key][1]
	end
	T.Play("click")
	PaintHeaders()
	FillRoster()
end

-- the columns that fit the list's width now (headers and rows laid out again when that changed;
-- the headers' strip as wide as the rows)
local function FitColumns()
	local width = R.list:RowWidth()
	R.head:SetWidth(max(width, 1))
	if COLUMNS:Fit(width) then
		COLUMNS:Place(R.head)
		R.list:Refresh()
		PaintHeaders()
	end
end

local function BuildMemberRow(row)
	local name = CreateFrame("Frame", nil, row)
	name:SetHeight(ROW)
	name.icon = name:CreateTexture(nil, "ARTWORK")
	name.icon:SetSize(ICON, ICON)
	name.icon:SetPoint("LEFT")
	name.text = UI.Label(name, nil, "Body")
	name.text:SetPoint("LEFT", name.icon, "RIGHT", GAP - 2, 0)
	name.text:SetPoint("RIGHT")
	name.text:SetWordWrap(false)
	row.name = name
	for _, spec in ipairs({{"level", "Number"}, {"rank", "SmallText"}, {"zone", "SmallText"}, {"note", "Small"}, {"seen", "Small"}}) do
		local label = UI.Label(row, nil, spec[2])
		label:SetWordWrap(false)
		row[spec[1]] = label
	end
	row.sel = Skin.Sliced(row, "fill", "BACKGROUND", -5, "accentSoft")
	row.sel:SetAllPoints()
	row:HookScript("OnEnter", function(self) MemberTip(self, self.fuiData) end)
	row:HookScript("OnLeave", UI.HideTooltip)
end

local function Tone(label, token, dim)
	local r, g, b = T.RGBA(token)
	label:SetTextColor(r, g, b, dim and DIM or 1)
end

local function UpdateMemberRow(row, m)
	COLUMNS:Place(row)
	local dim = not m.online
	local icon = row.name.icon
	icon:SetTexture(F.ClassIcon(m.class))
	icon:SetDesaturated(dim)
	icon:SetAlpha(dim and DIM or 1)
	local text = m.short
	if m.self then text = text .. "  " .. T.Paint("textMuted", L.GLD_YOU) end
	if m.status == "afk" then
		text = text .. "  " .. T.Paint("warning", L.GLD_AFK)
	elseif m.status == "dnd" then
		text = text .. "  " .. T.Paint("danger", L.GLD_DND)
	end
	row.name.text:SetText(text)
	local r, g, b = ns.ClassColor(m.class)
	row.name.text:SetTextColor(r, g, b, dim and DIM or 1)
	row.level:SetText(m.level > 0 and m.level or "")
	Tone(row.level, "text", dim)
	row.rank:SetText(m.rank)
	Tone(row.rank, m.rankIndex == 0 and "title" or "text", dim)
	row.zone:SetText(m.mobile and L.GLD_MOBILE or m.zone)
	Tone(row.zone, "text", dim)
	row.note:SetText(m.note)
	Tone(row.note, "textMuted", dim)
	if m.online then
		row.seen:SetText(L.GLD_ONLINE)
		Tone(row.seen, "success", false)
	else
		row.seen:SetText(ns.Ago(m.away))
		Tone(row.seen, "textMuted", true)
	end
	row.sel:SetShown(R.selected ~= nil and R.selected == m.name)
end

local function SelectMember(name)
	R.selected = name
	R.list:Refresh()
	ShowCard()
end

local function ClickMember(row, m, button)
	if not m then return end
	if button == "RightButton" then
		OpenMenu(row, m)
		return
	end
	T.Play("click")
	SelectMember(R.selected ~= m.name and m.name or nil)
end

-- the card's notes: text (muted when empty), "Edit" when allowed
local function PaintNote(head, label, edit, text, can)
	label:SetText(text ~= "" and text or L.GLD_NOTE_EMPTY)
	label:SetTextColor(T.RGBA(text ~= "" and "text" or "textMuted"))
	edit:SetShown(can)
	head:Show()
	label:Show()
end

-- The card of the selected member (hidden when none, or gone from the roster): the list then
-- stops at its left.
ShowCard = function()
	local card = R.card
	local m = R.selected and ns.Member(R.selected)
	if not m then R.selected = nil end
	local shown = m ~= nil
	if card:IsShown() ~= shown then
		card:SetShown(shown)
		if shown then
			R.list:SetPoint("BOTTOMRIGHT", card, "BOTTOMLEFT", -GAP, 0)
		else
			R.list:SetPoint("BOTTOMRIGHT", pages.roster, "BOTTOMRIGHT")
		end
	end
	if not m then return end
	local who = Snapshot(m)
	card.who = who
	local rights = ns.Rights(who)
	card.icon:SetTexture(F.ClassIcon(m.class))
	local r, g, b = ns.ClassColor(m.class)
	card.name:SetText(m.short)
	card.name:SetTextColor(r, g, b)
	card.sub:SetText(L.GLD_LEVEL_CLASS:format(m.level, ns.ClassName(m.class)))
	card.rank:SetText(m.rank)
	card.rank:SetTextColor(T.RGBA(m.rankIndex == 0 and "title" or "text"))
	card.where:SetText(WhereText(m))
	card.where:SetTextColor(T.RGBA(m.online and "success" or "textMuted"))
	PaintNote(card.noteHead, card.note, card.noteEdit, m.note, rights.note)
	if rights.viewOfficer then
		PaintNote(card.officerHead, card.officer, card.officerEdit, m.officerNote, rights.officerNote)
	else
		card.officerHead:Hide()
		card.officer:Hide()
		card.officerEdit:Hide()
	end
	card.whisper:SetEnabled(rights.whisper)
	card.party:SetEnabled(rights.party)
	-- the rank's actions, those allowed, side by side at the foot
	local x = 0
	for _, key in ipairs({"promote", "demote", "remove"}) do
		local link = card[key]
		link:SetShown(rights[key])
		if rights[key] then
			link:ClearAllPoints()
			link:SetPoint("BOTTOMLEFT", PAD + x, PAD)
			x = x + link:GetWidth() + GAP
		end
	end
	card.actions:SetShown(x > 0)
end

local function BuildCard(page)
	local card = CreateFrame("Frame", nil, page)
	card:SetWidth(CARD_W)
	Skin.Box(card, "card")
	card:Hide()
	local close = UI.IconButton(card, {icon = "close", size = T.size.controlSmall, tooltip = CLOSE,
		onClick = function() SelectMember(nil) end})
	close:SetPoint("TOPRIGHT", -SMALL, -SMALL)

	card.icon = card:CreateTexture(nil, "ARTWORK")
	card.icon:SetSize(CARD_ICON, CARD_ICON)
	card.icon:SetPoint("TOPLEFT", PAD, -PAD)
	card.name = UI.Label(card, nil, "Heading")
	card.name:SetPoint("TOPLEFT", card.icon, "TOPRIGHT", GAP, -1)
	card.name:SetWidth(CARD_NAME_W)
	card.name:SetWordWrap(false)
	card.sub = UI.Label(card, nil, "Small")
	card.sub:SetPoint("TOPLEFT", card.name, "BOTTOMLEFT", 0, -3)
	card.sub:SetWidth(CARD_NAME_W)
	card.sub:SetWordWrap(false)

	-- (each line as wide as the card's inside: anchored by its top left only)
	card.rank = UI.Label(card, nil, "Body")
	card.rank:SetPoint("TOPLEFT", card.icon, "BOTTOMLEFT", 0, -PAD)
	card.rank:SetWidth(CARD_LABEL_W)
	card.where = UI.Label(card, nil, "Small")
	card.where:SetPoint("TOPLEFT", card.rank, "BOTTOMLEFT", 0, -SMALL)
	card.where:SetWidth(CARD_LABEL_W)
	local line = Skin.Line(card, "line")
	line:SetPoint("TOPLEFT", card.where, "BOTTOMLEFT", 0, -PAD)
	line:SetWidth(CARD_LABEL_W)

	local function Note(anchor, title, public)
		local head = SmallTitle(card, title)
		head:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -PAD)
		local edit = UI.Link(card, {text = L.GLD_MOTD_EDIT,
			onClick = function() if card.who then ns.EditNote(card.who, public) end end})
		edit:SetPoint("TOPRIGHT", head, "TOPLEFT", CARD_LABEL_W + 4, 2)
		local label = UI.Label(card, nil, "SmallText")
		label:SetPoint("TOPLEFT", head, "BOTTOMLEFT", 0, -SMALL)
		label:SetWidth(CARD_LABEL_W)
		label:SetJustifyH("LEFT")
		label:SetWordWrap(true)
		return head, label, edit
	end
	card.noteHead, card.note, card.noteEdit = Note(line, L.GLD_NOTE, true)
	card.officerHead, card.officer, card.officerEdit = Note(card.note, L.GLD_OFFICER_NOTE, false)

	-- the foot: the rank's actions (links), above them whisper and invite
	card.promote = UI.Link(card, {text = L.GLD_PROMOTE, onClick = function() ns.Promote(card.who) end})
	card.demote = UI.Link(card, {text = L.GLD_DEMOTE, onClick = function() ns.Demote(card.who) end})
	card.remove = UI.Link(card, {text = L.GLD_REMOVE, onClick = function() ns.Remove(card.who) end})
	local links = PAD + card.promote:GetHeight() + GAP
	card.actions = Skin.Line(card, "line")
	card.actions:SetPoint("BOTTOMLEFT", PAD, links)
	card.actions:SetPoint("BOTTOMRIGHT", -PAD, links)
	local half = floor((CARD_W - 2 * PAD - GAP) / 2)
	card.whisper = UI.Button(card, {text = L.GLD_WHISPER, style = "primary", width = half,
		onClick = function() ns.Whisper(card.who) end})
	card.whisper:SetPoint("BOTTOMLEFT", card.actions, "TOPLEFT", 0, GAP)
	card.party = UI.Button(card, {text = L.GLD_PARTY_INVITE, width = half,
		onClick = function() ns.PartyInvite(card.who) end})
	card.party:SetPoint("LEFT", card.whisper, "RIGHT", GAP, 0)
	return card
end

local function BuildRoster(page)
	-- the bar: search, offline, invite and the count
	R.search = UI.SearchBox(page, {width = 240, placeholder = L.GLD_SEARCH,
		onChange = function(text)
			R.query = F.Fold(text)
			FillRoster()
		end})
	R.search:SetPoint("TOPLEFT")
	R.offline = UI.Check(page, {label = L.GLD_OFFLINE, tooltip = {L.GLD_OFFLINE, L.GLD_OFFLINE_TIP},
		get = function() return ns.db.offline end,
		onChange = function(value)
			ns.db.offline = value
			FillRoster()
		end})
	R.offline:SetPoint("LEFT", R.search, "RIGHT", PAD, 0)
	R.invite = UI.Button(page, {text = L.GLD_INVITE, onClick = function() ns.InviteToGuild() end})
	R.invite:SetPoint("TOPRIGHT")
	R.count = UI.Label(page, nil, "Small")
	R.count:SetPoint("RIGHT", R.invite, "LEFT", -PAD, 0)

	-- (the card from the headers' top to the foot, at the right)
	R.card = BuildCard(page)
	R.card:SetPoint("TOPRIGHT", 0, -(T.size.control + GAP))
	R.card:SetPoint("BOTTOMRIGHT")

	R.list = UI.List(page, {rowHeight = ROW, spacing = 0, empty = L.GLD_LOADING,
		build = BuildMemberRow, update = UpdateMemberRow, onClick = ClickMember})
	R.list:SetPoint("TOPLEFT", R.search, "BOTTOMLEFT", 0, -(GAP + HEAD_H + 2))
	R.list:SetPoint("BOTTOMRIGHT")
	R.list:HookScript("OnSizeChanged", function() F.Call(FitColumns) end)

	-- the headers, over the rows' columns (the rows start 4 in: UI.ScrollBox; as wide as the
	-- rows, list:RowWidth: FitColumns)
	local head = CreateFrame("Frame", nil, page)
	head:SetPoint("BOTTOMLEFT", R.list, "TOPLEFT", SMALL, 2)
	head:SetSize(1, HEAD_H)
	R.head, R.heads = head, {}
	for key in pairs(SORTS) do
		local button = CreateFrame("Button", nil, head)
		button:SetHeight(HEAD_H)
		button.label = UI.Label(button, L["GLD_COL_" .. key:upper()], "Small")
		button.label:SetPoint("LEFT")
		button:SetScript("OnClick", function() SortBy(key) end)
		button:SetScript("OnEnter", function(self) self.label:SetTextColor(T.RGBA("text")) end)
		button:SetScript("OnLeave", function() PaintHeaders() end)
		head[key] = button
		R.heads[key] = button
	end
	R.arrow = Skin.Glyph(head, "chevron", 10, "OVERLAY", nil, "title")
	page:SetScript("OnShow", function() F.Call(FitColumns); F.Call(FillRoster) end)
end


--[[ Chat page ]]--

local function ChatEmpty(text)
	C.empty:SetText(text or "")
	C.empty:SetShown(text ~= nil)
end

local function AddLine(message)
	local line = Chat.Line(message)
	if not line then return false end
	local r, g, b = T.RGBA("text")
	C.msgs:AddMessage(line, r, g, b)
	C.lines = C.lines + 1
	return true
end

-- the stream shown again from its history (or asked: CLUB_MESSAGE_HISTORY_RECEIVED follows); in
-- the chat's lockdown nothing is asked of the club (its answers are secret): a line says so
local function ShowStream()
	C.msgs:Clear()
	C.lines, C.waiting = 0, false
	if C.club and C.stream then pcall(C_Club.UnfocusStream, C.club, C.stream) end
	local locked = ns.ChatLocked()
	if locked then
		C.club, C.ids = nil, nil
	else
		C.club, C.ids = Chat.Streams()
	end
	C.ids = C.ids or {}
	local kind = (ns.db.stream == "officer" and C.ids.officer) and "officer" or "guild"
	C.kind, C.stream = kind, C.ids[kind]
	C.tabs:SetShown(C.ids.officer ~= nil)
	C.box:SetPoint("TOPLEFT", 0, C.ids.officer and -(T.size.tab + GAP) or 0)
	C.tabs:Select(kind, true)
	C.input:SetPlaceholder(kind == "officer" and L.GLD_CHAT_SAY_OFFICER or L.GLD_CHAT_SAY)
	if not (C.club and C.stream) then
		ChatEmpty(locked and L.GLD_CHAT_LOCKED or L.GLD_CHAT_EMPTY)
		return
	end
	pcall(C_Club.FocusStream, C.club, C.stream)
	local messages = Chat.History(C.club, C.stream, MAX_LINES)
	if not messages then
		C.waiting = true
		ChatEmpty(L.GLD_CHAT_EMPTY)
		return
	end
	local hidden = 0
	for _, message in ipairs(messages) do
		if not AddLine(message) then hidden = hidden + 1 end
	end
	if C.lines > 0 then
		ChatEmpty(nil)
	else
		ChatEmpty(hidden > 0 and L.GLD_CHAT_LOCKED or L.GLD_CHAT_EMPTY)
	end
	pcall(C_Club.AdvanceStreamViewMarker, C.club, C.stream)
end

-- (ids from the game may be secret in a chat lockdown: compared only when readable)
local function Ours(club, stream)
	if F.IsSecret(club) or F.IsSecret(stream) then return false end
	return club == C.club and stream == C.stream
end

local function OnMessage(_, club, stream, id)
	if not Ours(club, stream) then return end
	local message = Chat.Message(club, stream, id)
	if message and AddLine(message) then
		ChatEmpty(nil)
		pcall(C_Club.AdvanceStreamViewMarker, club, stream)
	end
end

local function OnHistory(_, club, stream)
	if C.waiting and Ours(club, stream) then F.Call(ShowStream) end
end

local function OnStreams(_, club)
	if not F.IsSecret(club) and club == C.club then F.Call(ShowStream) end
end

local function ChatListen(on)
	local fn = on and ns.RegisterEvent or ns.UnregisterEvent
	fn(ns, "CLUB_MESSAGE_ADDED", OnMessage)
	fn(ns, "CLUB_MESSAGE_HISTORY_RECEIVED", OnHistory)
	fn(ns, "CLUB_STREAMS_LOADED", OnStreams)
end

local function Send(input)
	local ok, why = Chat.Send(C.kind, input:GetText())
	if ok then
		input:SetText("")
	elseif why then
		local r, g, b = T.RGBA("warning")
		C.msgs:AddMessage(why, r, g, b)
	end
end

-- who is online, by rank then name
local function FillOnline()
	if not (frame and pages.chat:IsShown()) then return end
	local list = C.online
	wipe(list)
	for _, m in ipairs(Roster.list) do
		if m.online then list[#list + 1] = m end
	end
	sort(list, function(a, b)
		if a.rankIndex ~= b.rankIndex then return a.rankIndex < b.rankIndex end
		return a.short < b.short
	end)
	C.side.list:SetData(list)
	C.side.head:SetText(L.GLD_ONLINE_NOW:format(#list))
end

local function BuildOnlineRow(row)
	row.icon = row:CreateTexture(nil, "ARTWORK")
	row.icon:SetSize(ICON - 2, ICON - 2)
	row.icon:SetPoint("LEFT", SMALL, 0)
	row.level = UI.Label(row, nil, "Number")
	row.level:SetPoint("RIGHT", -SMALL, 0)
	Muted(row.level)
	row.text = UI.Label(row, nil, "SmallText")
	row.text:SetPoint("LEFT", row.icon, "RIGHT", SMALL + 2, 0)
	row.text:SetPoint("RIGHT", row.level, "LEFT", -SMALL, 0)
	row.text:SetWordWrap(false)
	row:HookScript("OnEnter", function(self) MemberTip(self, self.fuiData) end)
	row:HookScript("OnLeave", UI.HideTooltip)
end

local function UpdateOnlineRow(row, m)
	row.icon:SetTexture(F.ClassIcon(m.class))
	row.text:SetText(m.status and (m.short .. " " .. T.Paint(m.status == "afk" and "warning" or "danger", "•")) or m.short)
	row.text:SetTextColor(ns.ClassColor(m.class))
	row.level:SetText(m.level > 0 and m.level or "")
end

local function BuildChat(page)
	C.online = {}
	-- right: who is online
	local side = CreateFrame("Frame", nil, page)
	side:SetPoint("TOPRIGHT")
	side:SetPoint("BOTTOMRIGHT")
	side:SetWidth(SIDE_W)
	side.head = SmallTitle(side, nil)
	side.head:SetPoint("TOPLEFT", SMALL, -SMALL)
	side.list = UI.List(side, {rowHeight = SIDE_ROW, spacing = 0, build = BuildOnlineRow, update = UpdateOnlineRow,
		onClick = function(row, m, button)
			if not m then return end
			if button == "RightButton" then OpenMenu(row, m) elseif not m.self then ns.Whisper(Snapshot(m)) end
		end})
	side.list:SetPoint("TOPLEFT", 0, -(T.size.tab - 2))
	side.list:SetPoint("BOTTOMRIGHT")
	C.side = side

	-- the streams (the officers' only when you see it)
	C.tabs = UI.Tabs(page, {tabs = {{"guild", L.GLD_STREAM_GUILD}, {"officer", L.GLD_STREAM_OFFICER}},
		selected = "guild",
		onSelect = function(key)
			ns.db.stream = key
			ShowStream()
		end})
	C.tabs:SetPoint("TOPLEFT")

	-- the input at the foot, the lines above it
	local input = UI.Input(page, {placeholder = L.GLD_CHAT_SAY, maxLetters = 255})
	input:SetPoint("BOTTOMLEFT")
	input:SetPoint("BOTTOMRIGHT", side, "BOTTOMLEFT", -GAP, 0)
	-- (Enter sends and keeps the focus for the next line; Escape leaves the text as it is)
	input:SetScript("OnEnterPressed", function(self) F.Call(Send, self) end)
	input:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	C.input = input

	local box = CreateFrame("Frame", nil, page)
	box:SetPoint("TOPLEFT", 0, -(T.size.tab + GAP))
	box:SetPoint("BOTTOMRIGHT", input, "TOPRIGHT", 0, GAP)
	Skin.Box(box, "card")
	C.box = box
	local msgs = CreateFrame("ScrollingMessageFrame", nil, box)
	msgs:SetPoint("TOPLEFT", PAD, -GAP)
	msgs:SetPoint("BOTTOMRIGHT", -PAD, GAP)
	msgs:SetFontObject(T.font.Body)
	msgs:SetJustifyH("LEFT")
	msgs:SetFading(false)
	msgs:SetMaxLines(MAX_LINES)
	if msgs.SetIndentedWordWrap then msgs:SetIndentedWordWrap(true) end
	if msgs.SetSpacing then msgs:SetSpacing(2) end
	msgs:SetHyperlinksEnabled(true)
	msgs:EnableMouseWheel(true)
	msgs:SetScript("OnMouseWheel", function(self, delta)
		if delta > 0 then
			if IsShiftKeyDown() then self:ScrollToTop() else self:ScrollUp() end
		elseif IsShiftKeyDown() then
			self:ScrollToBottom()
		else
			self:ScrollDown()
		end
	end)
	msgs:SetScript("OnHyperlinkClick", function(_, link, text, button)
		if SetItemRef then SetItemRef(link, text, button, DEFAULT_CHAT_FRAME) end
	end)
	C.msgs = msgs
	C.empty = UI.Label(box, nil, "Small")
	C.empty:SetPoint("CENTER")

	page:SetScript("OnShow", function()
		ChatListen(true)
		F.Call(ShowStream)
		F.Call(FillOnline)
	end)
	page:SetScript("OnHide", function()
		ChatListen(false)
		if C.club and C.stream then pcall(C_Club.UnfocusStream, C.club, C.stream) end
		C.input:ClearFocus()
	end)
end


--[[ Guild page ]]--

local function FillInfo()
	if G.editing or not (frame and pages.info:IsShown()) then return end
	local text = ns.InfoText()
	G.text:SetText(text ~= "" and text or L.GLD_INFO_EMPTY)
	G.text:SetTextColor(T.RGBA(text ~= "" and "text" or "textMuted"))
	G.content:SetHeight(G.text:GetStringHeight() + GAP)
	G.editLink:SetShown(ns.CanEditInfo())
end

local function EditInfo(on)
	G.editing = on
	G.text:SetShown(not on)
	G.edit:SetShown(on)
	G.editLink:SetShown(not on and ns.CanEditInfo())
	G.save:SetShown(on)
	G.cancel:SetShown(on)
	if on then
		G.edit:SetText(ns.InfoText())
		G.edit:SetFocus()
		G.content:SetHeight(max(G.area:GetHeight(), G.edit:GetHeight()))
	else
		G.edit:ClearFocus()
		FillInfo()
	end
end

-- the classes' rows: all members as a dim bar, those online as its bright part
local function FillClasses()
	if not (frame and pages.info:IsShown()) then return end
	G.summary:SetText(L.GLD_ROSTER_SUMMARY:format(Roster.total, Roster.online, Roster.maxLevel, Roster.top or 0))
	local list = {}
	local most = 1
	for class, entry in pairs(Roster.classes) do
		if entry[1] > 0 then
			list[#list + 1] = {class, entry[1], entry[2]}
			most = max(most, entry[1])
		end
	end
	sort(list, function(a, b)
		if a[2] ~= b[2] then return a[2] > b[2] end
		return a[1] < b[1]
	end)
	for i, row in ipairs(G.classRows) do
		local each = list[i]
		row:SetShown(each ~= nil)
		if each then
			local r, g, b = ns.ClassColor(each[1])
			row.icon:SetTexture(F.ClassIcon(each[1]))
			row.name:SetText(ns.ClassName(each[1]))
			row.name:SetTextColor(r, g, b)
			row.count:SetText(L.GLD_CLASS_COUNT:format(each[2], each[3]))
			local width = row.track:GetWidth() or 0
			row.all:SetWidth(max(1, width * each[2] / most))
			row.all:SetColorTexture(r, g, b, 0.3)
			row.on:SetWidth(max(1, width * each[3] / most))
			row.on:SetColorTexture(r, g, b, 1)
			row.on:SetShown(each[3] > 0)
		end
	end
end

local function FillNews()
	if not (frame and pages.info:IsShown()) then return end
	G.news:SetData(ns.News(50))
end

local function BuildNewsRow(row)
	row.when = UI.Label(row, nil, "Small")
	row.when:SetPoint("RIGHT", -SMALL, 0)
	row.text = UI.Label(row, nil, "SmallText")
	row.text:SetPoint("LEFT", SMALL, 0)
	row.text:SetPoint("RIGHT", row.when, "LEFT", -SMALL, 0)
	row.text:SetWordWrap(false)
	row:HookScript("OnEnter", function(self)
		if self.fuiData then UI.ShowTooltip(self, self.fuiData.when, self.fuiData.text) end
	end)
	row:HookScript("OnLeave", UI.HideTooltip)
end

local function UpdateNewsRow(row, item)
	row.text:SetText(item.text)
	row.when:SetText(item.when)
end

-- a card with a gold title at its top left; returns the card and the title
local function TitledCard(parent, title)
	local card = CreateFrame("Frame", nil, parent)
	Skin.Box(card, "card")
	local head = UI.Label(card, title, "Heading")
	head:SetPoint("TOPLEFT", PAD, -GAP - 2)
	local line = Skin.Line(card, "rimSoft")
	line:SetPoint("TOPLEFT", PAD, -CARD_HEAD)
	line:SetPoint("TOPRIGHT", -PAD, -CARD_HEAD)
	card.head, card.line = head, line
	return card
end

local function BuildInfo(page)
	-- right column: who plays what, the news
	local classes = TitledCard(page, L.GLD_ROSTER)
	classes:SetPoint("TOPRIGHT")
	classes:SetWidth(INFO_SIDE_W)
	G.summary = UI.Label(classes, nil, "Small")
	G.summary:SetPoint("TOPLEFT", classes.line, "BOTTOMLEFT", 0, -GAP)
	G.summary:SetWidth(INFO_SIDE_W - 2 * PAD)
	G.classRows = {}
	local above = G.summary
	for i = 1, CLASS_ROWS do
		local row = CreateFrame("Frame", nil, classes)
		row:SetSize(INFO_SIDE_W - 2 * PAD, CLASS_ROW)
		row:SetPoint("TOPLEFT", above, "BOTTOMLEFT", 0, i == 1 and -SMALL or 0)
		row.icon = row:CreateTexture(nil, "ARTWORK")
		row.icon:SetSize(ICON, ICON)
		row.icon:SetPoint("LEFT")
		row.name = UI.Label(row, nil, "SmallText")
		row.name:SetPoint("LEFT", row.icon, "RIGHT", SMALL + 2, 0)
		row.name:SetWidth(CLASS_NAME_W)
		row.name:SetWordWrap(false)
		row.count = UI.Label(row, nil, "Small")
		row.count:SetPoint("RIGHT")
		row.count:SetWidth(CLASS_COUNT_W)
		row.count:SetJustifyH("RIGHT")
		row.track = row:CreateTexture(nil, "BACKGROUND")
		row.track:SetColorTexture(T.RGBA("track"))
		row.track:SetPoint("LEFT", row.name, "RIGHT", SMALL, 0)
		row.track:SetPoint("RIGHT", row.count, "LEFT", -SMALL, 0)
		row.track:SetHeight(BAR_H)
		row.all = row:CreateTexture(nil, "ARTWORK", nil, 1)
		row.all:SetPoint("LEFT", row.track)
		row.all:SetHeight(BAR_H)
		row.on = row:CreateTexture(nil, "ARTWORK", nil, 2)
		row.on:SetPoint("LEFT", row.track)
		row.on:SetHeight(BAR_H)
		row:Hide()
		G.classRows[i] = row
		above = row
	end
	classes:SetHeight(CARD_HEAD + GAP + 14 + SMALL + CLASS_ROWS * CLASS_ROW + PAD)
	classes:SetScript("OnSizeChanged", function() F.Call(FillClasses) end)

	local news = TitledCard(page, L.GLD_NEWS)
	news:SetPoint("TOPLEFT", classes, "BOTTOMLEFT", 0, -GAP)
	news:SetPoint("BOTTOMRIGHT")
	G.news = UI.List(news, {rowHeight = NEWS_ROW, spacing = 0, empty = L.GLD_NEWS_EMPTY,
		build = BuildNewsRow, update = UpdateNewsRow})
	G.news:SetPoint("TOPLEFT", news.line, "BOTTOMLEFT", -PAD + 1, -SMALL)
	G.news:SetPoint("BOTTOMRIGHT", -1, 1)
	-- (the list's own card inside ours: its box art hidden, the rows on our card)
	if G.news.fuiFill then G.news.fuiFill:Hide() end
	if G.news.fuiRim then G.news.fuiRim:Hide() end

	-- left: the guild's information, read or edited in place
	local info = TitledCard(page, L.GLD_INFO)
	info:SetPoint("TOPLEFT")
	info:SetPoint("TOPRIGHT", classes, "TOPLEFT", -GAP, 0)
	info:SetPoint("BOTTOMLEFT")
	G.editLink = UI.Link(info, {text = L.GLD_MOTD_EDIT, onClick = function() EditInfo(true) end})
	G.editLink:SetPoint("TOPRIGHT", -PAD + 4, -GAP)
	G.save = UI.Link(info, {text = L.GLD_SAVE, onClick = function()
		ns.Try(C_GuildInfo.SetInfoText, G.edit:GetText() or "")
		EditInfo(false)
	end})
	G.save:SetPoint("TOPRIGHT", -PAD + 4, -GAP)
	G.cancel = UI.Link(info, {text = CANCEL, onClick = function() EditInfo(false) end})
	G.cancel:SetPoint("RIGHT", G.save, "LEFT", -SMALL, 0)
	G.save:Hide()
	G.cancel:Hide()

	local area, content = UI.ScrollArea(info)
	area:SetPoint("TOPLEFT", info.line, "BOTTOMLEFT", 0, -GAP)
	area:SetPoint("BOTTOMRIGHT", -(PAD + T.size.scrollBar + 6), PAD)
	G.area, G.content = area, content
	G.text = UI.Label(content, nil, "Body")
	G.text:SetPoint("TOPLEFT")
	G.text:SetPoint("TOPRIGHT")
	G.text:SetJustifyH("LEFT")
	G.text:SetWordWrap(true)
	if G.text.SetSpacing then G.text:SetSpacing(3) end
	local edit = CreateFrame("EditBox", nil, content)
	edit:SetPoint("TOPLEFT")
	edit:SetPoint("TOPRIGHT")
	edit:SetMultiLine(true)
	edit:SetAutoFocus(false)
	edit:SetMaxLetters(500)
	edit:SetFontObject(T.font.Body)
	edit:SetTextColor(T.RGBA("text"))
	edit:SetHeight(200)
	edit:SetScript("OnEscapePressed", function() EditInfo(false) end)
	edit:Hide()
	G.edit = edit
	content:SetScript("OnSizeChanged", function()
		if not G.editing then F.Call(FillInfo) end
	end)

	page:SetScript("OnShow", function()
		ns.AskNews()
		F.Call(FillInfo)
		F.Call(FillClasses)
		F.Call(FillNews)
	end)
	page:SetScript("OnHide", function() if G.editing then EditInfo(false) end end)
end


--[[ Pages and side tabs ]]--

local function ShowTab(key)
	if not pages[key] then key = "roster" end
	ns.db.tab = key
	for name, page in pairs(pages) do page:SetShown(name == key) end
	for _, tab in ipairs(frame.Tabs) do Kit.PaintTabBox(tab.box, tab.key == key) end
end

local function BuildTabs()
	frame.Tabs = {}
	local above
	for _, spec in ipairs(TABS) do
		local tab = CreateFrame("Button", nil, frame)
		tab:SetSize(Kit.SIDE_TAB_WIDTH, Kit.SIDE_TAB_HEIGHT)
		if above then
			tab:SetPoint("TOPLEFT", above, "BOTTOMLEFT", 0, -Kit.SIDE_TAB_GAP)
		else
			tab:SetPoint("TOPLEFT", frame, "TOPRIGHT", 0, Kit.SIDE_TAB_TOP)
		end
		tab.key = spec[1]
		tab.box = Kit.SideTabBox(tab, 0, true)
		tab.box.icon:SetTexture(F.media .. spec[3], nil, nil, "TRILINEAR")
		UI.AttachTooltip(tab, L[spec[2]], "ANCHOR_RIGHT")
		tab:SetScript("OnClick", function(self)
			if ns.db.tab == self.key and pages[self.key]:IsShown() then return end
			T.Play("tab")
			ShowTab(self.key)
		end)
		frame.Tabs[#frame.Tabs + 1] = tab
		above = tab
	end
end


--[[ The window ]]--

function ns.ApplyScale()
	if frame then frame:SetScale(max(0.7, min(tonumber(ns.db.scale) or 1, 1.5))) end
end

local function Build()
	if frame then return end
	frame = UI.Window({name = NAME, store = ns.db.positions, medallion = ns.icon, title = L.GLD_TITLE,
		width = WIDTH, height = HEIGHT, resizable = true, minWidth = MIN_W, minHeight = MIN_H,
		onClose = function() ns.SetOpen(false) end})
	BuildHeader()
	BuildTabs()

	local body = CreateFrame("Frame", nil, frame.content)
	body:SetPoint("TOPLEFT", frame.Motd, "BOTTOMLEFT", 0, -GAP)
	body:SetPoint("BOTTOMRIGHT")
	for _, spec in ipairs(TABS) do
		local page = CreateFrame("Frame", nil, body)
		page:SetAllPoints()
		page:Hide()
		pages[spec[1]] = page
	end
	BuildRoster(pages.roster)
	BuildChat(pages.chat)
	BuildInfo(pages.info)
	ns.ApplyScale()

	frame:HookScript("OnShow", function()
		ns.SetOpen(true)
		F.Call(UpdateTitle)
		F.Call(UpdateMotd)
		ShowTab(ns.db.tab)
	end)
end

-- every part that shows the roster, once per read
ns:On("Roster", function()
	if not (frame and frame:IsShown()) then return end
	F.Call(UpdateTitle)
	F.Call(FillRoster)
	F.Call(FillOnline)
	F.Call(FillClasses)
	F.Call(FillInfo) -- (an edit of the information comes back with the roster)
end)

ns:On("Motd", function()
	if frame and frame:IsShown() then F.Call(UpdateMotd) end
end)

ns:On("News", function() F.Call(FillNews) end)

ns:On("LeftGuild", function() ns:Close() end)

function ns:Open()
	if not IsInGuild() then
		F:Print(L.GLD_NO_GUILD)
		return
	end
	Build()
	if frame:IsShown() then
		ShowTab(ns.db.tab)
	else
		frame:Show()
	end
end

function ns:Close()
	if frame then frame:Hide() end
end

function ns:Toggle()
	if frame and frame:IsShown() then ns:Close() else ns:Open() end
end

function ns.IsShown()
	return frame ~= nil and frame:IsShown()
end

function ns:ResetWindow()
	if frame then
		frame:ResetPosition()
	elseif ns.db then
		ns.db.positions[NAME] = nil
	end
end
