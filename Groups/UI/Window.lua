--[[
	ForeverGroups: the window

	A ForeverUI window (UI.Window: dark body, gold rim, our title bar), not a Blizzard "UI
	panel", so it can be moved, opened in combat and never closes other windows. Escape
	closes it. A narrow navigation rail on the left (this finder, then Blizzard's own finder
	tabs: create a listing, browse, who list), results in the middle, filters on the right.
	Built on first open.
--]]

local _, F = ...
local ns = F.Groups

F.AddStrings({
	-- general
	WINDOW_RESET = "window position and size reset.",
	COMBAT_BLIZZARD = "Blizzard's Group Finder cannot be opened by an addon in combat.",
	-- side tabs
	TAB_CREATE = "Create listing",
	TAB_BROWSE = "Group browser",
	TAB_WHO = "Who list",
	-- list
	LIST_HINT = "Right-click: menu  ·  Shift-click: whisper",
	-- messages
	MESSAGE_LANGUAGE = "Messages: |cffffffff%s|r",
	MESSAGE_LANGUAGE_TITLE = "Language of the messages",
	MESSAGE_LANGUAGE_TIP = "\"Invite\" and \"Ask to join\" whisper in this language. Click to change.",
}, {
	WINDOW_RESET = "posição e tamanho da janela restaurados.",
	COMBAT_BLIZZARD = "O Localizador de Grupos da Blizzard não pode ser aberto por addon em combate.",
	TAB_CREATE = "Criar anúncio",
	TAB_BROWSE = "Procurar grupos",
	TAB_WHO = "Lista de Quem",
	LIST_HINT = "Clique direito: menu  ·  Shift+clique: sussurrar",
	MESSAGE_LANGUAGE = "Mensagens: |cffffffff%s|r",
	MESSAGE_LANGUAGE_TITLE = "Idioma das mensagens",
	MESSAGE_LANGUAGE_TIP = "\"Convidar\" e \"Pedir para entrar\" sussurram neste idioma. Clique para trocar.",
})

local T = F.Theme
local Skin = T.Skin
local UI = F.UI
local L

local WIDTH, HEIGHT = 1000, 620 -- (the filters, every section open, fit in the card)
local RAIL_WIDTH = 40
local FOOTER = 16 -- the line under the panels: counts, message language, hint
local OWN = "own" -- the rail's item for this window

local window

-- (our painted tab icons, the same the game's finder gets in Blizzard/GroupFinder.lua)
local BLIZZARD_TABS = {
	{tab = 1, icon = F.media .. "Media\\Tabs\\lfg_listing", key = "TAB_CREATE"},
	{tab = 2, icon = F.media .. "Media\\Tabs\\lfg_browse", key = "TAB_BROWSE"},
	{tab = 3, icon = F.media .. "Media\\Tabs\\lfg_who", key = "TAB_WHO"},
}

function ns:OpenBlizzardTab(tab)
	if InCombatLockdown() then
		return ns:Print(L.COMBAT_BLIZZARD)
	end
	if not LFGVanilla_ToggleFrame and GroupFinderVanillaStyle_LoadUI then
		GroupFinderVanillaStyle_LoadUI()
	end
	if LFGVanilla_ToggleFrame then
		LFGVanilla_ToggleFrame(tab)
	end
end


--[[ Position and size ]]--

-- Kept by UI.Window as every window's (ns.db.window, F.SavePoint; the old centre offset is moved
-- once in Core.lua). Restore: the default place and size.
function ns:ResetWindow()
	L = L or ns.L
	if window then
		window:ResetPosition()
	elseif ns.db then
		ns.db.window = nil
	end
	ns:Print(L.WINDOW_RESET)
end


--[[ Build ]]--

