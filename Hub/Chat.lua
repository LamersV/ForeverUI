--[[
	Chat extras
	  * copy button on every chat window: opens its messages as plain text to copy
	  * web addresses in messages become links; clicking one opens it ready to copy
	  * item links get their icon, item level and the upgrade over what is worn
	  * the character's name and chosen words are colored, with a sound
	  * WoW terms (LFM, LoS, RFC...) become links with their meaning (ChatTerms.lua)
	Messages that are "secret" values in this client are left untouched.
	ChatFrames.lua: link tooltips, short channel names, history, arrows, Alt+click, look.
	ChatBar.lua: buttons to talk in each channel.
--]]

local _, F = ...
local ns = F.Hub
local L = ns.L

F.AddStrings({
	-- /foui commands (the help of each in the command list)
	CMD_COPYCHAT = "Copy the text of the chat window",
	-- chat
	CHAT_COPY_TITLE = "Chat: %s  |cffaaaaaa(Ctrl+C to copy)|r",
	CHAT_LINK_TITLE = "Link  |cffaaaaaa(Ctrl+C to copy)|r",
}, {
	CMD_COPYCHAT = "Copia o texto da janela de chat",
	CHAT_COPY_TITLE = "Chat: %s  |cffaaaaaa(Ctrl+C para copiar)|r",
	CHAT_LINK_TITLE = "Link  |cffaaaaaa(Ctrl+C para copiar)|r",
})

local T = F.Theme
local Skin = T.Skin
local UI = F.UI

local Chat = ns:NewModule("Chat")

local issecretvalue = issecretvalue or function() return false end
local settings
local copy -- copy window, built on first use
local buttons = {}


--[[ Copy window ]]--

local function CreateCopy()
	copy = UI.Window({name = "ForeverHubCopyFrame", store = ns.db.positions, medallion = "Media/Tabs/guild_chat",
		width = 600, height = 420})
	local pad, gap = T.space.md, T.space.sm

	-- the text on a card under the title bar
	local card = CreateFrame("Frame", nil, copy)
	card:SetPoint("TOPLEFT", pad, copy.contentTop)
	card:SetPoint("BOTTOMRIGHT", -pad, pad)
	Skin.Box(card, "card")

	local scroll = UI.ScrollArea(card)
	scroll:SetPoint("TOPLEFT", gap, -gap)
	scroll:SetPoint("BOTTOMRIGHT", -(gap + T.size.scrollBar + 6), gap) -- (the bar sits 6 px right of it)

	-- like the error window: the edit box is the scroll child, with an explicit width
	local edit = CreateFrame("EditBox", nil, scroll)
	scroll:SetScrollChild(edit)
	edit:SetMultiLine(true)
	edit:SetAutoFocus(false)
	edit:SetMaxLetters(0)
	edit:SetFontObject(T.font.Body)
	edit:SetTextColor(T.RGBA("text"))
	edit:SetTextInsets(2, 2, 2, 2)
	edit:SetWidth(copy:GetWidth() - 2 * pad - 2 * gap - T.size.scrollBar - 6)
	edit:SetScript("OnEscapePressed", function() copy:Hide() end)
	edit:SetScript("OnTextChanged", function(self, userInput)
		if userInput then -- read-only
			self:SetText(copy.text)
			self:HighlightText()
		end
	end)
	scroll:HookScript("OnSizeChanged", function(_, width)
		if width and width > 0 then
			edit:SetWidth(width)
		end
	end)

	copy.Edit, copy.Scroll = edit, scroll
end

-- Opens text selected for Ctrl+C. height: window height; toBottom: scroll to the end.
function Chat:OpenCopy(title, text, height, toBottom)
	if not copy then
		CreateCopy()
	end
	copy:SetTitle(title)
	copy:SetHeight(height or 420)
	copy.text = text
	copy:Show()
	copy:Raise() -- above the error window when opened from it
	copy.Edit:SetText(text)
	copy.Edit:SetFocus()
	copy.Edit:HighlightText()
	C_Timer.After(0, function()
		copy.Scroll:SetVerticalScroll(toBottom and copy.Scroll:GetVerticalScrollRange() or 0)
	end)
end


--[[ Chat text ]]--

