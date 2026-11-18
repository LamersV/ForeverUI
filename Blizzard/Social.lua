--[[
	ForeverUI - Social: the game's social window (friends, recent allies, friend requests, raid)
	in our look (see Blizzard/Core.lua for the rules)

	One window like ours (Blizzard/Window.lua): dark body, thin gold rim, a line under the title,
	our close button, our medallion with the window's own painted icon (it has no portrait of
	its own); the side tabs as one column of bookmarks on our body's right edge (Kit.LargeSideTab: the selected one cyan, a copy of the game's icon);
	the Battle.net bar's art faded (our boxes on the status dropdown, the menu button and the
	BattleTag), the search box, the filter button and the bottom button in our boxes, the lists'
	headers and cards in our row boxes (a Battle.net friend's card with a cyan wash, an offline
	one dimmer, a gold rim under the mouse), the cards' square buttons in our box, our scroll bars,
	our lines for the game's dividers. What everything does stays the game's.

	What this client's code is (Blizzard_SocialUI, on Forever in place of FriendsFrame:
	FriendsFrame.lua's Toggle* functions call SocialUIControl when it is enabled):
	  * SocialUIFrame (PortraitFrameTemplate, 410 x 675): NineSlice, PortraitContainer,
	    TitleContainer.TitleText, CloseButton, TopFade / BottomFade (atlases), BattleNetBar
	    (Background atlas; ControlsContainer: OnlineStatusDropdown (WowStyle1DropdownTemplate),
	    BattleNetMenuButton (a DropdownButton: its Icon atlas over normal / pushed / highlight
	    art), PersonalBattleTagDisplay (DisplayText, CopyBattleTagToClipboardButton),
	    BattleNetBackground (SetShown with the Battle.net features))
	  * the side tabs: SocialUITabTemplate (< LargeSideTabButtonTemplate: Background, Icon,
	    SelectedTexture, TabGlow, HighlightTexture; Count) from a frame pool, acquired again by
	    RefreshTabs (Initialize sets the icon, the first at the window's TOPRIGHT 0, -122, the next
	    3 below) and checked by RefreshTabStates (SetChecked)
	  * the tabs' content frames, made at load (CreateTabContentFrame) under BattleNetBar: FriendsList,
	    RecentAlliesList, FriendRequestsList (SocialUIContactsFrameTemplate: FilterBar.SearchBar
	    (SearchBoxNineSliceTemplate), FilterBar.SearchFilterDropdown (WowStyle1FilterDropdownTemplate),
	    TopDivider / BottomDivider atlases, ActionButton (SharedButtonTemplate: Left / Center /
	    Right), ScrollBox of SocialUIScrollableHeaderTemplate headers (ListHeaderVisualTemplate:
	    normal / highlight textures, CollapseButton with UpdateCollapsedState) and cards
	    (FriendsListSocialCardTemplate, RecentAlliesSocialCardTemplate,
	    FriendRequestsListSocialCardTemplate: Background (SetAtlas friends-card-default /
	    -battleNet / -disabled by InitializeBackground), HighlightTexture, PartyButton
	    (SocialCardActionButtonTemplate: Normal / Pushed / Highlight atlases, ActionIcon) or
	    AcceptButton / DeclineButton), ScrollBar (MinimalScrollBar)), RaidFrame
	    (RaidFrameSocialTemplate: RaidInfoButton and ConvertToRaidButton (SharedButtonTemplate),
	    AllAssistCheckButton; its players are SecureUnitButtonTemplate: never touched)

	Taint: as every skin, only looks: our textures are made on the game's frames but kept in
	Blizzard/Window.lua's weak table; art is faded with alpha 0 (the game only sets its atlas or
	shows / hides it); hooks are hooksecurefunc only (RefreshTabs, each tab's SetChecked /
	Initialize, each card's Background:SetAtlas, each collapse button's UpdateCollapsedState,
	each scroll box's Update); no script, attribute or visibility of the game's is touched.
	Geometry, out of combat only: the side tabs made as high as our bookmarks and placed in the
	column the other windows use (Kit.SIDE_TAB_TOP / GAP). The first pass waits for the end of
	combat when the window is protected then (it holds the raid's secure buttons).
--]]