-- The rail: this finder (always the chosen one) and Blizzard's tabs, which open its finder.
local function Rail(parent)
	local items = {{OWN, "", ns.icon}}
	for _, info in ipairs(BLIZZARD_TABS) do
		items[#items + 1] = {info.tab, "", info.icon}
	end
	local nav
	nav = UI.SideNav(parent, {items = items, width = RAIL_WIDTH, selected = OWN,
		onSelect = function(key)
			nav:Select(OWN, true)
			if key ~= OWN then ns:OpenBlizzardTab(key) end
		end})
	for index, item in ipairs(nav.fuiItems) do
		local info = BLIZZARD_TABS[index - 1]
		local icon = item.fuiIcon
		icon:ClearAllPoints()
		icon:SetPoint("CENTER")
		icon:SetSize(T.size.controlSmall, T.size.controlSmall)
		UI.AttachTooltip(item, info and L[info.key] or F.L.PAGE_GROUPS)
	end
	return nav
end

local function LanguageLink(parent)
	-- language of the whispers sent by "Invite" and "Ask to join"
	local language = UI.Link(parent, {text = "", onClick = function(self)
		MenuUtil.CreateContextMenu(self, function(_, root)
			root:SetTag("MENU_FOREVERGROUPS_MESSAGE_LANGUAGE")
			for _, code in ipairs(ns.Messages.order) do
				root:CreateRadio(ns.Messages.languages[code].name,
					function(key) return ns.Data:MessageLanguage() == key end,
					function(key) ns.Data:SetMessageLanguage(key) end, code)
			end
		end)
	end})
	local function ShowLanguage()
		local code = ns.Data:MessageLanguage()
		language:SetText(L.MESSAGE_LANGUAGE:format(ns.Messages.languages[code].name))
	end
	ShowLanguage()
	ns:On("MessageLanguageChanged", ShowLanguage)
	UI.AttachTooltip(language, {L.MESSAGE_LANGUAGE_TITLE, L.MESSAGE_LANGUAGE_TIP}, "ANCHOR_TOP")
	return language
end

local function Build()
	L = ns.L
	local frame = UI.Window({name = "ForeverGroupsFrame", title = F.L.PAGE_GROUPS, medallion = "Groups/Media/icon",
		width = WIDTH, height = HEIGHT, resizable = true, minWidth = WIDTH, minHeight = HEIGHT,
		strata = "MEDIUM", store = ns.db, key = "window", point = {"TOP", 0, -116}})
	local content = frame.content

	local rail = Rail(content)
	rail:SetPoint("TOPLEFT")
	local divider = Skin.Line(content, "line", true)
	divider:SetPoint("TOPLEFT", rail, "TOPRIGHT", T.space.sm / 2 + 2, 0)
	divider:SetPoint("BOTTOMLEFT", content, "BOTTOMLEFT", RAIL_WIDTH + T.space.sm / 2 + 2, 0)

	local filters = ns.Filters:Create(content)
	filters:SetPoint("TOPRIGHT")
	filters:SetPoint("BOTTOMRIGHT", 0, FOOTER + T.space.sm)

	local list = ns.List:Create(content)
	list:SetPoint("TOPLEFT", RAIL_WIDTH + T.space.md, 0)
	list:SetPoint("BOTTOMRIGHT", filters, "BOTTOMLEFT", -T.space.md, 0)

	local footer = UI.Label(content, nil, "Small")
	footer:SetPoint("BOTTOMLEFT", RAIL_WIDTH + T.space.md + T.space.xs, 2)
	list.Footer = footer

	local hint = UI.Label(content, L.LIST_HINT, "Small")
	hint:SetPoint("BOTTOMRIGHT", -T.space.sm, 2) -- (clear of the resize grip)

	local language = LanguageLink(content)
	language:SetPoint("RIGHT", hint, "LEFT", -T.space.md, 0)

	frame:HookScript("OnShow", function()
		ns.Data:RequestGuildRoster()
		if not ns.Data:EnsureFinder() then ns:Print(L.FINDER_COMBAT) end
	end)
	return frame
end

function ns:ToggleWindow()
	if not ns.db then return end
	window = window or Build()
	window:SetShown(not window:IsShown())
end

function ns:OpenWindow()
	if not ns.db then return end
	window = window or Build()
	window:Show()
end

function ns:IsWindowShown()
	return window and window:IsShown()
end
