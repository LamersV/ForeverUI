--[[
	Chat windows
	  * tooltips when the mouse is over a link (items, spells, quests, achievements...)
	  * short channel names: [2. Trade - City] -> [T], [Party] -> [P]
	  * the last lines of each window come back after /reload and login, and so does
	    what was typed
	  * the arrow keys go through what was typed, without Alt
	  * "/w João Silva text" (a two-word name with accents) becomes a whisper, which this
	    client does not do by itself
	  * Alt+click on a name invites that player
	  * the look of the minimap: dark background and the border of the game's dialogs,
	    the side buttons hidden
	  * Korean, Chinese and Russian lines at the window's font size (see Alphabets below)
	Secret lines (in dungeons and raids) are shown as they come and never saved.
--]]

local _, F = ...
local ns = F.Hub
local L = ns.L

F.AddStrings({
	-- chat
	CHAT_ABBR_PARTY_LEADER = "PL",
	CHAT_ABBR_RAID_LEADER = "RL",
	CHAT_ABBR_RAID_WARNING = "RW",
	CHAT_ABBR_OFFICER = "O",
	CHAT_ABBR_INSTANCE_LEADER = "IL",
}, {
	CHAT_ABBR_PARTY_LEADER = "GrL",
	CHAT_ABBR_RAID_LEADER = "RL",
	CHAT_ABBR_RAID_WARNING = "AR",
	CHAT_ABBR_OFFICER = "O",
	CHAT_ABBR_INSTANCE_LEADER = "IL",
})

local ChatFrames = ns:NewModule("ChatFrames")

local issecretvalue = issecretvalue or function() return false end
local settings
local HISTORY_LINES = 80 -- per window
local TYPED_LINES = 40

local hiddenParent = CreateFrame("Frame")
hiddenParent:Hide()

-- The combat log window (always ChatFrame2) is left as the game draws it.
local function IsCombatLogFrame(frame)
	return frame == _G.COMBATLOG or (frame.GetName and frame:GetName() == "ChatFrame2")
end


--[[ Link tooltips ]]--

local TIP_KINDS = {
	item = true, spell = true, enchant = true, quest = true, achievement = true, talent = true,
	currency = true, instancelock = true, mount = true, transmogappearance = true,
}

local function LinkEnter(frame, link)
	if not settings.tooltips or issecretvalue(link) or type(link) ~= "string" then return end
	local term = link:match("^addon:ForeverHub:term:(.+)$")
	if term and ns.ChatTerms then
		GameTooltip_SetDefaultAnchor(GameTooltip, frame) -- (the tooltip position option, Tooltips.lua)
		ns.ChatTerms:Fill(GameTooltip, term)
		GameTooltip:Show()
		return
	end
	local kind = link:match("^(%a+):")
	if not kind or not TIP_KINDS[kind] then return end
	GameTooltip_SetDefaultAnchor(GameTooltip, frame) -- (the tooltip position option, Tooltips.lua)
	if pcall(GameTooltip.SetHyperlink, GameTooltip, link) then
		GameTooltip:Show()
	else
		GameTooltip:Hide()
	end
end

local function LinkLeave(frame)
	if GameTooltip:IsOwned(frame) then
		GameTooltip:Hide()
	end
end



--[[ Short channel names ]]--

local shortByName -- full channel name ("Party", "Party Leader"...) -> short
local letters = {} -- short -> channel it was given to
local shortByBase = {}

-- First letter of a channel's name (two when another channel took it).
function ChatFrames:ShortChannel(base)
	local short = shortByBase[base]
	if short then return short end
	local first = base:match("^[%z\1-\127\194-\244][\128-\191]*") or base
	short = first:upper()
	if letters[short] and letters[short] ~= base then
		local second = base:match("^[%z\1-\127\194-\244][\128-\191]*([%z\1-\127\194-\244][\128-\191]*)") or ""
		short = first:upper() .. second:lower()
	end
	letters[short] = letters[short] or base
	shortByBase[base] = short
	return short
end

