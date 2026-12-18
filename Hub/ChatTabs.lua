--[[
	Chat tabs: a tab of the game's own, beside "General" and "Combat Log", that shows only one
	place to talk (party, guild, whispers, a channel...), with its full name.

	The tab is a normal chat window of the game (FCF_OpenNewWindow), set to receive only that
	place; the game keeps it like any other tab (close, rename, move it from its menu).
	It opens already holding what was recently said there: every line written to a chat
	window passes through ChatFrames' AddMessage hook, which hands it here with the event
	the game passed along, and the last lines of each place are kept per window.

	The tab button at the top right of each window opens a menu of places (checked: the tab
	exists); a click on a letter of the chat bar (ChatBar.lua) opens that tab.

	The game's dock is never driven from here: a window selected, shown or closed by addon code
	writes the dock's state (dock.selected, isDirty, the list of docked windows) as addon code,
	and the game's own chain that opens a whisper window reads it (in an instance, with secret
	values: an error). Once a place's tab exists, the chat bar's click on it is the game's own
	click on the real tab (a secure button over the place, ChatBar.lua); the tab's own menu
	closes it. Only a new tab is made from here, with the game's FCF_OpenNewWindow (which
	selects it itself): the game has no flow that makes one from a click without a name typed
	in its own dialog. Otherwise a tab is only pointed at (Point): from the tab button's menu, a
	tab not shown, or a click in combat before the secure button came over the place.
--]]

local _, F = ...
local ns = F.Hub
local L = ns.L
local T = F.Theme
local Skin = T.Skin

local ChatTabs = ns:NewModule("ChatTabs")

F.AddStrings({
	CHATTABS_POINT = "Click this tab to read it",
	CHATTABS_POINT_CLOSE = "Right-click this tab: %s",
	CHATTABS_NOT_SHOWN = "the tab \"%s\" is open but not on the chat now (its window is hidden or minimized).",
	-- /foui commands (the help of each in the command list)
	CMD_CHATTABS = "Chat tabs: what was kept from each place",
	-- chat
	CHAT_TABS_MENU = "Tabs with only one channel",
	CHAT_TABS_BUTTON = "Tab for one channel",
	CHAT_TABS_BUTTON_TIP = "Party, guild, whispers, a channel...: a tab of the game beside General, already holding what was recently said there. Close or rename it from its own menu.",
	CHAT_TABS_FULL = "no room for another chat tab (the game allows 10 windows).",
	CHAT_TABS_DEBUG = "chat tabs: %d lines seen, %d with event (last: %s), %d kept. In this window:",
	TAB_SAY = "Say",
	TAB_YELL = "Yell",
	TAB_PARTY = "Party",
	TAB_INSTANCE = "Instance",
	TAB_RAID = "Raid",
	TAB_GUILD = "Guild",
	TAB_WHISPER = "Whispers",
	CHAT_TAB_CHANNEL = "%s (channel)",
}, {
	CHATTABS_POINT = "Clique nesta aba para ler",
	CHATTABS_POINT_CLOSE = "Clique direito nesta aba: %s",
	CHATTABS_NOT_SHOWN = "a aba \"%s\" está aberta, mas não aparece no chat agora (a janela dela está escondida ou minimizada).",
	CMD_CHATTABS = "Abas do chat: o que foi guardado de cada lugar",
	CHAT_TABS_MENU = "Abas só de um canal",
	CHAT_TABS_BUTTON = "Aba de um canal",
	CHAT_TABS_BUTTON_TIP = "Grupo, guilda, sussurros, um canal...: uma aba do jogo ao lado de Geral, já com o que foi dito recentemente. Feche ou renomeie pelo menu da própria aba.",
	CHAT_TABS_FULL = "não há espaço para outra aba (o jogo permite 10 janelas de chat).",
	CHAT_TABS_DEBUG = "abas do chat: %d linhas vistas, %d com evento (último: %s), %d guardadas. Nesta janela:",
	TAB_SAY = "Dizer",
	TAB_YELL = "Gritar",
	TAB_PARTY = "Grupo",
	TAB_INSTANCE = "Instância",
	TAB_RAID = "Raide",
	TAB_GUILD = "Guilda",
	TAB_WHISPER = "Sussurros",
	CHAT_TAB_CHANNEL = "%s (canal)",
})

local issecretvalue = issecretvalue or function() return false end
local KEEP = 300 -- lines kept per window, of places that have tabs

