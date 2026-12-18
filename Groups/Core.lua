--[[
	ForeverUI - Groups (what was ForeverGroups): saved settings and the helpers every file
	of the group finder shares.

	Events, messages (ns:On/Fire) and deferred calls (ns:Defer(key, func, delay)) are the
	core's (Core/Core.lua), kept apart for this domain; each handler runs on its own, so one
	error no longer stops the others.

	Secret values: in dungeons, raids and encounters most search-result and chat
	fields come back "secret". They can be shown (SetText) but never compared,
	concatenated or used as table keys. Readable() turns them into a fallback so
	every filter and sort fails open instead of erroring.
--]]

local _, F = ...
local ns = F:NewDomain("Groups", {defer = "timer"})
ns.L = F.L -- (every string is in F.L: each file adds its own with F.AddStrings)

F.AddStrings({
	-- general
	SLASH_HELP = "/foui groups: open or close  ·  /foui groups config: settings  ·  /foui groups reset: window position",
}, {
	SLASH_HELP = "/foui groups: abrir ou fechar  ·  /foui groups config: opções  ·  /foui groups reset: posição da janela",
})

ns.name = "ForeverGroups"
ns.title = "|cff4fc3f7Forever|rGroups"
-- our painted icon (a dungeon portal); tools\import_icon_sheets.py makes it
ns.icon = F.media .. "Groups\\Media\\icon"


--[[ Secret values ]]--

local canaccessvalue = canaccessvalue or function() return true end
ns.canaccess = canaccessvalue

ns.Readable = F.Readable

-- A table that can be indexed, else nil. In the chat lockdown the finder's result tables
-- (GetSearchResultInfo, ...PlayerInfo, ...LeaderInfo, ...MemberCounts) come back secret: indexing
-- one is an error, so each is checked once (the value, then its contents) before any field is read.
function ns.ReadableTable(value)
	if F.IsSecret(value) or type(value) ~= "table" then return nil end
	if _G.canaccesstable and not _G.canaccesstable(value) then return nil end
	return value
end


--[[ Saved settings ]]--

ns.defaults = {
	account = {
		askWhisper = true, -- "ask to join" sends the message
		inviteWhisper = true, -- "invite" also whispers the message
		whisperLogSize = 200,
		unreadCounter = true, -- unread whispers on the minimap button
		showAllLevels = false, -- activities outside the player's level too
		showLevelRanges = true, -- "(17 - 24)" after each activity
		markGuild = true,
		markFriends = true,
		playerSort = "newest",
		minimap = {hide = false, angle = 225},
		window = nil, -- the window's place and size, kept by UI.Window (F.SavePoint)
		filters = nil, -- the Filters tab as last searched (see Data.lua)
		category = nil, -- last searched category
		myFilters = {}, -- {name = ..., filters = {...}} in save order
		collapsed = {}, -- filter sections the player folded
	},
	char = {
		messages = {}, -- [language] = {ask = ..., invite = ...}; missing: the default message
		messageLanguage = nil, -- nil: the game's language
	},
}

-- The window's place was its centre's offset from the screen's centre, in UIParent units, and its
-- size ({x, y, width, height}); since 17/12 UI.Window keeps it as every window does (F.SavePoint:
-- {point, relPoint, x, y, width, height}). Moved once: the same centre, the same size.
local function MigrateWindow(db)
	local old = db.window
	if type(old) ~= "table" or type(old[1]) == "string" then return end
	db.window = nil
	if type(old.x) == "number" and type(old.y) == "number" then
		local entry = {"CENTER", "CENTER", old.x, old.y}
		if type(old.width) == "number" and type(old.height) == "number" then
			entry[5], entry[6] = old.width, old.height
		end
		db.window = entry
	end
end

-- After the core opened the saved data (Core/Data.lua registers its handler first).
ns:OnLoad(function()
	local db, char = F:DomainData("groups")
	MigrateWindow(db)
	F.MergeDefaults(db, ns.defaults.account)
	F.MergeDefaults(char, ns.defaults.char)
	ns.db, ns.char = db, char
	ns:Fire("Loaded")
end)

