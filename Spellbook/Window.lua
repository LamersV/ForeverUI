--[[
	ForeverUI - Spellbook: the window (docs/interfaces/grimorio.html)

	760 x 560, resizable (UI.Window with our medallion: the painted spellbook icon; "Window size" in
	the options). The title bar: "Talents" and "Game window" (UI.Window's titleLink) before the
	close button, each under a secure button that clicks the game's micro button (Cast.lua: the
	secure buttons are never the window's children, they lie over it from UIParent). Two
	pages as bookmarks on the right edge (Kit.OwnSideTabs):
	  * Spells: every spell in one list (Training.NewSpellsPage, Blizzard/Training/All.lua: the
	    game's book shows the same page as "All spells" when this window is off), with its own
	    search, Show and Highest rank only; a click on a row casts (Cast.lua), right-click toggles a
	    pet spell's autocast, a drag puts it on the bars, shift-click links it;
	  * What to train (Training.NewTrainingPage, Blizzard/Training/Tab.lua), with its own search.
	Both have the same rows, headers, scroll bar and empty notice (Blizzard/Training/Rows.lua).
--]]

local _, F = ...
local ns = F.Spellbook
local L = ns.L
local T = F.Theme
local UI = F.UI
local Kit = F.SkinKit
local Training = F.Training

local ipairs, pairs = ipairs, pairs

local NAME = "ForeverUISpellbook"
local WIDTH, HEIGHT = 760, 560
local MIN_W, MIN_H = 560, 420

-- the pages: key, the bookmark's tooltip, its painted icon (the spells' provisional: the 5a tab's,
-- temp/prompts/icons/81-spellbook-all.md)
local TABS = {
	{"spells", "SPB_TAB_SPELLS", "Media\\Tabs\\char_skills"},
	{"training", "TRAINING_TAB", "Media\\Tabs\\spell_training"},
}

local frame
local pages = {} -- key -> {frame, page}


--[[ Pages ]]--

-- the spells page's last tooltip line: what a click does here
local function Hint(item)
	if not Training.CastSpec(item) then return nil end
	if InCombatLockdown() then return L.SPB_HINT_COMBAT end
	if item.autocast ~= nil then return L.SPB_HINT_CAST .. "\n" .. L.SPB_HINT_PET end
	return L.SPB_HINT_CAST
end

local function ShowTab(key)
	if not pages[key] then key = "spells" end
	ns.db.tab = key
	for name, each in pairs(pages) do each.frame:SetShown(name == key) end
	frame.Tabs:Paint(key)
	ns.Cast.Queue() -- (the secure buttons laid again: none over a page hidden)
end

-- the secure buttons back on the window (after combat; on show)
local function Rearm()
	if not (frame and frame:IsShown()) or F:InCombat() then return end
	local spells = pages.spells
	if spells and spells.frame:IsVisible() then ns.Cast.ArmList(spells.page.list, spells.page) end
	ns.Cast.PlaceClickers()
end

ns:On("Rearm", Rearm)

-- the spell the game asked to show (Core.lua): on the spells page, selected
local function ShowFocus()
	local spellID = ns.focus
	if not (spellID and frame and frame:IsShown()) then return end
	ns.focus = nil
	ShowTab("spells")
	F.Call(pages.spells.page.Focus, pages.spells.page, spellID)
end

ns:On("Focus", ShowFocus)


--[[ The window ]]--

function ns.ApplyScale()
	if frame then frame:ApplyScale() end
end

local function BuildTitleLinks()
	local game = frame.fuiTitleLink
	local talents = UI.Link(game:GetParent(), {text = L.SPB_TALENTS, onClick = function() ns.OpenTalents() end})
	talents:SetPoint("RIGHT", game, "LEFT", -T.space.md, 0)
	UI.AttachTooltip(talents, {L.SPB_TALENTS, L.SPB_TALENTS_TIP}, "ANCHOR_BOTTOM")
	frame.fuiTitle:SetPoint("RIGHT", talents, "LEFT", -T.space.md, 0)
	-- (the game's micro buttons, clicked in its own code: Cast.lua, Core.lua)
	ns.Cast.Clicker(talents, function() return _G.TalentMicroButton end)
	ns.Cast.Clicker(game, function() return _G.SpellbookMicroButton end,
		{pre = function() ns.WantGame() end, post = function() ns.GameAsked() end})
end

local function Build()
	if frame then return end
	frame = UI.Window({name = NAME, store = ns.db.positions, medallion = ns.icon, title = L.SPB_TITLE,
		width = WIDTH, height = HEIGHT, resizable = true, minWidth = MIN_W, minHeight = MIN_H,
		scale = function() return ns.db.scale end,
		titleLink = {text = L.WIN_GAME_WINDOW, tip = L.SPB_GAME_WINDOW_TIP, onClick = function() ns.OpenGameWindow() end}})
	ns.Cast.SetWindow(frame) -- (the secure buttons' layer, before the links' buttons)
	BuildTitleLinks()

	local specs = {}
	for _, spec in ipairs(TABS) do specs[#specs + 1] = {spec[1], L[spec[2]], spec[3]} end
	frame.Tabs = Kit.OwnSideTabs(frame, specs, ShowTab)

	for _, spec in ipairs(TABS) do
		local page = CreateFrame("Frame", nil, frame.content)
		page:SetAllPoints()
		page:Hide()
		pages[spec[1]] = {frame = page}
	end
	pages.spells.page = Training.NewSpellsPage(pages.spells.frame, {ownSearch = true, pad = 0,
		title = L.SPB_SPELLS_TITLE, store = function() return ns.db end, hint = Hint,
		onRow = function(row, item, page) ns.Cast.Arm(row, item, page) end})
	pages.training.page = Training.NewTrainingPage(pages.training.frame, {ownSearch = true, pad = 0})

	frame:HookScript("OnShow", function()
		ShowTab(ns.db.tab)
		Rearm()
		ShowFocus()
	end)
	pages.spells.frame:HookScript("OnShow", function() F.Call(Rearm) end)
end

function ns:Open()
	if not ns.db then return end
	Build()
	if frame:IsShown() then
		ShowTab(ns.db.tab)
		ShowFocus()
	else
		frame:Show()
	end
end

function ns:Close()
	if frame then frame:Hide() end
end

function ns:Toggle()
	if frame and frame:IsShown() then ns:Close() else ns:Open() end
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
