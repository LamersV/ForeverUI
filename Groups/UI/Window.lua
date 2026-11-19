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
local T = F.Theme
local Skin = T.Skin
local UI = F.UI
local L

local WIDTH, HEIGHT = 1000, 620 -- (the filters, every section open, fit in the card)
local RAIL_WIDTH = 40
local FOOTER = 16 -- the line under the panels: counts, message language, hint
local OWN = "own" -- the rail's item for this window

local window

local BLIZZARD_TABS = {
	{tab = 1, icon = "Interface\\ICONS\\INV_SideTab_GroupFinder_c60", key = "TAB_CREATE"},
	{tab = 2, icon = "Interface\\ICONS\\INV_SideTab_GroupBrowsing_c60", key = "TAB_BROWSE"},
	{tab = 3, icon = "Interface\\ICONS\\INV_SideTab_WhoList_c60", key = "TAB_WHO"},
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


--[[ Position and size (centre offset from the screen centre) ]]--

-- The frame is a child of UIParent: its own coordinates times its scale are UIParent's.
local function SaveGeometry(frame)
	local saved = ns.db.window
	local scale = frame:GetScale()
	local x, y = frame:GetCenter()
	local cx, cy = UIParent:GetCenter()
	if x and cx then
		saved.x, saved.y = x * scale - cx, y * scale - cy
	end
	saved.width, saved.height = frame:GetSize()
end

local function Place(frame)
	local saved = ns.db.window
	local height = HEIGHT + (frame.fuiExtra or 0) -- (the medallion's taller title bar)
	frame:SetSize(math.max(saved.width or WIDTH, WIDTH), math.max(saved.height or height, height))
	FrameUtil.UpdateScaleForFit(frame, 20, 20)
	frame:ClearAllPoints()
	if saved.x and saved.y then
		local scale = frame:GetScale()
		frame:SetPoint("CENTER", UIParent, "CENTER", saved.x / scale, saved.y / scale)
	else
		frame:SetPoint("TOP", UIParent, "TOP", 0, -116)
	end
end

function ns:ResetWindow()
	wipe(ns.db.window)
	if window then Place(window) end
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
		icon:SetSize(20, 20)
		if info then icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end -- (the icons' own border goes)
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
	local frame
	frame = UI.Window({name = "ForeverGroupsFrame", title = F.L.PAGE_GROUPS, medallion = "Groups/Media/icon",
		width = WIDTH, height = HEIGHT, resizable = true, minWidth = WIDTH, minHeight = HEIGHT,
		strata = "MEDIUM",
		onMove = function() SaveGeometry(frame) end,
		onResize = function() SaveGeometry(frame) end,
		onClose = function() SaveGeometry(frame) end})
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
		Place(frame)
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
