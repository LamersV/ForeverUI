--[[
	ForeverUI - the character window's pages of ours: a side tab each under the window's own,
	opening a page of ours laid over the window's panes. Hub/Ledger.lua (the gold ledger),
	Hub/Characters.lua (every character), Map/DungeonTracker.lua (the dungeon runs) and
	Map/Gathering.lua (the gathering places) each declare one:

	  local page = Kit.CharacterPage({key, order, icon = "char_x" (Media/Tabs), title, hint,
	      build = function(frame, content) end,  -- once, the first time it shows: the page's
	                                             -- content under its title and hint
	      refresh = function(frame) end,         -- each time it shows, and page:Refresh()
	      resize = function(frame, width) end})  -- the page's width: the window's 631, or 398
	                                             -- with its right pane collapsed
	  page:Open()      the character window on this page (a command, a button, a link)
	  page:Toggle()    ...or the window closed when it is on this page
	  page:IsOpen(), page:Refresh()

	The tabs: our square bookmarks (Kit.SideTabBox, our painted icon), chained under the last of
	the window's own shown, 2 apart as the game's, in `order`. One page shows at a time: a click
	on one of the window's own tabs, a key that opens one of its pages (ShowSubFrame) or closing
	the window closes it. Opening one shows the window's character page under it. While one
	shows, the game's tabs are painted unselected and the medallion shows its icon
	(Blizzard/Character.lua, Kit.CharacterCover).

	The page is over everything in the panes, whose levels the game's XML sets outright: the 3D
	model (50), the item slots (100), the collapse button (510), and the level line
	(PaperDollLevelInfo) and the detail panes (CharacterFrameSidePaneTemplate) in the HIGH strata
	(520). The medallion is lifted over the page while one shows. Its title and hint sit right of
	the medallion, its content under them.

	Taint: the tabs and the pages are frames of ours (children of the window, so they go with
	it); on the window, hooksecurefunc only (OnModeTabClicked, ShowSubFrame, UpdateTabLayout) and
	HookScript (OnShow, OnHide). The window is opened as the bags' currency button opens it
	(ToggleCharacter): it is not a protected window.
--]]

local _, F = ...
local T = F.Theme
local UI = F.UI
local Kit = F.SkinKit

local EDGE = T.space.xs -- the tab's box from its left (as Blizzard/Character.lua's: our body past the window's edge)
local TITLE_H = 25 -- the window's title bar (Blizzard/Character.lua)
local PAD = T.space.md
local PAGE_LEVEL = 600 -- (HIGH strata: see above)

local pages = {} -- in order
local character -- CharacterFrame, once attached
local current -- the page showing
local medalWas -- the medallion's strata and level before a page lifted it

local Page = {}
Page.__index = Page


--[[ Showing and hiding ]]--

local function Repaint()
	for _, page in ipairs(pages) do
		if page.tab then Kit.PaintTabBox(page.tab.box, page == current) end
	end
	local cover = Kit.CharacterCover
	if cover then
		cover.icon = current and ("Media/Tabs/" .. current.spec.icon) or nil
		if cover.Repaint then F.Call(cover.Repaint) end
	end
end