local function BuildShortNames()
	shortByName = {}
	local fixed = {
		{CHAT_MSG_SAY, L.CHAT_ABBR_SAY}, {CHAT_MSG_YELL, L.CHAT_ABBR_YELL},
		{CHAT_MSG_PARTY, L.CHAT_ABBR_PARTY}, {CHAT_MSG_PARTY_LEADER, L.CHAT_ABBR_PARTY_LEADER},
		{CHAT_MSG_RAID, L.CHAT_ABBR_RAID}, {CHAT_MSG_RAID_LEADER, L.CHAT_ABBR_RAID_LEADER},
		{CHAT_MSG_RAID_WARNING, L.CHAT_ABBR_RAID_WARNING}, {CHAT_MSG_GUILD, L.CHAT_ABBR_GUILD},
		{CHAT_MSG_OFFICER, L.CHAT_ABBR_OFFICER}, {CHAT_MSG_INSTANCE_CHAT, L.CHAT_ABBR_INSTANCE},
		{CHAT_MSG_INSTANCE_CHAT_LEADER, L.CHAT_ABBR_INSTANCE_LEADER},
	}
	for _, pair in ipairs(fixed) do
		if type(pair[1]) == "string" then
			shortByName[pair[1]] = pair[2]
			letters[pair[2]] = pair[1]
		end
	end
end

-- "2. Trade - City" -> "T"; "Party" -> "P".
local function Short(name)
	local fixed = shortByName[name]
	if fixed then return fixed end
	local rest = name:match("^%d+%.%s*(.+)$")
	if not rest then return name end
	local base = rest:match("^(.-)%s+%-%s+.+$") or rest
	return ChatFrames:ShortChannel(base)
end

local function ShortLink(prefix, name)
	return prefix .. "[" .. Short(name) .. "]|h"
end

local function Shorten(text)
	if not text:find("|Hchannel:", 1, true) then return text end
	return (text:gsub("(|Hchannel:[^|]*|h)%[([^%]]*)%]|h", ShortLink))
end

-- The chat frame writes every line through AddMessage. Right after, the line just added is
-- rewritten in the frame's own history (short channel names, class icon and level) with
-- TransformMessages, the game's way for addons, which runs as the game's code. AddMessage
-- itself is only hooked: replacing it made the rest of the game's chat handling run as
-- addon code (the whisper reply target, then the macros, blocked in combat).
-- Secret lines pass untouched.
local restoring = false -- history and typed text being put back
local target, rewritten -- the line just added and its new text

-- Every line of the history equal to the one just added (the same text gives the same result;
-- the history is not kept in time order, so "the newest" cannot be told apart).
local function IsTarget(message)
	-- (secret lines cannot be compared)
	return target ~= nil and not issecretvalue(message) and message == target
end

local function Rewrite(_, ...)
	return rewritten, ...
end

local function AfterAddMessage(self, text, ...)
	if issecretvalue(text) or type(text) ~= "string" then
		-- kept for the tabs of one place all the same (they read its place from the event)
		if ns.ChatTabs then ns.ChatTabs:Capture(self, text, ...) end
		return
	end
	local new = text
	if settings.shortChannels then
		new = Shorten(new)
	end
	-- restored history already has them
	if not restoring and ns.ChatNames then
		new = ns.ChatNames.Decorate(new)
	end
	if new ~= text and self.TransformMessages then
		target, rewritten = text, new
		self:TransformMessages(IsTarget, Rewrite)
		target, rewritten = nil, nil
	end
	-- kept with its place (party, guild...) for the tabs of one place
	if ns.ChatTabs then
		ns.ChatTabs:Capture(self, new, ...)
	end
end

local function WrapAddMessage(frame)
	hooksecurefunc(frame, "AddMessage", AfterAddMessage)
end


--[[ History ]]--

-- this character's key (the GUID, F:CharKey; nil while unknown: nothing is saved then); history
-- saved under the old "Name-Realm" key is moved to it when it is restored at login
local function CharacterKey()
	return F:CharKey()
end

