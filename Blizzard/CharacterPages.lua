--[[
	ForeverUI - the character window's pages of ours: a side tab each under the window's own,
	opening a page of ours laid over the window's panes. Hub/Ledger.lua (the gold ledger),
	Hub/Characters.lua (every character), the history (Map/DungeonTracker.lua's dungeon runs and
	Hub/Encounters.lua's PvP encounters, two views of one page) and Map/Gathering.lua (the
	gathering places) each declare theirs:

	  local view = Kit.CharacterPage({key, order, icon = "char_x" (Media/Tabs), title, hint,
	      view = "Label", viewOrder = 1,         -- several views of one page (the same key):
	                                             -- a row of tabs at its top, labelled so
	      build = function(frame) end,           -- once, the first time it shows: the view's
	                                             -- content, in frame (its own, under the title,
	                                             -- the hint and the views' tabs)
	      refresh = function(frame) end,         -- each time it shows, and view:Refresh()
	      resize = function(frame, width) end})  -- its width: from the window's 631, or 398
	                                             -- with its right pane collapsed
	  view:Open()      the character window on this page and view (a command, a button, a link)
	  view:Toggle()    ...or the window closed when it is on it
	  view:IsOpen(), view:Refresh()

	A page's tab, title and order are its first view's (the lowest viewOrder); each view has its
	own hint and may have its own icon for the medallion (icon).

	The tabs: our square bookmarks (Kit.SideTabBox, our painted icon), chained under the last of
	the window's own shown, 2 apart as the game's, in `order`. One page shows at a time: a click
	on one of the window's own tabs, a key that opens one of its pages (ShowSubFrame) or closing
	the window closes it. Opening one shows the window's character page under it. While one
	shows, the game's tabs are painted unselected and the medallion shows its icon
	(Blizzard/Character.lua, Kit.CharacterCover). A page opened again from its tab shows the
	view it showed last.

	The page is over everything in the panes, whose levels the game's XML sets outright: the 3D
	model (50), the item slots (100), the collapse button (510), and the level line
	(PaperDollLevelInfo) and the detail panes (CharacterFrameSidePaneTemplate) in the HIGH strata
	(520). The medallion is lifted over the page while one shows. The page's title is the
	window's while it shows (Kit.CharacterCover.title, gold, as the game's tabs put theirs); its
	view's hint sits right of the medallion as a note, its content under it, down to our body's
	foot under the window. Its back is our body's gradient as it runs there (no lighter band at
	our rim). The pages go with the character window's dress: with that skin off (or left to
	another addon) there is no tab and no page, and view:Open() only says so in the chat.

	Taint: the tabs and the pages are frames of ours (children of the window, so they go with
	it); on the window, hooksecurefunc only (OnModeTabClicked, ShowSubFrame, UpdateTabLayout) and
	HookScript (OnShow, OnHide). The window is opened as the bags' currency button opens it
	(ToggleCharacter): it is not a protected window.
--]]

local _, F = ...
local T = F.Theme
local UI = F.UI
local Kit = F.SkinKit
local L = F.L

F.AddStrings({
	CHARPAGE_NEEDS_SKIN = "%s is a page of the character window in our look: turn on \"%s\" (Options > %s) and /reload.",
}, {
	CHARPAGE_NEEDS_SKIN = "%s é uma página da janela do personagem no nosso visual: ligue \"%s\" (Opções > %s) e dê /reload.",
})

-- the window's dress (Blizzard/Character.lua, loaded before this file): its title bar's height,
-- our body past the window's edges (the tab's box from its left), our body, the medallion, the title
local cover = Kit.CharacterCover
local EDGE, TITLE_H = cover.edge, cover.titleH
local PAD = T.space.md
local PAGE_LEVEL = 600 -- (HIGH strata: see above)

local pages = {} -- in order
local byKey = {} -- key -> page
local character -- CharacterFrame, once attached
local current -- the page showing
local medalWas -- the medallion's strata and level before a page lifted it

local Page = {}
Page.__index = Page
local View = {}
View.__index = View


--[[ Showing and hiding ]]--