-- The medallion (Blizzard/Character.lua's frame, ours) over the page's top left corner while
-- one shows, back where it was after.
local function LiftMedallion(up)
	local cover = Kit.CharacterCover
	local holder = cover and cover.medallion
	if not F.IsFrame(holder) then return end
	if up and not medalWas then
		medalWas = {holder:GetFrameStrata(), holder:GetFrameLevel()}
		holder:SetFrameStrata("HIGH")
		holder:SetFrameLevel(PAGE_LEVEL + 50)
	elseif not up and medalWas then
		holder:SetFrameStrata(medalWas[1])
		holder:SetFrameLevel(medalWas[2])
		medalWas = nil
	end
end

local function Close()
	if not current then return end
	local page = current
	current = nil
	page.frame:Hide()
	LiftMedallion(false)
	Repaint()
end


--[[ The tabs ]]--

-- The last of the window's side tabs shown (UpdateTabLayout chains them 2 apart).
local function LastGameTab()
	local last
	for _, tab in ipairs(character.ModeTabs.Tabs or {}) do
		if tab:IsShown() then last = tab end
	end
	return last
end

local function PlaceTabs()
	local above = LastGameTab()
	local width = above and above:GetWidth()
	for _, page in ipairs(pages) do
		local tab = page.tab
		if tab then
			tab:ClearAllPoints()
			if width then tab:SetWidth(width) end
			if above then
				tab:SetPoint("TOPLEFT", above, "BOTTOMLEFT", 0, -2)
			else
				tab:SetPoint("TOPLEFT", character.ModeTabs, "TOPLEFT")
			end
			above = tab
		end
	end
end

local function BuildTab(page)
	local spec = page.spec
	local tab = CreateFrame("Button", nil, character)
	local last = LastGameTab() -- (as wide as the game's: the same box)
	tab:SetSize(last and last:GetWidth() or Kit.SIDE_TAB_WIDTH + EDGE, Kit.SIDE_TAB_HEIGHT)
	tab:SetFrameLevel(character.ModeTabs:GetFrameLevel() + 1)
	tab.box = Kit.SideTabBox(tab, EDGE, true)
	Kit.SetTabIcon(tab.box, spec.icon)
	tab:SetScript("OnClick", function()
		if current == page then return end
		T.Play("tab")
		page:Show()
	end)
	UI.AttachTooltip(tab, {spec.title, spec.hint}, "ANCHOR_RIGHT")
	page.tab = tab
end

-- Once the character window is there (Camelot's, with its side tabs): else no tab.
local function Attach()
	if character then return true end
	local window = _G.CharacterFrame
	if not (F.IsFrame(window) and F.IsFrame(window.ModeTabs) and type(window.ModeTabs.Tabs) == "table") then
		return false
	end
	character = window
	for _, page in ipairs(pages) do BuildTab(page) end
	PlaceTabs()
	local cover = Kit.CharacterCover
	if cover then cover.open = function() return current ~= nil end end
	for _, method in ipairs({"OnModeTabClicked", "ShowSubFrame"}) do
		if type(character[method]) == "function" then hooksecurefunc(character, method, Close) end
	end
	if type(character.UpdateTabLayout) == "function" then
		hooksecurefunc(character, "UpdateTabLayout", function() F.Call(PlaceTabs) end)
	end
	character:HookScript("OnShow", function() F.Call(PlaceTabs) end)
	character:HookScript("OnHide", Close)
	return true
end


--[[ The page ]]--

local function BuildFrame(page)
	local spec = page.spec
	local frame = CreateFrame("Frame", nil, character)
	frame:SetPoint("TOPLEFT", character, "TOPLEFT", 0, -TITLE_H)
	frame:SetFrameStrata("HIGH")
	frame:SetFrameLevel(PAGE_LEVEL)
	frame:EnableMouse(true)
	frame:Hide()
	local back = frame:CreateTexture(nil, "BACKGROUND")
	back:SetAllPoints()
	local r, g, b = T.RGBA("window")
	back:SetColorTexture(r, g, b, 1) -- (opaque: the window's token is a touch see-through)

	-- (right of the medallion, which hangs over the page's top left corner)
	local left = Kit.MEDALLION + T.space.sm
	local title = UI.Label(frame, spec.title, "Heading")
	title:SetPoint("TOPLEFT", left, -PAD)
	title:SetPoint("TOPRIGHT", -PAD, -PAD)
	title:SetJustifyH("LEFT")
	local hint = UI.Label(frame, spec.hint or "", "Small")
	hint:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -T.space.xs)
	hint:SetPoint("TOPRIGHT", title, "BOTTOMRIGHT", 0, -T.space.xs)
	hint:SetJustifyH("LEFT")
	hint:SetTextColor(T.RGBA("textMuted"))
	local content = CreateFrame("Frame", nil, frame)
	content:SetPoint("TOPLEFT", hint, "BOTTOMLEFT", PAD - left, -T.space.lg)
	content:SetPoint("BOTTOMRIGHT", -PAD, PAD)
	frame.title, frame.hint, frame.content = title, hint, content
	page.frame = frame
	spec.build(frame, content)
	if spec.resize then
		frame:SetScript("OnSizeChanged", function(self, width) F.Call(spec.resize, self, width - 2 * PAD) end)
	end
end

function Page:IsOpen()
	return current == self
end

function Page:Refresh()
	if current == self and self.spec.refresh then F.Call(self.spec.refresh, self.frame) end
end

-- This page over the window, which is open.
function Page:Show()
	if not Attach() or current == self then return end
	if current then
		current.frame:Hide()
		current = nil
	end
	-- under the page, the window's own character page: the others' lists and detail panes are
	-- in the HIGH strata at levels of their own (statistics, reputation) and showed through; the
	-- character page's highest is the level line (520), under the page. (ToggleCharacter, as the
	-- bags' currency button: its ShowSubFrame finds no page open.)
	local paperDoll = _G.PaperDollFrame
	if F.IsFrame(paperDoll) and not paperDoll:IsShown() and ToggleCharacter then
		pcall(ToggleCharacter, "PaperDollFrame", true)
	end
	if not self.frame then BuildFrame(self) end
	-- (down to our body's foot under the window, when the window is dressed: Blizzard/Character.lua)
	local cover = Kit.CharacterCover
	self.frame:SetPoint("BOTTOMRIGHT", character, "BOTTOMRIGHT", 0, -(cover and cover.foot or 0))
	current = self
	LiftMedallion(true)
	self.frame:Show()
	Repaint()
	-- (the content's width: the page's, less its sides)
	if self.spec.resize then F.Call(self.spec.resize, self.frame, self.frame:GetWidth() - 2 * PAD) end
	self:Refresh()
end

function Page:Open()
	if not Attach() then return end
	if not character:IsShown() and ToggleCharacter then pcall(ToggleCharacter, "PaperDollFrame") end
	if character:IsShown() then self:Show() end
end

function Page:Toggle()
	if current == self then
		-- (the character page is under it: the window closes)
		if ToggleCharacter then pcall(ToggleCharacter, "PaperDollFrame") end
		return
	end
	self:Open()
end

function Kit.CharacterPage(spec)
	local page = setmetatable({spec = spec}, Page)
	pages[#pages + 1] = page
	table.sort(pages, function(a, b) return (a.spec.order or 99) < (b.spec.order or 99) end)
	if character then
		BuildTab(page)
		PlaceTabs()
	end
	return page
end

F:RegisterEventOnce("PLAYER_LOGIN", function() F.Call(Attach) end)
