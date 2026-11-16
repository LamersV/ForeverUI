--[[
	ForeverUI - GroupFinder: the game's group finder window in our look (see Blizzard/Core.lua for the rules)

	One window like ours (Blizzard/Window.lua): dark body, thin gold rim, a line under the title
	and one over each tab's list, our close button; the side tabs as one column of bookmarks on
	our body's right edge, glued together (Kit.LargeSideTab; the selected one cyan; our
	painted icons), ForeverGroups' tab too; the role check boxes in
	our boxes (our painted role and new-players icons on the game's buttons), the category buttons with their art in our rounded
	rim and a gold hover, the bottom buttons in our button boxes, the lists' rows in our boxes
	(cyan when selected, gold rim under the mouse), our scroll bars. The LFG eye (the portrait
	button) becomes a medallion in the top left corner (our disc and gold ring), the dropdowns, the comment box and what everything does stay the game's.

	What this client's code is (Blizzard_GroupFinder_VanillaStyle, loaded on demand; Camelot
	loads its Mainline files, LFGVANILLA_SETTING_MODERN_STYLE = true):
	  * LFGParentFrame (a plain Frame, 458 x 535, no art of its own): LFGParentFrameCloseButton
	    (UIPanelCloseButtonDefaultAnchors), LFGParentFramePortrait (the LFG eye: an animated
	    button, strata HIGH, over the top left corner), Tab1..3 (bottom tabs, hidden by UpdateTabs
	    in the modern style), the side tabs ListingTab / BrowsingTab / WhoListingTab
	    (LFGVanillaRightTabTemplate < LargeSideTabButtonTemplate: Background, Icon, SelectedTexture,
	    TabGlow, HighlightTexture; the first at the window's TOPRIGHT, 60 down, the next 2 below).
	    UpdateTabs (from OnShow, LFGParentFrame_SetActiveTab and LFG_LIST_ACTIVE_ENTRY_UPDATE)
	    calls each side tab's SetChecked: followed. ForeverGroupsBlizzardTab (Groups/BlizzardTab.lua,
	    one frame after the addon loads) and another addon's tab of the same template are children
	    of it too: dressed on the next UpdateTabs, or two frames after the first pass
	  * LFGListingFrame, LFGBrowseFrame, LFGWhoListFrame (PortraitFrameTemplateNoCloseButton,
	    setAllPoints on the parent, one shown at a time): NineSlice, PortraitContainer,
	    TitleContainer.TitleText (SetText(LFG_TITLE) once), their art as textures of their own
	    (Browse: Bg (the stone header), BackgroundArt, BarTop / BarMiddle; Who: BackgroundArt,
	    headerBackground, insideFrame, BarTop / BarMiddle), never given an alpha
	  * Listing: RolesSection (its background atlas), Inset (CustomBG, Border), DividerFrame.Divider;
	    SoloRoleButtons.RoleButtons (Tank / Healer / DPS: role atlases kept, a CheckButton each
	    with the classic check box files), NewPlayerFriendlyButton.CheckButton; CategoryView's
	    CategoryButtons (LFGListingCategoryTemplate: Icon (category art), Cover, Pushed and
	    Highlight textures, Label), more made by the global LFGListingCategorySelection_AddButton
	    from LFGListingCategorySelection_UpdateCategoryButtons (followed); ActivityView: BarTop,
	    BarMiddle (shown / hidden with the list), LevelRangesCheckbox.Checkbox, a ScrollBox of
	    LFGListingActivityRowTemplate rows (CheckButton) and a MinimalScrollBar; BackButton,
	    PostButton and GroupRoleButtons.RolePollButton (UIPanelButtonTemplate: Left / Middle /
	    Right, given files only by SetTexture on press, show, enable and disable)
	  * Browse: RefreshButton (square button files), ScrollBox of LFGBrowseSearchEntryTemplate /
	    LFGBrowseNestedSearchEntryTemplate rows (ResultBG, Selected (SetShown by the global
	    LFGBrowseSearchEntry_SetSelection: followed), Highlight (shown / hidden on enter / leave))
	    and LFGBrowseSearchEntryGroupingTemplate rows (ResultBG, Highlight, CategoryLabel,
	    Expand / CollapseIcon), ScrollBar, SendMessageButton, GroupInviteButton
	  * Who: EditBox (SearchBoxTemplate: Left / Right / Middle), WhoSearch (atlas square button),
	    ScrollBox of LFGWhoListButtonTemplate rows (Background, Selected (SetSelected: followed),
	    HighlightTexture, InviteButton), ScrollBar

	Taint: as every skin, only looks: our textures are made on the game's frames but kept in
	Blizzard/Window.lua's weak table; art is faded with alpha 0 (the game only sets its texture
	or shows / hides it); hooks are hooksecurefunc only (LFGParentFrame.UpdateTabs, each side
	tab's SetChecked, each who row's SetSelected, LFGListingCategorySelection_UpdateCategoryButtons,
	LFGBrowseSearchEntry_SetSelection, each scroll box's Update); no script, attribute or
	visibility of the game's is touched (listing a group stays the game's alone). Geometry, out
	of combat only: the side tabs made as high as our bookmarks (Kit.SideTabBox) and the LFG
	eye scaled and placed as the medallion.
	The first pass waits for the end of combat.
