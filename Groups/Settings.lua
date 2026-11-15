--[[
	Options of the group finder, declared for the options window (Settings/Registry.lua
	explains the rows; Settings/Panel.lua draws them). The minimap button's options are on the
	General page, with the addon's other minimap buttons (Launcher/Launcher.lua).

	Every other option of the old page is here, with the same saved key and the same effect.
--]]

local _, F = ...
local ns = F.Groups
local L = ns.L
local S = F.Settings

local function Languages()
	local list = {}
	for _, code in ipairs(ns.Messages.order) do
		list[#list + 1] = {code, ns.Messages.languages[code].name}
	end
	return list
end

local function Sorts()
	local list = {}
	for _, key in ipairs(ns.Data.playerOrders) do
		list[#list + 1] = {key, L["SORT_" .. key:upper()]}
	end
	return list
end

S:AddPage({key = "groups", title = F.L.PAGE_GROUPS, icon = ns.icon, group = "social", order = 10,
	domain = "groups", db = function() return ns.db end, defaults = ns.defaults.account},
	function(P)
		-- messages, in the language chosen here or at the bottom of the window (per character)
		P:Section(L.SET_MESSAGES)
		P:Choice{label = L.SET_MESSAGE_LANGUAGE, options = Languages,
			get = function() return ns.Data:MessageLanguage() end,
			set = function(code) ns.Data:SetMessageLanguage(code) end}
		local ask = P:Check{"askWhisper", L.SET_ASK_WHISPER, tip = L.SET_ASK_WHISPER_TIP}
		P:Input{label = L.SET_ASK_MESSAGE, parent = ask, width = 560, maxLetters = 255,
			get = function() return ns.Data:AskMessage() end,
			set = function(text) ns.Data:SetMessage("ask", ns.Data:MessageLanguage(), text) end}
		P:Note{L.SET_ASK_PLACEHOLDERS, parent = ask}
		local invite = P:Check{"inviteWhisper", L.SET_INVITE_WHISPER, tip = L.SET_INVITE_WHISPER_TIP}
		P:Input{label = L.SET_INVITE_MESSAGE, parent = invite, width = 560, maxLetters = 255,
			get = function() return ns.Data:InviteMessage() end,
			set = function(text) ns.Data:SetMessage("invite", ns.Data:MessageLanguage(), text) end}
		P:Note{L.SET_INVITE_PLACEHOLDERS, parent = invite}
		P:Note(L.SET_PER_CHARACTER)

		P:Section(L.SET_SEARCH)
		P:Check{"showAllLevels", L.SET_ALL_LEVELS, tip = L.SET_ALL_LEVELS_TIP, apply = function() ns:Fire("LevelsChanged") end}
		P:Check{"showLevelRanges", L.SET_LEVEL_RANGES}
		P:Check{"markGuild", L.SET_MARK_GUILD, apply = function() ns:Fire("SortChanged") end}
		P:Check{"markFriends", L.SET_MARK_FRIENDS, apply = function() ns:Fire("SortChanged") end}
		P:Choice{"playerSort", L.SET_SORT, Sorts, width = 240, apply = function() ns:Fire("SortChanged") end}

		P:Section(L.WHISPERS)
		P:Slider{"whisperLogSize", L.SET_LOG_SIZE, 50, 1000, 50, apply = function() ns.Whispers:Trim() end}
		P:Check{"unreadCounter", L.SET_UNREAD, apply = function() F.Launcher:Refresh() end}

		P:Section(L.SET_INTERFACE)
		P:Button{L.SET_RESET_WINDOW, onClick = function() ns:ResetWindow() end}
		P:Note(L.SET_KEYBIND)
	end)

-- Another language chosen (here or in the window): its messages show.
ns:On("MessageLanguageChanged", function() S:RefreshShown() end)

function ns:OpenSettings()
	F:OpenOptions("groups")
end
