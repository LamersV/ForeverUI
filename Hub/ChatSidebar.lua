--[[
	Chat sidebar: a column of square buttons on the left of the main chat window (the dock,
	ChatFrame1), outside its box and lined up with its top, where the game had its own column of
	buttons. One more box of the chat's family (ChatSkin.Style: the fill, rim and corner radius of
	the channel bar; the soft gold rim at rest, the window gold while the mouse is over the chat).
	Ghost buttons with the addon's painted icons, from the top:

	  * Friends: the friends online (game and Battle.net) under it; its tooltip names up to ten.
	    A click opens our friends window (Friends/), or the game's when that part is off
	  * Copy: the lines of the dock's selected tab in the copy window (Chat.lua)
	  * Chat shortcuts: the game's own chat menu button (ChatFrameMenuButton: say, party, guild,
	    whisper, emotes, language...), moved here at login, invisible, over our icon. Its menu's
	    entries are the game's code (SetChatTypeAttribute): a menu of ours opening the chat box in
	    a channel would set the box's chat type from addon code, and the macros (/cast, /use)
	    would then be blocked in combat (the note in ChatBar.lua)
	  * Options: the addon's options (click) and the menu with every window (right-click), the
	    Launcher's; the minimap's options button comes hidden while this one is here

	With the sidebar on, the game's social button (QuickJoinToastButton) is hidden: the friends
	button takes its place. The Battle.net toasts stay (ChatAlertFrame).

	The game's chat menu button (Blizzard_ChatFrameBase, Mainline ChatFrameMenuButton.lua): its
	OnShow builds the menu again and checks the chat language, which may write the edit box's
	language. Run by our code, both would be ours: the menu's entries, then every line the player
	sends. So our code never makes it go from hidden to shown:
	  * it is taken at login by ChatFrames.lua's OnLogin (Build, before that module hides the
	    game's column), and only while it and our place are both shown: from shown to shown, its
	    OnShow does not run
	  * not shown yet at login (the chat appears with UPDATE_CHAT_WINDOWS, which may come after
	    PLAYER_LOGIN): our place waits (its icon grey) and so does the game's column, left in
	    place by ChatFrames.lua while the other side buttons go one by one. A hook on its OnShow,
	    run after the game's own OnShow (the game's code showed it), takes it with the same rule,
	    then hides the column as at login (ChatFrames:HideSideButtons). The hook acts once: taken
	    or not, it does nothing after (not taken: the button goes away with the column)
	  * our place not shown at login: it stays hidden and the button where it was
	  * the sidebar and the place are never shown or hidden after login (the option takes a
	    /reload); the HUD's fade changes only their opacity (they are children of the dock)
	  * its own art goes invisible by alpha (never a field written on it: the help tip the game
	    shows on it for a new language stays in sight); our look is under it, lit from hooks on
	    its OnEnter / OnLeave / OnMouseDown / OnMouseUp. It is never clicked or opened from here:
	    the game builds its menu again at PLAYER_ENTERING_WORLD and on language changes
--]]

local _, F = ...
local ns = F.Hub
local T = F.Theme
local Skin = T.Skin
local UI = F.UI