--]]

local _, F = ...
local T = F.Theme
local Skin = T.Skin
local Kit = F.SkinKit
local IsFrame, Fade, FadeRegions, Sliced = Kit.IsFrame, Kit.Fade, Kit.FadeRegions, Kit.Sliced

F.AddStrings({
	OPT_SKIN_GROUPFINDER = "Group finder window in ForeverUI's look",
	OPT_SKIN_GROUPFINDER_TIP = "The game's group finder window (list yourself, browse groups, who list) like ForeverUI's windows: dark body, side tabs as bookmarks, the category buttons, check boxes, buttons and lists in our boxes, with our painted role icons and category art.",
}, {
	OPT_SKIN_GROUPFINDER = "Procurar grupo no visual do ForeverUI",
	OPT_SKIN_GROUPFINDER_TIP = "A janela de procurar grupo do jogo (listar-se, procurar grupos, lista de quem) como as janelas do ForeverUI: fundo escuro, abas laterais como marcadores, os botões de categoria, as caixas de seleção, os botões e as listas nas nossas caixas, com nossos ícones pintados das funções e a nossa arte das categorias.",
})

local GroupFinder = {}
local parts = Kit.parts
local window -- LFGParentFrame
local dressed = false

local TITLE_H = 22 -- the title bar (the panes' art starts 21 down)
local SQUARE = 26 -- our box on the game's square buttons (32 / 36)
local ROW_INSET = 3 -- a browse row's art: 3 in from its sides (ResultBG)
-- the LFG eye as a medallion in the window's top left corner: the eye (64 x 64, its visible
-- disc about 50) scaled down, centred EYE_X / EYE_Y from the corner, inside our dark disc and
-- gold ring of MEDALLION px (dot.tga's disc is 26 of its 32 px, ring.tga's ring 25)
local EYE_SCALE, EYE_X, EYE_Y, MEDALLION = 0.75, 27, -25, 44


--[[ Pieces ]]--

-- A line of ours on owner through region (in place of the game's scroll line).
local function LineOver(owner, region)
	if not (IsFrame(owner) and IsFrame(region)) then return end
	local line = Skin.Line(owner, "rimSoft", false, "BORDER")
	line:SetPoint("LEFT", region, "LEFT", T.space.sm, 0)
	line:SetPoint("RIGHT", region, "RIGHT", -T.space.sm, 0)
end

-- A line of ours on owner along region's top.
local function LineOnTop(owner, region)
	if not (IsFrame(owner) and IsFrame(region)) then return end
	local line = Skin.Line(owner, "rimSoft", false, "BORDER")
	line:SetPoint("TOPLEFT", region, "TOPLEFT", T.space.sm, 0)
	line:SetPoint("TOPRIGHT", region, "TOPRIGHT", -T.space.sm, 0)
end

-- UIPanelButtonTemplate: its three pieces faded (the game gives them files only), our button box.
local DressPanelButton = Kit.PanelButton

-- A square button (normal / pushed / disabled / highlight art, its icon a texture of its own):
-- our box of SQUARE centred on it, the icon kept.
local function DressSquare(button)
	if not IsFrame(button) or parts[button] then return end
	Fade(button:GetNormalTexture())
	Fade(button:GetPushedTexture())
	Fade(button:GetDisabledTexture())
	Fade(button:GetHighlightTexture())
	local fill = Sliced(button, "fill", "BACKGROUND", -8, "raised")
	fill:SetSize(SQUARE, SQUARE)
	fill:SetPoint("CENTER")
	Sliced(button, "rim", "BORDER", -8, "rimSoft"):SetAllPoints(fill)
	Sliced(button, "rim", "HIGHLIGHT", 0, "rimStrong"):SetAllPoints(fill)
	parts[button] = fill
end

-- A list row's box: fill, rim, a cyan wash when selected (ours, shown by PaintRow) and a gold
-- rim under the mouse (HIGHLIGHT: the rows are buttons).
local function RowBox(row, left, top, right, bottom)
	local fill = Sliced(row, "fill", "BACKGROUND", -8, "surface")
	fill:SetPoint("TOPLEFT", row, "TOPLEFT", left, -top)
	fill:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -right, bottom)
	local wash = Sliced(row, "fill", "BACKGROUND", -7, "accentSoft")
	wash:SetAllPoints(fill)
	wash:Hide()
	local rim = Sliced(row, "rim", "BORDER", -8, "edge")
	rim:SetAllPoints(fill)
	Sliced(row, "rim", "HIGHLIGHT", 0, "rimStrong"):SetAllPoints(fill)
	return {wash = wash, rim = rim}