local _, F = ...
local T = F.Theme
local Skin = T.Skin
local Kit = F.SkinKit
local IsFrame, Fade, Sliced = Kit.IsFrame, Kit.Fade, Kit.Sliced

F.AddStrings({
	OPT_SKIN_SOCIAL = "Social window in ForeverUI's look",
	OPT_SKIN_SOCIAL_TIP = "The game's social window (friends, recent allies, friend requests, raid) like ForeverUI's windows: dark body, side tabs as bookmarks, the search box, buttons, headers and friend cards in our boxes. Everything works as the game's.",
}, {
	OPT_SKIN_SOCIAL = "Janela social no visual do ForeverUI",
	OPT_SKIN_SOCIAL_TIP = "A janela social do jogo (amigos, aliados recentes, solicitações de amizade, raide) como as janelas do ForeverUI: fundo escuro, abas laterais como marcadores, a busca, os botões, os títulos e os cartões dos amigos nas nossas caixas. Tudo funciona como no jogo.",
})

local Social = {}
local parts = Kit.parts
local window -- SocialUIFrame
local dressed = false

local TITLE_H = 22 -- the title bar (BattleNetBar starts 22 down)
local SQUARE = 26 -- our box on the cards' square buttons (34)
local SEARCH_H = 22
local CARD_INSET = 2 -- our card box inside the card's rect (the cards touch each other)
local CONTENT_KEYS = {"FriendsList", "RecentAlliesList", "FriendRequestsList", "QuickJoinFrame"}


--[[ Pieces ]]--

-- a line of ours on owner along region's middle (in place of the game's divider)
local function LineOver(owner, region)
	if not (IsFrame(owner) and IsFrame(region)) then return end
	local line = Skin.Line(owner, "rimSoft", false, "BORDER")
	line:SetPoint("LEFT", region, "LEFT", T.space.sm, 0)
	line:SetPoint("RIGHT", region, "RIGHT", -T.space.sm, 0)
end

-- a button whose art is its normal / pushed / disabled / highlight textures: our box of size
-- centred on it (the whole button without size), its icon kept
local function DressSquare(button, size)
	if not IsFrame(button) or parts[button] then return end
	Fade(button.GetNormalTexture and button:GetNormalTexture())
	Fade(button.GetPushedTexture and button:GetPushedTexture())
	Fade(button.GetDisabledTexture and button:GetDisabledTexture())
	Fade(button.GetHighlightTexture and button:GetHighlightTexture())
	parts[button] = Kit.ButtonBox(button, nil, nil, size)
end

-- SharedButtonTemplate (three-slice: atlases set again on each state, alpha holds) in our box
local function DressThreeSlice(button)
	if not IsFrame(button) or parts[button] then return end
	Fade(button.Left)
	Fade(button.Center)
	Fade(button.Right)
	Fade(button.GetHighlightTexture and button:GetHighlightTexture())
	parts[button] = Kit.ButtonBox(button)
end

-- SearchBoxNineSliceTemplate: Kit.SearchBox's box over the box's own rect (the game's art
-- filled it), the glyph where the game's icon was
local function DressSearch(box)
	if not IsFrame(box) or parts[box] then return end
	Kit.SearchBox(box, SEARCH_H, true)
	Fade(box.Background)
	Fade(box.NineSlice)
	local refs = parts[box]
	if type(refs) ~= "table" then return end
	refs.fill:ClearAllPoints()
	refs.fill:SetPoint("LEFT", box, "LEFT", 0, 0)
	refs.fill:SetPoint("RIGHT", box, "RIGHT", 0, 0)
	refs.fill:SetHeight(SEARCH_H)
	refs.searchGlyph:ClearAllPoints()
	refs.searchGlyph:SetPoint("LEFT", box, "LEFT", 6, 0)
end


--[[ Window ]]--