F.AddStrings({
	CHAT_SIDEBAR_FRIENDS = "Friends",
	CHAT_SIDEBAR_ONLINE = "%d online",
	CHAT_SIDEBAR_MORE = "and %d more",
	CHAT_SIDEBAR_FRIENDS_HINT = "Click: friends list",
	CHAT_SIDEBAR_COPY_TIP = "The lines of the selected tab, ready to copy.",
	CHAT_SIDEBAR_MENU = "Chat shortcuts",
	CHAT_SIDEBAR_MENU_TIP = "Say, party, raid, guild, yell, whisper, emotes, language...",
	OPT_CHAT_SIDEBAR = "Sidebar (friends, copy, shortcuts, options)",
	OPT_CHAT_SIDEBAR_TIP = "Buttons on the left of the chat. The game's social button and the options button on the minimap give way to it (the minimap's comes back in Options > General).",
}, {
	CHAT_SIDEBAR_FRIENDS = "Amigos",
	CHAT_SIDEBAR_ONLINE = "%d online",
	CHAT_SIDEBAR_MORE = "e mais %d",
	CHAT_SIDEBAR_FRIENDS_HINT = "Clique: lista de amigos",
	CHAT_SIDEBAR_COPY_TIP = "As linhas da aba selecionada, prontas para copiar.",
	CHAT_SIDEBAR_MENU = "Atalhos do chat",
	CHAT_SIDEBAR_MENU_TIP = "Dizer, grupo, raide, guilda, gritar, sussurrar, emotes, idioma...",
	OPT_CHAT_SIDEBAR = "Barra lateral (amigos, copiar, atalhos, opções)",
	OPT_CHAT_SIDEBAR_TIP = "Botões à esquerda do chat. O botão social do jogo e o botão de opções do minimapa dão lugar a ela (o do minimapa volta em Opções > Geral).",
})
local L = F.L

local ChatSidebar = ns:NewModule("ChatSidebar")

local BUTTON = T.size.controlSmall -- 20: each button, square
local ICON = T.size.icon -- 16
local INSET = 2 -- from the rim to the buttons and between them (as on the channel bar)
local GAP = 2 -- from the chat window's box (as between that box and the input box)
local COUNT = T.space.md -- 12: the line of the friends count, under its button
local MAX_NAMES = 10 -- friends named in the tooltip
local TIP = "ANCHOR_RIGHT" -- tooltips over the chat, beside the column
local ICONS = {
	friends = F.media .. "Media\\Tabs\\social_friends",
	copy = F.media .. "Hub\\Media\\copy",
	menu = F.media .. "Media\\Tabs\\guild_chat",
	options = F.media .. "Hub\\Media\\icon",
}

local settings
local bar -- the column (nil: the option is off)
local count -- the friends count
local menuSlot -- our place under the game's chat menu button (nil: not taken)
local hidden = CreateFrame("Frame") -- the game's social button waits here while the sidebar is on
hidden:Hide()


--[[ Friends ]]--

local function BNetOn()
	local part = F.Friends
	return part and part.BNetOn and part.BNetOn() or false
end

local function OnlineCount()
	local total = 0
	if C_FriendList and C_FriendList.GetNumOnlineFriends then
		total = total + (F.ReadableNumber(C_FriendList.GetNumOnlineFriends()) or 0)
	end
	if BNGetNumFriends and BNetOn() then
		local _, online = BNGetNumFriends()
		total = total + (F.ReadableNumber(online) or 0)
	end
	return total
end

local function ShowCount()
	if not count then return end
	local online = OnlineCount()
	count:SetText(online > 99 and "99+" or online)
	count:SetTextColor(T.RGBA(online > 0 and "text" or "textMuted"))
end

local function UpdateCount()
	ns:Defer("chat-sidebar-friends", ShowCount)
end

-- The colour of a class from its name in the client's language (what the friend lists give).
local classOf -- localized class name -> class file
local function ClassColor(localized)
	if not classOf then
		classOf = {}
		for _, names in ipairs({LOCALIZED_CLASS_NAMES_MALE or {}, LOCALIZED_CLASS_NAMES_FEMALE or {}}) do
			for file, name in pairs(names) do classOf[name] = file end
		end
	end
	local color = localized and RAID_CLASS_COLORS and RAID_CLASS_COLORS[classOf[localized] or ""]
	if color then return color.r, color.g, color.b end
	return T.RGBA("text")
end

-- One friend: the name on the left, the zone / character / game on the right.
local function FriendLine(left, right, r, g, b, rr, rg, rb)
	if not rr then rr, rg, rb = T.RGBA("textMuted") end
	GameTooltip:AddDoubleLine(left, right or "", r, g, b, rr, rg, rb)
end