end

-- the row's box in the game's selection (its Selected texture, faded, shown or hidden by the game)
local function PaintRow(row)
	local box = parts[row]
	if type(box) ~= "table" or not box.rim then return end
	local selected = IsFrame(row.Selected) and row.Selected:IsShown() and true or false
	box.wash:SetShown(selected)
	box.rim:SetVertexColor(T.RGBA(selected and "accent" or "edge"))
end


--[[ Window ]]--

local function DressPane(pane)
	if not IsFrame(pane) or parts[pane] then return end
	parts[pane] = true
	Kit.FadePortraitFrame(pane)
	FadeRegions(pane) -- its own art (Browse / Who: the stone header, the list's art, the scroll lines)
	Kit.Title(pane)
end

-- The eye (LFGParentFramePortrait: a plain Button, strata HIGH, CENTER at the window's TOPLEFT
-- 25, -22 in the XML; the game's code only shows it and plays / stops its animations, never
-- moves or scales it) moved into the corner and scaled down, a dark disc under it and our gold
-- ring over its edge (frames of ours, strata HIGH, one level under / over it; the ring frame
-- takes no mouse, so the eye's clicks and tooltip stay).
local function DressEye()
	local eye = _G.LFGParentFramePortrait
	if not IsFrame(eye) or parts[eye] then return end
	local level = eye:GetFrameLevel()
	local under = CreateFrame("Frame", nil, window)
	under:SetFrameStrata("HIGH")
	under:SetFrameLevel(math.max(0, level - 1))
	under:SetAllPoints(eye)
	local disc = under:CreateTexture(nil, "BACKGROUND")
	disc:SetTexture(T.Texture("dot"))
	disc:SetSize(MEDALLION * 32 / 26, MEDALLION * 32 / 26)
	disc:SetPoint("CENTER", window, "TOPLEFT", EYE_X, EYE_Y)
	disc:SetVertexColor(T.RGBA("window"))
	local over = CreateFrame("Frame", nil, window)
	over:SetFrameStrata("HIGH")
	over:SetFrameLevel(level + 5)
	over:SetAllPoints(eye)
	over:EnableMouse(false)
	local ring = over:CreateTexture(nil, "OVERLAY")
	ring:SetTexture(T.Texture("ring"))
	ring:SetSize(MEDALLION * 32 / 25, MEDALLION * 32 / 25)
	ring:SetPoint("CENTER", disc, "CENTER")
	ring:SetVertexColor(T.RGBA("rim"))
	parts[eye] = under
	eye:SetScale(EYE_SCALE)
	eye:ClearAllPoints()
	eye:SetPoint("CENTER", window, "TOPLEFT", EYE_X / EYE_SCALE, EYE_Y / EYE_SCALE)
end

local function DressWindow()
	Kit.Body(window, TITLE_H)
	F.Call(DressEye)
	Kit.TitleButton(_G.LFGParentFrameCloseButton, Kit.TITLE_RIGHT, "close")
	for _, pane in ipairs({_G.LFGListingFrame, _G.LFGBrowseFrame, _G.LFGWhoListFrame}) do
		F.Call(DressPane, pane)
	end
end


--[[ Side tabs ]]--

local function IsSideTab(tab)
	return IsFrame(tab) and IsFrame(tab.Icon) and IsFrame(tab.SelectedTexture)
		and type(tab.SetChecked) == "function" and type(tab.SetCustomOnMouseUpHandler) == "function"
end

local function PaintTab(tab)
	local box = parts[tab]
	if type(box) ~= "table" or not box.side then return end
	Kit.CopyIcon(box.icon, tab.Icon)
	Kit.PaintTabBox(box, tab.SelectedTexture:IsShown())
end

-- Our painted icon per tab (Kit.SetTabIcon): the window's three (keys of LFGParentFrame) and
-- ForeverGroups' (by its name); another addon's tab keeps a copy of the game's.
local TAB_ICONS = {ListingTab = "lfg_listing", BrowsingTab = "lfg_browse", WhoListingTab = "lfg_who"}

local function TabIcon(tab)
	if tab == _G.ForeverGroupsBlizzardTab then return "lfg_groups" end
	for key, name in pairs(TAB_ICONS) do
		if window[key] == tab then return name end
	end
end

local function DressTab(tab)
	Kit.LargeSideTab(tab, TabIcon(tab), PaintTab)
end

-- every side tab of the window not dressed yet (ours and another addon's come later)
local function DressTabs()
	for _, tab in ipairs({window:GetChildren()}) do
		if not parts[tab] and IsSideTab(tab) then F.Call(DressTab, tab) end
	end
end


--[[ Listing: roles, categories, activities ]]--

-- Our painted strip per category (Media\GroupFinder\cat_*, by LFGLISTING_CATEGORY_TEXTURES' keys);
-- the game sets its atlas each time the buttons are rebuilt, categoryID just before: ours after it.
-- A category we have no art for (raids) keeps the game's.
local CATEGORY_FILES = {[2] = "cat_dungeons", [116] = "cat_quests", [118] = "cat_battlegrounds", [120] = "cat_custom"}

local function PaintCategory(button)
	local file = CATEGORY_FILES[button.categoryID]
	if not file then return end
	button.Icon:SetTexture(F.media .. "Media\\GroupFinder\\" .. file)
	button.Icon:SetTexCoord(0, 1, 0, 1)
end

local function DressCategory(button)
	local icon = button.Icon
	if not IsFrame(icon) or parts[button] then return end
	PaintCategory(button)
	hooksecurefunc(icon, "SetAtlas", function() F.Call(PaintCategory, button) end)
	Fade(button.Cover)
	Fade(button:GetPushedTexture())
	Fade(button:GetHighlightTexture())
	-- the category's art kept, in our rounded rim; under the mouse a gold wash and rim
	parts[button] = Kit.Around(Sliced(button, "rim", "ARTWORK", 1, "rimSoft"), icon, 1)
	Kit.Around(Sliced(button, "fill", "HIGHLIGHT", 0, "goldSoft"), icon, 0)
	Kit.Around(Sliced(button, "rim", "HIGHLIGHT", 1, "rimStrong"), icon, 1)
	if Kit.Font(button.Label, "Heading", "title", true) then Kit.Shadowed(button.Label) end
end

local function DressCategories(view)
	if not (IsFrame(view) and type(view.CategoryButtons) == "table") then return end
	for _, button in ipairs(view.CategoryButtons) do
		if IsFrame(button) and not parts[button] then F.Call(DressCategory, button) end
	end
end

local function DressActivity(row)
	if IsFrame(row.CheckButton) then Kit.Check(row.CheckButton) end
end

-- A role button (LFGListingRoleButtonTemplate: NormalTexture the role atlas, Background the role's
-- glow at alpha 0.6 behind it, `cover` the dimming of a role the class does not recommend: kept):
-- the glow held out of sight, our painted icon (Media\GroupFinder, its own outline and margin)
-- set on the NormalTexture whole, over the button. The game sets the atlas once (the XML) and
-- never again, but a SetAtlas on it is answered anyway. A disabled button is desaturated.
local ROLE_FILES = {TANK = "role_tank", HEALER = "role_healer", DAMAGER = "role_dps"}
local NEW_PLAYERS_FILE = "new_players"
-- its button is 84 px, the roles' 64: drawn at their size, centered
local NEW_PLAYERS_INSET = 10

local function PaintNormal(button)
	local file = parts[button] and parts[button].file
	local normal = button.GetNormalTexture and button:GetNormalTexture()
	if not (file and IsFrame(normal)) then return end
	normal:SetTexture(F.media .. "Media\\GroupFinder\\" .. file)
	normal:SetTexCoord(0, 1, 0, 1)
	normal:SetDesaturated(not button:IsEnabled())
end

-- Our file on a button's NormalTexture, kept; a group is ours to restyle once.
local function SkinNormal(button, file, inset)
	if not file or not IsFrame(button) or parts[button] then return false end
	local normal = button:GetNormalTexture()
	if not IsFrame(normal) then return false end
	parts[button] = {file = file}
	-- the whole button, less `inset` (the atlas was sized by the game; our art fills the button)
	normal:ClearAllPoints()
	normal:SetPoint("TOPLEFT", inset or 0, -(inset or 0))
	normal:SetPoint("BOTTOMRIGHT", -(inset or 0), inset or 0)
	PaintNormal(button)
	hooksecurefunc(normal, "SetAtlas", function() PaintNormal(button) end)
	for _, method in ipairs({"SetNormalAtlas", "SetNormalTexture", "Enable", "Disable", "SetEnabled"}) do
		if type(button[method]) == "function" then hooksecurefunc(button, method, PaintNormal) end
	end
	return true
end

local function DressRoleIcon(role)
	local background = role.Background
	if IsFrame(background) and not parts[background] then
		parts[background] = true
		Kit.Hold(background)
	end
	SkinNormal(role, ROLE_FILES[role.roleID])
end

-- The "new players" button: our flag on its NormalTexture, the small flag overlay (the one
-- region of it showing the newcomer atlas, no parentKey) held out of sight.
local function DressNewPlayers(button)
	if not IsFrame(button) or parts[button] then return end
	for _, region in ipairs({button:GetRegions()}) do
		if region.GetAtlas and region:GetAtlas() == "newplayerchat-chaticon-newcomer" and not parts[region] then
			parts[region] = true
			Kit.Hold(region)
		end
	end
	SkinNormal(button, NEW_PLAYERS_FILE, NEW_PLAYERS_INSET)
end

local function DressListing(listing)
	if not IsFrame(listing) then return end
	FadeRegions(listing.RolesSection) -- the roles' background
	FadeRegions(listing.Inset) -- the categories' background and frame
	local divider = listing.DividerFrame
	if IsFrame(divider) then Fade(divider.Divider) end
	LineOnTop(listing, listing.Inset)

	local solo = listing.SoloRoleButtons
	if IsFrame(solo) and type(solo.RoleButtons) == "table" then
		for _, role in ipairs(solo.RoleButtons) do
			if IsFrame(role) then
				F.Call(Kit.Check, role.CheckButton)
				F.Call(DressRoleIcon, role)
			end
		end
	end
	local friendly = listing.NewPlayerFriendlyButton
	if IsFrame(friendly) then
		F.Call(Kit.Check, friendly.CheckButton)
		F.Call(DressNewPlayers, friendly)
	end
	local group = listing.GroupRoleButtons
	if IsFrame(group) then F.Call(DressPanelButton, group.RolePollButton) end
	F.Call(DressPanelButton, listing.BackButton)
	F.Call(DressPanelButton, listing.PostButton)

	local categories = listing.CategoryView
	F.Call(DressCategories, categories)
	if type(_G.LFGListingCategorySelection_UpdateCategoryButtons) == "function" then
		hooksecurefunc("LFGListingCategorySelection_UpdateCategoryButtons", function(view)
			if view == categories then F.Call(DressCategories, view) end
		end)
	end

	local activity = listing.ActivityView
	if IsFrame(activity) then
		FadeRegions(activity) -- the two scroll lines
		LineOver(activity, activity.BarTop) -- (the lower one comes and goes with the list: only faded)
		local levels = activity.LevelRangesCheckbox
		if IsFrame(levels) then F.Call(Kit.Check, levels.Checkbox) end
		F.Call(Kit.ScrollBar, activity.ScrollBar)
		Kit.EachElement(activity.ScrollBox, DressActivity)
	end
end


--[[ Browse ]]--

local function DressGrouping(row)
	Fade(row.ResultBG)
	Fade(row.Highlight)
	local hover = Sliced(row, "fill", "HIGHLIGHT", 0, "goldSoft")
	hover:SetPoint("TOPLEFT", row, "TOPLEFT", ROW_INSET, -8)
	hover:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -ROW_INSET, 0)
	local rule = Skin.Line(row, "rimSoft", false, "BORDER")
	rule:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", T.space.sm, 1)
	rule:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -T.space.sm, 1)
	Kit.Font(row.CategoryLabel, "Heading", "title")
end

local function DressEntry(row)
	if parts[row] then PaintRow(row) return end
	if IsFrame(row.CategoryLabel) then
		parts[row] = true
		DressGrouping(row)
		return
	end
	if not (IsFrame(row.ResultBG) and IsFrame(row.Selected)) then return end
	Fade(row.ResultBG)
	Fade(row.Selected)
	Fade(row.Highlight)
	parts[row] = RowBox(row, ROW_INSET, 2, ROW_INSET, 0)
	PaintRow(row)
end

local function DressBrowse(browse)
	if not IsFrame(browse) then return end
	-- (its own textures are faded by DressPane: the stone header, the list's art, the scroll lines)
	FadeRegions(browse.Inset)
	LineOnTop(browse, browse.BackgroundArt)
	LineOver(browse, browse.BarMiddle)
	F.Call(DressSquare, browse.RefreshButton)
	F.Call(DressPanelButton, browse.SendMessageButton)
	F.Call(DressPanelButton, browse.GroupInviteButton)
	F.Call(Kit.ScrollBar, browse.ScrollBar)
	Kit.EachElement(browse.ScrollBox, DressEntry)
	if type(_G.LFGBrowseSearchEntry_SetSelection) == "function" then
		hooksecurefunc("LFGBrowseSearchEntry_SetSelection", function(row)
			if parts[row] then F.Call(PaintRow, row) end
		end)
	end
end


--[[ Who list ]]--

local function DressWhoRow(row)
	if parts[row] then PaintRow(row) return end
	if not IsFrame(row.Selected) then return end
	Fade(row.Background)
	Fade(row.Selected)
	Fade(row:GetHighlightTexture())
	parts[row] = RowBox(row, 0, 1, 0, 1)
	DressSquare(row.InviteButton)
	if type(row.SetSelected) == "function" then hooksecurefunc(row, "SetSelected", PaintRow) end
	PaintRow(row)
end

local function DressSearch(box)
	if not IsFrame(box) or parts[box] then return end
	Fade(box.Left)
	Fade(box.Right)
	Fade(box.Middle)
	local fill = Sliced(box, "fill", "BACKGROUND", -8, "control")
	fill:SetPoint("LEFT", box, "LEFT", -5, 0) -- (where the game's art was: LEFT -5 to RIGHT 0)
	fill:SetPoint("RIGHT", box, "RIGHT", 0, 0)
	fill:SetHeight(SQUARE - 4)
	Sliced(box, "rim", "BORDER", -8, "edge"):SetAllPoints(fill)
	parts[box] = fill
end

local function DressWho(who)
	if not IsFrame(who) then return end
	-- (its own textures are faded by DressPane: the header, the list's back and frame, the lines)
	LineOnTop(who, who.BackgroundArt)
	LineOver(who, who.BarMiddle)
	F.Call(DressSearch, who.EditBox)
	F.Call(DressSquare, who.WhoSearch)
	F.Call(Kit.ScrollBar, who.ScrollBar)
	Kit.EachElement(who.ScrollBox, DressWhoRow)
end


--[[ Setup ]]--

local function Setup()
	if dressed then return end
	window = _G.LFGParentFrame
	-- not the frame we know (the modern style's side tabs and three panes): nothing is touched
	if not (IsFrame(window) and IsSideTab(window.ListingTab) and IsFrame(window.BrowsingTab)
		and IsFrame(_G.LFGListingFrame) and IsFrame(_G.LFGBrowseFrame) and IsFrame(_G.LFGWhoListFrame)) then
		return
	end
	if InCombatLockdown() then
		F:RegisterEventOnce("PLAYER_REGEN_ENABLED", function() F.Call(Setup) end)
		return
	end
	dressed = true

	-- (each part on its own: one that fails leaves the others dressed)
	F.Call(DressWindow)
	F.Call(DressTabs)
	if type(window.UpdateTabs) == "function" then
		hooksecurefunc(window, "UpdateTabs", function() F.Call(DressTabs) end)
	end
	-- ForeverGroups' tab is made one frame after the game's finder loads (Groups/BlizzardTab.lua):
	-- dressed when it says so (made before this, DressTabs above found it)
	if F.Groups then F.Groups:On("BlizzardTabBuilt", function() F.Call(DressTabs) end) end
	F.Call(DressListing, _G.LFGListingFrame)
	F.Call(DressBrowse, _G.LFGBrowseFrame)
	F.Call(DressWho, _G.LFGWhoListFrame)
end

function GroupFinder.Apply()
	Kit.WhenLoaded("Blizzard_GroupFinder_VanillaStyle", function() Kit.OutOfCombat(Setup) end)
end

F.Skins:Register("groupfinder", GroupFinder)