-- Removes colors, textures and link markup, keeping the visible text.
local function Plain(text)
	text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|cn[^:]*:", ""):gsub("|r", "")
	text = text:gsub("|H.-|h(.-)|h", "%1"):gsub("|T.-|t", ""):gsub("|A.-|a", ""):gsub("|K.-|k", "?")
	return text
end

local function ChatText(chatFrame)
	local lines = {}
	for i = 1, chatFrame:GetNumMessages() do
		local text = chatFrame:GetMessageInfo(i)
		if text and not issecretvalue(text) and type(text) == "string" then
			lines[#lines + 1] = Plain(text)
		end
	end
	return table.concat(lines, "\n")
end

local function CopyChat(chatFrame)
	local name = GetChatWindowInfo and GetChatWindowInfo(chatFrame:GetID()) or chatFrame:GetName()
	Chat:OpenCopy(L.CHAT_COPY_TITLE:format(name or ""), ChatText(chatFrame), nil, true)
end

-- The lines of a chat window in the copy window (the chat's sidebar: the dock's selected tab).
function Chat:Copy(chatFrame)
	CopyChat(chatFrame or ChatFrame1)
end


--[[ Copy buttons ]]--

local REST_ALPHA = 0.35 -- dim until the mouse is over it

local function CreateButton(chatFrame)
	-- the addon's painted icon (the chat sidebar's too), in its own colours ("text": nearly untinted)
	local button = UI.IconButton(chatFrame, {icon = F.media .. "Hub\\Media\\copy", color = "text",
		size = 18, iconSize = 14, onClick = function() CopyChat(chatFrame) end})
	button:SetPoint("TOPRIGHT", chatFrame, "TOPRIGHT", -2, -2)
	button:SetFrameLevel(chatFrame:GetFrameLevel() + 5)
	button:SetAlpha(REST_ALPHA)
	UI.AttachTooltip(button, L.CHAT_COPY, "ANCHOR_LEFT")
	button:HookScript("OnEnter", function(self) self:SetAlpha(1) end)
	button:HookScript("OnLeave", function(self) self:SetAlpha(REST_ALPHA) end)
	buttons[#buttons + 1] = button
end

-- Copy buttons on the windows that have none yet (tabs opened later too).
local hasButton = {}
function Chat:AddButtons()
	for _, chatFrame in ipairs(ns:ChatWindows()) do
		if not hasButton[chatFrame] then
			hasButton[chatFrame] = true
			CreateButton(chatFrame)
		end
	end
	self:Refresh()
end

function Chat:Refresh()
	for _, button in ipairs(buttons) do
		button:SetShown(settings.copyButton)
	end
end


--[[ Web links ]]--

local LINK_COLOR = T.Hex("accent")

local function Link(url)
	return ("%s|Haddon:ForeverHub:url:%s|h[%s]|h|r"):format(LINK_COLOR, url, url)
end

local function LinkWord(word)
	if word:find("|", 1, true) then return end -- already markup (item links, colors)
	if word:match("^https?://%S+") or word:match("^www%.%S+%.%S+") or word:match("^discord%.gg/%S+") then
		return Link(word)
	end
end

-- Messages without anything that looks like an address (nearly all) skip the word by word pass.
local function Linkify(text)
	if text:find("://", 1, true) or text:find("www.", 1, true) or text:find("discord.gg/", 1, true) then
		return (text:gsub("(%S+)", LinkWord))
	end
	return text
end


--[[ Item links: icon, item level and upgrade ]]--

local GetItemIconByID = C_Item.GetItemIconByID or GetItemIcon
local GetDetailedItemLevelInfo = C_Item.GetDetailedItemLevelInfo or GetDetailedItemLevelInfo
local IsEquippableItem = C_Item.IsEquippableItem or IsEquippableItem

-- "[Name]" becomes "icon [Name] (level)", with the upgrade over what is worn after it. The
-- link itself is left as it was: Shift+click pastes it into the chat, and the server
-- checks the names of the links it gets.
local function ItemLink(payload, name)
	local itemID = tonumber(payload:match("^(%d+)"))
	if not itemID then return end
	local icon = GetItemIconByID and GetItemIconByID(itemID)
	local prefix = icon and ("|T%s:0|t"):format(icon) or ""
	local level, upgrade = "", ""
	local item = "item:" .. payload
	if IsEquippableItem and IsEquippableItem(itemID) then
		local value = GetDetailedItemLevelInfo and GetDetailedItemLevelInfo(item)
		if type(value) == "number" and value > 1 then
			level = (" (%d)"):format(value)
		end
		local Upgrade = ns.Upgrade
		if Upgrade and Upgrade.Compare then
			local ok, result = pcall(Upgrade.Compare, Upgrade, item)
			-- not "ok and Format()": "and" would keep only the text, without the color
			local text, r, g, b
			if ok then
				text, r, g, b = Upgrade:Format(result)
			end
			if text and text ~= "=" and r then
				upgrade = (" |cff%02x%02x%02x%s|r"):format(r * 255, g * 255, b * 255, text)
			end
		end
	end
	return ("%s|Hitem:%s|h[%s]|h%s%s"):format(prefix, payload, name, level, upgrade)
end

local function EnrichItems(text)
	if not text:find("|Hitem:", 1, true) then return text end
	return (text:gsub("|Hitem:([^|]+)|h%[(.-)%]|h", ItemLink))
end


--[[ Highlight: the character's name and chosen words ]]--

local HIGHLIGHT_REPLACE = T.Hex("warning") .. "%0|r" -- gsub replacement: the match, colored
local HIGHLIGHT_EVENTS = {
	CHAT_MSG_SAY = true, CHAT_MSG_YELL = true, CHAT_MSG_PARTY = true, CHAT_MSG_PARTY_LEADER = true,
	CHAT_MSG_RAID = true, CHAT_MSG_RAID_LEADER = true, CHAT_MSG_RAID_WARNING = true, CHAT_MSG_GUILD = true,
	CHAT_MSG_OFFICER = true, CHAT_MSG_CHANNEL = true, CHAT_MSG_INSTANCE_CHAT = true,
	CHAT_MSG_INSTANCE_CHAT_LEADER = true,
}
local TERM_EVENTS = {CHAT_MSG_WHISPER = true, CHAT_MSG_WHISPER_INFORM = true, CHAT_MSG_BN_WHISPER = true,
	CHAT_MSG_BN_WHISPER_INFORM = true}
for event in pairs(HIGHLIGHT_EVENTS) do TERM_EVENTS[event] = true end
local patterns = {} -- a pattern for each word, letters in either case
local playerName

-- Letters match in either case (accented letters as written); magic characters are escaped.
local function Caseless(word)
	word = word:gsub("%p", "%%%0")
	return (word:gsub("%a", function(c) return "[" .. c:lower() .. c:upper() .. "]" end))
end

-- Whole words only ("Al" is not found in "all"); accented letters count as letters. An edge
-- that is not a letter (C++) has no boundary to keep.
local LETTER = "[%w\128-\255]"
local function Word(word)
	local pattern = Caseless(word)
	if word:sub(1, 1):find(LETTER) then pattern = "%f[%w\128-\255]" .. pattern end
	if word:sub(-1):find(LETTER) then pattern = pattern .. "%f[^%w\128-\255]" end
	return pattern
end

function Chat:UpdateKeywords()
	wipe(patterns)
	playerName = UnitName("player")
	if playerName and not issecretvalue(playerName) then
		patterns[#patterns + 1] = Word(playerName)
	end
	for word in (settings.keywords or ""):gmatch("[^,;]+") do
		word = strtrim(word)
		if #word >= 2 then
			patterns[#patterns + 1] = Word(word)
		end
	end
end

local hit
local function Mark(segment)
	for i = 1, #patterns do
		local count
		segment, count = segment:gsub(patterns[i], HIGHLIGHT_REPLACE)
		if count > 0 then hit = true end
	end
	return segment
end

-- Words are changed only outside links, icons and color codes, which they would break:
-- func gets each plain stretch of text.
local SKIP = {"|H.-|h.-|h", "|T.-|t", "|A.-|a", "|K.-|k", "|c%x%x%x%x%x%x%x%x", "|cn[^:]*:", "|r"}
local parts = {}
local function OutsideMarkup(text, func)
	if not text:find("|", 1, true) then return func(text) end
	wipe(parts)
	local position = 1
	while true do
		local first, last
		for _, pattern in ipairs(SKIP) do
			local s, e = text:find(pattern, position)
			if s and (not first or s < first) then first, last = s, e end
		end
		if not first then
			parts[#parts + 1] = func(text:sub(position))
			break
		end
		parts[#parts + 1] = func(text:sub(position, first - 1))
		parts[#parts + 1] = text:sub(first, last)
		position = last + 1
	end
	return table.concat(parts)
end

local function Highlight(text)
	local any = false
	for i = 1, #patterns do
		if text:find(patterns[i]) then any = true break end
	end
	if not any then return text, false end
	hit = false
	return OutsideMarkup(text, Mark), hit
end

local lastSound = 0
local function Alert()
	if not settings.highlightSound or GetTime() - lastSound < 2 then return end
	lastSound = GetTime()
	PlaySound(SOUNDKIT and SOUNDKIT.MAP_PING or 3175, "Master")
end

-- A line of this character's own. By the line's GUID: on this server the chat writes "Name
-- Surname" and UnitName gives only the first name (ChatNames.lua). By the name without a GUID.
local function IsMe(author, guid)
	if guid and F.me.guid then return guid == F.me.guid end
	if not author or author == "" then return false end
	return Ambiguate(author, "short") == playerName
end


--[[ Message filter ]]--

-- Filters run once per chat window showing the channel: the answer for the last message is
-- kept (and the sound plays once, for a new message only).
local lastIn, lastEvent, lastAuthor, lastOut

local function Process(event, message, author, guid)
	local out, alert = message, false
	if settings.urls then
		out = Linkify(out)
	end
	if settings.itemInfo then
		out = EnrichItems(out)
	end
	if settings.terms and TERM_EVENTS[event] and ns.ChatTerms then
		out = OutsideMarkup(out, ns.ChatTerms.Mark)
	end
	if settings.highlight and #patterns > 0 and HIGHLIGHT_EVENTS[event] and not IsMe(author, guid) then
		out, alert = Highlight(out)
	end
	return out, alert
end

local function Filter(_, event, message, author, ...)
	if issecretvalue(message) or type(message) ~= "string" then
		return false
	end
	local who = not issecretvalue(author) and author or nil
	if message ~= lastIn or event ~= lastEvent or who ~= lastAuthor then
		local alert
		-- (the sender's GUID: the event's 12th value, the 10th after the author)
		lastOut, alert = Process(event, message, who, F.ReadableText((select(10, ...))))
		lastIn, lastEvent, lastAuthor = message, event, who
		if alert then
			Alert()
		end
	end
	if lastOut ~= message then
		return false, lastOut, author, ...
	end
	return false
end

local EVENTS = {
	"CHAT_MSG_SAY", "CHAT_MSG_YELL", "CHAT_MSG_WHISPER", "CHAT_MSG_WHISPER_INFORM", "CHAT_MSG_BN_WHISPER",
	"CHAT_MSG_BN_WHISPER_INFORM", "CHAT_MSG_PARTY", "CHAT_MSG_PARTY_LEADER", "CHAT_MSG_RAID", "CHAT_MSG_RAID_LEADER",
	"CHAT_MSG_RAID_WARNING", "CHAT_MSG_GUILD", "CHAT_MSG_OFFICER", "CHAT_MSG_CHANNEL", "CHAT_MSG_INSTANCE_CHAT",
	"CHAT_MSG_INSTANCE_CHAT_LEADER", "CHAT_MSG_LOOT",
}


--[[ Module ]]--

function Chat:OnInitialize()
	settings = ns.db.chat
end

function Chat:OnLogin()
	self:UpdateKeywords()
	self:AddButtons()

	local addFilter = ChatFrame_AddMessageEventFilter or (ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter)
	if addFilter then
		local tracked = ns:Track("chat:filter", Filter) -- /foui mem
		for _, event in ipairs(EVENTS) do
			addFilter(event, tracked)
		end
	end

	EventRegistry:RegisterCallback("SetItemRef", function(_, link)
		local url = link:match("^addon:ForeverHub:url:(.+)$")
		if url then
			Chat:OpenCopy(L.CHAT_LINK_TITLE, url, 110)
		end
	end, Chat)

	ns:RegisterCommand("copychat", function() CopyChat(SELECTED_CHAT_FRAME or ChatFrame1) end, L.CMD_COPYCHAT)
end