local function FriendsTooltip(self)
	GameTooltip:SetOwner(self, TIP)
	GameTooltip:SetText(L.CHAT_SIDEBAR_FRIENDS, T.RGBA("title"))
	local mr, mg, mb = T.RGBA("textMuted")
	GameTooltip:AddLine(L.CHAT_SIDEBAR_ONLINE:format(OnlineCount()), mr, mg, mb)
	local named = 0
	-- the game's friends: the name in its class colour, the zone
	if C_FriendList and C_FriendList.GetNumFriends then
		for i = 1, F.ReadableNumber(C_FriendList.GetNumFriends()) or 0 do
			local info = C_FriendList.GetFriendInfoByIndex(i)
			local name = type(info) == "table" and F.Readable(info.connected) == true and F.ReadableText(info.name)
			if name then
				named = named + 1
				if named <= MAX_NAMES then
					local r, g, b = ClassColor(F.ReadableText(info.className))
					FriendLine(name, F.ReadableText(info.area), r, g, b)
				end
			end
		end
	end
	-- Battle.net: the account, the character in its class colour (or the game it is in)
	if BNGetNumFriends and C_BattleNet and C_BattleNet.GetFriendAccountInfo and BNetOn() then
		for i = 1, F.ReadableNumber((BNGetNumFriends())) or 0 do
			local account = C_BattleNet.GetFriendAccountInfo(i)
			local game = type(account) == "table" and type(account.gameAccountInfo) == "table" and account.gameAccountInfo
			if game and F.Readable(game.isOnline) == true then
				named = named + 1
				if named <= MAX_NAMES then
					local name = F.ReadableText(account.accountName) or F.ReadableText(account.battleTag) or "?"
					local character = F.ReadableText(game.characterName)
					local r, g, b = T.RGBA("text")
					if character then
						local cr, cg, cb = ClassColor(F.ReadableText(game.className))
						FriendLine(name, character, r, g, b, cr, cg, cb)
					else
						FriendLine(name, F.ReadableText(game.richPresence) or F.ReadableText(game.clientProgram), r, g, b)
					end
				end
			end
		end
	end
	if named > MAX_NAMES then
		GameTooltip:AddLine(L.CHAT_SIDEBAR_MORE:format(named - MAX_NAMES), mr, mg, mb)
	end
	GameTooltip:AddLine(" ")
	GameTooltip:AddLine(L.CHAT_SIDEBAR_FRIENDS_HINT, mr, mg, mb)
	GameTooltip:Show()
end

local function OpenFriends()
	local part = F.Friends
	if part and part.db and part.db.enabled and part.Toggle then
		part:Toggle()
	elseif ToggleFriendsFrame then
		ToggleFriendsFrame()
	end
end


--[[ Copy and options ]]--

local function Copy()
	local selected = FCFDock_GetSelectedWindow and GENERAL_CHAT_DOCK and FCFDock_GetSelectedWindow(GENERAL_CHAT_DOCK)
	if ns.Chat and ns.Chat.Copy then ns.Chat:Copy(selected or ChatFrame1) end
end

local function Options(self, mouse)
	local launcher = F.Launcher
	if not launcher then return end
	if mouse == "RightButton" then
		launcher:OpenMenu(self)
	else
		launcher:ToggleOptions()
	end
end