ns:RegisterEvent("PLAYER_LOGIN", function()
	ns:Fire("Login")
end)


--[[ Helpers ]]--

-- (the theme's click, as every other window's buttons)
function ns.PlayClick()
	F.Theme.Play("click")
end

ns.classes = CLASS_SORT_ORDER or {"WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID"}

-- our painted class icon's file (Media/Classes), or nil
function ns.ClassIcon(class)
	return F.ClassIcon(ns.Readable(class, nil))
end

function ns.ClassColor(class)
	class = ns.Readable(class, nil)
	return class and RAID_CLASS_COLORS[class] or nil
end

function ns.ClassName(class)
	return LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[class] or class
end

function ns.Whisper(name, text)
	if not name or not canaccessvalue(name) or not text then return false end
	C_ChatInfo.SendChatMessage(text, "WHISPER", nil, name)
	return true
end

-- (the shared tooltip: gold title, white wrapped body, as everywhere else in the window)
ns.ShowTooltip = F.UI.ShowTooltip


--[[
	Row actions (invite, ask to join, whisper-log invite) share one short
	cooldown, so a double click never sends two invites or two whispers.
--]]

local ACTION_COOLDOWN = 2
local actionButtons = {}
local locked = false

local function PaintLock(button)
	button:SetEnabled(not locked)
	if button.Icon then
		button.Icon:SetDesaturated(locked)
		button.Icon:SetAlpha(locked and 0.5 or 1)
	end
end

function ns.RegisterActionButton(button)
	actionButtons[#actionButtons + 1] = button
	PaintLock(button)
end

function ns.PaintActionButton(button)
	PaintLock(button)
end

-- A small square action button on a row (invite, ask to join), behind the shared cooldown; the
-- row sets button.action. icon: a theme icon name ("plus") or a file of ours (UI.IconButton), or
-- an atlas with atlas = true.
function ns.ActionButton(parent, icon, tooltip, atlas)
	local button = F.UI.IconButton(parent, {icon = icon, atlas = atlas, size = 22, iconSize = 14,
		style = "button", color = "text", sound = false, tooltip = tooltip,
		onClick = function(self) ns.RunAction(self.action) end})
	button:RegisterForClicks("LeftButtonUp")
	button.Icon = button.fuiIcon
	ns.RegisterActionButton(button)
	button:Hide()
	return button
end

-- A text link behind the shared cooldown (its click sound is RunAction's).
function ns.ActionLink(parent, label)
	local link = F.UI.Link(parent, {text = label, sound = false, onClick = function(self) ns.RunAction(self.action) end})
	ns.RegisterActionButton(link)
	return link
end

-- func returns false when nothing was sent, which skips the cooldown.
function ns.RunAction(func)
	if locked or not func then return end
	ns.PlayClick()
	if func() == false then return end
	locked = true
	for i = 1, #actionButtons do PaintLock(actionButtons[i]) end
	C_Timer.After(ACTION_COOLDOWN, function()
		locked = false
		for i = 1, #actionButtons do PaintLock(actionButtons[i]) end
	end)
end


--[[ Command and key binding ]]--

-- The key binding keeps its old name (FOREVERGROUPS_TOGGLE in Bindings.xml), so a key the
-- player set for it still works; it sits under ForeverUI's header (Launcher/Launcher.lua).

function ForeverGroups_Toggle()
	ns:ToggleWindow()
end

-- /foui groups [config | reset | help]
ns:RegisterCommand("groups", function(message)
	local command = (message or ""):lower():match("^%s*(%S*)")
	if command == "config" or command == "options" then
		ns:OpenSettings()
	elseif command == "reset" then
		ns:ResetWindow()
	elseif command == "help" then
		ns:Print(ns.L.SLASH_HELP)
	else
		ns:ToggleWindow()
	end
end, F.L.CMD_GROUPS)