-- The Battle.net bar: its art faded, a line under it, our boxes on its controls.
local function DressBar(bar)
	if not IsFrame(bar) or parts[bar] then return end
	parts[bar] = true
	Fade(bar.Background)
	local rule = Skin.Line(bar, "rimSoft", false, "BORDER")
	rule:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", T.space.sm, 0)
	rule:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", -T.space.sm, 0)
	local controls = bar.ControlsContainer
	if not IsFrame(controls) then return end
	F.Call(Kit.Dropdown, controls.OnlineStatusDropdown)
	F.Call(DressSquare, controls.BattleNetMenuButton)
	-- the BattleTag's field: our control box where the game's was, shown with it
	local back = controls.BattleNetBackground
	if IsFrame(back) then
		Fade(back)
		local fill = Sliced(controls, "fill", "BACKGROUND", -8, "control")
		fill:SetAllPoints(back)
		local rim = Sliced(controls, "rim", "BORDER", -8, "edge")
		rim:SetAllPoints(back)
		local function Follow(shown)
			fill:SetShown(shown)
			rim:SetShown(shown)
		end
		Follow(back:IsShown())
		Kit.FollowShown(back, Follow)
	end
end

-- the medallion's fixed icon, the window's own (it has no portrait): temp/prompts/icons/
-- 65-social-window.md
local MEDALLION_ICON = "social_window"

local function DressWindow()
	Kit.Body(window, TITLE_H)
	Kit.FadePortraitFrame(window)
	Fade(window.TopFade)
	Fade(window.BottomFade)
	Kit.Title(window)
	Kit.TitleButton(window.CloseButton, Kit.TITLE_RIGHT, "close")
	F.Call(Kit.Medallion, window)
	F.Call(Kit.PaintMedallion, window, MEDALLION_ICON)
	F.Call(DressBar, window.BattleNetBar)
end


--[[ Side tabs ]]--

-- Our painted icon per tab type (Media/Tabs/<name>.tga, temp/prompts/icons/63-social-icons.md;
-- placeholder copies of other painted icons until that sheet is made); a type not listed keeps a
-- copy of the game's icon.
local TAB_ICONS = {
	Friends = "social_friends", RecentAllies = "social_allies", FriendRequests = "social_requests",
	RaidList = "social_raid", QuickJoin = "social_quickjoin", RecruitAFriend = "social_raf",
}

local function TabIconName(tab)
	local tabType = type(tab.tabData) == "table" and tab.tabData.tabType
	local types = _G.SocialUITabType
	if tabType == nil or type(types) ~= "table" then return end
	for key, value in pairs(types) do
		if value == tabType then return TAB_ICONS[key] end
	end
end

