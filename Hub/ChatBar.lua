--[[
	Chat bar: a button for each place to talk (say, yell, party, instance, raid, guild,
	whispers and each joined channel, like General or Trade), on the line of the chat tabs,
	at its right end: one strip of the chat's family of boxes (ChatSkin.Style: the same fill,
	rim, stroke and corner radius as the tab strip, the chat window and the input box; the
	soft gold rim at rest, the window gold while the mouse is over the chat), 20 px tall like
	the tab strip, centered on the tabs' text, its right end on the chat window box's right
	edge. The places are ghost buttons (a soft fill under the mouse and while pressed), all of
	the same width, each with the channel's short name in its color. A click opens a chat tab with only that channel
	(ChatTabs.lua); once the tab exists, the click is the game's own click on it (a secure button
	over the place: see "The click" below). It does not open the chat box in that channel: see
	the note above Color. Buttons only show where they can be used (party when in a group...).
--]]

local _, F = ...
local ns = F.Hub
local L = ns.L
local T = F.Theme
local Skin = T.Skin
local UI = F.UI

local ChatBar = ns:NewModule("ChatBar")

F.AddStrings({
	CHATBAR_TAB_MENU = "Right-click: the tab's own menu (rename, close...)",
	-- chat
	CHAT_BAR_TAB = "Click: open a tab with only this channel",
	CHAT_ABBR_WHISPER = "W",
}, {
	CHATBAR_TAB_MENU = "Clique direito: o menu da própria aba (renomear, fechar...)",
	CHAT_BAR_TAB = "Clique: abrir uma aba só deste canal",
	CHAT_ABBR_WHISPER = "S",
})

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

-- clicker: the mouse is on the secure button over this place (its tab exists)
local function ShowTip(self, clicker)
	GameTooltip:SetOwner(self, "ANCHOR_TOP")
	local r, g, b = T.RGBA("text")
	GameTooltip:SetText(self.title, r, g, b, 1, true)
	if ns.ChatTabs then
		GameTooltip:AddLine(L.CHAT_BAR_TAB, nil, nil, nil, true)
	end
	if clicker then
		GameTooltip:AddLine(L.CHATBAR_TAB_MENU, nil, nil, nil, true)
	end
	GameTooltip:Show()
end

local function OnEnter(self)
	ShowTip(self, false)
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


--[[ The click: a secure button over each place that has its tab ]]--