local function Repaint()
	for _, page in ipairs(pages) do
		if page.tab then Kit.PaintTabBox(page.tab.box, page == current) end
	end
	local spec = current and (current.view and current.view.spec.icon and current.view.spec or current.spec)
	cover.icon = spec and ("Media/Tabs/" .. spec.icon) or nil
	cover.title = current and current.spec.title or nil -- (the window's title while the page shows)
	if cover.Repaint then F.Call(cover.Repaint) end
end

-- The medallion (Blizzard/Character.lua's frame, ours) over the page's top left corner while
-- one shows, back where it was after.
local function LiftMedallion(up)
	local holder = cover.medallion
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

-- the tab's icon and tooltip: the page's (its first view's)
local function DressTab(page)
	local spec = page.spec
	Kit.SetTabIcon(page.tab.box, spec.icon)
	UI.AttachTooltip(page.tab, {spec.title, spec.tabHint or spec.hint}, "ANCHOR_RIGHT")
end

local function BuildTab(page)
	local tab = CreateFrame("Button", nil, character)
	local last = LastGameTab() -- (as wide as the game's: the same box)
	tab:SetSize(last and last:GetWidth() or Kit.SIDE_TAB_WIDTH + EDGE, Kit.SIDE_TAB_HEIGHT)
	tab:SetFrameLevel(character.ModeTabs:GetFrameLevel() + 1)
	tab.box = Kit.SideTabBox(tab, EDGE, true)
	tab:SetScript("OnClick", function()
		if current == page then return end
		T.Play("tab")
		page:Show()
	end)
	page.tab = tab
	DressTab(page)
end

-- Our pages go with the character window's dress (Blizzard/Character.lua, dressed at login):
-- without it (that skin off, or left to another addon) no tab and no page.
local function Dressed()
	return F.Skins and F.Skins.applied.character and true or false
end

-- Once the character window is there (Camelot's, with its side tabs) and dressed: else no tab.
local function Attach()
	if character then return true end
	if not Dressed() then return false end
	local window = _G.CharacterFrame
	if not (F.IsFrame(window) and F.IsFrame(window.ModeTabs) and type(window.ModeTabs.Tabs) == "table") then
		return false
	end
	character = window
	for _, page in ipairs(pages) do BuildTab(page) end
	PlaceTabs()
	cover.open = function() return current ~= nil end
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


--[[ The page and its views ]]--

local function ContentWidth(page)
	return page.frame:GetWidth() - 2 * PAD
end

-- The views' tabs at the top of the content, when the page has more than one: built again
-- when a view comes after the page was built.
local function BuildViewTabs(page)
	local frame = page.frame
	if frame.viewTabs then frame.viewTabs:Hide() end
	frame.viewTabs = nil
	frame.body:ClearAllPoints()
	if #page.views < 2 then
		frame.body:SetAllPoints(frame.content)
		return
	end
	local tabs = {}
	for i, view in ipairs(page.views) do tabs[i] = {i, view.spec.view or view.spec.title} end
	local row = UI.Tabs(frame.content, {tabs = tabs, onSelect = function(index)
		local view = page.views[index]
		if view then page:ShowView(view) end
	end})
	row:SetPoint("TOPLEFT")
	row:SetPoint("TOPRIGHT")
	frame.viewTabs = row
	frame.body:SetPoint("TOPLEFT", row, "BOTTOMLEFT", 0, -T.space.sm)
	frame.body:SetPoint("BOTTOMRIGHT", frame.content, "BOTTOMRIGHT")
end

-- a share t (0 at the bottom, 1 at the top) of our body's gradient (Skin.Window: window at its
-- bottom, windowTop at its top)
local function GradientAt(t)
	local low, high = T.color.window, T.color.windowTop
	t = math.max(0, math.min(1, t))
	return CreateColor(low[1] + (high[1] - low[1]) * t, low[2] + (high[2] - low[2]) * t,
		low[3] + (high[3] - low[3]) * t, 1)
end

-- The page's back: our body's gradient as it runs behind the page, opaque (the window's token is
-- a touch see-through: the panes under the page showed), so no lighter band shows between the
-- page and our rim and no step under the title's line. Flat (the window's colour) when our body
-- is not there (the character window's skin off) or not laid out yet.
local function PaintBack(frame)
	local back, body = frame.back, cover.body
	local top, bottom = frame:GetTop(), frame:GetBottom()
	local bodyTop = F.IsFrame(body) and body:GetTop()
	local bodyBottom = F.IsFrame(body) and body:GetBottom()
	if not (top and bottom and bodyTop and bodyBottom and bodyTop > bodyBottom and back.SetGradient and CreateColor) then
		local r, g, b = T.RGBA("window")
		back:SetColorTexture(r, g, b, 1)
		return
	end
	local height = bodyTop - bodyBottom
	back:SetColorTexture(1, 1, 1, 1)
	back:SetGradient("VERTICAL", GradientAt((bottom - bodyBottom) / height), GradientAt((top - bodyBottom) / height))
end

local function BuildFrame(page)
	local frame = CreateFrame("Frame", nil, character)
	frame:SetPoint("TOPLEFT", character, "TOPLEFT", 0, -TITLE_H)
	frame:SetFrameStrata("HIGH")
	frame:SetFrameLevel(PAGE_LEVEL)
	frame:EnableMouse(true)
	frame:Hide()
	frame.back = frame:CreateTexture(nil, "BACKGROUND")
	frame.back:SetAllPoints()
	PaintBack(frame)

	-- (right of the medallion, which hangs over the page's top left corner); the page's title is
	-- the window's (cover.title), here only when the window's title is not ours
	local left = Kit.MEDALLION + T.space.sm
	local title
	if not cover.titled then
		title = UI.Label(frame, page.spec.title, "Heading")
		title:SetPoint("TOPLEFT", left, -PAD)
		title:SetPoint("TOPRIGHT", -PAD, -PAD)
		title:SetJustifyH("LEFT")
	end
	local hint = UI.Label(frame, "", "Small")
	if title then
		hint:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -T.space.xs)
		hint:SetPoint("TOPRIGHT", title, "BOTTOMRIGHT", 0, -T.space.xs)
	else
		hint:SetPoint("TOPLEFT", left, -PAD)
		hint:SetPoint("TOPRIGHT", -PAD, -PAD)
	end
	hint:SetJustifyH("LEFT")
	hint:SetTextColor(T.RGBA("textMuted"))
	local content = CreateFrame("Frame", nil, frame)
	content:SetPoint("TOPLEFT", hint, "BOTTOMLEFT", PAD - left, -T.space.lg)
	content:SetPoint("BOTTOMRIGHT", -PAD, PAD)
	local body = CreateFrame("Frame", nil, content)
	frame.title, frame.hint, frame.content, frame.body = title, hint, content, body
	page.frame = frame
	BuildViewTabs(page)
	frame:SetScript("OnSizeChanged", function(self)
		F.Call(PaintBack, self)
		local view = page.view
		if view and view.frame and view.spec.resize then F.Call(view.spec.resize, view.frame, self:GetWidth() - 2 * PAD) end
	end)
end

-- One view of the page, which shows: its content (built the first time), its hint, its tab.
function Page:ShowView(view)
	local frame = self.frame
	for _, each in ipairs(self.views) do
		if each ~= view and each.frame then each.frame:Hide() end
	end
	self.view = view
	if not view.frame then
		view.frame = CreateFrame("Frame", nil, frame.body)
		view.frame:SetAllPoints(frame.body)
		view.spec.build(view.frame, view.frame) -- (its content: the frame itself)
	end
	view.frame:Show()
	frame.hint:SetText(view.spec.hint or "")
	if frame.viewTabs then
		for i, each in ipairs(self.views) do
			if each == view then frame.viewTabs:Select(i, true) end
		end
	end
	if current == self then Repaint() end
	if view.spec.resize then F.Call(view.spec.resize, view.frame, ContentWidth(self)) end
	if view.spec.refresh then F.Call(view.spec.refresh, view.frame) end
end

-- This page over the window, which is open, on a view (else the one it showed last).
function Page:Show(view)
	if not Attach() then return end
	view = view or self.view or self.views[1]
	if current == self then
		if self.view ~= view then self:ShowView(view) end
		return
	end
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
	self.frame:SetPoint("BOTTOMRIGHT", character, "BOTTOMRIGHT", 0, -(cover.foot or 0))
	current = self
	LiftMedallion(true)
	self.frame:Show()
	F.Call(PaintBack, self.frame)
	self:ShowView(view)
	Repaint()
end

function View:IsOpen()
	return current == self.page and self.page.view == self
end

function View:Refresh()
	if self:IsOpen() and self.spec.refresh then F.Call(self.spec.refresh, self.frame) end
end

function View:Open()
	if not Dressed() then
		-- (a command, a link or a button asked for it: said in the chat, the window stays shut)
		F:Print(L.CHARPAGE_NEEDS_SKIN:format(self.page.spec.title or "?", L.OPT_SKIN_CHARACTER, L.PAGE_SKINS))
		return
	end
	if not Attach() then return end
	if not character:IsShown() and ToggleCharacter then pcall(ToggleCharacter, "PaperDollFrame") end
	if character:IsShown() then self.page:Show(self) end
end

function View:Toggle()
	if self:IsOpen() then
		-- (the character page is under it: the window closes)
		if ToggleCharacter then pcall(ToggleCharacter, "PaperDollFrame") end
		return
	end
	self:Open()
end

function Kit.CharacterPage(spec)
	local page = byKey[spec.key]
	if not page then
		page = setmetatable({key = spec.key, views = {}}, Page)
		byKey[spec.key] = page
		pages[#pages + 1] = page
	end
	local view = setmetatable({page = page, spec = spec}, View)
	page.views[#page.views + 1] = view
	table.sort(page.views, function(a, b) return (a.spec.viewOrder or 1) < (b.spec.viewOrder or 1) end)
	page.spec = page.views[1].spec -- (the page's tab, title and order: its first view's)
	table.sort(pages, function(a, b) return (a.spec.order or 99) < (b.spec.order or 99) end)
	if character then
		if page.tab then DressTab(page) else BuildTab(page) end
		PlaceTabs()
	end
	if page.frame then
		if page.frame.title then page.frame.title:SetText(page.spec.title) end
		BuildViewTabs(page)
		if current == page then Repaint() end -- (the window's title: the page's)
	end
	return view
end

F:RegisterEventOnce("PLAYER_LOGIN", function() F.Call(Attach) end)