-- Event -> place. Officer goes with guild, leaders and warnings with their group.
local EVENT_PLACE = {
	CHAT_MSG_SAY = "SAY", CHAT_MSG_YELL = "YELL",
	CHAT_MSG_PARTY = "PARTY", CHAT_MSG_PARTY_LEADER = "PARTY",
	CHAT_MSG_RAID = "RAID", CHAT_MSG_RAID_LEADER = "RAID", CHAT_MSG_RAID_WARNING = "RAID",
	CHAT_MSG_INSTANCE_CHAT = "INSTANCE_CHAT", CHAT_MSG_INSTANCE_CHAT_LEADER = "INSTANCE_CHAT",
	CHAT_MSG_GUILD = "GUILD", CHAT_MSG_OFFICER = "GUILD",
	CHAT_MSG_WHISPER = "WHISPER", CHAT_MSG_WHISPER_INFORM = "WHISPER",
	CHAT_MSG_BN_WHISPER = "WHISPER", CHAT_MSG_BN_WHISPER_INFORM = "WHISPER",
}
-- Channel link of a line ("|Hchannel:PARTY|h") -> place, for lines without an event.
local LINK_PLACE = {PARTY = "PARTY", RAID = "RAID", INSTANCE_CHAT = "INSTANCE_CHAT", GUILD = "GUILD", OFFICER = "GUILD"}

-- Fixed places: place, tab name, the game's message groups it receives.
local FIXED = {
	{"SAY", "TAB_SAY", {"SAY"}},
	{"YELL", "TAB_YELL", {"YELL"}},
	{"PARTY", "TAB_PARTY", {"PARTY", "PARTY_LEADER"}},
	{"INSTANCE_CHAT", "TAB_INSTANCE", {"INSTANCE_CHAT", "INSTANCE_CHAT_LEADER"}},
	{"RAID", "TAB_RAID", {"RAID", "RAID_LEADER", "RAID_WARNING"}},
	{"GUILD", "TAB_GUILD", {"GUILD", "OFFICER"}},
	{"WHISPER", "TAB_WHISPER", {"WHISPER", "BN_WHISPER"}},
}

local buffers = {} -- chat frame -> {lines = {}, first, count}


--[[ Which place a line belongs to ]]--

-- The event among the extra values of AddMessage (r, g, b, chat type id, access id,
-- type id, event...); searched instead of read at a fixed place.
function ChatTabs.EventOf(...)
	for i = 1, math.min(select("#", ...), 10) do
		local value = select(i, ...)
		if type(value) == "string" and not issecretvalue(value) and value:sub(1, 9) == "CHAT_MSG_" then
			return value
		end
	end
end

-- "PARTY", "GUILD", "CHANNEL:2"... or nil.
function ChatTabs.PlaceOf(text, event)
	local readable = type(text) == "string" and not issecretvalue(text)
	if readable and (event == "CHAT_MSG_CHANNEL" or not event) then
		local number = text:match("|Hchannel:[^:|]+:(%d+)|h")
		if number then return "CHANNEL:" .. number end
	end
	if event then return EVENT_PLACE[event] end
	local group = readable and text:match("|Hchannel:([%u_]+)|h")
	return group and LINK_PLACE[group]
end


--[[ Lines kept ]]--

-- Each slot of the ring keeps its table: a full ring writes over the oldest line's (no table made
-- per line). The lines are only read in place (Fill, the /foui chattabs counts).
local function Push(frame, text, r, g, b, place)
	local buffer = buffers[frame]
	if not buffer then
		buffer = {lines = {}, first = 1, count = 0}
		buffers[frame] = buffer
	end
	local index
	if buffer.count < KEEP then
		buffer.count = buffer.count + 1
		index = (buffer.first + buffer.count - 2) % KEEP + 1
	else -- full: the oldest gives its place
		index = buffer.first
		buffer.first = buffer.first % KEEP + 1
	end
	local line = buffer.lines[index]
	if not line then
		line = {}
		buffer.lines[index] = line
	end
	line[1], line[2], line[3], line[4], line[5] = text, r, g, b, place
end

-- Oldest first.
local function Lines(frame)
	local buffer = buffers[frame]
	local index = 0
	return function()
		if not buffer or index >= buffer.count then return end
		index = index + 1
		return buffer.lines[(buffer.first + index - 2) % KEEP + 1]
	end
end

local seen = {lines = 0, events = 0, kept = 0} -- for /foui chattabs

