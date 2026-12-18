--[[
	ForeverUI - Friends: the window (docs/interfaces/amigos.html)

	800 x 520, resizable (UI.Window with our medallion: the social window's painted emblem). The
	title bar says "Friends" with the online count and "Game window" at its right. Under it, on
	every page, the Battle.net bar: your status (a dropdown: available, away, busy, appear
	offline; its dot in the state's colour), your BattleTag (a click copies it) and your message
	to your Battle.net friends (a click edits it); without Battle.net, a line that says so. The
	pages are bookmarks on the right edge, as the other windows' side tabs:

	  * Friends: one list for the friends of the game and of Battle.net, the online ones first
	    under "Online (n)", then "Offline (n)" (the check box hides them); search (name,
	    BattleTag, zone, game, note, class; no accents), "Add friend" (a name or a BattleTag) and
	    the count. A row: the class icon, the name in its class colour (a Battle.net friend: the
	    character when it plays here, its BattleTag after it), away / busy, the level, where (the
	    zone, the game it plays, or when it was seen) and the note (the columns that fit:
	    UI.Columns). A click opens the friend's card on the right (whisper, invite, the note,
	    their message, copy, remove); a right click, the same as a menu.
	  * Recent allies: the players you grouped or played with lately (C_RecentAllies): name,
	    level, zone when online, what you did together and when; a click opens their menu
	    (whisper, invite, add as friend, note, pin, copy the name).
	  * Friend requests (Battle.net): who asked and when, Accept / Decline on each row; their
	    count on the bookmark.
	  * Ignored: the ignored players and the Battle.net blocks, each with its button to undo;
	    "Ignore a player" asks for a name.

	Built the first time it opens. Nothing here writes on a game frame. Every action works on a
	copy taken when it is chosen (the lists' tables are reused when they are read again).
--]]

local _, F = ...
local ns = F.Friends
local L = ns.L
local T = F.Theme
local Skin = T.Skin
local UI = F.UI
local Kit = F.SkinKit
local Friends, Recent, Requests, Ignored = ns.Friends, ns.Recent, ns.Requests, ns.Ignored

local ipairs, pairs = ipairs, pairs
local ceil = math.ceil
local sort, wipe = table.sort, wipe

local NAME = "ForeverUIFriendsFrame"
local WIDTH, HEIGHT, MIN_W, MIN_H = 800, 520, 640, 420
local PAD, GAP, SMALL = T.space.md, T.space.sm, T.space.xs
local ICON = T.size.icon
local BAR_H = 40 -- the Battle.net bar: two lines of text and their margins
local MARK_W = 2 -- the bar's gold mark
local STATUS_W = 150 -- the status dropdown
local ROW = T.size.row
local REQUEST_ROW = T.size.controlSmall + 2 * SMALL -- a request's small buttons and their margin
local DIM = 0.55 -- an offline friend's row
-- a Battle.net friend who is not in this game: provisional painted icon (temp/prompts/icons/76-social-bnet.md)
local BNET_ICON = "Media\\Tabs\\social_friends"

-- the pages as bookmarks: key, string, our painted icon (the ignore list's is provisional:
-- temp/prompts/icons/75-social-ignored.md)
local TABS = {
	{"friends", "FRN_TAB_FRIENDS", "Media\\Tabs\\social_friends"},
	{"recent", "FRN_TAB_RECENT", "Media\\Tabs\\social_allies"},
	{"requests", "FRN_TAB_REQUESTS", "Media\\Tabs\\social_requests"},
	{"ignore", "FRN_TAB_IGNORE", "Media\\Tabs\\social_quickjoin"},
}

-- the friends' columns, left to right: {key, width (0: the rest), kept (1 = last dropped), least}
local COLUMNS = UI.Columns({{"name", 230, 1}, {"level", 36, 2}, {"where", 170, 3}, {"note", 0, 4, 96}})
local RECENT_COLUMNS = UI.Columns({{"name", 200, 1}, {"level", 36, 2}, {"where", 150, 4}, {"last", 0, 3, 120}})

local STATUS = {
	{"online", "FRN_STATUS_ONLINE", "success"},
	{"afk", "FRN_STATUS_AFK", "warning"},
	{"dnd", "FRN_STATUS_DND", "danger"},
	{"hidden", "FRN_STATUS_HIDDEN", "textMuted"},
}

local frame
local pages = {}
local B = {} -- the Battle.net bar
local P = {view = {}} -- the friends page
local A = {view = {}} -- the recent allies page
local Q = {} -- the requests page
local I = {view = {}} -- the ignored page


--[[ Small pieces ]]--

local function Tone(label, token, dim)
	local r, g, b = T.RGBA(token)
	label:SetTextColor(r, g, b, dim and DIM or 1)
end

-- " away" / " busy" after a name
local function StatusTag(status)
	if status == "afk" then return "  " .. T.Paint("warning", L.FRN_AFK) end
	if status == "dnd" then return "  " .. T.Paint("danger", L.FRN_DND) end
	return ""
end

-- the icon of an entry: its class, or our Battle.net friend mark
local function IconOf(e)
	return F.ClassIcon(e.class) or (e.bnet and F.media .. BNET_ICON) or nil
end

-- a copy of what an action needs of a friend (the list's tables are reused)
local function Snapshot(e)
	return {key = e.key, bnet = e.bnet, name = e.name, shown = e.shown, tag = e.tag, note = e.note,
		online = e.online, here = e.here, gameID = e.gameID, guid = e.guid, bnetID = e.bnetID}
end

-- where a friend is: the zone, the game it plays, when it was seen
local function WhereText(e)
	if e.online then
		if e.here then return e.zone ~= "" and e.zone or L.FRN_ONLINE end
		return e.game ~= nil and e.game ~= "" and e.game or L.FRN_ONLINE
	end
	if e.away then return L.FRN_SEEN_AGO:format(F.Ago(e.away)) end
	return L.FRN_OFFLINE_ONE
end

-- the line under a friend's name: level and class, or what kind of friend
local function SubText(e)
	if e.level and e.level > 0 and e.class then return L.FRN_LEVEL_CLASS:format(e.level, F.ClassName(e.class)) end
	return e.bnet and (e.tag or L.FRN_BNET_FRIEND) or L.FRN_GAME_FRIEND
end

local function OpenMenu(owner, e)
	if not (MenuUtil and MenuUtil.CreateContextMenu) then return end
	local who = Snapshot(e)
	MenuUtil.CreateContextMenu(owner, function(_, root)
		root:CreateTitle(who.shown)
		if who.online then root:CreateButton(L.FRN_WHISPER, function() ns.Whisper(who) end) end
		if ns.CanInvite(who) then root:CreateButton(L.FRN_PARTY_INVITE, function() ns.PartyInvite(who) end) end
		root:CreateButton(L.FRN_NOTE, function() ns.EditNote(who) end)
		root:CreateDivider()
		if who.bnet and who.tag then root:CreateButton(L.FRN_COPY_TAG, function() ns.CopyText(who.tag) end) end
		if not who.bnet or who.here then
			root:CreateButton(L.FRN_COPY_NAME, function() ns.CopyText(who.bnet and who.shown or who.name) end)
		end
		root:CreateButton(L.FRN_REMOVE, function() ns.Remove(who) end)
	end)
end

local function FriendTip(owner, e)
	if not e or e.header then return end
	GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
	local r, g, b = F.ClassColor(e.class)
	if not e.class then r, g, b = T.RGBA("text") end
	GameTooltip:SetText(e.shown, r, g, b)
	local tr, tg, tb = T.RGBA("text")
	local mr, mg, mb = T.RGBA("textMuted")
	if e.bnet and e.tag and e.tag ~= e.shown then GameTooltip:AddLine(e.tag, mr, mg, mb) end
	GameTooltip:AddLine(SubText(e), tr, tg, tb)
	GameTooltip:AddLine(WhereText(e), mr, mg, mb)
	if e.note ~= "" then GameTooltip:AddLine(L.FRN_NOTE .. ": " .. e.note, tr, tg, tb, true) end
	if e.message then GameTooltip:AddLine(L.FRN_BROADCAST .. ": " .. e.message, tr, tg, tb, true) end
	GameTooltip:AddLine(" ")
	GameTooltip:AddLine(L.FRN_CARD_HINT, mr, mg, mb, true)
	GameTooltip:Show()
end


--[[ Title and the Battle.net bar ]]--

local function UpdateTitle()
	frame:SetTitle(L.FRN_TITLE)
	local chip = frame.Online
	chip.text:SetText(L.FRN_ONLINE_COUNT:format(Friends.online, Friends.total))
	chip:SetWidth(ceil(chip.text:GetUnboundedStringWidth()) + 8 + SMALL + 2 * GAP)
end

local function UpdateBar()
	local me = ns.Self()
	B.me = me
	local on = me ~= nil
	B.status:SetShown(on)
	B.dot:SetShown(on)
	B.tag:SetShown(on and me.tag ~= nil)
	B.edit:SetShown(on)
	if not on then
		B.text:SetPoint("LEFT", B.mark, "RIGHT", GAP + SMALL, 0)
		B.text:SetText(L.FRN_BNET_OFF)
		B.text:SetTextColor(T.RGBA("textMuted"))
		return
	end
	for _, spec in ipairs(STATUS) do
		if spec[1] == me.status then B.dot:SetVertexColor(T.RGBA(spec[3])) end
	end
	B.status:SetValue(me.status, true)
	if me.tag then
		B.tag.text:SetText(me.tag)
		B.tag:SetWidth(ceil(B.tag.text:GetUnboundedStringWidth()) + 4)
		B.text:SetPoint("LEFT", B.tag, "RIGHT", PAD, 0)
	else
		B.text:SetPoint("LEFT", B.status, "RIGHT", PAD, 0)
	end
	B.text:SetText(me.message ~= "" and me.message or L.FRN_MESSAGE_EMPTY)
	B.text:SetTextColor(T.RGBA(me.message ~= "" and "text" or "textMuted"))
end

local function BuildHeader()
	-- title bar: the online count left of "Game window" (UI.Window's titleLink), the title up to it
	local chip = CreateFrame("Frame", nil, frame.titleBar)
	chip:SetHeight(T.size.controlSmall)
	Skin.Panel(chip, {fill = "control", rim = "edge"})
	local dot = Skin.Glyph(chip, "dot", 8, "OVERLAY", nil, "success")
	dot:SetPoint("LEFT", GAP, 0)
	chip.text = UI.Label(chip, nil, "Small")
	chip.text:SetPoint("LEFT", dot, "RIGHT", SMALL, 0)
	chip:SetPoint("RIGHT", frame.fuiTitleLink, "LEFT", -PAD, 0)
	frame.Online = chip
	frame.fuiTitle:SetPoint("RIGHT", chip, "LEFT", -GAP, 0)

	-- the Battle.net bar: the gold mark, the status, the BattleTag, the message (a click edits it)
	local bar = CreateFrame("Button", nil, frame.content)
	bar:SetPoint("TOPLEFT")
	bar:SetPoint("TOPRIGHT")
	bar:SetHeight(BAR_H)
	local fill = Skin.Panel(bar, {fill = "surface", rim = "edge"})
	Skin.RowHover(bar, fill)
	local mark = bar:CreateTexture(nil, "ARTWORK")
	mark:SetColorTexture(T.RGBA("gold"))
	mark:SetPoint("TOPLEFT", GAP, -GAP)
	mark:SetPoint("BOTTOMLEFT", GAP, GAP)
	mark:SetWidth(MARK_W)
	B.mark = mark

	B.dot = Skin.Glyph(bar, "dot", 8, "OVERLAY", nil, "success")
	B.dot:SetPoint("LEFT", mark, "RIGHT", GAP + SMALL, 0)
	local options = {}
	for _, spec in ipairs(STATUS) do options[#options + 1] = {spec[1], L[spec[2]]} end
	B.status = UI.Dropdown(bar, {width = STATUS_W, options = options, tooltip = L.FRN_STATUS_TIP,
		onChange = function(value) ns.SetStatus(value) end})
	B.status:SetPoint("LEFT", B.dot, "RIGHT", SMALL, 0)

	local tag = CreateFrame("Button", nil, bar)
	tag:SetHeight(T.size.control)
	tag:SetPoint("LEFT", B.status, "RIGHT", PAD, 0)
	tag.text = UI.Label(tag, nil, "Body")
	tag.text:SetPoint("LEFT")
	tag.text:SetTextColor(T.RGBA("title"))
	tag:SetScript("OnClick", function() if B.me and B.me.tag then ns.CopyText(B.me.tag) end end)
	tag:SetScript("OnEnter", function(self) UI.ShowTooltip(self, B.me and B.me.tag or "", L.FRN_BATTLETAG_TIP, "ANCHOR_BOTTOM") end)
	tag:SetScript("OnLeave", UI.HideTooltip)
	B.tag = tag

	B.edit = UI.Link(bar, {text = L.WIN_EDIT, onClick = function() ns.EditMessage() end})
	B.edit:SetPoint("RIGHT", -PAD, 0)
	B.text = UI.Label(bar, nil, "Body")
	B.text:SetPoint("RIGHT", B.edit, "LEFT", -PAD, 0)
	B.text:SetJustifyH("LEFT")
	B.text:SetWordWrap(true)
	if B.text.SetMaxLines then B.text:SetMaxLines(2) end

	bar:SetScript("OnClick", function() if B.me then ns.EditMessage() end end)
	bar:SetScript("OnEnter", function(self)
		if not B.me then return end
		UI.ShowTooltip(self, L.FRN_MESSAGE, (B.me.message ~= "" and (B.me.message .. "\n\n") or "") .. L.FRN_MESSAGE_TIP, "ANCHOR_BOTTOM")
	end)
	bar:SetScript("OnLeave", UI.HideTooltip)
	frame.Bar = bar
end


--[[ Friends page ]]--

local FillFriends, ShowCard

-- online first, then favourites, then the name (folded once per read: Core.lua's sortName)
local function ByOnlineThenName(a, b)
	if a.online ~= b.online then return a.online end
	if a.favorite ~= b.favorite then return a.favorite end
	return a.sortName < b.sortName
end

FillFriends = function()
	if not (frame and pages.friends:IsShown()) then return end
	local view, query = P.view, P.query
	local online, offline = {}, {}
	for _, e in ipairs(Friends.list) do
		if not query or query == "" or ns.SearchText(e):find(query, 1, true) then
			if e.online then online[#online + 1] = e else offline[#offline + 1] = e end
		end
	end
	sort(online, ByOnlineThenName)
	sort(offline, ByOnlineThenName)
	wipe(view)
	if #online > 0 then
		view[#view + 1] = {header = L.FRN_HEAD_ONLINE:format(#online)}
		for _, e in ipairs(online) do view[#view + 1] = e end
	end
	if ns.db.offline and #offline > 0 then
		view[#view + 1] = {header = L.FRN_HEAD_OFFLINE:format(#offline)}
		for _, e in ipairs(offline) do view[#view + 1] = e end
	end
	P.list:SetData(view)
	local empty = L.FRN_NO_MATCH
	if Friends.total == 0 then
		empty = L.FRN_NO_FRIENDS
	elseif not query or query == "" then
		empty = L.FRN_NONE_ONLINE
	end
	P.list:SetEmptyText(empty)
	P.count:SetText(L.FRN_SHOWING:format(#online + (ns.db.offline and #offline or 0), Friends.total))
	ShowCard()
end

-- (the headers "Online (n)" / "Offline (n)" are UI.List's: the cells on body)
local function BuildFriendRow(row, body)
	local name = CreateFrame("Frame", nil, body)
	name:SetHeight(ROW)
	name.icon = name:CreateTexture(nil, "ARTWORK")
	name.icon:SetSize(ICON, ICON)
	name.icon:SetPoint("LEFT")
	name.text = UI.Label(name, nil, "Body")
	name.text:SetPoint("LEFT", name.icon, "RIGHT", GAP - 2, 0)
	name.text:SetPoint("RIGHT")
	name.text:SetWordWrap(false)
	row.name = name
	for _, spec in ipairs({{"level", "Number"}, {"where", "SmallText"}, {"note", "Small"}}) do
		local label = UI.Label(body, nil, spec[2])
		label:SetWordWrap(false)
		row[spec[1]] = label
	end
	row:HookScript("OnEnter", function(self) FriendTip(self, self.fuiData) end)
	row:HookScript("OnLeave", UI.HideTooltip)
end

local function UpdateFriendRow(row, e)
	COLUMNS:Place(row)
	local dim = not e.online
	local icon = row.name.icon
	icon:SetTexture(IconOf(e))
	icon:SetDesaturated(dim)
	icon:SetAlpha(dim and DIM or 1)
	local text = e.shown
	if e.bnet and e.tag and e.tag ~= e.shown then text = text .. "  " .. T.Paint("textMuted", e.tag) end
	row.name.text:SetText(text .. StatusTag(e.status))
	if e.class then
		local r, g, b = F.ClassColor(e.class)
		row.name.text:SetTextColor(r, g, b, dim and DIM or 1)
	else
		Tone(row.name.text, "text", dim)
	end
	row.level:SetText(e.level > 0 and e.level or "")
	Tone(row.level, "text", dim)
	row.where:SetText(WhereText(e))
	Tone(row.where, (e.online and e.here) and "text" or "textMuted", dim)
	row.note:SetText(e.note)
	Tone(row.note, "textMuted", dim)
end

local function SelectFriend(key)
	P.selected = key
	P.list:Refresh()
	ShowCard()
end

local function ClickFriend(row, e, button)
	if not e or e.header then return end
	if button == "RightButton" then
		OpenMenu(row, e)
		return
	end
	T.Play("click")
	SelectFriend(P.selected ~= e.key and e.key or nil)
end

-- The card of the selected friend (hidden when none, or gone from the list): the list then stops
-- at its left (UI.DetailCard).
ShowCard = function()
	local card = P.card
	local e = P.selected and ns.Friend(P.selected)
	if not e then P.selected = nil end
	card:Open(e ~= nil)
	if not e then return end
	card.who = Snapshot(e)
	card.icon:SetTexture(IconOf(e))
	card.name:SetText(e.shown)
	if e.class then card.name:SetTextColor(F.ClassColor(e.class)) else card.name:SetTextColor(T.RGBA("text")) end
	card.sub:SetText(SubText(e))
	card.kind:SetText(e.bnet and ((e.tag and e.tag ~= e.shown) and e.tag or L.FRN_BNET_FRIEND) or L.FRN_GAME_FRIEND)
	card.kind:SetTextColor(T.RGBA("text"))
	card.where:SetText(WhereText(e) .. StatusTag(e.status))
	card.where:SetTextColor(T.RGBA(e.online and "success" or "textMuted"))
	card:SetBlock(card.note, e.note, L.FRN_NOTE_EMPTY)
	local message = e.message or ""
	if message ~= "" then card:SetBlock(card.msg, message) else card:HideBlock(card.msg) end
	card.whisper:SetEnabled(e.online)
	card.party:SetEnabled(ns.CanInvite(e))
	card.links.copyTag:SetShown(e.bnet and e.tag ~= nil)
	card.links.copyName:SetShown(not e.bnet or e.here)
	card:PlaceLinks()
end

-- (from the list's top to the foot, at the right of the page)
local function BuildCard(page)
	local card = UI.DetailCard(page, {list = P.list, top = -(T.size.control + GAP),
		onClose = function() SelectFriend(nil) end})
	card.kind = card:AddLine("Body")
	card.where = card:AddLine("Small")
	card:AddRule()
	card.note = card:AddBlock(L.FRN_NOTE, {L.WIN_EDIT, function() if card.who then ns.EditNote(card.who) end end})
	card.msg = card:AddBlock(L.FRN_BROADCAST)
	-- the foot: copy / remove (links), above them whisper and invite
	card:AddLinks({
		{"copyName", L.FRN_COPY_NAME, function() ns.CopyText(card.who.bnet and card.who.shown or card.who.name) end},
		{"copyTag", L.FRN_COPY_TAG, function() ns.CopyText(card.who.tag) end},
		{"remove", L.FRN_REMOVE, function() ns.Remove(card.who) end},
	})
	card.whisper, card.party = card:AddButtons({L.FRN_WHISPER, function() ns.Whisper(card.who) end},
		{L.FRN_PARTY_INVITE, function() ns.PartyInvite(card.who) end})
	return card
end

local function BuildFriends(page)
	P.search = UI.SearchBox(page, {width = 240, placeholder = L.FRN_SEARCH,
		onChange = function(text)
			P.query = F.Fold(text)
			FillFriends()
		end})
	P.search:SetPoint("TOPLEFT")
	P.offline = UI.Check(page, {label = L.FRN_OFFLINE, tooltip = {L.FRN_OFFLINE, L.FRN_OFFLINE_TIP},
		get = function() return ns.db.offline end,
		onChange = function(value)
			ns.db.offline = value
			FillFriends()
		end})
	P.offline:SetPoint("LEFT", P.search, "RIGHT", PAD, 0)
	P.add = UI.Button(page, {text = L.FRN_ADD, onClick = function() ns.AddFriend() end})
	P.add:SetPoint("TOPRIGHT")
	P.count = UI.Label(page, nil, "Small")
	P.count:SetPoint("RIGHT", P.add, "LEFT", -PAD, 0)

	P.list = UI.List(page, {rowHeight = ROW, spacing = 0, empty = L.FRN_NO_FRIENDS, headers = true,
		build = BuildFriendRow, update = UpdateFriendRow, onClick = ClickFriend,
		selected = function(e) return P.selected ~= nil and P.selected == e.key end})
	P.list:SetPoint("TOPLEFT", P.search, "BOTTOMLEFT", 0, -GAP)
	P.list:SetPoint("BOTTOMRIGHT")
	COLUMNS:Follow(P.list)
	P.card = BuildCard(page)
	page:SetScript("OnShow", function() F.Call(COLUMNS.Refit, COLUMNS, P.list); F.Call(FillFriends) end)
end


--[[ Recent allies page ]]--

local function FillRecent()
	if not (frame and pages.recent:IsShown()) then return end
	local view, query = A.view, A.query
	wipe(view)
	for _, e in ipairs(Recent.list) do
		if not query or query == "" or ns.RecentSearchText(e):find(query, 1, true) then view[#view + 1] = e end
	end
	sort(view, function(a, b)
		if a.online ~= b.online then return a.online end
		if a.pinned ~= b.pinned then return a.pinned end
		local wa, wb = a.when or math.huge, b.when or math.huge
		if wa ~= wb then return wa < wb end
		return a.short < b.short
	end)
	A.list:SetData(view)
	local empty = L.FRN_RECENT_EMPTY
	if not ns.RecentOn() then
		empty = L.FRN_RECENT_OFF
	elseif not Recent.ready and #Recent.list == 0 then
		empty = L.FRN_RECENT_LOADING
	end
	A.list:SetEmptyText(#Recent.list == 0 and empty or L.FRN_NO_MATCH)
	A.count:SetText(L.FRN_SHOWING:format(#view, #Recent.list))
end

local function TogetherText(e)
	if e.last == "" then return "" end
	return e.when and (e.last .. "  " .. T.Paint("textMuted", F.Ago(e.when))) or e.last
end

local function RecentTip(owner, e)
	if not e then return end
	GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
	GameTooltip:SetText(e.short, F.ClassColor(e.class))
	local tr, tg, tb = T.RGBA("text")
	local mr, mg, mb = T.RGBA("textMuted")
	if e.level > 0 then GameTooltip:AddLine(L.FRN_LEVEL_CLASS:format(e.level, F.ClassName(e.class)), tr, tg, tb) end
	GameTooltip:AddLine(e.online and (e.zone ~= "" and e.zone or L.FRN_ONLINE) or L.FRN_OFFLINE_ONE, mr, mg, mb)
	if e.last ~= "" then GameTooltip:AddLine(L.FRN_TOGETHER .. ": " .. TogetherText(e), tr, tg, tb, true) end
	if e.note ~= "" then GameTooltip:AddLine(L.FRN_NOTE .. ": " .. e.note, tr, tg, tb, true) end
	GameTooltip:Show()
end

local function RecentMenu(owner, e)
	if not (MenuUtil and MenuUtil.CreateContextMenu) then return end
	local who = {guid = e.guid, name = e.name, short = e.short, note = e.note, online = e.online, pinned = e.pinned,
		bnet = false, shown = e.short}
	MenuUtil.CreateContextMenu(owner, function(_, root)
		root:CreateTitle(who.short)
		if who.online then
			root:CreateButton(L.FRN_WHISPER, function() ns.Whisper(who) end)
			root:CreateButton(L.FRN_PARTY_INVITE, function() ns.PartyInvite(who) end)
		end
		root:CreateButton(L.FRN_ADD_FRIEND, function() ns.SendFriendRequest(who.name) end)
		if ns.CanNoteRecent(who) then root:CreateButton(L.FRN_NOTE, function() ns.EditRecentNote(who) end) end
		root:CreateButton(who.pinned and L.FRN_UNPIN or L.FRN_PIN, function() ns.PinRecent(who, not who.pinned) end)
		root:CreateButton(L.FRN_COPY_NAME, function() ns.CopyText(who.name) end)
	end)
end

local function BuildRecentRow(row)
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
	for _, spec in ipairs({{"level", "Number"}, {"where", "SmallText"}, {"last", "Small"}}) do
		local label = UI.Label(row, nil, spec[2])
		label:SetWordWrap(false)
		row[spec[1]] = label
	end
	row:HookScript("OnEnter", function(self) RecentTip(self, self.fuiData) end)
	row:HookScript("OnLeave", UI.HideTooltip)
end

local function UpdateRecentRow(row, e)
	RECENT_COLUMNS:Place(row)
	local dim = not e.online
	row.name.icon:SetTexture(F.ClassIcon(e.class))
	row.name.icon:SetDesaturated(dim)
	row.name.icon:SetAlpha(dim and DIM or 1)
	local text = e.short .. StatusTag(e.status)
	if e.pinned then text = text .. "  " .. T.Paint("title", L.FRN_PINNED) end
	row.name.text:SetText(text)
	local r, g, b = F.ClassColor(e.class)
	row.name.text:SetTextColor(r, g, b, dim and DIM or 1)
	row.level:SetText(e.level > 0 and e.level or "")
	Tone(row.level, "text", dim)
	row.where:SetText(e.online and e.zone or L.FRN_OFFLINE_ONE)
	Tone(row.where, e.online and "text" or "textMuted", dim)
	row.last:SetText(TogetherText(e))
	Tone(row.last, "text", dim)
end

local function BuildRecent(page)
	A.search = UI.SearchBox(page, {width = 240, placeholder = L.FRN_RECENT_SEARCH,
		onChange = function(text)
			A.query = F.Fold(text)
			FillRecent()
		end})
	A.search:SetPoint("TOPLEFT")
	A.count = UI.Label(page, nil, "Small")
	A.count:SetPoint("RIGHT", page, "TOPRIGHT", 0, -T.size.control / 2) -- (centred on the search's row)
	A.list = UI.List(page, {rowHeight = ROW, spacing = 0, empty = L.FRN_RECENT_LOADING,
		build = BuildRecentRow, update = UpdateRecentRow,
		onClick = function(row, e) if e then RecentMenu(row, e) end end})
	A.list:SetPoint("TOPLEFT", A.search, "BOTTOMLEFT", 0, -GAP)
	A.list:SetPoint("BOTTOMRIGHT")
	RECENT_COLUMNS:Follow(A.list)
	page:SetScript("OnShow", function()
		F.Call(RECENT_COLUMNS.Refit, RECENT_COLUMNS, A.list)
		F.Call(Recent.Read, Recent) -- (asks the server when it has not answered yet)
	end)
end


--[[ Requests page ]]--

local function PaintRequestCount()
	if frame then frame.Tabs:SetCount("requests", #Requests.list) end
end

local function FillRequests()
	PaintRequestCount()
	if not (frame and pages.requests:IsShown()) then return end
	Q.list:SetData(Requests.list)
	Q.list:SetEmptyText(ns.BNetOn() and L.FRN_REQUESTS_EMPTY or L.FRN_REQUESTS_OFF)
	Q.count:SetText(#Requests.list > 0 and #Requests.list or "")
	Q.add:SetShown(ns.BNetOn())
end

local function BuildRequestRow(row)
	row.decline = UI.Button(row, {text = L.FRN_DECLINE, height = T.size.controlSmall,
		onClick = function(self) local e = self:GetParent().fuiData; if e then ns.Decline(e.id) end end})
	row.decline:SetPoint("RIGHT", -SMALL, 0)
	row.accept = UI.Button(row, {text = L.FRN_ACCEPT, height = T.size.controlSmall,
		onClick = function(self) local e = self:GetParent().fuiData; if e then ns.Accept(e.id) end end})
	row.accept:SetPoint("RIGHT", row.decline, "LEFT", -GAP, 0)
	row.when = UI.Label(row, nil, "Small")
	row.when:SetPoint("RIGHT", row.accept, "LEFT", -PAD, 0)
	row.icon = row:CreateTexture(nil, "ARTWORK")
	row.icon:SetSize(ICON, ICON)
	row.icon:SetPoint("LEFT", GAP, 0)
	row.icon:SetTexture(F.media .. BNET_ICON)
	row.text = UI.Label(row, nil, "Body")
	row.text:SetPoint("LEFT", row.icon, "RIGHT", GAP - 2, 0)
	row.text:SetPoint("RIGHT", row.when, "LEFT", -GAP, 0)
	row.text:SetWordWrap(false)
end

local function UpdateRequestRow(row, e)
	row.text:SetText(e.name)
	row.when:SetText(e.when and L.FRN_SENT_AGO:format(F.Ago(e.when)) or "")
end

local function BuildRequests(page)
	Q.add = UI.Button(page, {text = L.FRN_ADD, onClick = function() ns.AddFriend() end})
	Q.add:SetPoint("TOPRIGHT")
	Q.count = UI.Label(page, nil, "Small")
	Q.count:SetPoint("RIGHT", Q.add, "LEFT", -PAD, 0)
	local title = UI.Label(page, L.FRN_TAB_REQUESTS, "SmallTitle")
	title:SetPoint("LEFT", page, "TOPLEFT", SMALL, -T.size.control / 2) -- (centred on the buttons' row)
	Q.list = UI.List(page, {rowHeight = REQUEST_ROW, spacing = 2, empty = L.FRN_REQUESTS_EMPTY,
		build = BuildRequestRow, update = UpdateRequestRow})
	Q.list:SetPoint("TOPLEFT", 0, -(T.size.control + GAP))
	Q.list:SetPoint("BOTTOMRIGHT")
	page:SetScript("OnShow", function() F.Call(FillRequests) end)
end


--[[ Ignored page ]]--

local function FillIgnored()
	if not (frame and pages.ignore:IsShown()) then return end
	local view = I.view
	wipe(view)
	if #Ignored.players > 0 then
		view[#view + 1] = {header = L.FRN_HEAD_IGNORED:format(#Ignored.players)}
		for _, e in ipairs(Ignored.players) do view[#view + 1] = {name = e.name} end
	end
	if #Ignored.blocks > 0 then
		view[#view + 1] = {header = L.FRN_HEAD_BLOCKED:format(#Ignored.blocks)}
		for _, e in ipairs(Ignored.blocks) do view[#view + 1] = {name = e.name, block = e.id} end
	end
	I.list:SetData(view)
	local total = #Ignored.players + #Ignored.blocks
	I.count:SetText(total > 0 and total or "")
end

-- (the headers "Ignored (n)" / "Blocked (n)" are UI.List's: the cells on body)
local function BuildIgnoredRow(row, body)
	row.undo = UI.Link(body, {text = L.FRN_UNIGNORE, onClick = function()
		local e = row.fuiData
		if not e or e.header then return end
		if e.block then ns.Unblock(e.block) else ns.Unignore(e.name) end
	end})
	row.undo:SetPoint("RIGHT", -GAP, 0)
	row.text = UI.Label(body, nil, "Body")
	row.text:SetPoint("LEFT", PAD, 0)
	row.text:SetPoint("RIGHT", row.undo, "LEFT", -GAP, 0)
	row.text:SetWordWrap(false)
end

local function UpdateIgnoredRow(row, e)
	row.text:SetText(e.name)
	row.undo:SetText(e.block and L.FRN_UNBLOCK or L.FRN_UNIGNORE)
end

local function BuildIgnored(page)
	I.add = UI.Button(page, {text = L.FRN_IGNORE_ADD, onClick = function() ns.AddIgnore() end})
	I.add:SetPoint("TOPRIGHT")
	I.count = UI.Label(page, nil, "Small")
	I.count:SetPoint("RIGHT", I.add, "LEFT", -PAD, 0)
	local title = UI.Label(page, L.FRN_TAB_IGNORE, "SmallTitle")
	title:SetPoint("LEFT", page, "TOPLEFT", SMALL, -T.size.control / 2) -- (centred on the buttons' row)
	I.list = UI.List(page, {rowHeight = ROW, spacing = 0, empty = L.FRN_IGNORE_EMPTY, headers = true,
		build = BuildIgnoredRow, update = UpdateIgnoredRow})
	I.list:SetPoint("TOPLEFT", 0, -(T.size.control + GAP))
	I.list:SetPoint("BOTTOMRIGHT")
	page:SetScript("OnShow", function() F.Call(FillIgnored) end)
end


--[[ Pages and side tabs ]]--

local function ShowTab(key)
	if not pages[key] then key = "friends" end
	ns.db.tab = key
	for name, page in pairs(pages) do page:SetShown(name == key) end
	frame.Tabs:Paint(key)
end

local function BuildTabs()
	local specs = {}
	-- (a count under the icon: the friend requests waiting)
	for _, spec in ipairs(TABS) do specs[#specs + 1] = {spec[1], L[spec[2]], spec[3], count = true} end
	frame.Tabs = Kit.OwnSideTabs(frame, specs, ShowTab)
end


--[[ The window ]]--

function ns.ApplyScale()
	if frame then frame:ApplyScale() end
end

local function Build()
	if frame then return end
	frame = UI.Window({name = NAME, store = ns.db.positions, medallion = ns.icon, title = L.FRN_TITLE,
		width = WIDTH, height = HEIGHT, resizable = true, minWidth = MIN_W, minHeight = MIN_H,
		scale = function() return ns.db.scale end,
		titleLink = {text = L.WIN_GAME_WINDOW, tip = L.FRN_GAME_WINDOW_TIP, onClick = function() ns.OpenGameWindow() end},
		onClose = function() ns.SetOpen(false) end})
	BuildHeader()
	BuildTabs()

	local body = CreateFrame("Frame", nil, frame.content)
	body:SetPoint("TOPLEFT", frame.Bar, "BOTTOMLEFT", 0, -GAP)
	body:SetPoint("BOTTOMRIGHT")
	for _, spec in ipairs(TABS) do
		local page = CreateFrame("Frame", nil, body)
		page:SetAllPoints()
		page:Hide()
		pages[spec[1]] = page
	end
	BuildFriends(pages.friends)
	BuildRecent(pages.recent)
	BuildRequests(pages.requests)
	BuildIgnored(pages.ignore)

	frame:HookScript("OnShow", function()
		ns.SetOpen(true)
		F.Call(UpdateTitle)
		F.Call(UpdateBar)
		F.Call(PaintRequestCount)
		ShowTab(ns.db.tab)
	end)
end

ns:On("Friends", function()
	if not (frame and frame:IsShown()) then return end
	F.Call(UpdateTitle)
	F.Call(FillFriends)
end)

ns:On("Recent", function() F.Call(FillRecent) end)
ns:On("Requests", function() F.Call(FillRequests) end)
ns:On("Ignored", function() F.Call(FillIgnored) end)

ns:On("Self", function()
	if frame and frame:IsShown() then F.Call(UpdateBar) end
end)

-- page: the page to show (friends, recent, requests, ignore), or nil for the last one
function ns:Open(page)
	Build()
	if page and pages[page] then ns.db.tab = page end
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
