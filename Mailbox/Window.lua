--[[
	ForeverUI - Mailbox: the window (docs/interfaces/correio.html)

	820 x 500, resizable (UI.Window with our medallion). The title bar says "Mailbox" and the
	count of letters, "Game window" at its right. The pages are bookmarks on the right edge, as the
	other windows' side tabs: Inbox (Inbox.lua) and Send (Send.lua). It always opens on the
	Inbox, as the game's does; Reply moves to Send.

	Built the first time it opens. While it is open (and only then) it listens to the mail's
	events; nothing here writes on a game frame.
--]]

local _, F = ...
local ns = F.Mailbox
local L = ns.L
local T = F.Theme
local UI = F.UI
local Kit = F.SkinKit

local ipairs, pairs = ipairs, pairs
local max, min = math.max, math.min

local NAME = "ForeverUIMailboxFrame"
local WIDTH, HEIGHT, MIN_W, MIN_H = 820, 500, 720, 420
local PAD = T.space.md

-- the pages as bookmarks: key, string, our painted icon, builder (set by Inbox.lua / Send.lua)
local TABS = {
	{"inbox", "MBX_TAB_INBOX", "Media\\Tabs\\mail_inbox"},
	{"send", "MBX_TAB_SEND", "Media\\Tabs\\mail_send"},
}

local frame
local pages = {}
local builders = {}
ns.pages = pages

-- Inbox.lua and Send.lua give their page's builder: build(page) once, when the window is made.
function ns.Page(key, build)
	builders[key] = build
end


--[[ Title ]]--

local function UpdateTitle()
	local inbox = ns.Inbox
	local text
	if inbox.total > inbox.shown then
		text = L.MBX_COUNT_MORE:format(inbox.shown, inbox.total)
	elseif inbox.shown == 1 then
		text = L.MBX_COUNT_ONE
	else
		text = L.MBX_COUNT:format(inbox.shown)
	end
	frame:SetTitle(L.MBX_TITLE .. "  " .. T.Paint("textMuted", text))
end

local function BuildHeader()
	local game = UI.Link(frame.titleBar, {text = L.MBX_GAME_WINDOW, onClick = function() ns.OpenGameWindow() end})
	game:SetPoint("RIGHT", frame.fuiClose, "LEFT", -PAD, 0)
	UI.AttachTooltip(game, {L.MBX_GAME_WINDOW, L.MBX_GAME_WINDOW_TIP}, "ANCHOR_BOTTOM")
	frame.fuiTitle:SetPoint("RIGHT", game, "LEFT", -PAD, 0)
	frame.fuiTitle:SetWordWrap(false)
end


--[[ Pages and side tabs ]]--

function ns.ShowTab(key)
	if not frame then return end
	if not pages[key] then key = "inbox" end
	ns.tab = key
	for name, page in pairs(pages) do
		if name ~= key then page:Hide() end
	end
	pages[key]:Show()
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
			if ns.tab == self.key and pages[self.key]:IsShown() then return end
			T.Play("tab")
			ns.ShowTab(self.key)
		end)
		frame.Tabs[#frame.Tabs + 1] = tab
		above = tab
	end
end


--[[ Events, only while open ]]--

local function OnInbox()
	ns.ReadSoon()
end

local function OnSendInfo()
	ns:Fire("SendInfo")
end

local function OnSendSuccess()
	ns:Fire("SendDone", true)
end

local function OnFailed()
	ns:Fire("SendDone", false)
end

local function OnMoney()
	ns:Fire("Money")
end

-- the session ended (MailFrame's OnHide closes ours too: this when the event comes first); ours
-- closing stops Take all (Core.lua's ns.Closed)
local function OnClosed()
	ns:Close()
end

local function Listen(on)
	if frame.listening == on then return end
	frame.listening = on
	local fn = on and ns.RegisterEvent or ns.UnregisterEvent
	fn(ns, "MAIL_CLOSED", OnClosed)
	fn(ns, "MAIL_INBOX_UPDATE", OnInbox)
	fn(ns, "MAIL_SEND_INFO_UPDATE", OnSendInfo)
	fn(ns, "MAIL_SEND_SUCCESS", OnSendSuccess)
	fn(ns, "MAIL_FAILED", OnFailed)
	fn(ns, "PLAYER_MONEY", OnMoney)
end


--[[ The window ]]--

function ns.ApplyScale()
	if frame then frame:SetScale(max(0.7, min(tonumber(ns.db.scale) or 1, 1.5))) end
end

local function Build()
	if frame then return end
	frame = UI.Window({name = NAME, store = ns.db.positions, medallion = ns.icon, title = L.MBX_TITLE,
		width = WIDTH, height = HEIGHT, resizable = true, minWidth = MIN_W, minHeight = MIN_H,
		point = {"LEFT", 60, 40},
		onClose = function()
			Listen(false)
			ns.Closed()
		end})
	BuildHeader()
	BuildTabs()
	for _, spec in ipairs(TABS) do
		local page = CreateFrame("Frame", nil, frame.content)
		page:SetAllPoints()
		page:Hide()
		pages[spec[1]] = page
	end
	for _, spec in ipairs(TABS) do
		if builders[spec[1]] then builders[spec[1]](pages[spec[1]]) end
	end
	ns.ApplyScale()

	frame:HookScript("OnShow", function()
		Listen(true)
		F.Call(ns.Inbox.Read, ns.Inbox)
		F.Call(UpdateTitle)
	end)
end

ns:On("Inbox", function()
	if frame and frame:IsShown() then F.Call(UpdateTitle) end
end)

function ns:Open(tab)
	if not ns.AtMailbox() then
		F:Print(L.MBX_NOT_AT_MAILBOX)
		return
	end
	Build()
	if not frame:IsShown() then frame:Show() end
	ns.ShowTab(tab or "inbox")
end

function ns:Close()
	if frame then frame:Hide() end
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
