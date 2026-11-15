--[[
	Chat bar: a button for each place to talk (say, yell, party, instance, raid, guild,
	whispers and each joined channel, like General or Trade), on the line of the chat tabs,
	at its right end: one strip of the chat's family of boxes (ChatSkin.Style: the same fill,
	rim, stroke and corner radius as the tab strip, the chat window and the input box; the
	soft gold rim at rest, the window gold while the mouse is over the chat), 20 px tall like
	the tab strip, centered on the tabs' text, its right end on the chat window box's right
	edge. The places are ghost buttons (a soft fill under the mouse and while pressed), all of
	the same width, each with the channel's short name in its color. A click opens a chat tab with only that channel
	(ChatTabs.lua). It does not open the chat box in that channel: see the note above Color.
	Buttons only show where they can be used (party when in a group...).
--]]

local _, F = ...
local ns = F.Hub
local L = ns.L
local T = F.Theme
local Skin = T.Skin
local UI = F.UI

local ChatBar = ns:NewModule("ChatBar")

-- strip height (as tall as the chat's tab strip); space beside each label; rim to buttons
local HEIGHT, PAD, INSET = T.size.controlSmall, 6, 2
local MIN_WIDTH = T.size.iconButton
local settings
local bar
local buttons = {}

-- Fixed places to talk: chat type, short label, when it can be used.
local FIXED = {
	{"SAY", "CHAT_ABBR_SAY"},
	{"YELL", "CHAT_ABBR_YELL"},
	{"PARTY", "CHAT_ABBR_PARTY", function() return IsInGroup(LE_PARTY_CATEGORY_HOME) end},
	{"INSTANCE_CHAT", "CHAT_ABBR_INSTANCE", function() return IsInGroup(LE_PARTY_CATEGORY_INSTANCE) end},
	{"RAID", "CHAT_ABBR_RAID", function() return IsInRaid() end},
	{"GUILD", "CHAT_ABBR_GUILD", function() return IsInGuild() end},
	{"WHISPER", "CHAT_ABBR_WHISPER"},
}

-- No click opens the chat box here: the box's chat type set from addon code is read by the
-- game before every macro line (/cast, /use), and the macros would then be blocked in combat.

local function Color(chatType)
	local info = ChatTypeInfo and ChatTypeInfo[chatType]
	if info then
		return info.r or 1, info.g or 1, info.b or 1
	end
	return T.RGBA("text")
end

-- The label in the channel's color; lighter under the mouse.
local function Paint(button, lighter)
	local r, g, b = button.r, button.g, button.b
	if lighter then
		r, g, b = r + (1 - r) * 0.5, g + (1 - g) * 0.5, b + (1 - b) * 0.5
	end
	button.Text:SetTextColor(r, g, b)
end

local function OnEnter(self)
	GameTooltip:SetOwner(self, "ANCHOR_TOP")
	local r, g, b = T.RGBA("text")
	GameTooltip:SetText(self.title, r, g, b, 1, true)
	if ns.ChatTabs then
		GameTooltip:AddLine(L.CHAT_BAR_TAB, nil, nil, nil, true)
	end
	GameTooltip:Show()
end

local function OnLeave(self)
	GameTooltip:Hide()
end

-- Either button: the chat tab with only this place.
local function OnClick(self)
	if ns.ChatTabs then
		ns.ChatTabs:Open(self.place)
	end
end


--[[ Look: one strip, the places as ghost buttons on it ]]--

-- The ghost box follows hover and press (UI.Interactive); the label lightens under the mouse
-- and sinks a pixel while pressed, as on our buttons.
local function OnState(self, state)
	Paint(self, state == "hover" or state == "pressed")
	self.Text:SetPoint("CENTER", 0, state == "pressed" and -1 or 0)
end

local function GetButton(index)
	local button = buttons[index]
	if button then return button end
	button = CreateFrame("Button", nil, bar)
	button.r, button.g, button.b = T.RGBA("text")
	Skin.Box(button, "ghost")
	button.Text = T.Text(button, "Body")
	button.Text:SetPoint("CENTER", 0, 0)
	button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	button:SetScript("OnClick", OnClick)
	button:SetScript("OnEnter", OnEnter)
	button:SetScript("OnLeave", OnLeave)
	-- (after the scripts above: these hook them)
	button.fuiOnState = OnState
	UI.Interactive(button)
	buttons[index] = button
	return button
end

local function Place(index, label, title, chatType, channel)
	local button = GetButton(index)
	button.chatType, button.channel, button.title = chatType, channel, title
	button.place = channel and ("CHANNEL:" .. channel) or chatType
	button.r, button.g, button.b = Color(channel and ("CHANNEL" .. channel) or chatType)
	button.Text:SetText(label)
	Paint(button, button.fuiHover)
	button:SetHeight(HEIGHT - INSET * 2)
	button:ClearAllPoints()
	if index == 1 then
		button:SetPoint("RIGHT", bar, "RIGHT", -INSET, 0)
	else
		button:SetPoint("RIGHT", buttons[index - 1], "LEFT", 0, 0)
	end
	button:Show()
end

-- All the same width (the widest label); the strip wraps them.
local function Widths(count)
	local width = MIN_WIDTH
	for index = 1, count do
		width = math.max(width, math.ceil(buttons[index].Text:GetStringWidth()) + PAD * 2)
	end
	for index = 1, count do
		buttons[index]:SetWidth(width)
	end
	bar:SetWidth(width * count + INSET * 2)
end

-- On the line of the tabs (centered on their text), its right end on the right of the chat.
local function PlaceBar()
	local chat = ChatFrame1
	if not bar or not chat then return end
	-- the right edge of the chat's box (ChatSkin.lua) or of the game's background
	local edge = ns.ChatSkin and ns.ChatSkin:WindowBox(chat)
	if not (edge and edge:GetRight()) then edge = ChatFrame1Background end
	if not (edge and edge.GetRight and edge:GetRight()) then edge = chat end
	local y = 12
	local tab = ChatFrame1Tab
	local text = tab and (tab.Text or _G[tab:GetName() .. "Text"])
	local _, centerY = (text or tab or chat):GetCenter()
	if tab and centerY and edge:GetTop() then
		y = centerY - edge:GetTop()
	end
	bar:ClearAllPoints()
	bar:SetPoint("RIGHT", edge, "TOPRIGHT", 0, y)
end

-- Joined channels, as {number, name}.
local function Channels()
	local list = {}
	local data = {GetChannelList()}
	for i = 1, #data, 3 do
		local id, name, disabled = data[i], data[i + 1], data[i + 2]
		if type(id) == "number" and type(name) == "string" and not disabled then
			list[#list + 1] = {id, name}
		end
	end
	return list
end

-- Right to left: the joined channels last, so the fixed ones keep their place.
local function Layout()
	if not bar then return end
	local entries = {}
	for _, info in ipairs(FIXED) do
		if not info[3] or info[3]() then
			local chatType = info[1]
			entries[#entries + 1] = {L[info[2]], _G["CHAT_MSG_" .. chatType] or chatType, chatType}
		end
	end
	local short = ns.ChatFrames and ns.ChatFrames.ShortChannel
	for _, channel in ipairs(Channels()) do
		local id, name = channel[1], channel[2]
		local label = short and short(ns.ChatFrames, name) or tostring(id)
		entries[#entries + 1] = {label, ("%d. %s"):format(id, name), "CHANNEL", id}
	end

	local count = #entries
	for index = 1, count do
		local entry = entries[count - index + 1]
		Place(index, entry[1], entry[2], entry[3], entry[4])
	end
	for index = count + 1, #buttons do
		buttons[index]:Hide()
	end
	Widths(count)
	bar:SetShown(settings.channelBar and count > 0)
	PlaceBar()
end

local function Update()
	ns:Defer("chat-bar", Layout)
end

function ChatBar:Refresh()
	if settings.channelBar and not bar then
		self:Create()
	end
	if bar then
		Layout()
	end
end

function ChatBar:Create()
	local dock = GeneralDockManager or ChatFrame1
	if not dock then return end
	bar = CreateFrame("Frame", "ForeverHubChatBar", dock)
	bar:SetSize(10, HEIGHT)
	-- the chat's family look, lit with the dock (ChatSkin.lua loads after this file, before
	-- login)
	if ns.ChatSkin and ns.ChatSkin.Style then
		ns.ChatSkin.Style(bar, nil, ChatFrame1)
	else
		Skin.Box(bar, "card")
	end
	bar:SetFrameStrata(dock:GetFrameStrata())
	Layout()
end


--[[ Module ]]--

function ChatBar:OnInitialize()
	settings = ns.db.chat
end

function ChatBar:OnLogin()
	if settings.channelBar then
		self:Create()
	end
	for _, event in ipairs({"PLAYER_ENTERING_WORLD", "GROUP_ROSTER_UPDATE", "PLAYER_GUILD_UPDATE",
		"CHANNEL_UI_UPDATE", "CHAT_MSG_CHANNEL_NOTICE", "ZONE_CHANGED_NEW_AREA", "UPDATE_CHAT_COLOR"}) do
		pcall(ns.RegisterEvent, ns, event, Update)
	end
end