local function SaveHistory()
	if not settings.history then return end
	local store = {}
	for i = 1, NUM_CHAT_WINDOWS or 10 do
		local frame = _G["ChatFrame" .. i]
		if frame and not IsCombatLogFrame(frame) and frame.GetNumMessages then
			local lines = {}
			local count = frame:GetNumMessages()
			for index = math.max(1, count - HISTORY_LINES + 1), count do
				local text, r, g, b = frame:GetMessageInfo(index)
				-- not the marker of an earlier restore (it would pile up at each /reload), nor
				-- Battle.net names (|K tokens only mean something in the session that made them)
				if type(text) == "string" and not issecretvalue(text) and text ~= ""
					and text ~= L.CHAT_HISTORY_END and not text:find("|K", 1, true) then
					-- the event, so the tabs of one place know the line after /reload
					local event = ns.ChatTabs and ns.ChatTabs.EventOf(select(5, frame:GetMessageInfo(index)))
					lines[#lines + 1] = {text, r or 1, g or 1, b or 1, event}
				end
			end
			if #lines > 0 then
				store[i] = lines
			end
		end
	end
	local key = CharacterKey()
	if not key then return end
	ns.db.chatHistory = ns.db.chatHistory or {}
	ns.db.chatHistory[key] = store
end

local function RestoreHistory()
	local all = ns.db.chatHistory
	local store = type(all) == "table" and F:AdoptCharData(all)
	if not settings.history then return end
	if type(store) ~= "table" then return end
	restoring = true
	for i, lines in pairs(store) do
		local frame = _G["ChatFrame" .. i]
		if frame and type(lines) == "table" and #lines > 0 then
			for _, line in ipairs(lines) do
				if type(line) == "table" and type(line[1]) == "string" then
					-- the event in the place the game puts it (after chat type, access and type ids)
					frame:AddMessage(line[1], line[2], line[3], line[4], nil, nil, nil, line[5])
				end
			end
			frame:AddMessage(L.CHAT_HISTORY_END, 0.5, 0.5, 0.5)
		end
	end
	restoring = false
end

-- What was typed: kept across sessions, put back in every edit box.
local function SaveTyped(_, text)
	if restoring or not settings.history or type(text) ~= "string" or issecretvalue(text) or text == "" then return end
	local typed = ns.db.chatTyped or {}
	ns.db.chatTyped = typed
	if typed[#typed] ~= text then
		typed[#typed + 1] = text
		while #typed > TYPED_LINES do
			table.remove(typed, 1)
		end
	end
end

local function RestoreTyped(editBox)
	local typed = settings.history and ns.db.chatTyped
	if type(typed) ~= "table" or not editBox.AddHistoryLine then return end
	restoring = true
	for _, text in ipairs(typed) do
		pcall(editBox.AddHistoryLine, editBox, text)
	end
	restoring = false
end


--[[ Arrow keys ]]--

local function ApplyArrows(editBox)
	if settings.arrows and editBox.SetAltArrowKeyMode then
		editBox:SetAltArrowKeyMode(false)
	end
end


--[[ Whisper to a two-word name with accents ]]--

-- The game makes "/w Name Surname text" a whisper in the edit box's ExtractTellTarget
-- (Blizzard_ChatFrameBase, ChatFrameEditBox.lua): it checks the name against its autocomplete and
-- trims words off the end until one matches. On this client a name with letters outside English
-- ("/w João Silva oi") never becomes a whisper: the box keeps the command as text. So once a space
-- follows the second word and the box still holds a whisper command, the whisper is set the way
-- the game's ProcessChatType does (tell target, chat type, the text left, the header). A name in
-- plain English letters is left to the game.

local whisperCommands -- "/W", "/SUSSURRAR"... -> true (the game's own SLASH_ globals, read only)

local function WhisperCommands()
	if whisperCommands then return whisperCommands end
	whisperCommands = {}
	for _, key in ipairs({"WHISPER", "SMART_WHISPER"}) do
		for i = 1, 20 do
			local command = _G["SLASH_" .. key .. i]
			if type(command) ~= "string" then break end
			whisperCommands[command:upper()] = true
		end
	end
	return whisperCommands
end

local function FixWhisper(editBox, userInput)
	if not userInput or not editBox.SetTellTarget or not editBox.SetChatType then return end
	local text = editBox:GetText()
	if issecretvalue(text) or type(text) ~= "string" or text:sub(1, 1) ~= "/" then return end
	local command, first, last, rest = text:match("^(/%S+)%s+(%S+)%s+(%S+)%s(.*)$")
	if not command or not WhisperCommands()[command:upper()] then return end
	local name = first .. " " .. last
	-- (only a name with a letter outside English; a link is never a name)
	if not name:find("[\128-\255]") or name:find("|", 1, true) then return end
	local chatType = "WHISPER"
	if BNet_GetBNetIDAccount and BNet_GetBNetIDAccount(name) then chatType = "BN_WHISPER" end
	editBox:SetTellTarget(name)
	editBox:SetChatType(chatType)
	editBox:SetText(rest)
	if editBox.UpdateHeader then editBox:UpdateHeader() end
end


--[[ Alt+click on a name: invite ]]--

-- Player links never reach the "SetItemRef" callback (only addon links do): the click is read
-- from the chat frame's own hyperlink event. The game also opens a whisper to them on that
-- click; it is left open (Esc closes it): closing it from here would run the chat box's code
-- as addon code, and the macros after it would be blocked in combat.
local function OnHyperlinkClick(_, _, link, _, button)
	if not settings.altInvite or button ~= "LeftButton" or not IsAltKeyDown()
		or IsShiftKeyDown() or IsControlKeyDown() then return end
	if issecretvalue(link) or type(link) ~= "string" then return end
	local name = link:match("^player:([^:]+)")
	if not name or name == "" then return end
	local invite = C_PartyInfo and C_PartyInfo.InviteUnit or InviteUnit
	if invite then
		invite(name)
	end
end


--[[ Look ]]--

-- The buttons beside the chat that the option hides. Not the social button (QuickJoinToastButton:
-- the friends list, the friends online and the quick join toasts): it stays where the game puts
-- it (ChatAlertFrame, anchored over the main chat's button column, which keeps its place while
-- hidden), unless the chat's sidebar takes its place (ChatSidebar.lua). Not the chat menu button
-- either when that sidebar took it or waits for it.
local SIDE_BUTTONS = {"ChatFrameMenuButton", "ChatFrameChannelButton", "ChatFrameToggleVoiceDeafenButton",
	"ChatFrameToggleVoiceMuteButton"}

-- The main chat's column stays while the chat's sidebar waits for the chat menu button in it (not
-- shown at login): the sidebar takes it at its first OnShow, then hides the column here
-- (ChatFrames:HideSideButtons). The other side buttons go one by one meanwhile (OnLogin).
local function HideSideButtons(frame)
	if frame == ChatFrame1 and ns.ChatSidebar and ns.ChatSidebar:Waiting() then return end
	local buttonFrame = frame.buttonFrame or _G[frame:GetName() .. "ButtonFrame"]
	if buttonFrame then
		buttonFrame:SetParent(hiddenParent)
	end
end


--[[ Alphabets ]]--

-- The chat's font (ChatFontNormal, the game's family NumberFont_Shadow_Med) draws a whole line
-- with one member, picked by its letters: a line with one Chinese letter is all drawn in the
-- Chinese face. The window's font size (FCF_SetChatWindowFontSize, and the chat frame's own
-- UPDATE_CHAT_WINDOWS) is written with SetFont, which sizes only the client's alphabet: the
-- Korean and Chinese lines stayed at the family's 13 / 14 and showed smaller than the others.
-- After every SetFont the window gets a family of ours at that size: the file it was given for
-- the client's alphabet, and the game's chat faces for the others, at the heights the game's
-- family gives them next to its 14 (Korean one less).
local CHAT_MEMBERS = {
	{"korean", "Fonts\\2002.TTF", -1},
	{"simplifiedchinese", "Fonts\\ARHei.ttf", 0},
	{"traditionalchinese", "Fonts\\arheiuhk_bd.TTF", 0},
}
local CYRILLIC = {["fonts\\arialn.ttf"] = true, ["fonts\\frizqt___cyr.ttf"] = true} -- files with Russian letters
local chatFamilies, familyCount = {}, 0 -- "file|size|flags" -> family (false: the client could not make it)

local function ChatFamily(file, size, flags)
	local key = file .. "|" .. size .. "|" .. flags
	local family = chatFamilies[key]
	if family ~= nil then return family end
	family = false
	if CreateFontFamily then
		local russian = CYRILLIC[file:lower():gsub("/", "\\")] and file or "Fonts\\FRIZQT___CYR.TTF"
		local members = {
			{alphabet = "roman", file = file, height = size, flags = flags},
			{alphabet = "russian", file = russian, height = size, flags = flags},
		}
		for _, member in ipairs(CHAT_MEMBERS) do
			members[#members + 1] = {alphabet = member[1], file = member[2], height = size + member[3], flags = flags}
		end
		familyCount = familyCount + 1
		local ok, made = pcall(CreateFontFamily, "ForeverUIChatFont" .. familyCount, members)
		if ok and made then
			made:SetShadowColor(0, 0, 0, 1)
			made:SetShadowOffset(1, -1)
			made:SetJustifyH("LEFT")
			family = made
		end
	end
	chatFamilies[key] = family
	return family
end

local function FitAlphabets(frame, file, size, flags)
	if type(file) ~= "string" or type(size) ~= "number" or size <= 0 then return end
	local family = ChatFamily(file, math.floor(size + 0.5), type(flags) == "string" and flags or "")
	if family then frame:SetFontObject(family) end
end

local fitted = {}
local function WatchAlphabets(frame)
	if fitted[frame] or not (frame.SetFont and frame.SetFontObject) then return end
	fitted[frame] = true
	FitAlphabets(frame, frame:GetFont())
	hooksecurefunc(frame, "SetFont", FitAlphabets)
end


--[[ Windows ]]--

local done = {}

local function SetupFrame(frame)
	if done[frame] then return end
	done[frame] = true
	WatchAlphabets(frame)
	frame:HookScript("OnHyperlinkEnter", LinkEnter)
	frame:HookScript("OnHyperlinkLeave", LinkLeave)
	if not IsCombatLogFrame(frame) then
		WrapAddMessage(frame)
	end
	if settings.hideButtons then
		HideSideButtons(frame)
	end
	local editBox = frame.editBox or _G[frame:GetName() .. "EditBox"]
	if editBox and not done[editBox] then
		done[editBox] = true
		ApplyArrows(editBox)
		editBox:HookScript("OnEditFocusGained", ApplyArrows)
		editBox:HookScript("OnTextChanged", FixWhisper)
		if editBox.AddHistoryLine then
			RestoreTyped(editBox)
			hooksecurefunc(editBox, "AddHistoryLine", SaveTyped)
		end
	end
end

local function SetupAll()
	for _, name in ipairs(CHAT_FRAMES or {}) do
		local frame = _G[name]
		if frame then SetupFrame(frame) end
	end
	for i = 1, NUM_CHAT_WINDOWS or 10 do
		local frame = _G["ChatFrame" .. i]
		if frame then SetupFrame(frame) end
	end
end

-- Chat windows opened later (tabs of one place).
function ChatFrames:SetupAll()
	SetupAll()
end

-- A line that was already shown elsewhere: names and channels are not decorated again.
function ChatFrames:AddOld(frame, text, r, g, b)
	restoring = true
	pcall(frame.AddMessage, frame, text, r, g, b)
	restoring = false
end

-- A window's column of side buttons hidden, with the option on (the chat's sidebar, once it has
-- taken the chat menu button out of the main chat's column).
function ChatFrames:HideSideButtons(frame)
	if settings.hideButtons and frame then HideSideButtons(frame) end
end

function ChatFrames:Refresh()
	for frame in pairs(done) do
		if frame.SetAltArrowKeyMode then
			frame:SetAltArrowKeyMode(not settings.arrows)
		end
	end
end


--[[ Module ]]--

function ChatFrames:OnInitialize()
	settings = ns.db.chat
end

function ChatFrames:OnLogin()
	-- the chat's sidebar first (ChatSidebar.lua, a module made after this one): it takes the game's
	-- chat menu button while the game's column still shows it, before SetupAll hides that column
	-- (HideSideButtons), or waits for its first OnShow (the column stays until then). Our code must
	-- never make that button go from hidden to shown: its OnShow checks the chat language and may
	-- write it.
	if ns.ChatSidebar then F.Call(ns.ChatSidebar.Build, ns.ChatSidebar) end -- (an error there stops nothing here)
	BuildShortNames()
	SetupAll()
	RestoreHistory()

	-- whisper windows opened later
	if FCF_OpenTemporaryWindow then
		hooksecurefunc("FCF_OpenTemporaryWindow", function()
			ns:Defer("chat-frames", function()
				SetupAll()
				-- the copy and tab buttons too (the skin hooks the same function)
				if ns.Chat and ns.Chat.AddButtons then ns.Chat:AddButtons() end
				if ns.ChatTabs and ns.ChatTabs.AddButtons then ns.ChatTabs:AddButtons() end
			end)
		end)
	end

	if settings.hideButtons then
		local sidebar = ns.ChatSidebar
		for _, name in ipairs(SIDE_BUTTONS) do
			local button = _G[name]
			-- (not the chat menu button the sidebar took)
			if button and not (name == "ChatFrameMenuButton" and sidebar and sidebar:HasMenu()) then
				button:SetParent(hiddenParent)
			end
		end
	end
	EventRegistry:RegisterCallback("ChatFrame.OnHyperlinkClick", OnHyperlinkClick, ChatFrames)

	ns:RegisterEvent("PLAYER_LOGOUT", SaveHistory)
end