local function PaintTab(tab)
	local box = parts[tab]
	if type(box) ~= "table" or not box.side then return end
	-- (a pooled tab may now be another type: its icon again)
	local name = TabIconName(tab)
	if name then
		if box.iconName ~= name then
			box.iconName = name
			Kit.SetTabIcon(box, name)
		end
		-- (greyed as the game's own on a tab it turned off)
		box.icon:SetDesaturated(IsFrame(tab.Icon) and tab.Icon:IsDesaturated() and true or false)
	else
		box.iconName = nil
		Kit.ClearTabIcon(box)
		Kit.CopyIcon(box.icon, tab.Icon)
	end
	local checked = type(tab.GetChecked) == "function" and tab:GetChecked()
	Kit.PaintTabBox(box, (tab.SelectedTexture:IsShown() or checked) and true or false)
end

local function DressTab(tab)
	if parts[tab] or not (IsFrame(tab.Icon) and IsFrame(tab.SelectedTexture)) then return end
	Kit.LargeSideTab(tab, nil, PaintTab)
	-- (a pooled tab shows another tab type after each RefreshTabs: its icon again)
	if type(tab.Initialize) == "function" then
		hooksecurefunc(tab, "Initialize", function(self) F.Call(PaintTab, self) end)
	end
end

-- every tab shown: dressed, in the column the other windows' bookmarks use (out of combat)
local function DressTabs()
	if type(window.EnumerateTabs) ~= "function" then return end
	local list = {}
	for tab in window:EnumerateTabs() do
		if IsFrame(tab) then
			F.Call(DressTab, tab)
			list[#list + 1] = tab
		end
	end
	if InCombatLockdown() then return end
	-- (the pool's order is not the shown one: the game's, availableTabData's)
	local order = {}
	for index, data in ipairs(type(window.availableTabData) == "table" and window.availableTabData or {}) do
		order[data] = index
	end
	table.sort(list, function(a, b) return (order[a.tabData] or 99) < (order[b.tabData] or 99) end)
	local above
	for _, tab in ipairs(list) do
		if not tab:IsProtected() then
			tab:ClearAllPoints()
			if above then
				tab:SetPoint("TOPLEFT", above, "BOTTOMLEFT", 0, -Kit.SIDE_TAB_GAP)
			else
				tab:SetPoint("TOPLEFT", window, "TOPRIGHT", 0, Kit.SIDE_TAB_TOP)
			end
			above = tab
		end
		F.Call(PaintTab, tab)
	end
end


--[[ Lists: headers and cards ]]--

local function PaintCollapse(button)
	local glyphs = parts[button]
	if type(glyphs) ~= "table" or not glyphs.collapse then return end
	Fade(button.Icon)
	Fade(button.GetHighlightTexture and button:GetHighlightTexture())
	local file = T.Texture(button.collapsed and "plus" or "minus")
	glyphs[1]:SetTexture(file)
	glyphs[2]:SetTexture(file)
end

-- A header (ListHeaderVisualTemplate: its art faded, set again on each state: alpha holds): our
-- raised strip with a gold rim under the mouse, the title in our heading font, our +/- glyph.
local function DressHeader(row)
	Fade(row:GetNormalTexture())
	Fade(row:GetHighlightTexture())
	Fade(row.GetPushedTexture and row:GetPushedTexture())
	local fill = Sliced(row, "fill", "BACKGROUND", -8, "raised")
	fill:SetPoint("TOPLEFT", row, "TOPLEFT", 0, -1)
	fill:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", 0, 1)
	Sliced(row, "rim", "BORDER", -8, "rimSoft"):SetAllPoints(fill)
	Sliced(row, "rim", "HIGHLIGHT", 0, "rimStrong"):SetAllPoints(fill)
	parts[row] = {header = true}
	if T.font.Heading then
		row:SetNormalFontObject(T.font.Heading)
		row:SetHighlightFontObject(T.font.Heading)
	end
	local collapse = row.CollapseButton
	if IsFrame(collapse) and IsFrame(collapse.Icon) and type(collapse.UpdateCollapsedState) == "function"
		and not parts[collapse] then
		local glyph = Kit.Glyph(collapse, "minus", 10, "OVERLAY", 0, "title")
		glyph:SetPoint("CENTER", collapse.Icon, "CENTER")
		local bright = Kit.Glyph(collapse, "minus", 10, "HIGHLIGHT", 1, "text")
		bright:SetPoint("CENTER", collapse.Icon, "CENTER")
		parts[collapse] = {collapse = true, glyph, bright}
		hooksecurefunc(collapse, "UpdateCollapsedState", PaintCollapse)
		PaintCollapse(collapse)
	end
end

-- the game's card atlas -> our look: a Battle.net friend's card with a cyan wash, a disabled
-- (offline) one dimmer
local function PaintCard(row)
	local box = parts[row]
	if type(box) ~= "table" or not box.card then return end
	local atlas = IsFrame(row.Background) and row.Background.GetAtlas and row.Background:GetAtlas() or ""
	local battleNet = atlas == "friends-card-battleNet"
	local disabled = atlas == "friends-card-disabled"
	box.wash:SetShown(battleNet)
	box.fill:SetVertexColor(T.RGBA(disabled and "window" or "surface"))
	box.rim:SetVertexColor(T.RGBA(battleNet and "accent" or (disabled and "line" or "edge")))
end

local function DressCard(row)
	Fade(row.Background)
	Fade(row:GetHighlightTexture())
	local fill = Sliced(row, "fill", "BACKGROUND", -8, "surface")
	fill:SetPoint("TOPLEFT", row, "TOPLEFT", 0, -CARD_INSET)
	fill:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", 0, CARD_INSET)
	local wash = Sliced(row, "fill", "BACKGROUND", -7, "accentSoft")
	wash:SetAllPoints(fill)
	wash:Hide()
	local rim = Sliced(row, "rim", "BORDER", -8, "edge")
	rim:SetAllPoints(fill)
	Sliced(row, "rim", "HIGHLIGHT", 0, "rimStrong"):SetAllPoints(fill)
	parts[row] = {card = true, fill = fill, wash = wash, rim = rim}
	-- (the atlas is set again each time the pooled card shows another friend)
	hooksecurefunc(row.Background, "SetAtlas", function() F.Call(PaintCard, row) end)
	F.Call(DressSquare, row.PartyButton, SQUARE)
	F.Call(DressSquare, row.AcceptButton)
	-- (the decline button's red X is its own normal texture: left as the game's)
	if IsFrame(row.AcceptButton) and row.AcceptButton.Text then
		Kit.Font(row.AcceptButton.Text, "Body", nil, true)
	end
	PaintCard(row)
end

local function DressElement(row)
	if parts[row] then
		if type(parts[row]) == "table" and parts[row].card then PaintCard(row) end
		return
	end
	if row:IsProtected() then return end
	if IsFrame(row.CollapseButton) and type(row.GetNormalTexture) == "function" then
		DressHeader(row)
	elseif IsFrame(row.Background) and row.Background:IsObjectType("Texture") and type(row.GetHighlightTexture) == "function" then
		DressCard(row)
	end
end


--[[ Content frames ]]--

-- SocialUIContactsFrameTemplate (friends, recent allies, requests; quick join when it uses it)
local function DressContacts(view)
	if not IsFrame(view) or parts[view] then return end
	parts[view] = true
	local bar = view.FilterBar
	if IsFrame(bar) then
		F.Call(DressSearch, bar.SearchBar)
		F.Call(Kit.FilterDropdown, bar.SearchFilterDropdown)
	end
	for _, key in ipairs({"TopDivider", "BottomDivider"}) do
		local divider = view[key]
		if IsFrame(divider) then
			Fade(divider)
			LineOver(view, divider)
		end
	end
	F.Call(DressThreeSlice, view.ActionButton)
	Kit.Font(view.FriendsDisabledText, "Body", "textMuted", true)
	F.Call(Kit.ScrollBar, view.ScrollBar)
	Kit.EachElement(view.ScrollBox, DressElement)
end

-- the raid tab: its two buttons and the check box (its players, secure buttons, stay the game's)
local function DressRaid(raid)
	if not IsFrame(raid) or parts[raid] then return end
	parts[raid] = true
	F.Call(DressThreeSlice, raid.RaidInfoButton)
	F.Call(DressThreeSlice, raid.ConvertToRaidButton)
	F.Call(Kit.Check, raid.AllAssistCheckButton)
end

local function DressContent()
	for _, key in ipairs(CONTENT_KEYS) do
		local view = window[key]
		if IsFrame(view) and IsFrame(view.ScrollBox) then F.Call(DressContacts, view) end
	end
	F.Call(DressRaid, window.RaidFrame)
end


--[[ Setup ]]--

local function Setup()
	if dressed then return end
	window = _G.SocialUIFrame
	if not (IsFrame(window) and window.NineSlice and window.BattleNetBar) then return end
	if Kit.MustWait(window) then -- (only a protected window waits out combat: Kit.MustWait)
		F:RegisterEventOnce("PLAYER_REGEN_ENABLED", function() F.Call(Setup) end)
		return
	end
	dressed = true

	-- (each part on its own: one that fails leaves the others dressed)
	F.Call(DressWindow)
	F.Call(DressContent)
	F.Call(DressTabs)
	if type(window.RefreshTabs) == "function" then
		hooksecurefunc(window, "RefreshTabs", function() F.Call(DressTabs) end)
	end
	if type(window.RefreshTabStates) == "function" then
		hooksecurefunc(window, "RefreshTabStates", function()
			for tab in window:EnumerateTabs() do F.Call(PaintTab, tab) end
		end)
	end
	-- (a content frame made later, a tab turned on: dressed when the window shows)
	window:HookScript("OnShow", function() F.Call(DressContent) end)
end

function Social.Apply()
	Kit.WhenLoaded("Blizzard_SocialUI", function() F.Call(Setup) end)
end

F.Skins:Register("social", Social)