--[[ Chat shortcuts: the game's chat menu button over our place ]]--

-- Our place's box and icon, from the state of the game's button over it.
local function PaintSlot(state)
	Skin.SetState(menuSlot, state)
	menuSlot.fuiIcon:SetPoint("CENTER", 0, state == "pressed" and -1 or 0)
end

local function MenuEnter()
	PaintSlot("hover")
	UI.ShowTooltip(menuSlot, L.CHAT_SIDEBAR_MENU, L.CHAT_SIDEBAR_MENU_TIP, TIP)
end

local function MenuLeave()
	PaintSlot("normal")
	if GameTooltip:IsOwned(menuSlot) then GameTooltip:Hide() end
end

local function MenuDown(_, mouse)
	if mouse == "LeftButton" then PaintSlot("pressed") end
	if GameTooltip:IsOwned(menuSlot) then GameTooltip:Hide() end -- (the menu opens there)
end

local function MenuUp(button)
	PaintSlot(button:IsMouseOver() and "hover" or "normal")
end

local function Invisible(...)
	for i = 1, select("#", ...) do
		local texture = select(i, ...)
		if texture then texture:SetAlpha(0) end
	end
end

-- Only from shown to shown (see the header); false: the button stays where it was.
local function TakeMenu(slot)
	local button = ChatFrameMenuButton
	if not (button and button:IsVisible() and slot:IsVisible()) then return false end
	menuSlot = slot
	button:SetParent(slot)
	button:ClearAllPoints()
	button:SetAllPoints(slot)
	button:SetFrameStrata(slot:GetFrameStrata())
	button:SetFrameLevel(slot:GetFrameLevel() + 2)
	Invisible(button:GetNormalTexture(), button:GetPushedTexture(), button:GetHighlightTexture(),
		button:GetDisabledTexture())
	button:HookScript("OnEnter", MenuEnter)
	button:HookScript("OnLeave", MenuLeave)
	button:HookScript("OnMouseDown", MenuDown)
	button:HookScript("OnMouseUp", MenuUp)
	return true
end

-- The button's first OnShow after a login that found it hidden (see the header): once.
local waiting -- our place, while it waits for the button
local function OnMenuShow()
	if not waiting then return end
	local slot = waiting
	waiting = nil
	if TakeMenu(slot) then
		slot.fuiIcon:SetDesaturated(false)
	end
	if ns.ChatFrames and ns.ChatFrames.HideSideButtons then ns.ChatFrames:HideSideButtons(ChatFrame1) end
end

local function Slot()
	local slot = CreateFrame("Frame", nil, bar)
	slot:SetSize(BUTTON, BUTTON)
	Skin.Box(slot, "ghost")
	local icon = slot:CreateTexture(nil, "ARTWORK")
	icon:SetSize(ICON, ICON)
	icon:SetPoint("CENTER")
	icon:SetTexture(ICONS.menu)
	slot.fuiIcon = icon
	Skin.SetState(slot, "normal")
	return slot
end


--[[ The column ]]--

-- The ghost box follows hover and press (UI.Interactive); the painted icon keeps its own
-- colours (untinted) and sinks a pixel while pressed, as the channel bar's labels.
local function OnState(self, state)
	self.fuiIcon:SetVertexColor(1, 1, 1)
	self.fuiIcon:SetPoint("CENTER", 0, state == "pressed" and -1 or 0)
end

local function Button(icon, onClick, rightClick, tooltip)
	local button = UI.IconButton(bar, {icon = icon, size = BUTTON, iconSize = ICON, onClick = onClick,
		rightClick = rightClick, tooltip = tooltip, tooltipAnchor = TIP})
	button.fuiOnState = OnState
	UI.Refresh(button)
	return button
end

-- From the top, INSET apart; the column wraps them.
local function Stack(items)
	local y = -INSET
	for _, item in ipairs(items) do
		item:ClearAllPoints()
		item:SetPoint("TOP", bar, "TOP", 0, y)
		y = y - item:GetHeight() - INSET
	end
	bar:SetSize(BUTTON + INSET * 2, -y)
end

-- On the left of the chat window's box (ChatSkin.lua; the game's background with the skin off),
-- its top on the box's top: anchors, so the column follows the chat's moves and sizes. Beside
-- the game's column when the "hide the buttons" option leaves it there.
local function Place()
	local chat = ChatFrame1
	if not (bar and chat) then return end
	local box = ns.ChatSkin and ns.ChatSkin:WindowBox(chat) or ChatFrame1Background or chat
	local left, dy = box, 0
	local column = not settings.hideButtons and chat.buttonFrame
	if column and column:GetLeft() and column:GetTop() and box:GetTop() then
		left, dy = column, box:GetTop() - column:GetTop()
	end
	bar:ClearAllPoints()
	bar:SetPoint("TOPRIGHT", left, "TOPLEFT", -GAP, dy)
end

-- At login, from ChatFrames.lua's OnLogin, before it hides the game's column (see the header).
function ChatSidebar:Build()
	if bar or not settings.sidebar or not ChatFrame1 then return end
	-- a child of the dock: it fades with the chat (Layout/Fade.lua) and goes where the game takes
	-- the chat while a full screen window is open; the game never hides the dock
	local dock = GeneralDockManager or UIParent
	bar = CreateFrame("Frame", "ForeverHubChatSidebar", dock)
	bar:SetFrameStrata(dock:GetFrameStrata())
	bar:SetClampedToScreen(true)
	bar:SetSize(BUTTON + INSET * 2, BUTTON)
	if ns.ChatSkin and ns.ChatSkin.Style then
		ns.ChatSkin.Style(bar, nil, ChatFrame1)
	else
		Skin.Box(bar, "card")
	end
	Place()

	local items = {}
	local friends = Button(ICONS.friends, OpenFriends)
	friends:HookScript("OnEnter", FriendsTooltip)
	friends:HookScript("OnLeave", GameTooltip_Hide)
	items[#items + 1] = friends
	count = T.Text(bar, "Number")
	count:SetSize(BUTTON + INSET * 2, COUNT)
	count:SetJustifyH("CENTER")
	items[#items + 1] = count
	items[#items + 1] = Button(ICONS.copy, Copy, false, {ns.L.CHAT_COPY, L.CHAT_SIDEBAR_COPY_TIP})
	local slot = Slot()
	if TakeMenu(slot) then
		items[#items + 1] = slot
	elseif ChatFrameMenuButton and slot:IsVisible() then
		-- the button is not shown yet: taken at its first OnShow (see the header)
		waiting = slot
		slot.fuiIcon:SetDesaturated(true)
		ChatFrameMenuButton:HookScript("OnShow", OnMenuShow)
		items[#items + 1] = slot
	else
		slot:Hide() -- (at login, empty: the game's button stays where it was)
	end
	local options = Button(ICONS.options, Options, true)
	options:HookScript("OnEnter", function(self)
		if F.Launcher then F.Launcher:OptionsTooltip(self, TIP) end
	end)
	options:HookScript("OnLeave", GameTooltip_Hide)
	items[#items + 1] = options
	Stack(items)

	-- the friends button takes the game's social button's place
	if QuickJoinToastButton then QuickJoinToastButton:SetParent(hidden) end
end

-- Whether the game's chat menu button is in the sidebar or waited for (ChatFrames.lua leaves it
-- where it is).
function ChatSidebar:HasMenu()
	return menuSlot ~= nil or waiting ~= nil
end

-- Whether the sidebar waits for the button's first OnShow (ChatFrames.lua leaves the main chat's
-- column in place until then).
function ChatSidebar:Waiting()
	return waiting ~= nil
end


--[[ Module ]]--

function ChatSidebar:OnInitialize()
	settings = ns.db.chat
end

-- (after ChatSkin.lua's OnLogin: the chat window's box exists now)
function ChatSidebar:OnLogin()
	self:Build() -- (normally built already, by ChatFrames.lua)
	if not bar then return end
	Place()
	for _, event in ipairs({"PLAYER_ENTERING_WORLD", "FRIENDLIST_UPDATE", "BN_FRIEND_ACCOUNT_ONLINE",
		"BN_FRIEND_ACCOUNT_OFFLINE", "BN_FRIEND_LIST_SIZE_CHANGED", "BN_CONNECTED", "BN_DISCONNECTED"}) do
		ns:RegisterEvent(event, UpdateCount)
	end
	UpdateCount()
	-- the chat settles a moment after login (ChatSkin.lua lays the tabs out then): placed again
	C_Timer.After(1, Place)
end