-- Once a place's chat tab exists, a click on the place is the game's own click on that tab: an
-- invisible SecureActionButtonTemplate lies over the place (type "click", clickbutton the real
-- tab: the game's SECURE_ACTIONS.click runs tab:Click(button) in its own code), so the dock's
-- selection is never written by our code (ChatTabs.lua's header). Left button: the tab selected
-- (past the dock's width, the dock scrolls to it: FCFDock_ScrollToSelectedTab); right button:
-- the tab's own menu. Nothing of ours runs on that click (no OnClick, PreClick or hook of it):
-- only its OnEnter and OnLeave are hooked, for the place's hover and tip.
-- These buttons are protected, and a protected frame makes its parents and the frames it is
-- anchored to protected too: so they are children of a holder of ours on UIParent, each placed
-- on UIParent where its place is (the place's rect, read out of combat), never on the bar (a
-- child of the game's dock) or its buttons, which keep being moved, faded and hidden freely.
-- Their attribute, place and visibility change only out of combat (F:RunOutOfCombat), so the
-- bar's own layout waits for the end of combat too (Layout) and the two never part. A place
-- without its tab has none: our button makes the tab (ChatTabs:Open), and the secure one comes
-- over it right after, out of combat (until then, in combat, our click points at the tab).
local holder
local clickers = {} -- index -> secure button over buttons[index]
local placeOf = {} -- secure button -> our button under it

local function ClickerOnEnter(self)
	local button = placeOf[self]
	if not button then return end
	button.fuiHover = true
	UI.Refresh(button)
	ShowTip(button, true)
end

local function ClickerOnLeave(self)
	local button = placeOf[self]
	if not button then return end
	button.fuiHover = false
	UI.Refresh(button)
	GameTooltip:Hide()
end

local function NewClicker(index)
	local clicker = CreateFrame("Button", nil, holder, "SecureActionButtonTemplate")
	clicker:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	clicker:SetAttribute("type", "click")
	clicker:SetAttribute("useOnKeyDown", false) -- (on release, whatever ActionButtonUseKeyDown says)
	clicker:EnableMouse(true)
	clicker:HookScript("OnEnter", ClickerOnEnter)
	clicker:HookScript("OnLeave", ClickerOnLeave)
	clicker:Hide()
	clickers[index] = clicker
	return clicker
end

-- Out of combat only (queued in combat): each place with its tab gets its secure button, on
-- the place's rect turned into UIParent's units; the others' are hidden and let go of the tab.
local function SyncClicks()
	if F:InCombat() then
		F:RunOutOfCombat("hub:chatbar:clicks", SyncClicks)
		return
	end
	if not bar then return end
	if not holder then
		holder = CreateFrame("Frame", "ForeverHubChatBarClicks", UIParent)
		holder:SetAllPoints(UIParent)
	end
	holder:SetFrameStrata(bar:GetFrameStrata())
	holder:SetFrameLevel(bar:GetFrameLevel() + 10) -- (over the places)
	local shown = bar:IsVisible() and true or false
	holder:SetShown(shown)
	local tabs = shown and ns.ChatTabs
	local ratio = UIParent:GetEffectiveScale()
	for index = 1, math.max(#buttons, #clickers) do
		local button, clicker = buttons[index], clickers[index]
		local tab = tabs and button and button:IsShown() and tabs:TabButton(button.place)
		local left, bottom, width, height
		if tab then left, bottom, width, height = button:GetRect() end
		if left and width > 0 then
			clicker = clicker or NewClicker(index)
			placeOf[clicker] = button
			local scale = button:GetEffectiveScale() / ratio
			clicker:SetAttribute("clickbutton", tab)
			clicker:ClearAllPoints()
			clicker:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", left * scale, bottom * scale)
			clicker:SetSize(width * scale, height * scale)
			clicker:Show()
		elseif clicker then
			clicker:Hide()
			clicker:SetAttribute("clickbutton", nil)
		end
	end
end

-- On the next frame (the places' rects settled), coalesced.
local function QueueClicks()
	if bar then ns:Defer("chat-bar-clicks", SyncClicks) end
end

function ChatBar:SyncClicks()
	QueueClicks()
end


-- Right to left: the joined channels last, so the fixed ones keep their place. Out of combat
-- only (queued in combat): the secure buttons over the places must stay on them.
local function Layout()
	if not bar then return end
	if F:InCombat() then
		F:RunOutOfCombat("hub:chatbar:layout", Layout)
		return
	end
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
	QueueClicks()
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
	-- (the secure buttons follow it: hidden with the dock, back with it; out of combat)
	bar:HookScript("OnShow", QueueClicks)
	bar:HookScript("OnHide", QueueClicks)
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
		ns:RegisterEvent(event, Update)
	end
	-- the secure buttons over the places again when a tab opens, closes or is renamed, when the
	-- chat is moved (its drag, Edit Mode) and when the screen's scale changes (read after the
	-- game's functions ran; nothing of theirs is changed)
	for _, name in ipairs({"FCF_OpenNewWindow", "FCF_Close", "FCF_SetWindowName", "FCF_DockFrame",
		"FCF_UnDockFrame", "FCF_SavePositionAndDimensions"}) do
		if _G[name] then hooksecurefunc(name, QueueClicks) end
	end
	if EventRegistry and EventRegistry.RegisterCallback then
		EventRegistry:RegisterCallback("EditMode.Exit", QueueClicks, ChatBar)
	end
	ns:RegisterEvent("UI_SCALE_CHANGED", QueueClicks)
	ns:RegisterEvent("DISPLAY_SIZE_CHANGED", QueueClicks)
end