-- Called by ChatFrames for every line written to a chat window.
function ChatTabs:Capture(frame, text, r, g, b, ...)
	if type(text) == "nil" then return end -- (no comparison: the text may be secret)
	local event = ChatTabs.EventOf(r, g, b, ...)
	seen.lines = seen.lines + 1
	if event then
		seen.events, seen.last = seen.events + 1, event
	end
	local place = ChatTabs.PlaceOf(text, event)
	if place then
		seen.kept = seen.kept + 1
		Push(frame, text, r, g, b, place)
	end
end


--[[ Places ]]--

local function Color(chatType)
	local info = ChatTypeInfo and ChatTypeInfo[chatType]
	if info then return info.r or 1, info.g or 1, info.b or 1 end
	return 1, 1, 1
end

-- {place, name, groups, channel, r, g, b}: the fixed places, then the channels joined.
function ChatTabs:Places()
	local list = {}
	for _, entry in ipairs(FIXED) do
		local r, g, b = Color(entry[1])
		list[#list + 1] = {place = entry[1], name = L[entry[2]], groups = entry[3], r = r, g = g, b = b}
	end
	local data = {GetChannelList()}
	for i = 1, #data, 3 do
		local id, name, disabled = data[i], data[i + 1], data[i + 2]
		if type(id) == "number" and type(name) == "string" and not disabled then
			local r, g, b = Color("CHANNEL" .. id)
			list[#list + 1] = {place = "CHANNEL:" .. id, name = name, channel = name, r = r, g = g, b = b}
		end
	end
	return list
end

function ChatTabs:Find(place)
	for _, entry in ipairs(self:Places()) do
		if entry.place == place then return entry end
	end
end


--[[ Tabs ]]--

-- Functions that moved into ChatFrameUtil in newer clients.
local function Run(old, new, ...)
	local func = _G[old] or (ChatFrameUtil and ChatFrameUtil[new])
	if func then
		local ok, result = pcall(func, ...)
		if ok then return result end
	end
end

-- The tabs this addon opened, per character: place -> {window ID, name}. A tab counts only
-- while that window is open with that name (closed, or reused by the game for another).
-- Channel tabs also keep the channel's name ({id, tab name, channel}): its number can change
-- between sessions (joined in another order), and the tab follows the channel, not the number.
local function Rekey(store)
	local moves, placeOf
	for place, saved in pairs(store) do
		if saved[3] then
			if not placeOf then -- channel name -> its place now (read once)
				placeOf = {}
				for _, entry in ipairs(ChatTabs:Places()) do
					if entry.channel then placeOf[entry.channel] = entry.place end
				end
			end
			local now = placeOf[saved[3]]
			if now and now ~= place then
				moves = moves or {}
				moves[#moves + 1] = {place, now}
			end
		end
	end
	if not moves then return end
	-- all taken out first: two channels may have swapped numbers
	for _, move in ipairs(moves) do
		move[3] = store[move[1]]
		store[move[1]] = nil
	end
	for _, move in ipairs(moves) do
		if not store[move[2]] then
			store[move[2]] = move[3]
		elseif not store[move[1]] then
			store[move[1]] = move[3] -- its place is held by another tab: kept where it was
		end
	end
end

-- Under this character's key (the GUID, F:CharKey); the tabs saved under the old "Name-Realm"
-- key move to it the first time they are read. Before login or without the key: tabs of this
-- session only, saved nowhere.
local sessionTabs = {}

local function Opened()
	ns.db.chatTabs = ns.db.chatTabs or {}
	local store = F:CharData(ns.db.chatTabs) or sessionTabs
	Rekey(store)
	return store
end

local function IsOpenWindow(id, name)
	local tabName, _, _, _, _, _, shown, _, docked = GetChatWindowInfo(id)
	return (shown or docked) and (name == nil or tabName == name)
end

local function TabOf(place)
	local saved = Opened()[place]
	if not saved then return end
	local id, name = saved[1], saved[2]
	local frame = _G["ChatFrame" .. id]
	if frame and id > 2 and IsOpenWindow(id, name) then
		return frame
	end
	Opened()[place] = nil
end

-- The channel "General" would share its name with the game's first tab.
local function FreeName(name)
	for i = 1, NUM_CHAT_WINDOWS or 10 do
		if IsOpenWindow(i, name) then
			return L.CHAT_TAB_CHANNEL:format(name)
		end
	end
	return name
end

-- The window's own methods on current clients (the ChatFrame_* globals are only
-- deprecated aliases there); the globals on older ones.
local function FrameCall(frame, method, global, ...)
	if frame[method] then
		return frame[method](frame, ...)
	elseif _G[global] then
		return _G[global](frame, ...)
	end
end

-- Only this place reaches the window.
local function Configure(frame, entry)
	FrameCall(frame, "RemoveAllMessageGroups", "ChatFrame_RemoveAllMessageGroups")
	FrameCall(frame, "RemoveAllChannels", "ChatFrame_RemoveAllChannels")
	for _, group in ipairs(entry.groups or {}) do
		FrameCall(frame, "AddMessageGroup", "ChatFrame_AddMessageGroup", group)
	end
	if entry.channel then
		FrameCall(frame, "AddChannel", "ChatFrame_AddChannel", entry.channel)
	end
end

-- What was recently said there, from the window that kept the most of it.
local function Fill(frame, place)
	local best, most = nil, 0
	for source in pairs(buffers) do
		if source ~= frame then
			local count = 0
			for line in Lines(source) do
				if line[5] == place then count = count + 1 end
			end
			if count > most then best, most = source, count end
		end
	end
	if not best then return end
	for line in Lines(best) do
		if line[5] == place then
			ns.ChatFrames:AddOld(frame, line[1], line[2], line[3], line[4])
		end
	end
	ns.ChatFrames:AddOld(frame, L.CHAT_HISTORY_END, 0.5, 0.5, 0.5)
end

--[[ Pointing at a tab ]]--

-- A cyan glow and rim of ours around the real tab for a few seconds, with a line above it (our
-- own frame over the chat, never a field or a texture on the game's tab); gone at the first
-- click on any tab. A docked tab past the dock's width is in the dock's overflow list: its
-- button is pointed at instead.
local POINT_SECONDS = 4
local pointer, pointerTimer

local function HidePointer()
	if pointerTimer then
		pointerTimer:Cancel()
		pointerTimer = nil
	end
	if pointer then pointer:Hide() end
end

local function Pointer()
	if pointer then return pointer end
	pointer = CreateFrame("Frame", nil, UIParent)
	pointer:SetFrameStrata("HIGH")
	pointer:EnableMouse(false)
	Skin.Glow(pointer, "accent", T.space.sm):Show()
	Skin.Sliced(pointer, "rim", "OVERLAY", 0, "accent"):SetAllPoints()
	pointer.label = T.Text(pointer, "SmallText")
	pointer.label:SetTextColor(T.RGBA("accent"))
	pointer.label:SetPoint("BOTTOMLEFT", pointer, "TOPLEFT", 0, T.space.xs)
	pointer:Hide()
	-- (the game's tab click, read after it ran)
	if FCF_Tab_OnClick then hooksecurefunc("FCF_Tab_OnClick", HidePointer) end
	return pointer
end

local function Point(frame, text)
	local tab = _G[frame:GetName() .. "Tab"]
	local target = tab and tab:IsVisible() and tab
	if not target and frame.isDocked then
		local overflow = GENERAL_CHAT_DOCK and GENERAL_CHAT_DOCK.overflowButton
		target = overflow and overflow:IsVisible() and overflow
	end
	if not target then
		ns:Print(L.CHATTABS_NOT_SHOWN:format(GetChatWindowInfo(frame:GetID()) or "?"))
		return
	end
	local mark = Pointer()
	local outset = Skin.OUTSET
	mark:ClearAllPoints()
	mark:SetPoint("TOPLEFT", target, "TOPLEFT", -outset, outset)
	mark:SetPoint("BOTTOMRIGHT", target, "BOTTOMRIGHT", outset, -outset)
	mark.label:SetText(text or L.CHATTABS_POINT)
	mark:Show()
	if pointerTimer then pointerTimer:Cancel() end
	pointerTimer = C_Timer.NewTimer(POINT_SECONDS, HidePointer)
end

-- Opens the tab of a place, or points at it when it already exists.
function ChatTabs:Open(place)
	local entry = self:Find(place)
	if not entry then return end
	local frame = TabOf(place)
	if frame then
		Point(frame)
		return
	end
	if not FCF_OpenNewWindow then return end
	-- all windows in use: the game would take over the last one and clear it (the same test
	-- as the game's: its built-in windows, like voice transcription in window 3, never count)
	local free = false
	for i = 3, NUM_CHAT_WINDOWS or 10 do
		local window = _G["ChatFrame" .. i]
		if window and not IsOpenWindow(i) and not (IsBuiltinChatWindow and IsBuiltinChatWindow(window)) then
			free = true
			break
		end
	end
	if not free then
		ns:Print(L.CHAT_TABS_FULL)
		return
	end
	local name = entry.channel and FreeName(entry.name) or entry.name
	frame = Run("FCF_OpenNewWindow", "OpenNewWindow", name, true)
	if not (frame and frame.GetID) then
		-- some clients return nothing: the last open window with that name
		frame = nil
		for i = NUM_CHAT_WINDOWS or 10, 3, -1 do
			if IsOpenWindow(i, name) then
				frame = _G["ChatFrame" .. i]
				break
			end
		end
	end
	if not frame then
		ns:Print(L.CHAT_TABS_FULL)
		return
	end
	Opened()[place] = {frame:GetID(), name, entry.channel}
	Configure(frame, entry)
	ns.ChatFrames:SetupAll()
	if ns.Chat.AddButtons then ns.Chat:AddButtons() end
	self:AddButtons()
	Fill(frame, place)
	-- (already the selected tab: FCF_OpenNewWindow docks it selected). The chat bar's secure
	-- button comes over this place now (out of combat): the next click is the tab's own.
	if ns.ChatBar and ns.ChatBar.SyncClicks then ns.ChatBar:SyncClicks() end
end

-- The real tab of a place's window, shown (in the dock, past its width too, or over a window of
-- its own): what the chat bar's secure button clicks (ChatBar.lua). Nil without one.
function ChatTabs:TabButton(place)
	local frame = TabOf(place)
	local tab = frame and _G[frame:GetName() .. "Tab"]
	if tab and tab:IsShown() then return tab end
end

-- Closing is the tab's own menu: the tab is pointed at with the name of the game's menu item.
function ChatTabs:Close(place)
	local frame = TabOf(place)
	if frame then
		Point(frame, L.CHATTABS_POINT_CLOSE:format(CLOSE_CHAT_WINDOW or CLOSE))
	end
end

function ChatTabs:IsOpen(place)
	return TabOf(place) ~= nil
end


--[[ Tab button and menu ]]--

local function Colored(entry)
	return ("|cff%02x%02x%02x%s|r"):format(entry.r * 255, entry.g * 255, entry.b * 255, entry.name)
end

local function OpenMenu(button)
	if not (MenuUtil and MenuUtil.CreateContextMenu) then return end
	MenuUtil.CreateContextMenu(button, function(_, root)
		root:CreateTitle(L.CHAT_TABS_MENU)
		for _, entry in ipairs(ChatTabs:Places()) do
			root:CreateCheckbox(Colored(entry), function() return ChatTabs:IsOpen(entry.place) end,
				function()
					if ChatTabs:IsOpen(entry.place) then
						ChatTabs:Close(entry.place)
					else
						ChatTabs:Open(entry.place)
					end
				end)
		end
	end)
end

local tabButtons = {}

-- Beside the copy button, dim until the mouse is over it.
local function CreateButton(frame)
	-- (the theme's icon button, as the copy button beside it)
	local button = F.UI.IconButton(frame, {icon = "plus", size = 16, iconSize = 10, onClick = OpenMenu})
	button:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -23, -3)
	button:SetFrameLevel(frame:GetFrameLevel() + 5)
	button:SetAlpha(0.35)
	button:HookScript("OnEnter", function(self)
		self:SetAlpha(1)
		GameTooltip:SetOwner(self, "ANCHOR_LEFT")
		GameTooltip:SetText(L.CHAT_TABS_BUTTON)
		GameTooltip:AddLine(L.CHAT_TABS_BUTTON_TIP, nil, nil, nil, true)
		GameTooltip:Show()
	end)
	button:HookScript("OnLeave", function(self)
		self:SetAlpha(0.35)
		GameTooltip:Hide()
	end)
	tabButtons[frame] = button
end

function ChatTabs:AddButtons()
	for _, frame in ipairs(ns:ChatWindows()) do
		if frame ~= ChatFrame2 and not tabButtons[frame] then
			CreateButton(frame)
		end
	end
	self:Refresh()
end

function ChatTabs:Refresh()
	for _, button in pairs(tabButtons) do
		button:SetShown(ns.db.chat.filterButton)
	end
end

function ChatTabs:Debug()
	local frame = SELECTED_CHAT_FRAME or ChatFrame1
	ns:Print(L.CHAT_TABS_DEBUG:format(seen.lines, seen.events, tostring(seen.last), seen.kept))
	local counts = {}
	for line in Lines(frame) do
		counts[line[5]] = (counts[line[5]] or 0) + 1
	end
	for place, count in pairs(counts) do
		print(("  %s: %d"):format(place, count))
	end
end


--[[ Module ]]--

function ChatTabs:OnLogin()
	self:AddButtons()
	ns:RegisterCommand("chattabs", function() ChatTabs:Debug() end, L.CMD_CHATTABS)
end
